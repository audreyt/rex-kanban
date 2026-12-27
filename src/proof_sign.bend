# SPDX-License-Identifier: CC0-1.0
import Base
import ./model.bend as M
import ./sign_text.bend as ST
import ./escape.bend as E
import ./proof_codec.bend as PC
import ./proof_nat.bend as PN
import ./proof_arith.bend as A
import ./scan.bend as S
import ./proof_scan.bend as PS

# A left inverse on the image of the actual v2 encoder. No assumptions
# about the contents of any field, and no use of a hash or signature.
def skip(prefix: String, s: String) -> String:
  match prefix:
    case SNil{}: s
    case SCon{_, t}:
      match s:
        case SCon{_, u}: skip(t, u)
        case SNil{}: SNil{}

def skip_label(+prefix: String, +suffix: String) -> {skip(prefix, prefix ++ suffix) == suffix : String}:
  match prefix:
    case SNil{}: {==}
    case SCon{_, t}: skip_label(t, suffix)

def split(s: String) -> E.SplitRes:
  match s:
    case SNil{}: E.SpNone{}
    case SCon{+c, +t}:
      Bool.pick(E.SplitRes, PC.is_nl_c(c), E.SpOk{"", t}, E.sp_cons(c, split(t)))

def split_step(+c: Char, +t: String, +suffix: String, nl: Bool, e: {PC.is_nl_c(c) == nl : Bool},
  h: {Bool.and(Bool.not(nl), PC.no_nl(t)) == True{} : Bool},
  ih: {PC.no_nl(t) == True{} : Bool} -> {split(t ++ "\n" ++ suffix) == E.SpOk{t, suffix} : E.SplitRes}) ->
  {split(SCon{c, t} ++ "\n" ++ suffix) == E.SpOk{SCon{c, t}, suffix} : E.SplitRes}:
  match nl e h:
    case True{} _ bad: A.absurd({split(SCon{c, t} ++ "\n" ++ suffix) == E.SpOk{SCon{c, t}, suffix} : E.SplitRes}, A.false_ne_true(bad))
    case False{} is_f clean:
      %Equal.sym(Bool, PC.is_nl_c(c), False{}, is_f) :
        {Bool.pick(E.SplitRes, _, E.SpOk{"", t ++ "\n" ++ suffix}, E.sp_cons(c, split(t ++ "\n" ++ suffix))) == E.SpOk{SCon{c, t}, suffix} : E.SplitRes}
      Equal.cong(E.SplitRes, E.SplitRes, r => E.sp_cons(c, r), split(t ++ "\n" ++ suffix), E.SpOk{t, suffix}, ih(clean))

def split_append(+s: String, +suffix: String, clean: {PC.no_nl(s) == True{} : Bool}) ->
  {split(s ++ "\n" ++ suffix) == E.SpOk{s, suffix} : E.SplitRes}:
  match s clean:
    case SNil{} _: {==}
    case SCon{+c, +t} h: split_step(c, t, suffix, PC.is_nl_c(c), {==}, h, ok => split_append(t, suffix, ok))

def text(m: Maybe<&2, String>) -> String:
  match m:
    case Some{s}: s
    case None{}: ""

def number(m: Maybe<&2, Nat>) -> Nat:
  match m:
    case Some{n}: n
    case None{}: 0n

def read_field(part: E.SplitRes, rest: String -> +List<String>) -> +List<String>:
  match part:
    case E.SpNone{}: Nil{}
    case E.SpOk{raw, s}: Con{text(E.unescape(raw)), rest(s)}

def read_n(n: Nat, +i: Nat, s: String) -> +List<String>:
  match n:
    case 0n: Nil{}
    case 1n+p: read_field(split(skip(ST.label(i), s)), tail => read_n(p, 1n+i, tail))

