# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./proof_arith.bend as A
import ./proof_codec.bend as PC
import ./scan.bend as S
import ./proof_scan.bend as PS

# Proofs of decimal show_nat/read_nat bijection and pull_* roundtrip helpers.

def digit_round(r: Nat, lt: {Nat.is_lt(r, 10n) == True{} : Bool}) -> {E.digit_opt(E.digit_char(r)) == Some{r} : Maybe<&2, Nat>}:
  match r lt:
    case 0n _:
      {==}
    case 1n _:
      {==}
    case 2n _:
      {==}
    case 3n _:
      {==}
    case 4n _:
      {==}
    case 5n _:
      {==}
    case 6n _:
      {==}
    case 7n _:
      {==}
    case 8n _:
      {==}
    case 9n _:
      {==}
    case 10n+p e:
      A.absurd({E.digit_opt(E.digit_char(10n+p)) == Some{10n+p} : Maybe<&2, Nat>},
        A.false_ne_true(Equal.trans(Bool, False{}, Nat.is_lt(p, 0n), True{},
          Equal.sym(Bool, Nat.is_lt(p, 0n), False{}, A.nat_not_lt_zero(p)), e)))

def digit_no_tab_cons(r: Nat, rest: String, h: {PC.no_raw_tab(rest) == True{} : Bool}) ->
  {PC.no_raw_tab(SCon{E.digit_char(r), rest}) == True{} : Bool}:
  match r:
    case 0n: h
    case 1n: h
    case 2n: h
    case 3n: h
    case 4n: h
    case 5n: h
    case 6n: h
    case 7n: h
    case 8n: h
    case 9n+_: h

def digit_no_nl_cons(r: Nat, rest: String, h: {PC.no_nl(rest) == True{} : Bool}) ->
  {PC.no_nl(SCon{E.digit_char(r), rest}) == True{} : Bool}:
  match r:
    case 0n: h
    case 1n: h
    case 2n: h
    case 3n: h
    case 4n: h
    case 5n: h
    case 6n: h
    case 7n: h
    case 8n: h
    case 9n+_: h

def show_nat_step_nrt(+f: Nat, qr: Nat & Nat, +acc: String, h: {PC.no_raw_tab(acc) == True{} : Bool},
  rec: @q: Nat -> @a: String -> {PC.no_raw_tab(a) == True{} : Bool} -> {PC.no_raw_tab(E.show_nat_go(f, q, a)) == True{} : Bool}) ->
  {PC.no_raw_tab(E.show_nat_step(qr, acc, q => a => E.show_nat_go(f, q, a))) == True{} : Bool}:
  match qr:
    case (0n, +r):
      digit_no_tab_cons(r, acc, h)
    case (1n+p, +r):
      rec(1n+p, SCon{E.digit_char(r), acc}, digit_no_tab_cons(r, acc, h))

def show_nat_go_nrt(+fuel: Nat, n: Nat, acc: String, h: {PC.no_raw_tab(acc) == True{} : Bool}) ->
  {PC.no_raw_tab(E.show_nat_go(fuel, n, acc)) == True{} : Bool}:
  match fuel:
    case 0n:
      h
    case 1n+f:
      show_nat_step_nrt(f, Nat.divmod(n, 10n), acc, h, q => a => ha => show_nat_go_nrt(f, q, a, ha))

def show_nat_nrt(+n: Nat) -> {PC.no_raw_tab(E.show_nat(n)) == True{} : Bool}:
  show_nat_go_nrt(1n+n, n, SNil{}, {==})

def show_nat_step_nnl(+f: Nat, qr: Nat & Nat, +acc: String, h: {PC.no_nl(acc) == True{} : Bool},
  rec: @q: Nat -> @a: String -> {PC.no_nl(a) == True{} : Bool} -> {PC.no_nl(E.show_nat_go(f, q, a)) == True{} : Bool}) ->
  {PC.no_nl(E.show_nat_step(qr, acc, q => a => E.show_nat_go(f, q, a))) == True{} : Bool}:
  match qr:
    case (0n, +r):
      digit_no_nl_cons(r, acc, h)
    case (1n+p, +r):
      rec(1n+p, SCon{E.digit_char(r), acc}, digit_no_nl_cons(r, acc, h))

