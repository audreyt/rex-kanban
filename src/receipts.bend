# SPDX-License-Identifier: CC0-1.0
import Base
import ./fnv.bend as H
import ../history/kernel.bend as History

# Append-only membership, independent of the domain outcome (ok, denied,
# refused...). The hash only selects a bucket; membership compares full EIDs.
type Index is Data:
  EmptyIndex{}
  Branch{left: Index, right: Index}
  Bucket{keys: +List<String>}

def keys(idx: Index) -> +List<String>:
  match idx:
    case Bucket{xs}: xs
    case _: Nil{}

def child(idx: Index, side: Bool) -> Index:
  match idx side:
    case Branch{l, _} False{}: l
    case Branch{_, r} True{}: r
    case _ _: EmptyIndex{}

def replace(idx: Index, side: Bool, added: Index) -> Index:
  match side:
    case False{}: Branch{added, child(idx, True{})}
    case True{}: Branch{child(idx, False{}), added}

def bit(h: U32) -> Bool:
  U32.is_ne(U32.and(h, 1), 0)

def put(depth: Nat, +h: U32, +idx: Index, key: String) -> Index:
  match depth:
    case 0n: Bucket{Con{key, keys(idx)}}
    case 1n+p: replace(idx, bit(h), put(p, U32.shr(h), child(idx, bit(h)), key))

def has(depth: Nat, +h: U32, idx: Index, key: String) -> Bool:
  match depth:
    case 0n: History.contains(keys(idx), key)
    case 1n+p: has(p, U32.shr(h), child(idx, bit(h)), key)

def record(idx: Index, +eid: String) -> Index:
  put(10n, H.fnv32(eid), idx, eid)

def recorded(idx: Index, +eid: String) -> Bool:
  has(10n, H.fnv32(eid), idx, eid)
