# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./model.bend as M
import ./sign_text.bend as ST
import ./inbox_gate.bend as IG
import ./fold.bend as F
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./io_cli.bend as IC
import ./native.bend as N

# Thin CLI subcommands for signed operations: sign-text, answer, renew, resume, reset-clock.

def resolve_eid_if(empty: Bool, given: String, ts: Nat) -> IO(String):
  match empty:
    case False{}: IO.pure(String, given)
    case True{}: IS.make_eid(ts)

def resolve_eid(args: +List<String>, ts: Nat) -> IO(String):
  +given = IC.flag_val(args, "--eid", "")
  resolve_eid_if(String.is_empty(given), given, ts)

def send_inbox_ok(ok: Bool, dir: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: cannot write inbox in " ++ dir)
        IO.exit(1)

def send_inbox(+dir: String, line: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- N.open_sink(dir ++ "/inbox", dir ++ "/ledger")
    ok : Bool <- IS.append_opened(r, line ++ "\n")
    send_inbox_ok(ok, dir)

def write_flush(s: String) -> IO(Unit):
  do IO<Unit>:
    IO.write(s)
    IS.flush_out()

def print_sign_q(mq: Maybe<&2, M.QRec>, ch: String) -> IO(Unit):
  match mq:
    case Some{q}: write_flush(ST.sign_text_answer(q, ch))
    case None{}:
      do IO<Unit>:
        IO.print_err("kanban: question not found")
        IO.exit(1)

def print_sign_resume(stopped: Bool, sl: Nat) -> IO(Unit):
  match stopped:
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: not stopped")
        IO.exit(1)
    case True{}: write_flush(ST.sign_text_resume(sl))

def sign_text_rc(is_rc: Bool, ld: IU.LoadRes, a1: String, a2: String, now: Nat) -> IO(Unit):
  match is_rc ld:
    case True{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{la, _, _, cseq}, _, _, _, _, _, _}, _}, _, _}:
      write_flush(ST.sign_text_clock_reset(cseq, la, IS.parse_nat_or(a2, now)))
    case False{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, _, _, _, qs, _, _, _}, _}, _, _}:
      print_sign_q(M.q_find(qs, IS.parse_nat_or(a1, 0n)), a2)

def sign_text_kind(is_ren: Bool, is_res: Bool, ld: IU.LoadRes, +a1: String, a2: String, now: Nat) -> IO(Unit):
  match is_ren is_res ld:
    case True{} _ IU.LoadRes{F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, _, rseq, _}, _, _, _, _, _, _}, _}, _, _}:
      write_flush(ST.sign_text_renew(rseq, M.core_sunset(core), IS.parse_nat_or(a2, 0n)))
    case False{} True{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, +sl, _, _}, _, _, _, _, _, _}, _}, _, _}:
      print_sign_resume(Bool.and(M.core_stopped(core), Nat.is_lt(0n, sl)), sl)
    case False{} False{} ld0:
      sign_text_rc(String.eq(a1, "reset-clock"), ld0, a1, a2, now)

def cmd_sign_text(dir: String, +pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    ld : IU.LoadRes <- IU.load_ledger(dir, True{})
    now : Nat <- IS.wall_now_ms()
    +a1 : String = IC.nth_str(pos, 1n, "0")
    a2 : String = IC.nth_str(pos, 2n, "yes")
    sign_text_kind(String.eq(a1, "renew"), String.eq(a1, "resume"), ld, a1, a2, now)

def seal_of_q(mq: Maybe<&2, M.QRec>) -> Nat:
  match mq:
    case Some{M.QRec{_, _, sl, _, _, _, _, _, _, _, _, _, _, _, _}}: sl
    case None{}: 0n

def seal_of_ld(ld: IU.LoadRes, qid: Nat) -> Nat:
  match ld:
    case IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, _, _, _, qs, _, _, _}, _}, _, _}: seal_of_q(M.q_find(qs, qid))

def stop_line_of_ld(ld: IU.LoadRes) -> Nat:
  match ld:
    case IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, sl, _, _}, _, _, _, _, _, _}, _}, _, _}: sl

def send_ans_sig(has_sig: Bool, +dir: String, now: Nat, eid: String, +qid: Nat, ch: String, sig: String) -> IO(Unit):
  match has_sig:
    case True{}: send_inbox(dir, IG.format_sig_answer(now, eid, qid, ch, sig))
    case False{}:
      do IO<Unit>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        send_inbox(dir, C.format_line(C.EvAnswer{now, eid, qid, seal_of_ld(ld, qid), ch, False{}}))

def cmd_answer(+dir: String, +args: +List<String>, +pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- resolve_eid(args, now)
    +qid : Nat = IS.parse_nat_or(IC.nth_str(pos, 1n, "0"), 0n)
    ch : String = IC.nth_str(pos, 2n, "yes")
    +sig : String = IC.flag_val(args, "--signature", "")
    send_ans_sig(Bool.not(String.is_empty(sig)), dir, now, eid, qid, ch, sig)
    tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
    t0 : Nat <- IO.now()
    IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_renew_if(missing: Bool, +dir: String, +args: +List<String>, +pos: +List<String>, sig: String) -> IO(Unit):
  match missing:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: renew requires --signature FILE")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- resolve_eid(args, now)
        sun : Nat = IS.parse_nat_or(IC.nth_str(pos, 1n, "0"), 0n)
        send_inbox(dir, IG.format_sig_renew(now, eid, sun, sig))
        tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
        t0 : Nat <- IO.now()
        IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_renew(dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  +sig = IC.flag_val(args, "--signature", "")
  cmd_renew_if(String.is_empty(sig), dir, args, pos, sig)

def cmd_resume_if(missing: Bool, +dir: String, +args: +List<String>, sig: String) -> IO(Unit):
  match missing:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: resume requires --signature FILE")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- resolve_eid(args, now)
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        send_inbox(dir, IG.format_sig_resume(now, eid, stop_line_of_ld(ld), sig))
        tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
        t0 : Nat <- IO.now()
        IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_resume(dir: String, +args: +List<String>) -> IO(Unit):
  +sig = IC.flag_val(args, "--signature", "")
  cmd_resume_if(String.is_empty(sig), dir, args, sig)

def cmd_rc_if(missing: Bool, +dir: String, +args: +List<String>, +pos: +List<String>, sig: String) -> IO(Unit):
  match missing:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: reset-clock requires --signature FILE")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- resolve_eid(args, now)
        tgt : Nat = IS.parse_nat_or(IC.nth_str(pos, 1n, "0"), 0n)
        send_inbox(dir, IG.format_sig_clock_reset(now, eid, tgt, sig))
        tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
        t0 : Nat <- IO.now()
        IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_reset_clock(dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  +sig = IC.flag_val(args, "--signature", "")
  cmd_rc_if(String.is_empty(sig), dir, args, pos, sig)
