# SPDX-License-Identifier: CC0-1.0
import Base
import ./display.bend as D
import ./proof_arith.bend as A

def step(+x: U32, +y: U32, +a: String, +b: String, same: Bool,
  cmp: {U32.is_eq(x, y) == same : Bool},
  h: {String.eq.go(a, b, same) == True{} : Bool},
  ih: {String.eq(a, b) == True{} : Bool} -> {a == b : String}) ->
  {SCon{Chr{x}, a} == SCon{Chr{y}, b} : String}:
  match same cmp h:
    case False{} _ bad:
      A.absurd({SCon{Chr{x}, a} == SCon{Chr{y}, b} : String}, A.false_ne_true(bad))
    case True{} e ok:
      %A.u32_eq_sound(x, y, e) : {SCon{Chr{x}, a} == SCon{Chr{_}, b} : String}
      %ih(ok) : {SCon{Chr{x}, a} == SCon{Chr{x}, _} : String}
      {==}

def sound(+s: String, +t: String, h: {String.eq(s, t) == True{} : Bool}) -> {s == t : String}:
  match s t h:
    case SNil{} SNil{} _: {==}
    case SNil{} SCon{y, b} bad: A.absurd({SNil{} == SCon{y,b} : String}, A.false_ne_true(bad))
    case SCon{x, a} SNil{} bad: A.absurd({SCon{x,a} == SNil{} : String}, A.false_ne_true(bad))
    case SCon{Chr{+x}, +a} SCon{Chr{+y}, +b} e:
      step(x, y, a, b, U32.is_eq(x,y), {==}, e, k => sound(a,b,k))

def nonempty(rows: +List<String>) -> Bool:
  match rows:
    case Nil{}: False{}
    case Con{_, _}: True{}

def accepted(+s: String, +rows: +List<String>, +head: String, +tail: +List<String>, ok: Bool,
  ck: {D.agrees(s, rows) == ok : Bool},
  result: {Bool.pick(+List<String>, ok, rows, Nil{}) == Con{head,tail} : +List<String>}) ->
  {s == D.recover(Con{head,tail}) : String}:
  match ok ck result:
    case False{} _ bad:
      contra = Equal.cong(+List<String>, Bool, nonempty, Nil{}, Con{head,tail}, bad)
      A.absurd({s == D.recover(Con{head,tail}) : String}, A.false_ne_true(contra))
    case True{} eq drawn:
      Equal.trans(String, s, D.recover(rows), D.recover(Con{head,tail}),
        sound(s,D.recover(rows),eq), Equal.cong(+List<String>, String, D.recover, rows, Con{head,tail}, drawn))

def unique(+a: String, +b: String, +xs: +List<String>, +ys: +List<String>, +head: String, +tail: +List<String>,
  first: {D.verified(a,xs) == Con{head,tail} : +List<String>},
  second: {D.verified(b,ys) == Con{head,tail} : +List<String>}) -> {a == b : String}:
  Equal.trans(String, a, D.recover(Con{head,tail}), b,
    accepted(a,xs,head,tail,D.agrees(a,xs),{==},first),
    Equal.sym(String, b, D.recover(Con{head,tail}), accepted(b,ys,head,tail,D.agrees(b,ys),{==},second)))
