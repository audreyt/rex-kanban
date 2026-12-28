# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law session_exact:
  for +now: Nat
  for +born: Nat
  for +seen: Nat
  for +life: Nat
  for +idle: Nat
  for +kl: Bool
  {K.admit(now,born,seen,life,idle,kl) == Bool.and(kl, Bool.and(Nat.is_le(born,seen), Bool.and(Nat.is_le(seen,now), Bool.and(Nat.is_lt(Nat.sub(now,born),life), Nat.is_lt(Nat.sub(now,seen),idle))))) : Bool}

law removed_key_denied:
  for now: Nat
  for born: Nat
  for seen: Nat
  for life: Nat
  for idle: Nat
  {K.admit(now,born,seen,life,idle,False{}) == False{} : Bool}

law expired_forbids_later:
  for +born: Nat
  for +now: Nat
  for +now2: Nat
  for +ttl: Nat
  for exp: {K.expired(now, born, ttl) == True{} : Bool}
  for later: {Nat.is_le(now, now2) == True{} : Bool}
  {K.in_time(now2, born, ttl) == False{} : Bool}

law invite_exact:
  for +now: Nat
  for +born: Nat
  for +ttl: Nat
  for +m: K.InviteMask
  for +r: K.Role
  {K.invite_ok(now,born,ttl,m,r) == Bool.and(Nat.is_le(born,now), Bool.and(Nat.is_lt(Nat.sub(now,born),ttl), K.role_open(m,r))) : Bool}

law invite_role_spent:
  for now: Nat
  for born: Nat
  for ttl: Nat
  for m: K.InviteMask
  for +r: K.Role
  {K.invite_ok(now,born,ttl,K.spend_role(m,r),r) == False{} : Bool}

law invite_other_role_kept:
  for +m: K.InviteMask
  {K.role_open(K.spend_role(m,K.RoleLogin{}),K.RoleApprove{}) == K.role_open(m,K.RoleApprove{}) : Bool}

law sign_answer_exact:
  for +stopped: Bool
  for +now: Nat
  for +last_at: Nat
  for +sunset: Nat
  {K.may_sign_answer(stopped,now,last_at,sunset) == Bool.and(Bool.not(stopped), Bool.and(Nat.is_lt(now,sunset), Nat.is_lt(last_at,sunset))) : Bool}

law live_challenge_exact:
  for +b: Nat
  for +asked_b: Nat
  for +p: Nat
  for +asked: Nat
  for +nc: Nat
  for +asked_nc: Nat
  for +born: Nat
  for +now: Nat
  for +ttl: Nat
  {K.accepts(K.Live{b,p,nc,born},asked_b,asked,asked_nc,now,ttl) == Bool.and(Nat.is_eq(asked_b,b),Bool.and(Nat.is_eq(asked,p),Bool.and(Nat.is_eq(asked_nc,nc),Bool.and(Nat.is_le(born,now),Nat.is_lt(Nat.sub(now,born),ttl))))) : Bool}

law take_exact:
  for +s: K.Pool
  for +id: Nat
  for +b: Nat
  for +p: Nat
  for +nc: Nat
  for +now: Nat
  for +ttl: Nat
  {K.accepted_of_take(K.take_pool(s,id,b,p,nc,now,ttl)) == K.accepts(K.lookup(K.pool_entries(s),id),b,p,nc,now,ttl) : Bool}

law mint_live_at_next:
  for +nid: Nat
  for es: K.Entries
  for +b: Nat
  for +p: Nat
  for +nc: Nat
  for +now: Nat
  for +ttl: Nat
  for +cap_m1: Nat
  {K.lookup(K.pool_entries(K.mint_pool(K.PoolOf{nid,es},b,p,nc,now,ttl,1n+cap_m1)),nid) == K.Live{b,p,nc,now} : K.Slot}

