# SPDX-License-Identifier: CC0-1.0
import Base
import ../rules/channel/kernel.bend as Ch
import ../rules/review/kernel.bend as Review
import ./codec.bend as C
import ./delivery.bend as D
import ./escape.bend as E
import ./fold.bend as F
import ./model.bend as M
import ./io_inbox.bend as IB
import ./io_cli_auth.bend as IA
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./native.bend as N
import ./role.bend as R
import ./snapshot.bend as S

type Board is Data:
  Board{dir: String, role: R.Role, en: Bool}

def english(b: Board) -> Bool:
  match b:
    case Board{_, _, en}: en

def target(b: Board, event: R.Input) -> R.Effect:
  match b:
    case Board{_, role, _}: R.effect(role, event)

def accept_action(dest: R.Effect, b: Board, +inb: IB.InboxState, ev: C.LedgerEvent) -> IO(IB.InboxState):
  match dest b inb:
    case R.AppendLedger{} Board{dir, _, _} IB.InbState{cs, tr1, tr2}:
      do IO<IB.InboxState>:
        cs2 : S.Snapshot <- IB.commit_event(dir, cs, ev)
        return IB.InbState{cs2, tr1, tr2}
    case R.AppendInbox{} Board{dir, _, _} IB.InbState{S.Snap{acc, _}, _, _}:
      do IO<IB.InboxState>:
        IA.send_owner_inbox(dir, D.relay(F.fold_app(acc), ev))
        return inb
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid action target")

def from_ledger(ld: IU.LoadRes) -> IB.InboxState:
  match ld:
    case IU.LoadRes{acc, part, size}: IB.InbState{S.Snap{acc, part}, IB.ITrack{"", size, "", "", False{}}, IB.empty_track()}

# Cache the observed byte position even for a rejected snapshot; file size is
# a polling hint, never the ordering key of the view.
def observed(inb: IB.InboxState, ld: IU.LoadRes) -> IB.InboxState:
  match inb ld:
    case IB.InbState{current, _, tr2} IU.LoadRes{acc, part, end}:
      IB.InbState{S.select(current, S.Snap{acc, part}), IB.ITrack{"", end, "", "", False{}}, tr2}

def reload_if(same: Bool, dir: String, inb: IB.InboxState) -> IO(IB.InboxState):
  match same:
    case True{}: IO.pure(IB.InboxState, inb)
    case False{}:
      do IO<IB.InboxState>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        return observed(inb, ld)

def file_tick(dest: R.Effect, b: Board, keys: String, +inb: IB.InboxState) -> IO(IB.InboxState):
  match dest b inb:
    case R.ReadLedger{} Board{+dir, _, _} IB.InbState{cs, IB.ITrack{di, +old, mt, sha, tp}, tr2}:
      do IO<IB.InboxState>:
        size : Nat <- IO.try(Nat, N.size_or_missing(dir ++ "/ledger"))
        reload_if(Nat.is_eq(size, old), dir, IB.InbState{cs, IB.ITrack{di, old, mt, sha, tp}, tr2})
    case R.DrainInbox{} Board{dir, _, _} i: IB.drain_inbox(dir, keys, i)
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid poll target")

def ensure_board_id_if(empty: Bool, dir: String, cs: S.Snapshot, now: Nat) -> IO(S.Snapshot):
  match empty:
    case False{}: IO.pure(S.Snapshot, cs)
    case True{}:
      do IO<S.Snapshot>:
        bid : String <- IS.make_board_id()
        eid : String <- IS.writer_id()
        IB.commit_event(dir, cs, C.EvBoardId{now, eid, bid})

def ensure_board_id(dir: String, +cs: S.Snapshot, now: Nat) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc, _}:
      ensure_board_id_if(String.is_empty(IB.board_id_of_app(F.fold_app(acc))), dir, cs, now)

def cancel_holds_list(hs: +List<M.HoldRec>, +dir: String, cs: S.Snapshot, +now: Nat, +reason: String) -> IO(S.Snapshot):
  match hs:
    case Nil{}: IO.pure(S.Snapshot, cs)
    case Con{M.HoldRec{+hid, _, _, _, _, _, _, _}, rest}:
      do IO<S.Snapshot>:
        eid : String <- IS.writer_id()
        cs2 : S.Snapshot <- IB.commit_event(dir, cs, C.EvHoldCancel{now, eid, hid, reason})
        cancel_holds_list(rest, dir, cs2, now, reason)

def cancel_active_holds_app(dir: String, cs: S.Snapshot, app: M.AppState, now: Nat) -> IO(S.Snapshot):
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      cancel_holds_list(M.active_holds_of(M.policy_holds(pol)), dir, cs, now, "writer_restarted")

def cancel_active_holds_boot(dir: String, +cs: S.Snapshot, now: Nat) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc, _}:
      cancel_active_holds_app(dir, cs, F.fold_app(acc), now)

def signer_list(app: M.AppState) -> String:
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}: M.policy_signers(pol)

def sync_signers_policy_if(raise: Bool, dir: String, cs: S.Snapshot, +now: Nat, ids: String) -> IO(S.Snapshot):
  match raise:
    case False{}: IO.pure(S.Snapshot, cs)
    case True{}:
      do IO<S.Snapshot>:
        eid : String <- IS.writer_id()
        IB.commit_event(dir, cs, C.EvPolicy{now, eid, "signers", ids, "protected"})

def sync_signers_policy(+dir: String, keys: String, +cs: S.Snapshot, now: Nat) -> IO(S.Snapshot):
  match cs:
    case S.Snap{acc, _}:
      +old = signer_list(F.fold_app(acc))
      do IO<S.Snapshot>:
        +ids : String <- IO.try(String, N.signer_rows(keys))
        sync_signers_policy_if(Review.sync_signers(old, ids), dir, cs, now, ids)

def boot(dest: R.Effect, +b: Board, +keys: String, ld: IU.LoadRes, +now: Nat) -> IO(IB.InboxState):
  match dest b ld:
    case R.ReadLedger{} _ l: IO.pure(IB.InboxState, from_ledger(l))
    case R.Nothing{} Board{+dir, _, _} IU.LoadRes{acc, part, _}:
      do IO<IB.InboxState>:
        Result<&1, &1, U32 & String, U32> <- N.cleanup_sigverify(dir)
        cs1 : S.Snapshot <- ensure_board_id(dir, S.Snap{acc, part}, now)
        cs2 : S.Snapshot <- cancel_active_holds_boot(dir, cs1, now)
        cs3 : S.Snapshot <- sync_signers_policy(dir, keys, cs2, now)
        IB.drain_inbox_boot(dir, keys, IB.InbState{cs3, IB.empty_track(), IB.empty_track()})
    case R.AppendLedger{} Board{+dir, _, _} IU.LoadRes{acc, part, _}:
      do IO<IB.InboxState>:
        Result<&1, &1, U32 & String, U32> <- N.cleanup_sigverify(dir)
        eid : String <- IS.writer_id()
        cs1 : S.Snapshot <- IB.commit_event(dir, S.Snap{acc, part},
          C.EvSetup{now, eid, Nat.add(now, Nat.mul(7n, 86400000n))})
        cs2 : S.Snapshot <- ensure_board_id(dir, cs1, now)
        cs3 : S.Snapshot <- sync_signers_policy(dir, keys, cs2, now)
        IB.drain_inbox_boot(dir, keys, IB.InbState{cs3, IB.empty_track(), IB.empty_track()})
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid startup target")
