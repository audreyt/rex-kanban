// SPDX-License-Identifier: CC0-1.0
import { makeRoom } from './resources.mjs';
import { createHash, createHmac, randomBytes, timingSafeEqual } from 'node:crypto';
import {
  appendFileSync, chmodSync, constants, existsSync, lstatSync, mkdirSync,
  readdirSync, readFileSync, renameSync, rmSync, writeFileSync,
} from 'node:fs';
import { dirname, join } from 'node:path';
import {
  b64url, challengeFor, checkClient, readAuthData, readRegistration,
  signatureHolds, signerLine, toSshSignature, unb64url,
} from './passkey.mjs';
import {
  admit, inTime, inviteOk, mintOwner, mintStranger, newDualStore,
  restartDualStore, spendInviteRole, takeOwner, takeStranger, webauthnFlagsValid,
} from './gate/gate.mjs';

const HOUR = 3_600_000;
const LIFE = 12 * HOUR;
const IDLE = 4 * HOUR;
const CHALLENGE_MS = 120_000;
const INVITE_MS = 15 * 60_000;
const STRANGER_CAP = 64;
const OWNER_CAP = 128;
const SPENT_LOGIN_CAP = 512;
const BAD_INVITE_BURST = 24;
const BAD_INVITE_REFILL_PER_SEC = 4;
const { O_NOFOLLOW, O_APPEND, O_CREAT, O_WRONLY } = constants;

export class Refusal extends Error {
  constructor(status, message, extraHeaders = null) {
    super(message);
    this.status = status;
    this.extraHeaders = extraHeaders;
  }
}

export const refuse = (status, message, extraHeaders = null) => { throw new Refusal(status, message, extraHeaders); };
export const random = () => b64url(randomBytes(32));
export const same = (a, b) => {
  const [x, y] = [Buffer.from(String(a)), Buffer.from(String(b))];
  return x.length === y.length && timingSafeEqual(x, y);
};

export function assertPrivateFile(path, label = path) {
  if (!existsSync(path)) return;
  const st = lstatSync(path);
  if (st.uid !== process.geteuid()) throw new Error(`Unexpected owner: ${label}`);
  if (st.isSymbolicLink()) throw new Error(`Refusing symbolic link: ${label}`);
  if (!st.isFile() || st.nlink !== 1) throw new Error(`Refusing non-regular or hardlinked file: ${label}`);
  if ((st.mode & 0o077) !== 0) {
    throw new Error(`Refusing insecure permissions on ${label} (mode ${(st.mode & 0o777).toString(8)}); run chmod 600.`);
  }
}

export function ensurePrivateDir(path) {
  if (existsSync(path)) {
    const st = lstatSync(path);
    if (st.uid !== process.geteuid()) throw new Error(`Unexpected directory owner: ${path}`);
    if (st.isSymbolicLink()) throw new Error(`Refusing symbolic link: ${path}`);
    if (!st.isDirectory()) throw new Error(`Expected directory: ${path}`);
    if ((st.mode & 0o077) !== 0) {
      throw new Error(`Refusing insecure permissions on ${path} (mode ${(st.mode & 0o777).toString(8)}); run chmod 700.`);
    }
    return;
  }
  mkdirSync(path, { recursive: true, mode: 0o700 });
  chmodSync(path, 0o700);
}

function readJson(path, fallback) {
  if (!existsSync(path)) return fallback;
  assertPrivateFile(path);
  return JSON.parse(readFileSync(path, 'utf8'));
}

function writePrivate(path, text) {
  assertPrivateFile(path);
  const tmp = `${path}.${randomBytes(8).toString('hex')}.new`;
  writeFileSync(tmp, text, { mode: 0o600, flag: 'wx' });
  try {
    chmodSync(tmp, 0o600);
    renameSync(tmp, path);
  } catch (error) {
    rmSync(tmp, { force: true });
    throw error;
  }
}

const hashed = (sid) => createHash('sha256').update(String(sid ?? '')).digest('hex');
const descriptor = ({ id }) => ({ type: 'public-key', id });

