// SPDX-License-Identifier: CC0-1.0
import { createHash, randomBytes } from 'node:crypto';
import { dlopen, FFIType } from 'bun:ffi';
import {
  chmodSync, closeSync, constants, existsSync, fstatSync, lstatSync,
  openSync, readFileSync, readSync, realpathSync, rmSync, writeSync,
} from 'node:fs';
import { join, resolve, sep } from 'node:path';
import board from './page/gen/board.mjs';
import { hasRoom, invalidNote, listenPhone, phoneSocket, validClock } from './resources.mjs';
import { cardActions, legacyRead, stale } from './actions.mjs';
import { account, assertPrivateFile, ensurePrivateDir, issueInvite, Refusal, refuse, revokeSessions } from './account.mjs';
import { maySignAnswer } from './gate/gate.mjs';

process.umask(0o077);

const HERE = import.meta.dir;
const HOUR = 3_600_000, ANSWER_MS = 8_000, POLL_MS = 400;
const MAX_BODY = 65_536, BODY_TIMEOUT_MS = 5_000, MAX_CONTEXT = 1_048_576;
const { O_RDONLY, O_RDWR, O_WRONLY, O_CREAT, O_APPEND, O_TRUNC, O_NOFOLLOW } = constants;

const safeLogText = (value) => board.visible_text(String(value ?? '')).replace(/[\r\n\t]+/g, ' ');
const logOut = (msg) => console.log(safeLogText(msg));
const logErr = (msg) => console.error(safeLogText(msg));

function die(message, code = 1) {
  logErr(`kanban web: ${message}`);
  process.exit(code);
}

const libc = (() => {
  const candidates = process.platform === 'darwin'
    ? ['libSystem.B.dylib']
    : ['libc.so.6', 'libc.musl-aarch64.so.1', 'libc.musl-x86_64.so.1'];
  for (const name of candidates) {
    try {
      return dlopen(name, { flock: { args: [FFIType.i32, FFIType.i32], returns: FFIType.i32 } });
    } catch {}
  }
  return null;
})();

function parseArgs(argv) {
  const data = argv[2], signers = argv[3];
  if (!data || !signers) {
    die('Usage: kanban web [enrol|pair-phone|revoke] [--port PORT] [--print]', 2);
  }
  let sub = '', portOverride = null, printOnly = false;
  for (let i = 4; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--port' && i + 1 < argv.length) {
      portOverride = Number(argv[++i]);
    } else if (a === '--print') {
      printOnly = true;
    } else if (!sub && !a.startsWith('-')) {
      sub = a;
    } else {
      die(`Unknown argument: ${a}`, 2);
    }
  }
  return { data: resolve(data), signers: resolve(signers), sub, portOverride, printOnly };
}

function validPort(value, label) {
  if (!Number.isInteger(value) || value < 1 || value > 65535) {
    throw new Error(`Invalid ${label}: expected integer 1..65535.`);
  }
  return value;
}

function isIpLiteral(hostname) {
  return /^(?:\d+\.){3}\d+$/.test(hostname) || hostname.includes(':') || hostname.startsWith('[');
}

