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
import ./io_inbox.bend as IB
import ./native.bend as N
import ./width.bend as U
import ./delivery.bend as D

# Thin CLI subcommands for signed operations: sign-text, answer, renew, resume, reset-clock.

def given_eid(ok: Bool, id: String) -> IO(String):
  match ok:
    case True{}: IO.pure(String, id)
    case False{}: IO.die(String, 1, "kanban: reserved receipt ID")

def resolve_eid_if(empty: Bool, +given: String, ts: Nat) -> IO(String):
  match empty:
    case False{}: given_eid(D.external_id(given, False{}), given)
    case True{}: IS.make_eid(ts)

def resolve_eid(args: +List<String>, ts: Nat) -> IO(String):
  +given = IC.flag_val(args, "--eid", "")
  resolve_eid_if(String.is_empty(given), given, ts)

def send_inbox_ok(ok: Bool, dir: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: cannot write inbox in " ++ U.sanitize(dir))
        IO.exit(1)

def send_inbox(+dir: String, line: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- N.open_sink(dir ++ "/inbox", dir ++ "/ledger")
    ok : Bool <- IS.append_opened(r, line ++ "\n")
    send_inbox_ok(ok, dir)

def send_owner_ok(ok: Bool, dir: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: cannot write owner inbox in " ++ U.sanitize(dir))
        IO.exit(1)

def send_owner_inbox(+dir: String, line: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, File> <- N.open_owner_sink(dir)
    ok : Bool <- IS.append_opened(r, line ++ "\n")
    send_owner_ok(ok, dir)

def stage_sig_or_die(r: Result<&1, &1, U32 & String, String>) -> IO(String):
  match r:
    case Done{rel}: IO.pure(String, rel)
    case Fail{_}: IO.die(String, 1, "kanban: unreadable or unsafe signature file")

def exact_bytes(s: String) -> IO(Unit):
  do IO<Unit>:
    IO.write(s)
    IS.flush_out()

def print_preview(rows: +List<String>, caution: Bool, dates: String) -> IO(Unit):
  match rows:
    case Nil{}: IO.die(Unit, 1, "kanban: preview did not match the signed text")
    case Con{first, rest}:
      warn = Bool.pick(String, caution, U.review_warning(True{}) ++ "\n", "")
      IO.print(warn ++ dates ++ "[BEGIN]\n" ++ String.join(Con{first,rest}, "\n") ++ "\n[END]")

def route_output(target: Result<&1, &1, U32 & String, U32>, +text: String) -> IO(Unit):
  match target:
    case Fail{_}: IO.die(Unit, 1, "kanban: use a terminal at least 8 columns wide, a regular file or a pipe")
    case Done{0}: exact_bytes(text)
    case Done{cols}: print_preview(U.wrap_document(text, Nat.sub(U32.to_nat(cols), 4n)), U.caution(text, 0n, 0n), U.date_guide(True{},text))

def write_flush(s: String) -> IO(Unit):
  do IO<Unit>:
    target : Result<&1, &1, U32 & String, U32> <- N.sign_output()
    route_output(target, s)

def print_sign_q_ctx(mc: IB.CtxInfo, bid: String, q: M.QRec, ch: String, mj: Maybe<&2, M.JobRec>) -> IO(Unit):
  match mc:
    case IB.CtxInfo{_, _, _, False{}}:
      do IO<Unit>:
        IO.print_err("kanban: unreadable context file")
        IO.exit(1)
    case IB.CtxInfo{ctx_sha, _, body, True{}}:
      write_flush(ST.approval(bid, q, ch, ST.card_snap_of(mj, ctx_sha), body, "", 0n))

def print_sign_q(dir: String, bid: String, jobs: +Map<&2, M.JobRec>, mq: Maybe<&2, M.QRec>, ch: String) -> IO(Unit):
  match mq:
    case Some{+q}:
      match q:
        case M.QRec{_, _, _, _, +jk, _, _, _, _, _, _, _, _, _, M.QsOpen{}}:
          do IO<Unit>:
            mc : IB.CtxInfo <- IB.read_context_info(dir, jk)
            print_sign_q_ctx(mc, bid, q, ch, M.get_job(jobs, jk))
        case _: IO.die(Unit, 1, "kanban: question is not open")
    case None{}:
      do IO<Unit>:
        IO.print_err("kanban: question not found")
        IO.exit(1)

def print_sign_resume(stopped: Bool, bid: String, sl: Nat) -> IO(Unit):
  match stopped:
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: not stopped")
        IO.exit(1)
    case True{}: write_flush(ST.sign_text_resume(bid, sl, "", 0n))

def sign_text_rc(is_rc: Bool, dir: String, ld: IU.LoadRes, a1: String, a2: String, now: Nat) -> IO(Unit):
  match is_rc ld:
    case True{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{la, _, _, cseq, bid, _}, _, _, _, _, _, _}, _}, _, _}:
      write_flush(ST.sign_text_clock_reset(bid, cseq, la, IS.parse_nat_or(a2, now), "", 0n))
    case False{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, _, _, _, bid, _}, jobs, _, qs, _, _, _}, _}, _, _}:
      print_sign_q(dir, bid, jobs, M.q_find(qs, IS.parse_nat_or(a1, 0n)), a2)

