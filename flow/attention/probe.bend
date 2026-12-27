# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def press(same: Bool, r: Nat, v: Nat) -> Bool:
  K.tap("A",r,Bool.pick(String,same,"A","B"),v)

def check(r: Nat, v: Nat) -> Bool:
  K.current(r,v)

def update(r: Nat) -> Nat:
  K.advance(r)

def skipped(d: K.Dispatch) -> Bool:
  match d:
    case K.Skip{}: True{}
    case K.Apply{}: False{}

def repeats(known: Bool) -> Bool:
  skipped(K.dispatch(known))

def code(s: K.Sample) -> Nat:
  match s:
    case K.Unknown{}: 0n
    case K.Measured{v}: 1n+v

def sample(good: Bool, a: Nat, b: Nat, l: Nat, h: Nat, n: Nat) -> Nat:
  code(K.observe(good,a,b,l,h,n))
