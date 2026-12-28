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
  ActOpen{ui: SL.UiMode, job_key: String}
  ActSeen{ui: SL.UiMode, job_key: String}
  ActApprove{ui: SL.UiMode, qid: Nat, seal: Nat}
  ActDecline{ui: SL.UiMode, qid: Nat, seal: Nat}
  ActDismiss{ui: SL.UiMode, qid: Nat}
  ActCancelHold{ui: SL.UiMode, hold_eid: String}
  ActStop{ui: SL.UiMode}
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

# When bound_q is True (always true in the real TUI writer), y and tap Approve
# strictly use the displayed question's (shown_qid, shown_seal) and NEVER read
# a newly swapped question from the live state.
def approve_bound_q_m(core: K.State, jk: String, sc: Nat, sqid: Nat, sseal: Nat, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}: ActApprove{SL.ModeCard{jk, 0n, W.w_answered() ++ "yes"}, sqid, sseal}
    case Some{q}: approve_q_chk(jk, sc, sqid, sseal, M.q_needs_sig(core, q))

def approve_bound_ctx(+en: Bool, core: K.State, qs: +List<M.QRec>, +jk: String, +sc: Nat, ctx: SC.CardCtx) -> UiAction:
  match ctx:
    case SC.CardCtx{_, _, _, _, _, _, _, _, True{}}:
      ActNone{SL.ModeCard{jk, sc, Bool.pick(String, en,
        "Question just changed — wait 3 seconds and review before pressing y.",
        "問題剛剛變更，請等 3 秒並重新閱讀後再按 y。")}}
    case SC.CardCtx{_, _, _, _, True{}, +sqid, +sseal, _, False{}}:
      Bool.pick(UiAction, Nat.is_eq(sqid, 0n),
        ActNone{SL.ModeCard{jk, sc, ""}},
        approve_bound_q_m(core, jk, sc, sqid, sseal, M.q_find(qs, sqid)))
    case SC.CardCtx{_, _, _, _, False{}, _, _, _, False{}}:
      approve_card_q(core, jk, sc, M.q_open_for_job(qs, jk))

def dismiss_card_q(jk: String, sc: Nat, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}:
      ActNone{SL.ModeCard{jk, sc, ""}}
    case Some{M.QRec{qid, _, _, _, _, _, _, _, _, _, _, _, _, _, _}}:
      ActDismiss{SL.ModeCard{jk, 0n, ""}, qid}

# Only write `seen` to the ledger when opening a completed card in "Ready to
# review" (no open question). Opening a card with an open question uses ActOpen
# so agents polling `kanban status` cannot observe when the owner starts reading.
def open_card_action(app: M.AppState, +k: String) -> UiAction:
  Bool.pick(UiAction, M.job_needs_review(app, k),
    ActSeen{SL.ModeCard{k, 0n, ""}, k},
    ActOpen{SL.ModeCard{k, 0n, ""}, k})

def open_nav_item(app: M.AppState, sel: Nat, sc: Nat, d: Bool, mi: Maybe<&2, SL.ListItem>) -> UiAction:
  match mi:
    case None{}:
      ActNone{SL.ModeList{sel, sc, d}}
    case Some{SL.LiToggleDone{}}:
      ActNone{SL.ModeList{sel, sc, Bool.not(d)}}
    case Some{SL.LiJob{+k}}:
      open_card_action(app, k)

def decline(jk: String, mq: Maybe<&2, M.QRec>) -> UiAction:
  match mq:
    case None{}: ActNone{SL.ModeCard{jk, 0n, ""}}
    case Some{M.QRec{qid, _, seal, _, _, _, _, _, _, _, _, _, _, _, _}}:
      ActDecline{SL.ModeCard{jk, 0n, W.w_answered() ++ "no"}, qid, seal}

def handle_tap_target(+en: Bool, mt: Maybe<&2, SL.HitTarget>, app: M.AppState, ui: SL.UiMode, ctx: SC.CardCtx) -> UiAction:
  match mt:
    case None{}:
      ActNone{ui}
    case Some{SL.HitJob{+k}}:
      open_card_action(app, k)
    case Some{SL.HitBack{}}:
      ActNone{SL.ModeList{0n, 0n, False{}}}
    case Some{SL.HitToggleDone{}}:
      match ui:
        case SL.ModeList{sel, sc, d}:
          ActNone{SL.ModeList{sel, sc, Bool.not(d)}}
        case other:
          ActNone{other}
    case Some{SL.HitApprove{_}}:
      match app ui:
        case M.AppState{core, _, _, _, qs, _, _, _} SL.ModeCard{jk, sc, _}:
          approve_bound_ctx(en, core, qs, jk, sc, ctx)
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
    case ActOpen{ui, _}: ui_scroll(ui)
    case ActSeen{ui, _}: ui_scroll(ui)
    case ActApprove{ui, _, _}: ui_scroll(ui)
    case ActDecline{ui, _, _}: ui_scroll(ui)
    case ActDismiss{ui, _}: ui_scroll(ui)
    case ActCancelHold{ui, _}: ui_scroll(ui)
    case ActStop{ui}: ui_scroll(ui)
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

