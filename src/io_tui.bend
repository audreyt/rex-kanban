# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/kernel.bend as Rule
import ../rules/hold/kernel.bend as Hold
import ./locale.bend as Locale
import ./escape.bend as E
import ./codec.bend as C
import ./delivery.bend as D
import ./model.bend as M
import ./fold_ops.bend as O
import ./fold.bend as F
import ./screen_list.bend as SL
import ./screen.bend as SC
import ./osc.bend as OS
import ./action.bend as AC
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./io_inbox.bend as IB
import ./io_tty.bend as TY
import ./io_role.bend as IR
import ./io_cli.bend as IC
import ./native.bend as N
import ./role.bend as R
import ./snapshot.bend as S
import ./review_cursor.bend as RC
import ./writer_receipt.bend as WR
import ./hold_target.bend as Target

# Thin TUI event loop: delegates all rendering, hit-testing, and decisions to pure modules.

def settle_ms() -> Nat:
  3000n

type ShownCtx is Data:
  ShownCtx{
    key: String,
    qid: Nat,
    seal: Nat,
    rev: Nat,
    sha: String,
    lines: Nat,
    text: String,
    valid: Bool,
    changed_at: Nat,
    changed_flag: Bool
  }

def empty_shown() -> ShownCtx:
  ShownCtx{"", 0n, 0n, 0n, "none", 0n, "", True{}, 0n, False{}}

def changed_list(changed: Bool, ui: SL.UiMode, sc: ShownCtx, now: Nat) -> ShownCtx:
  match changed ui:
    case True{} SL.ModeList{_,_,_}: ShownCtx{"",0n,0n,0n,"none",0n,"",True{},now,True{}}
    case _ _: sc

def cooling_paint(sc: ShownCtx, now: Nat) -> Bool:
  match sc:
    case ShownCtx{_, _, _, _, _, _, _, _, ch_at, ch_flag}:
      Bool.and(ch_flag, Bool.not(Rule.settled(now, ch_at, 3500n)))

def to_card_ctx(sc: ShownCtx, now: Nat) -> SC.CardCtx:
  match sc:
    case ShownCtx{_, qid, seal, _, sha, lns, txt, ok, ch_at, +ch_flag}:
      cl = Bool.not(SC.view_settled_ok(ch_flag, now, ch_at))
      SC.CardCtx{sha, lns, txt, ok, True{}, qid, seal, ch_flag, cl}

type TuiState is Data:
  TuiState{
    inb: IB.InboxState,
    ui: SL.UiMode,
    shown: ShownCtx,
    inp: OS.InpState,
    prev: SL.Frame,
    st: M.RexStatus,
    cols: Nat,
    rows: Nat,
    tick: Nat,
    dirty: Bool,
    quit: Bool,
    progress: RC.Cursor
  }

def app_of_inb(inb: IB.InboxState) -> M.AppState:
  match inb:
    case IB.InbState{S.Snap{acc, _}, _, _}: F.fold_app(acc)

def inb_revision(inb: IB.InboxState) -> Nat:
  match inb:
    case IB.InbState{snap, _, _}: S.revision(snap)

def board_dir(b: IR.Board) -> String:
  match b:
    case IR.Board{dir, _, _}: dir

def board_is_home(b: IR.Board) -> Bool:
  match b:
    case IR.Board{_, R.Home{}, _}: True{}
    case IR.Board{_, R.Follow{}, _}: False{}

def action_id(b: IR.Board) -> IO(String):
  match b:
    case IR.Board{_, R.Home{}, _}: IS.writer_id()
    case IR.Board{_, R.Follow{}, _}: IS.random_id("wf_")

def frame_hits(f: SL.Frame) -> +List<SL.HitRow>:
  match f:
    case SL.Frame{_, hs, _, _}: hs

def receipt(b: IR.Board, app: M.AppState, eid: String) -> Maybe<&2, String>:
  match b app:
    case IR.Board{_, R.Home{}, _} M.AppState{_, _, _, _, _, seen, _, _}: IC.map_get_str(seen, eid)
    case IR.Board{_, R.Follow{}, _} _: None{}

def reply(+board: IR.Board, +app: M.AppState, now: Nat, +eid: String, ui: SL.UiMode) -> SL.UiMode:
  SC.answer_notice(IR.english(board),ui,receipt(board,app,eid),now,app)

def live_q_pair_m(mq: Maybe<&2, M.QRec>) -> Nat & Nat:
  match mq:
    case None{}: (0n, 0n)
    case Some{M.QRec{qid, _, seal, _, _, _, _, _, _, _, _, _, _, _, _}}: (qid, seal)

def live_q_pair(app: M.AppState, jk: String) -> Nat & Nat:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: live_q_pair_m(M.q_open_for_job(qs, jk))

def ci_to_shown(jk: String, qid: Nat, seal: Nat, rev: Nat, ci: IB.CtxInfo, ch_at: Nat, ch_flag: Bool) -> ShownCtx:
  match ci:
    case IB.CtxInfo{sha, lns, txt, ok}: ShownCtx{jk, qid, seal, rev, sha, lns, txt, ok, ch_at, ch_flag}