export function issueInvite({ directory, phone }) {
  process.umask(0o077);
  ensurePrivateDir(directory);
  const prefix = phone ? 'phone' : 'local';
  const invitePath = join(directory, `${prefix}-invite.json`);
  const token = random();
  const now = Date.now();
  const mask = { login: true, approve: !phone };
  writePrivate(invitePath, JSON.stringify({ token, born: now, ttl: INVITE_MS, until: now + INVITE_MS, mask }, null, 1));
  return { token, until: now + INVITE_MS, path: invitePath };
}

export function revokeSessions(directory) {
  process.umask(0o077);
  ensurePrivateDir(directory);
  for (const name of ['local-sessions.json', 'phone-sessions.json']) {
    const p = join(directory, name);
    if (existsSync(p)) {
      assertPrivateFile(p, name);
      rmSync(p, { force: true });
    }
  }
  writePrivate(join(directory, 'revoked-at'), `${random()}\n`);
}

export function account({ directory, signers, origin, phone, cookieName, principal = 'owner', onRevoke = null }) {
  process.umask(0o077);
  ensurePrivateDir(directory);
  if (existsSync(signers)) assertPrivateFile(signers, 'allowed_signers');
  const url = new URL(origin);
  const rpId = url.hostname;
  const prefix = phone ? 'phone' : 'local';
  const roles = phone ? ['login'] : ['login', 'approve'];
  const keysPath = join(directory, `${prefix}-keys.json`);
  const invitePath = join(directory, `${prefix}-invite.json`);
  const legacySessionsPath = join(directory, `${prefix}-sessions.json`);
  const revokedPath = join(directory, 'revoked-at');
  const signedDir = join(directory, 'signed');

  if (existsSync(legacySessionsPath)) {
    try {
      assertPrivateFile(legacySessionsPath, `${prefix}-sessions.json`);
      rmSync(legacySessionsPath, { force: true });
    } catch {}
  }

  function loadRevEpoch() {
    if (!existsSync(revokedPath)) return '';
    assertPrivateFile(revokedPath, 'revoked-at');
    return readFileSync(revokedPath, 'utf8').trim();
  }

  function loadKeys() {
    const list = readJson(keysPath, []);
    if (!Array.isArray(list)) throw new Error(`Corrupt key file: ${keysPath}`);
    for (const item of list) {
      if (item.origin !== origin) {
        throw new Error(`Configured ${prefix} origin (${origin}) differs from enrolled origin (${item.origin}).`);
      }
      if (!roles.includes(item.kind)) {
        throw new Error(`Unexpected ${prefix} credential role: ${item.kind}`);
      }
    }
    return list;
  }

  let keyList = loadKeys();
  let revEpoch = loadRevEpoch();
  const statStamp = (p) => {
    if (!existsSync(p)) return 'missing';
    const st = lstatSync(p);
    return `${st.ino}:${st.size}:${st.mtimeMs}`;
  };
  const currentStamp = () => `${statStamp(keysPath)}|${statStamp(revokedPath)}`;
  let keyStamp = currentStamp();

  const sessions = new Map();
  let dual = newDualStore();
  const strangerMeta = new Map();
  const ownerMeta = new Map();
  let loginHmacKey = randomBytes(32);
  const spentLogins = new Map();

  let badInviteTokens = BAD_INVITE_BURST;
  let badInviteAt = Date.now();
  function takeBadInviteRateToken() {
    const now = Date.now();
    if (now > badInviteAt) {
      badInviteTokens = Math.min(BAD_INVITE_BURST, badInviteTokens + ((now - badInviteAt) / 1000) * BAD_INVITE_REFILL_PER_SEC);
      badInviteAt = now;
    } else if (now < badInviteAt) {
      badInviteAt = now;
    }
    if (badInviteTokens < 1) {
      refuse(429, 'Too many invalid setup link attempts. Wait a moment and try again.', { 'Retry-After': '1' });
    }
    badInviteTokens -= 1;
  }

  function clearIssuedNonceFiles() {
    if (!existsSync(signedDir)) return;
    try {
      for (const name of readdirSync(signedDir)) {
        if (name.endsWith('.issued')) {
          try { rmSync(join(signedDir, name), { force: true }); } catch {}
        }
      }
    } catch {}
  }
  clearIssuedNonceFiles();

  function syncKeys() {
    const nextStamp = currentStamp();
    if (nextStamp === keyStamp) return;
    keyStamp = nextStamp;
    const prevRev = revEpoch;
    try {
      keyList = loadKeys();
    } catch {
      keyList = [];
    }
    try {
      revEpoch = loadRevEpoch();
    } catch {
      revEpoch = 'corrupt';
    }
    if (revEpoch !== prevRev) {
      dual = restartDualStore(dual);
      strangerMeta.clear();
      ownerMeta.clear();
      loginHmacKey = randomBytes(32);
      spentLogins.clear();
      clearIssuedNonceFiles();
    }
    const now = Date.now();
    for (const [digest, item] of sessions) {
      if (!admit({ now, born: item.born, seen: item.seen, life: LIFE, idle: IDLE, keyLive: isKeyLive(item) })) {
        sessions.delete(digest);
        onRevoke?.(digest);
      }
    }
  }

  const keysOf = (kind) => keyList.filter((item) => item.kind === kind);
  const isKeyLive = (session) => Boolean(session?.keyId) &&
    keysOf('login').some((item) => item.id === session.keyId) &&
    (!revEpoch || session.revEpoch === revEpoch);
  const boardId = () => keyList.find((item) => item.board)?.board ?? '';

  function pruneMeta(meta, now) {
    for (const [id, item] of meta) {
      if (now < item.at || now - item.at >= CHALLENGE_MS) {
        if (item.issuedFile) {
          try { rmSync(item.issuedFile, { force: true }); } catch {}
        }
        meta.delete(id);
      }
    }
  }

  function pruneSpentLogins(now) {
    for (const [nonce, born] of spentLogins) {
      if (!inTime({ now, born, ttl: CHALLENGE_MS })) spentLogins.delete(nonce);
    }
    while (spentLogins.size >= SPENT_LOGIN_CAP) {
      const oldest = spentLogins.keys().next().value;
      if (oldest === undefined) break;
      spentLogins.delete(oldest);
    }
  }

  function mintStatelessLogin() {
    const born = Date.now();
    const nonce = b64url(randomBytes(16));
    const mac = b64url(
      createHmac('sha256', loginHmacKey)
        .update(`login|${origin}|${born}|${nonce}`)
        .digest()
        .subarray(0, 16),
    );
    const ask = `${born}.${nonce}.${mac}`;
    const challenge = b64url(createHash('sha256').update(ask).digest());
    return { ask, challenge };
  }

  function verifyStatelessLogin(body) {
    syncKeys();
    if (!body || typeof body !== 'object' || typeof body.ask !== 'string') {
      refuse(400, 'Invalid request body.');
    }
    const parts = body.ask.split('.');
    if (parts.length !== 3 || !/^\d{1,16}$/.test(parts[0]) || !/^[\w-]{16,64}$/.test(parts[1]) || !/^[\w-]{16,64}$/.test(parts[2])) {
      refuse(403, 'Passkey verification failed. Try again.');
    }
    const born = Number(parts[0]);
    const nonce = parts[1];
    const mac = parts[2];
    const now = Date.now();
    const expectedMac = b64url(
      createHmac('sha256', loginHmacKey)
        .update(`login|${origin}|${born}|${nonce}`)
        .digest()
        .subarray(0, 16),
    );
    const macOk = same(mac, expectedMac);
    const timeOk = inTime({ now, born, ttl: CHALLENGE_MS });
    const expectedChallenge = b64url(createHash('sha256').update(body.ask).digest());
    const key = keysOf('login').find((item) => item.id === body.id);
    let authData, clientData, signature, flags = 0, hasTrailing = false, originOk = false, signatureOk = false;
    try {
      authData = unb64url(body.authData);
      clientData = unb64url(body.clientData);
      signature = unb64url(body.signature);
      const parsedAuth = readAuthData(authData);
      flags = parsedAuth.flags;
      hasTrailing = parsedAuth.rest.length > 0;
      if (macOk && timeOk) {
        checkClient(clientData, 'webauthn.get', origin, expectedChallenge);
        originOk = true;
      }
      signatureOk = Boolean(key) && signatureHolds({ point: key.point, rpId, authData, clientData, signature });
    } catch {
      originOk = false;
      signatureOk = false;
    }
    if (!macOk || !timeOk || !originOk || !key || !signatureOk) {
      refuse(403, 'Passkey verification failed. Try again.');
    }
    // Replay check runs ONLY after the cryptographic passkey signature verifies,
    // so unauthenticated floods can never fill or evict the replay table, while
    // a signed-but-flag-invalid assertion still consumes its one-time ask.
    pruneSpentLogins(now);
    if (spentLogins.has(nonce)) {
      refuse(403, 'Passkey verification failed. Try again.');
    }
    spentLogins.set(nonce, born);
    if (!webauthnFlagsValid({ flags, hasTrailing })) {
      refuse(403, 'Passkey verification failed. Try again.');
    }
    return { key };
  }

  function askStranger(purpose, detail = {}) {
    const now = Date.now();
    pruneMeta(strangerMeta, now);
    const id = random();
    const board = detail.board || boardId() || 'pending';
    const nonce = detail.nonce ?? id;
    const challenge = detail.challenge ?? id;
    dual = mintStranger(dual, { id, board, purpose, nonce, now, ttl: CHALLENGE_MS, cap: STRANGER_CAP });
    while (strangerMeta.size >= STRANGER_CAP) {
      const oldest = strangerMeta.keys().next().value;
      if (oldest === undefined) break;
      strangerMeta.delete(oldest);
    }
    strangerMeta.set(id, { ...detail, at: now, board, purpose, nonce, challenge });
    return { ask: id, challenge };
  }

  function askOwner(purpose, detail = {}) {
    const now = Date.now();
    pruneMeta(ownerMeta, now);
    if (ownerMeta.size >= OWNER_CAP) refuse(429, 'Too many pending approval requests. Try again shortly.');
    const id = random();
    const board = detail.board || boardId() || 'pending';
    const nonce = detail.nonce ?? id;
    const challenge = detail.challenge ?? id;
    dual = mintOwner(dual, { id, board, purpose, nonce, now, ttl: CHALLENGE_MS, cap: OWNER_CAP });
    ownerMeta.set(id, { ...detail, at: now, board, purpose, nonce, challenge });
    return { ask: id, challenge };
  }

  function answered(which, purpose, id, expectedNonce = null, expectedBoard = null) {
    const meta = which === 'owner' ? ownerMeta : strangerMeta;
    const takeFn = which === 'owner' ? takeOwner : takeStranger;
    const askId = typeof id === 'string' && id ? id : '';
    const detail = askId ? meta.get(askId) : undefined;
    const board = expectedBoard ?? (boardId() || 'pending');
    const nonce = which === 'owner' ? expectedNonce : askId;
    if (typeof nonce !== 'string' || !nonce) return { ok: false, detail };
    const taken = askId
      ? takeFn(dual, { id: askId, board, purpose, nonce, now: Date.now(), ttl: CHALLENGE_MS })
      : { ok: false, store: dual };
    dual = taken.store;
    return {
      ok: taken.ok && Boolean(detail) && detail.purpose === purpose && detail.nonce === nonce && detail.board === board,
      detail,
    };
  }

  function activeInvite() {
    const inv = readJson(invitePath, null);
    if (!inv || typeof inv.token !== 'string' || !Number.isSafeInteger(inv.born) ||
        !Number.isSafeInteger(inv.ttl) || inv.ttl <= 0 || inv.ttl > INVITE_MS ||
        !Number.isSafeInteger(inv.until) || Date.now() >= inv.until ||
        !inv.mask || typeof inv.mask.login !== 'boolean' || typeof inv.mask.approve !== 'boolean') {
      return null;
    }
    return inv;
  }

  function checkInvite(token, kind) {
    if (!roles.includes(kind)) refuse(400, 'Unknown passkey role.');
    const inv = activeInvite();
    if (!inv || !same(token ?? '', inv.token) ||
        !inviteOk({ now: Date.now(), born: inv.born, ttl: inv.ttl, mask: inv.mask, kind })) {
      takeBadInviteRateToken();
      refuse(403, 'Setup link expired or invalid. Generate a new one in the terminal.');
    }
    if (kind === 'approve' && !keysOf('login').length) {
      refuse(403, 'Enroll the login passkey before the approval passkey.');
    }
    return inv;
  }

  function sidsOf(request) {
    const header = request?.headers?.get('cookie') ?? '';
    const found = [];
    for (const pair of header.split(/;\s*/)) {
      if (pair.startsWith(`${cookieName}=`)) {
        const val = pair.slice(cookieName.length + 1);
        if (val) found.push(val);
      }
    }
    return found;
  }

  function isActive(digest) {
    syncKeys();
    if (!digest) return false;
    const session = sessions.get(digest);
    const now = Date.now();
    if (!session || !admit({ now, born: session.born, seen: session.seen, life: LIFE, idle: IDLE, keyLive: isKeyLive(session) })) {
      if (session) { sessions.delete(digest); onRevoke?.(digest); }
      return false;
    }
    return true;
  }

  function sessionOf(request) {
    syncKeys();
    const sids = sidsOf(request);
    if (!sids.length) return null;
    const headerKey = request.headers.get('x-kanban-key') ?? '';
    const now = Date.now();
    for (const sid of sids) {
      const digest = hashed(sid);
      const session = sessions.get(digest);
      if (!session) continue;
      if (!admit({ now, born: session.born, seen: session.seen, life: LIFE, idle: IDLE, keyLive: isKeyLive(session) })) {
        sessions.delete(digest);
        onRevoke?.(digest);
        continue;
      }
      const keyOk = Boolean(session.keyHash) && Boolean(headerKey) && same(hashed(headerKey), session.keyHash);
      if (!keyOk) continue;
      session.seen = now;
      return { ...session, digest, keyOk };
    }
    return null;
  }

  function checkRead({ hostOk, fetchOk, session }) {
    if (!hostOk || !fetchOk || !session || !session.keyOk) {
      refuse(401, 'Sign in required.');
    }
  }

  function checkWrite({ hostOk, originOk, fetchOk, jsonOk, session, request }) {
    const tokenOk = Boolean(session) && same(request.headers.get('x-kanban-token') ?? '', session.token);
    if (!hostOk || !originOk || !fetchOk || !jsonOk || !session || !session.keyOk || !tokenOk) {
      refuse(401, 'Session expired or missing request token. Sign in again.');
    }
  }

  function passes(which, purpose, kind, body, expectedSessionDigest = null, expectedBoard = null) {
    syncKeys();
    if (!body || typeof body !== 'object') refuse(400, 'Invalid request body.');
    const { ok: challengeOk, detail } = answered(which, purpose, body.ask, body.nonce, expectedBoard);
    const bindingOk = expectedSessionDigest === null || detail?.sessionDigest === expectedSessionDigest;
    const key = keysOf(kind).find((item) => item.id === body.id);
    let authData, clientData, signature, flags = 0, hasTrailing = false, originOk = false, signatureOk = false;
    try {
      authData = unb64url(body.authData);
      clientData = unb64url(body.clientData);
      signature = unb64url(body.signature);
      const parsedAuth = readAuthData(authData);
      flags = parsedAuth.flags;
      hasTrailing = parsedAuth.rest.length > 0;
      if (challengeOk && bindingOk && detail?.challenge) {
        checkClient(clientData, 'webauthn.get', origin, detail.challenge);
        originOk = true;
      }
      signatureOk = Boolean(key) && signatureHolds({ point: key.point, rpId, authData, clientData, signature });
    } catch {
      originOk = false;
      signatureOk = false;
    }
    if (!webauthnFlagsValid({ flags, hasTrailing }) || !challengeOk || !bindingOk || !originOk || !key || !signatureOk) {
      refuse(403, 'Passkey verification failed. Try again.');
    }
    return { key, detail, signed: { point: key.point, rpId, origin, authData, clientData, signature } };
  }

  function appendSigner(line) {
    assertPrivateFile(signers, 'allowed_signers');
    const parent = dirname(signers);
    mkdirSync(parent, { recursive: true, mode: 0o700 });
    let existing = '';
    if (existsSync(signers)) existing = readFileSync(signers, 'utf8');
    if (existing.split('\n').some((row) => row.trim() === line.trim())) return;
    const prefix = existing.length > 0 && !existing.endsWith('\n') ? '\n' : '';
    appendFileSync(signers, `${prefix}${line}`, {
      mode: 0o600,
      flag: O_WRONLY | O_CREAT | O_APPEND | O_NOFOLLOW,
    });
    chmodSync(signers, 0o600);
  }

  function cookieHeader(sid, clear = false) {
    const attrs = [`${cookieName}=${clear ? '' : sid}`, 'HttpOnly', 'SameSite=Strict', 'Path=/'];
    attrs.push(clear ? 'Max-Age=0' : `Max-Age=${LIFE / 1000}`);
    if (phone || url.protocol === 'https:') attrs.push('Secure');
    return attrs.join('; ');
  }

  return {
    roles,
    origin,
    rpId,
    sessionOf,
    isActive,
    checkRead,
    checkWrite,
    hasInvite: () => Boolean(activeInvite()),
    needsInitialEnrol: () => !phone && !keysOf('login').length,
    state: (session) => ({
      phone: Boolean(phone),
      login: keysOf('login').length > 0,
      approve: !phone && keysOf('approve').length > 0,
      in: Boolean(session),
      token: session?.token ?? '',
      board: session ? boardId() : '',
      user: session?.user ?? '',
    }),
    registerOptions({ kind, token }) {
      syncKeys();
      checkInvite(token, kind);
      const label = `rex-kanban (${prefix} ${kind})`;
      return {
        ...askStranger(`enrol-${kind}`, { kind }),
        rp: { id: rpId, name: 'rex-kanban' },
        user: { id: b64url(randomBytes(16)), name: label, displayName: label },
        pubKeyCredParams: [{ type: 'public-key', alg: -7 }],
        excludeCredentials: keysOf(kind).map(descriptor),
        authenticatorSelection: { residentKey: 'preferred', userVerification: 'required' },
        attestation: 'none',
        timeout: CHALLENGE_MS,
      };
    },
    register({ kind, token, ask, authData, clientData }, board) {
      syncKeys();
      const inv = checkInvite(token, kind);
      const { ok, detail } = answered('stranger', `enrol-${kind}`, ask);
      if (!ok || detail?.kind !== kind) refuse(403, 'Setup challenge expired or invalid.');
      let reg;
      try {
        reg = readRegistration({
          authData: unb64url(authData),
          clientData: unb64url(clientData),
          rpId,
          origin,
          challenge: detail.challenge,
        });
      } catch (error) {
        refuse(403, error instanceof Refusal ? error.message : 'Passkey registration failed.');
      }
      if (!keysOf(kind).some((item) => item.id === reg.id)) {
        keyList.push({ id: reg.id, point: reg.point, kind, origin, rpId, board: board || boardId() || '' });
        writePrivate(keysPath, JSON.stringify(keyList, null, 1));
        keyStamp = currentStamp();
      }
      if (kind === 'approve') {
        appendSigner(signerLine(principal, reg.point, rpId));
      }
      const nextMask = spendInviteRole(inv.mask, kind);
      if (!nextMask.login && !nextMask.approve) {
        rmSync(invitePath, { force: true });
      } else {
        writePrivate(invitePath, JSON.stringify({ ...inv, mask: nextMask }, null, 1));
      }
      return { ok: true };
    },
    loginOptions() {
      syncKeys();
      const allow = keysOf('login').map(descriptor);
      if (!allow.length) refuse(403, 'No login passkey enrolled yet.');
      return {
        ...mintStatelessLogin(),
        rpId,
        allowCredentials: allow,
        userVerification: 'required',
        timeout: CHALLENGE_MS,
      };
    },
    login(body, request) {
      const { key } = verifyStatelessLogin(body);
      for (const oldSid of sidsOf(request)) {
        const oldDigest = hashed(oldSid);
        if (sessions.delete(oldDigest)) onRevoke?.(oldDigest);
      }
      const sid = random(), originKey = random(), csrfToken = random(), now = Date.now();
      const digest = hashed(sid);
      makeRoom(sessions, key.id, onRevoke);
      sessions.set(digest, {
        born: now,
        seen: now,
        token: csrfToken,
        keyHash: hashed(originKey),
        keyId: key.id,
        user: key.id.slice(0, 12),
        revEpoch,
      });
      return Response.json(
        { ok: true, key: originKey, token: csrfToken },
        { headers: { 'Set-Cookie': cookieHeader(sid) } },
      );
    },
    logout(session) {
      if (session?.digest) {
        sessions.delete(session.digest);
        onRevoke?.(session.digest);
      }
      return Response.json(
        { ok: true },
        {
          headers: {
            'Set-Cookie': cookieHeader('', true),
            'Clear-Site-Data': '"cache", "cookies", "storage"',
          },
        },
      );
    },
    approvalOptions(session, buildWords, detail) {
      syncKeys();
      const allow = keysOf('approve').map(descriptor);
      if (!allow.length) refuse(403, 'No approval passkey enrolled yet.');
      const nonce = `wn${randomBytes(16).toString('hex')}`;
      const expires = Date.now() + CHALLENGE_MS;
      const words = buildWords(nonce, expires);
      if (!words) refuse(409, 'Card or question changed before signing.');
      const challenge = challengeFor(words);
      ensurePrivateDir(signedDir);
      const issuedFile = join(signedDir, `${nonce}.issued`);
      writePrivate(issuedFile, `${origin}\n${nonce}\n${expires}\n`);
      const issued = askOwner('approve', {
        ...detail,
        nonce,
        expires,
        challenge,
        words,
        issuedFile,
        sessionDigest: session.digest,
      });
      return {
        words,
        options: {
          ask: issued.ask,
          challenge,
          rpId,
          allowCredentials: allow,
          userVerification: 'required',
          timeout: CHALLENGE_MS,
        },
      };
    },
    verifyApproval(session, body, expectedBoard, rebuildWords) {
      const { detail, signed } = passes('owner', 'approve', 'approve', body, session.digest, expectedBoard);
      if (Date.now() >= detail.expires) {
        if (detail.issuedFile) { try { rmSync(detail.issuedFile, { force: true }); } catch {} }
        refuse(409, 'Approval challenge expired. Try again.');
      }
      const freshWords = rebuildWords(detail);
      if (!freshWords || freshWords !== detail.words) {
        if (detail.issuedFile) { try { rmSync(detail.issuedFile, { force: true }); } catch {} }
        refuse(409, 'Card, context, or question changed while you were signing. Review the updated card and try again.');
      }
      ensurePrivateDir(signedDir);
      const file = join(signedDir, `${detail.nonce}.sig`);
      const pem = toSshSignature({ ...signed, words: freshWords });
      writePrivate(file, pem);
      return { file, issuedFile: detail.issuedFile, detail };
    },
    close() {
      sessions.clear();
      dual = restartDualStore(dual);
      strangerMeta.clear();
      ownerMeta.clear();
      loginHmacKey = randomBytes(32);
      spentLogins.clear();
      clearIssuedNonceFiles();
    },
  };
}
