# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

def probe_due(waiting: Bool, s: Nat, d: Nat, now: Nat) -> Bool:
  K.due_on_tick(waiting,s,d,now)

def op_of(code: Nat) -> K.SigOp:
  match code:
    case 0n: K.OpYes{}
    case 1n: K.OpNo{}
    case 2n: K.OpRenew{}
    case 3n: K.OpResume{}
    case _: K.OpClockReset{}

def fmt_of(is_web: Bool) -> K.SigFormat:
  match is_web:
    case True{}: K.FmtWeb{}
    case False{}: K.FmtCli{}

def key_of(is_passkey: Bool) -> K.KeyKind:
  match is_passkey:
    case True{}: K.KeyPasskey{}
    case False{}: K.KeySsh{}

def disp_code(d: K.SigDisposition) -> Nat:
  match d:
    case K.DispRefuse{}: 0n
    case K.DispDirect{}: 1n
    case K.DispHold{}: 2n

def probe_disp(op: Nat, is_web: Bool, is_passkey: Bool, server_nonce: Bool) -> Nat:
  disp_code(K.sig_disposition(op_of(op), fmt_of(is_web), key_of(is_passkey), server_nonce))

def maybe_show(do_show: Bool, st: K.HoldState, show_at: Nat, has_tty: Bool, tot: Nat, bot: Nat) -> K.HoldState:
  match do_show:
    case True{}: K.mark_shown(st, show_at, K.Disp{has_tty, tot, bot})
    case False{}: st

def maybe_withdraw(do_w: Bool, st: K.HoldState) -> K.HoldState:
  match do_w:
    case True{}: K.withdraw(st)
    case False{}: st

def maybe_restart(do_r: Bool, st: K.HoldState) -> K.HoldState:
  match do_r:
    case True{}: K.restart(st)
    case False{}: st

def probe_flow(recv_at: Nat, delay: Nat, show_at: Nat, do_show: Bool, has_tty: Bool, tot: Nat, bot: Nat, do_withdraw: Bool, do_restart: Bool, commit_at: Nat) -> Bool:
  s1 = K.receive(K.HNone{}, recv_at, delay)
  s2 = maybe_show(do_show, s1, show_at, has_tty, tot, bot)
  s3 = maybe_withdraw(do_withdraw, s2)
  s4 = maybe_restart(do_restart, s3)
  K.is_effective(K.commit(s4, commit_at))

def probe_elapsed(now: Nat, shown: Nat, delay: Nat) -> Bool:
  K.elapsed_ok(now, shown, delay)

def probe_delay(req: Nat) -> Nat:
  K.effective_delay(req)

def probe_reopen_after_withdraw(recv_at: Nat, delay: Nat, show_at: Nat, +commit_at: Nat) -> Bool:
  s1 = K.withdraw(K.mark_shown(K.receive(K.HNone{}, recv_at, delay), show_at, K.Disp{True{}, 10n, 20n}))
  s2 = K.commit(K.mark_shown(K.receive(s1, commit_at, 5000n), commit_at, K.Disp{True{}, 10n, 20n}), Nat.add(commit_at, 5000n))
  K.is_effective(s2)