def snapshot_card_pair(dir: String, +app: M.AppState, +jk: String, ch_at: Nat, ch_flag: Bool, pr: Nat & Nat) -> IO(ShownCtx):
  match pr:
    case (qid, seal):
      +rev = D.revision(app, jk)
      do IO<ShownCtx>:
        ci : IB.CtxInfo <- IB.read_context_info(dir, jk)
        return ci_to_shown(jk, qid, seal, rev, ci, ch_at, ch_flag)

def snapshot_card(dir: String, +app: M.AppState, +jk: String, ch_at: Nat, ch_flag: Bool) -> IO(ShownCtx):
  snapshot_card_pair(dir, app, jk, ch_at, ch_flag, live_q_pair(app, jk))

def reset_card_scroll(ui: SL.UiMode) -> SL.UiMode:
  match ui:
    case SL.ModeCard{k, _, n}: SL.ModeCard{k, 0n, n}
    case other: other

def refresh_shown_ci(ci: IB.CtxInfo, +ui: SL.UiMode, +jk: String, cur: ShownCtx, cqid: Nat, cseal: Nat, crev: Nat, csha: String, cok: Bool, +lqid: Nat, +lseal: Nat, +lrev: Nat, +now: Nat) -> ShownCtx & SL.UiMode:
  match ci:
    case IB.CtxInfo{+lsha, +lns, +txt, +lok}:
      same = Bool.and(Nat.is_eq(cqid, lqid),
        Bool.and(Nat.is_eq(cseal, lseal),
          Bool.and(Nat.is_eq(crev, lrev),
            Bool.and(String.eq(csha, lsha), Bool.pick(Bool, cok, lok, Bool.not(lok))))))
      Bool.pick(ShownCtx & SL.UiMode, same,
        (cur, ui),
        (ShownCtx{jk, lqid, lseal, lrev, lsha, lns, txt, lok, now, Nat.is_lt(0n, lqid)},
          Bool.pick(SL.UiMode, Nat.is_lt(0n, lqid), reset_card_scroll(ui), ui)))

def refresh_shown_pair(dir: String, +app: M.AppState, +ui: SL.UiMode, +jk: String, cur: ShownCtx, cqid: Nat, cseal: Nat, crev: Nat, csha: String, cok: Bool, +now: Nat, lpair: Nat & Nat) -> IO(ShownCtx & SL.UiMode):
  match lpair:
    case (+lqid, +lseal):
      +lrev = D.revision(app, jk)
      do IO<ShownCtx & SL.UiMode>:
        ci : IB.CtxInfo <- IB.read_context_info(dir, jk)
        return refresh_shown_ci(ci, ui, jk, cur, cqid, cseal, crev, csha, cok, lqid, lseal, lrev, now)

def refresh_shown_same(same_key: Bool, dir: String, +app: M.AppState, +ui: SL.UiMode, +jk: String, cur: ShownCtx, cqid: Nat, cseal: Nat, crev: Nat, csha: String, cok: Bool, +now: Nat, lpair: Nat & Nat) -> IO(ShownCtx & SL.UiMode):
  match same_key:
    case False{}:
      do IO<ShownCtx & SL.UiMode>:
        sc2 : ShownCtx <- snapshot_card(dir, app, jk, 0n, False{})
        return (sc2, ui)
    case True{}:
      refresh_shown_pair(dir, app, ui, jk, cur, cqid, cseal, crev, csha, cok, now, lpair)

def refresh_shown_open(dir: String, +app: M.AppState, +ui: SL.UiMode, +jk: String, +cur: ShownCtx, +now: Nat) -> IO(ShownCtx & SL.UiMode):
  match cur:
    case ShownCtx{+ck, cqid, cseal, crev, csha, _, _, cok, _, _}:
      refresh_shown_same(String.eq(ck, jk), dir, app, ui, jk, cur, cqid, cseal, crev, csha, cok, now, live_q_pair(app, jk))

def refresh_shown(dir: String, app: M.AppState, +ui: SL.UiMode, +cur: ShownCtx, now: Nat) -> IO(ShownCtx & SL.UiMode):
  match ui:
    case SL.ModeList{_, _, _}: IO.pure(ShownCtx & SL.UiMode, (cur, ui))
    case SL.ModeCard{+jk, _, _}: refresh_shown_open(dir, app, ui, jk, cur, now)

def view_matches_q(mq: Maybe<&2, M.QRec>, app: M.AppState, sk: String, sqid: Nat, sseal: Nat, srev: Nat, ssha: String, sok: Bool, lsha: String, lok: Bool, +qid: Nat, +seal: Nat) -> Bool:
  match mq:
    case Some{M.QRec{+lqid, _, +lseal, _, +ljk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}}:
      lrev = D.revision(app, ljk)
      Bool.and(sok, Bool.and(lok, Bool.and(String.eq(sk, ljk),
        Bool.and(Nat.is_eq(sqid, qid), Bool.and(Nat.is_eq(sseal, seal),
          M.match_view_str(qid, lqid, lqid, seal, lseal, srev, lrev, ssha, lsha))))))
    case _: False{}

