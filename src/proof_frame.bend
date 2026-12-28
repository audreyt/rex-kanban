# SPDX-License-Identifier: CC0-1.0
import Base
import ./model.bend as M
import ./board.bend as B
import ./width.bend as U
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./osc.bend as OS
import ./action.bend as AC
import ./webauthn_sig.bend as WS
import ./proof_arith.bend as A
import ./proof_screen.bend as PS

# A rejected or still-pending answer cannot display the proposed success notice.
def refused_notice(+key: String, +sc: Nat, a: String, b: String, +en: Bool) ->
  {SC.after_answer(en, SL.ModeCard{key, sc, a}, Some{"refused"}) ==
   SC.after_answer(en, SL.ModeCard{key, sc, b}, Some{"refused"}) : SL.UiMode}:
  {==}

def pending_notice(+key: String, +sc: Nat, text: String, en: Bool) ->
  {SC.after_answer(en, SL.ModeCard{key, sc, text}, None{}) == SL.ModeCard{key, sc, ""} : SL.UiMode}:
  {==}

def accepted_notice(+key: String, +sc: Nat, +text: String, en: Bool) ->
  {SC.after_answer(en, SL.ModeCard{key, sc, text}, Some{"ok"}) == SL.ModeCard{key, sc, text} : SL.UiMode}:
  {==}

def sline_clean(ln: SL.ScreenLine) -> Bool:
  match ln:
    case SL.SLine{_, txt}:
      Bool.not(U.has_ctrl(txt))

def clean_line_ok(sty: SL.LineStyle, +txt: String, +cols: Nat) -> {sline_clean(SL.clean_line(sty, txt, cols)) == True{} : Bool}:
  e = PS.pad_right_clean(U.trunc_width(txt, cols), cols, PS.trunc_width_clean(txt, cols))
  Equal.cong(Bool, Bool, z => Bool.not(z), U.has_ctrl(U.pad_right(U.trunc_width(txt, cols), cols)), False{}, e)

def cons_clean(sty: SL.LineStyle, +txt: String, +cols: Nat, +rest: +List<SL.ScreenLine>,
  ok: {SC.frame_lines_clean_go(rest) == True{} : Bool}) ->
  {SC.frame_lines_clean_go(Con{SL.clean_line(sty, txt, cols), rest}) == True{} : Bool}:
  %Equal.sym(Bool, sline_clean(SL.clean_line(sty, txt, cols)), True{}, clean_line_ok(sty, txt, cols)) :
    {Bool.and(_, SC.frame_lines_clean_go(rest)) == True{} : Bool}
  ok

def pad_clean(+n: Nat, xs: +List<SL.ScreenLine>, +cols: Nat) ->
  {SC.frame_lines_clean_go(SC.pad_lines(n, xs, cols)) == True{} : Bool}:
  match n xs:
    case 0n _: {==}
    case 1n+p Nil{}:
      cons_clean(SL.StyNorm{}, "", cols, SC.pad_lines(p, Nil{}, cols), pad_clean(p, Nil{}, cols))
    case 1n+p Con{SL.SLine{sty, txt}, +t}:
      cons_clean(sty, txt, cols, SC.pad_lines(p, t, cols), pad_clean(p, t, cols))

def replace_last_cons(+txt: String, +tail: +List<SL.ScreenLine>, +last_ln: SL.ScreenLine,
  b: Bool, eb: {Bool.not(U.has_ctrl(txt)) == b : Bool},
  h: {Bool.and(b, SC.frame_lines_clean_go(tail)) == True{} : Bool},
  ih: {SC.frame_lines_clean_go(tail) == True{} : Bool} -> {SC.frame_lines_clean_go(SC.replace_last_line(tail, last_ln)) == True{} : Bool}) ->
  {Bool.and(Bool.not(U.has_ctrl(txt)), SC.frame_lines_clean_go(SC.replace_last_line(tail, last_ln))) == True{} : Bool}:
  match b eb h:
    case False{} _ bad:
      A.absurd({Bool.and(Bool.not(U.has_ctrl(txt)), SC.frame_lines_clean_go(SC.replace_last_line(tail, last_ln))) == True{} : Bool}, A.false_ne_true(bad))
    case True{} h1 h2:
      %Equal.sym(Bool, Bool.not(U.has_ctrl(txt)), True{}, h1) :
        {Bool.and(_, SC.frame_lines_clean_go(SC.replace_last_line(tail, last_ln))) == True{} : Bool}
      ih(h2)

