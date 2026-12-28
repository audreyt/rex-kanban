// SPDX-License-Identifier: CC0-1.0
import { $, again, begin, busy, clearBoard, heard, more, say } from './view.js';
import { onLangChange, t } from './i18n.js';
import { confirmWords } from './review.js';

const LEGACY_KEY_STORAGE = 'rex-kanban-key';
try { localStorage.removeItem(LEGACY_KEY_STORAGE); } catch {}
const clearLegacyKey = () => { try { localStorage.removeItem(LEGACY_KEY_STORAGE); } catch {} };

let token = '', originKey = '', invite = '', me = null, readTo = 0;
let streamAbort = null, reading = Promise.resolve();

class Failed extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

function authHeaders(extra = {}) {
  const headers = { ...extra };
  if (originKey) headers['X-Kanban-Key'] = originKey;
  return headers;
}

async function call(path, body) {
  const init = body === undefined
    ? { headers: authHeaders() }
    : {
      method: 'POST',
      headers: authHeaders({ 'Content-Type': 'application/json', 'X-Kanban-Token': token }),
      body: JSON.stringify(body),
    };
  const response = await fetch(path, init).catch(() => { throw new Failed(0, t().serverUnreachable); });
  if (response.ok) return response;
  const { error } = await response.json().catch(() => ({ error: t().noResponse }));
  if (response.status === 401 && me?.in) {
    originKey = '';
    clearLegacyKey();
    history.replaceState(null, '', location.pathname);
    await enter();
  }
  throw new Failed(response.status, error);
}

const post = async (path, body = {}) => (await call(path, body)).json();
const bytes = (text) => Uint8Array.from(atob(text.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0));
const encode = (buffer) => btoa(String.fromCharCode(...new Uint8Array(buffer))).replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
const ids = (list) => list.map((item) => ({ ...item, id: bytes(item.id) }));
const cancelled = (error) => (
  error instanceof DOMException
    ? new Failed(0, error.name === 'InvalidStateError' ? t().passkeyExists : t().passkeyCancelled)
    : error
);

const u32be = (n) => new Uint8Array([(n >>> 24) & 255, (n >>> 16) & 255, (n >>> 8) & 255, n & 255]);
const sshStr = (value) => {
  const raw = typeof value === 'string' ? new TextEncoder().encode(value) : new Uint8Array(value);
  const out = new Uint8Array(4 + raw.length);
  out.set(u32be(raw.length), 0);
  out.set(raw, 4);
  return out;
};
async function challengeForWords(text) {
  const digest = await crypto.subtle.digest('SHA-512', new TextEncoder().encode(text));
  const parts = [new TextEncoder().encode('SSHSIG'), sshStr('kanban'), sshStr(''), sshStr('sha512'), sshStr(digest)];
  const joined = new Uint8Array(parts.reduce((sum, p) => sum + p.length, 0));
  let at = 0;
  for (const p of parts) { joined.set(p, at); at += p.length; }
  return encode(joined);
}

async function register(kind) {
  const options = await post('/api/enrol/options', { kind, token: invite });
  const made = await navigator.credentials.create({
    publicKey: {
      ...options,
      challenge: bytes(options.challenge),
      user: { ...options.user, id: bytes(options.user.id) },
      excludeCredentials: ids(options.excludeCredentials),
    },
  }).catch((error) => { throw cancelled(error); });
  await post('/api/enrol', {
    kind,
    token: invite,
    ask: options.ask,
    authData: encode(made.response.getAuthenticatorData()),
    clientData: encode(made.response.clientDataJSON),
  });
}

async function touch(options) {
  const { id, response } = await navigator.credentials.get({
    publicKey: {
      ...options,
      challenge: bytes(options.challenge),
      allowCredentials: ids(options.allowCredentials),
    },
  }).catch((error) => { throw cancelled(error); });
  return {
    id,
    ask: options.ask,
    authData: encode(response.authenticatorData),
    clientData: encode(response.clientDataJSON),
    signature: encode(response.signature),
  };
}

function stopEvents() {
  streamAbort?.abort();
  streamAbort = null;
}

