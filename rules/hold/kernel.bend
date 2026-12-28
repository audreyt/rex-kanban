# SPDX-License-Identifier: CC0-1.0
import Base

# Unified signed-request admission and delayed computer/web approval hold.
#
# 1. Single writer admission rule (`sig_disposition`):
#    - Passkey (WebAuthn / FIDO sk-*) signatures are NEVER accepted over the
#      unbound CLI text format (`FmtCli`), whatever the origin.
#    - Web-format requests (`FmtWeb`) are NEVER accepted without a nonce issued
#      by the running web server (`server_nonce = True`).
#    - Every sensitive operation (yes, renew, resume, reset-clock) signed by a
#      passkey enters the hold (`DispHold`) and is NEVER recorded directly.
#    - The CLI text format is for plain SSH keys (`KeySsh`) only.
#
# 2. Delayed hold state machine (`HoldState`):
#    - Every held request clamps its delay to at least `min_hold_ms()` (5000 ms;
#      `KANBAN_HOLD_MS=0` never disables the hold).
#    - Transitioning from `HPending` to `HShown` requires a complete
#      `DisplayWitness` (`has_tty = True`, `total_lines > 0`, and
#      `total_lines <= bottom_shown`). Without a screen or before scrolling to
#      the bottom of the signed text, `mark_shown` leaves the hold `HPending`.
#    - `HWithdrawn` (from withdrawal on any surface or writer restart) is final.

type SigOp is Data:
  OpYes{}
  OpNo{}
  OpRenew{}
  OpResume{}
  OpClockReset{}

type SigFormat is Data:
  FmtCli{}
  FmtWeb{}

type KeyKind is Data:
  KeySsh{}
  KeyPasskey{}

type SigDisposition is Data:
  DispRefuse{}
  DispDirect{}
  DispHold{}

def op_needs_hold(op: SigOp) -> Bool:
  match op:
    case OpNo{}: False{}
    case _: True{}

def is_direct(d: SigDisposition) -> Bool:
  match d:
    case DispDirect{}: True{}
    case _: False{}

def is_held(d: SigDisposition) -> Bool:
  match d:
    case DispHold{}: True{}
    case _: False{}

def is_refused(d: SigDisposition) -> Bool:
  match d:
    case DispRefuse{}: True{}
    case _: False{}

def sig_disposition(op: SigOp, fmt: SigFormat, key: KeyKind, server_nonce: Bool) -> SigDisposition:
  match op fmt key server_nonce:
    case _ FmtCli{} KeyPasskey{} _: DispRefuse{}
    case _ FmtCli{} KeySsh{} _: DispDirect{}
    case _ FmtWeb{} _ False{}: DispRefuse{}
    case OpNo{} FmtWeb{} _ True{}: DispDirect{}
    case _ FmtWeb{} _ True{}: DispHold{}

type DisplayWitness is Data:
  Disp{has_tty: Bool, total_lines: Nat, bottom_shown: Nat}

def display_complete(w: DisplayWitness) -> Bool:
  match w:
    case Disp{tty, +total, bottom}:
      Bool.and(tty, Bool.and(Nat.is_lt(0n, total), Nat.is_le(total, bottom)))

def min_hold_ms() -> Nat:
  5000n

def effective_delay(+requested: Nat) -> Nat:
  Bool.pick(Nat, Nat.is_lt(requested, min_hold_ms()), min_hold_ms(), requested)

type HoldState is Data:
  HNone{}
  HPending{received_at: Nat, delay: Nat}
  HShown{shown_at: Nat, delay: Nat}
  HWithdrawn{}
  HEffective{shown_at: Nat, delay: Nat, at: Nat}

def elapsed_ok(+now: Nat, +shown_at: Nat, delay: Nat) -> Bool:
  Bool.and(Nat.is_le(shown_at, now), Nat.is_le(delay, Nat.sub(now, shown_at)))

