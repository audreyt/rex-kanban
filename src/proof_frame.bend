# SPDX-License-Identifier: CC0-1.0
import Base
import ./model.bend as M
import ./board.bend as B
import ./width.bend as U
import ./screen_list.bend as SL
import ./screen.bend as SC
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

def slice_clean(hdr: String, vb: SL.VBuf, scroll: Nat, +cols: Nat, +rows: Nat, back: Bool) ->
  {SC.frame_lines_clean(SC.slice_vbuf(hdr, vb, scroll, cols, rows, back)) == True{} : Bool}:
  match vb:
    case SL.VBuf{ls, _, _, total}:
      +visible = List.drop(&2, SL.ScreenLine, List.reverse(&2, SL.ScreenLine, ls), SC.clamp_scroll(scroll, total, rows))
      +n = Nat.sub(rows, 1n)
      cons_clean(SL.StyHead{}, hdr, cols, SC.pad_lines(n, visible, cols), pad_clean(n, visible, cols))

def localized(+en: Bool, +app: M.AppState, ui: SL.UiMode, +cols: Nat, rows: Nat) ->
  {SC.frame_lines_clean(SC.render_in(en, app, ui, cols, rows)) == True{} : Bool}:
  match ui:
    case SL.ModeList{sel, scroll, expanded}:
      slice_clean(SC.list_title(en, app), SL.from_view(B.view(en, app), cols, sel, expanded), scroll, cols, rows, False{})
    case SL.ModeCard{+key, scroll, notice}:
      slice_clean(SC.card_title(en, app, key), SC.card_in(en, app, key, notice, cols), scroll, cols, rows, True{})
