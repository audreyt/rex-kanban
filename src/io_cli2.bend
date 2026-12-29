# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./inbox_gate.bend as IG
import ./model.bend as M
import ./fold.bend as F
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./io_cli.bend as IC
import ./io_cli_auth.bend as IA
import ./locale.bend as Locale
import ./width.bend as U
import ./display.bend as Display

# Thin CLI subcommands: job, done, ask, replace, dismiss, withdraw, stop, status.

def cmd_job(+dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- IA.resolve_eid(args, now)
    k : String = IC.nth_str(pos, 1n, "")
    nm : String = IC.flag_val(args, "--name", "")
    st : String = IC.flag_val(args, "--state", "")
    ask : String = IC.flag_val(args, "--asked", "")
    rep : String = IC.flag_val(args, "--report", "")
    nxt : String = IC.flag_val(args, "--next", "")
    IA.send_inbox(dir, C.format_line(C.EvJob{now, eid, k, nm, st, ask, rep, nxt}))
    IO.print(U.sanitize(eid))

def cmd_done(+dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- IA.resolve_eid(args, now)
    k : String = IC.nth_str(pos, 1n, "")
    rep : String = IC.flag_val(args, "--report", "")
    IA.send_inbox(dir, C.format_line(C.EvJob{now, eid, k, "", "done", "", rep, ""}))
    IO.print(U.sanitize(eid))

def cmd_ask_wait(do_wait: Bool, dir: String, eid: String, exp: IC.AskExpect, +tmo: Nat) -> IO(Unit):
  match do_wait:
    case False{}: IO.print(U.sanitize(eid))
    case True{}:
      do IO<Unit>:
        now : Nat <- IO.now()
        dl : Nat = Bool.pick(Nat, Nat.is_lt(0n, tmo), Nat.add(now, tmo), 0n)
        IC.wait_ask_go(1000000n, dir, eid, exp, dl)

def cmd_ask(+dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- IA.resolve_eid(args, now)
    +jk : String = IC.nth_str(pos, 1n, "")
    +kd : String = IC.flag_val(args, "--kind", "local")
    en : Bool <- Locale.read()
    +ti : String = IC.flag_val(args, "--title", Bool.pick(String, en, "Your decision", "需要你決定"))
    +bd : String = IC.flag_val(args, "--body", "")
    +dt : String = IC.flag_val(args, "--details", "")
    rc : String = IC.flag_val(args, "--recommend", "")
    wh : String = IC.flag_val(args, "--why", "")
    mw : String = IC.flag_val(args, "--meanwhile", "")
    cs : String = IC.flag_val(args, "--cost", "")
    IA.send_inbox(dir, C.format_line(C.EvAsk{now, eid, jk, kd, ti, bd, dt, rc, wh, mw, cs}))
    tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "0"), 0n)
    cmd_ask_wait(IC.has_flag(args, "--wait"), dir, eid, IC.AskExp{jk, kd, ti, bd, dt}, tmo)

def cmd_replace(+dir: String, +args: +List<String>, pos: +List<String>) -> IO(Unit):
  do IO<Unit>:
    +now : Nat <- IS.wall_now_ms()
    +eid : String <- IA.resolve_eid(args, now)
    oq : Nat = IS.parse_nat_or(IC.nth_str(pos, 1n, "0"), 0n)
    +kd : String = IC.flag_val(args, "--kind", "local")
    +ti : String = IC.flag_val(args, "--title", "")
    +bd : String = IC.flag_val(args, "--body", "")
    +dt : String = IC.flag_val(args, "--details", "")
    rc : String = IC.flag_val(args, "--recommend", "")
    wh : String = IC.flag_val(args, "--why", "")
    mw : String = IC.flag_val(args, "--meanwhile", "")
    cs : String = IC.flag_val(args, "--cost", "")
    IA.send_inbox(dir, C.format_line(C.EvReplace{now, eid, oq, kd, ti, bd, dt, rc, wh, mw, cs}))
    tmo : Nat = IS.parse_nat_or(IC.flag_val(args, "--timeout", "0"), 0n)
    cmd_ask_wait(IC.has_flag(args, "--wait"), dir, eid, IC.AskExp{"", kd, ti, bd, dt}, tmo)

def status_token(s: String, acc: String) -> String:
  match s:
    case SNil{}: String.reverse(acc)
    case SCon{Chr{+x},t}:
      simple = Bool.and(Display.plain(x), Bool.and(Bool.not(U32.is_eq(x,32)),Bool.not(U32.is_eq(x,61))))
      status_token(t,Display.put(simple,x,acc))

def status_word(st: M.RexStatus) -> String:
  match st:
    case M.StBlocked{j, _}: "blocked:" ++ status_token(j,"")
    case M.StWorking{}: "working"
    case M.StIdle{}: "idle"

def open_qids_str(qs: +List<M.QRec>) -> String:
  match qs:
    case Nil{}: ""
    case Con{M.QRec{qid, _, _, _, _, _, _, _, _, _, _, _, _, _, M.QsOpen{}}, t}:
      " " ++ E.show_nat(qid) ++ open_qids_str(t)
    case Con{_, t}: open_qids_str(t)

def print_status_app(ln: Nat, bad: Nat, app: M.AppState) -> IO(Unit):
  match app:
    case M.AppState{+core, M.CMeta{+la, +sl, +rseq, +cseq, +bid, +pol}, jobs, order, +qs, se, eq, rej}:
      a0 : M.AppState = M.AppState{core, M.CMeta{la, sl, rseq, cseq, bid, pol}, jobs, order, qs, se, eq, rej}
      IO.print("lines=" ++ E.show_nat(ln) ++ " bad=" ++ E.show_nat(bad)
        ++ " status=" ++ status_word(M.compute_status(a0))
        ++ " stopped=" ++ E.show_bool(M.core_stopped(core))
        ++ " last_at=" ++ E.show_nat(la) ++ " sunset=" ++ E.show_nat(M.core_sunset(core))
        ++ " stop_line=" ++ E.show_nat(sl) ++ " renew_seq=" ++ E.show_nat(rseq)
        ++ " clock_seq=" ++ E.show_nat(cseq)
        ++ " board=" ++ status_token(bid,"")
        ++ " running=" ++ E.show_nat(M.core_running_count(core))
        ++ " spent=" ++ E.show_nat(M.core_spent_count(core))
        ++ " open=" ++ open_qids_str(qs))

def print_status_ld(ld: IU.LoadRes) -> IO(Unit):
  match ld:
    case IU.LoadRes{F.FoldAcc{ln, bad, app, _}, _, _}:
      print_status_app(ln, bad, app)

def cmd_status(dir: String) -> IO(Unit):
  do IO<Unit>:
    ld : IU.LoadRes <- IU.load_ledger(dir, False{})
    print_status_ld(ld)

def send_routed(route: IG.CliChannel, +cmd: String, dir: String, line: String, eid: String) -> IO(Unit):
  match route:
    case IG.CliRefuse{}:
      do IO<Unit>:
        IO.print_err("kanban: " ++ U.sanitize(cmd) ++ " requires --owner")
        IO.exit(1)
    case IG.CliOwner{}:
      do IO<Unit>:
        IA.require_owner_tty(cmd ++ " --owner")
        IA.send_owner_inbox(dir, line)
        IO.print(U.sanitize(eid))
    case IG.CliAgent{}:
      do IO<Unit>:
        IA.send_inbox(dir, line)
        IO.print(U.sanitize(eid))

def cmd_simple_send(bad_num: Bool, +cmd: String, +dir: String, +args: +List<String>, +n1: Nat, +n2: Nat) -> IO(Unit):
  match bad_num:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: invalid number")
        IO.exit(1)
    case False{}:
      do IO<Unit>:
        +now : Nat <- IS.wall_now_ms()
        +eid : String <- IA.resolve_eid(args, now)
        +ev : C.LedgerEvent = Bool.pick(C.LedgerEvent, String.eq(cmd, "dismiss"), C.EvDismiss{now, eid, n1},
          Bool.pick(C.LedgerEvent, String.eq(cmd, "withdraw"), C.EvWithdraw{now, eid, n1, n2},
            C.EvStop{now, eid}))
        send_routed(IG.route_unsigned(IC.has_flag(args, "--owner"), ev), cmd, dir, C.format_line(ev), eid)

def nat_opt_bad(m: Maybe<&2, Nat>) -> Bool:
  match m:
    case None{}: True{}
    case Some{_}: False{}

def nat_opt_val(m: Maybe<&2, Nat>, dflt: Nat) -> Nat:
  match m:
    case None{}: dflt
    case Some{n}: n

def cmd_simple_ok(known: Bool, +cmd: String, +dir: String, +args: +List<String>, +pos: +List<String>) -> IO(Unit):
  match known:
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: unknown command: " ++ U.sanitize(cmd))
        IO.exit(1)
    case True{}:
      +m1 = E.read_nat_48(IC.nth_str(pos, 1n, "0"))
      +m2 = E.read_nat_48(IC.nth_str(pos, 2n, "1"))
      need1 = Bool.or(String.eq(cmd, "dismiss"), String.eq(cmd, "withdraw"))
      bad = Bool.or(Bool.and(need1, nat_opt_bad(m1)), Bool.and(String.eq(cmd, "withdraw"), nat_opt_bad(m2)))
      cmd_simple_send(bad, cmd, dir, args, nat_opt_val(m1, 0n), nat_opt_val(m2, 1n))

def cmd_simple(+cmd: String, dir: String, args: +List<String>, pos: +List<String>) -> IO(Unit):
  known = Bool.or(String.eq(cmd, "dismiss"), Bool.or(String.eq(cmd, "withdraw"), String.eq(cmd, "stop")))
  cmd_simple_ok(known, cmd, dir, args, pos)