def read_render(+xs: +List<String>, +i: Nat) ->
  {read_n(List.length(&2, String, xs), i, ST.render(xs, i)) == xs : +List<String>}:
  match xs:
    case Nil{}: {==}
    case Con{+h, +t}:
      +tail = ST.render(t, 1n+i)
      +data = E.escape(h) ++ "\n" ++ tail
      +n = List.length(&2, String, t)
      %Equal.sym(String,S.encode(h),E.escape(h),PS.encode(h)) :
        {read_n(1n+n,i,ST.label(i) ++ _ ++ "\n" ++ tail) == Con{h,t} : +List<String>}
      %Equal.sym(String, skip(ST.label(i), ST.label(i) ++ data), data, skip_label(ST.label(i), data)) :
        {read_field(split(_), s => read_n(n, 1n+i, s)) == Con{h, t} : +List<String>}
      %Equal.sym(E.SplitRes, split(data), E.SpOk{E.escape(h), tail}, split_append(E.escape(h), tail, PC.no_nl_escape(h))) :
        {read_field(_, s => read_n(n, 1n+i, s)) == Con{h, t} : +List<String>}
      %Equal.sym(Maybe<&2, String>, E.unescape(E.escape(h)), Some{h}, PC.unescape_escape(h)) :
        {Con{text(_), read_n(n, 1n+i, tail)} == Con{h, t} : +List<String>}
      Equal.cong(+List<String>, +List<String>, rest => Con{h, rest}, read_n(n, 1n+i, tail), t, read_render(t, 1n+i))

def restore(xs: +List<String>) -> ST.AnswerFields:
  match xs:
    case ch <> q <> seal <> jk <> kd <> ti <> bd <> dt <> rc <> wh <> mw <> cs <> Nil{}:
      ST.Fields{number(E.read_nat(q)), number(E.read_nat(seal)), ch, jk, kd, ti, bd, dt, rc, wh, mw, cs}
    case _: ST.Fields{0n, 0n, "", "", "", "", "", "", "", "", "", ""}

def decode(s: String) -> ST.AnswerFields:
  restore(read_n(12n, 0n, skip("kanban-answer-v2\n", s)))

def round(+f: ST.AnswerFields) -> {decode(ST.encode(f)) == f : ST.AnswerFields}:
  match f:
    case ST.Fields{+q, +sl, +ch, +jk, +kd, +ti, +bd, +dt, +rc, +wh, +mw, +cs}:
      +fields : ST.AnswerFields = ST.Fields{q, sl, ch, jk, kd, ti, bd, dt, rc, wh, mw, cs}
      +xs = ST.values(fields)
      %Equal.sym(+List<String>, read_n(12n, 0n, ST.render(xs, 0n)), xs, read_render(xs, 0n)) :
        {restore(_) == fields : ST.AnswerFields}
      %Equal.sym(Maybe<&2, Nat>, E.read_nat(E.show_nat(q)), Some{q}, PN.read_show_nat(q)) :
        {ST.Fields{number(_), number(E.read_nat(E.show_nat(sl))), ch, jk, kd, ti, bd, dt, rc, wh, mw, cs} == fields : ST.AnswerFields}
      %Equal.sym(Maybe<&2, Nat>, E.read_nat(E.show_nat(sl)), Some{sl}, PN.read_show_nat(sl)) :
        {ST.Fields{q, number(_), ch, jk, kd, ti, bd, dt, rc, wh, mw, cs} == fields : ST.AnswerFields}
      {==}

def injective(+q: M.QRec, +r: M.QRec, +a: String, +b: String,
  eq: {ST.sign_text_answer(q, a) == ST.sign_text_answer(r, b) : String}) ->
  {ST.fields(q, a) == ST.fields(r, b) : ST.AnswerFields}:
  +left = ST.fields(q, a)
  +right = ST.fields(r, b)
  +x = ST.encode(left)
  +y = ST.encode(right)
  Equal.trans(ST.AnswerFields, left, decode(x), right, Equal.sym(ST.AnswerFields, decode(x), left, round(left)),
    Equal.trans(ST.AnswerFields, decode(x), decode(y), right, Equal.cong(String, ST.AnswerFields, decode, x, y, eq), round(right)))
