# SPDX-License-Identifier: CC0-1.0
import Base
import ./codec.bend as C
import ./delivery.bend as D
import ./fold.bend as F
import ./io_inbox.bend as IB
import ./io_cli_auth.bend as IA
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
    case R.AppendLedger{} Board{dir, _, _} IB.InbState{cs, dn, lsz}:
      do IO<IB.InboxState>:
        cs2 : S.Snapshot <- IB.commit_event(dir, cs, ev)
        return IB.InbState{cs2, dn, lsz}
    case R.AppendInbox{} Board{dir, _, _} IB.InbState{S.Snap{acc, _}, _, _}:
      do IO<IB.InboxState>:
        IA.send_inbox(dir, D.relay(F.fold_app(acc), ev))
        return inb
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid action target")

def from_ledger(ld: IU.LoadRes) -> IB.InboxState:
  match ld:
    case IU.LoadRes{acc, part, size}: IB.InbState{S.Snap{acc, part}, 0n, size}

# Cache the observed byte position even for a rejected snapshot; file size is
# a polling hint, never the ordering key of the view.
def observed(inb: IB.InboxState, ld: IU.LoadRes) -> IB.InboxState:
  match inb ld:
    case IB.InbState{current, done, _} IU.LoadRes{acc, part, end}:
      IB.InbState{S.select(current, S.Snap{acc, part}), done, end}

def reload_if(same: Bool, dir: String, inb: IB.InboxState) -> IO(IB.InboxState):
  match same:
    case True{}: IO.pure(IB.InboxState, inb)
    case False{}:
      do IO<IB.InboxState>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        return observed(inb, ld)

def file_tick(dest: R.Effect, b: Board, keys: String, +inb: IB.InboxState) -> IO(IB.InboxState):
  match dest b inb:
    case R.ReadLedger{} Board{+dir, _, _} IB.InbState{cs, done, +old}:
      do IO<IB.InboxState>:
        size : Nat <- IO.try(Nat, N.size_or_missing(dir ++ "/ledger"))
        reload_if(Nat.is_eq(size, old), dir, IB.InbState{cs, done, old})
    case R.DrainInbox{} Board{dir, _, _} i: IB.drain_inbox(dir, keys, i)
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid poll target")

def boot(dest: R.Effect, +b: Board, keys: String, ld: IU.LoadRes, +now: Nat) -> IO(IB.InboxState):
  match dest b ld:
    case R.ReadLedger{} _ l: IO.pure(IB.InboxState, from_ledger(l))
    case R.Nothing{} Board{dir, _, _} IU.LoadRes{acc, part, _}:
      IB.drain_inbox(dir, keys, IB.InbState{S.Snap{acc, part}, 0n, 0n})
    case R.AppendLedger{} Board{+dir, _, _} IU.LoadRes{acc, part, _}:
      do IO<IB.InboxState>:
        cs : S.Snapshot <- IB.commit_event(dir, S.Snap{acc, part},
          C.EvSetup{now, "init", Nat.add(now, Nat.mul(7n, 86400000n))})
        IB.drain_inbox(dir, keys, IB.InbState{cs, 0n, 0n})
    case _ _ _: IO.die(IB.InboxState, 1, "kanban: invalid startup target")
