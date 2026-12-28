# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./model.bend as M
import ./width.bend as U
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./osc.bend as OS
import ./proof_arith.bend as A

# Proofs of escape-sequence sanitization, screen cleanliness, and diff silence.

type CharPred is Data:
  CpCtrl{}
  CpHid{}
  CpHidInl{}

def eval_cp(k: CharPred, c: Char) -> Bool:
  match k:
    case CpCtrl{}: U.is_ctrl(c)
    case CpHid{}: U.is_hidden_char(c)
    case CpHidInl{}: U.is_hidden_inline(c)

def pick_char_false(k: CharPred, b: Bool, x: Char, y: Char,
  hx: {eval_cp(k, x) == False{} : Bool}, hy: {eval_cp(k, y) == False{} : Bool}) ->
  {eval_cp(k, Bool.pick(Char, b, x, y)) == False{} : Bool}:
  match b:
    case True{}: hx
    case False{}: hy

def pick_str_false(f: String -> Bool, b: Bool, x: String, y: String,
  hx: {f(x) == False{} : Bool}, hy: {f(y) == False{} : Bool}) ->
  {f(Bool.pick(String, b, x, y)) == False{} : Bool}:
  match b:
    case True{}: hx
    case False{}: hy

def or_false(+a: Bool, +b: Bool, ha: {a == False{} : Bool}, hb: {b == False{} : Bool}) ->
  {Bool.or(a, b) == False{} : Bool}:
  %Equal.sym(Bool, a, False{}, ha) : {Bool.or(_, b) == False{} : Bool}
  hb

def hex_nib_false(+k: CharPred, +n: U32,
  h0: {eval_cp(k, Chr{48}) == False{} : Bool}, h1: {eval_cp(k, Chr{49}) == False{} : Bool},
  h2: {eval_cp(k, Chr{50}) == False{} : Bool}, h3: {eval_cp(k, Chr{51}) == False{} : Bool},
  h4: {eval_cp(k, Chr{52}) == False{} : Bool}, h5: {eval_cp(k, Chr{53}) == False{} : Bool},
  h6: {eval_cp(k, Chr{54}) == False{} : Bool}, h7: {eval_cp(k, Chr{55}) == False{} : Bool},
  h8: {eval_cp(k, Chr{56}) == False{} : Bool}, h9: {eval_cp(k, Chr{57}) == False{} : Bool},
  ha: {eval_cp(k, Chr{65}) == False{} : Bool}, hb: {eval_cp(k, Chr{66}) == False{} : Bool},
  hc: {eval_cp(k, Chr{67}) == False{} : Bool}, hd: {eval_cp(k, Chr{68}) == False{} : Bool},
  he: {eval_cp(k, Chr{69}) == False{} : Bool}, hf: {eval_cp(k, Chr{70}) == False{} : Bool}) ->
  {eval_cp(k, U.hex_nib(n)) == False{} : Bool}:
  +c14 = Bool.pick(Char, U32.is_eq(n, 14), Chr{69}, Chr{70})
  +c13 = Bool.pick(Char, U32.is_eq(n, 13), Chr{68}, c14)
  +c12 = Bool.pick(Char, U32.is_eq(n, 12), Chr{67}, c13)
  +c11 = Bool.pick(Char, U32.is_eq(n, 11), Chr{66}, c12)
  +c10 = Bool.pick(Char, U32.is_eq(n, 10), Chr{65}, c11)
  +c9 = Bool.pick(Char, U32.is_eq(n, 9), Chr{57}, c10)
  +c8 = Bool.pick(Char, U32.is_eq(n, 8), Chr{56}, c9)
  +c7 = Bool.pick(Char, U32.is_eq(n, 7), Chr{55}, c8)
  +c6 = Bool.pick(Char, U32.is_eq(n, 6), Chr{54}, c7)
  +c5 = Bool.pick(Char, U32.is_eq(n, 5), Chr{53}, c6)
  +c4 = Bool.pick(Char, U32.is_eq(n, 4), Chr{52}, c5)
  +c3 = Bool.pick(Char, U32.is_eq(n, 3), Chr{51}, c4)
  +c2 = Bool.pick(Char, U32.is_eq(n, 2), Chr{50}, c3)
  +c1 = Bool.pick(Char, U32.is_eq(n, 1), Chr{49}, c2)
  p14 = pick_char_false(k, U32.is_eq(n, 14), Chr{69}, Chr{70}, he, hf)
  p13 = pick_char_false(k, U32.is_eq(n, 13), Chr{68}, c14, hd, p14)
  p12 = pick_char_false(k, U32.is_eq(n, 12), Chr{67}, c13, hc, p13)
  p11 = pick_char_false(k, U32.is_eq(n, 11), Chr{66}, c12, hb, p12)
  p10 = pick_char_false(k, U32.is_eq(n, 10), Chr{65}, c11, ha, p11)
  p9 = pick_char_false(k, U32.is_eq(n, 9), Chr{57}, c10, h9, p10)
  p8 = pick_char_false(k, U32.is_eq(n, 8), Chr{56}, c9, h8, p9)
  p7 = pick_char_false(k, U32.is_eq(n, 7), Chr{55}, c8, h7, p8)
  p6 = pick_char_false(k, U32.is_eq(n, 6), Chr{54}, c7, h6, p7)
  p5 = pick_char_false(k, U32.is_eq(n, 5), Chr{53}, c6, h5, p6)
  p4 = pick_char_false(k, U32.is_eq(n, 4), Chr{52}, c5, h4, p5)
  p3 = pick_char_false(k, U32.is_eq(n, 3), Chr{51}, c4, h3, p4)
  p2 = pick_char_false(k, U32.is_eq(n, 2), Chr{50}, c3, h2, p3)
  p1 = pick_char_false(k, U32.is_eq(n, 1), Chr{49}, c2, h1, p2)
  pick_char_false(k, U32.is_eq(n, 0), Chr{48}, c1, h0, p1)

