# SPDX-License-Identifier: CC0-1.0
import Base
import ./escape.bend as E
import ./codec.bend as C
import ./model.bend as M
import ./fold.bend as F
import ./io_sys.bend as IS
import ./io_util.bend as IU
import ./width.bend as U

# Pure CLI flag parser + content-bound wait loops for `kanban ask --wait` and `kanban answer`.

def flag_val(args: +List<String>, +name: String, dflt: String) -> String:
  match args:
    case Nil{}: dflt
    case Con{_, Nil{}}: dflt
    case Con{a, Con{+v, rest}}:
      Bool.pick(String, String.eq(a, name), v, flag_val(Con{v, rest}, name, dflt))

def is_flag_s(s: String) -> Bool:
  match s:
    case SCon{Chr{45}, SCon{Chr{45}, _}}: True{}
    case _: False{}

def is_bool_flag(+s: String) -> Bool:
  Bool.or(String.eq(s, "--follow"),
    Bool.or(String.eq(s, "--wait"),
      Bool.or(String.eq(s, "--headless"),
        Bool.or(String.eq(s, "--print"),
          Bool.or(String.eq(s, "--owner"),
            Bool.or(String.eq(s, "--help"), String.eq(s, "-h")))))))

def has_option(args: +List<String>, +name: String, skip: Bool) -> Bool:
  match args skip:
    case Nil{} _: False{}
    case Con{_, t} True{}: has_option(t, name, False{})
    case Con{+a, t} False{}:
      Bool.or(String.eq(a, name), has_option(t, name, Bool.and(is_flag_s(a), Bool.not(is_bool_flag(a)))))

def has_flag(args: +List<String>, name: String) -> Bool:
  has_option(args, name, False{})

def pos_args_step(is_fl: Bool, +a: String, rec: Bool -> +List<String>) -> +List<String>:
  match is_fl:
    case True{}: rec(Bool.not(is_bool_flag(a)))
    case False{}: Con{a, rec(False{})}

def pos_args_go(args: +List<String>, skip: Bool) -> +List<String>:
  match args skip:
    case Nil{} _: Nil{}
    case Con{_, t} True{}: pos_args_go(t, False{})
    case Con{+a, t} False{}:
      pos_args_step(is_flag_s(a), a, ns => pos_args_go(t, ns))

def pos_args(args: +List<String>) -> +List<String>:
  pos_args_go(args, False{})

def nth_str(xs: +List<String>, n: Nat, dflt: String) -> String:
  match xs n:
    case Nil{} _: dflt
    case Con{h, _} 0n: h
    case Con{_, t} 1n+p: nth_str(t, p, dflt)

def positive(n: Maybe<&2, Nat>) -> Bool:
  match n:
    case Some{1n+_}: True{}
    case _: False{}

def valid_target(+cmd: String, +pos: +List<String>) -> Bool:
  +key = nth_str(pos, 1n, "")
  +next = nth_str(pos, 2n, "")
  +sign = String.eq(cmd, "sign-text")
  +timed = Bool.or(String.eq(key,"renew"), String.eq(key,"reset-clock"))
  job = Bool.or(String.eq(cmd,"ask"), Bool.or(String.eq(cmd,"done"),String.eq(cmd,"job")))
  num = Bool.or(String.eq(cmd,"replace"), Bool.or(String.eq(cmd,"dismiss"),
    Bool.or(String.eq(cmd,"withdraw"), Bool.or(String.eq(cmd,"answer"),
      Bool.or(String.eq(cmd,"reset-clock"), String.eq(cmd,"renew"))))))
  sign_target = Bool.or(String.eq(key,"resume"),
    Bool.pick(Bool,timed,positive(E.read_nat_48(next)),positive(E.read_nat_48(key))))
  Bool.and(Bool.or(Bool.not(job), Bool.not(U.is_blank_str(key))),
    Bool.and(Bool.or(Bool.not(num),positive(E.read_nat_48(key))), Bool.or(Bool.not(sign),sign_target)))

def snd_str(p: Map<&2, String> & String) -> Maybe<&2, String>:
  match p:
    case (_, v): Some{v}

