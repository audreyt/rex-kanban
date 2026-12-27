# SPDX-License-Identifier: CC0-1.0
import Base
import ./locale.bend as Locale
import ./escape.bend as E
import ./codec.bend as C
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
import ./role.bend as R
import ./snapshot.bend as S

# Thin TUI event loop: delegates all rendering, hit-testing, and decisions to pure modules.

type TuiState is Data:
  TuiState{inb: IB.InboxState, ui: SL.UiMode, inp: OS.InpState, prev: SL.Frame, st: M.RexStatus, cols: Nat, rows: Nat, tick: Nat, dirty: Bool, quit: Bool}

def app_of_inb(inb: IB.InboxState) -> M.AppState:
  match inb:
    case IB.InbState{S.Snap{acc, _}, _, _}: F.fold_app(acc)

def inb_revision(inb: IB.InboxState) -> Nat:
  match inb:
    case IB.InbState{snap, _, _}: S.revision(snap)

def frame_hits(f: SL.Frame) -> +List<SL.HitRow>:
  match f:
    case SL.Frame{_, hs, _, _}: hs

def receipt(b: IR.Board, app: M.AppState, eid: String) -> Maybe<&2, String>:
  match b app:
    case IR.Board{_, R.Home{}, _} M.AppState{_, _, _, _, _, seen, _, _}: IC.map_get_str(seen, eid)
    case IR.Board{_, R.Follow{}, _} _: None{}

def reply(+board: IR.Board, +app: M.AppState, now: Nat, +eid: String, ui: SL.UiMode) -> SL.UiMode:
  SC.answer_notice(IR.english(board),ui,receipt(board,app,eid),now,app)

def apply_action(+board: IR.Board, t: TuiState, act: AC.UiAction) -> IO(TuiState):
  match t act:
    case TuiState{inb, _, inp, prev, st, c, r, tk, _, q} AC.ActNone{ui2}:
      IO.pure(TuiState, TuiState{inb, ui2, inp, prev, st, c, r, tk, True{}, q})
    case TuiState{inb, ui, inp, prev, st, c, r, tk, d, _} AC.ActQuit{}:
      IO.pure(TuiState, TuiState{inb, ui, inp, prev, st, c, r, tk, d, True{}})
    case TuiState{inb, _, inp, prev, st, c, r, tk, _, q} AC.ActSeen{+ui2, +jk}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- IS.make_eid(now)
        inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActSeen{ui2, jk}}), board, inb, C.EvSeen{now, eid, jk})
        return TuiState{inb2, ui2, inp, prev, st, c, r, tk, True{}, q}
    case TuiState{inb, _, inp, prev, st, c, r, tk, _, q} AC.ActApprove{+ui2, +qid, +seal}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- IS.make_eid(now)
        +inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActApprove{ui2, qid, seal}}), board, inb, C.EvAnswer{now, eid, qid, seal, "yes", False{}})
        return TuiState{inb2, reply(board,app_of_inb(inb2),now,eid,ui2), inp, prev, st, c, r, tk, True{}, q}
    case TuiState{inb, _, inp, prev, st, c, r, tk, _, q} AC.ActDecline{+ui2, +qid, +seal}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- IS.make_eid(now)
        +inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActDecline{ui2, qid, seal}}), board, inb, C.EvAnswer{now, eid, qid, seal, "no", False{}})
        return TuiState{inb2, reply(board,app_of_inb(inb2),now,eid,ui2), inp, prev, st, c, r, tk, True{}, q}
    case TuiState{inb, _, inp, prev, st, c, r, tk, _, q} AC.ActDismiss{+ui2, +qid}:
      do IO<TuiState>:
        +now : Nat <- IS.wall_now_ms()
        eid : String <- IS.make_eid(now)
        inb2 : IB.InboxState <- IR.accept_action(IR.target(board, R.KeyAction{AC.ActDismiss{ui2, qid}}), board, inb, C.EvDismiss{now, eid, qid})
        return TuiState{inb2, ui2, inp, prev, st, c, r, tk, True{}, q}

def feed_byte_out(+board: IR.Board, t: TuiState, o: OS.InpOut) -> IO(TuiState):
  match t o:
    case TuiState{+inb, +ui, _, +prev, st, +c, +r, tk, d, q} OS.InpOut{inp2, ev}:
      act = AC.handle_in(IR.english(board), ev, app_of_inb(inb), ui, frame_hits(prev), c, r)
      apply_action(board, TuiState{inb, ui, inp2, prev, st, c, r, tk, d, q}, act)

