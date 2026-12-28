# SPDX-License-Identifier: CC0-1.0
import Base
import ./display.bend as Display
import ./calendar.bend as Calendar

# Pure display-width (CJK = 2 cells), invisible/bidi/control sanitization,
# blank-line collapsing, truncation, and never-cut wrapping shared by TUI and web.

def in_range(+x: U32, lo: U32, hi: U32) -> Bool:
  Bool.and(U32.is_ge(x, lo), U32.is_le(x, hi))

def is_ctrl(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_lt(x, 32),
        Bool.or(U32.is_eq(x, 127), in_range(x, 128, 159)))

def extra_format(+x: U32) -> Bool:
  a = Bool.or(in_range(x, 1536, 1541), Bool.or(U32.is_eq(x, 1757), U32.is_eq(x, 1807)))
  b = Bool.or(in_range(x, 2192, 2193), Bool.or(U32.is_eq(x, 2274), in_range(x, 65529, 65531)))
  c = Bool.or(U32.is_eq(x, 69821), Bool.or(U32.is_eq(x, 69837), in_range(x, 78896, 78911)))
  d = Bool.or(in_range(x, 113824, 113827), in_range(x, 119155, 119162))
  Bool.or(Bool.or(a,b), Bool.or(c,d))

def hidden_spacing(+x: U32) -> Bool:
  Bool.or(U32.is_eq(x, 160),
    Bool.or(U32.is_eq(x, 173),
      Bool.or(in_range(x, 820, 824),
        Bool.or(U32.is_eq(x, 847),
          Bool.or(U32.is_eq(x, 1564),
            Bool.or(in_range(x, 4447, 4448),
              Bool.or(U32.is_eq(x, 5760),
                Bool.or(in_range(x, 6068, 6069),
                  Bool.or(U32.is_eq(x, 6158),
                    Bool.or(in_range(x, 8192, 8207),
                      Bool.or(in_range(x, 8232, 8239),
                        Bool.or(in_range(x, 8287, 8303),
                          Bool.or(in_range(x, 8400, 8447),
                            Bool.or(U32.is_eq(x, 10240),
                              Bool.or(U32.is_eq(x, 12644),
                                Bool.or(in_range(x, 65024, 65039),
                                  Bool.or(U32.is_eq(x, 65279),
                                    Bool.or(U32.is_eq(x, 65440),
                                      Bool.or(in_range(x, 917504, 917631),
                                        in_range(x, 917760, 917999))))))))))))))))))))

def is_invisible_u32(+x: U32) -> Bool:
  Bool.or(extra_format(x), hidden_spacing(x))

def is_invisible(c: Char) -> Bool:
  match c:
    case Chr{x}: is_invisible_u32(x)

def is_hidden_inline(c: Char) -> Bool:
  match c:
    case Chr{+x}: Bool.or(is_ctrl(Chr{x}), is_invisible_u32(x))

def is_hidden_char(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.and(Bool.not(U32.is_eq(x, 10)),
        Bool.and(Bool.not(U32.is_eq(x, 9)),
          Bool.or(is_ctrl(Chr{x}), is_invisible_u32(x))))

def is_ws_ctrl(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_eq(x, 9), Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13)))

def has_ctrl(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{c, t}: Bool.or(is_ctrl(c), has_ctrl(t))

def has_hidden(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{c, t}: Bool.or(is_hidden_char(c), has_hidden(t))

def has_hidden_inline(s: String) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{c, t}: Bool.or(is_hidden_inline(c), has_hidden_inline(t))

def hex_nib(+n: U32) -> Char:
  Bool.pick(Char, U32.is_eq(n, 0), Chr{48},
    Bool.pick(Char, U32.is_eq(n, 1), Chr{49},
      Bool.pick(Char, U32.is_eq(n, 2), Chr{50},
        Bool.pick(Char, U32.is_eq(n, 3), Chr{51},
          Bool.pick(Char, U32.is_eq(n, 4), Chr{52},
            Bool.pick(Char, U32.is_eq(n, 5), Chr{53},
              Bool.pick(Char, U32.is_eq(n, 6), Chr{54},
                Bool.pick(Char, U32.is_eq(n, 7), Chr{55},
                  Bool.pick(Char, U32.is_eq(n, 8), Chr{56},
                    Bool.pick(Char, U32.is_eq(n, 9), Chr{57},
                      Bool.pick(Char, U32.is_eq(n, 10), Chr{65},
                        Bool.pick(Char, U32.is_eq(n, 11), Chr{66},
                          Bool.pick(Char, U32.is_eq(n, 12), Chr{67},
                            Bool.pick(Char, U32.is_eq(n, 13), Chr{68},
                              Bool.pick(Char, U32.is_eq(n, 14), Chr{69}, Chr{70})))))))))))))))

def fmt_uplus_char(c: Char, rest: String) -> String:
  match c:
    case Chr{+x}:
      d5 = hex_nib(U32.and(U32.shrn(x, 20n), 15))
      +d4 = hex_nib(U32.and(U32.shrn(x, 16n), 15))
      d3 = hex_nib(U32.and(U32.shrn(x, 12n), 15))
      d2 = hex_nib(U32.and(U32.shrn(x, 8n), 15))
      d1 = hex_nib(U32.and(U32.shrn(x, 4n), 15))
      d0 = hex_nib(U32.and(x, 15))
      +tail : String = SCon{d3, SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}}
      hi = Bool.pick(String, U32.is_lt(65535, x),
        Bool.pick(String, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}),
        tail)
      SCon{Chr{91}, SCon{Chr{85}, SCon{Chr{43}, hi}}}

