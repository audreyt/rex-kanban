// SPDX-License-Identifier: CC0-1.0
import { createHash } from 'node:crypto';
import K from './compiled/wasm/index.js';

const nat = (n) => Number.isSafeInteger(n) && n >= 0;
const key = (x) => (typeof x === 'string' && x.length > 0) || nat(x);
const hashNat = (value) => {
  if (nat(value) && value < 0x1_0000_0000) return value;
  const h = createHash('sha256').update(String(value)).digest();
  return (h.readUInt32BE(0) >>> 1) + 1;
};

const poolSnapshots = new WeakMap();
const dualSnapshots = new WeakMap();

function poolSnapshot(pool, liveIds, cap) {
  const handle = Object.freeze({});
  poolSnapshots.set(handle, { pool, liveIds, cap });
  return handle;
}

function unpackPool(handle) {
  const data = poolSnapshots.get(handle);
  if (!data) throw new TypeError('expected a gate pool');
  return data;
}

function dualSnapshot(dual, strangerIds, ownerIds) {
  const handle = Object.freeze({});
  dualSnapshots.set(handle, { dual, strangerIds, ownerIds });
  return handle;
}

function unpackDual(handle) {
  const data = dualSnapshots.get(handle);
  if (!data) throw new TypeError('expected a dual gate store');
  return data;
}

function pruneMap(map, now, ttl, maxSize) {
  const next = new Map();
  for (const [k, rec] of map) {
    if (now >= rec.born && now - rec.born < ttl) next.set(k, rec);
  }
  while (next.size > maxSize) {
    const oldest = next.keys().next().value;
    if (oldest === undefined) break;
    next.delete(oldest);
  }
  return next;
}

const asRole = (kind) => (kind === 'login' ? { $: 'RoleLogin' }
  : kind === 'approve' ? { $: 'RoleApprove' } : null);

const asMask = (mask) => (mask && typeof mask === 'object'
  && typeof mask.login === 'boolean' && typeof mask.approve === 'boolean')
  ? { $: 'InvMask', login_open: mask.login, approve_open: mask.approve } : null;

export function inTime({ now, born, ttl }) {
  return [now, born, ttl].every(nat) && K.in_time(now, born, ttl);
}

export function admit({ now, born, seen, life, idle, keyLive }) {
  return [now, born, seen, life, idle].every(nat)
    && K.admit(now, born, seen, life, idle, keyLive === true);
}

export function inviteOk({ now, born, ttl, mask, kind }) {
  const m = asMask(mask), r = asRole(kind);
  return Boolean(m && r) && [now, born, ttl].every(nat) && K.invite_ok(now, born, ttl, m, r);
}

export function spendInviteRole(mask, kind) {
  const m = asMask(mask), r = asRole(kind);
  if (!m || !r) throw new TypeError('invalid invite mask or role');
  const next = K.spend_role(m, r);
  return { login: Boolean(next.login_open), approve: Boolean(next.approve_open) };
}

export function maySignAnswer({ stopped, now, lastAt, sunset }) {
  return typeof stopped === 'boolean' && [now, lastAt, sunset].every(nat)
    && K.may_sign_answer(stopped, now, lastAt, sunset);
}

export function webauthnFlagsValid({ flags, hasTrailing }) {
  return nat(flags) && typeof hasTrailing === 'boolean' && K.webauthn_flags_valid(flags, hasTrailing);
}

export function newStore(cap = 128) {
  return poolSnapshot(K.empty_pool(), new Map(), cap);
}

export function issue(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000, cap }) {
  const { pool, liveIds, cap: defaultCap } = unpackPool(store);
  const limit = cap ?? defaultCap;
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl) || !nat(limit)) {
    throw new TypeError('invalid challenge');
  }
  const slotId = K.pool_next(pool);
  const nextPool = K.mint_pool(pool, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl, limit);
  const nextIds = pruneMap(liveIds, now, ttl, Math.max(0, limit - 1));
  if (limit > 0) nextIds.set(id, { slotId, born: now });
  return poolSnapshot(nextPool, nextIds, limit);
}