def sign_text_kind(is_ren: Bool, is_res: Bool, dir: String, ld: IU.LoadRes, +a1: String, a2: String, now: Nat) -> IO(Unit):
  match is_ren is_res ld:
    case True{} _ IU.LoadRes{F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, _, rseq, _, bid, _}, _, _, _, _, _, _}, _}, _, _}:
      write_flush(ST.sign_text_renew(bid, rseq, M.core_sunset(core), IS.parse_nat_or(a2, 0n), "", 0n))
    case False{} True{} IU.LoadRes{F.FoldAcc{_, _, M.AppState{core, M.CMeta{_, +sl, _, _, bid, _}, _, _, _, _, _, _}, _}, _, _}:
      print_sign_resume(Bool.and(M.core_stopped(core), Nat.is_lt(0n, sl)), bid, sl)
    case False{} False{} ld0:
      sign_text_rc(String.eq(a1, "reset-clock"), dir, ld0, a1, a2, now)

def sign_text_with_bid(empty_bid: Bool, dir: String, ld: IU.LoadRes, +a1: String, a2: String, now: Nat) -> IO(Unit):
  match empty_bid:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: board has no id yet")
        IO.exit(1)
    case False{}:
      sign_text_kind(String.eq(a1, "renew"), String.eq(a1, "resume"), dir, ld, a1, a2, now)

def bid_of_ld(ld: IU.LoadRes) -> String:
  match ld:
    case IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, _, _, _, bid, _}, _, _, _, _, _, _}, _}, _, _}: bid

def cmd_sign_text(+dir: String, +pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +ld : IU.LoadRes <- IU.load_ledger(dir, True{})
    now : Nat <- IS.wall_now_ms()
    +a1 : String = IC.nth_str(pos, 1n, "0")
    a2 : String = IC.nth_str(pos, 2n, "yes")
    sign_text_with_bid(String.is_empty(bid_of_ld(ld)), dir, ld, a1, a2, now)

def seal_of_q(mq: Maybe<&2, M.QRec>) -> Nat:
  match mq:
    case Some{M.QRec{_, _, sl, _, _, _, _, _, _, _, _, _, _, _, _}}: sl
    case None{}: 0n

def seal_of_ld(ld: IU.LoadRes, qid: Nat) -> Nat:
  match ld:
    case IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, _, _, _, qs, _, _, _}, _}, _, _}: seal_of_q(M.q_find(qs, qid))

def stop_line_of_ld(ld: IU.LoadRes) -> Nat:
  match ld:
    case IU.LoadRes{F.FoldAcc{_, _, M.AppState{_, M.CMeta{_, sl, _, _, _, _}, _, _, _, _, _, _}, _}, _, _}: sl

def send_ans_sig(has_sig: Bool, +dir: String, now: Nat, +eid: String, +qid: Nat, ch: String, sig: String) -> IO(Unit):
  match has_sig:
    case True{}:
      do IO<Unit>:
        r : Result<&1, &1, U32 & String, String> <- N.stage_sig(dir, eid, sig)
        rel : String <- stage_sig_or_die(r)
        send_inbox(dir, IG.format_sig_answer(now, eid, qid, ch, rel))
    case False{}:
      do IO<Unit>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        send_inbox(dir, C.format_line(C.EvAnswer{now, eid, qid, seal_of_ld(ld, qid), ch, False{}}))