def visible_step(c: Char, rest: String, hid: Bool) -> String:
  match hid:
    case False{}: SCon{c, rest}
    case True{}: fmt_uplus_char(c, rest)

def visible_rev(s: String, acc: String) -> String:
  match s:
    case SNil{}: acc
    case SCon{+c, t}: visible_rev(t, visible_step(c, acc, is_hidden_char(c)))

def visible_text(s: String) -> String:
  visible_rev(String.reverse(s), "")

def sanitize_step(c: Char, rest: String, ctrl: Bool, ws: Bool, inv: Bool) -> String:
  match ctrl ws inv:
    case False{} _ False{}: SCon{c, rest}
    case False{} _ True{}: fmt_uplus_char(c, rest)
    case True{} True{} _: SCon{Chr{32}, rest}
    case True{} False{} _: rest

def sanitize(s: String) -> String:
  match s:
    case SNil{}: SNil{}
    case SCon{+c, t}:
      sanitize_step(c, sanitize(t), is_ctrl(c), is_ws_ctrl(c), is_invisible(c))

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
    case SNil{}: 0n
    case SCon{c, t}: Nat.add(char_width(c), str_width(t))

def spaces(n: Nat) -> String:
  match n:
    case 0n: SNil{}
    case 1n+p: SCon{Chr{32}, spaces(p)}

def pad_right(+s: String, +w: Nat) -> String:
  +sw = str_width(s)
  Bool.pick(String, Nat.is_lt(sw, w), s ++ spaces(Nat.sub(w, sw)), s)

def rev_str(xs: String, acc: String) -> String:
  match xs:
    case SNil{}: acc
    case SCon{h, t}: rev_str(t, SCon{h, acc})

def trunc_fit_step(fits: Bool, c: Char, cw: Nat, rem: Nat, acc: String, rec: Nat -> String -> String) -> String:
  match fits:
    case True{}: rec(Nat.sub(rem, cw), SCon{c, acc})
    case False{}: rev_str(acc, SNil{})

def trunc_fit(s: String, +rem: Nat, acc: String) -> String:
  match s:
    case SNil{}: rev_str(acc, SNil{})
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
    case True{}: rest(Nat.add(cur_w, cw), SCon{c, cur}, acc)
    case False{}: rest(cw, SCon{c, SNil{}}, Con{rev_str(cur, SNil{}), acc})

def wrap_para_go(s: String, +max_w: Nat, +cur_w: Nat, cur: String, acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}: List.reverse(&2, String, Con{rev_str(cur, SNil{}), acc})
    case SCon{+c, t}:
      +cw = char_width(c)
      fits = Bool.or(Nat.is_eq(cur_w, 0n), Nat.is_le(Nat.add(cur_w, cw), max_w))
      wrap_para_if(fits, c, cw, cur_w, cur, acc, nw => nc => na => wrap_para_go(t, max_w, nw, nc, na))

def wrap_para(s: String, +max_w: Nat) -> +List<String>:
  +mw = Bool.pick(Nat, Nat.is_lt(0n, max_w), max_w, 1n)
  wrap_para_go(sanitize(s), mw, 0n, SNil{}, Nil{})

def split_nl_step(c: Char, cur: String, acc: +List<String>, is_nl: Bool, rec: String -> +List<String> -> +List<String>) -> +List<String>:
  match is_nl:
    case True{}: rec(SNil{}, Con{rev_str(cur, SNil{}), acc})
    case False{}: rec(SCon{c, cur}, acc)

def split_nl_go(s: String, cur: String, acc: +List<String>) -> +List<String>:
  match s:
    case SNil{}: List.reverse(&2, String, Con{rev_str(cur, SNil{}), acc})
    case SCon{Chr{+x}, t}:
      split_nl_step(Chr{x}, cur, acc, U32.is_eq(x, 10), nc => na => split_nl_go(t, nc, na))