def hex_nib_not_ctrl(n: U32) -> {U.is_ctrl(U.hex_nib(n)) == False{} : Bool}:
  hex_nib_false(CpCtrl{}, n, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==})

def hex_nib_not_hid(n: U32) -> {U.is_hidden_char(U.hex_nib(n)) == False{} : Bool}:
  hex_nib_false(CpHid{}, n, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==})

def hex_nib_not_hid_inl(n: U32) -> {U.is_hidden_inline(U.hex_nib(n)) == False{} : Bool}:
  hex_nib_false(CpHidInl{}, n, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==}, {==})

def fmt_uplus_clean(c: Char, +rest: String, hr: {U.has_ctrl(rest) == False{} : Bool}) ->
  {U.has_ctrl(U.fmt_uplus_char(c, rest)) == False{} : Bool}:
  match c:
    case Chr{+x}:
      +d5 = U.hex_nib(U32.and(U32.shrn(x, 20n), 15))
      +d4 = U.hex_nib(U32.and(U32.shrn(x, 16n), 15))
      +d3 = U.hex_nib(U32.and(U32.shrn(x, 12n), 15))
      +d2 = U.hex_nib(U32.and(U32.shrn(x, 8n), 15))
      +d1 = U.hex_nib(U32.and(U32.shrn(x, 4n), 15))
      +d0 = U.hex_nib(U32.and(x, 15))
      h0 = or_false(U.is_ctrl(d0), U.has_ctrl(SCon{Chr{93}, rest}), hex_nib_not_ctrl(U32.and(x, 15)), hr)
      h1 = or_false(U.is_ctrl(d1), U.has_ctrl(SCon{d0, SCon{Chr{93}, rest}}), hex_nib_not_ctrl(U32.and(U32.shrn(x, 4n), 15)), h0)
      h2 = or_false(U.is_ctrl(d2), U.has_ctrl(SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}), hex_nib_not_ctrl(U32.and(U32.shrn(x, 8n), 15)), h1)
      +tail : String = SCon{d3, SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}}
      +ht = or_false(U.is_ctrl(d3), U.has_ctrl(SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}), hex_nib_not_ctrl(U32.and(U32.shrn(x, 12n), 15)), h2)
      +h4 = or_false(U.is_ctrl(d4), U.has_ctrl(tail), hex_nib_not_ctrl(U32.and(U32.shrn(x, 16n), 15)), ht)
      h5 = or_false(U.is_ctrl(d5), U.has_ctrl(SCon{d4, tail}), hex_nib_not_ctrl(U32.and(U32.shrn(x, 20n), 15)), h4)
      pick_str_false(U.has_ctrl, U32.is_lt(65535, x),
        Bool.pick(String, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}), tail,
        pick_str_false(U.has_ctrl, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}, h5, h4),
        ht)