def cmd_answer_send(refused_unsigned_yes: Bool, has_sig: Bool, +dir: String, +args: +List<String>, now: Nat, +eid: String, +qid: Nat, ch: String, sig: String) -> IO(Unit):
  match refused_unsigned_yes:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: needs_signature")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        send_ans_sig(has_sig, dir, now, eid, qid, ch, sig)
        tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
        t0 : Nat <- IO.now()
        IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_answer(+dir: String, +args: +List<String>, +pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- resolve_eid(args, now)
    +qid : Nat = IS.parse_nat_or(IC.nth_str(pos, 1n, "0"), 0n)
    +ch : String = IC.nth_str(pos, 2n, "yes")
    +sig : String = IC.flag_val(args, "--signature", "")
    +has_sig : Bool = Bool.not(String.is_empty(sig))
    cmd_answer_send(Bool.not(has_sig), has_sig, dir, args, now, eid, qid, ch, sig)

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
        r : Result<&1, &1, U32 & String, String> <- N.stage_sig(dir, eid, sig)
        rel : String <- stage_sig_or_die(r)
        send_inbox(dir, IG.format_sig_renew(now, eid, sun, rel))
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
        r : Result<&1, &1, U32 & String, String> <- N.stage_sig(dir, eid, sig)
        rel : String <- stage_sig_or_die(r)
        send_inbox(dir, IG.format_sig_resume(now, eid, stop_line_of_ld(ld), rel))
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
        r : Result<&1, &1, U32 & String, String> <- N.stage_sig(dir, eid, sig)
        rel : String <- stage_sig_or_die(r)
        send_inbox(dir, IG.format_sig_clock_reset(now, eid, tgt, rel))
        tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "10000"), 10000n)
        t0 : Nat <- IO.now()
        IC.wait_ans_go(1000000n, dir, eid, Nat.add(t0, tmo))

def cmd_reset_clock(dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  +sig = IC.flag_val(args, "--signature", "")
  cmd_rc_if(String.is_empty(sig), dir, args, pos, sig)

def require_tty_chk(ok: Bool, verb: String) -> IO(Unit):
  match ok:
    case True{}: IO.pure(Unit, Unit{})
    case False{}:
      IO.die(Unit, 1, "kanban: " ++ verb ++ " requires an interactive terminal; use the terminal board or web UI")

def require_owner_tty(verb: String) -> IO(Unit):
  do IO<Unit>:
    r : Result<&1, &1, U32 & String, U32> <- N.stdin_is_tty()
    require_tty_chk(U32.is_eq(IS.res_u32_or(r, 0), 1), verb)

def cmd_cancel_pending_if(empty: Bool, +dir: String, +args: +List<String>, hid: String) -> IO(Unit):
  match empty:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: cancel-pending requires HOLD_EID")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        require_owner_tty("cancel-pending")
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- resolve_eid(args, now)
        send_owner_inbox(dir, C.format_line(C.EvHoldCancel{now, eid, hid, "cancelled_from_cli"}))
        IO.print(U.sanitize(eid))

def cmd_cancel_pending(dir: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  +hid = IC.nth_str(pos, 1n, "")
  cmd_cancel_pending_if(String.is_empty(hid), dir, args, hid)

def cmd_protect_with_keys(has_keys: Bool, +dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  match has_keys:
    case False{}:
      IO.die(Unit, 1, "kanban: cannot enable protect before enrolling a signing key in allowed_signers")
    case True{}:
      do IO<Unit>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- resolve_eid(args, now)
        +key : String = IC.nth_str(pos, 1n, "")
        scope : String = Bool.pick(String, String.is_empty(key), "board", "card")
        send_owner_inbox(dir, C.format_line(C.EvPolicy{now, eid, scope, key, "protected"}))
        IO.print(U.sanitize(eid))

def cmd_protect(+dir: String, keys: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    require_owner_tty("protect")
    r : Result<&1, &1, U32 & String, U32> <- N.has_signers_c(keys)
    cmd_protect_with_keys(U32.is_eq(IS.res_u32_or(r, 0), 1), dir, args, pos)