def show_nat_go_nnl(+fuel: Nat, n: Nat, acc: String, h: {PC.no_nl(acc) == True{} : Bool}) ->
  {PC.no_nl(E.show_nat_go(fuel, n, acc)) == True{} : Bool}:
  match fuel:
    case 0n:
      h
    case 1n+f:
      show_nat_step_nnl(f, Nat.divmod(n, 10n), acc, h, q => a => ha => show_nat_go_nnl(f, q, a, ha))

def show_nat_nnl(+n: Nat) -> {PC.no_nl(E.show_nat(n)) == True{} : Bool}:
  show_nat_go_nnl(1n+n, n, SNil{}, {==})

def add9_le(+x: Nat) -> {Nat.is_le(1n+x, Nat.add(10n, x)) == True{} : Bool}:
  A.nat_le_succ_r(x, Nat.add(8n, x),
    A.nat_le_succ_r(x, Nat.add(7n, x),
      A.nat_le_succ_r(x, Nat.add(6n, x),
        A.nat_le_succ_r(x, Nat.add(5n, x),
          A.nat_le_succ_r(x, Nat.add(4n, x),
            A.nat_le_succ_r(x, Nat.add(3n, x),
              A.nat_le_succ_r(x, Nat.add(2n, x),
                A.nat_le_succ_r(x, Nat.add(1n, x),
                  A.nat_le_succ_r(x, x, A.nat_le_refl(x))))))))))

def q_le_ten_base(+qp: Nat) -> {Nat.is_le(1n+1n+qp, Nat.mul(1n+qp, 10n)) == True{} : Bool}:
  match qp:
    case 0n:
      {==}
    case 1n+p:
      A.nat_le_trans(1n+1n+1n+p, 1n+Nat.mul(1n+p, 10n), Nat.mul(1n+1n+p, 10n),
        q_le_ten_base(p), add9_le(Nat.mul(1n+p, 10n)))

def q_le_ten(+qp: Nat, +r: Nat) -> {Nat.is_le(1n+1n+qp, Nat.add(Nat.mul(1n+qp, 10n), r)) == True{} : Bool}:
  A.nat_le_trans(1n+1n+qp, Nat.mul(1n+qp, 10n), Nat.add(Nat.mul(1n+qp, 10n), r),
    q_le_ten_base(qp), A.nat_add_le_r(Nat.mul(1n+qp, 10n), r))

def q_le_g(+qp: Nat, +r: Nat, +n: Nat, +g: Nat,
  eq: {Nat.add(Nat.mul(1n+qp, 10n), r) == n : Nat},
  le: {Nat.is_le(n, 1n+g) == True{} : Bool}) -> {Nat.is_le(1n+qp, g) == True{} : Bool}:
  h1 = Equal.trans(Bool, Nat.is_le(1n+1n+qp, n), Nat.is_le(1n+1n+qp, Nat.add(Nat.mul(1n+qp, 10n), r)), True{},
    Equal.cong(Nat, Bool, k => Nat.is_le(1n+1n+qp, k), n, Nat.add(Nat.mul(1n+qp, 10n), r),
      Equal.sym(Nat, Nat.add(Nat.mul(1n+qp, 10n), r), n, eq)),
    q_le_ten(qp, r))
  A.nat_le_trans(1n+1n+qp, n, 1n+g, h1, le)

