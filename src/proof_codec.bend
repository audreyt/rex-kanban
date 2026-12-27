# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./proof_arith.bend as A

# Proofs of escape/unescape, tab-freedom, newline-freedom, and take_field splitting.

def esc_kind_plain(+x: U32,
  h1: {U32.is_eq(x, 92) == False{} : Bool},
  h2: {U32.is_eq(x, 10) == False{} : Bool},
  h3: {U32.is_eq(x, 13) == False{} : Bool},
  h4: {U32.is_eq(x, 9) == False{} : Bool},
  h5: {U32.is_eq(x, 27) == False{} : Bool}) -> {E.esc_kind(Chr{x}) == E.EkPlain{Chr{x}} : E.EscKind}:
  %Equal.sym(Bool, U32.is_eq(x, 92), False{}, h1) : {Bool.pick(E.EscKind, _, E.EkBs{}, Bool.pick(E.EscKind, U32.is_eq(x, 10), E.EkNl{}, Bool.pick(E.EscKind, U32.is_eq(x, 13), E.EkCr{}, Bool.pick(E.EscKind, U32.is_eq(x, 9), E.EkTab{}, Bool.pick(E.EscKind, U32.is_eq(x, 27), E.EkEsc{}, E.EkPlain{Chr{x}}))))) == E.EkPlain{Chr{x}} : E.EscKind}
  %Equal.sym(Bool, U32.is_eq(x, 10), False{}, h2) : {Bool.pick(E.EscKind, _, E.EkNl{}, Bool.pick(E.EscKind, U32.is_eq(x, 13), E.EkCr{}, Bool.pick(E.EscKind, U32.is_eq(x, 9), E.EkTab{}, Bool.pick(E.EscKind, U32.is_eq(x, 27), E.EkEsc{}, E.EkPlain{Chr{x}})))) == E.EkPlain{Chr{x}} : E.EscKind}
  %Equal.sym(Bool, U32.is_eq(x, 13), False{}, h3) : {Bool.pick(E.EscKind, _, E.EkCr{}, Bool.pick(E.EscKind, U32.is_eq(x, 9), E.EkTab{}, Bool.pick(E.EscKind, U32.is_eq(x, 27), E.EkEsc{}, E.EkPlain{Chr{x}}))) == E.EkPlain{Chr{x}} : E.EscKind}
  %Equal.sym(Bool, U32.is_eq(x, 9), False{}, h4) : {Bool.pick(E.EscKind, _, E.EkTab{}, Bool.pick(E.EscKind, U32.is_eq(x, 27), E.EkEsc{}, E.EkPlain{Chr{x}})) == E.EkPlain{Chr{x}} : E.EscKind}
  %Equal.sym(Bool, U32.is_eq(x, 27), False{}, h5) : {Bool.pick(E.EscKind, _, E.EkEsc{}, E.EkPlain{Chr{x}}) == E.EkPlain{Chr{x}} : E.EscKind}
  {==}