def map_get_str_has(m: +Map<&2, String>, k: String, has: Bool) -> Maybe<&2, String>:
  match has:
    case False{}: None{}
    case True{}: snd_str(Map.get(String, "", m, k))

def map_get_str_p(p: Map<&2, String> & Bool, k: String) -> Maybe<&2, String>:
  match p:
    case (m2, has): map_get_str_has(m2, k, has)

def map_get_str(m: +Map<&2, String>, +k: String) -> Maybe<&2, String>:
  map_get_str_p(Map.has(&2, String, m, k), k)

def snd_nat(p: Map<&2, Nat> & Nat) -> Maybe<&2, Nat>:
  match p:
    case (_, v): Some{v}

def map_get_nat_has(m: +Map<&2, Nat>, k: String, has: Bool) -> Maybe<&2, Nat>:
  match has:
    case False{}: None{}
    case True{}: snd_nat(Map.get(Nat, 0n, m, k))

def map_get_nat_p(p: Map<&2, Nat> & Bool, k: String) -> Maybe<&2, Nat>:
  match p:
    case (m2, has): map_get_nat_has(m2, k, has)

def map_get_nat(m: +Map<&2, Nat>, +k: String) -> Maybe<&2, Nat>:
  map_get_nat_p(Map.has(&2, Nat, m, k), k)

type AskExpect is Data:
  AskExp{jk: String, kd: String, ti: String, bd: String, dt: String}

type WaitOut is Data:
  WStill{}
  WAnswer{choice: String}
  WClosed{label: String}
  WErr{reason: String}

def q_matches_exp(q: M.QRec, exp: AskExpect) -> Bool:
  match q exp:
    case M.QRec{_, _, _, _, jk, kd, ti, bd, dt, _, _, _, _, _, _} AskExp{+ejk, ekd, eti, ebd, edt}:
      jk_ok = Bool.or(String.is_empty(ejk), String.eq(jk, ejk))
      Bool.and(jk_ok, Bool.and(String.eq(kd, ekd),
        Bool.and(String.eq(ti, eti), Bool.and(String.eq(bd, ebd), String.eq(dt, edt)))))

def wait_q_status(ok: Bool, st: M.QState) -> WaitOut:
  match ok st:
    case False{} _: WErr{"eid_mismatch"}
    case True{} M.QsOpen{}: WStill{}
    case True{} M.QsAnswered{ch, _, _, _}: WAnswer{ch}
    case True{} M.QsRefused{_, _}: WAnswer{"no"}
    case True{} M.QsDismissed{}: WClosed{"dismissed"}
    case True{} M.QsWithdrawn{_}: WClosed{"withdrawn"}
    case True{} M.QsReplaced{_}: WClosed{"replaced"}

def check_q_rec(mq: Maybe<&2, M.QRec>, exp: AskExpect) -> WaitOut:
  match mq:
    case None{}: WStill{}
    case Some{+q}:
      match q:
        case M.QRec{_, _, _, _, _, _, _, _, _, _, _, _, _, _, st}:
          wait_q_status(q_matches_exp(q, exp), st)

def check_ask_se(ms: Maybe<&2, String>, rej: +Map<&2, String>, eid: String) -> WaitOut:
  match ms:
    case None{}: WStill{}
    case Some{+st}:
      Bool.pick(WaitOut, String.eq(st, "ok"), WErr{"eid_collision"},
        WErr{IS.opt_str_or(map_get_str(rej, eid), st)})

def check_ask_q(mqid: Maybe<&2, Nat>, qs: +List<M.QRec>, se: +Map<&2, String>, rej: +Map<&2, String>, +eid: String, exp: AskExpect) -> WaitOut:
  match mqid:
    case Some{qid}: check_q_rec(M.q_find(qs, qid), exp)
    case None{}: check_ask_se(map_get_str(se, eid), rej, eid)

def check_ask_state(app: M.AppState, +eid: String, exp: AskExpect) -> WaitOut:
  match app:
    case M.AppState{_, _, _, _, qs, se, eq, rej}:
      check_ask_q(map_get_nat(eq, eid), qs, se, rej, eid, exp)