def view_matches_live(shown: ShownCtx, live_ci: IB.CtxInfo, +app: M.AppState, +qid: Nat, seal: Nat, now: Nat) -> Bool:
  match shown live_ci app:
    case ShownCtx{sk, sqid, sseal, srev, ssha, _, _, sok, ch_at, ch_flag} IB.CtxInfo{lsha, _, _, lok} M.AppState{_, _, _, _, qs, _, _, _}:
      settled_ok = SC.view_settled_ok(ch_flag, now, ch_at)
      Bool.and(settled_ok, view_matches_q(M.q_find(qs, qid), app, sk, sqid, sseal, srev, ssha, sok, lsha, lok, qid, seal))

def job_key_of_m(mq: Maybe<&2, M.QRec>, fallback: String) -> String:
  match mq:
    case Some{M.QRec{_, _, _, _, jk, _, _, _, _, _, _, _, _, _, _}}: jk
    case None{}: fallback

def job_key_of_q(app: M.AppState, qid: Nat, fallback: String) -> String:
  match app:
    case M.AppState{_, _, _, _, qs, _, _, _}: job_key_of_m(M.q_find(qs, qid), fallback)

def mode_card_notice(ui: SL.UiMode, msg: String) -> SL.UiMode:
  match ui:
    case SL.ModeCard{k, _, _}: SL.ModeCard{k, 0n, msg}
    case other: other

def reject_approve_home(is_home: Bool, +board: IR.Board, inb: IB.InboxState, ui2: SL.UiMode, now: Nat, eid: String, msg: String, live_shown: ShownCtx) -> IO(IB.InboxState & (SL.UiMode & ShownCtx)):
  match is_home:
    case True{}:
      do IO<IB.InboxState & (SL.UiMode & ShownCtx)>:
        inb2 : IB.InboxState <- IR.accept_action(R.AppendLedger{}, board, inb, C.EvReject{now, eid, "context_changed"})
        return (inb2, (mode_card_notice(ui2, msg), live_shown))
    case False{}:
      IO.pure(IB.InboxState & (SL.UiMode & ShownCtx), (inb, (mode_card_notice(ui2, msg), live_shown)))

def next_line(inb: IB.InboxState) -> Nat:
  match inb:
    case IB.InbState{S.Snap{acc, _}, _, _}: WR.position(acc)

def commit_or_reject_approve(ok: Bool, +board: IR.Board, +inb: IB.InboxState, +ui2: SL.UiMode, +qid: Nat, +seal: Nat, +now: Nat, +eid: String, live_shown: ShownCtx) -> IO(IB.InboxState & (SL.UiMode & ShownCtx)):
  match ok:
    case True{}:
      do IO<IB.InboxState & (SL.UiMode & ShownCtx)>:
        +ev : C.LedgerEvent = C.EvAnswer{now, eid, qid, seal, "yes", False{}}
        +inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActApprove{ui2, qid, seal}}), board, inb, ev)
        return (inb2, (reply(board, app_of_inb(inb2), now, WR.bound(ev, next_line(inb)), ui2), live_shown))
    case False{}:
      msg = Bool.pick(String, IR.english(board), "Answer not accepted. Question, card, or context changed — review before retrying.", "問題、卡片或脈絡已變更，回答未獲接受；請重新閱讀後再試。")
      reject_approve_home(board_is_home(board), board, inb, ui2, now, eid, msg, live_shown)

def unpack_approve_2(inb2: IB.InboxState, rest: SL.UiMode & ShownCtx, inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, c: Nat, r: Nat, tk: Nat, q: Bool, nh: RC.Cursor) -> TuiState:
  match rest:
    case (ui3, sc2): TuiState{inb2, ui3, sc2, inp, prev, st, c, r, tk, True{}, q, nh}

def unpack_approve(p: IB.InboxState & (SL.UiMode & ShownCtx), inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, c: Nat, r: Nat, tk: Nat, q: Bool, nh: RC.Cursor) -> TuiState:
  match p:
    case (inb2, rest): unpack_approve_2(inb2, rest, inp, prev, st, c, r, tk, q, nh)

def apply_approve_pair(lpair: Nat & Nat, +ok: Bool, +board: IR.Board, inb: IB.InboxState, ui2: SL.UiMode, qid: Nat, seal: Nat, +now: Nat, eid: String, +jk: String, app: M.AppState, live_ci: IB.CtxInfo, inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, c: Nat, r: Nat, tk: Nat, q: Bool, nh: RC.Cursor) -> IO(TuiState):
  match lpair:
    case (+lqid, +lseal):
      do IO<TuiState>:
        live_shown : ShownCtx = ci_to_shown(jk, lqid, lseal, D.revision(app, jk), live_ci,
          Bool.pick(Nat, ok, 0n, now), Bool.and(Bool.not(ok), Nat.is_lt(0n, lqid)))
        res : IB.InboxState & (SL.UiMode & ShownCtx) <- commit_or_reject_approve(ok, board, inb, ui2, qid, seal, now, eid, live_shown)
        return unpack_approve(res, inp, prev, st, c, r, tk, q, nh)

def shown_key_or(sc: ShownCtx, fallback: String) -> String:
  match sc:
    case ShownCtx{+k, _, _, _, _, _, _, _, _, _}:
      Bool.pick(String, String.is_empty(k), fallback, k)

