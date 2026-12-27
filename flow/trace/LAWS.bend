# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law erase_exact:
  for +tree: K.Board
  for +k: Nat
  for +q: Nat
  {K.lookup(K.erase(tree,k),q) == Bool.pick(K.Link,Nat.is_eq(k,q),K.Absent{},K.lookup(tree,q)) : K.Link}

law one_less:
  for +tree: K.Board
  for +k: Nat
  for target: Nat
  for hit: {K.lookup(tree,k) == K.Needs{target} : K.Link}
  {K.size(tree) == 1n+K.size(K.erase(tree,k)) : Nat}

def complete(t: K.Trail) -> Bool:
  match t:
    case K.Exhausted{}: False{}
    case _: True{}

law trace_complete:
  for tree: K.Board
  for start: Nat
  {complete(K.trace(tree,start)) == True{} : Bool}
