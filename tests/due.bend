# SPDX-License-Identifier: CC0-1.0
import Base
import ../src/codec.bend as C
import ../src/fold.bend as F
import ../src/model.bend as M
import ../src/io_inbox.bend as IB
import ../src/io_tui.bend as IT
import ../src/io_role.bend as IR
import ../src/io_tty.bend as TY
import ../src/role.bend as R
import ../src/snapshot.bend as S
import ../src/hold_target.bend as Target
import ../rules/hold/kernel.bend as H

def checked(ok: Bool, message: String) -> IO(Unit):
  match ok:
    case True{}: IO.print(message)
    case False{}: IO.die(Unit,1,"wrong hold timing")

def verify_state(first: H.HoldState, second: H.HoldState, sequence: Nat, due: Bool) -> IO(Unit):
  match first second sequence due:
    case H.HShown{20n,d} H.HPending{30n,p} 0n False{}:
      checked(Bool.and(Nat.is_eq(d,5000n),Nat.is_eq(p,5000n)), "PASS not early")
    case H.HEffective{20n,d,at} H.HPending{30n,p} 1n True{}:
      checked(Bool.and(Nat.is_eq(at,5020n),Bool.and(Nat.is_eq(d,5000n),Nat.is_eq(p,5000n))), "PASS due while another waits")
    case _ _ _ _: IO.die(Unit,1,"wrong hold or renewal state")

def verify(app: M.AppState, due: Bool) -> IO(Unit):
  match app:
    case M.AppState{_, M.CMeta{_,_,seq,_,_,pol},_,_,_,_,_,_}:
      +hs = M.policy_holds(pol)
      verify_state(Target.state_of(M.hold_find(hs,"first")),Target.state_of(M.hold_find(hs,"second")),seq,due)

def check(t: IT.TuiState, due: Bool) -> IO(Unit):
  match t:
    case IT.TuiState{inb,_,_,_,_,_,_,_,_,_,_,_}: verify(IT.app_of_inb(inb), due)

def main() -> IO(Unit):
  do IO<Unit>:
    +board : IR.Board = IR.Board{".", R.Home{}, True{}}
    a : S.Snapshot <- IB.commit_event(".", S.Snap{F.empty_fold(),False{}},
      C.EvHoldStart{10n,"first","renew",90000n,0n,0n,"none",5000n,"A"})
    b : S.Snapshot <- IB.commit_event(".", a, C.EvHoldShown{20n,"shown","first",True{},1n,1n})
    c : S.Snapshot <- IB.commit_event(".", b, C.EvHoldStart{30n,"second","answer",9n,1n,1n,"none",5000n,"B"})
    inb : IB.InboxState = IB.InbState{c,IB.empty_track(),IB.empty_track()}
    t : IT.TuiState = IT.mk_init_tui(inb,TY.TSize{80n,24n})
    +early : IT.TuiState <- IT.tick_holds_home(True{},board,t,False{},5019n)
    check(early,False{})
    due : IT.TuiState <- IT.tick_holds_home(True{},board,early,False{},5020n)
    check(due,True{})