def feed_byte(board: IR.Board, t: TuiState, b: U32) -> IO(TuiState):
  match t:
    case TuiState{inb, ui, +inp, prev, st, c, r, tk, d, q}:
      feed_byte_out(board, TuiState{inb, ui, inp, prev, st, c, r, tk, d, q}, OS.parse_byte(inp, b))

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
    case TuiState{inb, ui, inp, prev, st, c, r, _, d, q} TY.TSize{+c2, +r2}:
      chg = Bool.or(Bool.not(Nat.is_eq(c, c2)), Bool.not(Nat.is_eq(r, r2)))
      TuiState{inb, ui, inp, prev, st, c2, r2, 0n, Bool.or(d, chg), q}

def refresh_size_if(do_chk: Bool, t: TuiState) -> IO(TuiState):
  match do_chk t:
    case False{} TuiState{inb, ui, inp, prev, st, c, r, tk, d, q}:
      IO.pure(TuiState, TuiState{inb, ui, inp, prev, st, c, r, 1n+tk, d, q})
    case True{} t0:
      do IO<TuiState>:
        sz : TY.TermSize <- TY.term_size()
        return apply_size(t0, sz)

def sync_view_go(en: Bool, t: TuiState, +force: Bool, has_tty: Bool) -> IO(TuiState):
  match t:
    case TuiState{+inb, +ui, inp, +prev, +st, +c, +r, tk, _, q}:
      +app = app_of_inb(inb)
      +nxt_f = SC.render_in(en, app, ui, c, r)
      +diff = Bool.pick(String, has_tty, OS.render_diff(prev, nxt_f, force), "")
      +nxt_st = M.compute_status(app)
      st_out = Bool.pick(String, Bool.or(force, Bool.not(OS.status_eq(st, nxt_st))), OS.osc7501(nxt_st), "")
      do IO<TuiState>:
        IS.emit_out(diff ++ st_out)
        return TuiState{inb, ui, inp, nxt_f, nxt_st, c, r, tk, False{}, q}

def sync_view_if(en: Bool, do_sync: Bool, t: TuiState, force: Bool, has_tty: Bool) -> IO(TuiState):
  match do_sync:
    case False{}: IO.pure(TuiState, t)
    case True{}: sync_view_go(en, t, force, has_tty)

def sync_view(en: Bool, t: TuiState, +force: Bool, has_tty: Bool) -> IO(TuiState):
  match t:
    case TuiState{inb, ui, inp, prev, st, c, r, tk, +dirty, q}:
      sync_view_if(en, Bool.or(force, dirty), TuiState{inb, ui, inp, prev, st, c, r, tk, dirty, q}, force, has_tty)

def loop_step(t: TuiState, +board: IR.Board, keys: String, +has_tty: Bool, cont: TuiState -> IO(Unit)) -> IO(Unit):
  match t:
    case TuiState{_, _, _, _, _, _, _, _, _, True{}}: IO.pure(Unit, Unit{})
    case TuiState{+inb, +ui, inp, prev, st, c, r, +tk, d, False{}}:
      do IO<Unit>:
        +inb2 : IB.InboxState <- IR.file_tick(IR.target(board, R.PollFiles{}), board, keys, inb)
        +changed : Bool = Bool.not(Nat.is_eq(inb_revision(inb), inb_revision(inb2)))
        +d2 : Bool = Bool.or(d, changed)
        current : SL.UiMode = Bool.pick(SL.UiMode, changed, SC.clear_notice(ui), ui)
        t2 : TuiState <- refresh_size_if(Bool.and(has_tty, Bool.or(d2, Nat.is_le(3n, tk))),
          TuiState{inb2, current, inp, prev, st, c, r, tk, d2, False{}})
        t3 : TuiState <- sync_view(IR.english(board), t2, False{}, has_tty)
        cont(t3)

def tui_loop(fuel: Nat, +board: IR.Board, +keys: String, t: TuiState, +ch: Chan(U32), +has_tty: Bool) -> IO(Unit):
  match fuel:
    case 0n: IO.pure(Unit, Unit{})
    case 1n+p:
      do IO<Unit>:
        t1 : TuiState <- wait_key_if(has_tty, board, t, ch)
        loop_step(t1, board, keys, has_tty, tx => tui_loop(p, board, keys, tx, ch, has_tty))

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
      TuiState{inb, SL.ModeList{0n, 0n, False{}}, OS.IsNorm{}, SL.Frame{Nil{}, Nil{}, 0n, 0n}, M.StIdle{}, c0, r0, 0n, True{}, False{}}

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
    IS.emit_out(OS.osc7577(pid, ms_to_sec(now), argv, cwd, tok))
    sz : TY.TermSize <- TY.initial_size(has_tty)
    t1 : TuiState <- sync_view(en, mk_init_tui(inb0, sz), True{}, has_tty)
    tui_loop(1000000000n, b, keys, t1, ch, has_tty)
    TY.leave_tty_if(has_tty, saved)
