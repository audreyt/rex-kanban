# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

# Unified signed-request admission laws
law passkey_cli_always_refused:
  for +op: K.SigOp
  for +sn: Bool
  {K.sig_disposition(op, K.FmtCli{}, K.KeyPasskey{}, sn) == K.DispRefuse{} : K.SigDisposition}

law passkey_without_nonce_refused:
  for +op: K.SigOp
  for +fmt: K.SigFormat
  {K.sig_disposition(op, fmt, K.KeyPasskey{}, False{}) == K.DispRefuse{} : K.SigDisposition}

law passkey_sensitive_never_direct:
  for +op: K.SigOp
  for +fmt: K.SigFormat
  for +sn: Bool
  for sens: {K.op_needs_hold(op) == True{} : Bool}
  {K.is_direct(K.sig_disposition(op, fmt, K.KeyPasskey{}, sn)) == False{} : Bool}

law passkey_web_sensitive_holds:
  for +op: K.SigOp
  for sens: {K.op_needs_hold(op) == True{} : Bool}
  {K.sig_disposition(op, K.FmtWeb{}, K.KeyPasskey{}, True{}) == K.DispHold{} : K.SigDisposition}

law web_without_nonce_refused:
  for +op: K.SigOp
  for +key: K.KeyKind
  {K.sig_disposition(op, K.FmtWeb{}, key, False{}) == K.DispRefuse{} : K.SigDisposition}

law ssh_cli_direct:
  for +op: K.SigOp
  for +sn: Bool
  {K.sig_disposition(op, K.FmtCli{}, K.KeySsh{}, sn) == K.DispDirect{} : K.SigDisposition}

# Hold delay floor and display-witness laws
law min_delay_enforced:
  for +now: Nat
  for +req: Nat
  {K.hold_inv(K.receive(K.HNone{}, now, req)) == True{} : Bool}

law no_tty_never_shown:
  for r: Nat
  for d: Nat
  for now: Nat
  for tot: Nat
  for bot: Nat
  {K.mark_shown(K.HPending{r, d}, now, K.Disp{False{}, tot, bot}) == K.HPending{r, d} : K.HoldState}

law clipped_never_shown:
  for r: Nat
  for d: Nat
  for now: Nat
  for +tot: Nat
  for +bot: Nat
  for short: {Nat.is_lt(bot, tot) == True{} : Bool}
  {K.mark_shown(K.HPending{r, d}, now, K.Disp{True{}, tot, bot}) == K.HPending{r, d} : K.HoldState}

law receive_not_effective:
  for now: Nat
  for delay: Nat
  {K.is_effective(K.receive(K.HNone{}, now, delay)) == False{} : Bool}

law commit_unshown_denied:
  for r: Nat
  for d: Nat
  for now: Nat
  {K.is_effective(K.commit(K.HPending{r, d}, now)) == False{} : Bool}

law commit_before_delay_denied:
  for +s: Nat
  for +d: Nat
  for +now: Nat
  for early: {K.elapsed_ok(now, s, d) == False{} : Bool}
  {K.is_effective(K.commit(K.HShown{s, d}, now)) == False{} : Bool}

law commit_below_min_delay_denied:
  for +s: Nat
  for +d: Nat
  for +now: Nat
  for small: {Nat.is_lt(d, K.min_hold_ms()) == True{} : Bool}
  {K.is_effective(K.commit(K.HShown{s, d}, now)) == False{} : Bool}

law commit_at_delay_effective:
  for +s: Nat
  for +req: Nat
  {K.is_effective(K.commit(K.HShown{s, K.effective_delay(req)}, Nat.add(s, K.effective_delay(req)))) == True{} : Bool}

law due_despite_waiting:
  for waiting: Bool
  for +s: Nat
  for +d: Nat
  for +now: Nat
  for minimum: {Nat.is_le(K.min_hold_ms(),d) == True{} : Bool}
  for elapsed: {K.elapsed_ok(now,s,d) == True{} : Bool}
  {K.due_on_tick(waiting,s,d,now) == True{} : Bool}

law never_early_on_tick:
  for waiting: Bool
  for +s: Nat
  for +d: Nat
  for +now: Nat
  for due: {K.due_on_tick(waiting,s,d,now) == True{} : Bool}
  {Bool.and(Nat.is_le(K.min_hold_ms(),d),K.elapsed_ok(now,s,d)) == True{} : Bool}

law withdrawn_is_final:
  for xs: K.HoldTrace
  {K.run_hold(xs, K.HWithdrawn{}) == K.HWithdrawn{} : K.HoldState}

law withdraw_pending_final:
  for xs: K.HoldTrace
  for r: Nat
  for d: Nat
  {K.is_effective(K.run_hold(xs, K.withdraw(K.HPending{r, d}))) == False{} : Bool}

law withdraw_shown_final:
  for xs: K.HoldTrace
  for s: Nat
  for d: Nat
  {K.is_effective(K.run_hold(xs, K.withdraw(K.HShown{s, d}))) == False{} : Bool}

law restart_shown_final:
  for xs: K.HoldTrace
  for s: Nat
  for d: Nat
  {K.is_effective(K.run_hold(xs, K.restart(K.HShown{s, d}))) == False{} : Bool}

law unshown_trace_never_effective:
  for xs: K.HoldTrace
  for no_show: {K.has_valid_show(xs) == False{} : Bool}
  {K.is_effective(K.run_hold(xs, K.HNone{})) == False{} : Bool}

law effective_implies_full_delay:
  for xs: K.HoldTrace
  {K.hold_inv(K.run_hold(xs, K.HNone{})) == True{} : Bool}