def read_show_step_q(+g: Nat, +n: Nat, +acc: String, le: {Nat.is_le(n, 1n+g) == True{} : Bool},
  +q: Nat, +r: Nat,
  +hv: {Nat.add(Nat.mul(q, 10n), r) == n : Nat},
  hl: {Nat.is_lt(r, 10n) == True{} : Bool},
  ih: @q0: Nat -> @a: String -> {Nat.is_le(q0, g) == True{} : Bool} ->
    {E.read_nat_go(E.show_nat_go(1n+g, q0, a), Some{0n}) == E.read_nat_go(a, Some{q0}) : Maybe<&2, Nat>}) ->
  {E.read_nat_go(E.show_nat_step((q, r), acc, q0 => a => E.show_nat_go(1n+g, q0, a)), Some{0n})
    == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}:
  match q hv:
    case 0n hv0:
      %Equal.sym(Maybe<&2, Nat>, E.digit_opt(E.digit_char(r)), Some{r}, digit_round(r, hl)) :
        {E.read_nat_go(acc, E.add_digit(0n, _)) == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}
      %hv0 : {E.read_nat_go(acc, Some{r}) == E.read_nat_go(acc, Some{_}) : Maybe<&2, Nat>}
      {==}
    case 1n+qp +hvs:
      e1 = Equal.sym(Maybe<&2, Nat>,
        E.read_nat_go(E.show_nat_go(1n+g, 1n+qp, SCon{E.digit_char(r), acc}), Some{0n}),
        E.read_nat_go(SCon{E.digit_char(r), acc}, Some{1n+qp}),
        ih(1n+qp, SCon{E.digit_char(r), acc}, q_le_g(qp, r, n, g, hvs, le)))
      %e1 : {_ == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}
      %Equal.sym(Maybe<&2, Nat>, E.digit_opt(E.digit_char(r)), Some{r}, digit_round(r, hl)) :
        {E.read_nat_go(acc, E.add_digit(1n+qp, _)) == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}
      %hvs : {E.read_nat_go(acc, Some{Nat.add(Nat.mul(1n+qp, 10n), r)}) == E.read_nat_go(acc, Some{_}) : Maybe<&2, Nat>}
      {==}

def read_show_step(+g: Nat, +n: Nat, +acc: String, le: {Nat.is_le(n, 1n+g) == True{} : Bool},
  qr: Nat & Nat,
  eq_val: {Nat.add(Nat.mul(Pair.fst(Nat, Nat, qr), 10n), Pair.snd(Nat, Nat, qr)) == n : Nat},
  lt_rem: {Nat.is_lt(Pair.snd(Nat, Nat, qr), 10n) == True{} : Bool},
  ih: @q: Nat -> @a: String -> {Nat.is_le(q, g) == True{} : Bool} ->
    {E.read_nat_go(E.show_nat_go(1n+g, q, a), Some{0n}) == E.read_nat_go(a, Some{q}) : Maybe<&2, Nat>}) ->
  {E.read_nat_go(E.show_nat_step(qr, acc, q => a => E.show_nat_go(1n+g, q, a)), Some{0n})
    == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}:
  match qr eq_val lt_rem:
    case (q, r) hv hl:
      read_show_step_q(g, n, acc, le, q, r, hv, hl, ih)

def read_show_nat_go(+f: Nat, +n: Nat, +acc: String, le: {Nat.is_le(n, f) == True{} : Bool}) ->
  {E.read_nat_go(E.show_nat_go(1n+f, n, acc), Some{0n}) == E.read_nat_go(acc, Some{n}) : Maybe<&2, Nat>}:
  match f n le:
    case 0n 0n _:
      {==}
    case 0n 1n+np bad:
      A.absurd({E.read_nat_go(E.show_nat_go(1n, 1n+np, acc), Some{0n}) == E.read_nat_go(acc, Some{1n+np}) : Maybe<&2, Nat>}, A.false_ne_true(bad))
    case 1n+g +m lm:
      eq0 = Equal.trans(Nat,
        Nat.add(Nat.mul(Pair.fst(Nat, Nat, Nat.divmod(m, 10n)), 10n), Pair.snd(Nat, Nat, Nat.divmod(m, 10n))),
        Nat.add(m, 0n), m, A.dm_spec_eq(m, 9n, 0n, 0n, {==}), A.nat_add_zero_r(m))
      lt0 = A.dm_spec_lt(m, 9n, 0n, 0n, {==})
      read_show_step(g, m, acc, lm, Nat.divmod(m, 10n), eq0, lt0,
        q => a => qle => read_show_nat_go(g, q, a, qle))

def read_nat_go_eq_read(s: String, ne: {String.is_empty(s) == False{} : Bool}) ->
  {E.read_nat(s) == E.read_nat_go(s, Some{0n}) : Maybe<&2, Nat>}:
  match s ne:
    case SNil{} bad:
      A.absurd({E.read_nat(SNil{}) == E.read_nat_go(SNil{}, Some{0n}) : Maybe<&2, Nat>}, A.true_ne_false(bad))
    case SCon{_, _} _:
      {==}

def show_nat_step_ne(f: Nat, qr: Nat & Nat, acc: String,
  ih: @q: Nat -> @a: String -> {String.is_empty(a) == False{} : Bool} ->
    {String.is_empty(E.show_nat_go(f, q, a)) == False{} : Bool}) ->
  {String.is_empty(E.show_nat_step(qr, acc, q => a => E.show_nat_go(f, q, a))) == False{} : Bool}:
  match qr:
    case (0n, _):
      {==}
    case (1n+p, r):
      ih(1n+p, SCon{E.digit_char(r), acc}, {==})