def same_item(a: SL.ListItem, b: SL.ListItem) -> Bool:
  match a b:
    case SL.LiJob{x} SL.LiJob{y}: String.eq(x, y)
    case SL.LiToggleDone{} SL.LiToggleDone{}: True{}
    case _ _: False{}

def position_of(xs: +List<SL.ListItem>, +item: SL.ListItem, +i: Nat) -> Nat:
  match xs:
    case Nil{}: 0n
    case Con{h, t}: Bool.pick(Nat, same_item(h,item), i, position_of(t,item,1n+i))

def relocate(old: Maybe<&2, SL.ListItem>, +vb: SL.VBuf, sc: Nat, expanded: Bool, rows: Nat) -> UiAction:
  match old:
    case None{}: ActNone{SL.ModeList{0n,0n,expanded}}
    case Some{item}: reveal(position_of(nav_items_of(vb),item,0n), sc, expanded, rows, targets(vb))

def active_mode(act: UiAction, fallback: SL.UiMode) -> SL.UiMode:
  match act:
    case ActNone{ui}: ui
    case _: fallback

def preserve_selection(changed: Bool, +ui: SL.UiMode, before: M.AppState, after: M.AppState, +cols: Nat, rows: Nat) -> SL.UiMode:
  match changed ui:
    case False{} u: u
    case True{} SL.ModeList{+sel, sc, +expanded}:
      old = nav_get(nav_items_of(SL.build_list_vbuf(before,cols,sel,expanded)), sel)
      vb = SC.list_vbuf_with_holds(True{},after,cols,sel,expanded)
      active_mode(relocate(old,vb,sc,expanded,rows),ui)
    case True{} u: SC.clear_notice(u)

def stable_action(locked: Bool, ui: SL.UiMode, act: UiAction) -> UiAction:
  match locked act:
    case True{} ActOpen{_,_}: ActNone{ui}
    case True{} ActSeen{_,_}: ActNone{ui}
    case True{} ActDecline{_,_,_}: ActNone{ui}
    case True{} ActDismiss{_,_}: ActNone{ui}
    case _ other: other

def cancel_hold_m(mh: Maybe<&2, M.HoldRec>, ui: SL.UiMode) -> UiAction:
  match mh:
    case None{}: ActNone{ui}
    case Some{M.HoldRec{hid, _, _, _, _, _, _, _}}: ActCancelHold{ui, hid}

def cancel_hold_act(app: M.AppState, ui: SL.UiMode) -> UiAction:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      cancel_hold_m(M.first_active_hold(M.policy_holds(pol)), ui)

def page_step(+rows: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_lt(2n, rows), Nat.sub(rows, 2n), 1n)

def handle_list_nav(app: M.AppState, hits: +List<SL.HitRow>, ev: OS.TermEvent, nav: +List<SL.ListItem>, cnt: Nat, +total: Nat, +hold_h: Nat, +rows: Nat, +sel: Nat, +sc: Nat, +d: Bool) -> UiAction:
  match ev:
    case OS.TeQuit{}:
      ActQuit{}
    case OS.TeCancelHold{}:
      cancel_hold_act(app, SL.ModeList{sel, sc, d})
    case OS.TeStop{}:
      ActStop{SL.ModeList{sel, sc, d}}
    case OS.TeDown{}:
      in_hold = Bool.and(Nat.is_lt(0n, hold_h), Bool.and(Nat.is_lt(sc, hold_h), Nat.is_lt(sc, SC.max_scroll(total, rows))))
      nxt = Bool.pick(Nat, Nat.is_lt(1n+sel, cnt), 1n+sel, sel)
      Bool.pick(UiAction, in_hold,
        ActNone{SL.ModeList{sel, SC.clamp_scroll(1n+sc, total, rows), d}},
        reveal(nxt, sc, d, rows, hits))
    case OS.TeUp{}:
      at_top_sel = Bool.and(Nat.is_eq(sel, 0n), Nat.is_lt(0n, sc))
      prv = Bool.pick(Nat, Nat.is_lt(0n, sel), Nat.sub(sel, 1n), 0n)
      Bool.pick(UiAction, at_top_sel,
        ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.sub(sc, 1n), total, rows), d}},
        reveal(prv, sc, d, rows, hits))
    case OS.TeScrollDown{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.add(sc, 2n), total, rows), d}}
    case OS.TeScrollUp{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.sub(sc, 2n), total, rows), d}}
    case OS.TePageDown{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.add(sc, page_step(rows)), total, rows), d}}
    case OS.TePageUp{}:
      ActNone{SL.ModeList{sel, SC.clamp_scroll(Nat.sub(sc, page_step(rows)), total, rows), d}}
    case OS.TeTop{}:
      ActNone{SL.ModeList{sel, 0n, d}}
    case OS.TeBottom{}:
      ActNone{SL.ModeList{sel, SC.max_scroll(total, rows), d}}
    case OS.TeEnter{}:
      open_nav_item(app, sel, sc, d, nav_get(nav, sel))
    case _:
      ActNone{SL.ModeList{sel, sc, d}}

