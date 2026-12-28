// SPDX-License-Identifier: CC0-1.0
import { $, again, begin, busy, clearBoard, heard, more, say, setOffline } from './view.js';
import { onLangChange, t } from './i18n.js';

const LEGACY_KEY_STORAGE = 'rex-kanban-key';
try { localStorage.removeItem(LEGACY_KEY_STORAGE); } catch {}
const clearLegacyKey = () => { try { localStorage.removeItem(LEGACY_KEY_STORAGE); } catch {} };

let token = '', originKey = '', invite = '', me = null, boardId = '', userId = '', readTo = 0;
let streamAbort = null, reading = Promise.resolve();
let wasOffline = !navigator.onLine;

class Failed extends Error {
  constructor(status, message) { super(message); this.status = status; }
}

const draftPrefix = () => (boardId && userId ? `rex-kanban-draft:${boardId}:${userId}:` : '');
const draftKey = (slot) => {
  const prefix = draftPrefix();
  return prefix ? `${prefix}${slot}` : '';
};

function loadDraft(slot) {
  try {
    const key = draftKey(slot);
    if (!key) return null;
    const raw = localStorage.getItem(key);
    return raw ? JSON.parse(raw) : null;
  } catch {
    return null;
  }
}

function saveDraft(slot, value) {
  try {
    const key = draftKey(slot);
    if (!key) return;
    if (value === null || value === undefined || value === '') localStorage.removeItem(key);
    else localStorage.setItem(key, JSON.stringify(value));
  } catch {}
}

function clearAllDrafts() {
  try {
    const toRemove = [];
    for (let i = 0; i < localStorage.length; i++) {
      const k = localStorage.key(i);
      if (k?.startsWith('rex-kanban-draft:')) toRemove.push(k);
    }
    for (const k of toRemove) localStorage.removeItem(k);
  } catch {}
}

function hasSavedDrafts() {
  try {
    const prefix = draftPrefix();
    if (!prefix) return false;
    for (let i = 0; i < localStorage.length; i++) {
      if (localStorage.key(i)?.startsWith(prefix)) return true;
    }
  } catch {}
  return false;
}

function authHeaders(extra = {}) {
  const headers = { ...extra };
  if (originKey) headers['X-Kanban-Key'] = originKey;
  return headers;
}

async function call(path, body) {
  if (!navigator.onLine) {
    setOffline(true);
    throw new Failed(0, body === undefined ? t().offlineBanner : t().offlineSendBlocked);
  }
  const init = body === undefined
    ? { headers: authHeaders() }
    : {
      method: 'POST',
      headers: authHeaders({ 'Content-Type': 'application/json', 'X-Kanban-Token': token }),
      body: JSON.stringify(body),
    };
  const response = await fetch(path, init).catch(() => {
    setOffline(true);
    throw new Failed(0, body === undefined ? t().serverUnreachable : t().offlineSendBlocked);
  });
  if (response.ok) return response;
  const { error } = await response.json().catch(() => ({ error: t().noResponse }));
  if (response.status === 401 && me?.in) {
    clearAllDrafts();
    originKey = '';
    clearLegacyKey();
    history.replaceState(null, '', location.pathname);
    await enter();
  }
  throw new Failed(response.status, error);
}

const post = async (path, body = {}) => {
  if (!['/api/seen', '/api/note', '/api/cancel-pending', '/api/logout', '/api/enrol/options', '/api/enrol', '/api/login/options', '/api/login'].includes(path)) {
    throw new Failed(403, t().phoneNoApprove);
  }
  return (await call(path, body)).json();
};

const bytes = (text) => Uint8Array.from(atob(text.replaceAll('-', '+').replaceAll('_', '/')), (c) => c.charCodeAt(0));
const encode = (buffer) => btoa(String.fromCharCode(...new Uint8Array(buffer))).replaceAll('+', '-').replaceAll('/', '_').replace(/=+$/, '');
const ids = (list) => list.map((item) => ({ ...item, id: bytes(item.id) }));
const cancelled = (error) => (
  error instanceof DOMException
    ? new Failed(0, error.name === 'InvalidStateError' ? t().passkeyExists : t().passkeyCancelled)
    : error
);