def is_blank_str(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{Chr{+x}, t}:
      Bool.and(Bool.or(U32.is_eq(x, 32), Bool.or(U32.is_eq(x, 9), U32.is_eq(x, 13))), is_blank_str(t))

def collapse_blanks_step(blank: Bool, keep: Bool, h: String, blanks: Nat, rec: Nat -> +List<String>) -> +List<String>:
  match blank keep:
    case False{} _: Con{h, rec(0n)}
    case True{} True{}: Con{h, rec(1n+blanks)}
    case True{} False{}: rec(blanks)

def collapse_blanks_go(xs: +List<String>, +blanks: Nat) -> +List<String>:
  match xs:
    case Nil{}: Nil{}
    case Con{+h, t}:
      collapse_blanks_step(is_blank_str(h), Nat.is_lt(blanks, 2n), h, blanks, nb => collapse_blanks_go(t, nb))

def wrap_paras(ps: +List<String>, +max_w: Nat) -> +List<String>:
  match ps:
    case Nil{}: Nil{}
    case Con{p, t}:
      List.append(&2, String, wrap_para(p, max_w), wrap_paras(t, max_w))

def wrap_text(s: String, max_w: Nat) -> +List<String>:
  wrap_paras(collapse_blanks_go(split_nl_go(s, SNil{}, Nil{}), 0n), max_w)

def framed(prefix: String, line: String) -> String:
  prefix ++ String.reverse(SCon{Chr{124}, line})

def finish_row(wrap: Bool, prefix: String, line: String, rows: +List<String>) -> +List<String>:
  match wrap:
    case True{}: Con{framed(prefix, line), rows}
    case False{}: rows

def document_rows(s: String, +width: Nat, +used: Nat, +prefix: String, +line: String, +rows: +List<String>) -> +List<String>:
  match s:
    case SNil{}: List.reverse(&2, String, Con{framed(prefix, line), rows})
    case SCon{Chr{10}, t}: document_rows(t, width, 0n, "| ", "", Con{framed(prefix, line), rows})
    case SCon{Chr{9}, t}: document_rows(t, width, 0n, "> ", "", Con{framed(prefix, line), rows})
    case SCon{Chr{+x}, t}:
      +cells = Bool.pick(Nat, U32.is_lt(x, 128), 1n, 2n)
      +wrap = Nat.is_lt(width, Nat.add(used, cells))
      document_rows(t, width, Bool.pick(Nat, wrap, cells, Nat.add(used, cells)),
        Bool.pick(String, wrap, "> ", prefix),
        SCon{Chr{x}, Bool.pick(String, wrap, "", line)},
        finish_row(wrap, prefix, line, rows))

def expand_go(s: String, acc: String) -> String:
  match s:
    case SNil{}: String.reverse(acc)
    case SCon{Chr{92}, SCon{Chr{110}, t}}:
      expand_go(t, "  \n↵" ++ acc)
    case SCon{Chr{92}, SCon{Chr{92}, t}}:
      expand_go(t, SCon{Chr{92}, SCon{Chr{92}, acc}})
    case SCon{c, t}: expand_go(t, SCon{c, acc})

def expand_escaped_nl(s: String) -> String:
  expand_go(s, "")

def wrap_document(+s: String, width: Nat) -> +List<String>:
  Display.verified(s, document_rows(Display.encode(s, ""), Nat.max(2n, width), 0n, "| ", "", Nil{}))

def approval_lines(s: String) -> +List<String>:
  wrap_document(s, 10485760n)

def suspect(+x: U32) -> Bool:
  mixed = Bool.or(in_range(x, 880, 1327), in_range(x, 768, 879))
  variants = Bool.or(in_range(x, 65281, 65374), Bool.or(in_range(x, 119808, 120831), in_range(x, 8544, 8584)))
  Bool.or(Bool.not(Display.plain(x)), Bool.or(mixed, variants))

def caution(s: String, +spaces_seen: Nat, +breaks: Nat) -> Bool:
  match s:
    case SNil{}: False{}
    case SCon{Chr{10}, t}: caution(t, 0n, 0n)
    case SCon{Chr{32}, t}:
      Bool.or(Nat.is_le(3n, spaces_seen), caution(t, 1n+spaces_seen, 0n))
    case SCon{Chr{92}, SCon{Chr{110}, t}}:
      Bool.or(Nat.is_le(1n, breaks), caution(t, 0n, 1n+breaks))
    case SCon{Chr{+x}, t}: Bool.or(suspect(x), caution(t, 0n, 0n))

def review_warning(en: Bool) -> String:
  Bool.pick(String, en, "Check look-alike characters, spacing and escaped values.", "請核對形似字、空白與跳脫標記。")

def date_guide(+en: Bool, text: String) -> String:
  +guide = Calendar.guide(split_nl_go(text,"",Nil{}))
  Bool.pick(String, String.is_empty(guide), "",
    Bool.pick(String,en,"UTC guide, not signed:\n","UTC 對照（非簽署內容）：\n") ++ guide)

def lines_clean(xs: +List<String>) -> Bool:
  match xs:
    case Nil{}: True{}
    case Con{h, t}: Bool.and(Bool.not(has_ctrl(h)), lines_clean(t))
