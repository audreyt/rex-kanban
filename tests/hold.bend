# SPDX-License-Identifier: CC0-1.0
import Base
import ../src/io_tui.bend as IT
import ../src/io_tty.bend as TY
import ../src/io_role.bend as IR
import ../src/io_inbox.bend as IB
import ../src/io_sys.bend as IS
import ../src/codec.bend as C
import ../src/fold.bend as F
import ../src/snapshot.bend as S
import ../src/role.bend as R

def main() -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +board : IR.Board = IR.Board{".", R.Home{}, True{}}
    text : String = "Review: Sample  draft\\n\\n\\n" ++ "Εxample" ++ "   text [sample] " ++ "012345678901234567890123456789012345678901234567890123456789"
    snap : S.Snapshot <- IB.commit_event(".", S.Snap{F.empty_fold(),False{}},
      C.EvHoldStart{now, "sample", "answer", 1n, 1n, 1n, "none", 300000n, text})
    inb : IB.InboxState = IB.InbState{snap, IB.empty_track(), IB.empty_track()}
    +ch : Chan(U32) <- Chan.new(U32, 256)
    +tty : Bool <- TY.spawn_tty_reader(ch)
    saved : String <- TY.enter_tty_if(tty)
    sz : TY.TermSize <- TY.initial_size(tty)
    t : IT.TuiState <- IT.tick_holds_home(True{},board,IT.mk_init_tui(inb,sz),tty,now)
    tick : Nat <- IO.now()
    IT.tui_loop(400n,board,"allowed_signers",t,ch,tty,now,tick)
    TY.leave_tty_if(tty,saved)
