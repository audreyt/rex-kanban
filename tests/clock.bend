# SPDX-License-Identifier: CC0-1.0
import Base
import ../src/codec.bend as C
import ../src/fold.bend as F
import ../src/model.bend as M
import ../src/io_inbox.bend as IB
import ../src/io_tui.bend as IT
import ../src/io_sys.bend as IS
import ../src/hold_target.bend as Target
import ../src/snapshot.bend as S
import ../rules/hold/kernel.bend as Hold

def check(st: Hold.HoldState) -> IO(Unit):
  match st:
    case Hold.HWithdrawn{}: IO.print("PASS cancelled")
    case _: IO.die(Unit, 1, "hold survived clock discontinuity")

def verify(app: M.AppState, id: String) -> IO(Unit):
  match app:
    case M.AppState{_, M.CMeta{_, _, _, _, _, pol}, _, _, _, _, _, _}:
      check(Target.state_of(M.hold_find(M.policy_holds(pol), id)))

def sample(+id: String, +ts: Nat) -> IO(IB.InboxState):
  do IO<IB.InboxState>:
    started : S.Snapshot <- IB.commit_event(".", S.Snap{F.empty_fold(), False{}},
      C.EvHoldStart{ts, id, "answer", 1n, 1n, 1n, "none", 5000n, "sample"})
    drawn : S.Snapshot <- IB.commit_event(".", started, C.EvHoldShown{ts, id ++ "shown", id, True{}, 2n, 2n})
    return IB.InbState{drawn, IB.empty_track(), IB.empty_track()}

def exercise(+id: String, inb: IB.InboxState, wall: Nat, tick: Nat, +now: Nat, current: Nat) -> IO(Unit):
  do IO<Unit>:
    after : IB.InboxState <- IT.clock_guard(Target.interrupted(wall, tick, now, current), ".", inb, now)
    verify(IT.app_of_inb(after), id)

def main() -> IO(Unit):
  do IO<Unit>:
    back : IB.InboxState <- sample("back", 100n)
    exercise("back", back, 100n, 10n, 80n, 20n)
    forward : IB.InboxState <- sample("forward", 100n)
    exercise("forward", forward, 100n, 10n, 6000n, 20n)
    +wall : Nat <- IS.wall_now_ms()
    paused : IB.InboxState <- sample("pause", wall)
    tick : Nat <- IO.now()
    IO.sleep(2100)
    now : Nat <- IS.wall_now_ms()
    current : Nat <- IO.now()
    exercise("pause", paused, wall, tick, now, current)