def fmt_uplus_no_hid(c: Char, +rest: String, hr: {U.has_hidden(rest) == False{} : Bool}) ->
  {U.has_hidden(U.fmt_uplus_char(c, rest)) == False{} : Bool}:
  match c:
    case Chr{+x}:
      +d5 = U.hex_nib(U32.and(U32.shrn(x, 20n), 15))
      +d4 = U.hex_nib(U32.and(U32.shrn(x, 16n), 15))
      +d3 = U.hex_nib(U32.and(U32.shrn(x, 12n), 15))
      +d2 = U.hex_nib(U32.and(U32.shrn(x, 8n), 15))
      +d1 = U.hex_nib(U32.and(U32.shrn(x, 4n), 15))
      +d0 = U.hex_nib(U32.and(x, 15))
      h0 = or_false(U.is_hidden_char(d0), U.has_hidden(SCon{Chr{93}, rest}), hex_nib_not_hid(U32.and(x, 15)), hr)
      h1 = or_false(U.is_hidden_char(d1), U.has_hidden(SCon{d0, SCon{Chr{93}, rest}}), hex_nib_not_hid(U32.and(U32.shrn(x, 4n), 15)), h0)
      h2 = or_false(U.is_hidden_char(d2), U.has_hidden(SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}), hex_nib_not_hid(U32.and(U32.shrn(x, 8n), 15)), h1)
      +tail : String = SCon{d3, SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}}
      +ht = or_false(U.is_hidden_char(d3), U.has_hidden(SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}), hex_nib_not_hid(U32.and(U32.shrn(x, 12n), 15)), h2)
      +h4 = or_false(U.is_hidden_char(d4), U.has_hidden(tail), hex_nib_not_hid(U32.and(U32.shrn(x, 16n), 15)), ht)
      h5 = or_false(U.is_hidden_char(d5), U.has_hidden(SCon{d4, tail}), hex_nib_not_hid(U32.and(U32.shrn(x, 20n), 15)), h4)
      pick_str_false(U.has_hidden, U32.is_lt(65535, x),
        Bool.pick(String, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}), tail,
        pick_str_false(U.has_hidden, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}, h5, h4),
        ht)

def fmt_uplus_no_hid_inl(c: Char, +rest: String, hr: {U.has_hidden_inline(rest) == False{} : Bool}) ->
  {U.has_hidden_inline(U.fmt_uplus_char(c, rest)) == False{} : Bool}:
  match c:
    case Chr{+x}:
      +d5 = U.hex_nib(U32.and(U32.shrn(x, 20n), 15))
      +d4 = U.hex_nib(U32.and(U32.shrn(x, 16n), 15))
      +d3 = U.hex_nib(U32.and(U32.shrn(x, 12n), 15))
      +d2 = U.hex_nib(U32.and(U32.shrn(x, 8n), 15))
      +d1 = U.hex_nib(U32.and(U32.shrn(x, 4n), 15))
      +d0 = U.hex_nib(U32.and(x, 15))
      h0 = or_false(U.is_hidden_inline(d0), U.has_hidden_inline(SCon{Chr{93}, rest}), hex_nib_not_hid_inl(U32.and(x, 15)), hr)
      h1 = or_false(U.is_hidden_inline(d1), U.has_hidden_inline(SCon{d0, SCon{Chr{93}, rest}}), hex_nib_not_hid_inl(U32.and(U32.shrn(x, 4n), 15)), h0)
      h2 = or_false(U.is_hidden_inline(d2), U.has_hidden_inline(SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}), hex_nib_not_hid_inl(U32.and(U32.shrn(x, 8n), 15)), h1)
      +tail : String = SCon{d3, SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}}
      +ht = or_false(U.is_hidden_inline(d3), U.has_hidden_inline(SCon{d2, SCon{d1, SCon{d0, SCon{Chr{93}, rest}}}}), hex_nib_not_hid_inl(U32.and(U32.shrn(x, 12n), 15)), h2)
      +h4 = or_false(U.is_hidden_inline(d4), U.has_hidden_inline(tail), hex_nib_not_hid_inl(U32.and(U32.shrn(x, 16n), 15)), ht)
      h5 = or_false(U.is_hidden_inline(d5), U.has_hidden_inline(SCon{d4, tail}), hex_nib_not_hid_inl(U32.and(U32.shrn(x, 20n), 15)), h4)
      pick_str_false(U.has_hidden_inline, U32.is_lt(65535, x),
        Bool.pick(String, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}), tail,
        pick_str_false(U.has_hidden_inline, U32.is_lt(1048575, x), SCon{d5, SCon{d4, tail}}, SCon{d4, tail}, h5, h4),
        ht)