def apply_action(+board: IR.Board, t: TuiState, act: AC.UiAction) -> IO(TuiState):
  match t act:
    case TuiState{inb, _, sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActNone{ui2}:
      IO.pure(TuiState, TuiState{inb, ui2, sc, inp, prev, st, c, r, tk, True{}, q, nh})
    case TuiState{inb, ui, sc, inp, prev, st, c, r, tk, d, _, nh} AC.ActQuit{}:
      IO.pure(TuiState, TuiState{inb, ui, sc, inp, prev, st, c, r, tk, d, True{}, nh})
    case TuiState{+inb, _, _, inp, prev, st, c, r, tk, _, q, nh} AC.ActOpen{+ui2, +jk}:
      do IO<TuiState>:
        sc2 : ShownCtx <- snapshot_card(board_dir(board), app_of_inb(inb), jk, 0n, False{})
        return TuiState{inb, ui2, sc2, inp, prev, st, c, r, tk, True{}, q, nh}
    case TuiState{inb, _, _, inp, prev, st, c, r, tk, _, q, nh} AC.ActSeen{+ui2, +jk}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- action_id(board)
        +inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActSeen{ui2, jk}}), board, inb, C.EvSeen{now, eid, jk})
        sc2 : ShownCtx <- snapshot_card(board_dir(board), app_of_inb(inb2), jk, 0n, False{})
        return TuiState{inb2, ui2, sc2, inp, prev, st, c, r, tk, True{}, q, nh}
    case TuiState{+inb, _, +sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActApprove{+ui2, +qid, +seal}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- action_id(board)
        +app : M.AppState = app_of_inb(inb)
        +jk : String = shown_key_or(sc, job_key_of_q(app, qid, ""))
        +live_ci : IB.CtxInfo <- IB.read_context_info(board_dir(board), jk)
        +ok : Bool = view_matches_live(sc, live_ci, app, qid, seal, now)
        apply_approve_pair(live_q_pair(app, jk), ok, board, inb, ui2, qid, seal, now, eid, jk, app, live_ci, inp, prev, st, c, r, tk, q, nh)
    case TuiState{+inb, _, sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActDecline{+ui2, +qid, +seal}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- action_id(board)
        +ev : C.LedgerEvent = C.EvAnswer{now, eid, qid, seal, "no", False{}}
        +inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActDecline{ui2, qid, seal}}), board, inb, ev)
        return TuiState{inb2, reply(board,app_of_inb(inb2),now,WR.bound(ev, next_line(inb)),ui2), sc, inp, prev, st, c, r, tk, True{}, q, nh}
    case TuiState{inb, _, sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActDismiss{+ui2, +qid}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- action_id(board)
        inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActDismiss{ui2, qid}}), board, inb, C.EvDismiss{now, eid, qid})
        return TuiState{inb2, ui2, sc, inp, prev, st, c, r, tk, True{}, q, nh}
    case TuiState{inb, _, sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActCancelHold{+ui2, +hid}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- action_id(board)
        inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActCancelHold{ui2, hid}}), board, inb, C.EvHoldCancel{now, eid, hid, "cancelled_from_tui"})
        return TuiState{inb2, ui2, sc, inp, prev, st, c, r, tk, True{}, q, nh}
    case TuiState{inb, _, sc, inp, prev, st, c, r, tk, _, q, nh} AC.ActStop{+ui2}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- action_id(board)
        inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActStop{ui2}}), board, inb, C.EvStop{now, eid})
        return TuiState{inb2, ui2, sc, inp, prev, st, c, r, tk, True{}, q, nh}

def feed_byte_out(+board: IR.Board, t: TuiState, o: OS.InpOut) -> IO(TuiState):
  match t o:
    case TuiState{+inb, +ui, +sc, _, +prev, st, +c, +r, tk, +d, q, +nh} OS.InpOut{inp2, ev}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        act : AC.UiAction = AC.handle_in_ctx(IR.english(board), ev, app_of_inb(inb), ui, to_card_ctx(sc, now), frame_hits(prev), c, r)
        stable : AC.UiAction = AC.stable_action(Bool.or(d, SC.ctx_cooling(to_card_ctx(sc, now))), ui, act)
        apply_action(board, TuiState{inb, ui, sc, inp2, prev, st, c, r, tk, d, q, nh}, RC.require_drawn(nh, d, ui, stable))

def mark_shown_check(ok: Bool, tty: Bool, tot: Nat, bot: Nat, +board: IR.Board, t1: TuiState, +hid: String) -> IO(TuiState):
  match ok t1:
    case False{} t0: IO.pure(TuiState, t0)
    case True{} TuiState{inb1, ui1, sc1, inp1, prev1, st1, c1, r1, tk1, _, q1, nh1}:
      do IO<TuiState>:
        shown_now : Nat <- IS.wall_now_ms()
        eid : String <- IS.writer_id()
        inb2 : IB.InboxState <- IR.accept_action(R.AppendLedger{}, board, inb1, C.EvHoldShown{shown_now, eid, hid, tty, tot, bot})
        return TuiState{inb2, ui1, sc1, inp1, prev1, st1, c1, r1, tk1, True{}, q1, nh1}

