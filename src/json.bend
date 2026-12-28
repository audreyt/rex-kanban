# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E

# Pure RFC 8259 JSON serializer used by the web board adapter.

def hex_dig(+n: U32) -> Char:
  Bool.pick(Char, U32.is_lt(n, 10), Chr{U32.add(48, n)}, Chr{U32.add(87, n)})

def enc_hex4(+x: U32, rest: String) -> String:
  +d3 = U32.and(U32.shrn(x, 12n), 15)
  +d2 = U32.and(U32.shrn(x, 8n), 15)
  +d1 = U32.and(U32.shrn(x, 4n), 15)
  +d0 = U32.and(x, 15)
  SCon{hex_dig(d3), SCon{hex_dig(d2), SCon{hex_dig(d1), SCon{hex_dig(d0), rest}}}}

def jesc_char(+x: U32, +rest: String) -> String:
  Bool.pick(String, U32.is_eq(x, 34), SCon{Chr{92}, SCon{Chr{34}, rest}},
    Bool.pick(String, U32.is_eq(x, 92), SCon{Chr{92}, SCon{Chr{92}, rest}},
      Bool.pick(String, U32.is_eq(x, 10), SCon{Chr{92}, SCon{Chr{110}, rest}},
        Bool.pick(String, U32.is_eq(x, 13), SCon{Chr{92}, SCon{Chr{114}, rest}},
          Bool.pick(String, U32.is_eq(x, 9), SCon{Chr{92}, SCon{Chr{116}, rest}},
            Bool.pick(String, U32.is_lt(x, 32),
              SCon{Chr{92}, SCon{Chr{117}, enc_hex4(x, rest)}},
              SCon{Chr{x}, rest}))))))

def jesc_rev(s: String, out: String) -> String:
  match s:
    case SNil{}: out
    case SCon{Chr{x}, t}: jesc_rev(t, jesc_char(x, out))

def jstr(s: String) -> String:
  SCon{Chr{34}, jesc_rev(String.reverse(s), SCon{Chr{34}, SNil{}})}

def jbool(b: Bool) -> String:
  match b:
    case True{}: "true"
    case False{}: "false"

def jnat(n: Nat) -> String:
  E.show_nat(n)

def jkv(k: String, v: String) -> String:
  jstr(k) ++ ":" ++ v

def join_comma(xs: +List<String>) -> String:
  match xs:
    case Nil{}: ""
    case Con{h, Nil{}}: h
    case Con{h, Con{h2, t}}: h ++ "," ++ join_comma(Con{h2, t})

def jarr(xs: +List<String>) -> String:
  "[" ++ join_comma(xs) ++ "]"

def jobj(xs: +List<String>) -> String:
  "{" ++ join_comma(xs) ++ "}"

def map_jstr(xs: +List<String>) -> +List<String>:
  match xs:
    case Nil{}: Nil{}
    case Con{h, t}: Con{jstr(h), map_jstr(t)}

def jstr_list(xs: +List<String>) -> String:
  jarr(map_jstr(xs))
