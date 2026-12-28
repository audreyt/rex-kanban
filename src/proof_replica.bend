# SPDX-License-Identifier: CC0-1.0
import Base
import ./replica.bend as R
import ./proof_arith.bend as A
import ./proof_r3.bend as G
import ./fold.bend as F
import ./role.bend as Role
import ./action.bend as AC
import ./proof_diff.bend as PD

def eq_sound(+a: Nat, +b: Nat, h: {Nat.is_eq(a, b) == True{} : Bool}) -> {a == b : Nat}:
  match a b h:
    case 0n 0n _: {==}
    case 0n 1n+p bad: A.absurd({0n == 1n+p : Nat}, A.false_ne_true(bad))
    case 1n+p 0n bad: A.absurd({1n+p == 0n : Nat}, A.false_ne_true(bad))
    case 1n+p 1n+q e: Equal.cong(Nat, Nat, z => 1n+z, p, q, eq_sound(p, q, e))

def take_prefix(+ys: +List<U32>, n: Nat) -> R.Prefix(R.prefix_n(ys, n), ys):
  match ys n:
    case Nil{} _: Unit{}
    case Con{_, _} 0n: Unit{}
    case Con{_, +t} 1n+p: ({==}, take_prefix(t, p))

def drop_zero(+xs: +List<U32>) -> {List.drop(&2, U32, xs, 0n) == xs : +List<U32>}:
  match xs:
    case Nil{}: {==}
    case Con{_, _}: {==}

def extend(+xs: +List<U32>, +ys: +List<U32>, +n: Nat, pre: R.Prefix(xs, ys)) ->
  R.Prefix(R.append(xs, R.slice(ys, R.length(xs), n)), ys):
  match xs ys pre:
    case Nil{} +home _:
      %Equal.sym(+List<U32>, List.drop(&2, U32, home, 0n), home, drop_zero(home)) :
        R.Prefix(R.prefix_n(_, n), home)
      take_prefix(home, n)
    case Con{_, _} Nil{} bad: match bad:
    case Con{_, +t} Con{_, +u} Tuple{h, rest}: (h, extend(t, u, n, rest))

def step(+xs: +List<U32>, +ys: +List<U32>, +at: Nat, +n: Nat, ok: Bool,
  h: {R.accept(R.length(xs), at, R.slice(ys, at, n)) == ok : Bool}, pre: R.Prefix(xs, ys)) ->
  R.Prefix(Bool.pick(+List<U32>, ok, R.append(xs, R.slice(ys, at, n)), xs), ys):
  match ok h:
    case False{} _: pre
    case True{} e:
      valid = G.bool_and_l(Nat.is_eq(R.length(xs), at), R.ends(R.slice(ys, at, n), False{}), e)
      %eq_sound(R.length(xs), at, valid) : R.Prefix(R.append(xs, R.slice(ys, _, n)), ys)
      extend(xs, ys, n, pre)

def preserve(ds: +List<R.Slice>, +home: +List<U32>, +copy: +List<U32>, p: R.Prefix(copy, home)) ->
  R.Prefix(R.deliveries(ds, home, copy), home):
  match ds:
    case Nil{}: p
    case Con{R.Slice{+at, +n}, t}:
      +payload = R.slice(home, at, n)
      preserve(t, home, R.deliver(copy, at, payload), step(copy, home, at, n, R.accept(R.length(copy), at, payload), {==}, p))

def at_prefix(+xs: +List<U32>, +ys: +List<U32>, p: R.Prefix(xs, ys)) ->
  {xs == R.prefix_n(ys, R.length(xs)) : +List<U32>}:
  match xs ys p:
    case Nil{} Nil{} _: {==}
    case Nil{} Con{_, _} _: {==}
    case Con{_, _} Nil{} bad: match bad:
    case Con{+a, +t} Con{+b, +u} Tuple{eq, rest}:
      %eq : {Con{a, t} == Con{_, R.prefix_n(u, R.length(t))} : +List<U32>}
      Equal.cong(+List<U32>, +List<U32>, z => Con{a, z}, t, R.prefix_n(u, R.length(t)), at_prefix(t, u, rest))

def take_length(+ys: +List<U32>) -> {R.prefix_n(ys, R.length(ys)) == ys : +List<U32>}:
  match ys:
    case Nil{}: {==}
    case Con{+h, +t}: Equal.cong(+List<U32>, +List<U32>, z => Con{h, z}, R.prefix_n(t, R.length(t)), t, take_length(t))

