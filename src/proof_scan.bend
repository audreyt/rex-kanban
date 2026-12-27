# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./scan.bend as S

def encode_acc(+s: String, +k: String) ->
  {S.encode_rev(String.reverse.go(s,k),"") == S.encode_rev(k,E.escape(s)) : String}:
  match s:
    case SNil{}: {==}
    case SCon{c,t}: encode_acc(t,SCon{c,k})

def encode(+s: String) -> {S.encode(s) == E.escape(s) : String}:
  encode_acc(s,"")

def decode_acc(+s: String, +esc: Bool, +k: S.Steps) ->
  {S.decode_go(s,esc,k) == S.finish(k,E.unescape_go(s,esc)) : Maybe<&2, String>}:
  match s esc:
    case SNil{} False{}: {==}
    case SNil{} True{}: {==}
    case SCon{c,t} True{}: decode_acc(t,False{},S.Code{c,k})
    case SCon{+c,t} False{}: decode_acc(t,E.is_bs(c),S.Plain{c,k})

def decode(+s: String) -> {S.decode(s) == E.unescape(s) : Maybe<&2, String>}:
  decode_acc(s,False{},S.Empty{})

def split_step(+x: U32, +t: String, +k: String, +tab: Bool,
  ih: {S.collect(t,SCon{Chr{x},k}) == S.prepend(SCon{Chr{x},k},E.take_field(t)) : E.SplitRes}) ->
  {S.split(tab,k,t,_ => S.collect(t,SCon{Chr{x},k})) ==
    S.prepend(k,E.take_field_if(Chr{x},t,_ => E.take_field(t),tab)) : E.SplitRes}:
  match tab:
    case True{}: {==}
    case False{}: ih

def field_acc(+s: String, +k: String) ->
  {S.collect(s,k) == S.prepend(k,E.take_field(s)) : E.SplitRes}:
  match s:
    case SNil{}: {==}
    case SCon{Chr{+x},+t}: split_step(x,t,k,U32.is_eq(x,9),field_acc(t,SCon{Chr{x},k}))

def field(+s: String) -> {S.field(s) == E.take_field(s) : E.SplitRes}:
  field_acc(s,"")