def replace_last_clean(xs: +List<SL.ScreenLine>, +last_ln: SL.ScreenLine,
  hxs: {SC.frame_lines_clean_go(xs) == True{} : Bool},
  hln: {sline_clean(last_ln) == True{} : Bool}) ->
  {SC.frame_lines_clean_go(SC.replace_last_line(xs, last_ln)) == True{} : Bool}:
  match xs hxs:
    case Nil{} _: {==}
    case Con{_, Nil{}} _:
      match last_ln hln:
        case SL.SLine{_, +txt} hl:
          %Equal.sym(Bool, Bool.not(U.has_ctrl(txt)), True{}, hl) : {Bool.and(_, True{}) == True{} : Bool}
          {==}
    case Con{SL.SLine{_, +t1}, Con{+h2, +t}} h:
      replace_last_cons(t1, Con{h2, t}, last_ln, Bool.not(U.has_ctrl(t1)), {==}, h,
        ht => replace_last_clean(Con{h2, t}, last_ln, ht, hln))

def with_more_bar_clean(more: Bool, xs: +List<SL.ScreenLine>, +cols: Nat,
  hxs: {SC.frame_lines_clean_go(xs) == True{} : Bool}) ->
  {SC.frame_lines_clean_go(SC.with_more_bar(more, xs, cols)) == True{} : Bool}:
  match more:
    case False{}: hxs
    case True{}:
      replace_last_clean(xs, SL.clean_line(SL.StyWarn{}, "↓ More below — scroll down (j/↓/Space/PgDn/G)", cols),
        hxs, clean_line_ok(SL.StyWarn{}, "↓ More below — scroll down (j/↓/Space/PgDn/G)", cols))

def slice_clean(hdr: String, vb: SL.VBuf, scroll: Nat, +cols: Nat, +rows: Nat, back: Bool) ->
  {SC.frame_lines_clean(SC.slice_vbuf(hdr, vb, scroll, cols, rows, back)) == True{} : Bool}:
  match vb:
    case SL.VBuf{ls, _, _, +total}:
      +sc = SC.clamp_scroll(scroll, total, rows)
      +more = Nat.is_lt(sc, SC.max_scroll(total, rows))
      +visible = List.drop(&2, SL.ScreenLine, List.reverse(&2, SL.ScreenLine, ls), sc)
      +n = Nat.sub(rows, 1n)
      +vis0 = SC.pad_lines(n, visible, cols)
      cons_clean(SL.StyHead{}, hdr, cols, SC.with_more_bar(more, vis0, cols),
        with_more_bar_clean(more, vis0, cols, pad_clean(n, visible, cols)))

def localized(+en: Bool, +app: M.AppState, ui: SL.UiMode, +cols: Nat, rows: Nat) ->
  {SC.frame_lines_clean(SC.render_in(en, app, ui, cols, rows)) == True{} : Bool}:
  match ui:
    case SL.ModeList{sel, scroll, expanded}:
      slice_clean(SC.list_title(en, app), SC.list_vbuf_with_holds(en, app, cols, sel, expanded), scroll, cols, rows, False{})
    case SL.ModeCard{+key, scroll, notice}:
      slice_clean(SC.card_title(en, app, key), SC.card_in(en, app, key, notice, cols), scroll, cols, rows, True{})