function loadConfig(data, portOverride) {
  const path = join(data, 'web.json');
  let raw = {};
  if (existsSync(path)) {
    assertPrivateFile(path, 'web.json');
    raw = JSON.parse(readFileSync(path, 'utf8'));
    if (!raw || typeof raw !== 'object' || Array.isArray(raw)) throw new Error('web.json must be a JSON object.');
  }
  const allowedKeys = new Set([
    'port', 'host', 'phoneOrigin', 'phonePort', 'principal',
    'tlsCert', 'tlsKey', 'allowAgentGroup',
  ]);
  for (const key of Object.keys(raw)) {
    if (!allowedKeys.has(key)) throw new Error(`Unknown web.json key: ${key}`);
  }
  const port = validPort(portOverride ?? raw.port ?? 7430, 'port');
  const host = String(raw.host ?? 'rex-kanban.localhost').toLowerCase();
  if (!/^(?:localhost|[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.localhost)$/.test(host)) {
    throw new Error('Desktop host must be localhost or a *.localhost subdomain.');
  }
  const principal = String(raw.principal ?? 'owner');
  if (!/^[A-Za-z0-9._-]{1,64}$/.test(principal)) throw new Error('Invalid principal in web.json.');

  let tls = null;
  if (raw.tlsCert !== undefined || raw.tlsKey !== undefined) {
    if (typeof raw.tlsCert !== 'string' || !raw.tlsCert || typeof raw.tlsKey !== 'string' || !raw.tlsKey) {
      throw new Error('web.json tlsCert and tlsKey must both be file paths.');
    }
    const certPath = resolve(data, raw.tlsCert);
    const keyPath = resolve(data, raw.tlsKey);
    if (!existsSync(certPath) || !existsSync(keyPath)) {
      throw new Error('Configured tlsCert or tlsKey file does not exist.');
    }
    const certSt = lstatSync(certPath);
    if (certSt.isSymbolicLink() || !certSt.isFile()) throw new Error('tlsCert must be a regular file.');
    assertPrivateFile(keyPath, 'tlsKey');
    tls = { cert: readFileSync(certPath), key: readFileSync(keyPath) };
  }

  let phone = null;
  if (raw.phoneOrigin !== undefined || raw.phonePort !== undefined) {
    if (typeof raw.phoneOrigin !== 'string' || !raw.phoneOrigin) {
      throw new Error('web.json phoneOrigin must be a canonical https:// origin.');
    }
    const parsed = new URL(raw.phoneOrigin);
    if (parsed.protocol !== 'https:' || parsed.username || parsed.password ||
        parsed.pathname !== '/' || parsed.search || parsed.hash || raw.phoneOrigin !== parsed.origin ||
        isIpLiteral(parsed.hostname)) {
      throw new Error('web.json phoneOrigin must be a bare https://host[:port] origin without path or wildcard (domain name only).');
    }
    phone = { origin: parsed.origin, host: parsed.host, socket: phoneSocket(data, raw) };
  }

  const scheme = tls ? 'https' : 'http';
  const allowAgentGroup = raw.allowAgentGroup === true;
  return {
    port,
    host,
    origin: `${scheme}://${host}:${port}`,
    hostHeader: `${host}:${port}`,
    tls,
    phone,
    principal,
    allowAgentGroup,
  };
}

function assertBoardDirPerms(dir, allowAgentGroup) {
  const st = lstatSync(dir);
  if (st.uid !== process.geteuid()) throw new Error('Board directory must belong to the current user.');
  if (st.isSymbolicLink() || !st.isDirectory()) throw new Error(`Board directory must be a real directory: ${dir}`);
  const mode = st.mode & 0o777;
  const group = mode === 0o710 || mode === 0o750;
  if (!group && mode !== 0o700) throw new Error('Expected board mode 0700 or an explicit agent group.');
  const inbox = join(dir, 'inbox');
  if (group || existsSync(inbox)) {
    const file = lstatSync(inbox);
    if (!file.isFile() || file.nlink !== 1 || file.uid !== st.uid ||
        (file.mode & 0o777) !== (group ? 0o620 : 0o600) || (group && file.gid !== st.gid)) {
      throw new Error('Unexpected inbox owner, type or mode.');
    }
  }
  checkLedger(lstatSync(join(dir, 'ledger')), st);
  if ((mode & 0o007) !== 0) {
    throw new Error(`Refusing world-accessible board directory ${dir} (mode ${mode.toString(8)}); run chmod 700.`);
  }
  if ((mode & 0o020) !== 0) {
    throw new Error(`Refusing group-writable board directory ${dir} (mode ${mode.toString(8)}); run chmod 700.`);
  }
  if ((mode & 0o050) !== 0 && !allowAgentGroup) {
    throw new Error(`Refusing group-accessible board directory ${dir} (mode ${mode.toString(8)}); run chmod 700 or configure allowAgentGroup in web.json.`);
  }
}

function checkLedger(file, dir) {
  const mode = file.mode & 0o777;
  const readable = (dir.mode & 0o050) !== 0 && file.gid === dir.gid && mode === 0o640;
  if (!file.isFile() || file.nlink !== 1 || file.uid !== dir.uid || (mode !== 0o600 && !readable)) {
    throw new Error('Unexpected ledger owner, type or mode.');
  }
}

let DATA, SIGNERS, SUB, PORT_OVERRIDE, PRINT_ONLY, DATA_REAL, LEDGER, STATE_DIR, OWNER_INBOX, CFG;
try {
  const parsed = parseArgs(process.argv);
  DATA = parsed.data;
  SIGNERS = parsed.signers;
  SUB = parsed.sub;
  PORT_OVERRIDE = parsed.portOverride;
  PRINT_ONLY = parsed.printOnly;
  if (!existsSync(DATA)) throw new Error(`Board directory does not exist: ${DATA}`);
  const stData = lstatSync(DATA);
  if (stData.isSymbolicLink() || !stData.isDirectory()) throw new Error(`Board directory must be a real directory: ${DATA}`);
  if (existsSync(SIGNERS)) assertPrivateFile(SIGNERS, 'allowed_signers');
  DATA_REAL = realpathSync(DATA);
  LEDGER = join(DATA, 'ledger');
  STATE_DIR = join(DATA, 'web');
  OWNER_INBOX = join(STATE_DIR, 'owner-inbox');
  if (!existsSync(LEDGER)) throw new Error('No ledger found in this board directory. Start `kanban` in this directory first.');
  if (lstatSync(LEDGER).isSymbolicLink() || !lstatSync(LEDGER).isFile()) {
    throw new Error('Refusing symbolic link or non-regular ledger.');
  }
  CFG = loadConfig(DATA, PORT_OVERRIDE);
  assertBoardDirPerms(DATA, CFG.allowAgentGroup);
} catch (err) {
  die(err?.message || String(err));
}

if (SUB === 'enrol') {
  try {
    const { token } = issueInvite({ directory: STATE_DIR, phone: false });
    const link = `${CFG.origin}/#enrol=${token}`;
    logOut(PRINT_ONLY ? link : `Desktop setup link (valid 15 minutes, treat as a secret):\n${link}\nSetup code: ${token}`);
    process.exit(0);
  } catch (err) {
    die(err?.message || String(err));
  }
}
if (SUB === 'pair-phone') {
  try {
    if (!CFG.phone) die('Phone access is not configured. Add phoneOrigin to web.json first.');
    const { token } = issueInvite({ directory: STATE_DIR, phone: true });
    const link = `${CFG.phone.origin}/#enrol=${token}`;
    logOut(PRINT_ONLY ? link : `Phone pairing link (valid 15 minutes, treat as a secret):\n${link}\nSetup code: ${token}`);
    process.exit(0);
  } catch (err) {
    die(err?.message || String(err));
  }
}
if (SUB === 'revoke') {
  try {
    revokeSessions(STATE_DIR);
    logOut('Revoked all active web sessions for this board. Clear site data in your browser after any suspected compromise.');
    process.exit(0);
  } catch (err) {
    die(err?.message || String(err));
  }
}
if (SUB) {
  die(`Unknown web subcommand: ${SUB}. Expected enrol, pair-phone, or revoke.`, 2);
}

function openRegularRo(path) {
  const fd = openSync(path, O_RDONLY | O_NOFOLLOW);
  try {
    const st = fstatSync(fd);
    checkLedger(st, lstatSync(DATA));
    return { fd, size: st.size };
  } catch (err) {
    try { closeSync(fd); } catch {}
    throw err;
  }
}

function ledgerSize() {
  if (!existsSync(LEDGER)) return 0;
  try {
    const { fd, size } = openRegularRo(LEDGER);
    closeSync(fd);
    return size;
  } catch {
    refuse(500, 'Refusing symlink or unreadable ledger.');
  }
}

function bytesFromLedger(from, to) {
  let opened;
  try { opened = openRegularRo(LEDGER); } catch { refuse(500, 'Refusing symlink or unreadable ledger.'); }
  const { fd } = opened;
  const buffer = Buffer.alloc(to - from);
  try { return buffer.subarray(0, readSync(fd, buffer, 0, buffer.length, from)); } finally { closeSync(fd); }
}

function readContextFile(key) {
  if (typeof key !== 'string' || !/^[\w.-]{1,120}$/.test(key) || key.startsWith('.')) return { found: false, sha: 'none', bytes: null };
  const ctxDir = join(DATA, 'context');
  if (!existsSync(ctxDir)) return { found: false, sha: 'none', bytes: null };
  const dirStat = lstatSync(ctxDir);
  if (dirStat.isSymbolicLink() || !dirStat.isDirectory()) return { found: false, sha: null, bytes: null };
  const file = join(ctxDir, `${key}.md`);
  if (!existsSync(file)) return { found: false, sha: 'none', bytes: null };
  let fd;
  try {
    fd = openSync(file, O_RDONLY | O_NOFOLLOW);
    const st = fstatSync(fd);
    if (!st.isFile() || st.size > MAX_CONTEXT) { closeSync(fd); return { found: false, sha: null, bytes: null }; }
    const real = realpathSync(file);
    if (!real.startsWith(`${DATA_REAL}${sep}context${sep}`)) { closeSync(fd); return { found: false, sha: null, bytes: null }; }
    const buf = Buffer.alloc(st.size);
    let off = 0;
    while (off < st.size) {
      const n = readSync(fd, buf, off, st.size - off, off);
      if (n <= 0) break;
      off += n;
    }
    closeSync(fd);
    if (off !== st.size) return { found: false, sha: null, bytes: null };
    const data = buf.subarray(0, off);
    if (data.includes(0)) return { found: false, sha: null, bytes: null };
    return { found: true, sha: createHash('sha256').update(data).digest('hex'), bytes: data };
  } catch {
    try { if (fd !== undefined) closeSync(fd); } catch {}
    return { found: false, sha: null, bytes: null };
  }
}

const contextHashOf = (key) => readContextFile(key).sha;

function answerWords(target, nonce, expires) {
  const info = readContextFile(target.key);
  if (!info.sha || info.sha !== target.contextHash) return '';
  const body = info.bytes ? new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(info.bytes) : '';
  return board.answer_text_bound(state, whole(target.qid), 'yes', info.sha, body, nonce, expires);
}

let state = board.start(), readTo = 0;
function catchUp() {
  const size = ledgerSize();
  if (size < readTo) { state = board.start(); readTo = 0; }
  if (size === readTo) return readTo;
  const bytes = bytesFromLedger(readTo, size), whole = bytes.lastIndexOf(10) + 1;
  if (whole) { state = board.feed(state, bytes.toString('utf8', 0, whole)); readTo += whole; }
  return readTo;
}

const newId = () => `web_${randomBytes(16).toString('hex')}`;
async function commit(eid, line) {
  let fd;
  try {
    ensurePrivateDir(STATE_DIR);
    fd = openSync(OWNER_INBOX, O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW, 0o600);
    const st = fstatSync(fd);
    if (!st.isFile() || st.nlink !== 1) refuse(500, 'Owner inbox must be a regular unlinked file.');
    if ((st.mode & 0o077) !== 0) chmodSync(OWNER_INBOX, 0o600);
    const payload = Buffer.from(`${line}\n`, 'utf8');
    let written = 0;
    while (written < payload.length) written += writeSync(fd, payload, written, payload.length - written);
  } catch (err) {
    if (err instanceof Refusal) throw err;
    refuse(500, 'Refusing symlink or unwritable owner inbox.');
  } finally {
    if (fd !== undefined) closeSync(fd);
  }
  for (const end = Date.now() + ANSWER_MS; Date.now() < end; await Bun.sleep(60)) {
    catchUp();
    const [result, reason] = board.outcome(state, eid).split('\t');
    if (result === 'ok' || result === 'held') return { result };
    if (reason === 'stale_revision') refuse(409, stale);
    if (reason === 'already_pending') refuse(409, 'Already pending. Review or withdraw the existing hold.');
    if (reason === 'card_changed' || reason === 'bad_context') {
      refuse(409, 'The card or its context changed while you were reading. Review it before trying again.');
    }
    if (result && (line.startsWith('answer\t') || line.startsWith('sig_answer\t') || line.startsWith('sig_answer_n\t'))) {
      const snapshot = JSON.parse(board.board_json(state));
      if (snapshot.stopped) refuse(409, 'The board is stopped. Answer was not accepted.');
      if (Math.max(Date.now(), snapshot.lastAt) >= snapshot.sunset) refuse(409, 'Authorization expired. Answer was not accepted.');
      if (reason === 'core_denied') refuse(409, 'Answer was not accepted. Review the question again.');
    }
    if (result) {
      const reasons = {
        needs_signature: 'This question requires an approval passkey signature.',
        question_not_open: 'This question is already closed.',
        bad_signature: 'Signature verification failed in the board writer.',
        not_running: 'Board authorization has expired.',
      };
      refuse(409, `Board writer refused: ${reasons[reason] ?? reason ?? result}`);
    }
  }
  refuse(504, 'The board writer did not respond in time. Status is unknown; inspect the card before retrying.');
}

const shortened = (words, most) => { const all = [...words]; return all.length > most ? `${all.slice(0, most - 1).join('')}…` : words; };
const cleanText = (value, most) => {
  if (typeof value !== 'string') refuse(400, 'Expected text.');
  if (invalidNote(value)) refuse(400, 'Text contains invalid control characters.');
  const clean = value.replace(/\r\n?/g, '\n').trim();
  if (!clean || [...clean].length > most) refuse(400, `Enter between 1 and ${most} characters.`);
  return clean;
};
const whole = (value) => (Number.isSafeInteger(value) && value >= 0 ? value : refuse(400, 'Invalid number.'));
const jobs = () => { catchUp(); return JSON.parse(board.board_json(state)).jobs; };
const named = (key) => {
  if (typeof key !== 'string' || !key) refuse(400, 'Missing card key.');
  return jobs().find((job) => job.key === key) ?? refuse(404, 'Card not found.');
};
const cards = cardActions({ named, refuse, newId, commit, contextHashOf });

const SHARED_JS = [
  'page/i18n.js', 'page/view.js', 'page/card.js', 'page/chart.js',
  'page/context.js', 'page/answers.js', 'page/signs.js', 'page/review.js', 'page/gen/board.mjs',
  '../flow/flow.mjs', '../flow/kernel.mjs', '../flow/attention/kernel.mjs',
  '../flow/trace/trace.mjs', '../flow/trace/kernel.mjs',
];
const asRoute = (file, type) => [`/${file.replace(/^\.\.\//, '')}`, [file, type]];
const DESKTOP_ASSETS = {
  '/': ['page/index.html', 'text/html; charset=utf-8'],
  '/page/style.css': ['page/style.css', 'text/css; charset=utf-8'],
  '/page/door.js': ['page/door.js', 'text/javascript; charset=utf-8'],
  '/icon.svg': ['page/icon.svg', 'image/svg+xml; charset=utf-8'],
  ...Object.fromEntries(SHARED_JS.map((file) => asRoute(file, 'text/javascript; charset=utf-8'))),
};
const PHONE_ASSETS = {
  '/': ['page/phone.html', 'text/html; charset=utf-8'],
  '/index.html': ['page/phone.html', 'text/html; charset=utf-8'],
  '/manifest.webmanifest': ['page/manifest.webmanifest', 'application/manifest+json; charset=utf-8'],
  '/sw.js': ['page/sw.js', 'text/javascript; charset=utf-8'],
  '/icon.svg': ['page/icon.svg', 'image/svg+xml; charset=utf-8'],
  '/icon-192.png': ['page/icon-192.png', 'image/png'],
  '/icon-512.png': ['page/icon-512.png', 'image/png'],
  '/apple-touch-icon.png': ['page/apple-touch-icon.png', 'image/png'],
  '/page/style.css': ['page/style.css', 'text/css; charset=utf-8'],
  '/page/phone.js': ['page/phone.js', 'text/javascript; charset=utf-8'],
  ...Object.fromEntries(SHARED_JS.map((file) => asRoute(file, 'text/javascript; charset=utf-8'))),
};

const editionOf = (table) => createHash('sha256')
  .update(Buffer.concat(Object.values(table).map(([file]) => readFileSync(join(HERE, file)))))
  .digest('hex').slice(0, 16);
const DESKTOP_EDITION = editionOf(DESKTOP_ASSETS);
const PHONE_EDITION = editionOf(PHONE_ASSETS);
const phoneWorker = readFileSync(join(HERE, 'page/sw.js'), 'utf8');
if (phoneWorker.split('__PHONE_EDITION__').length !== 2) throw new Error('Expected one phone edition placeholder');
const PHONE_SW_BODY = phoneWorker.replace('__PHONE_EDITION__', PHONE_EDITION);

const BASE_GUARD = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  'Cross-Origin-Opener-Policy': 'same-origin',
  'Cross-Origin-Resource-Policy': 'same-origin',
};
const DESKTOP_CSP = "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self' data:; worker-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";
const PHONE_CSP = "default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; img-src 'self' data:; manifest-src 'self'; worker-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'";

