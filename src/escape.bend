# SPDX-License-Identifier: CC0-1.0
import Base

# Pure lossless escaping for single-line tab-separated records + decimal Nat codec.

type EscKind is Data:
  EkBs{}
  EkNl{}
  EkCr{}
  EkTab{}
  EkEsc{}
  EkPlain{c: Char}

def is_bs(c: Char) -> Bool:
  match c:
    case Chr{x}:
      U32.is_eq(x, 92)

def esc_kind(c: Char) -> EscKind:
  match c:
    case Chr{+x}:
      Bool.pick(EscKind, U32.is_eq(x, 92), EkBs{},
        Bool.pick(EscKind, U32.is_eq(x, 10), EkNl{},
          Bool.pick(EscKind, U32.is_eq(x, 13), EkCr{},
            Bool.pick(EscKind, U32.is_eq(x, 9), EkTab{},
              Bool.pick(EscKind, U32.is_eq(x, 27), EkEsc{}, EkPlain{Chr{x}})))))

def escape_kind(k: EscKind, rest: String) -> String:
  match k:
    case EkBs{}:
      SCon{Chr{92}, SCon{Chr{92}, rest}}
    case EkNl{}:
      SCon{Chr{92}, SCon{Chr{110}, rest}}
    case EkCr{}:
      SCon{Chr{92}, SCon{Chr{114}, rest}}
    case EkTab{}:
      SCon{Chr{92}, SCon{Chr{116}, rest}}
    case EkEsc{}:
      SCon{Chr{92}, SCon{Chr{101}, rest}}
    case EkPlain{ch}:
      SCon{ch, rest}

def escape(s: String) -> String:
  match s:
    case SNil{}:
      SNil{}
    case SCon{c, t}:
      escape_kind(esc_kind(c), escape(t))

def cons_some(c: Char, m: Maybe<&2, String>) -> Maybe<&2, String>:
  match m:
    case None{}:
      None{}
    case Some{t}:
      Some{SCon{c, t}}

def unesc_code(c: Char) -> Maybe<&2, Char>:
  match c:
    case Chr{+x}:
      Bool.pick(Maybe<&2, Char>, U32.is_eq(x, 92), Some{Chr{92}},
        Bool.pick(Maybe<&2, Char>, U32.is_eq(x, 110), Some{Chr{10}},
          Bool.pick(Maybe<&2, Char>, U32.is_eq(x, 114), Some{Chr{13}},
            Bool.pick(Maybe<&2, Char>, U32.is_eq(x, 116), Some{Chr{9}},
              Bool.pick(Maybe<&2, Char>, U32.is_eq(x, 101), Some{Chr{27}}, None{})))))

def unesc_pair(mc: Maybe<&2, Char>, rest: Maybe<&2, String>) -> Maybe<&2, String>:
  match mc:
    case None{}:
      None{}
    case Some{ch}:
      cons_some(ch, rest)

def unesc_step(k: EscKind, rest: Maybe<&2, String>) -> Maybe<&2, String>:
  match k:
    case EkBs{}:
      rest
    case EkPlain{ch}:
      cons_some(ch, rest)
    case _:
      None{}

def unescape_go(s: String, esc: Bool) -> Maybe<&2, String>:
  match s esc:
    case SNil{} False{}:
      Some{SNil{}}
    case SNil{} True{}:
      None{}
    case SCon{c, t} True{}:
      unesc_pair(unesc_code(c), unescape_go(t, False{}))
    case SCon{+c, t} False{}:
      unesc_step(esc_kind(c), unescape_go(t, is_bs(c)))

def unescape(s: String) -> Maybe<&2, String>:
  unescape_go(s, False{})

def is_tab_or_nl(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_eq(x, 9), Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13)))