def prove_tui_yes_requires_full_view(+en: Bool, +app: M.AppState, +jk: String, +sc: Nat, +notice: String,
  drawn_hits: +List<SL.HitRow>, +cols: Nat, +rows: Nat,
  not_end: {Nat.is_le(SC.max_scroll(SL.vbuf_y(SC.card_in(en, app, jk, notice, cols)), rows), sc) == False{} : Bool}) ->
  {AC.is_approve_act(AC.handle_in(en, OS.TeYes{}, app, SL.ModeCard{jk, sc, notice}, drawn_hits, cols, rows)) == False{} : Bool}:
  +total = SL.vbuf_y(SC.card_in(en, app, jk, notice, cols))
  %Equal.sym(Bool, Nat.is_le(SC.max_scroll(total, rows), sc), False{}, not_end) :
    {AC.is_approve_act(Bool.pick(AC.UiAction, _,
      AC.handle_card_yes(en, app, jk, sc, SC.no_ctx()),
      AC.ActNone{SL.ModeCard{jk, sc, Bool.pick(String, en, "Scroll to the bottom before pressing y.", "請先捲動到底部再按 y。")}})) == False{} : Bool}
  {==}

def and_false_r(a: Bool) -> {Bool.and(a, False{}) == False{} : Bool}:
  match a:
    case True{}: {==}
    case False{}: {==}

def prove_webauthn_requires_uv(+flags: U32, +has_ext: Bool, +origin: String, +expected_origin: String, +client_data: String,
  no_uv: {WS.bit(flags, 4) == False{} : Bool}) ->
  {WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data) == False{} : Bool}:
  +rest = Bool.and(WS.ext_ok(flags, has_ext),
    Bool.and(String.eq(origin, expected_origin),
      Bool.and(String.eq(WS.json_str_field(client_data, "origin", ""), expected_origin),
        Bool.and(String.eq(WS.json_str_field(client_data, "type", ""), "webauthn.get"),
          Bool.not(WS.str_contains(client_data, "\"crossOrigin\":true"))))))
  e1 = Equal.trans(Bool, Bool.and(WS.bit(flags, 4), Bool.not(WS.bit(flags, 64))),
    Bool.and(False{}, Bool.not(WS.bit(flags, 64))), False{},
    Equal.cong(Bool, Bool, z => Bool.and(z, Bool.not(WS.bit(flags, 64))), WS.bit(flags, 4), False{}, no_uv),
    {==})
  e2 = Equal.trans(Bool, Bool.and(WS.bit(flags, 1), Bool.and(WS.bit(flags, 4), Bool.not(WS.bit(flags, 64)))),
    Bool.and(WS.bit(flags, 1), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(WS.bit(flags, 1), z), Bool.and(WS.bit(flags, 4), Bool.not(WS.bit(flags, 64))), False{}, e1),
    and_false_r(WS.bit(flags, 1)))
  e3 = Equal.trans(Bool, WS.flags_ok(flags), Bool.and(U32.is_lt(flags, 256), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(U32.is_lt(flags, 256), z), Bool.and(WS.bit(flags, 1), Bool.and(WS.bit(flags, 4), Bool.not(WS.bit(flags, 64)))), False{}, e2),
    and_false_r(U32.is_lt(flags, 256)))
  e4 = Equal.trans(Bool, Bool.and(WS.flags_ok(flags), rest), Bool.and(False{}, rest), False{},
    Equal.cong(Bool, Bool, z => Bool.and(z, rest), WS.flags_ok(flags), False{}, e3),
    {==})
  Equal.trans(Bool, WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data),
    Bool.and(Bool.not(String.is_empty(expected_origin)), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(Bool.not(String.is_empty(expected_origin)), z),
      Bool.and(WS.flags_ok(flags), rest), False{}, e4),
    and_false_r(Bool.not(String.is_empty(expected_origin))))