const listeners = new Set();
function revokeStreams(digest) {
  for (const item of [...listeners]) {
    if (item.digest === digest) item.close();
  }
}

let lastDesktop = '', lastPhone = '';
const newsFor = (edition) => JSON.stringify({ size: catchUp(), edition });
const pollTimer = setInterval(() => {
  if (!listeners.size) return;
  let dNow, pNow;
  try { dNow = newsFor(DESKTOP_EDITION); pNow = newsFor(PHONE_EDITION); } catch { return; }
  const beat = Date.now() % 15_000 <= POLL_MS;
  for (const item of [...listeners]) {
    if (!item.auth.isActive(item.digest)) { item.close(); continue; }
    const payload = item.phone ? pNow : dNow;
    const prev = item.phone ? lastPhone : lastDesktop;
    if (payload === prev && !beat) continue;
    item.send(`data: ${payload}\n\n`);
  }
  lastDesktop = dNow;
  lastPhone = pNow;
}, POLL_MS);
pollTimer.unref?.();

function events(request, server, phone, auth, session) {
  if (!hasRoom(listeners, phone, session.keyId)) {
    refuse(429, 'Too many open event streams.');
  }
  server.timeout(request, 0);
  let entry;
  return new Response(new ReadableStream({
    start(controller) {
      const encoder = new TextEncoder();
      let closed = false;
      entry = {
        phone,
        auth,
        keyId: session.keyId,
        digest: session.digest,
        close() {
          if (closed) return;
          closed = true;
          listeners.delete(entry);
          try { controller.close(); } catch {}
        },
        send(message) {
          if (closed) return;
          try { controller.enqueue(encoder.encode(message)); } catch { entry.close(); }
        },
      };
      listeners.add(entry);
      entry.send(`data: ${newsFor(phone ? PHONE_EDITION : DESKTOP_EDITION)}\n\n`);
    },
    cancel() { entry?.close(); },
  }), { headers: { 'Content-Type': 'text/event-stream; charset=utf-8', 'Cache-Control': 'no-store' } });
}