def handle_list_ev(+en: Bool, +app: M.AppState, +sel: Nat, sc: Nat, +d: Bool, +cols: Nat, rows: Nat, ev: OS.TermEvent) -> UiAction:
  +vb = SC.list_vbuf_with_holds(en, app, cols, sel, d)
  +hold_h = SC.hold_banner_lines(en, app, cols)
  +nav = nav_items_of(vb)
  handle_list_nav(app, targets(vb), ev, nav, nav_len(nav), SL.vbuf_y(vb), hold_h, rows, sel, sc, d)

def handle_card_yes(en: Bool, app: M.AppState, +jk: String, sc: Nat, ctx: SC.CardCtx) -> UiAction:
  match app:
    case M.AppState{core, _, _, _, qs, _, _, _}:
      approve_bound_ctx(en, core, qs, jk, sc, ctx)

def handle_card_dismiss(app: M.AppState, +jk: String, sc: Nat) -> UiAction:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}:
      dismiss_card_q(jk, sc, M.q_open_for_job(qs, jk))

def handle_no(app: M.AppState, +jk: String) -> UiAction:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: decline(jk, M.q_open_for_job(qs, jk))

def is_approve_act(act: UiAction) -> Bool:
  match act:
    case ActApprove{_, _, _}: True{}
    case _: False{}

def handle_card_ev_ctx(+en: Bool, +app: M.AppState, +jk: String, +sc: Nat, +notice: String, +ctx: SC.CardCtx, +cols: Nat, +rows: Nat, ev: OS.TermEvent) -> UiAction:
  match ev:
    case OS.TeYes{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      Bool.pick(UiAction, Nat.is_le(SC.max_scroll(total, rows), sc),
        handle_card_yes(en, app, jk, sc, ctx),
        ActNone{SL.ModeCard{jk, sc, Bool.pick(String, en, "Scroll to the bottom before pressing y.", "請先捲動到底部再按 y。")}})
    case OS.TeNo{}:
      handle_no(app, jk)
    case OS.TeDismiss{}:
      handle_card_dismiss(app, jk, sc)
    case OS.TeCancelHold{}:
      cancel_hold_act(app, SL.ModeCard{jk, sc, notice})
    case OS.TeStop{}:
      ActStop{SL.ModeCard{jk, sc, notice}}
    case OS.TeBack{}:
      ActNone{SL.ModeList{0n, 0n, False{}}}
    case OS.TeQuit{}:
      ActQuit{}
    case OS.TeDown{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(1n+sc, total, rows), notice}}
    case OS.TeUp{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.sub(sc, 1n), total, rows), notice}}
    case OS.TeScrollDown{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.add(sc, 2n), total, rows), notice}}
    case OS.TeScrollUp{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.sub(sc, 2n), total, rows), notice}}
    case OS.TePageDown{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.add(sc, page_step(rows)), total, rows), notice}}
    case OS.TePageUp{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.clamp_scroll(Nat.sub(sc, page_step(rows)), total, rows), notice}}
    case OS.TeTop{}:
      ActNone{SL.ModeCard{jk, 0n, notice}}
    case OS.TeBottom{}:
      total = SL.vbuf_y(SC.card_in_ctx(en, app, jk, notice, ctx, cols))
      ActNone{SL.ModeCard{jk, SC.max_scroll(total, rows), notice}}
    case _:
      ActNone{SL.ModeCard{jk, sc, notice}}

def handle_card_ev(+en: Bool, +app: M.AppState, +jk: String, +sc: Nat, +notice: String, +cols: Nat, +rows: Nat, ev: OS.TermEvent) -> UiAction:
  handle_card_ev_ctx(en, app, jk, sc, notice, SC.no_ctx(), cols, rows, ev)

def handle_in_ctx(+en: Bool, ev: OS.TermEvent, app: M.AppState, ui: SL.UiMode, +ctx: SC.CardCtx, drawn_hits: +List<SL.HitRow>, cols: Nat, rows: Nat) -> UiAction:
  match ev:
    case OS.TeNone{}:
      ActNone{ui}
    case OS.TeTap{_, y}:
      handle_tap_target(en, SC.hit_lookup(drawn_hits, y), app, ui, ctx)
    case other:
      match ui:
        case SL.ModeList{sel, sc, d}:
          handle_list_ev(en, app, sel, sc, d, cols, rows, other)
        case SL.ModeCard{jk, sc, notice}:
          handle_card_ev_ctx(en, app, jk, sc, notice, ctx, cols, rows, other)

def handle_in(en: Bool, ev: OS.TermEvent, app: M.AppState, ui: SL.UiMode, drawn_hits: +List<SL.HitRow>, cols: Nat, rows: Nat) -> UiAction:
  handle_in_ctx(en, ev, app, ui, SC.no_ctx(), drawn_hits, cols, rows)

def handle_event(ev: OS.TermEvent, app: M.AppState, ui: SL.UiMode, drawn_hits: +List<SL.HitRow>, cols: Nat, rows: Nat) -> UiAction:
  handle_in(False{}, ev, app, ui, drawn_hits, cols, rows)
