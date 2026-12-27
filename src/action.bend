# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./words.bend as W
import ./model.bend as M
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./osc.bend as OS

# Pure TUI action dispatch: decides every reaction to keys and SGR taps without IO.

type UiAction is Data:
  ActNone{ui: SL.UiMode}
  ActSeen{ui: SL.UiMode, job_key: String}
  ActApprove{ui: SL.UiMode, qid: Nat, seal: Nat}
  ActDecline{ui: SL.UiMode, qid: Nat, seal: Nat}
  ActDismiss{ui: SL.UiMode, qid: Nat}
  ActQuit{}

def nav_items_of(vb: SL.VBuf) -> +List<SL.ListItem>:
  match vb:
    case SL.VBuf{_, _, nav, _}:
      List.reverse(&2, SL.ListItem, nav)

def nav_len(xs: +List<SL.ListItem>) -> Nat:
  match xs:
    case Nil{}:
      0n
    case Con{_, t}:
      1n+nav_len(t)

def nav_get(xs: +List<SL.ListItem>, idx: Nat) -> Maybe<&2, SL.ListItem>:
  match xs idx:
    case Nil{} _:
      None{}
    case Con{h, _} 0n:
      Some{h}
    case Con{_, t} 1n+p:
      nav_get(t, p)

def approve_q_chk(jk: String, sc: Nat, qid: Nat, seal: Nat, needs_sig: Bool) -> UiAction:
  match needs_sig:
    case True{}:
      ActNone{SL.ModeCard{jk, sc, W.w_refused_sig()}}
    case False{}:
      ActApprove{SL.ModeCard{jk, 0n, W.w_answered() ++ "yes"}, qid, seal}

def approve_card_q(core: K.State, jk: String, sc: Nat, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}:
      ActNone{SL.ModeCard{jk, sc, ""}}
    case Some{+q}:
      match q:
        case M.QRec{qid, _, seal, _, _, _, _, _, _, _, _, _, _, _, _}:
          approve_q_chk(jk, sc, qid, seal, M.q_needs_sig(core, q))

def dismiss_card_q(jk: String, sc: Nat, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}:
      ActNone{SL.ModeCard{jk, sc, ""}}
    case Some{M.QRec{qid, _, _, _, _, _, _, _, _, _, _, _, _, _, _}}:
      ActDismiss{SL.ModeCard{jk, 0n, ""}, qid}

def open_nav_item(sel: Nat, sc: Nat, d: Bool, mi: Maybe<&2, SL.ListItem>) -> UiAction:
  match mi:
    case None{}:
      ActNone{SL.ModeList{sel, sc, d}}
    case Some{SL.LiToggleDone{}}:
      ActNone{SL.ModeList{sel, sc, Bool.not(d)}}
    case Some{SL.LiJob{+k}}:
      ActSeen{SL.ModeCard{k, 0n, ""}, k}

def tap_approve_q(core: K.State, jk: String, sc: Nat, mq: Maybe<&2, M.QRec>) -> UiAction:
  approve_card_q(core, jk, sc, mq)

def decline(jk: String, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}: ActNone{SL.ModeCard{jk, 0n, ""}}
    case Some{M.QRec{qid, _, seal, _, _, _, _, _, _, _, _, _, _, _, _}}:
      ActDecline{SL.ModeCard{jk, 0n, W.w_answered() ++ "no"}, qid, seal}

def handle_tap_target(mt: Maybe<&2, SL.HitTarget>, app: M.AppState, ui: SL.UiMode) -> UiAction:
  match mt:
    case None{}:
      ActNone{ui}
    case Some{SL.HitJob{+k}}:
      ActSeen{SL.ModeCard{k, 0n, ""}, k}
    case Some{SL.HitBack{}}:
      ActNone{SL.ModeList{0n, 0n, False{}}}
    case Some{SL.HitToggleDone{}}:
      match ui:
        case SL.ModeList{sel, sc, d}:
          ActNone{SL.ModeList{sel, sc, Bool.not(d)}}
        case other:
          ActNone{other}
    case Some{SL.HitApprove{qid}}:
      match app ui:
        case M.AppState{core, _, _, _, qs, _, _, _} SL.ModeCard{jk, sc, _}:
          tap_approve_q(core, jk, sc, M.q_find(qs, qid))
        case _ other:
          ActNone{other}
    case Some{SL.HitDecline{qid}}:
      match app ui:
        case M.AppState{_, _, _, _, qs, _, _, _} SL.ModeCard{jk, _, _}: decline(jk, M.q_find(qs, qid))
        case _ other: ActNone{other}
    case Some{SL.HitDismiss{qid}}:
      ActDismiss{ui, qid}

def ui_scroll(ui: SL.UiMode) -> Nat:
  match ui:
    case SL.ModeList{_, sc, _}: sc
    case SL.ModeCard{_, sc, _}: sc

def action_scroll(act: UiAction) -> Nat:
  match act:
    case ActNone{ui}: ui_scroll(ui)
    case ActSeen{ui, _}: ui_scroll(ui)
    case ActApprove{ui, _, _}: ui_scroll(ui)
    case ActDecline{ui, _, _}: ui_scroll(ui)
    case ActDismiss{ui, _}: ui_scroll(ui)
    case ActQuit{}: 0n