def sanitize_step_clean(+c: Char, +rest: String, hr: {U.has_ctrl(rest) == False{} : Bool},
  ctrl: Bool, ec: {U.is_ctrl(c) == ctrl : Bool}, ws: Bool, inv: Bool) ->
  {U.has_ctrl(U.sanitize_step(c, rest, ctrl, ws, inv)) == False{} : Bool}:
  match ctrl ec ws inv:
    case False{} h _ False{}:
      %Equal.sym(Bool, U.is_ctrl(c), False{}, h) : {Bool.or(_, U.has_ctrl(rest)) == False{} : Bool}
      hr
    case False{} _ _ True{}:
      fmt_uplus_clean(c, rest, hr)
    case True{} _ True{} _:
      hr
    case True{} _ False{} _:
      hr

def prove_sanitize_no_ctrl(+s: String) -> {U.has_ctrl(U.sanitize(s)) == False{} : Bool}:
  match s:
    case SNil{}:
      {==}
    case SCon{+c, +t}:
      sanitize_step_clean(c, U.sanitize(t), prove_sanitize_no_ctrl(t), U.is_ctrl(c), {==}, U.is_ws_ctrl(c), U.is_invisible(c))

def visible_step_clean(+c: Char, +rest: String, hr: {U.has_hidden(rest) == False{} : Bool},
  hid: Bool, eh: {U.is_hidden_char(c) == hid : Bool}) ->
  {U.has_hidden(U.visible_step(c, rest, hid)) == False{} : Bool}:
  match hid eh:
    case False{} h:
      %Equal.sym(Bool, U.is_hidden_char(c), False{}, h) : {Bool.or(_, U.has_hidden(rest)) == False{} : Bool}
      hr
    case True{} _:
      fmt_uplus_no_hid(c, rest, hr)

def visible_rev_clean(+s: String, +acc: String, clean: {U.has_hidden(acc) == False{} : Bool}) ->
  {U.has_hidden(U.visible_rev(s, acc)) == False{} : Bool}:
  match s:
    case SNil{}: clean
    case SCon{+c, +t}:
      visible_rev_clean(t, U.visible_step(c, acc, U.is_hidden_char(c)),
        visible_step_clean(c, acc, clean, U.is_hidden_char(c), {==}))

def prove_visible_no_hidden(+s: String) -> {U.has_hidden(U.visible_text(s)) == False{} : Bool}:
  visible_rev_clean(String.reverse(s), "", {==})

def hidden_inl_false(c: Char, hc: {U.is_ctrl(c) == False{} : Bool}, hi: {U.is_invisible(c) == False{} : Bool}) ->
  {U.is_hidden_inline(c) == False{} : Bool}:
  match c hc hi:
    case Chr{+x} e1 e2:
      or_false(U.is_ctrl(Chr{x}), U.is_invisible_u32(x), e1, e2)

def sanitize_step_no_hid(+c: Char, +rest: String, hr: {U.has_hidden_inline(rest) == False{} : Bool},
  ctrl: Bool, ec: {U.is_ctrl(c) == ctrl : Bool}, ws: Bool,
  inv: Bool, ei: {U.is_invisible(c) == inv : Bool}) ->
  {U.has_hidden_inline(U.sanitize_step(c, rest, ctrl, ws, inv)) == False{} : Bool}:
  match ctrl ec ws inv ei:
    case False{} h1 _ False{} h2:
      or_false(U.is_hidden_inline(c), U.has_hidden_inline(rest), hidden_inl_false(c, h1, h2), hr)
    case False{} _ _ True{} _:
      fmt_uplus_no_hid_inl(c, rest, hr)
    case True{} _ True{} _ _:
      hr
    case True{} _ False{} _ _:
      hr

def prove_sanitize_no_hidden(+s: String) -> {U.has_hidden_inline(U.sanitize(s)) == False{} : Bool}:
  match s:
    case SNil{}: {==}
    case SCon{+c, +t}:
      sanitize_step_no_hid(c, U.sanitize(t), prove_sanitize_no_hidden(t),
        U.is_ctrl(c), {==}, U.is_ws_ctrl(c), U.is_invisible(c), {==})