let lastGate = null;
function gate(words, label = '', act = null, showCode = false) {
  lastGate = { words, label, act, showCode };
  stopEvents();
  clearBoard();
  readTo = 0;
  $('board').hidden = true;
  $('gate').hidden = false;
  $('gate-text').textContent = words;
  $('gate-error').textContent = '';
  const codeForm = $('gate-code-form');
  if (codeForm) {
    codeForm.hidden = !showCode;
    const lbl = codeForm.querySelector('label');
    if (lbl) lbl.textContent = t().setupCodeLabel;
    const inp = $('gate-code');
    if (inp) inp.placeholder = t().setupCodePlaceholder;
    const btn = codeForm.querySelector('button');
    if (btn) btn.textContent = t().setupCodeUse;
  }
  const button = $('gate-act');
  button.disabled = false;
  button.hidden = !act;
  button.textContent = label;
  button.onclick = () => busy(button, t().waitPasskey, act, $('gate-error'));
  if (act) button.focus();
}

async function purgeDesktopServiceWorkers() {
  if (!('serviceWorker' in navigator)) return false;
  let found = Boolean(navigator.serviceWorker.controller);
  try {
    const regs = await navigator.serviceWorker.getRegistrations();
    if (regs.length > 0) {
      found = true;
      await Promise.all(regs.map((r) => r.unregister().catch(() => false)));
    }
  } catch {}
  return found;
}

async function enter() {
  const copy = t();
  clearLegacyKey();
  if (await purgeDesktopServiceWorkers()) {
    originKey = '';
    return gate(copy.swRemovedWarning, copy.reloadNow, () => location.reload());
  }
  try { me = await (await call('/api/me')).json(); } catch (error) { return gate(error.message, copy.retry, enter); }
  token = me.token ?? '';
  if (!me.login || (invite && !me.approve)) {
    if (!invite) return gate(copy.setupMissingLocal, '', null, true);
    return me.login
      ? gate(copy.setupStep2, copy.enrollApproveBtn, async () => { await register('approve'); await enter(); })
      : gate(copy.setupStep1, copy.enrollLoginBtn, async () => { await register('login'); await enter(); });
  }
  invite = '';
  if (!me.in) {
    originKey = '';
    return gate(copy.loginPrompt, copy.loginBtn, async () => {
      const loginRes = await post('/api/login', await touch(await post('/api/login/options')));
      if (typeof loginRes?.key === 'string' && loginRes.key) originKey = loginRes.key;
      await enter();
    });
  }
  lastGate = null;
  $('gate').hidden = true;
  $('board').hidden = false;
  watchEvents();
  if (!me.approve) say(copy.noApproveYet);
}

let edition = '', clearPaused;
function renew(now) {
  edition ||= now;
  const occupied = [...document.querySelectorAll('textarea')].some((field) => field.value) ||
    document.querySelector('dialog[open], button[data-busy="true"]');
  if (now !== edition && !occupied) location.reload();
}

function handleNews(data) {
  const news = JSON.parse(data);
  renew(news.edition);
  reading = reading
    .then(() => read(news.size))
    .then(() => heard(Date.now()))
    .catch((error) => { if (error.status !== 401) console.error(error); });
}

function watchEvents() {
  if (streamAbort) return;
  const ac = new AbortController();
  streamAbort = ac;
  (async () => {
    try {
      const response = await fetch('/api/events', {
        headers: authHeaders({ Accept: 'text/event-stream' }),
        signal: ac.signal,
      });
      if (response.status === 401) {
        if (streamAbort === ac) {
          streamAbort = null;
          originKey = '';
          clearLegacyKey();
          await enter();
        }
        return;
      }
      if (!response.ok || !response.body) throw new Failed(response.status, t().livePaused);
      clearPaused?.();
      const reader = response.body.getReader();
      const decoder = new TextDecoder();
      let buf = '';
      while (!ac.signal.aborted) {
        const { value, done } = await reader.read();
        if (done) break;
        buf += decoder.decode(value, { stream: true });
        for (let sep = buf.indexOf('\n\n'); sep >= 0; sep = buf.indexOf('\n\n')) {
          const frame = buf.slice(0, sep);
          buf = buf.slice(sep + 2);
          for (const line of frame.split('\n')) {
            if (line.startsWith('data: ')) handleNews(line.slice(6));
          }
        }
      }
    } catch (error) {
      if (!ac.signal.aborted) console.warn('events:', error);
    }
    if (streamAbort === ac) {
      clearPaused = say(t().livePaused);
      reading = reading.then(() => read()).catch((error) => say(error.message));
      await reading;
      if (streamAbort !== ac) return;
      streamAbort = null;
      if (!ac.signal.aborted && me?.in && !$('board').hidden) setTimeout(() => enter(), 5000);
    }
  })();
}

