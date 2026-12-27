# SPDX-License-Identifier: CC0-1.0
import Base

# Pure display-width (CJK = 2 cells), control-char sanitization, truncation, and never-cut wrapping.

def in_range(+x: U32, lo: U32, hi: U32) -> Bool:
  Bool.and(U32.is_ge(x, lo), U32.is_le(x, hi))

def is_ctrl(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_lt(x, 32),
        Bool.or(U32.is_eq(x, 127), in_range(x, 128, 159)))

def is_ws_ctrl(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_eq(x, 9), Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13)))

def has_ctrl(s: String) -> Bool:
  match s:
    case SNil{}:
      False{}
    case SCon{c, t}:
      Bool.or(is_ctrl(c), has_ctrl(t))

def sanitize_step(c: Char, rest: String, ctrl: Bool, ws: Bool) -> String:
  match ctrl ws:
    case False{} _:
      SCon{c, rest}
    case True{} True{}:
      SCon{Chr{32}, rest}
    case True{} False{}:
      rest

def sanitize(s: String) -> String:
  match s:
    case SNil{}:
      SNil{}
    case SCon{+c, t}:
      sanitize_step(c, sanitize(t), is_ctrl(c), is_ws_ctrl(c))

def is_wide_u32(+x: U32) -> Bool:
  Bool.or(in_range(x, 4352, 4447),
    Bool.or(in_range(x, 11904, 12350),
      Bool.or(in_range(x, 12353, 13311),
        Bool.or(in_range(x, 13312, 19903),
          Bool.or(in_range(x, 19968, 40959),
            Bool.or(in_range(x, 40960, 42191),
              Bool.or(in_range(x, 44032, 55203),
                Bool.or(in_range(x, 63744, 64255),
                  Bool.or(in_range(x, 65040, 65049),
                    Bool.or(in_range(x, 65072, 65135),
                      Bool.or(in_range(x, 65281, 65376),
                        Bool.or(in_range(x, 65504, 65510),
                          in_range(x, 131072, 262141)))))))))))))

def char_width(+c: Char) -> Nat:
  match c:
    case Chr{+x}:
      Bool.pick(Nat, is_ctrl(Chr{x}), 0n,
        Bool.pick(Nat, is_wide_u32(x), 2n, 1n))

def str_width(s: String) -> Nat:
  match s:
    case SNil{}:
      0n
    case SCon{c, t}:
      Nat.add(char_width(c), str_width(t))

def spaces(n: Nat) -> String:
  match n:
    case 0n:
      SNil{}
    case 1n+p:
      SCon{Chr{32}, spaces(p)}

def pad_right(+s: String, +w: Nat) -> String:
  +sw = str_width(s)
  Bool.pick(String, Nat.is_lt(sw, w), s ++ spaces(Nat.sub(w, sw)), s)

def rev_str(xs: String, acc: String) -> String:
  match xs:
    case SNil{}:
      acc
    case SCon{h, t}:
      rev_str(t, SCon{h, acc})

def trunc_fit_step(fits: Bool, c: Char, cw: Nat, rem: Nat, acc: String, rec: Nat -> String -> String) -> String:
  match fits:
    case True{}:
      rec(Nat.sub(rem, cw), SCon{c, acc})
    case False{}:
      rev_str(acc, SNil{})

def trunc_fit(s: String, +rem: Nat, acc: String) -> String:
  match s:
    case SNil{}:
      rev_str(acc, SNil{})
    case SCon{+c, t}:
      +cw = char_width(c)
      trunc_fit_step(Nat.is_le(cw, rem), c, cw, rem, acc, nr => na => trunc_fit(t, nr, na))

def trunc_clean(+s: String, +max_w: Nat) -> String:
  +sw = str_width(s)
  Bool.pick(String, Nat.is_le(sw, max_w), s,
    Bool.pick(String, Nat.is_lt(1n, max_w), trunc_fit(s, Nat.sub(max_w, 1n), SNil{}) ++ "…",
      trunc_fit(s, max_w, SNil{})))

def trunc_width(s: String, max_w: Nat) -> String:
  trunc_clean(sanitize(s), max_w)

# Word-for-word, never-cut wrapping of sanitized text to max_w cells per line.
def wrap_para_if(fits: Bool, c: Char, cw: Nat, cur_w: Nat, cur: String, acc: +List<String>, rest: Nat -> String -> +List<String> -> +List<String>) -> +List<String>:
  match fits:
    case True{}:
      rest(Nat.add(cur_w, cw), SCon{c, cur}, acc)
    case False{}:
      rest(cw, SCon{c, SNil{}}, Con{rev_str(cur, SNil{}), acc})

def wrap_para_go(s: String, +max_w: Nat, +cur_w: Nat, cur: String, acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}:
      List.reverse(&2, String, Con{rev_str(cur, SNil{}), acc})
    case SCon{+c, t}:
      +cw = char_width(c)
      fits = Bool.or(Nat.is_eq(cur_w, 0n), Nat.is_le(Nat.add(cur_w, cw), max_w))
      wrap_para_if(fits, c, cw, cur_w, cur, acc, nw => nc => na => wrap_para_go(t, max_w, nw, nc, na))

def wrap_para(s: String, +max_w: Nat) -> +List<String>:
  +mw = Bool.pick(Nat, Nat.is_lt(0n, max_w), max_w, 1n)
  wrap_para_go(sanitize(s), mw, 0n, SNil{}, Nil{})

def split_nl_step(c: Char, cur: String, acc: +List<String>, is_nl: Bool, rec: String -> +List<String> -> +List<String>) -> +List<String>:
  match is_nl:
    case True{}:
      rec(SNil{}, Con{rev_str(cur, SNil{}), acc})
    case False{}:
      rec(SCon{c, cur}, acc)

def split_nl_go(s: String, cur: String, acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}:
      List.reverse(&2, String, Con{rev_str(cur, SNil{}), acc})
    case SCon{Chr{+x}, t}:
      split_nl_step(Chr{x}, cur, acc, U32.is_eq(x, 10), nc => na => split_nl_go(t, nc, na))

def wrap_paras(ps: +List<String>, +max_w: Nat) -> +List<String>:
  match ps:
    case Nil{}:
      Nil{}
    case Con{p, t}:
      List.append(&2, String, wrap_para(p, max_w), wrap_paras(t, max_w))

def wrap_text(s: String, max_w: Nat) -> +List<String>:
  wrap_paras(split_nl_go(s, SNil{}, Nil{}), max_w)

def lines_clean(xs: +List<String>) -> Bool:
  match xs:
    case Nil{}:
      True{}
    case Con{h, t}:
      Bool.and(Bool.not(has_ctrl(h)), lines_clean(t))
