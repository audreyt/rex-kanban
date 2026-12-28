# SPDX-License-Identifier: CC0-1.0
import Base

def le(+a: Nat, +b: Nat) -> Bool:
  Nat.is_le(a, b)

def lt(+a: Nat, +b: Nat) -> Bool:
  Nat.is_lt(a, b)

# Compare ages, not deadlines: no epoch + duration addition can overflow.
def in_time(+now: Nat, +start: Nat, limit: Nat) -> Bool:
  Bool.and(Nat.is_le(start, now), Nat.is_lt(Nat.sub(now, start), limit))

def expired(+now: Nat, +start: Nat, limit: Nat) -> Bool:
  Bool.and(Nat.is_le(start, now), Nat.is_le(limit, Nat.sub(now, start)))

def admit(+now: Nat, +born: Nat, +seen: Nat, life: Nat, idle: Nat, +key_live: Bool) -> Bool:
  Bool.and(key_live, Bool.and(Nat.is_le(born, seen), Bool.and(in_time(now, born, life), in_time(now, seen, idle))))

type Role is Data:
  RoleLogin{}
  RoleApprove{}

type InviteMask is Data:
  InvMask{login_open: Bool, approve_open: Bool}

def role_open(m: InviteMask, r: Role) -> Bool:
  match m r:
    case InvMask{lo, _} RoleLogin{}: lo
    case InvMask{_, ao} RoleApprove{}: ao

def spend_role(m: InviteMask, r: Role) -> InviteMask:
  match m r:
    case InvMask{_, ao} RoleLogin{}: InvMask{False{}, ao}
    case InvMask{lo, _} RoleApprove{}: InvMask{lo, False{}}

def invite_ok(now: Nat, born: Nat, ttl: Nat, m: InviteMask, r: Role) -> Bool:
  Bool.and(in_time(now, born, ttl), role_open(m, r))

def may_sign_answer(stopped: Bool, now: Nat, last_at: Nat, +sunset: Nat) -> Bool:
  Bool.and(Bool.not(stopped), Bool.and(Nat.is_lt(now, sunset), Nat.is_lt(last_at, sunset)))

# Bounded, deadline-pruned, monotonic-ID challenge store.
# Every stored entry is live and carries its creation time `born`; spent,
# evicted, expired, and restarted entries are dropped rather than accumulated
# as unbounded tombstones. Because `next_id` strictly increases and every live
# key satisfies `id < next_id`, any forgotten ID can never be re-issued or
# accepted again.

type Slot is Data:
  Unissued{}
  Live{board: Nat, purpose: Nat, nonce: Nat, born: Nat}

type Entries is Data:
  Empty{}
  Entry{id: Nat, board: Nat, purpose: Nat, nonce: Nat, born: Nat, tail: Entries}

type Pool is Data:
  PoolOf{next_id: Nat, entries: Entries}

def empty_pool() -> Pool:
  PoolOf{1n, Empty{}}

def pool_next(p: Pool) -> Nat:
  match p:
    case PoolOf{n, _}: n

def pool_entries(p: Pool) -> Entries:
  match p:
    case PoolOf{_, es}: es

def entries_len(es: Entries) -> Nat:
  match es:
    case Empty{}: 0n
    case Entry{_, _, _, _, _, tail}: 1n+entries_len(tail)

def lookup(es: Entries, +id: Nat) -> Slot:
  match es:
    case Empty{}: Unissued{}
    case Entry{k, b, p, nc, born, tail}:
      Bool.pick(Slot, Nat.is_eq(id, k), Live{b, p, nc, born}, lookup(tail, id))

def all_below(es: Entries, +bound: Nat) -> Bool:
  match es:
    case Empty{}: True{}
    case Entry{k, _, _, _, _, tail}: Bool.and(Nat.is_lt(k, bound), all_below(tail, bound))

def pool_valid(p: Pool) -> Bool:
  match p:
    case PoolOf{n, es}: all_below(es, n)

def prune_cons(drop: Bool, k: Nat, b: Nat, p: Nat, nc: Nat, born: Nat, rest: Entries) -> Entries:
  match drop:
    case True{}: rest
    case False{}: Entry{k, b, p, nc, born, rest}

def prune(es: Entries, +now: Nat, +ttl: Nat) -> Entries:
  match es:
    case Empty{}: Empty{}
    case Entry{k, b, p, nc, +born, tail}:
      prune_cons(expired(now, born, ttl), k, b, p, nc, born, prune(tail, now, ttl))

def trim(es: Entries, cap: Nat) -> Entries:
  match es cap:
    case Empty{} _: Empty{}
    case _ 0n: Empty{}
    case Entry{k, b, p, nc, born, tail} 1n+c: Entry{k, b, p, nc, born, trim(tail, c)}

def remove_cons(hit: Bool, k: Nat, b: Nat, p: Nat, nc: Nat, born: Nat, rest: Entries) -> Entries:
  match hit:
    case True{}: rest
    case False{}: Entry{k, b, p, nc, born, rest}