def has_ctrl_append_c(+c: Char, +t: String, +b: String,
  ih: {U.has_ctrl(t) == False{} : Bool} -> {U.has_ctrl(String.append(t, b)) == False{} : Bool},
  ct: Bool, ec: {U.is_ctrl(c) == ct : Bool},
  h: {Bool.or(ct, U.has_ctrl(t)) == False{} : Bool}) ->
  {Bool.or(U.is_ctrl(c), U.has_ctrl(String.append(t, b))) == False{} : Bool}:
  match ct ec h:
    case True{} _ bad:
      A.absurd({Bool.or(U.is_ctrl(c), U.has_ctrl(String.append(t, b))) == False{} : Bool}, A.true_ne_false(bad))
    case False{} h1 h2:
      %Equal.sym(Bool, U.is_ctrl(c), False{}, h1) : {Bool.or(_, U.has_ctrl(String.append(t, b))) == False{} : Bool}
      ih(h2)

def has_ctrl_append(+a: String, +b: String, ha: {U.has_ctrl(a) == False{} : Bool}, hb: {U.has_ctrl(b) == False{} : Bool}) ->
  {U.has_ctrl(String.append(a, b)) == False{} : Bool}:
  match a ha:
    case SNil{} _:
      hb
    case SCon{+c, +t} h:
      has_ctrl_append_c(c, t, b, h2 => has_ctrl_append(t, b, h2, hb), U.is_ctrl(c), {==}, h)

def spaces_clean(n: Nat) -> {U.has_ctrl(U.spaces(n)) == False{} : Bool}:
  match n:
    case 0n:
      {==}
    case 1n+p:
      spaces_clean(p)

def pick_clean(b: Bool, x: String, y: String, hx: {U.has_ctrl(x) == False{} : Bool}, hy: {U.has_ctrl(y) == False{} : Bool}) ->
  {U.has_ctrl(Bool.pick(String, b, x, y)) == False{} : Bool}:
  match b:
    case True{}:
      hx
    case False{}:
      hy

def pad_right_clean(+s: String, +w: Nat, +hs: {U.has_ctrl(s) == False{} : Bool}) ->
  {U.has_ctrl(U.pad_right(s, w)) == False{} : Bool}:
  pick_clean(Nat.is_lt(U.str_width(s), w), s ++ U.spaces(Nat.sub(w, U.str_width(s))), s,
    has_ctrl_append(s, U.spaces(Nat.sub(w, U.str_width(s))), hs, spaces_clean(Nat.sub(w, U.str_width(s)))), hs)

def rev_str_clean_c(+c: Char, +t: String, +acc: String,
  ih: {U.has_ctrl(t) == False{} : Bool} -> {U.has_ctrl(SCon{c, acc}) == False{} : Bool} -> {U.has_ctrl(U.rev_str(t, SCon{c, acc})) == False{} : Bool},
  ha: {U.has_ctrl(acc) == False{} : Bool}, ct: Bool, ec: {U.is_ctrl(c) == ct : Bool},
  h: {Bool.or(ct, U.has_ctrl(t)) == False{} : Bool}) -> {U.has_ctrl(U.rev_str(t, SCon{c, acc})) == False{} : Bool}:
  match ct ec h:
    case True{} _ bad:
      A.absurd({U.has_ctrl(U.rev_str(t, SCon{c, acc})) == False{} : Bool}, A.true_ne_false(bad))
    case False{} h1 h2:
      hc = Equal.trans(Bool, U.has_ctrl(SCon{c, acc}), Bool.or(False{}, U.has_ctrl(acc)), False{},
        Equal.cong(Bool, Bool, z => Bool.or(z, U.has_ctrl(acc)), U.is_ctrl(c), False{}, h1), ha)
      ih(h2, hc)

def rev_str_clean(+s: String, +acc: String, hs: {U.has_ctrl(s) == False{} : Bool}, ha: {U.has_ctrl(acc) == False{} : Bool}) ->
  {U.has_ctrl(U.rev_str(s, acc)) == False{} : Bool}:
  match s hs:
    case SNil{} _:
      ha
    case SCon{+c, +t} h:
      rev_str_clean_c(c, t, acc, h2 => hc => rev_str_clean(t, SCon{c, acc}, h2, hc), ha, U.is_ctrl(c), {==}, h)