def confirm_size(sz: TY.TermSize, +board: IR.Board, +t: TuiState, +id: String, +tty: Bool, pressed: Bool) -> IO(TuiState):
  match sz t:
    case TY.TSize{+cols, rows} TuiState{inb,_,_,_,_,_,_,_,_,dirty,_,+cursor}:
      +total = SC.hold_banner_lines(IR.english(board), app_of_inb(inb), cols)
      ok = RC.may_start(cursor, id, total, cols, rows, dirty, board_is_home(board), tty, pressed)
      mark_shown_check(ok, tty, total, RC.covered(cursor), board, t, id)

def confirm_hold(m: Maybe<&2, M.HoldRec>, board: IR.Board, t: TuiState, pressed: Bool) -> IO(TuiState):
  match m:
    case None{}: IO.pure(TuiState, t)
    case Some{M.HoldRec{id,_,_,_,_,_,_,_}}:
      do IO<TuiState>:
        r : Result<&1, &1, U32 & String, U32> <- N.stdout_is_tty()
        size : TY.TermSize <- TY.term_size()
        confirm_size(size, board, t, id, U32.is_eq(IS.res_u32_or(r,0),1), pressed)

def route_byte(pressed: Bool, board: IR.Board, t: TuiState, app: M.AppState, next: OS.InpOut) -> IO(TuiState):
  match pressed:
    case True{}: confirm_hold(M.first_pending_hold(SC.active_holds_of_app(app)), board, t, True{})
    case False{}: feed_byte_out(board, t, next)

def feed_byte(board: IR.Board, +t: TuiState, +b: U32) -> IO(TuiState):
  match t:
    case TuiState{inb, _, _, +inp, _, _, _, _, _, _, _, _}:
      route_byte(RC.timer_key(inp,b), board, t, app_of_inb(inb), OS.parse_byte(inp, b))

def drain_keys_res(p: Poll<&1, &1, Maybe<&1, U32>, Unit>, board: IR.Board, t: TuiState, cont: TuiState -> IO(TuiState)) -> IO(TuiState):
  match p:
    case Wait{_}: IO.pure(TuiState, t)
    case Ready{None{}}: IO.pure(TuiState, t)
    case Ready{Some{b}}:
      do IO<TuiState>:
        t2 : TuiState <- feed_byte(board, t, b)
        cont(t2)

def drain_keys(fuel: Nat, +board: IR.Board, t: TuiState, +ch: Chan(U32)) -> IO(TuiState):
  match fuel:
    case 0n: IO.pure(TuiState, t)
    case 1n+p:
      do IO<TuiState>:
        got : Poll<&1, &1, Maybe<&1, U32>, Unit> <- Chan.try_recv(U32, ch, 0)
        drain_keys_res(got, board, t, tx => drain_keys(p, board, tx, ch))

def wait_key_if(has_tty: Bool, +board: IR.Board, t: TuiState, +ch: Chan(U32)) -> IO(TuiState):
  match has_tty:
    case False{}:
      do IO<TuiState>:
        IO.sleep(50)
        return t
    case True{}:
      do IO<TuiState>:
        got : Poll<&1, &1, Maybe<&1, U32>, Unit> <- Chan.try_recv(U32, ch, 50)
        drain_keys_res(got, board, t, tx => drain_keys(64n, board, tx, ch))

def apply_size(t: TuiState, sz: TY.TermSize) -> TuiState:
  match t sz:
    case TuiState{inb, ui, sc, inp, prev, st, c, r, _, d, q, nh} TY.TSize{+c2, +r2}:
      chg = Bool.or(Bool.not(Nat.is_eq(c, c2)), Bool.not(Nat.is_eq(r, r2)))
      TuiState{inb, ui, sc, inp, prev, st, c2, r2, 0n, Bool.or(d, chg), q, nh}

def refresh_size_if(do_chk: Bool, t: TuiState) -> IO(TuiState):
  match do_chk t:
    case False{} TuiState{inb, ui, sc, inp, prev, st, c, r, tk, d, q, nh}:
      IO.pure(TuiState, TuiState{inb, ui, sc, inp, prev, st, c, r, 1n+tk, d, q, nh})
    case True{} t0:
      do IO<TuiState>:
        sz : TY.TermSize <- TY.term_size()
        return apply_size(t0, sz)

def sync_view_fin(pr: ShownCtx & SL.UiMode, +board: IR.Board, inb: IB.InboxState, +app: M.AppState, inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, +c: Nat, +r: Nat, tk: Nat, q: Bool, nh: RC.Cursor, +now: Nat, +force: Bool, +has_tty: Bool) -> IO(TuiState):
  match pr:
    case (+sc2, +requested):
      +en = IR.english(board)
      +buf = RC.buffer(en, app, requested, to_card_ctx(sc2, now), c)
      +painted = RC.paint(nh, requested, buf, c, r, has_tty, RC.gate(requested, SC.hold_banner_lines(en, app, c)))
      +ui2 = RC.mode(painted)
      do IO<TuiState>:
        +nxt_f : SL.Frame = RC.frame(en, app, ui2, buf, c, r, SC.ctx_cooling(to_card_ctx(sc2, now)))
        +diff : String = Bool.pick(String, has_tty, OS.render_diff(prev, nxt_f, force), "")
        +nxt_st : M.RexStatus = M.compute_status(app)
        st_out : String = Bool.pick(String, Bool.and(has_tty, Bool.or(force, Bool.not(OS.status_eq(st, nxt_st)))), OS.osc7501(nxt_st), "")
        IS.emit_out(diff ++ st_out)
        return TuiState{inb, ui2, sc2, inp, nxt_f, nxt_st, c, r, tk, False{}, q, RC.progress(painted)}

