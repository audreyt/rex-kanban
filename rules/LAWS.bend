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
  for v: Nat
  for q: Nat
  for c: Nat
  for a: Nat
  for b: Nat
  {K.matches(v,q,c,a,b) == Bool.and(Nat.is_eq(v,q),Bool.and(Nat.is_eq(v,c),Nat.is_eq(a,b))) : Bool}

law different_seal:
  for v: Nat
  for s: Nat
  {K.matches(v,v,v,s,1n+s) == False{} : Bool}

law one_writer:
  {K.to_ledger(True{}) == False{} : Bool}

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