def no_tab(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{c, t}:
      Bool.and(Bool.not(is_tab_or_nl(c)), no_tab(t))

type SplitRes is Data:
  SpNone{}
  SpOk{head: String, rest: String}

def sp_cons(c: Char, r: SplitRes) -> SplitRes:
  match r:
    case SpNone{}:
      SpNone{}
    case SpOk{h, rest}:
      SpOk{SCon{c, h}, rest}

def take_field_if(c: Char, t: String, rest: Unit -> SplitRes, is_t: Bool) -> SplitRes:
  match is_t:
    case True{}:
      SpOk{SNil{}, t}
    case False{}:
      sp_cons(c, rest(Unit{}))

def take_field(s: String) -> SplitRes:
  match s:
    case SNil{}:
      SpNone{}
    case SCon{Chr{+x}, +t}:
      take_field_if(Chr{x}, t, _ => take_field(t), U32.is_eq(x, 9))

# Decimal Nat codec: O(log10 n) at runtime via Nat.divmod, provably bijective for all Nat.
def digit_char(r: Nat) -> Char:
  match r:
    case 0n:
      Chr{48}
    case 1n:
      Chr{49}
    case 2n:
      Chr{50}
    case 3n:
      Chr{51}
    case 4n:
      Chr{52}
    case 5n:
      Chr{53}
    case 6n:
      Chr{54}
    case 7n:
      Chr{55}
    case 8n:
      Chr{56}
    case _:
      Chr{57}

def digit_opt(c: Char) -> Maybe<&2, Nat>:
  match c:
    case Chr{+x}:
      +d = U32.sub(x, 48)
      Bool.pick(Maybe<&2, Nat>, U32.is_lt(d, 10), Some{U32.to_nat(d)}, None{})

def show_nat_step(qr: Nat & Nat, acc: String, rec: Nat -> String -> String) -> String:
  match qr:
    case (0n, r):
      SCon{digit_char(r), acc}
    case (1n+p, r):
      rec(1n+p, SCon{digit_char(r), acc})

def show_nat_go(fuel: Nat, n: Nat, acc: String) -> String:
  match fuel:
    case 0n:
      acc
    case 1n+f:
      show_nat_step(Nat.divmod(n, 10n), acc, q => a => show_nat_go(f, q, a))

def show_nat(+n: Nat) -> String:
  show_nat_go(1n+n, n, SNil{})

def add_digit(acc: Nat, md: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match md:
    case None{}:
      None{}
    case Some{d}:
      Some{Nat.add(Nat.mul(acc, 10n), d)}

def read_nat_go(s: String, acc: Maybe<&2, Nat>) -> Maybe<&2, Nat>:
  match s acc:
    case SNil{} m:
      m
    case SCon{_, _} None{}:
      None{}
    case SCon{c, t} Some{a}:
      read_nat_go(t, add_digit(a, digit_opt(c)))

def read_nat(s: String) -> Maybe<&2, Nat>:
  match s:
    case SNil{}:
      None{}
    case SCon{c, t}:
      read_nat_go(SCon{c, t}, Some{0n})

def trim_zeros(s: String) -> String:
  match s:
    case SCon{Chr{48}, SCon{c, t}}: trim_zeros(SCon{c, t})
    case other: other

def str_len_u32(s: String, acc: U32) -> U32:
  match s:
    case SNil{}: acc
    case SCon{_, t}: str_len_u32(t, U32.add(acc, 1))

def lex_le(a: String, b: String) -> Bool:
  match a b:
    case SNil{} _: True{}
    case SCon{_, _} SNil{}: False{}
    case SCon{Chr{+x}, at} SCon{Chr{+y}, bt}:
      Bool.pick(Bool, U32.is_lt(x, y), True{},
        Bool.pick(Bool, U32.is_eq(x, y), lex_le(at, bt), False{}))

def all_digits(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{Chr{+x}, t}:
      Bool.and(Bool.and(U32.is_le(48, x), U32.is_le(x, 57)), all_digits(t))

def fits_u48_str(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{c, t}:
      +raw : String = SCon{c, t}
      +tr = trim_zeros(raw)
      +n = str_len_u32(tr, 0)
      Bool.and(all_digits(raw),
        Bool.or(U32.is_lt(n, 15), Bool.and(U32.is_eq(n, 15), lex_le(tr, "281474976710650"))))

def read_nat_48_if(ok: Bool, s: String) -> Maybe<&2, Nat>:
  match ok:
    case True{}: read_nat(s)
    case False{}: None{}

def read_nat_48(+s: String) -> Maybe<&2, Nat>:
  read_nat_48_if(fits_u48_str(s), s)

def show_bool(b: Bool) -> String:
  match b:
    case True{}:
      "1"
    case False{}:
      "0"

def read_bool(+s: String) -> Maybe<&2, Bool>:
  Bool.pick(Maybe<&2, Bool>, String.eq(s, "1"), Some{True{}},
    Bool.pick(Maybe<&2, Bool>, String.eq(s, "0"), Some{False{}}, None{}))