def trunc_fit_step_clean(fits: Bool, +c: Char, +cw: Nat, +rem: Nat, +acc: String,
  hc: {U.is_ctrl(c) == False{} : Bool}, ha: {U.has_ctrl(acc) == False{} : Bool},
  rec: Nat -> String -> String,
  hrec: @nr: Nat -> @na: String -> {U.has_ctrl(na) == False{} : Bool} -> {U.has_ctrl(rec(nr, na)) == False{} : Bool}) ->
  {U.has_ctrl(U.trunc_fit_step(fits, c, cw, rem, acc, rec)) == False{} : Bool}:
  match fits:
    case True{}:
      hca = Equal.trans(Bool, U.has_ctrl(SCon{c, acc}), Bool.or(False{}, U.has_ctrl(acc)), False{},
        Equal.cong(Bool, Bool, z => Bool.or(z, U.has_ctrl(acc)), U.is_ctrl(c), False{}, hc), ha)
      hrec(Nat.sub(rem, cw), SCon{c, acc}, hca)
    case False{}:
      rev_str_clean(acc, SNil{}, ha, {==})

def trunc_fit_c(+c: Char, +t: String, +rem: Nat, +acc: String,
  ha: {U.has_ctrl(acc) == False{} : Bool},
  ih: @nr: Nat -> @na: String -> {U.has_ctrl(t) == False{} : Bool} -> {U.has_ctrl(na) == False{} : Bool} ->
    {U.has_ctrl(U.trunc_fit(t, nr, na)) == False{} : Bool},
  ct: Bool, ec: {U.is_ctrl(c) == ct : Bool}, h: {Bool.or(ct, U.has_ctrl(t)) == False{} : Bool}) ->
  {U.has_ctrl(U.trunc_fit(SCon{c, t}, rem, acc)) == False{} : Bool}:
  match ct ec h:
    case True{} _ bad:
      A.absurd({U.has_ctrl(U.trunc_fit(SCon{c, t}, rem, acc)) == False{} : Bool}, A.true_ne_false(bad))
    case False{} h1 h2:
      trunc_fit_step_clean(Nat.is_le(U.char_width(c), rem), c, U.char_width(c), rem, acc, h1, ha,
        nr => na => U.trunc_fit(t, nr, na), nr => na => hna => ih(nr, na, h2, hna))

def trunc_fit_clean(+s: String, +rem: Nat, +acc: String, hs: {U.has_ctrl(s) == False{} : Bool}, ha: {U.has_ctrl(acc) == False{} : Bool}) ->
  {U.has_ctrl(U.trunc_fit(s, rem, acc)) == False{} : Bool}:
  match s hs:
    case SNil{} _:
      rev_str_clean(acc, SNil{}, ha, {==})
    case SCon{+c, +t} h:
      trunc_fit_c(c, t, rem, acc, ha, nr => na => ht => hna => trunc_fit_clean(t, nr, na, ht, hna), U.is_ctrl(c), {==}, h)

def trunc_width_clean(+s: String, +w: Nat) -> {U.has_ctrl(U.trunc_width(s, w)) == False{} : Bool}:
  +cs = U.sanitize(s)
  +hcs = prove_sanitize_no_ctrl(s)
  +sw = U.str_width(cs)
  pick_clean(Nat.is_le(sw, w), cs,
    Bool.pick(String, Nat.is_lt(1n, w), U.trunc_fit(cs, Nat.sub(w, 1n), SNil{}) ++ "…", U.trunc_fit(cs, w, SNil{})),
    hcs,
    pick_clean(Nat.is_lt(1n, w), U.trunc_fit(cs, Nat.sub(w, 1n), SNil{}) ++ "…", U.trunc_fit(cs, w, SNil{}),
      has_ctrl_append(U.trunc_fit(cs, Nat.sub(w, 1n), SNil{}), "…", trunc_fit_clean(cs, Nat.sub(w, 1n), SNil{}, hcs, {==}), {==}),
      trunc_fit_clean(cs, w, SNil{}, hcs, {==})))

def lines_clean_rev_c(+h: String, +t: +List<String>, +acc: +List<String>, ha: {U.lines_clean(acc) == True{} : Bool},
  ih: {U.lines_clean(t) == True{} : Bool} -> {U.lines_clean(Con{h, acc}) == True{} : Bool} -> {U.lines_clean(List.reverse.go(&2, String, t, Con{h, acc})) == True{} : Bool},
  hc: Bool, e: {U.has_ctrl(h) == hc : Bool}, ht: {Bool.and(Bool.not(hc), U.lines_clean(t)) == True{} : Bool}) ->
  {U.lines_clean(List.reverse.go(&2, String, t, Con{h, acc})) == True{} : Bool}:
  match hc e ht:
    case True{} _ bad:
      A.absurd({U.lines_clean(List.reverse.go(&2, String, t, Con{h, acc})) == True{} : Bool}, A.false_ne_true(bad))
    case False{} h1 h2:
      hh = Equal.trans(Bool, U.lines_clean(Con{h, acc}), Bool.and(Bool.not(False{}), U.lines_clean(acc)), True{},
        Equal.cong(Bool, Bool, z => Bool.and(Bool.not(z), U.lines_clean(acc)), U.has_ctrl(h), False{}, h1), ha)
      ih(h2, hh)

