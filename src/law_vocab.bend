# SPDX-License-Identifier: CC0-1.0
import Base
import ../core/kernel.bend as K
import ./codec.bend as C
import ./model.bend as M
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./osc.bend as OS

# Pure predicate vocabulary shared by LAWS.bend and PROOF.bend.

def is_nl_char(c: Char) -> Bool:
  match c:
    case Chr{+x}:
      Bool.or(U32.is_eq(x, 10), U32.is_eq(x, 13))

def no_nl(s: String) -> Bool:
  match s:
    case SNil{}: True{}
    case SCon{c, t}: Bool.and(Bool.not(is_nl_char(c)), no_nl(t))

def board_of(app: M.AppState) -> +List<K.QEntry>:
  match app:
    case M.AppState{K.St{_, _, _, _, _, _, _, bd, _, _, _, _, _}, _, _, _, _, _, _, _}: bd

def core_of(app: M.AppState) -> K.State:
  match app:
    case M.AppState{c, _, _, _, _, _, _, _}: c

def core_items(c: K.State) -> +List<K.Item>:
  match c:
    case K.St{_, _, _, _, _, _, its, _, _, _, _, _, _}: its

def policy_of(c: K.State) -> K.Policy:
  match c:
    case K.St{_, p, _, _, _, _, _, _, _, _, _, _, _}: p

def last_at_of(app: M.AppState) -> Nat:
  match app:
    case M.AppState{_, M.CMeta{la, _, _, _, _, _}, _, _, _, _, _, _}: la

def stop_line_of(app: M.AppState) -> Nat:
  match app:
    case M.AppState{_, M.CMeta{_, sl, _, _, _, _}, _, _, _, _, _, _}: sl

def board_id_of(app: M.AppState) -> String:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, bid, _}, _, _, _, _, _, _}: bid

def qs_of(app: M.AppState) -> +List<M.QRec>:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: qs

def has_open_q(app: M.AppState) -> Bool:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: M.opt_is_some(M.first_open_q(qs))

def has_working_job(app: M.AppState) -> Bool:
  match app:
    case M.AppState{_, _, jobs, order, qs, _, _, _}:
      M.list_non_empty(M.group_jobs(jobs, order, qs, M.GrpWorking{}))

def status_is_blocked(st: M.RexStatus) -> Bool:
  match st:
    case M.StBlocked{_, _}: True{}
    case _: False{}

def vbuf_top_hit_height_ge2(b: SL.VBuf) -> Bool:
  match b:
    case SL.VBuf{_, Con{SL.HitAt{y0, y1, _}, _}, _, _}: Nat.is_le(1n+y0, y1)
    case _: False{}

def ev_is_inbox_safe(mev: Maybe<&2, C.LedgerEvent>) -> Bool:
  match mev:
    case None{}: True{}
    case Some{C.EvJob{_, _, _, _, _, _, _, _}}: True{}
    case Some{C.EvAsk{_, _, _, _, _, _, _, _, _, _, _}}: True{}
    case Some{C.EvReplace{_, _, _, _, _, _, _, _, _, _, _}}: True{}
    case Some{_}: False{}

def ui_total_lines(app: M.AppState, ui: SL.UiMode, cols: Nat) -> Nat:
  match ui:
    case SL.ModeList{sel, _, d}: SL.vbuf_y(SC.list_vbuf_with_holds(False{}, app, cols, sel, d))
    case SL.ModeCard{jk, _, notice}: SL.vbuf_y(SC.build_card_vbuf(app, jk, notice, cols))

def scroll_step_ev(ui: SL.UiMode, down: Bool, wheel: Bool) -> OS.TermEvent:
  match ui down wheel:
    case SL.ModeList{_, _, _} True{} _: OS.TeScrollDown{}
    case SL.ModeList{_, _, _} False{} _: OS.TeScrollUp{}
    case SL.ModeCard{_, _, _} True{} True{}: OS.TeScrollDown{}
    case SL.ModeCard{_, _, _} False{} True{}: OS.TeScrollUp{}
    case SL.ModeCard{_, _, _} True{} False{}: OS.TeDown{}
    case SL.ModeCard{_, _, _} False{} False{}: OS.TeUp{}