def selected_y(hits: +List<SL.HitRow>, i: Nat) -> Nat:
  match hits i:
    case Nil{} _: 0n
    case Con{SL.HitAt{y, _, _}, _} 0n: y
    case Con{_, t} 1n+p: selected_y(t, p)

def reveal(+i: Nat, +sc: Nat, d: Bool, rows: Nat, hits: +List<SL.HitRow>) -> UiAction:
  +y = selected_y(List.reverse(&2, SL.HitRow, hits), i)
  +least = Nat.sub(2n+y, Nat.sub(rows, 1n))
  top = Bool.pick(Nat, Nat.is_lt(y, sc), y, sc)
  ActNone{SL.ModeList{i, Bool.pick(Nat, Nat.is_lt(sc, least), least, top), d}}

def targets(vb: SL.VBuf) -> +List<SL.HitRow>:
  match vb:
    case SL.VBuf{_, hits, _, _}: hits

def handle_list_nav(hits: +List<SL.HitRow>, ev: OS.TermEvent, nav: +List<SL.ListItem>, cnt: Nat, total: Nat, rows: Nat, +sel: Nat, +sc: Nat, +d: Bool) -> UiAction:
  match ev:
    case OS.TeQuit{}:
      ActQuit{}
    case OS.TeDown{}:
      nxt = Bool.pick(Nat, Nat.is_lt(1n+sel, cnt), 1n+sel, sel)
      reveal(nxt, sc, d, rows, hits)
    case OS.TeUp{}:
      prv = Bool.pick(Nat, Nat.is_lt(0n, sel), Nat.sub(sel, 1n), 0n)
      reveal(prv, sc, d, rows, hits)
    case OS.TeScrollDown{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.add(sc, 2n), total, rows), d}}
    case OS.TeScrollUp{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.sub(sc, 2n), total, rows), d}}
    case OS.TeEnter{}:
      open_nav_item(sel, sc, d, nav_get(nav, sel))
    case _:
      ActNone{SL.ModeList{sel, sc, d}}

def handle_list_ev(app: M.AppState, +sel: Nat, sc: Nat, +d: Bool, cols: Nat, rows: Nat, ev: OS.TermEvent) -> UiAction:
  +vb = SL.build_list_vbuf(app, cols, sel, d)
  +nav = nav_items_of(vb)
  handle_list_nav(targets(vb), ev, nav, nav_len(nav), SL.vbuf_y(vb), rows, sel, sc, d)

def handle_card_yes(app: M.AppState, +jk: String, sc: Nat) -> UiAction:
  match app:
    case M.AppState{core, _, _, _, qs, _, _, _}:
      approve_card_q(core, jk, sc, M.q_open_for_job(qs, jk))

def handle_card_dismiss(app: M.AppState, +jk: String, sc: Nat) -> UiAction:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}:
      dismiss_card_q(jk, sc, M.q_open_for_job(qs, jk))

def handle_no(app: M.AppState, +jk: String) -> UiAction:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: decline(jk, M.q_open_for_job(qs, jk))

def handle_card_ev(en: Bool, app: M.AppState, +jk: String, +sc: Nat, +notice: String, cols: Nat, rows: Nat, ev: OS.TermEvent) -> UiAction:
  match ev:
    case OS.TeYes{}:
      handle_card_yes(app, jk, sc)
    case OS.TeNo{}:
      handle_no(app, jk)
    case OS.TeDismiss{}:
      handle_card_dismiss(app, jk, sc)
    case OS.TeBack{}:
      ActNone{SL.ModeList{0n, 0n, False{}}}
    case OS.TeQuit{}:
      ActNone{SL.ModeList{0n, 0n, False{}}}
    case OS.TeDown{}:
      total = SL.vbuf_y(SC.card_in(en, app, jk, notice, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(1n+sc, total, rows), notice}}
    case OS.TeUp{}:
      total = SL.vbuf_y(SC.card_in(en, app, jk, notice, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.sub(sc, 1n), total, rows), notice}}
    case OS.TeScrollDown{}:
      total = SL.vbuf_y(SC.card_in(en, app, jk, notice, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.add(sc, 2n), total, rows), notice}}
    case OS.TeScrollUp{}:
      total = SL.vbuf_y(SC.card_in(en, app, jk, notice, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.sub(sc, 2n), total, rows), notice}}
    case _:
      ActNone{SL.ModeCard{jk, sc, notice}}

def handle_in(en: Bool, ev: OS.TermEvent, app: M.AppState, ui: SL.UiMode, drawn_hits: +List<SL.HitRow>, cols: Nat, rows: Nat) -> UiAction:
  match ev:
    case OS.TeNone{}:
      ActNone{ui}
    case OS.TeTap{_, y}:
      handle_tap_target(SC.hit_lookup(drawn_hits, y), app, ui)
    case other:
      match ui:
        case SL.ModeList{sel, sc, d}:
          handle_list_ev(app, sel, sc, d, cols, rows, other)
        case SL.ModeCard{jk, sc, notice}:
          handle_card_ev(en, app, jk, sc, notice, cols, rows, other)

def handle_event(ev: OS.TermEvent, app: M.AppState, ui: SL.UiMode, drawn_hits: +List<SL.HitRow>, cols: Nat, rows: Nat) -> UiAction:
  handle_in(False{}, ev, app, ui, drawn_hits, cols, rows)