function readLedger(url) {
  const size = catchUp(), from = Number(url.searchParams.get('from') ?? 0);
  if (!Number.isSafeInteger(from) || from < 0 || from > size) return new Response(null, { status: 416 });
  return new Response(from === size ? '' : bytesFromLedger(from, size), {
    headers: { 'Content-Type': 'text/plain; charset=utf-8' },
  });
}

function readContext(url) {
  const key = url.searchParams.get('key') ?? '';
  const info = readContextFile(key);
  if (!info.found) {
    return new Response(null, {
      status: 204,
      headers: { 'X-Kanban-Context-Sha256': info.sha ?? 'invalid' },
    });
  }
  return new Response(info.bytes, {
    headers: { 'Content-Type': 'text/plain; charset=utf-8', 'X-Kanban-Context-Sha256': info.sha },
  });
}

async function parseJson(request) {
  const bodyStream = request.body;
  if (!bodyStream) refuse(400, 'Expected a JSON object.');
  const reader = bodyStream.getReader();
  const chunks = [];
  let total = 0;
  const deadline = Date.now() + BODY_TIMEOUT_MS;
  try {
    while (true) {
      const left = deadline - Date.now();
      if (left <= 0) refuse(408, 'Request body timed out.');
      let timer;
      const step = await Promise.race([
        reader.read(),
        new Promise((_, rej) => { timer = setTimeout(() => rej(new Refusal(408, 'Request body timed out.')), left); }),
      ]).finally(() => clearTimeout(timer));
      if (step.done) break;
      total += step.value.byteLength;
      if (total > MAX_BODY) refuse(413, 'Request body too large.');
      chunks.push(step.value);
    }
  } catch (err) {
    reader.cancel().catch(() => {});
    if (err instanceof Refusal) throw err;
    refuse(400, 'Expected a JSON object.');
  }
  let body;
  try { body = JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch { refuse(400, 'Expected a JSON object.'); }
  if (!body || typeof body !== 'object' || Array.isArray(body)) refuse(400, 'Expected a JSON object.');
  return body;
}

function isSameOriginFetch(request) {
  const site = request.headers.get('sec-fetch-site');
  return site === null || site === 'same-origin';
}

function isJsonContentType(request) {
  const ct = (request.headers.get('content-type') ?? '').split(';', 1)[0].trim().toLowerCase();
  return ct === 'application/json';
}

function createHandler({ auth, hostHeader, origin, assets, csp, phone, writes }) {
  const asks = {
    '/api/enrol/options': (body) => auth.registerOptions(body),
    '/api/enrol': (body) => {
      catchUp();
      const bid = JSON.parse(board.board_json(state)).boardId || '';
      return auth.register(body, bid);
    },
    '/api/login/options': () => auth.loginOptions(),
    '/api/login': (body, _session, request) => auth.login(body, request),
  };

  async function reply(request, server) {
    const url = new URL(request.url);
    const path = url.pathname;
    const hostOk = request.headers.get('host') === hostHeader;
    if (!hostOk) refuse(421, 'Misdirected request.');
    if (!phone && (request.headers.get('service-worker') === 'script' || path === '/sw.js')) {
      logErr(`SECURITY ALERT: desktop origin received Service Worker request for ${path}; returning 410 Gone and clearing site storage.`);
      return new Response('', {
        status: 410,
        headers: { 'Clear-Site-Data': '"storage", "cache"', 'Cache-Control': 'no-store' },
      });
    }
    if (request.method === 'GET' && path in assets) {
      const [file, type] = assets[path];
      const headers = { 'Content-Type': type };
      if (phone) {
        headers['Cache-Control'] = path === '/sw.js' ? 'no-cache' : 'public, max-age=0, must-revalidate';
        if (path === '/sw.js') {
          headers['Service-Worker-Allowed'] = '/';
          return new Response(PHONE_SW_BODY, { headers });
        }
      }
      return new Response(Bun.file(join(HERE, file)), { headers });
    }
    const fetchOk = isSameOriginFetch(request);
    if (path.startsWith('/api/') && !fetchOk) refuse(403, 'Cross-site request rejected.');
    const session = auth.sessionOf(request);
    if (request.method === 'GET' && path === '/api/me') return auth.state(session);
    if (request.method === 'GET' && path === '/api/ledger') {
      auth.checkRead({ hostOk, fetchOk, session });
      return readLedger(url);
    }
    if (request.method === 'GET' && path === '/api/context') {
      auth.checkRead({ hostOk, fetchOk, session });
      return readContext(url);
    }
    if (request.method === 'GET' && path === '/api/events') {
      auth.checkRead({ hostOk, fetchOk, session });
      return events(request, server, phone, auth, session);
    }
    if (request.method !== 'POST' || !(path in asks || path in writes)) refuse(404, 'Not found.');
    const originOk = request.headers.get('origin') === origin;
    if (!originOk) refuse(403, 'Cross-origin request rejected.');
    const jsonOk = isJsonContentType(request);
    if (path in writes) {
      if (!jsonOk) refuse(415, 'Expected Content-Type: application/json.');
      auth.checkWrite({ hostOk, originOk, fetchOk, jsonOk, session, request });
      return writes[path](await parseJson(request), session, request);
    }
    if (!jsonOk) refuse(415, 'Expected Content-Type: application/json.');
    return asks[path](await parseJson(request), session, request);
  }

  return async function handle(request, server) {
    let response;
    try {
      const result = await reply(request, server);
      response = result instanceof Response ? result : Response.json(result);
    } catch (error) {
      if (!(error instanceof Refusal)) {
        logErr(`${request.method} ${new URL(request.url).pathname}: ${error?.message || error}`);
      }
      const headers = error instanceof Refusal && error.extraHeaders ? error.extraHeaders : undefined;
      response = Response.json(
        { error: error instanceof Refusal ? error.message : 'Board server error. Action did not complete.' },
        { status: error instanceof Refusal ? error.status : 500, headers },
      );
    }
    for (const [name, value] of Object.entries(BASE_GUARD)) response.headers.set(name, value);
    response.headers.set('Content-Security-Policy', csp);
    if (!response.headers.has('Cache-Control')) response.headers.set('Cache-Control', 'no-store');
    return response;
  };
}

function loadOrCreateCookieSuffix(stateDir) {
  ensurePrivateDir(stateDir);
  const p = join(stateDir, 'cookie-suffix');
  if (existsSync(p)) {
    assertPrivateFile(p, 'cookie-suffix');
    const v = readFileSync(p, 'utf8').trim();
    if (/^[0-9a-f]{16}$/.test(v)) return v;
  }
  const suffix = randomBytes(8).toString('hex');
  const fd = openSync(p, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, 0o600);
  try { writeSync(fd, `${suffix}\n`); } finally { closeSync(fd); }
  chmodSync(p, 0o600);
  return suffix;
}

let desktopAuth;
try {
  const cookieSuffix = CFG.tls ? '' : `_${loadOrCreateCookieSuffix(STATE_DIR)}`;
  desktopAuth = account({
    directory: STATE_DIR,
    signers: SIGNERS,
    origin: CFG.origin,
    phone: false,
    cookieName: `${CFG.tls ? '__Host-' : ''}rex_kanban_local_${CFG.port}${cookieSuffix}`,
    principal: CFG.principal,
    onRevoke: revokeStreams,
  });
} catch (err) {
  die(err?.message || String(err));
}

async function handleCancelPending(target) {
  const holdEid = typeof target?.holdEid === 'string' ? target.holdEid.trim() : '';
  if (!/^[\w.-]{1,120}$/.test(holdEid)) refuse(400, 'Invalid pending approval id.');
  const eid = newId();
  await commit(eid, board.hold_cancel_line(eid, holdEid, 'cancelled_from_web'));
  logOut(`Pending web approval withdrawn: ${holdEid}`);
  return { ok: true };
}

const desktopWrites = {
  '/api/logout': (_, session) => desktopAuth.logout(session),
  '/api/seen': (target) => cards.writes['/api/seen'](legacyRead(target, named)),
  '/api/dismiss': (target) => cards.writes['/api/dismiss'](target),
  '/api/answer': (target) => cards.writes['/api/answer'](target),
  '/api/cancel-pending': (target) => handleCancelPending(target),
  '/api/stop': async () => {
    const eid = newId();
    await commit(eid, board.stop_line(eid));
    logOut('Board stopped by owner from desktop web.');
    return { ok: true };
  },
  '/api/job': async ({ words, about }) => {
    const asked = cleanText(words, 2000), eid = newId();
    const first = shortened(asked.split('\n')[0], 48);
    const parent = about ? named(about) : null;
    const key = `web-${Date.now().toString(36)}-${randomBytes(3).toString('hex')}`;
    const title = parent ? `${first} (${shortened(parent.name || parent.key, 24)})` : first;
    await commit(eid, board.note_line(eid, key, title, parent ? parent.key : '', 'Posted from web', asked));
    return { key };
  },
  '/api/sign/options': (target, session) => {
    const { days, resume, resetClock } = target;
    catchUp();
    const snapshot = JSON.parse(board.board_json(state));
    if (!snapshot.boardId) refuse(409, 'Board identity not initialized yet. Start the writer.');
    if (resume === true) {
      if (!snapshot.stopped || !snapshot.stopLine) refuse(409, 'The board is not stopped.');
      const issued = desktopAuth.approvalOptions(
        session,
        (nonce, expires) => board.resume_text_bound(state, nonce, expires),
        { board: snapshot.boardId, op: 'resume', stopLine: snapshot.stopLine, title: 'Resume board' },
      );
      logOut(`Approval challenge issued: resume board (stop line ${snapshot.stopLine})`);
      return { words: issued.words, options: issued.options };
    }
    if (resetClock !== undefined) {
      const targetMs = whole(resetClock);
      if (!validClock(targetMs)) refuse(400, 'Clock value is outside the board timestamp range.');
      const issued = desktopAuth.approvalOptions(
        session,
        (nonce, expires) => board.clock_reset_text_bound(state, targetMs, nonce, expires),
        { board: snapshot.boardId, op: 'reset-clock', targetMs, title: 'Reset board clock' },
      );
      logOut(`Approval challenge issued: reset board clock to ${targetMs}`);
      return { words: issued.words, options: issued.options };
    }
    if (days !== undefined) {
      const sunset = Date.now() + Math.min(Math.max(1, whole(days)), 90) * 24 * HOUR;
      const issued = desktopAuth.approvalOptions(
        session,
        (nonce, expires) => board.renew_text_bound(state, sunset, nonce, expires),
        { board: snapshot.boardId, op: 'renew', sunset, title: 'Renew board authorization' },
      );
      logOut(`Approval challenge issued: renew board authorization until ${new Date(sunset).toISOString()}`);
      return { words: issued.words, options: issued.options };
    }
    const { job, q, contextHash } = cards.questionAt(target);
    if (!maySignAnswer({
      stopped: Boolean(snapshot.stopped),
      now: Date.now(),
      lastAt: snapshot.lastAt,
      sunset: snapshot.sunset,
    })) {
      refuse(409, snapshot.stopped
        ? 'The board is stopped. Approval cannot be signed.'
        : 'Authorization expired. Renew before approving.');
    }
    const issued = desktopAuth.approvalOptions(
      session,
      (nonce, expires) => answerWords({ key: job.key, qid: q.qid, contextHash }, nonce, expires),
      {
        board: snapshot.boardId,
        op: 'answer',
        key: job.key,
        qid: q.qid,
        seal: q.seal,
        revision: job.revision,
        contextHash,
        title: q.title,
        jobName: job.name || job.key,
      },
    );
    logOut(`Approval challenge issued: #${q.qid} [${job.name || job.key}] "${q.title}" (seal ${q.seal}, rev ${job.revision})`);
    return { words: issued.words, options: issued.options };
  },
  '/api/sign': async (body, session) => {
    catchUp();
    const snapshot = JSON.parse(board.board_json(state));
    if (!snapshot.boardId) refuse(409, 'Board identity not initialized yet.');
    const { file, issuedFile, detail } = desktopAuth.verifyApproval(session, body, snapshot.boardId, (d) => {
      if (d.op === 'renew') return board.renew_text_bound(state, d.sunset, d.nonce, d.expires);
      if (d.op === 'resume') {
        if (!snapshot.stopped || snapshot.stopLine !== d.stopLine) return '';
        return board.resume_text_bound(state, d.nonce, d.expires);
      }
      if (d.op === 'reset-clock') return board.clock_reset_text_bound(state, d.targetMs, d.nonce, d.expires);
      if (!maySignAnswer({
        stopped: Boolean(snapshot.stopped),
        now: Date.now(),
        lastAt: snapshot.lastAt,
        sunset: snapshot.sunset,
      })) return '';
      const job = snapshot.jobs.find((j) => j.key === d.key);
      const q = job?.question;
      const liveHash = job ? contextHashOf(job.key) : null;
      if (!q || !liveHash || !board.matches_view_str(d.qid, q.qid, d.seal, q.seal, d.revision, job.revision, d.contextHash, liveHash)) {
        return '';
      }
      return answerWords(d, d.nonce, d.expires);
    });
    const eid = detail.nonce;
    try {
      let line;
      if (detail.op === 'renew') {
        line = board.signed_renew_bound_line(eid, detail.sunset, detail.expires, file);
      } else if (detail.op === 'resume') {
        line = board.signed_resume_bound_line(eid, detail.stopLine, detail.expires, file);
      } else if (detail.op === 'reset-clock') {
        line = board.signed_clock_reset_bound_line(eid, detail.targetMs, detail.expires, file);
      } else {
        line = board.signed_answer_bound_line(eid, detail.qid, detail.revision, detail.expires, 'yes', file);
      }
      const res = await commit(eid, line);
      if (detail.op === 'answer') {
        logOut(`Signed approval submitted (held by writer for review): #${detail.qid} [${detail.jobName}] "${detail.title}"`);
        return { held: res.result === 'held', holdEid: eid, op: 'answer', qid: detail.qid };
      }
      if (detail.op === 'renew') {
        logOut(`Signed renewal submitted (held by writer for review): until ${new Date(detail.sunset).toISOString()}`);
      } else if (detail.op === 'resume') {
        logOut(`Signed resume submitted (held by writer for review): stop line ${detail.stopLine}`);
      } else {
        logOut(`Signed clock reset submitted (held by writer for review): target ${detail.targetMs}`);
      }
      return { held: res.result === 'held', holdEid: eid, op: detail.op, qid: 0 };
    } finally {
      rmSync(file, { force: true });
      if (issuedFile) rmSync(issuedFile, { force: true });
    }
  },
};

const SERVER_LOCK_PATH = join(STATE_DIR, 'server.lock');
let serverLockFd = -1;
function acquireServerLock() {
  if (!libc) throw new Error('System flock(2) is unavailable; cannot acquire exclusive web server lock.');
  ensurePrivateDir(STATE_DIR);
  if (existsSync(SERVER_LOCK_PATH)) assertPrivateFile(SERVER_LOCK_PATH, 'server.lock');
  const fd = openSync(SERVER_LOCK_PATH, O_RDWR | O_CREAT | O_NOFOLLOW, 0o600);
  try {
    const st = fstatSync(fd);
    if (!st.isFile() || st.nlink !== 1) throw new Error('server.lock must be a regular unlinked file.');
    if ((st.mode & 0o077) !== 0) chmodSync(SERVER_LOCK_PATH, 0o600);
    const rc = libc.symbols.flock(fd, 6);
    if (rc !== 0) {
      closeSync(fd);
      return false;
    }
    serverLockFd = fd;
    return true;
  } catch (err) {
    try { closeSync(fd); } catch {}
    throw err;
  }
}

function checkGateEvidence() {
  try {
    const receiptPath = join(HERE, 'gate/receipts/general.json');
    const wasmPath = join(HERE, 'gate/compiled/wasm/index.wasm');
    const stR = lstatSync(receiptPath), stW = lstatSync(wasmPath);
    if (stR.isSymbolicLink() || !stR.isFile() || stW.isSymbolicLink() || !stW.isFile()) return false;
    const rec = JSON.parse(readFileSync(receiptPath, 'utf8'));
    return rec?.status === 'passed' && Array.isArray(rec?.coverage) && rec.coverage.length > 0;
  } catch {
    return false;
  }
}

try {
  ensurePrivateDir(STATE_DIR);
  if (existsSync(join(DATA, 'web.json'))) assertPrivateFile(join(DATA, 'web.json'), 'web.json');
  if (existsSync(SIGNERS)) assertPrivateFile(SIGNERS, 'allowed_signers');
  if (!checkGateEvidence()) throw new Error('web gate verification receipts are missing or invalid.');
  if (!acquireServerLock()) throw new Error(`another kanban web server is already running for ${DATA}.`);
} catch (err) {
  die(err?.message || String(err));
}

const servers = [];
function bindLoopback(port, fetch, tls = null) {
  const bound = [];
  const opts = tls ? { tls } : {};
  try {
    bound.push(Bun.serve({
      hostname: '127.0.0.1',
      port,
      idleTimeout: 10,
      maxRequestBodySize: MAX_BODY,
      ...opts,
      fetch,
    }));
  } catch (err) {
    for (const s of servers) s.stop(true);
    die(`could not bind IPv4 loopback port ${port} (${err.message}).`);
  }
  try {
    bound.push(Bun.serve({
      hostname: '::1',
      port,
      idleTimeout: 10,
      maxRequestBodySize: MAX_BODY,
      ...opts,
      fetch,
    }));
  } catch (err) {
    const code = err?.code ?? '';
    if (code === 'EAFNOSUPPORT' || code === 'EADDRNOTAVAIL') {
      logErr(`Warning: IPv6 loopback [::1] unavailable (${code}); bound IPv4 loopback port ${port} only.`);
    } else {
      for (const s of bound) s.stop(true);
      for (const s of servers) s.stop(true);
      die(`[::1]:${port} is already in use (${err.message}).`);
    }
  }
  servers.push(...bound);
}

bindLoopback(CFG.port, createHandler({
  auth: desktopAuth,
  hostHeader: CFG.hostHeader,
  origin: CFG.origin,
  assets: DESKTOP_ASSETS,
  csp: DESKTOP_CSP,
  phone: false,
  writes: desktopWrites,
}), CFG.tls);

let phoneAuth = null;
if (CFG.phone) {
  try {
    phoneAuth = account({
      directory: STATE_DIR,
      signers: SIGNERS,
      origin: CFG.phone.origin,
      phone: true,
      cookieName: '__Host-rex_kanban_phone_socket',
      principal: CFG.principal,
      onRevoke: revokeStreams,
    });
  } catch (err) {
    for (const s of servers) s.stop(true);
    die(err?.message || String(err));
  }
  const phoneWrites = {
    '/api/logout': (_, session) => phoneAuth.logout(session),
    '/api/seen': (target) => cards.writes['/api/seen'](legacyRead(target, named)),
    '/api/cancel-pending': (target) => handleCancelPending(target),
    '/api/note': async ({ words, about }) => {
      if (typeof about !== 'string' || !about) refuse(400, 'Phone notes must target an existing card.');
      const parent = named(about);
      const asked = cleanText(words, 2000), eid = newId();
      const first = shortened(asked.split('\n')[0], 48);
      const key = `phone-${Date.now().toString(36)}-${randomBytes(3).toString('hex')}`;
      const title = `${first} (${shortened(parent.name || parent.key, 24)})`;
      await commit(eid, board.note_line(eid, key, title, parent.key, 'Note from phone', asked));
      return { key };
    },
  };
  servers.push(listenPhone(CFG.phone.socket, createHandler({
    auth: phoneAuth,
    hostHeader: CFG.phone.host,
    origin: CFG.phone.origin,
    assets: PHONE_ASSETS,
    csp: PHONE_CSP,
    phone: true,
    writes: phoneWrites,
  }), MAX_BODY));
}

const ACTIVE_ORIGIN_PATH = join(STATE_DIR, 'active-origin');
try {
  const fd = openSync(ACTIVE_ORIGIN_PATH, O_WRONLY | O_CREAT | O_TRUNC | O_NOFOLLOW, 0o600);
  try { writeSync(fd, `${CFG.origin}\n`); } finally { closeSync(fd); }
  chmodSync(ACTIVE_ORIGIN_PATH, 0o600);
} catch {}

let firstLink = '';
if (desktopAuth.needsInitialEnrol() && !desktopAuth.hasInvite()) {
  const { token } = issueInvite({ directory: STATE_DIR, phone: false });
  firstLink = `${CFG.origin}/#enrol=${token}`;
}

logOut(`Desktop board: ${CFG.origin} (listening on 127.0.0.1:${CFG.port} and [::1]:${CFG.port}${CFG.tls ? ', TLS' : ''})`);
if (CFG.phone) {
  logOut(`Phone PWA proxy target: unix:${CFG.phone.socket} (expecting ${CFG.phone.origin})`);
}
if (firstLink) {
  logOut(`First-time setup link (valid 15 minutes, treat as a secret):\n${firstLink}`);
}

const shutdown = () => {
  clearInterval(pollTimer);
  for (const item of [...listeners]) item.close();
  desktopAuth.close();
  phoneAuth?.close();
  try { rmSync(ACTIVE_ORIGIN_PATH, { force: true }); } catch {}
  for (const srv of servers) srv.stop(true);
  if (serverLockFd >= 0) {
    try { closeSync(serverLockFd); } catch {}
    serverLockFd = -1;
  }
  process.exit(0);
};
process.on('SIGINT', shutdown);
process.on('SIGTERM', shutdown);