def show_nat_go_ne(+fuel: Nat, n: Nat, acc: String, h: {String.is_empty(acc) == False{} : Bool}) ->
  {String.is_empty(E.show_nat_go(fuel, n, acc)) == False{} : Bool}:
  match fuel:
    case 0n:
      h
    case 1n+f:
      show_nat_step_ne(f, Nat.divmod(n, 10n), acc, q => a => ha => show_nat_go_ne(f, q, a, ha))

def show_nat_ne(+n: Nat) -> {String.is_empty(E.show_nat(n)) == False{} : Bool}:
  show_nat_step_ne(n, Nat.divmod(n, 10n), SNil{}, q => a => ha => show_nat_go_ne(n, q, a, ha))

def read_show_nat(+n: Nat) -> {E.read_nat(E.show_nat(n)) == Some{n} : Maybe<&2, Nat>}:
  e1 = read_nat_go_eq_read(E.show_nat(n), show_nat_ne(n))
  e2 = read_show_nat_go(n, n, SNil{}, A.nat_le_refl(n))
  Equal.trans(Maybe<&2, Nat>, E.read_nat(E.show_nat(n)), E.read_nat_go(E.show_nat(n), Some{0n}), Some{n}, e1, e2)

def pull_f_str(+s: String, +rest: String) -> {C.pull_str(C.f_str(s, rest)) == C.POk{s, rest} : C.Pull<&2, String>}:
  %Equal.sym(String,S.encode(s),E.escape(s),PS.encode(s)) : {C.pull_str(_ ++ "\t" ++ rest) == C.POk{s,rest} : C.Pull<&2,String>}
  +line = E.escape(s) ++ "\t" ++ rest
  %Equal.sym(E.SplitRes,S.field(line),E.take_field(line),PS.field(line)) : {C.pull_str_sp(_) == C.POk{s,rest} : C.Pull<&2,String>}
  %Equal.sym(E.SplitRes, E.take_field(String.append(E.escape(s), SCon{Chr{9}, rest})), E.SpOk{E.escape(s), rest},
    PC.take_field_append(E.escape(s), rest, PC.no_raw_tab_escape(s))) : {C.pull_str_sp(_) == C.POk{s, rest} : C.Pull<&2, String>}
  %Equal.sym(Maybe<&2,String>,S.decode(E.escape(s)),E.unescape(E.escape(s)),PS.decode(E.escape(s))) : {C.pull_str_u(_,rest) == C.POk{s,rest} : C.Pull<&2,String>}
  %Equal.sym(Maybe<&2, String>, E.unescape(E.escape(s)), Some{s}, PC.unescape_escape(s)) : {C.pull_str_u(_, rest) == C.POk{s, rest} : C.Pull<&2, String>}
  {==}

def pull_f_nat(+n: Nat, +rest: String) -> {C.pull_nat(C.f_nat(n, rest)) == C.POk{n, rest} : C.Pull<&2, Nat>}:
  +line = C.f_nat(n,rest)
  %Equal.sym(E.SplitRes,S.field(line),E.take_field(line),PS.field(line)) : {C.pull_nat_sp(_) == C.POk{n,rest} : C.Pull<&2,Nat>}
  %Equal.sym(E.SplitRes, E.take_field(String.append(E.show_nat(n), SCon{Chr{9}, rest})), E.SpOk{E.show_nat(n), rest},
    PC.take_field_append(E.show_nat(n), rest, show_nat_nrt(n))) : {C.pull_nat_sp(_) == C.POk{n, rest} : C.Pull<&2, Nat>}
  %Equal.sym(Maybe<&2, Nat>, E.read_nat(E.show_nat(n)), Some{n}, read_show_nat(n)) : {C.pull_nat_r(_, rest) == C.POk{n, rest} : C.Pull<&2, Nat>}
  {==}

def pull_f_bool(b: Bool, rest: String) -> {C.pull_bool(C.f_bool(b, rest)) == C.POk{b, rest} : C.Pull<&2, Bool>}:
  match b:
    case True{}:
      {==}
    case False{}:
      {==}
