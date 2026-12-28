# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def probe_admit(now: Nat, born: Nat, seen: Nat, life: Nat, idle: Nat, key_live: Bool) -> Bool:
  K.admit(now, born, seen, life, idle, key_live)

def probe_invite(now: Nat, born: Nat, ttl: Nat, lo: Bool, ao: Bool, is_approve: Bool, spend_first: Bool) -> Bool:
  +r : K.Role = Bool.pick(K.Role, is_approve, K.RoleApprove{}, K.RoleLogin{})
  +m0 : K.InviteMask = K.InvMask{lo, ao}
  m1 = Bool.pick(K.InviteMask, spend_first, K.spend_role(m0, r), m0)
  K.invite_ok(now, born, ttl, m1, r)

def probe_sign(stopped: Bool, now: Nat, last_at: Nat, sunset: Nat) -> Bool:
  K.may_sign_answer(stopped, now, last_at, sunset)

def probe_flags(flags: Nat, has_trailing: Bool) -> Bool:
  K.webauthn_flags_valid(flags, has_trailing)

def probe_take_twice(+b: Nat, +p: Nat, +nc: Nat, +now: Nat, +ttl: Nat) -> Bool:
  p1 = K.mint_pool(K.empty_pool(), b, p, nc, now, ttl, 4n)
  t1 = K.take_pool(p1, 1n, b, p, nc, now, ttl)
  K.accepted_of_take(K.take_pool(K.pool_of_take(t1), 1n, b, p, nc, now, ttl))

def probe_take_once(b: Nat, p: Nat, nc: Nat, b2: Nat, p2: Nat, nc2: Nat, +now: Nat, +ttl: Nat) -> Bool:
  p1 = K.mint_pool(K.empty_pool(), b, p, nc, now, ttl, 4n)
  K.accepted_of_take(K.take_pool(p1, 1n, b2, p2, nc2, now, ttl))

def probe_restart(+b: Nat, +p: Nat, +nc: Nat, +now: Nat, +ttl: Nat) -> Bool:
  p1 = K.restart_pool(K.mint_pool(K.empty_pool(), b, p, nc, now, ttl, 4n))
  K.accepted_of_take(K.take_pool(p1, 1n, b, p, nc, now, ttl))

def probe_bounded_len(+cap: Nat) -> Nat:
  p1 = K.mint_pool(K.empty_pool(), 1n, 1n, 1n, 10n, 100n, cap)
  p2 = K.mint_pool(p1, 1n, 1n, 2n, 11n, 100n, cap)
  p3 = K.mint_pool(p2, 1n, 1n, 3n, 12n, 100n, cap)
  p4 = K.mint_pool(p3, 1n, 1n, 4n, 13n, 100n, cap)
  K.entries_len(K.pool_entries(p4))

def probe_prune_len(now: Nat, +ttl: Nat) -> Nat:
  p1 = K.mint_pool(K.empty_pool(), 1n, 1n, 1n, 10n, ttl, 4n)
  p2 = K.prune_pool(p1, now, ttl)
  K.entries_len(K.pool_entries(p2))

def probe_dual_isolated() -> Bool:
  d1 = K.mint_owner(K.empty_dual(), 7n, 2n, 99n, 10n, 100n, 4n)
  d2 = K.mint_stranger(d1, 7n, 1n, 1n, 11n, 100n, 1n)
  d3 = K.mint_stranger(d2, 7n, 1n, 2n, 12n, 100n, 1n)
  K.accepted_of_take(K.take_pool(K.owners_of(d3), 1n, 7n, 2n, 99n, 15n, 100n))