def remove_id(es: Entries, +id: Nat) -> Entries:
  match es:
    case Empty{}: Empty{}
    case Entry{+k, b, p, nc, born, tail}:
      remove_cons(Nat.is_eq(id, k), k, b, p, nc, born, remove_id(tail, id))

def mint_entries(es: Entries, id: Nat, board: Nat, purpose: Nat, nonce: Nat, +now: Nat, ttl: Nat, cap: Nat) -> Entries:
  match cap:
    case 0n: Empty{}
    case 1n+p: Entry{id, board, purpose, nonce, now, trim(prune(es, now, ttl), p)}

def mint_pool(pool: Pool, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, cap: Nat) -> Pool:
  match pool:
    case PoolOf{+nid, es}:
      PoolOf{1n+nid, mint_entries(es, nid, board, purpose, nonce, now, ttl, cap)}

def prune_pool(pool: Pool, now: Nat, ttl: Nat) -> Pool:
  match pool:
    case PoolOf{nid, es}: PoolOf{nid, prune(es, now, ttl)}

def restart_pool(pool: Pool) -> Pool:
  match pool:
    case PoolOf{nid, _}: PoolOf{nid, Empty{}}

def accepts(slot: Slot, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat) -> Bool:
  match slot:
    case Unissued{}: False{}
    case Live{b, p, nc, born}:
      Bool.and(Nat.is_eq(board, b),
        Bool.and(Nat.is_eq(purpose, p), Bool.and(Nat.is_eq(nonce, nc), in_time(now, born, ttl))))

type TakeResult is Data:
  Took{ok: Bool, pool: Pool}

def finish_take(ok: Bool, nid: Nat, es: Entries, id: Nat, now: Nat, ttl: Nat) -> TakeResult:
  match ok:
    case True{}: Took{True{}, PoolOf{nid, remove_id(prune(es, now, ttl), id)}}
    case False{}: Took{False{}, PoolOf{nid, prune(es, now, ttl)}}

def take_pool(pool: Pool, +id: Nat, board: Nat, purpose: Nat, nonce: Nat, +now: Nat, +ttl: Nat) -> TakeResult:
  match pool:
    case PoolOf{nid, +es}:
      finish_take(accepts(lookup(es, id), board, purpose, nonce, now, ttl), nid, es, id, now, ttl)

def pool_of_take(r: TakeResult) -> Pool:
  match r:
    case Took{_, p}: p

def accepted_of_take(r: TakeResult) -> Bool:
  match r:
    case Took{ok, _}: ok

type DualPool is Data:
  Dual{strangers: Pool, owners: Pool}

def empty_dual() -> DualPool:
  Dual{empty_pool(), empty_pool()}

def strangers_of(ds: DualPool) -> Pool:
  match ds:
    case Dual{s, _}: s

def owners_of(ds: DualPool) -> Pool:
  match ds:
    case Dual{_, o}: o

def mint_stranger(ds: DualPool, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, cap: Nat) -> DualPool:
  match ds:
    case Dual{s, o}: Dual{mint_pool(s, board, purpose, nonce, now, ttl, cap), o}

def mint_owner(ds: DualPool, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, cap: Nat) -> DualPool:
  match ds:
    case Dual{s, o}: Dual{s, mint_pool(o, board, purpose, nonce, now, ttl, cap)}

def take_stranger_pool(ds: DualPool, id: Nat, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat) -> DualPool:
  match ds:
    case Dual{s, o}: Dual{pool_of_take(take_pool(s, id, board, purpose, nonce, now, ttl)), o}

def take_owner_pool(ds: DualPool, id: Nat, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat) -> DualPool:
  match ds:
    case Dual{s, o}: Dual{s, pool_of_take(take_pool(o, id, board, purpose, nonce, now, ttl))}

def restart_dual(ds: DualPool) -> DualPool:
  match ds:
    case Dual{s, o}: Dual{restart_pool(s), restart_pool(o)}

# Decode the signed authenticatorData flags byte itself.
# Other bits do not imply either UP (bit 0) or UV (bit 2).
def bit(flags: Nat, place: Nat) -> Bool:
  Nat.is_eq(Nat.mod(Nat.div(flags, place), 2n), 1n)

def flags_ok(+flags: Nat) -> Bool:
  Bool.and(Nat.is_lt(flags, 256n),
    Bool.and(bit(flags, 1n), Bool.and(bit(flags, 4n), Bool.not(bit(flags, 64n)))))

def ext_ok(flags: Nat, +has_trailing: Bool) -> Bool:
  Bool.pick(Bool, bit(flags, 128n), has_trailing, Bool.not(has_trailing))

def webauthn_flags_valid(+flags: Nat, has_trailing: Bool) -> Bool:
  Bool.and(flags_ok(flags), ext_ok(flags, has_trailing))