async function read(size) {
  if (size < readTo) { again(); readTo = 0; }
  if (size === readTo) return;
  const response = await call(`/api/ledger?from=${readTo}`);
  if (response.status === 416) { again(); readTo = 0; return read(size); }
  const chunk = await response.text();
  const bytesRead = new TextEncoder().encode(chunk).length;
  readTo += bytesRead;
  more(chunk);
}

async function sign(what) {
  const { expectedPrefix, current, ...payload } = what;
  const { words, options } = await post('/api/sign/options', payload);
  if (typeof words !== 'string' || !options?.challenge) throw new Failed(409, t().signMismatch);
  if (expectedPrefix) {
    if (!words.startsWith(expectedPrefix) || !/^wn[0-9a-f]{32}\nexpires: [1-9][0-9]*\n$/.test(words.slice(expectedPrefix.length))) {
      throw new Failed(409, t().signMismatch);
    }
  } else if (payload.days !== undefined && !words.startsWith('kanban-renew-v3\n')) {
    throw new Failed(409, t().signMismatch);
  } else if (payload.resume === true && !words.startsWith('kanban-resume-v3\n')) {
    throw new Failed(409, t().signMismatch);
  } else if (payload.resetClock !== undefined && !words.startsWith('kanban-clock-reset-v3\n')) {
    throw new Failed(409, t().signMismatch);
  }
  const expectedChallenge = await challengeForWords(words);
  if (options.challenge !== expectedChallenge) throw new Failed(409, t().signMismatch);
  const nonce = /\nnonce: (wn[0-9a-f]{32})\nexpires: [1-9][0-9]*\n$/.exec(words)?.[1];
  if (!nonce) throw new Failed(409, t().signMismatch);
  if (current && !current()) throw new Failed(409, t().signMismatch);
  if (!await confirmWords(words)) return;
  if (current && !current()) throw new Failed(409, t().signMismatch);
  const res = await post('/api/sign', { ...await touch(options), nonce });
  if (res?.held) say(t().pendingHoldTitle);
}

$('gate-code-form')?.addEventListener('submit', (event) => {
  event.preventDefault();
  const value = $('gate-code').value.trim();
  if (!value) return;
  invite = value;
  $('gate-code').value = '';
  enter();
});

onLangChange(() => { if (lastGate) enter(); });

const hash = new URLSearchParams(location.hash.slice(1));
invite = hash.get('enrol') ?? '';
if (invite) history.replaceState(null, '', location.pathname);

begin({
  can: { write: true, card: true, sign: true },
  post,
  sign,
  context: async (key) => {
    const res = await call(`/api/context?key=${encodeURIComponent(key)}`);
    const sha = res.headers.get('x-kanban-context-sha256') || 'none';
    if (sha === 'invalid') throw new Failed(409, t().contextFailed);
    const text = res.status === 204 ? '' : new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(await res.arrayBuffer());
    return { text, sha };
  },
  opened: (key) => history.replaceState(null, '', key ? `#card=${encodeURIComponent(key)}` : location.pathname),
}, hash.get('card'));

$('leave').onclick = async () => {
  stopEvents();
  await post('/api/logout').catch(() => {});
  originKey = '';
  clearLegacyKey();
  clearBoard();
  history.replaceState(null, '', location.pathname);
  location.reload();
};
addEventListener('pagehide', stopEvents);
enter();
