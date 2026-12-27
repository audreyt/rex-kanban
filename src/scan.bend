# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E

def encode_rev(s: String, out: String) -> String:
  match s:
    case SNil{}: out
    case SCon{c,t}: encode_rev(t,E.escape_kind(E.esc_kind(c),out))

def encode(s: String) -> String:
  encode_rev(String.reverse(s),"")

type Steps is Data:
  Empty{}
  Code{c: Char, rest: Steps}
  Plain{c: Char, rest: Steps}

def finish(k: Steps, out: Maybe<&2, String>) -> Maybe<&2, String>:
  match k:
    case Empty{}: out
    case Code{c,t}: finish(t,E.unesc_pair(E.unesc_code(c),out))
    case Plain{c,t}: finish(t,E.unesc_step(E.esc_kind(c),out))

def decode_go(s: String, esc: Bool, k: Steps) -> Maybe<&2, String>:
  match s esc:
    case SNil{} False{}: finish(k,Some{""})
    case SNil{} True{}: finish(k,None{})
    case SCon{c,t} True{}: decode_go(t,False{},Code{c,k})
    case SCon{+c,t} False{}: decode_go(t,E.is_bs(c),Plain{c,k})

def decode(s: String) -> Maybe<&2, String>:
  decode_go(s,False{},Empty{})

def prepend(k: String, out: E.SplitRes) -> E.SplitRes:
  match k:
    case SNil{}: out
    case SCon{c,t}: prepend(t,E.sp_cons(c,out))

def split(tab: Bool, k: String, t: String, rest: Unit -> E.SplitRes) -> E.SplitRes:
  match tab:
    case True{}: prepend(k,E.SpOk{"",t})
    case False{}: rest(Unit{})

def collect(s: String, +k: String) -> E.SplitRes:
  match s:
    case SNil{}: prepend(k,E.SpNone{})
    case SCon{Chr{+x},+t}: split(U32.is_eq(x,9),k,t,_ => collect(t,SCon{Chr{x},k}))

def field(s: String) -> E.SplitRes:
  collect(s,"")
