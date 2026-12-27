# SPDX-License-Identifier: CC0-1.0
import Base

def advance(rev: Nat) -> Nat:
  1n+rev

def current(requested: Nat, live: Nat) -> Bool:
  Nat.is_eq(requested, live)

def tap(key: String, rev: Nat, target: String, live: Nat) -> Bool:
  Bool.and(String.eq(key, target), current(rev, live))

type Dispatch is Data:
  Apply{}
  Skip{}

def dispatch(recorded: Bool) -> Dispatch:
  match recorded:
    case True{}: Skip{}
    case False{}: Apply{}

type Sample is Data:
  Unknown{}
  Measured{count: Nat}

def observe(complete: Bool, first: Nat, last: Nat, +lo: Nat, +hi: Nat, n: Nat) -> Sample:
  ok = Bool.and(complete, Bool.and(Nat.is_le(first,lo), Bool.and(Nat.is_lt(lo,hi),Nat.is_le(hi,last))))
  Bool.pick(Sample, ok, Measured{n}, Unknown{})