def sync_view_go(+board: IR.Board, t: TuiState, +force: Bool, +has_tty: Bool) -> IO(TuiState):
  match t:
    case TuiState{+inb, +ui, +sc, inp, prev, st, c, r, tk, _, q, nh}:
      +app = app_of_inb(inb)
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        pr : ShownCtx & SL.UiMode <- refresh_shown(board_dir(board), app, ui, sc, now)
        sync_view_fin(pr, board, inb, app, inp, prev, st, c, r, tk, q, nh, now, force, has_tty)

def sync_view_if(board: IR.Board, do_sync: Bool, t: TuiState, force: Bool, has_tty: Bool) -> IO(TuiState):
  match do_sync:
    case False{}: IO.pure(TuiState, t)
    case True{}: sync_view_go(board, t, force, has_tty)

def sync_view(board: IR.Board, t: TuiState, +force: Bool, has_tty: Bool) -> IO(TuiState):
  match t:
    case TuiState{inb, ui, sc, inp, prev, st, c, r, tk, +dirty, q, nh}:
      sync_view_if(board, Bool.or(force, dirty), TuiState{inb, ui, sc, inp, prev, st, c, r, tk, dirty, q, nh}, force, has_tty)

def inb_with_snap(inb: IB.InboxState, cs2: S.Snapshot) -> IB.InboxState:
  match inb:
    case IB.InbState{_, tr1, tr2}: IB.InbState{cs2, tr1, tr2}

def inb_snap(inb: IB.InboxState) -> S.Snapshot:
  match inb:
    case IB.InbState{cs, _, _}: cs

def sync_signers_home(home: Bool, +board: IR.Board, keys: String, +inb: IB.InboxState, now: Nat) -> IO(IB.InboxState):
  match home:
    case False{}: IO.pure(IB.InboxState, inb)
    case True{}:
      do IO<IB.InboxState>:
        cs2 : S.Snapshot <- IR.sync_signers_policy(board_dir(board), keys, inb_snap(inb), now)
        return inb_with_snap(inb, cs2)

def hold_live_q(mq: Maybe<&2, M.QRec>, app: M.AppState, mandate_ok: Bool, lsha: String, lok: Bool, qid: Nat, seal: Nat, req_rev: Nat, req_ctx: String) -> Bool:
  match mq:
    case Some{M.QRec{+lqid, _, lseal, _, +ljk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}}:
      lrev = D.revision(app, ljk)
      Bool.and(mandate_ok, Bool.and(lok, M.match_view_str(qid, lqid, lqid, seal, lseal, req_rev, lrev, req_ctx, lsha)))
    case _: False{}

def hold_live_valid(+app: M.AppState, +op: String, live_ci: IB.CtxInfo, +qid: Nat, +seal: Nat, +req_rev: Nat, req_ctx: String, now: Nat) -> Bool:
  match app live_ci:
    case M.AppState{+core, M.CMeta{la, +sl_cur, rseq, cseq, _, _}, _, _, qs, _, _, _} IB.CtxInfo{lsha, _, _, lok}:
      Bool.pick(Bool, String.eq(op, "renew"), Nat.is_eq(req_rev, rseq),
        Bool.pick(Bool, String.eq(op, "resume"), Bool.and(M.core_stopped(core), Bool.and(Nat.is_lt(0n, sl_cur), Nat.is_eq(seal, sl_cur))),
          Bool.pick(Bool, String.eq(op, "reset-clock"), Nat.is_eq(req_rev, cseq),
            hold_live_q(M.q_find(qs, qid), app,
              Bool.and(Bool.not(M.core_stopped(core)), Nat.is_lt(Nat.max(la, now), M.core_sunset(core))),
              lsha, lok, qid, seal, req_rev, req_ctx))))

def commit_due_hold(valid: Bool, +board: IR.Board, inb: IB.InboxState, +hid: String, +now: Nat) -> IO(IB.InboxState):
  match valid:
    case True{}:
      do IO<IB.InboxState>:
        eid : String <- IS.writer_id()
        IR.accept_action(R.AppendLedger{}, board, inb, C.EvHoldCommit{now, eid, hid})
    case False{}:
      do IO<IB.InboxState>:
        eid : String <- IS.writer_id()
        IR.accept_action(R.AppendLedger{}, board, inb, C.EvHoldCancel{now, eid, hid, "changed_during_hold"})

def check_due_elapsed(due: Bool, +board: IR.Board, +inb: IB.InboxState, hid: String, +op: String, +qid: Nat, seal: Nat, req_rev: Nat, req_ctx: String, +now: Nat) -> IO(IB.InboxState):
  match due:
    case False{}: IO.pure(IB.InboxState, inb)
    case True{}:
      +app = app_of_inb(inb)
      jk = job_key_of_q(app, qid, "")
      do IO<IB.InboxState>:
        live_ci : IB.CtxInfo <- IB.read_context_info(board_dir(board), jk)
        commit_due_hold(hold_live_valid(app, op, live_ci, qid, seal, req_rev, req_ctx, now), board, inb, hid, now)