async function registerPhone() {
  const options = await post('/api/enrol/options', { kind: 'login', token: invite });
  const made = await navigator.credentials.create({
    publicKey: {
      ...options,
      challenge: bytes(options.challenge),
      user: { ...options.user, id: bytes(options.user.id) },
      excludeCredentials: ids(options.excludeCredentials),
    },
  }).catch((error) => { throw cancelled(error); });
  await post('/api/enrol', {
    kind: 'login',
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

async function enter() {
  const copy = t();
  try {
    me = await (await call('/api/me')).json();
    setOffline(false);
  } catch (error) {
    if (!$('board').hidden) { setOffline(true); return; }
    return gate(error.message, copy.retry, enter);
  }
  token = me.token ?? '';
  boardId = me.board || '';
  userId = me.user || '';
  if (!me.login) {
    if (!invite) return gate(copy.setupMissingPhone, '', null, true);
    return gate(copy.setupPhoneStep, copy.enrollPhoneBtn, async () => {
      await registerPhone();
      invite = '';
      await enter();
    });
  }
  invite = '';
  if (!me.in) {
    originKey = '';
    clearLegacyKey();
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
}

let edition = '', clearPaused;
function checkEdition(now) {
  edition ||= now;
  if (now !== edition) {
    say(t().updateReady, t().reloadApp, () => location.reload());
  }
}

function handleNews(data) {
  const news = JSON.parse(data);
  checkEdition(news.edition);
  setOffline(false);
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
          clearAllDrafts();
          originKey = '';
          clearLegacyKey();
          await enter();
        }
        return;
      }
      if (response.status === 429) {
        clearPaused = say(t().livePaused);
        reading = reading.then(() => read()).catch((error) => say(error.message));
        await reading;
        if (streamAbort === ac) {
          streamAbort = null;
          setTimeout(() => enter(), 5000);
        }
        return;
      }
      if (!response.ok || !response.body) throw new Error('events failed');
      clearPaused?.();
      const recovered = wasOffline;
      wasOffline = false;
      setOffline(false);
      if (recovered && hasSavedDrafts()) say(t().reconnectedDrafts);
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
    } catch {
      if (!ac.signal.aborted) {
        wasOffline = true;
        setOffline(true);
      }
    }
    if (streamAbort === ac) {
      streamAbort = null;
      if (!ac.signal.aborted && navigator.onLine) setTimeout(() => enter(), 2000);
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

addEventListener('offline', () => {
  wasOffline = true;
  setOffline(true);
  stopEvents();
});

addEventListener('online', () => {
  setOffline(false);
  if (me?.in && !$('board').hidden) {
    watchEvents();
    if (hasSavedDrafts()) say(t().reconnectedDrafts);
  } else {
    enter();
  }
});

if ('serviceWorker' in navigator) {
  navigator.serviceWorker.register('/sw.js', { scope: '/' }).then((reg) => {
    reg.addEventListener('updatefound', () => {
      const worker = reg.installing;
      worker?.addEventListener('statechange', () => {
        if (worker.state === 'installed' && navigator.serviceWorker.controller) {
          say(t().updateReady, t().reloadApp, () => location.reload());
        }
      });
    });
  }).catch(() => {});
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
  can: { write: false, card: true, sign: false },
  post,
  sign: null,
  loadDraft,
  saveDraft,
  context: async (key) => {
    const res = await call(`/api/context?key=${encodeURIComponent(key)}`);
    const sha = res.headers.get('x-kanban-context-sha256') || 'none';
    const text = res.status === 204 ? '' : await res.text();
    return { text, sha };
  },
  opened: (key) => history.replaceState(null, '', key ? `#card=${encodeURIComponent(key)}` : location.pathname),
}, hash.get('card'));

$('leave').onclick = async () => {
  stopEvents();
  clearAllDrafts();
  await post('/api/logout').catch(() => {});
  originKey = '';
  clearLegacyKey();
  clearBoard();
  history.replaceState(null, '', location.pathname);
  location.reload();
};
addEventListener('pagehide', stopEvents);
setOffline(!navigator.onLine);
enter();
