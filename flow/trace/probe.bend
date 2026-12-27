# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

# Encode the whole witness as decimal digits: kind (1 action, 2 missing,
# 3 cycle) followed by the forward path. All case keys are single digits.
def digits(xs: +List<Nat>, tag: Nat) -> Nat:
  match xs:
    case Nil{}: tag
    case Con{k,t}: Nat.add(Nat.mul(digits(t,tag),10n),k)

def encode(t: K.Trail) -> Nat:
  match t:
    case K.Action{k,xs}: digits(Con{k,xs},1n)
    case K.Missing{k,xs}: digits(Con{k,xs},2n)
    case K.Cycle{k,xs}: digits(Con{k,xs},3n)
    case K.Exhausted{}: 0n

def link(+next: Nat) -> K.Link:
  Bool.pick(K.Link,Nat.is_eq(next,0n),K.Free{},K.Needs{next})

# The three cards are 1, 2 and 3; a zero target means no edge.
def route(a: Nat, b: Nat, c: Nat, start: Nat) -> Nat:
  board : K.Board = K.Fork{2n,K.Leaf{1n,link(a)},K.Fork{3n,K.Leaf{2n,link(b)},K.Leaf{3n,link(c)}}}
  encode(K.trace(board,start))