# The disk decoder is deliberately arbitrary. Identical physical bytes must
# fold identically for *every* decoder, including the native UTF-8/LF reader.
def prefix_state(+copy: +List<U32>, +home: +List<U32>, p: R.Prefix(copy, home),
  decode: +List<U32> -> +List<String>, +acc: F.FoldAcc) ->
  {F.fold_lines(decode(copy), acc) == F.fold_lines(decode(R.prefix_n(home, R.length(copy))), acc) : F.FoldAcc}:
  Equal.cong(+List<U32>, F.FoldAcc, bytes => F.fold_lines(decode(bytes), acc),
    copy, R.prefix_n(home, R.length(copy)), at_prefix(copy, home, p))

def full_state(+copy: +List<U32>, +home: +List<U32>, p: R.Prefix(copy, home),
  same: {R.length(copy) == R.length(home) : Nat}, decode: +List<U32> -> +List<String>, +acc: F.FoldAcc) ->
  {F.fold_lines(decode(copy), acc) == F.fold_lines(decode(home), acc) : F.FoldAcc}:
  mid = Equal.cong(Nat, +List<U32>, z => R.prefix_n(home, z), R.length(copy), R.length(home), same)
  all = Equal.trans(+List<U32>, copy, R.prefix_n(home, R.length(copy)), home, at_prefix(copy, home, p),
    Equal.trans(+List<U32>, R.prefix_n(home, R.length(copy)), R.prefix_n(home, R.length(home)), home, mid, take_length(home)))
  Equal.cong(+List<U32>, F.FoldAcc, bytes => F.fold_lines(decode(bytes), acc), copy, home, all)


def accept_at_end(+copy: +List<U32>, +bytes: +List<U32>, closed: {R.ends(bytes, False{}) == True{} : Bool}) ->
  {R.deliver(copy, R.length(copy), bytes) == R.append(copy, bytes) : +List<U32>}:
  %Equal.sym(Bool, Nat.is_eq(R.length(copy), R.length(copy)), True{}, PD.nat_eq_refl(R.length(copy))) :
    {Bool.pick(+List<U32>, Bool.and(_, R.ends(bytes, False{})), R.append(copy, bytes), copy) == R.append(copy, bytes) : +List<U32>}
  %Equal.sym(Bool, R.ends(bytes, False{}), True{}, closed) :
    {Bool.pick(+List<U32>, _, R.append(copy, bytes), copy) == R.append(copy, bytes) : +List<U32>}
  {==}

def follow_read_only(input: Role.Input) -> {Role.writes_ledger(Role.effect(Role.Follow{}, input)) == False{} : Bool}:
  match input:
    case Role.Start{_}: {==}
    case Role.PollFiles{}: {==}
    case Role.KeyAction{AC.ActNone{_}}: {==}
    case Role.KeyAction{AC.ActQuit{}}: {==}
    case Role.KeyAction{AC.ActOpen{_, _}}: {==}
    case Role.KeyAction{AC.ActSeen{_, _}}: {==}
    case Role.KeyAction{AC.ActApprove{_, _, _}}: {==}
    case Role.KeyAction{AC.ActDecline{_, _, _}}: {==}
    case Role.KeyAction{AC.ActDismiss{_, _}}: {==}
    case Role.KeyAction{AC.ActCancelHold{_, _}}: {==}
    case Role.KeyAction{AC.ActStop{_}}: {==}

def complete_lines(+home: +List<String>, n: Nat, +acc: F.FoldAcc) ->
  {F.fold_lines(List.drop(&2, String, home, n), F.fold_lines(List.take(&2, String, home, n), acc)) == F.fold_lines(home, acc) : F.FoldAcc}:
  match home n:
    case Nil{} _: {==}
    case Con{_, _} 0n: {==}
    case Con{h, t} 1n+p: complete_lines(t, p, F.fold_line(acc, h))

def reject(+copy: +List<U32>, +at: Nat, +bs: +List<U32>, no: {Bool.and(Nat.is_eq(R.length(copy), at), R.ends(bs, False{})) == False{} : Bool}) ->
  {R.deliver(copy, at, bs) == copy : +List<U32>}:
  %Equal.sym(Bool, Bool.and(Nat.is_eq(R.length(copy), at), R.ends(bs, False{})), False{}, no) :
    {Bool.pick(+List<U32>, _, R.append(copy, bs), copy) == copy : +List<U32>}
  {==}