def check_due_shown(mh: Maybe<&2, M.HoldRec>, +board: IR.Board, +inb: IB.InboxState, +now: Nat, waiting: Bool) -> IO(IB.InboxState):
  match mh:
    case None{}: IO.pure(IB.InboxState, inb)
    case Some{M.HoldRec{hid, op, qid, seal, req_rev, req_ctx, _, Hold.HShown{shown_at, +delay}}}:
      check_due_elapsed(Hold.due_on_tick(waiting, shown_at, delay, now),
        board, inb, hid, op, qid, seal, req_rev, req_ctx, now)
    case Some{_}: IO.pure(IB.InboxState, inb)

def reset_ui_scroll_top(ui: SL.UiMode) -> SL.UiMode:
  match ui:
    case SL.ModeList{sel, _, d}: SL.ModeList{sel, 0n, d}
    case SL.ModeCard{k, _, n}: SL.ModeCard{k, 0n, n}

def tick_shown_app(app: M.AppState, +board: IR.Board, +inb: IB.InboxState, ui: SL.UiMode, sc: ShownCtx, inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, c: Nat, r: Nat, tk: Nat, d: Bool, q: Bool, nh: RC.Cursor, now: Nat) -> IO(TuiState):
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      do IO<TuiState>:
        +inb2 : IB.InboxState <- check_due_shown(M.first_shown_hold(M.policy_holds(pol)), board, inb, now, False{})
        chg : Bool = Bool.not(Nat.is_eq(inb_revision(inb), inb_revision(inb2)))
        return TuiState{inb2, ui, sc, inp, prev, st, c, r, tk, Bool.or(d, chg), q, nh}

def notify_hold_once(already: Bool, +hid: String, op: String, qid: Nat, txt: String, t: TuiState) -> IO(TuiState):
  match already t:
    case True{} t0: IO.pure(TuiState, t0)
    case False{} TuiState{inb, ui, sc, inp, prev, st, c, r, tk, d, q, _}:
      do IO<TuiState>:
        Result<&1, &1, U32 & String, U32> <- N.notify_user("rex-kanban: " ++ SC.hold_op_title(True{}, op, qid), "Review the full text in the terminal.")
        return TuiState{inb, reset_ui_scroll_top(ui), sc, inp, prev, st, c, r, tk, True{}, q, RC.start(hid)}

def sync_hold_view(force_tty: Bool, board: IR.Board, t_n: TuiState, has_tty: Bool) -> IO(TuiState):
  match force_tty:
    case True{}: sync_view_go(board, t_n, True{}, has_tty)
    case False{}: sync_view(board, t_n, False{}, has_tty)

def tick_pending_hold(mh: Maybe<&2, M.HoldRec>, +board: IR.Board, t: TuiState, +has_tty: Bool, +now: Nat) -> IO(TuiState):
  match mh t:
    case None{} TuiState{+inb, ui, sc, inp, prev, st, c, r, tk, d, q, nh}:
      tick_shown_app(app_of_inb(inb), board, inb, ui, sc, inp, prev, st, c, r, tk, d, q, nh, now)
    case Some{M.HoldRec{+hid, op, +qid, _, _, _, txt, _}} TuiState{+inb, ui, sc, inp, prev, st, c, r, tk, d, q, +nh}:
      +already = String.eq(RC.notified(nh), hid)
      do IO<TuiState>:
        +next : IB.InboxState <- check_due_shown(M.first_shown_hold(SC.active_holds_of_app(app_of_inb(inb))), board, inb, now, True{})
        changed : Bool = Bool.not(Nat.is_eq(inb_revision(inb), inb_revision(next)))
        t_n : TuiState <- notify_hold_once(already, hid, op, qid, txt, TuiState{next, ui, sc, inp, prev, st, c, r, tk, Bool.or(d,changed), q, nh})
        sync_hold_view(Bool.and(has_tty, Bool.not(already)), board, t_n, has_tty)

def tick_holds_app(app: M.AppState, board: IR.Board, t: TuiState, has_tty: Bool, now: Nat) -> IO(TuiState):
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      tick_pending_hold(M.first_pending_hold(M.policy_holds(pol)), board, t, has_tty, now)

def tick_holds_home(home: Bool, +board: IR.Board, t: TuiState, has_tty: Bool, now: Nat) -> IO(TuiState):
  match home t:
    case False{} t0: IO.pure(TuiState, t0)
    case True{} TuiState{+inb, ui, sc, inp, prev, st, c, r, tk, d, q, nh}:
      tick_holds_app(app_of_inb(inb), board, TuiState{inb, ui, sc, inp, prev, st, c, r, tk, d, q, nh}, has_tty, now)

def clock_guard(cancel: Bool, dir: String, +inb: IB.InboxState, now: Nat) -> IO(IB.InboxState):
  match cancel:
    case False{}: IO.pure(IB.InboxState, inb)
    case True{}:
      do IO<IB.InboxState>:
        cs : S.Snapshot <- IR.cancel_holds_list(SC.active_holds_of_app(app_of_inb(inb)), dir, inb_snap(inb), now, "clock_or_sleep_gap")
        return inb_with_snap(inb, cs)

