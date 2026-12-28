# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law question_wins:
  for b: Bool
  {K.waiting(b, True{}) == True{} : Bool}

law unread_report:
  for n: Nat
  {K.review(1n+n, n) == True{} : Bool}

law stable_tie:
  for t: Nat
  {K.before(t,t) == True{} : Bool}

law newer_first:
  for t: Nat
  {K.before(1n+t,t) == True{} : Bool}

law answer_bound:
  for +shown: Nat
  for +asked: Nat
  for +current: Nat
  for +seal: Nat
  for +version: Nat
  for +digest: Nat
  for +a: Nat
  for +b: Nat
  for +c: Nat
  for +d: Nat
  for +e: Nat
  for +f: Nat
  for first: {K.matches_view(shown,asked,current,seal,a,version,b,digest,c) == True{} : Bool}
  for second: {K.matches_view(shown,asked,current,seal,d,version,e,digest,f) == True{} : Bool}
  {Bool.and(Nat.is_eq(asked,current),Bool.and(Nat.is_eq(a,d),Bool.and(Nat.is_eq(b,e),Nat.is_eq(c,f)))) == True{} : Bool}

law different_seal:
  for v: Nat
  for asked: Nat
  for live: Nat
  for +shown: Nat
  for +actual: Nat
  for a: Nat
  for b: Nat
  for c: Nat
  for d: Nat
  for mismatch: {Nat.is_eq(shown,actual) == False{} : Bool}
  {K.matches_view(v,asked,live,shown,actual,a,b,c,d) == False{} : Bool}

law different_card_rev:
  for v: Nat
  for s: Nat
  for r: Nat
  for c: Nat
  {K.matches_view(v,v,v,s,s,r,1n+r,c,c) == False{} : Bool}

law different_context:
  for v: Nat
  for s: Nat
  for r: Nat
  for c: Nat
  {K.matches_view(v,v,v,s,s,r,r,c,1n+c) == False{} : Bool}

law writer_requires_lock:
  for +locked: Bool
  for +follower: Bool
  for allowed: {K.writer(locked,follower) == True{} : Bool}
  {Bool.or(Bool.not(locked), follower) == False{} : Bool}

law follower_cannot_write:
  for lock: Bool
  {K.writer(lock, True{}) == False{} : Bool}

law partial_tail:
  for n: Nat
  {K.complete(1n+n,True{}) == n : Nat}

law same_revision:
  for n: Nat
  {K.advance(n,n) == False{} : Bool}

law last_row:
  for n: Nat
  {K.hit(n,n,n) == True{} : Bool}

law outside_row:
  for n: Nat
  {K.hit(n,n,1n+n) == False{} : Bool}

law change_cooldown_blocks_early:
  for +t: Nat
  for +ms: Nat
  for +el: Nat
  for early: {Nat.is_lt(el, ms) == True{} : Bool}
  {K.settled(Nat.add(t, el), t, ms) == False{} : Bool}

law change_cooldown_allows_after:
  for +t: Nat
  for +ms: Nat
  {K.settled(Nat.add(t, ms), t, ms) == True{} : Bool}
