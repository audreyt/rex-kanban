# SPDX-License-Identifier: CC0-1.0
import Base
import ./replica.bend as R
import ./proof_arith.bend as A
import ./proof_replica.bend as P

def before_lf(+b: U32, +t: +List<U32>, tail: +List<U32>, p: R.Prefix(tail, t),
  lf: Bool, eq: {U32.is_eq(b, 10) == lf : Bool}) -> R.Prefix(R.keep(b, tail), Con{b, t}):
  match tail p lf eq:
    case Nil{} _ True{} +yes:
      %Equal.sym(Bool, U32.is_eq(b, 10), True{}, yes) :
        R.Prefix(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{}), Con{b, t})
      (Equal.sym(U32, b, 10, A.u32_eq_sound(b, 10, yes)), Unit{})
    case Nil{} _ False{} no:
      %Equal.sym(Bool, U32.is_eq(b, 10), False{}, no) :
        R.Prefix(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{}), Con{b, t})
      Unit{}
    case Con{_, _} pre _ _: ({==}, pre)

def whole_prefix(+bs: +List<U32>) -> R.Prefix(R.whole(bs), bs):
  match bs:
    case Nil{}: Unit{}
    case Con{+h, +t}: before_lf(h, t, R.whole(t), whole_prefix(t), U32.is_eq(h, 10), {==})

def ended_keep(+b: U32, tail: +List<U32>, h: {R.ends(tail, True{}) == True{} : Bool},
  lf: Bool, e: {U32.is_eq(b, 10) == lf : Bool}) -> {R.ends(R.keep(b, tail), True{}) == True{} : Bool}:
  match tail h lf e:
    case Nil{} _ True{} yes:
      %Equal.sym(Bool, U32.is_eq(b, 10), True{}, yes) :
        {R.ends(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{}), True{}) == True{} : Bool}
      {==}
    case Nil{} _ False{} no:
      %Equal.sym(Bool, U32.is_eq(b, 10), False{}, no) :
        {R.ends(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{}), True{}) == True{} : Bool}
      {==}
    case Con{_, _} ok _ _: ok

def ended_whole(+bs: +List<U32>) -> {R.ends(R.whole(bs), True{}) == True{} : Bool}:
  match bs:
    case Nil{}: {==}
    case Con{+h, +t}: ended_keep(h, R.whole(t), ended_whole(t), U32.is_eq(h, 10), {==})

def empty_or_lines(+at: Nat, +bs: +List<U32>, boundary: Bool) ->
  {R.ends(R.inbox_after(at, bs, boundary), True{}) == True{} : Bool}:
  match at bs boundary:
    case 0n bytes True{}: ended_whole(bytes)
    case 0n _ False{}: {==}
    case 1n+_ Nil{} _: {==}
    case 1n+p Con{h, t} _: empty_or_lines(p, t, U32.is_eq(h, 10))

def suffix_prefix(+at: Nat, +bs: +List<U32>, boundary: Bool) ->
  R.Prefix(R.inbox_after(at, bs, boundary), List.drop(&2, U32, bs, at)):
  match at bs boundary:
    case 0n Nil{} True{}: Unit{}
    case 0n Nil{} False{}: Unit{}
    case 0n Con{h, t} True{}: whole_prefix(Con{h, t})
    case 0n Con{_, _} False{}: Unit{}
    case 1n+_ Nil{} _: Unit{}
    case 1n+p Con{h, t} _: suffix_prefix(p, t, U32.is_eq(h, 10))

def maximal_step(+h: U32, +t: +List<U32>, trimmed: +List<U32>,
  ih: {R.no_lf(List.drop(&2, U32, t, R.length(trimmed))) == True{} : Bool},
  lf: Bool, e: {U32.is_eq(h, 10) == lf : Bool}) ->
  {R.no_lf(List.drop(&2, U32, Con{h, t}, R.length(R.keep(h, trimmed)))) == True{} : Bool}:
  match trimmed ih lf e:
    case Con{_, _} known _ _: known
    case Nil{} known True{} yes:
      %Equal.sym(Bool, U32.is_eq(h, 10), True{}, yes) :
        {R.no_lf(List.drop(&2, U32, Con{h, t}, R.length(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{})))) == True{} : Bool}
      known
    case Nil{} known False{} +no:
      %Equal.sym(Bool, U32.is_eq(h, 10), False{}, no) :
        {R.no_lf(List.drop(&2, U32, Con{h, t}, R.length(Bool.pick(+List<U32>, _, Con{10, Nil{}}, Nil{})))) == True{} : Bool}
      %Equal.sym(Bool, U32.is_eq(h, 10), False{}, no) :
        {Bool.and(Bool.not(_), R.no_lf(t)) == True{} : Bool}
      %P.drop_zero(t) : {R.no_lf(_) == True{} : Bool}
      known

def maximal(+bs: +List<U32>) -> {R.no_lf(List.drop(&2, U32, bs, R.length(R.whole(bs)))) == True{} : Bool}:
  match bs:
    case Nil{}: {==}
    case Con{+h, +t}: maximal_step(h, t, R.whole(t), maximal(t), U32.is_eq(h, 10), {==})

def selection(+at: Nat, +bs: +List<U32>, +prev: Bool) ->
  {R.inbox_after(at, bs, prev) == Bool.pick(+List<U32>, R.boundary(at, bs, prev), R.whole(List.drop(&2, U32, bs, at)), Nil{}) : +List<U32>}:
  match at bs prev:
    case 0n Nil{} True{}: {==}
    case 0n Nil{} False{}: {==}
    case 0n Con{_, _} True{}: {==}
    case 0n Con{_, _} False{}: {==}
    case 1n+_ Nil{} _: {==}
    case 1n+p Con{h, t} _: selection(p, t, U32.is_eq(h, 10))