export function restartStore(store) {
  const { pool, liveIds, cap } = unpackPool(store);
  return poolSnapshot(K.restart_pool(pool), liveIds, cap);
}

export function take(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000 }) {
  const { pool, liveIds, cap } = unpackPool(store);
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl)) return { ok: false, store };
  const rec = liveIds.get(id);
  const slotId = rec ? rec.slotId : 0;
  const res = K.take_pool(pool, slotId, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl);
  const nextIds = pruneMap(liveIds, now, ttl, cap);
  if (res.ok) nextIds.delete(id);
  return { ok: Boolean(res.ok), store: poolSnapshot(res.pool, nextIds, cap) };
}

export function newDualStore() {
  return dualSnapshot(K.empty_dual(), new Map(), new Map());
}

export function mintStranger(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000, cap = 64 }) {
  const { dual, strangerIds, ownerIds } = unpackDual(store);
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl) || !nat(cap)) {
    throw new TypeError('invalid challenge');
  }
  const slotId = K.pool_next(K.strangers_of(dual));
  const nextDual = K.mint_stranger(dual, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl, cap);
  const nextStrangers = pruneMap(strangerIds, now, ttl, Math.max(0, cap - 1));
  if (cap > 0) nextStrangers.set(id, { slotId, born: now });
  return dualSnapshot(nextDual, nextStrangers, ownerIds);
}

export function mintOwner(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000, cap = 128 }) {
  const { dual, strangerIds, ownerIds } = unpackDual(store);
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl) || !nat(cap)) {
    throw new TypeError('invalid challenge');
  }
  const slotId = K.pool_next(K.owners_of(dual));
  const nextDual = K.mint_owner(dual, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl, cap);
  const nextOwners = pruneMap(ownerIds, now, ttl, Math.max(0, cap - 1));
  if (cap > 0) nextOwners.set(id, { slotId, born: now });
  return dualSnapshot(nextDual, strangerIds, nextOwners);
}

export function takeStranger(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000 }) {
  const { dual, strangerIds, ownerIds } = unpackDual(store);
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl)) return { ok: false, store };
  const rec = strangerIds.get(id);
  const slotId = rec ? rec.slotId : 0;
  const res = K.take_pool(K.strangers_of(dual), slotId, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl);
  const nextStrangers = pruneMap(strangerIds, now, ttl, 64);
  if (res.ok) nextStrangers.delete(id);
  return {
    ok: Boolean(res.ok),
    store: dualSnapshot({ $: 'Dual', strangers: res.pool, owners: K.owners_of(dual) }, nextStrangers, ownerIds),
  };
}

export function takeOwner(store, { id, board = 'default', purpose, nonce, now, ttl = 120_000 }) {
  const { dual, strangerIds, ownerIds } = unpackDual(store);
  const nc = nonce ?? id;
  if (!key(id) || !key(board) || !key(purpose) || !key(nc) || !nat(now) || !nat(ttl)) return { ok: false, store };
  const rec = ownerIds.get(id);
  const slotId = rec ? rec.slotId : 0;
  const res = K.take_pool(K.owners_of(dual), slotId, hashNat(board), hashNat(purpose), hashNat(nc), now, ttl);
  const nextOwners = pruneMap(ownerIds, now, ttl, 128);
  if (res.ok) nextOwners.delete(id);
  return {
    ok: Boolean(res.ok),
    store: dualSnapshot({ $: 'Dual', strangers: K.strangers_of(dual), owners: res.pool }, strangerIds, nextOwners),
  };
}

export function restartDualStore(store) {
  const { dual, strangerIds, ownerIds } = unpackDual(store);
  return dualSnapshot(K.restart_dual(dual), strangerIds, ownerIds);
}
