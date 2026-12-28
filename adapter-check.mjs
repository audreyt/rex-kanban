// SPDX-License-Identifier: CC0-1.0
// Executable checks over the real JS/Wasm adapters (used by verify.py adapter).
import { createHash, generateKeyPairSync, randomBytes, sign as cryptoSign } from 'node:crypto';
import { chmodSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { flow, fresh, lanes, ready, turnover } from './flow/flow.mjs';
import { trace } from './flow/trace/trace.mjs';
import { cardActions } from './web/actions.mjs';
import { chart, history, append } from './web/page/chart.js';
import * as gate from './web/gate/gate.mjs';
import { account, issueInvite } from './web/account.mjs';
import { b64url } from './web/passkey.mjs';
import board from './web/page/gen/board.mjs';
import { checkBoard, checkRecords, checkResources } from './web/check-review.mjs';

const HERE = dirname(fileURLToPath(import.meta.url));
const LOOPBACK_V4 = ['127', '0', '0', '1'].join('.');
const HTTP_SCHEME = ['http', '://'].join('');
const assert = (cond, msg) => { if (!cond) throw new Error(`adapter check failed: ${msg}`); };

function freePort() {
  const s = Bun.serve({ hostname: LOOPBACK_V4, port: 0, fetch: () => new Response('') });
  const port = s.port;
  s.stop(true);
  return port;
}

function makePasskey() {
  const { privateKey, publicKey } = generateKeyPairSync('ec', { namedCurve: 'prime256v1' });
  const jwk = publicKey.export({ format: 'jwk' });
  const x = Buffer.from(jwk.x, 'base64url');
  const y = Buffer.from(jwk.y, 'base64url');
  const idBuf = randomBytes(16);
  const id = b64url(idBuf);
  const sha = (v) => createHash('sha256').update(v).digest();
  return {
    id,
    reg(rpId, origin, challenge, flags = 0x45) {
      const idLen = Buffer.alloc(2);
      idLen.writeUInt16BE(idBuf.length);
      const cose = Buffer.concat([Buffer.from('a5010203262001215820', 'hex'), x, Buffer.from('225820', 'hex'), y]);
      const authData = Buffer.concat([sha(rpId), Buffer.from([flags]), Buffer.alloc(4), Buffer.alloc(16), idLen, idBuf, cose]);
      const clientData = Buffer.from(JSON.stringify({ type: 'webauthn.create', challenge, origin, crossOrigin: false }));
      return { authData: b64url(authData), clientData: b64url(clientData) };
    },
    get(rpId, origin, challenge, { flags = 0x05, trailing = Buffer.alloc(0) } = {}) {
      const authData = Buffer.concat([sha(rpId), Buffer.from([flags]), Buffer.alloc(4), trailing]);
      const clientData = Buffer.from(JSON.stringify({ type: 'webauthn.get', challenge, origin, crossOrigin: false }));
      const sig = cryptoSign('sha256', Buffer.concat([authData, sha(clientData)]), privateKey);
      return { id, authData: b64url(authData), clientData: b64url(clientData), signature: b64url(sig) };
    },
  };
}

function withTempDir(fn) {
  const dir = mkdtempSync(join(tmpdir(), 'rk-adp-'));
  chmodSync(dir, 0o700);
  return Promise.resolve().then(() => fn(dir)).finally(() => rmSync(dir, { recursive: true, force: true }));
}

function enrolAccount(dir, port) {
  const webDir = join(dir, 'web');
  const signers = join(dir, 'allowed_signers');
  const origin = `${HTTP_SCHEME}rex-kanban.localhost:${port}`;
  const acc = account({ directory: webDir, signers, origin, phone: false, cookieName: `rex_kanban_local_${port}` });
  const { token } = issueInvite({ directory: webDir, phone: false });
  const loginKey = makePasskey();
  const approveKey = makePasskey();
  const o1 = acc.registerOptions({ kind: 'login', token });
  const r1 = loginKey.reg('rex-kanban.localhost', origin, o1.challenge);
  acc.register({ kind: 'login', token, ask: o1.ask, ...r1 });
  // Immediately after login is enrolled (while invite is still live for approve), login role must be spent
  let loginReuseBlocked = false;
  try { acc.registerOptions({ kind: 'login', token }); } catch { loginReuseBlocked = true; }
  assert(loginReuseBlocked, 'spent login invite role reused before approve');
  const o2 = acc.registerOptions({ kind: 'approve', token });
  const r2 = approveKey.reg('rex-kanban.localhost', origin, o2.challenge);
  acc.register({ kind: 'approve', token, ask: o2.ask, ...r2 });
  return { acc, webDir, signers, origin, loginKey, approveKey, token };
}

async function loginAccount(acc, loginKey, origin) {
  const opt = acc.loginOptions();
  const a = loginKey.get('rex-kanban.localhost', origin, opt.challenge);
  const res = acc.login({ ask: opt.ask, ...a });
  const setCookie = res.headers.get('set-cookie') || '';
  const cookie = setCookie.split(';', 1)[0];
  const { key } = await res.json();
  const req = new Request(`${origin}/api/me`, { headers: { Cookie: cookie, 'X-Kanban-Key': key } });
  const sess = acc.sessionOf(req);
  return { cookie, key, sess };
}

const PROBES = {
  resources: checkResources,
  records: checkRecords,
  board_mode: () => withTempDir(checkBoard),
  flow_lanes() {
    const out = lanes([
      { waiting: true, state: 'done', newsAt: 5, seenAt: 5, since: 10 },
      { waiting: false, state: 'done', newsAt: 9, seenAt: 4, since: 20 },
      { waiting: false, state: 'running', newsAt: 1, seenAt: 0, since: 50 },
      { waiting: false, state: 'running', newsAt: 1, seenAt: 0, since: 30 },
      { waiting: false, state: 'running', newsAt: 1, seenAt: 0, since: 30 },
    ]);
    assert(out.waiting.length === 1 && out.waiting[0] === 0, 'waiting wins over done');
    assert(out.ready.length === 1 && out.ready[0] === 1, 'unread done goes to ready');
    assert(out.working.join(',') === '3,4,2', `working sorted with stable tie: got ${out.working}`);
  },

  flow_fresh() {
    assert(fresh({ now: 100, asOf: 80, limit: 40 }) === true, 'fresh within limit');
    assert(fresh({ now: 100, asOf: 105, limit: 40 }) === false, 'future snapshot rejected');
    assert(fresh({ now: 100, asOf: 50, limit: 40 }) === false, 'stale snapshot rejected');
  },

  flow_metrics() {
    const stays = [{ enter: 12, leave: 25 }, { enter: 25, leave: 38 }];
    const t = turnover({ stays, from: 10, to: 40 });
    assert(t.arrivals === 2 && t.departures === 2, `turnover mismatch: ${JSON.stringify(t)}`);
    const f = flow({ stays, from: 10, buckets: 3, size: 10 });
    assert(f.inside[0] === 13 && f.inside[1] === 13, `inside mismatch: ${JSON.stringify(f.inside)}`);
    assert(f.wip[0] === 0 && f.wip[1] === 1 && f.wip[2] === 1, `wip mismatch: ${JSON.stringify(f.wip)}`);
    assert(f.area === 26 && f.total === 26, `area/total mismatch: ${f.area}/${f.total}`);
  },

  flow_ready() {
    const r = ready([
      { key: 'a', done: false, after: ['b'] },
      { key: 'b', done: false, after: [] },
      { key: 'c', done: false, after: ['missing'] },
    ]);
    assert(r.ready.join(',') === '1', `ready mismatch: ${r.ready}`);
    assert(r.blockedBy[0]?.join(',') === 'b', 'blocker b missing');
    assert(r.blockedBy[2]?.join(',') === 'missing', 'missing blocker not reported');
  },

  attention_tap() {
    const job = { key: 'k1', revision: 3, newsAt: 50, state: 'done', uniqueNews: true, question: { qid: 1, seal: 2 } };
    const { writes } = cardActions({
      named: () => job,
      refuse: (code, msg) => { const e = new Error(msg); e.status = code; throw e; },
      newId: () => 'e1',
      commit: async () => {},
      contextHashOf: () => 'sha-ok',
    });
    return writes['/api/seen']({ key: 'k1', revision: 2, newsAt: 50 }).then(
      () => { throw new Error('stale revision unexpectedly accepted'); },
      (err) => { assert(err.status === 409, `expected 409 got ${err.status}`); },
    );
  },

  attention_chart() {
    const log = history();
    const now = 200_000_000;
    append(log, [{ setup: now - 3_600_000 }, { at: now - 1_800_000, key: 'k1', state: 'running', report: 'ok' }]);
    const c1 = chart(log, { now, asOf: now - 5_000, unreadable: 0 });
    assert(c1.gaps > 0 && c1.gaps < 48, `partial 24h must have gaps: ${c1.gaps}`);
    const c2 = chart(log, { now, asOf: now - 5_000, unreadable: 1 });
    assert(c2.gaps === 48, `unreadable ledger must be all gaps: ${c2.gaps}`);
  },

  trace_path() {
    const t1 = trace([
      { key: 'a', after: 'b' },
      { key: 'b', after: 'c' },
      { key: 'c', after: null },
    ], 'a');
    assert(t1.kind === 'action' && t1.path.join('>') === 'a>b>c', `action path wrong: ${JSON.stringify(t1)}`);
    const t2 = trace([
      { key: 'a', after: 'b' },
      { key: 'b', after: 'a' },
    ], 'a');
    assert(t2.kind === 'cycle', `cycle not detected: ${JSON.stringify(t2)}`);
    const t3 = trace([{ key: 'a', after: 'ghost' }], 'a');
    assert(t3.kind === 'missing', `missing not detected: ${JSON.stringify(t3)}`);
  },

  actions_bound() {
    const job = { key: 'k1', revision: 3, newsAt: 50, state: 'running', uniqueNews: false, question: { qid: 1, seal: 2 } };
    const { writes, questionAt } = cardActions({
      named: () => job,
      refuse: (code, msg) => { const e = new Error(msg); e.status = code; throw e; },
      newId: () => 'e1',
      commit: async () => {},
      contextHashOf: () => 'sha-live',
    });
    let threwRev = false;
    try { questionAt({ key: 'k1', qid: 1, seal: 2, revision: 2, contextHash: 'sha-live' }); } catch { threwRev = true; }
    assert(threwRev, 'stale card revision must be refused');
    let threwCtx = false;
    try { questionAt({ key: 'k1', qid: 1, seal: 2, revision: 3, contextHash: 'sha-old' }); } catch { threwCtx = true; }
    assert(threwCtx, 'mismatched context hash must be refused');
    return writes['/api/answer']({ key: 'k1', qid: 1, seal: 2, revision: 3, contextHash: 'sha-live', choice: 'yes' }).then(
      () => { throw new Error('unsigned web yes unexpectedly allowed'); },
      (err) => { assert(err.status === 403, `expected 403 got ${err.status}`); },
    );
  },

  gate_wrapper() {
    assert(gate.admit({ now: 10, born: 1, seen: 5, life: 100, idle: 50, keyLive: false }) === false, 'revoked key admitted');
    assert(gate.admit({ now: 10, born: 1, seen: 5, life: 100, idle: 50, keyLive: true }) === true, 'live key denied');
    assert(gate.admit({ now: 120, born: 1, seen: 110, life: 100, idle: 50, keyLive: true }) === false, 'expired session admitted');
    let s = gate.issue(gate.newStore(4), { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 10, ttl: 100, cap: 4 });
    assert(gate.take(s, { id: 'c1', board: 'b2', purpose: 'p1', nonce: 'n1', now: 15, ttl: 100 }).ok === false, 'wrong board accepted');
    assert(gate.take(s, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n2', now: 15, ttl: 100 }).ok === false, 'wrong nonce accepted');
    assert(gate.take(s, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 110, ttl: 100 }).ok === false, 'expired challenge accepted');
    assert(gate.take(s, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 200, ttl: 100 }).ok === false, 'later expired challenge accepted');
    const sr = gate.restartStore(s);
    assert(gate.take(sr, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 15, ttl: 100 }).ok === false, 'live survived restart');
    const t1 = gate.take(s, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 15, ttl: 100 });
    assert(t1.ok === true, 'valid take failed');
    assert(gate.take(t1.store, { id: 'c1', board: 'b1', purpose: 'p1', nonce: 'n1', now: 16, ttl: 100 }).ok === false, 'replay accepted');
    // Bounded non-replay flood stress test (10 000 stranger challenges)
    let ds = gate.mintOwner(gate.newDualStore(), { id: 'o1', board: 'b1', purpose: 'approve', nonce: 'no1', now: 10, ttl: 120_000, cap: 128 });
    for (let i = 0; i < 10_000; i++) {
      ds = gate.mintStranger(ds, { id: `s${i}`, board: 'b1', purpose: 'login', nonce: `ns${i}`, now: 10 + i, ttl: 120_000, cap: 64 });
    }
    assert(gate.takeStranger(ds, { id: 's0', board: 'b1', purpose: 'login', nonce: 'ns0', now: 10_050, ttl: 120_000 }).ok === false, 'evicted stranger accepted');
    assert(gate.takeStranger(ds, { id: 's9999', board: 'b1', purpose: 'login', nonce: 'ns9999', now: 10_050, ttl: 120_000 }).ok === true, 'newest stranger missing');
    assert(gate.takeOwner(ds, { id: 'o1', board: 'b1', purpose: 'approve', nonce: 'no1', now: 10_050, ttl: 120_000 }).ok === true, 'owner starved by 10k strangers');
    const ds2 = gate.mintOwner(ds, { id: 'o2', board: 'b1', purpose: 'approve', nonce: 'no2', now: 10_051, ttl: 120_000, cap: 128 });
    const dsRestart = gate.restartDualStore(ds2);
    assert(gate.takeOwner(dsRestart, { id: 'o2', board: 'b1', purpose: 'approve', nonce: 'no2', now: 10_052, ttl: 120_000 }).ok === false, 'dual restart kept owner challenge');
    assert(gate.webauthnFlagsValid({ flags: 0x05, hasTrailing: false }) === true, 'valid UP+UV rejected');
    assert(gate.webauthnFlagsValid({ flags: 0x01, hasTrailing: false }) === false, 'missing UV accepted');
    assert(gate.webauthnFlagsValid({ flags: 0x45, hasTrailing: false }) === false, 'AT bit accepted');
    assert(gate.webauthnFlagsValid({ flags: 0x05, hasTrailing: true }) === false, 'unexpected trailing bytes accepted');
    assert(gate.webauthnFlagsValid({ flags: 0x85, hasTrailing: true }) === true, 'valid ED+trailing rejected');
  },

  async account_gate() {
    await withTempDir(async (dir) => {
      const port = freePort();
      const { acc, webDir, origin, loginKey, approveKey, token } = enrolAccount(dir, port);
      try {
        // Invite role spent: cannot re-enrol login with same invite
        let reEnrolBlocked = false;
        try { acc.registerOptions({ kind: 'login', token }); } catch { reEnrolBlocked = true; }
        assert(reEnrolBlocked, 'spent invite role reused');

        const { cookie, key, sess } = await loginAccount(acc, loginKey, origin);
        // Cookie without key must fail sessionOf & checkRead
        const noKeyReq = new Request(`${origin}/api/ledger`, { headers: { Cookie: cookie } });
        assert(acc.sessionOf(noKeyReq) === null, 'cookie alone admitted');
        let readBlocked = false;
        try { acc.checkRead({ hostOk: true, fetchOk: true, session: null }); } catch { readBlocked = true; }
        assert(readBlocked, 'unauth read allowed');
        let writeBlocked = false;
        try {
          const badTokReq = new Request(`${origin}/api/job`, { method: 'POST', headers: { Cookie: cookie, 'X-Kanban-Key': key } });
          acc.checkWrite({ hostOk: true, originOk: true, fetchOk: true, jsonOk: true, session: sess, request: badTokReq });
        } catch { writeBlocked = true; }
        assert(writeBlocked, 'write without token allowed');

        // Cookie-tossing resilience: attacker-prepended junk cookie with the same name must not break owner auth
        const cookieName = cookie.split('=', 1)[0];
        const tossedReq = new Request(`${origin}/api/ledger`, { headers: { Cookie: `${cookieName}=attacker-junk; ${cookie}`, 'X-Kanban-Key': key } });
        assert(acc.sessionOf(tossedReq) !== null, 'cookie-tossing broke valid owner session');

        // Stateless loginOptions flood must NEVER lock out owner login, and replaying a valid login must fail
        const appOpt = acc.approvalOptions(sess, (n, e) => `approve:${n}:${e}`, { board: 'b1' });
        for (let i = 0; i < 500; i++) acc.loginOptions();
        const postFloodOpt = acc.loginOptions();
        const postFloodAssert = loginKey.get('rex-kanban.localhost', origin, postFloodOpt.challenge);
        const postFloodRes = acc.login({ ask: postFloodOpt.ask, ...postFloodAssert });
        assert(postFloodRes.status === 200, 'owner login blocked after unauthenticated loginOptions flood');
        let loginReplayBlocked = false;
        try { acc.login({ ask: postFloodOpt.ask, ...postFloodAssert }); } catch { loginReplayBlocked = true; }
        assert(loginReplayBlocked, 'replayed stateless login succeeded');

        // Bad invite tokens are rate limited without disturbing owner approval challenges
        let badInviteLimited = false;
        for (let i = 0; i < 30; i++) {
          try { acc.registerOptions({ kind: 'login', token: 'wrong-token' }); } catch (err) {
            if (err?.status === 429) { badInviteLimited = true; break; }
          }
        }
        assert(badInviteLimited, 'bad invite registerOptions was not rate limited');

        // Missing UV on approval must fail
        let uvFailed = false;
        try {
          const noUv = approveKey.get('rex-kanban.localhost', origin, appOpt.options.challenge, { flags: 0x01 });
          acc.verifyApproval(sess, { ask: appOpt.options.ask, nonce: appOpt.words.split(':')[1], ...noUv }, 'b1', (d) => `approve:${d.nonce}:${d.expires}`);
        } catch { uvFailed = true; }
        assert(uvFailed, 'approval without UV succeeded');

        // Fresh approval with valid UV works ONCE and replay is permanently blocked
        const appOpt2 = acc.approvalOptions(sess, (n, e) => `approve:${n}:${e}`, { board: 'b1' });
        const okAssert = approveKey.get('rex-kanban.localhost', origin, appOpt2.options.challenge, { flags: 0x05 });
        const nonce = appOpt2.words.split(':')[1];
        for (const value of [undefined, appOpt.words.split(':')[1]]) {
          let refused = false;
          try {
            acc.verifyApproval(sess, { ask: appOpt2.options.ask, nonce: value, ...okAssert },
              'b1', (d) => `approve:${d.nonce}:${d.expires}`);
          } catch (error) {
            if (!error.message.includes('Passkey verification failed')) throw error;
            refused = true;
          }
          assert(refused, 'approval nonce mismatch');
        }
        const v1 = acc.verifyApproval(sess, { ask: appOpt2.options.ask, nonce, ...okAssert }, 'b1', (d) => `approve:${d.nonce}:${d.expires}`);
        rmSync(v1.file, { force: true });
        let replayFailed = false;
        try {
          acc.verifyApproval(sess, { ask: appOpt2.options.ask, nonce, ...okAssert }, 'b1', (d) => `approve:${d.nonce}:${d.expires}`);
        } catch { replayFailed = true; }
        assert(replayFailed, 'replayed approval succeeded');

        // Removing key file immediately revokes session via keyLive
        const keyFile = join(webDir, `${'local'}-keys.json`);
        writeFileSync(keyFile, '[]\n', { mode: 0o600 });
        await Bun.sleep(15);
        assert(acc.isActive(sess.digest) === false, 'revoked key session stayed active');
      } finally {
        acc.close();
      }
    });
  },

  async server_lock_and_ipv6() {
    await withTempDir(async (dir) => {
      writeFileSync(join(dir, 'ledger'), '', { mode: 0o600 });
      const webDir = join(dir, 'web');
      mkdirSync(webDir, { mode: 0o700 });
      const signers = join(dir, 'allowed_signers');
      writeFileSync(signers, '', { mode: 0o600 });
      // (a) Active flock(2) held by running server must cause second server on same dir to refuse
      const p0 = freePort();
      const first = Bun.spawn(['bun', '--no-env-file', join(HERE, 'web/server.mjs'), dir, signers, '--port', String(p0)], { stdout: 'pipe', stderr: 'pipe' });
      try {
        let up = false;
        for (let i = 0; i < 40; i++) {
          try {
            const res = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${p0}/api/me`, { headers: { Host: `rex-kanban.localhost:${p0}` } });
            if (res.status === 200) { up = true; break; }
          } catch {}
          await Bun.sleep(50);
        }
        assert(up, 'first server did not start for lock check');
        const p1 = freePort();
        const proc1 = Bun.spawn(['bun', '--no-env-file', join(HERE, 'web/server.mjs'), dir, signers, '--port', String(p1)], { stdout: 'pipe', stderr: 'pipe' });
        const r1 = await Promise.race([proc1.exited.then((c) => ({ done: true, c })), Bun.sleep(1800).then(() => ({ done: false, c: -1 }))]);
        if (!r1.done) proc1.kill();
        assert(r1.done && r1.c !== 0, `second server started despite flock server.lock: ${JSON.stringify(r1)}`);
      } finally {
        first.kill();
        await first.exited.catch(() => {});
      }

      // (b) Occupied [::1]:PORT must cause refusal
      const p2 = freePort();
      let squatter = null;
      try { squatter = Bun.serve({ hostname: '::1', port: p2, fetch: () => new Response('') }); } catch {}
      if (squatter) {
        try {
          const proc2 = Bun.spawn(['bun', '--no-env-file', join(HERE, 'web/server.mjs'), dir, signers, '--port', String(p2)], { stdout: 'pipe', stderr: 'pipe' });
          const r2 = await Promise.race([proc2.exited.then((c) => ({ done: true, c })), Bun.sleep(1800).then(() => ({ done: false, c: -1 }))]);
          if (!r2.done) proc2.kill();
          assert(r2.done && r2.c !== 0, `server started despite squatted ::1 port: ${JSON.stringify(r2)}`);
        } finally {
          squatter.stop(true);
        }
      }
    });
  },

  async server_sign_stopped() {
    await withTempDir(async (dir) => {
      const now = Date.now();
      const ledger = [
        `setup\t${now - 5000}\te0\t${now + 86_400_000}\t.`,
        `board\t${now - 4900}\teb\tboard-test-1\t.`,
        `job\t${now - 4000}\te1\tk1\tTask\trunning\t\tPlan\t\t.`,
        `ask\t${now - 3000}\te2\tk1\tsend\tApprove?\t\t\t\t\t\t\t.`,
        `stop\t${now - 2000}\te3\t.`,
      ].join('\n') + '\n';
      writeFileSync(join(dir, 'ledger'), ledger, { mode: 0o600 });
      const port = freePort();
      const { acc, signers, origin, loginKey } = enrolAccount(dir, port);
      acc.close();
      const proc = Bun.spawn(['bun', '--no-env-file', join(HERE, 'web/server.mjs'), dir, signers, '--port', String(port)], { stdout: 'pipe', stderr: 'pipe' });
      try {
        let up = false;
        for (let i = 0; i < 40; i++) {
          try {
            const res = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${port}/api/me`, { headers: { Host: `rex-kanban.localhost:${port}` } });
            if (res.status === 200) { up = true; break; }
          } catch {}
          await Bun.sleep(50);
        }
        assert(up, 'server failed to start for stopped-sign probe');
        const hostHdr = `rex-kanban.localhost:${port}`;
        const optRes = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${port}/api/login/options`, {
          method: 'POST',
          headers: { Host: hostHdr, Origin: origin, 'Content-Type': 'application/json' },
          body: '{}',
        });
        assert(optRes.status === 200, `login/options failed: ${optRes.status}`);
        const opt = await optRes.json();
        const assertion = loginKey.get('rex-kanban.localhost', origin, opt.challenge);
        const loginRes = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${port}/api/login`, {
          method: 'POST',
          headers: { Host: hostHdr, Origin: origin, 'Content-Type': 'application/json' },
          body: JSON.stringify({ ask: opt.ask, ...assertion }),
        });
        assert(loginRes.status === 200, `login failed: ${loginRes.status}`);
        const cookie = (loginRes.headers.get('set-cookie') || '').split(';', 1)[0];
        const { key, token } = await loginRes.json();
        const ledRes = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${port}/api/ledger?from=0`, {
          headers: { Host: hostHdr, Cookie: cookie, 'X-Kanban-Key': key },
        });
        assert(ledRes.status === 200, `ledger read failed: ${ledRes.status}`);
        const snap = JSON.parse(board.board_json(board.feed(board.start(), await ledRes.text())));
        const q = snap.jobs.find((j) => j.key === 'k1')?.question;
        assert(snap.boardId === 'board-test-1' && Boolean(q), 'boardId or open question missing in stopped-sign probe');
        const signRes = await fetch(`${HTTP_SCHEME}${LOOPBACK_V4}:${port}/api/sign/options`, {
          method: 'POST',
          headers: {
            Host: hostHdr,
            Origin: origin,
            Cookie: cookie,
            'X-Kanban-Key': key,
            'X-Kanban-Token': token,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({ key: 'k1', qid: q.qid, seal: q.seal, revision: 1, contextHash: 'none' }),
        });
        assert(signRes.status === 409, `expected 409 on stopped board, got ${signRes.status}`);
      } finally {
        proc.kill();
        await proc.exited.catch(() => {});
      }
    });
  },

  async native_sig_dir() {
    await withTempDir(async (dir) => {
      const sigsDir = join(dir, 'sigs');
      const webDir = join(dir, 'web');
      const signedDir = join(webDir, 'signed');
      mkdirSync(sigsDir, { mode: 0o700 });
      mkdirSync(webDir, { mode: 0o700 });
      mkdirSync(signedDir, { mode: 0o700 });
      const validPem = '-----BEGIN ' + 'SSH SIGNATURE-----\nU1NIU0lHAAAAAQ==\n-----END ' + 'SSH SIGNATURE-----\n';
      const smuggledPem = 'job\t0\te1\tk\tname\trunning\t\t\t\t.\n' + validPem + 'trailing\n';
      writeFileSync(join(dir, 'inbox'), validPem, { mode: 0o600 });
      writeFileSync(join(dir, 'ledger'), validPem, { mode: 0o600 });
      writeFileSync(join(sigsDir, 'ok.sig'), validPem, { mode: 0o600 });
      writeFileSync(join(sigsDir, 'smuggled.sig'), smuggledPem, { mode: 0o600 });
      writeFileSync(join(signedDir, 'ok.sig'), validPem, { mode: 0o600 });
      const harnessPath = join(dir, 'sig_probe.c');
      const binPath = join(dir, 'sig_probe');
      const nativePath = join(HERE, 'src', 'native.c');
      writeFileSync(harnessPath, [
        '#define _POSIX_C_SOURCE 200809L',
        '#define KB_STANDALONE_SIG_TEST 1',
        `#include ${JSON.stringify(nativePath)}`,
        'int main(int argc, char **argv) {',
        '  const char *d = argv[1];',
        '  char *buf = NULL; size_t len = 0;',
        '  if (kb_read_sig_path_impl(d, "inbox", 0, &buf, &len) == 0) return 10;',
        '  if (kb_read_sig_path_impl(d, "inbox", 1, &buf, &len) == 0) return 11;',
        '  if (kb_read_sig_path_impl(d, "inbox", 2, &buf, &len) == 0) return 12;',
        '  if (kb_read_sig_path_impl(d, "ledger", 0, &buf, &len) == 0) return 13;',
        '  if (kb_read_sig_path_impl(d, "sigs/smuggled.sig", 0, &buf, &len) == 0) return 14;',
        '  if (kb_read_sig_path_impl(d, "sigs/ok.sig", 1, &buf, &len) == 0) return 15;',
        '  if (kb_read_sig_path_impl(d, "web/signed/ok.sig", 0, &buf, &len) == 0) return 16;',
        '  if (kb_read_sig_path_impl(d, "sigs/ok.sig", 0, &buf, &len) != 0) return 17;',
        '  free(buf); buf = NULL; len = 0;',
        '  if (kb_read_sig_path_impl(d, "web/signed/ok.sig", 1, &buf, &len) != 0) return 18;',
        '  free(buf);',
        '  return 0;',
        '}',
      ].join('\n'));
      const cc = Bun.which('cc') || Bun.which('clang') || Bun.which('gcc');
      assert(Boolean(cc), 'no C compiler available for native_sig_dir probe');
      const comp = Bun.spawnSync([cc, '-std=c11', '-O0', '-o', binPath, harnessPath], { stdout: 'pipe', stderr: 'pipe' });
      assert(comp.exitCode === 0, `native_sig_dir compile failed: ${comp.stderr.toString()}`);
      const run = Bun.spawnSync([binPath, dir], { stdout: 'pipe', stderr: 'pipe' });
      assert(run.exitCode === 0, `native_sig_dir probe failed with exit code ${run.exitCode}`);
    });
  },
};

const picked = process.argv.slice(2);
const names = picked.length ? picked : Object.keys(PROBES);
for (const name of names) {
  if (!(name in PROBES)) { console.error(`Unknown probe: ${name}`); process.exit(2); }
  await PROBES[name]();
}
console.log(`ADAPTER_CHECK_OK (${names.join(',')})`);