def lines_clean_rev(xs: +List<String>, +acc: +List<String>,
  hx: {U.lines_clean(xs) == True{} : Bool}, ha: {U.lines_clean(acc) == True{} : Bool}) ->
  {U.lines_clean(List.reverse.go(&2, String, xs, acc)) == True{} : Bool}:
  match xs hx:
    case Nil{} _:
      ha
    case Con{+h, +t} ht:
      lines_clean_rev_c(h, t, acc, ha, h2 => ha2 => lines_clean_rev(t, Con{h, acc}, h2, ha2), U.has_ctrl(h), {==}, ht)

def lines_clean_app_c(+h: String, +t: +List<String>, +ys: +List<String>,
  ih: {U.lines_clean(t) == True{} : Bool} -> {U.lines_clean(List.append(&2, String, t, ys)) == True{} : Bool},
  hc: Bool, e: {U.has_ctrl(h) == hc : Bool}, ht: {Bool.and(Bool.not(hc), U.lines_clean(t)) == True{} : Bool}) ->
  {U.lines_clean(Con{h, List.append(&2, String, t, ys)}) == True{} : Bool}:
  match hc e ht:
    case True{} _ bad:
      A.absurd({U.lines_clean(Con{h, List.append(&2, String, t, ys)}) == True{} : Bool}, A.false_ne_true(bad))
    case False{} h1 h2:
      %Equal.sym(Bool, U.has_ctrl(h), False{}, h1) : {Bool.and(Bool.not(_), U.lines_clean(List.append(&2, String, t, ys))) == True{} : Bool}
      ih(h2)

def lines_clean_app(xs: +List<String>, +ys: +List<String>,
  hx: {U.lines_clean(xs) == True{} : Bool}, hy: {U.lines_clean(ys) == True{} : Bool}) ->
  {U.lines_clean(List.append(&2, String, xs, ys)) == True{} : Bool}:
  match xs hx:
    case Nil{} _:
      hy
    case Con{+h, +t} ht:
      lines_clean_app_c(h, t, ys, h2 => lines_clean_app(t, ys, h2, hy), U.has_ctrl(h), {==}, ht)

def wrap_para_if_clean(fits: Bool, +c: Char, +cw: Nat, +cur_w: Nat, +cur: String, +acc: +List<String>,
  hc: {U.is_ctrl(c) == False{} : Bool}, hcur: {U.has_ctrl(cur) == False{} : Bool}, hacc: {U.lines_clean(acc) == True{} : Bool},
  rest: Nat -> String -> +List<String> -> +List<String>,
  hrest: @nw: Nat -> @nc: String -> @na: +List<String> ->
    {U.has_ctrl(nc) == False{} : Bool} -> {U.lines_clean(na) == True{} : Bool} ->
    {U.lines_clean(rest(nw, nc, na)) == True{} : Bool}) ->
  {U.lines_clean(U.wrap_para_if(fits, c, cw, cur_w, cur, acc, rest)) == True{} : Bool}:
  match fits:
    case True{}:
      hcc = Equal.trans(Bool, U.has_ctrl(SCon{c, cur}), Bool.or(False{}, U.has_ctrl(cur)), False{},
        Equal.cong(Bool, Bool, z => Bool.or(z, U.has_ctrl(cur)), U.is_ctrl(c), False{}, hc), hcur)
      hrest(Nat.add(cur_w, cw), SCon{c, cur}, acc, hcc, hacc)
    case False{}:
      hc1 = Equal.trans(Bool, U.has_ctrl(SCon{c, SNil{}}), Bool.or(False{}, False{}), False{},
        Equal.cong(Bool, Bool, z => Bool.or(z, False{}), U.is_ctrl(c), False{}, hc), {==})
      hr = rev_str_clean(cur, SNil{}, hcur, {==})
      ha2 = Equal.trans(Bool, U.lines_clean(Con{U.rev_str(cur, SNil{}), acc}), Bool.and(Bool.not(False{}), U.lines_clean(acc)), True{},
        Equal.cong(Bool, Bool, z => Bool.and(Bool.not(z), U.lines_clean(acc)), U.has_ctrl(U.rev_str(cur, SNil{})), False{}, hr), hacc)
      hrest(cw, SCon{c, SNil{}}, Con{U.rev_str(cur, SNil{}), acc}, hc1, ha2)