def esc_eq_k(+x: U32, +t: String, +k: U32, e: {U32.is_eq(x, k) == True{} : Bool},
  ok: {E.unescape_go(E.escape(SCon{Chr{k}, t}), False{}) == E.cons_some(Chr{k}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}) ->
  {E.unescape_go(E.escape(SCon{Chr{x}, t}), False{}) == E.cons_some(Chr{x}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}:
  ex = Equal.sym(U32, x, k, A.u32_eq_sound(x, k, e))
  %ex : {E.unescape_go(E.escape(SCon{Chr{_}, t}), False{}) == E.cons_some(Chr{_}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}
  ok

def esc_step_5(+x: U32, +t: String,
  b1: Bool, e1: {U32.is_eq(x, 92) == b1 : Bool},
  b2: Bool, e2: {U32.is_eq(x, 10) == b2 : Bool},
  b3: Bool, e3: {U32.is_eq(x, 13) == b3 : Bool},
  b4: Bool, e4: {U32.is_eq(x, 9) == b4 : Bool},
  b5: Bool, e5: {U32.is_eq(x, 27) == b5 : Bool}) ->
  {E.unescape_go(E.escape(SCon{Chr{x}, t}), False{}) == E.cons_some(Chr{x}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}:
  match b1 e1 b2 e2 b3 e3 b4 e4 b5 e5:
    case True{} h _ _ _ _ _ _ _ _:
      esc_eq_k(x, t, 92, h, {==})
    case False{} _ True{} h _ _ _ _ _ _:
      esc_eq_k(x, t, 10, h, {==})
    case False{} _ False{} _ True{} h _ _ _ _:
      esc_eq_k(x, t, 13, h, {==})
    case False{} _ False{} _ False{} _ True{} h _ _:
      esc_eq_k(x, t, 9, h, {==})
    case False{} _ False{} _ False{} _ False{} _ True{} h:
      esc_eq_k(x, t, 27, h, {==})
    case False{} +h1 False{} h2 False{} h3 False{} h4 False{} h5:
      +ek = Equal.sym(E.EscKind, E.esc_kind(Chr{x}), E.EkPlain{Chr{x}}, esc_kind_plain(x, h1, h2, h3, h4, h5))
      %ek : {E.unescape_go(E.escape_kind(_, E.escape(t)), False{}) == E.cons_some(Chr{x}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}
      %Equal.sym(Bool, U32.is_eq(x, 92), False{}, h1) : {E.unesc_step(E.esc_kind(Chr{x}), E.unescape_go(E.escape(t), _)) == E.cons_some(Chr{x}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}
      %ek : {E.unesc_step(_, E.unescape_go(E.escape(t), False{})) == E.cons_some(Chr{x}, E.unescape_go(E.escape(t), False{})) : Maybe<&2, String>}
      {==}

def unescape_escape(+s: String) -> {E.unescape(E.escape(s)) == Some{s} : Maybe<&2, String>}:
  match s:
    case SNil{}:
      {==}
    case SCon{Chr{+x}, +t}:
      step = esc_step_5(x, t,
        U32.is_eq(x, 92), {==}, U32.is_eq(x, 10), {==},
        U32.is_eq(x, 13), {==}, U32.is_eq(x, 9), {==}, U32.is_eq(x, 27), {==})
      ih = unescape_escape(t)
      %ih : {E.unescape(E.escape(SCon{Chr{x}, t})) == E.cons_some(Chr{x}, _) : Maybe<&2, String>}
      step

# Tab-freedom and take_field splitting.
def no_raw_tab(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{Chr{x}, t}:
      Bool.and(Bool.not(U32.is_eq(x, 9)), no_raw_tab(t))

def take_field_append_c(+x: U32, +t: String, +b: String,
  ih: {no_raw_tab(t) == True{} : Bool} -> {E.take_field(String.append(t, SCon{Chr{9}, b})) == E.SpOk{t, b} : E.SplitRes},
  is_t: Bool, eq: {U32.is_eq(x, 9) == is_t : Bool},
  ok: {Bool.and(Bool.not(is_t), no_raw_tab(t)) == True{} : Bool}) ->
  {E.take_field(SCon{Chr{x}, String.append(t, SCon{Chr{9}, b})}) == E.SpOk{SCon{Chr{x}, t}, b} : E.SplitRes}:
  match is_t eq ok:
    case True{} _ h:
      A.absurd({E.take_field(SCon{Chr{x}, String.append(t, SCon{Chr{9}, b})}) == E.SpOk{SCon{Chr{x}, t}, b} : E.SplitRes}, A.false_ne_true(h))
    case False{} h1 h2:
      %Equal.sym(Bool, U32.is_eq(x, 9), False{}, h1) : {E.take_field_if(Chr{x}, String.append(t, SCon{Chr{9}, b}), _ => E.take_field(String.append(t, SCon{Chr{9}, b})), _) == E.SpOk{SCon{Chr{x}, t}, b} : E.SplitRes}
      %Equal.sym(E.SplitRes, E.take_field(String.append(t, SCon{Chr{9}, b})), E.SpOk{t, b}, ih(h2)) : {E.sp_cons(Chr{x}, _) == E.SpOk{SCon{Chr{x}, t}, b} : E.SplitRes}
      {==}

def take_field_append(+a: String, +b: String, ok: {no_raw_tab(a) == True{} : Bool}) ->
  {E.take_field(String.append(a, SCon{Chr{9}, b})) == E.SpOk{a, b} : E.SplitRes}:
  match a ok:
    case SNil{} _:
      {==}
    case SCon{Chr{+x}, +t} h:
      take_field_append_c(x, t, b, h2 => take_field_append(t, b, h2), U32.is_eq(x, 9), {==}, h)

def nrt_eq_1(+x: U32, +rest: String, +k: U32, e: {U32.is_eq(x, k) == True{} : Bool},
  ok: {no_raw_tab(E.escape_kind(E.esc_kind(Chr{k}), rest)) == True{} : Bool}) ->
  {no_raw_tab(E.escape_kind(E.esc_kind(Chr{x}), rest)) == True{} : Bool}:
  ex = Equal.sym(U32, x, k, A.u32_eq_sound(x, k, e))
  %ex : {no_raw_tab(E.escape_kind(E.esc_kind(Chr{_}), rest)) == True{} : Bool}
  ok

def nrt_step_5(+x: U32, +rest: String, hr: {no_raw_tab(rest) == True{} : Bool},
  b1: Bool, e1: {U32.is_eq(x, 92) == b1 : Bool},
  b2: Bool, e2: {U32.is_eq(x, 10) == b2 : Bool},
  b3: Bool, e3: {U32.is_eq(x, 13) == b3 : Bool},
  b4: Bool, e4: {U32.is_eq(x, 9) == b4 : Bool},
  b5: Bool, e5: {U32.is_eq(x, 27) == b5 : Bool}) ->
  {no_raw_tab(E.escape_kind(E.esc_kind(Chr{x}), rest)) == True{} : Bool}:
  match b1 e1 b2 e2 b3 e3 b4 e4 b5 e5:
    case True{} h _ _ _ _ _ _ _ _:
      nrt_eq_1(x, rest, 92, h, hr)
    case False{} _ True{} h _ _ _ _ _ _:
      nrt_eq_1(x, rest, 10, h, hr)
    case False{} _ False{} _ True{} h _ _ _ _:
      nrt_eq_1(x, rest, 13, h, hr)
    case False{} _ False{} _ False{} _ True{} h _ _:
      nrt_eq_1(x, rest, 9, h, hr)
    case False{} _ False{} _ False{} _ False{} _ True{} h:
      nrt_eq_1(x, rest, 27, h, hr)
    case False{} h1 False{} h2 False{} h3 False{} +h4 False{} h5:
      %Equal.sym(E.EscKind, E.esc_kind(Chr{x}), E.EkPlain{Chr{x}}, esc_kind_plain(x, h1, h2, h3, h4, h5)) :
        {no_raw_tab(E.escape_kind(_, rest)) == True{} : Bool}
      %Equal.sym(Bool, U32.is_eq(x, 9), False{}, h4) : {Bool.and(Bool.not(_), no_raw_tab(rest)) == True{} : Bool}
      hr

def no_raw_tab_escape(+s: String) -> {no_raw_tab(E.escape(s)) == True{} : Bool}:
  match s:
    case SNil{}:
      {==}
    case SCon{Chr{+x}, +t}:
      nrt_step_5(x, E.escape(t), no_raw_tab_escape(t),
        U32.is_eq(x, 92), {==}, U32.is_eq(x, 10), {==},
        U32.is_eq(x, 13), {==}, U32.is_eq(x, 9), {==}, U32.is_eq(x, 27), {==})

# Newline-freedom of escape(s) and String.append.
def is_nl_c(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13))

def no_nl(s: String) -> Bool:
  match s:
    case SNil{}:
      True{}
    case SCon{c, t}:
      Bool.and(Bool.not(is_nl_c(c)), no_nl(t))

def no_nl_append_c(+c: Char, +t: String, +b: String,
  ih: {no_nl(t) == True{} : Bool} -> {no_nl(String.append(t, b)) == True{} : Bool},
  nl: Bool, e: {is_nl_c(c) == nl : Bool},
  h: {Bool.and(Bool.not(nl), no_nl(t)) == True{} : Bool}) ->
  {Bool.and(Bool.not(is_nl_c(c)), no_nl(String.append(t, b))) == True{} : Bool}:
  match nl e h:
    case True{} _ bad:
      A.absurd({Bool.and(Bool.not(is_nl_c(c)), no_nl(String.append(t, b))) == True{} : Bool}, A.false_ne_true(bad))
    case False{} h1 h2:
      %Equal.sym(Bool, is_nl_c(c), False{}, h1) : {Bool.and(Bool.not(_), no_nl(String.append(t, b))) == True{} : Bool}
      ih(h2)

def no_nl_append(+a: String, +b: String, ha: {no_nl(a) == True{} : Bool}, hb: {no_nl(b) == True{} : Bool}) ->
  {no_nl(String.append(a, b)) == True{} : Bool}:
  match a ha:
    case SNil{} _:
      hb
    case SCon{+c, +t} h:
      no_nl_append_c(c, t, b, h2 => no_nl_append(t, b, h2, hb), is_nl_c(c), {==}, h)

def nnl_eq_1(+x: U32, +rest: String, +k: U32, e: {U32.is_eq(x, k) == True{} : Bool},
  ok: {no_nl(E.escape_kind(E.esc_kind(Chr{k}), rest)) == True{} : Bool}) ->
  {no_nl(E.escape_kind(E.esc_kind(Chr{x}), rest)) == True{} : Bool}:
  ex = Equal.sym(U32, x, k, A.u32_eq_sound(x, k, e))
  %ex : {no_nl(E.escape_kind(E.esc_kind(Chr{_}), rest)) == True{} : Bool}
  ok

def nnl_step_5(+x: U32, +rest: String, hr: {no_nl(rest) == True{} : Bool},
  b1: Bool, e1: {U32.is_eq(x, 92) == b1 : Bool},
  b2: Bool, e2: {U32.is_eq(x, 10) == b2 : Bool},
  b3: Bool, e3: {U32.is_eq(x, 13) == b3 : Bool},
  b4: Bool, e4: {U32.is_eq(x, 9) == b4 : Bool},
  b5: Bool, e5: {U32.is_eq(x, 27) == b5 : Bool}) ->
  {no_nl(E.escape_kind(E.esc_kind(Chr{x}), rest)) == True{} : Bool}:
  match b1 e1 b2 e2 b3 e3 b4 e4 b5 e5:
    case True{} h _ _ _ _ _ _ _ _:
      nnl_eq_1(x, rest, 92, h, hr)
    case False{} _ True{} h _ _ _ _ _ _:
      nnl_eq_1(x, rest, 10, h, hr)
    case False{} _ False{} _ True{} h _ _ _ _:
      nnl_eq_1(x, rest, 13, h, hr)
    case False{} _ False{} _ False{} _ True{} h _ _:
      nnl_eq_1(x, rest, 9, h, hr)
    case False{} _ False{} _ False{} _ False{} _ True{} h:
      nnl_eq_1(x, rest, 27, h, hr)
    case False{} h1 False{} +h2 False{} +h3 False{} h4 False{} h5:
      %Equal.sym(E.EscKind, E.esc_kind(Chr{x}), E.EkPlain{Chr{x}}, esc_kind_plain(x, h1, h2, h3, h4, h5)) :
        {no_nl(E.escape_kind(_, rest)) == True{} : Bool}
      %Equal.sym(Bool, U32.is_eq(x, 10), False{}, h2) : {Bool.and(Bool.not(Bool.or(_, U32.is_eq(x, 13))), no_nl(rest)) == True{} : Bool}
      %Equal.sym(Bool, U32.is_eq(x, 13), False{}, h3) : {Bool.and(Bool.not(Bool.or(False{}, _)), no_nl(rest)) == True{} : Bool}
      hr

def no_nl_escape(+s: String) -> {no_nl(E.escape(s)) == True{} : Bool}:
  match s:
    case SNil{}:
      {==}
    case SCon{Chr{+x}, +t}:
      nnl_step_5(x, E.escape(t), no_nl_escape(t),
        U32.is_eq(x, 92), {==}, U32.is_eq(x, 10), {==},
        U32.is_eq(x, 13), {==}, U32.is_eq(x, 9), {==}, U32.is_eq(x, 27), {==})
