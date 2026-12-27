# SPDX-License-Identifier: CC0-1.0
import Base

# One unfinished blocker at most. Keys are interned; a leaf must match exactly.
type Link is Data:
  Absent{}
  Free{}
  Needs{target: Nat}

type Board is Data:
  Empty{}
  Leaf{key: Nat, link: Link}
  Fork{split: Nat, left: Board, right: Board}

def left_of(tree: Board, k: Nat) -> Bool:
  match tree:
    case Fork{s,_,_}: Nat.is_lt(k,s)
    case _: False{}

def seek(tree: Board, +k: Nat, left: Bool) -> Link:
  match tree left:
    case Empty{} _: Absent{}
    case Leaf{j,v} _: Bool.pick(Link,Nat.is_eq(k,j),v,Absent{})
    case Fork{_,+a,_} True{}: seek(a,k,left_of(a,k))
    case Fork{_,_,+b} False{}: seek(b,k,left_of(b,k))

def lookup(+tree: Board, +k: Nat) -> Link:
  seek(tree,k,left_of(tree,k))

def cut(tree: Board, +k: Nat, left: Bool) -> Board:
  match tree left:
    case Empty{} _: Empty{}
    case Leaf{+j,v} _: Bool.pick(Board,Nat.is_eq(k,j),Empty{},Leaf{j,v})
    case Fork{s,+a,b} True{}: Fork{s,cut(a,k,left_of(a,k)),b}
    case Fork{s,a,+b} False{}: Fork{s,a,cut(b,k,left_of(b,k))}

def erase(+tree: Board, +k: Nat) -> Board:
  cut(tree,k,left_of(tree,k))

def size(tree: Board) -> Nat:
  match tree:
    case Empty{}: 0n
    case Leaf{_,_}: 1n
    case Fork{_,a,b}: Nat.add(size(a),size(b))

# 'past' is the reverse prefix, excluding the final key. A key present on
# the original board but absent from 'live' was already traversed.
type Trail is Data:
  Action{key: Nat, past: +List<Nat>}
  Missing{key: Nat, past: +List<Nat>}
  Cycle{key: Nat, past: +List<Nat>}
  Exhausted{}

def finish(original: Link, key: Nat, past: +List<Nat>) -> Trail:
  match original:
    case Absent{}: Missing{key,past}
    case _: Cycle{key,past}

def walk(n: Nat, live: Board, +board: Board, +k: Nat, past: +List<Nat>, here: Link) -> Trail:
  match n here:
    case _ Absent{}: finish(lookup(board,k),k,past)
    case _ Free{}: Action{k,past}
    case 0n Needs{_}: Exhausted{}
    case 1n++prev Needs{+j}:
      +rest = erase(live,k)
      walk(prev,rest,board,j,Con{k,past},lookup(rest,j))

def trace(+board: Board, +start: Nat) -> Trail:
  walk(size(board),board,board,start,Nil{},lookup(board,start))