def loop_step(t: TuiState, +board: IR.Board, +keys: String, +has_tty: Bool, prev_wall: Nat, +prev_tick: Nat, cont: TuiState -> Nat -> Nat -> IO(Unit)) -> IO(Unit):
  match t:
    case TuiState{_, _, _, _, _, _, _, _, _, _, True{}, _}: IO.pure(Unit, Unit{})
    case TuiState{+inb, +ui, +sc, inp, prev, st, +c, +r, +tk, d, False{}, nh}:
      do IO<Unit>:
        stamp : Nat <- IS.wall_now_ms()
        inb1 : IB.InboxState <- sync_signers_home(board_is_home(board), board, keys, inb, stamp)
        polled : IB.InboxState <- IR.file_tick(IR.target(board, R.PollFiles{}), board, keys, inb1)
        +now : Nat <- IS.wall_now_ms()
        +tick : Nat <- IO.now()
        gap : Bool = Target.interrupted(prev_wall, prev_tick, now, tick)
        +inb2 : IB.InboxState <- clock_guard(Bool.and(board_is_home(board), gap), board_dir(board), polled, now)
        +changed : Bool = Bool.not(Nat.is_eq(inb_revision(inb), inb_revision(inb2)))
        +cooling_tick : Bool = cooling_paint(sc, now)
        +d2 : Bool = Bool.or(d, Bool.or(changed, cooling_tick))
        current : SL.UiMode = AC.preserve_selection(changed, ui, app_of_inb(inb), app_of_inb(inb2), c, r)
        snapshot : ShownCtx = changed_list(changed, ui, sc, now)
        t2 : TuiState <- refresh_size_if(Bool.and(has_tty, Bool.or(d2, Nat.is_le(3n, tk))), TuiState{inb2, current, snapshot, inp, prev, st, c, r, tk, d2, False{}, nh})
        t3 : TuiState <- tick_holds_home(board_is_home(board), board, t2, has_tty, now)
        t4 : TuiState <- sync_view(board, t3, False{}, has_tty)
        cont(t4, now, tick)

def tui_loop(fuel: Nat, +board: IR.Board, +keys: String, t: TuiState, +ch: Chan(U32), +has_tty: Bool, wall: Nat, tick: Nat) -> IO(Unit):
  match fuel:
    case 0n: IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        t1 : TuiState <- wait_key_if(has_tty, board, t, ch)
        loop_step(t1, board, keys, has_tty, wall, tick, tx => w => m => tui_loop(p, board, keys, tx, ch, has_tty, w, m))

def drop_last3_rev(s: String) -> String:
  match s:
    case SCon{_, SCon{_, SCon{_, t}}}: String.reverse(t)
    case _: "0"

def ms_to_sec(ms: Nat) -> Nat:
  IS.parse_nat_or(drop_last3_rev(String.reverse(E.show_nat(ms))), 0n)

def ld_to_cs(ld: IU.LoadRes) -> S.Snapshot:
  match ld:
    case IU.LoadRes{acc, part, _}: S.Snap{acc, part}

def cs_needs_init(cs: S.Snapshot) -> Bool:
  match cs:
    case S.Snap{F.FoldAcc{_, _, M.AppState{core, _, _, _, _, _, _, _}, _}, _}:
      Nat.is_eq(O.core_next(core), 1n)

def mk_init_tui(inb: IB.InboxState, sz: TY.TermSize) -> TuiState:
  match sz:
    case TY.TSize{c0, r0}:
      TuiState{inb, SL.ModeList{0n, 0n, False{}}, empty_shown(), OS.IsNorm{}, SL.Frame{Nil{}, Nil{}, 0n, 0n}, M.StIdle{}, c0, r0, 0n, True{}, False{}, RC.start("")}

def serve(+dir: String, role: R.Role, +keys: String, argv: +List<String>, pid: String) -> IO(Unit):
  do IO<Unit>:
    +en : Bool <- Locale.read()
    +b : IR.Board = IR.Board{dir, role, en}
    +now : Nat <- IS.wall_now_ms()
    cwd : String <- IS.my_cwd()
    tok : String <- IS.get_env_or("OSC7577_TOKEN", "")
    +ld : IU.LoadRes <- IU.load_ledger(dir, False{})
    inb0 : IB.InboxState <- IR.boot(IR.target(b, R.Start{cs_needs_init(ld_to_cs(ld))}), b, keys, ld, now)
    +ch : Chan(U32) <- Chan.new(U32, 256)
    +has_tty : Bool <- TY.spawn_tty_reader(ch)
    saved : String <- TY.enter_tty_if(has_tty)
    IS.emit_out(Bool.pick(String, has_tty, OS.osc7577(pid, ms_to_sec(now), argv, cwd, tok), ""))
    sz : TY.TermSize <- TY.initial_size(has_tty)
    t1 : TuiState <- sync_view(b, mk_init_tui(inb0, sz), True{}, has_tty)
    wall : Nat <- IS.wall_now_ms()
    tick : Nat <- IO.now()
    tui_loop(1000000000n, b, keys, t1, ch, has_tty, wall, tick)
    TY.leave_tty_if(has_tty, saved)