def wrap_para_go_c(+c: Char, +t: String, +max_w: Nat, +cur_w: Nat, +cur: String, +acc: +List<String>,
  hcur: {U.has_ctrl(cur) == False{} : Bool}, hacc: {U.lines_clean(acc) == True{} : Bool},
  ih: @nw: Nat -> @nc: String -> @na: +List<String> ->
    {U.has_ctrl(t) == False{} : Bool} -> {U.has_ctrl(nc) == False{} : Bool} -> {U.lines_clean(na) == True{} : Bool} ->
    {U.lines_clean(U.wrap_para_go(t, max_w, nw, nc, na)) == True{} : Bool},
  ct: Bool, ec: {U.is_ctrl(c) == ct : Bool}, h: {Bool.or(ct, U.has_ctrl(t)) == False{} : Bool}) ->
  {U.lines_clean(U.wrap_para_go(SCon{c, t}, max_w, cur_w, cur, acc)) == True{} : Bool}:
  match ct ec h:
    case True{} _ bad:
      A.absurd({U.lines_clean(U.wrap_para_go(SCon{c, t}, max_w, cur_w, cur, acc)) == True{} : Bool}, A.true_ne_false(bad))
    case False{} h1 h2:
      +cw = U.char_width(c)
      fits = Bool.or(Nat.is_eq(cur_w, 0n), Nat.is_le(Nat.add(cur_w, cw), max_w))
      wrap_para_if_clean(fits, c, cw, cur_w, cur, acc, h1, hcur, hacc,
        nw => nc => na => U.wrap_para_go(t, max_w, nw, nc, na),
        nw => nc => na => hnc => hna => ih(nw, nc, na, h2, hnc, hna))

def wrap_para_go_clean(+s: String, +max_w: Nat, +cur_w: Nat, +cur: String, +acc: +List<String>,
  hs: {U.has_ctrl(s) == False{} : Bool}, +hcur: {U.has_ctrl(cur) == False{} : Bool}, +hacc: {U.lines_clean(acc) == True{} : Bool}) ->
  {U.lines_clean(U.wrap_para_go(s, max_w, cur_w, cur, acc)) == True{} : Bool}:
  match s hs:
    case SNil{} _:
      hr = rev_str_clean(cur, SNil{}, hcur, {==})
      ha2 = Equal.trans(Bool, U.lines_clean(Con{U.rev_str(cur, SNil{}), acc}), Bool.and(Bool.not(False{}), U.lines_clean(acc)), True{},
        Equal.cong(Bool, Bool, z => Bool.and(Bool.not(z), U.lines_clean(acc)), U.has_ctrl(U.rev_str(cur, SNil{})), False{}, hr), hacc)
      lines_clean_rev(Con{U.rev_str(cur, SNil{}), acc}, Nil{}, ha2, {==})
    case SCon{+c, +t} h:
      wrap_para_go_c(c, t, max_w, cur_w, cur, acc, hcur, hacc,
        nw => nc => na => ht => hnc => hna => wrap_para_go_clean(t, max_w, nw, nc, na, ht, hnc, hna),
        U.is_ctrl(c), {==}, h)

def wrap_paras_clean(ps: +List<String>, +max_w: Nat) -> {U.lines_clean(U.wrap_paras(ps, max_w)) == True{} : Bool}:
  match ps:
    case Nil{}:
      {==}
    case Con{+p, +t}:
      +mw = Bool.pick(Nat, Nat.is_lt(0n, max_w), max_w, 1n)
      lines_clean_app(U.wrap_para(p, max_w), U.wrap_paras(t, max_w),
        wrap_para_go_clean(U.sanitize(p), mw, 0n, SNil{}, Nil{}, prove_sanitize_no_ctrl(p), {==}, {==}),
        wrap_paras_clean(t, max_w))

def prove_wrap_no_ctrl(+s: String, +w: Nat) -> {U.lines_clean(U.wrap_text(s, w)) == True{} : Bool}:
  wrap_paras_clean(U.collapse_blanks_go(U.split_nl_go(s, SNil{}, Nil{}), 0n), w)