def receive(st: HoldState, now: Nat, delay: Nat) -> HoldState:
  match st:
    case HNone{}: HPending{now, effective_delay(delay)}
    case other: other

def mark_shown_if(ok: Bool, r: Nat, d: Nat, now: Nat) -> HoldState:
  match ok:
    case True{}: HShown{now, d}
    case False{}: HPending{r, d}

def mark_shown(st: HoldState, now: Nat, w: DisplayWitness) -> HoldState:
  match st:
    case HPending{r, d}: mark_shown_if(display_complete(w), r, d, now)
    case other: other

def withdraw(st: HoldState) -> HoldState:
  match st:
    case HPending{_, _}: HWithdrawn{}
    case HShown{_, _}: HWithdrawn{}
    case other: other

def restart(st: HoldState) -> HoldState:
  match st:
    case HPending{_, _}: HWithdrawn{}
    case HShown{_, _}: HWithdrawn{}
    case other: other

def commit_if(ok: Bool, shown_at: Nat, delay: Nat, now: Nat) -> HoldState:
  match ok:
    case True{}: HEffective{shown_at, delay, now}
    case False{}: HShown{shown_at, delay}

def commit(st: HoldState, +now: Nat) -> HoldState:
  match st:
    case HShown{+s, +d}: commit_if(Bool.and(Nat.is_le(min_hold_ms(), d), elapsed_ok(now, s, d)), s, d, now)
    case other: other

def is_effective(st: HoldState) -> Bool:
  match st:
    case HEffective{_, _, _}: True{}
    case _: False{}

# Waiting for a different H is independent of processing this acknowledged hold.
def due_on_tick(waiting: Bool, s: Nat, d: Nat, now: Nat) -> Bool:
  match waiting:
    case True{}: is_effective(commit(HShown{s,d},now))
    case False{}: is_effective(commit(HShown{s,d},now))

def is_withdrawn(st: HoldState) -> Bool:
  match st:
    case HWithdrawn{}: True{}
    case _: False{}

def is_active(st: HoldState) -> Bool:
  match st:
    case HPending{_, _}: True{}
    case HShown{_, _}: True{}
    case _: False{}

def hold_inv(st: HoldState) -> Bool:
  match st:
    case HNone{}: True{}
    case HPending{_, d}: Nat.is_le(min_hold_ms(), d)
    case HShown{_, d}: Nat.is_le(min_hold_ms(), d)
    case HWithdrawn{}: True{}
    case HEffective{s, +d, at}: Bool.and(Nat.is_le(min_hold_ms(), d), elapsed_ok(at, s, d))

def not_shown_yet(st: HoldState) -> Bool:
  match st:
    case HNone{}: True{}
    case HPending{_, _}: True{}
    case HWithdrawn{}: True{}
    case HShown{_, _}: False{}
    case HEffective{_, _, _}: False{}

type HoldStep is Data:
  HsReceive{now: Nat, delay: Nat}
  HsShow{now: Nat, witness: DisplayWitness}
  HsWithdraw{}
  HsRestart{}
  HsCommit{now: Nat}

type HoldTrace is Data:
  HTStop{}
  HTMore{head: HoldStep, tail: HoldTrace}

def apply_step(st: HoldState, step: HoldStep) -> HoldState:
  match step:
    case HsReceive{now, delay}: receive(st, now, delay)
    case HsShow{now, w}: mark_shown(st, now, w)
    case HsWithdraw{}: withdraw(st)
    case HsRestart{}: restart(st)
    case HsCommit{now}: commit(st, now)

def run_hold(xs: HoldTrace, st: HoldState) -> HoldState:
  match xs:
    case HTStop{}: st
    case HTMore{h, t}: run_hold(t, apply_step(st, h))

def has_valid_show(xs: HoldTrace) -> Bool:
  match xs:
    case HTStop{}: False{}
    case HTMore{HsShow{_, w}, t}: Bool.or(display_complete(w), has_valid_show(t))
    case HTMore{_, t}: has_valid_show(t)