def prove_webauthn_requires_origin(+flags: U32, +has_ext: Bool, +origin: String, +expected_origin: String, +client_data: String,
  bad_orig: {String.eq(origin, expected_origin) == False{} : Bool}) ->
  {WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data) == False{} : Bool}:
  +tail = Bool.and(String.eq(WS.json_str_field(client_data, "origin", ""), expected_origin),
    Bool.and(String.eq(WS.json_str_field(client_data, "type", ""), "webauthn.get"),
      Bool.not(WS.str_contains(client_data, "\"crossOrigin\":true"))))
  e1 = Equal.trans(Bool, Bool.and(String.eq(origin, expected_origin), tail),
    Bool.and(False{}, tail), False{},
    Equal.cong(Bool, Bool, z => Bool.and(z, tail), String.eq(origin, expected_origin), False{}, bad_orig),
    {==})
  e2 = Equal.trans(Bool, Bool.and(WS.ext_ok(flags, has_ext), Bool.and(String.eq(origin, expected_origin), tail)),
    Bool.and(WS.ext_ok(flags, has_ext), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(WS.ext_ok(flags, has_ext), z), Bool.and(String.eq(origin, expected_origin), tail), False{}, e1),
    and_false_r(WS.ext_ok(flags, has_ext)))
  e3 = Equal.trans(Bool, Bool.and(WS.flags_ok(flags), Bool.and(WS.ext_ok(flags, has_ext), Bool.and(String.eq(origin, expected_origin), tail))),
    Bool.and(WS.flags_ok(flags), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(WS.flags_ok(flags), z),
      Bool.and(WS.ext_ok(flags, has_ext), Bool.and(String.eq(origin, expected_origin), tail)), False{}, e2),
    and_false_r(WS.flags_ok(flags)))
  Equal.trans(Bool, WS.check_webauthn_fields(flags, has_ext, origin, expected_origin, client_data),
    Bool.and(Bool.not(String.is_empty(expected_origin)), False{}), False{},
    Equal.cong(Bool, Bool, z => Bool.and(Bool.not(String.is_empty(expected_origin)), z),
      Bool.and(WS.flags_ok(flags), Bool.and(WS.ext_ok(flags, has_ext), Bool.and(String.eq(origin, expected_origin), tail))), False{}, e3),
    and_false_r(Bool.not(String.is_empty(expected_origin))))

def prove_webauthn_requires_nonempty_origin(flags: U32, has_ext: Bool, origin: String, client_data: String) ->
  {WS.check_webauthn_fields(flags, has_ext, origin, "", client_data) == False{} : Bool}:
  {==}

def pick_cooling_no_approve(at_end: Bool, en: Bool, app: M.AppState, jk: String, sc: Nat, sha: String, lns: Nat, txt: String, ok: Bool, bq: Bool, sqid: Nat, sseal: Nat, ch: Bool) ->
  {AC.is_approve_act(Bool.pick(AC.UiAction, at_end,
    AC.handle_card_yes(en, app, jk, sc, SC.CardCtx{sha, lns, txt, ok, bq, sqid, sseal, ch, True{}}),
    AC.ActNone{SL.ModeCard{jk, sc, Bool.pick(String, en, "Scroll to the bottom before pressing y.", "請先捲動到底部再按 y。")}})) == False{} : Bool}:
  match at_end app bq:
    case False{} _ _: {==}
    case True{} M.AppState{_, _, _, _, _, _, _, _} True{}: {==}
    case True{} M.AppState{_, _, _, _, _, _, _, _} False{}: {==}

def prove_tui_cooling_blocks_approve(+en: Bool, +app: M.AppState, +jk: String, +sc: Nat, +notice: String,
  +sha: String, +lns: Nat, +txt: String, +ok: Bool, +bq: Bool, +sqid: Nat, +sseal: Nat, +ch: Bool,
  drawn_hits: +List<SL.HitRow>, +cols: Nat, +rows: Nat) ->
  {AC.is_approve_act(AC.handle_in_ctx(en, OS.TeYes{}, app, SL.ModeCard{jk, sc, notice},
    SC.CardCtx{sha, lns, txt, ok, bq, sqid, sseal, ch, True{}}, drawn_hits, cols, rows)) == False{} : Bool}:
  +ctx : SC.CardCtx = SC.CardCtx{sha, lns, txt, ok, bq, sqid, sseal, ch, True{}}
  +total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
  pick_cooling_no_approve(Nat.is_le(SC.max_scroll(total, rows), sc), en, app, jk, sc, sha, lns, txt, ok, bq, sqid, sseal, ch)
