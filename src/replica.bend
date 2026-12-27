# SPDX-License-Identifier: CC0-1.0
import Base

# Octets, not Unicode code points. File.read_bytes supplies values in 0..255.
def length(xs: +List<U32>) -> Nat:
  List.length(&2, U32, xs)

def prefix_n(xs: +List<U32>, n: Nat) -> +List<U32>:
  List.take(&2, U32, xs, n)

def append(xs: +List<U32>, ys: +List<U32>) -> +List<U32>:
  List.append(&2, U32, xs, ys)

def ends(xs: +List<U32>, last: Bool) -> Bool:
  match xs:
    case Nil{}: last
    case Con{b, t}: ends(t, U32.is_eq(b, 10))

def accept(size: Nat, at: Nat, bytes: +List<U32>) -> Bool:
  Bool.and(Nat.is_eq(size, at), ends(bytes, False{}))

# Scan backwards logically: an octet is retained if there is a complete
# suffix after it, or it is itself the last LF. Never drop blank lines.
def keep(b: U32, tail: +List<U32>) -> +List<U32>:
  match tail:
    case Nil{}: Bool.pick(+List<U32>, U32.is_eq(b, 10), Con{10, Nil{}}, Nil{})
    case Con{h, t}: Con{b, Con{h, t}}

def whole(bs: +List<U32>) -> +List<U32>:
  match bs:
    case Nil{}: Nil{}
    case Con{h, t}: keep(h, whole(t))

def boundary(at: Nat, bs: +List<U32>, previous_lf: Bool) -> Bool:
  match at bs:
    case 0n _: previous_lf
    case 1n+_ Nil{}: False{}
    case 1n+p Con{h, t}: boundary(p, t, U32.is_eq(h, 10))

def inbox_after(at: Nat, bs: +List<U32>, boundary: Bool) -> +List<U32>:
  match at bs:
    case 0n bytes: Bool.pick(+List<U32>, boundary, whole(bytes), Nil{})
    case 1n+_ Nil{}: Nil{}
    case 1n+p Con{h, t}: inbox_after(p, t, U32.is_eq(h, 10))

def inbox_chunk(at: Nat, bytes: +List<U32>) -> +List<U32>:
  inbox_after(at, bytes, True{})

def no_lf(bs: +List<U32>) -> Bool:
  match bs:
    case Nil{}: True{}
    case Con{h, t}: Bool.and(Bool.not(U32.is_eq(h, 10)), no_lf(t))

# A delivery retains both its source offset and a (possibly excessive)
# requested byte count. Taking its payload from home expresses authenticity,
# not a power available to the receiver.
type Slice is Data:
  Slice{at: Nat, count: Nat}

def slice(home: +List<U32>, at: Nat, count: Nat) -> +List<U32>:
  prefix_n(List.drop(&2, U32, home, at), count)

def deliver(+copy: +List<U32>, at: Nat, +bytes: +List<U32>) -> +List<U32>:
  Bool.pick(+List<U32>, accept(length(copy), at, bytes), append(copy, bytes), copy)

def deliveries(ds: +List<Slice>, +home: +List<U32>, copy: +List<U32>) -> +List<U32>:
  match ds:
    case Nil{}: copy
    case Con{Slice{+at, n}, t}: deliveries(t, home, deliver(copy, at, slice(home, at, n)))

def Prefix(xs: +List<U32>, ys: +List<U32>) -> Type:
  match xs ys:
    case Nil{} _: Unit
    case Con{_, _} Nil{}: Empty
    case Con{a, xs1} Con{b, ys1}: {a == b : U32} & Prefix(xs1, ys1)
