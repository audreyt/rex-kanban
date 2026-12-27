# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law tap_exact:
  for +k: String
  for +r: Nat
  for +j: String
  for +v: Nat
  {K.tap(k,r,j,v) == Bool.and(String.eq(k,j),Nat.is_eq(r,v)) : Bool}

law later_unread:
  for +r: Nat
  for +v: Nat
  for older: {Nat.is_lt(r,v) == True{} : Bool}
  {K.current(r,v) == False{} : Bool}

law next_unread:
  for +r: Nat
  {K.current(r,K.advance(r)) == False{} : Bool}

law present_read:
  for +r: Nat
  {K.current(r,r) == True{} : Bool}

law replay_skipped:
  {K.dispatch(True{}) == K.Skip{} : K.Dispatch}

law new_applied:
  {K.dispatch(False{}) == K.Apply{} : K.Dispatch}

law gap_unknown:
  for a: Nat
  for b: Nat
  for l: Nat
  for h: Nat
  for n: Nat
  {K.observe(False{},a,b,l,h,n) == K.Unknown{} : K.Sample}

law outside_left:
  for good: Bool
  for +a: Nat
  for b: Nat
  for +l: Nat
  for h: Nat
  for n: Nat
  for missing: {Nat.is_lt(l,a) == True{} : Bool}
  {K.observe(good,a,b,l,h,n) == K.Unknown{} : K.Sample}

law outside_right:
  for good: Bool
  for a: Nat
  for +b: Nat
  for l: Nat
  for +h: Nat
  for n: Nat
  for missing: {Nat.is_lt(b,h) == True{} : Bool}
  {K.observe(good,a,b,l,h,n) == K.Unknown{} : K.Sample}

law inside_measured:
  for +a: Nat
  for +b: Nat
  for +l: Nat
  for +h: Nat
  for +n: Nat
  for left: {Nat.is_le(a,l) == True{} : Bool}
  for positive: {Nat.is_lt(l,h) == True{} : Bool}
  for right: {Nat.is_le(h,b) == True{} : Bool}
  {K.observe(True{},a,b,l,h,n) == K.Measured{n} : K.Sample}