law unissued_denied:
  for +s: K.Pool
  for +id: Nat
  for b: Nat
  for p: Nat
  for nc: Nat
  for now: Nat
  for ttl: Nat
  for absent: {K.lookup(K.pool_entries(s),id) == K.Unissued{} : K.Slot}
  {K.accepted_of_take(K.take_pool(s,id,b,p,nc,now,ttl)) == False{} : Bool}

type PoolHistory is Data:
  PStop{}
  PMint{board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, tail: PoolHistory}
  PTake{id: Nat, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, tail: PoolHistory}
  PPrune{now: Nat, ttl: Nat, tail: PoolHistory}
  PRestart{tail: PoolHistory}

def run_pool(xs: PoolHistory, +cap: Nat, p: K.Pool) -> K.Pool:
  match xs:
    case PStop{}: p
    case PMint{b,pr,nc,now,ttl,t}: run_pool(t, cap, K.mint_pool(p,b,pr,nc,now,ttl,cap))
    case PTake{id,b,pr,nc,now,ttl,t}: run_pool(t, cap, K.pool_of_take(K.take_pool(p,id,b,pr,nc,now,ttl)))
    case PPrune{now,ttl,t}: run_pool(t, cap, K.prune_pool(p,now,ttl))
    case PRestart{t}: run_pool(t, cap, K.restart_pool(p))

law pool_size_bounded:
  for xs: PoolHistory
  for +cap: Nat
  {K.le(K.entries_len(K.pool_entries(run_pool(xs,cap,K.empty_pool()))), cap) == True{} : Bool}

law forgotten_stays_absent:
  for xs: PoolHistory
  for +cap: Nat
  for +p: K.Pool
  for +w: Nat
  for valid: {K.pool_valid(p) == True{} : Bool}
  for old: {K.lt(w, K.pool_next(p)) == True{} : Bool}
  for gone: {K.lookup(K.pool_entries(p), w) == K.Unissued{} : K.Slot}
  {K.lookup(K.pool_entries(run_pool(xs,cap,p)), w) == K.Unissued{} : K.Slot}

type StrangerHistory is Data:
  SHStop{}
  SHMint{board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, cap: Nat, tail: StrangerHistory}
  SHTake{id: Nat, board: Nat, purpose: Nat, nonce: Nat, now: Nat, ttl: Nat, tail: StrangerHistory}

def run_strangers(xs: StrangerHistory, ds: K.DualPool) -> K.DualPool:
  match xs:
    case SHStop{}: ds
    case SHMint{b,p,nc,now,ttl,cap,t}: run_strangers(t,K.mint_stranger(ds,b,p,nc,now,ttl,cap))
    case SHTake{id,b,p,nc,now,ttl,t}: run_strangers(t,K.take_stranger_pool(ds,id,b,p,nc,now,ttl))

law stranger_pool_isolated:
  for xs: StrangerHistory
  for +ds: K.DualPool
  {K.owners_of(run_strangers(xs,ds)) == K.owners_of(ds) : K.Pool}

law flags_exact:
  for +f: Nat
  {K.flags_ok(f) == Bool.and(Nat.is_lt(f,256n),Bool.and(Nat.is_eq(Nat.mod(Nat.div(f,1n),2n),1n),Bool.and(Nat.is_eq(Nat.mod(Nat.div(f,4n),2n),1n),Bool.not(Nat.is_eq(Nat.mod(Nat.div(f,64n),2n),1n))))) : Bool}

law ext_exact:
  for +f: Nat
  for +tr: Bool
  {K.ext_ok(f,tr) == Bool.pick(Bool,Nat.is_eq(Nat.mod(Nat.div(f,128n),2n),1n),tr,Bool.not(tr)) : Bool}

law finger_required:
  for +f: Nat
  for +tr: Bool
  for no_finger: {Bool.and(Nat.is_eq(Nat.mod(Nat.div(f,1n),2n),1n),Nat.is_eq(Nat.mod(Nat.div(f,4n),2n),1n)) == False{} : Bool}
  {K.webauthn_flags_valid(f,tr) == False{} : Bool}