def wait_ask_out(w: WaitOut, next: Unit -> IO(Unit)) -> IO(Unit):
  match w:
    case WAnswer{ch}: IO.print(U.sanitize(ch))
    case WClosed{lbl}:
      do IO<Unit>:
        IO.print(U.sanitize(lbl))
        IO.exit(2)
    case WErr{rsn}:
      do IO<Unit>:
        IO.print_err("kanban: " ++ U.sanitize(rsn))
        IO.exit(1)
    case WStill{}: next(Unit{})

def wait_ask_ld(ld: IU.LoadRes, eid: String, exp: AskExpect, next: Unit -> IO(Unit)) -> IO(Unit):
  match ld:
    case IU.LoadRes{acc, _, _}:
      wait_ask_out(check_ask_state(F.fold_app(acc), eid, exp), next)

def wait_ask_tick(expired: Bool, dir: String, eid: String, exp: AskExpect, next: Unit -> IO(Unit)) -> IO(Unit):
  match expired:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: timeout")
        IO.exit(124)
    case False{}:
      do IO<Unit>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        wait_ask_ld(ld, eid, exp, next)

def wait_ask_go(fuel: Nat, +dir: String, +eid: String, +exp: AskExpect, +deadline: Nat) -> IO(Unit):
  match fuel:
    case 0n:
      do IO<Unit>:
        IO.print_err("kanban: timeout")
        IO.exit(124)
    case 1n+p:
      do IO<Unit>:
        now : Nat <- IO.now()
        exp_t : Bool = Bool.and(Nat.is_lt(0n, deadline), Nat.is_le(deadline, now))
        wait_ask_tick(exp_t, dir, eid, exp, _ => IO.bind(Unit, Unit, IO.sleep(50), _ => wait_ask_go(p, dir, eid, exp, deadline)))

def wait_ans_ok(ok: Bool, rej: +Map<&2, String>, eid: String, st: String) -> IO(Unit):
  match ok:
    case True{}: IO.print("ok")
    case False{}:
      do IO<Unit>:
        IO.print_err("kanban: " ++ U.sanitize(IS.opt_str_or(map_get_str(rej, eid), st)))
        IO.exit(1)

def wait_ans_m(ms: Maybe<&2, String>, rej: +Map<&2, String>, eid: String, next: Unit -> IO(Unit)) -> IO(Unit):
  match ms:
    case None{}: next(Unit{})
    case Some{+st}: wait_ans_ok(String.eq(st, "ok"), rej, eid, st)

def wait_ans_app(app: M.AppState, +eid: String, next: Unit -> IO(Unit)) -> IO(Unit):
  match app:
    case M.AppState{_, _, _, _, _, se, _, rej}:
      wait_ans_m(map_get_str(se, eid), rej, eid, next)

def wait_ans_ld(ld: IU.LoadRes, eid: String, next: Unit -> IO(Unit)) -> IO(Unit):
  match ld:
    case IU.LoadRes{acc, _, _}: wait_ans_app(F.fold_app(acc), eid, next)

def wait_ans_tick(expired: Bool, dir: String, eid: String, next: Unit -> IO(Unit)) -> IO(Unit):
  match expired:
    case True{}:
      do IO<Unit>:
        IO.print_err("kanban: timeout")
        IO.exit(124)
    case False{}:
      do IO<Unit>:
        ld : IU.LoadRes <- IU.load_ledger(dir, True{})
        wait_ans_ld(ld, eid, next)

def wait_ans_go(fuel: Nat, +dir: String, +eid: String, +deadline: Nat) -> IO(Unit):
  match fuel:
    case 0n:
      do IO<Unit>:
        IO.print_err("kanban: timeout")
        IO.exit(124)
    case 1n+p:
      do IO<Unit>:
        now : Nat <- IO.now()
        exp_t : Bool = Bool.and(Nat.is_lt(0n, deadline), Nat.is_le(deadline, now))
        wait_ans_tick(exp_t, dir, eid, _ => IO.bind(Unit, Unit, IO.sleep(50), _ => wait_ans_go(p, dir, eid, deadline)))
