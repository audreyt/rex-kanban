# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law waiting_does_not_block_m:
  {K.due_on_tick(True{},10n,5000n,5010n) == True{} : Bool}

law waiting_does_not_hurry_m:
  {K.due_on_tick(True{},10n,5000n,5009n) == False{} : Bool}

law passkey_cli_refused_m:
  {K.sig_disposition(K.OpYes{}, K.FmtCli{}, K.KeyPasskey{}, False{}) == K.DispRefuse{} : K.SigDisposition}

law passkey_no_nonce_m:
  {K.sig_disposition(K.OpYes{}, K.FmtWeb{}, K.KeyPasskey{}, False{}) == K.DispRefuse{} : K.SigDisposition}

law passkey_web_yes_holds_m:
  {K.sig_disposition(K.OpYes{}, K.FmtWeb{}, K.KeyPasskey{}, True{}) == K.DispHold{} : K.SigDisposition}

law passkey_web_renew_holds_m:
  {K.sig_disposition(K.OpRenew{}, K.FmtWeb{}, K.KeyPasskey{}, True{}) == K.DispHold{} : K.SigDisposition}

law ssh_cli_direct_m:
  {K.sig_disposition(K.OpYes{}, K.FmtCli{}, K.KeySsh{}, False{}) == K.DispDirect{} : K.SigDisposition}

law min_delay_m:
  {K.effective_delay(0n) == 5000n : Nat}

law no_tty_shown_m:
  {K.mark_shown(K.HPending{10n, 5000n}, 20n, K.Disp{False{}, 10n, 20n}) == K.HPending{10n, 5000n} : K.HoldState}

law clipped_shown_m:
  {K.mark_shown(K.HPending{10n, 5000n}, 20n, K.Disp{True{}, 40n, 23n}) == K.HPending{10n, 5000n} : K.HoldState}

law receive_not_effective_m:
  {K.is_effective(K.receive(K.HNone{}, 10n, 5000n)) == False{} : Bool}

law commit_unshown_m:
  {K.is_effective(K.commit(K.HPending{10n, 5000n}, 9999n)) == False{} : Bool}

law commit_early_m:
  {K.is_effective(K.commit(K.HShown{10n, 5000n}, 5009n)) == False{} : Bool}

law commit_rollback_m:
  {K.elapsed_ok(99n, 100n, 0n) == False{} : Bool}

law commit_below_min_m:
  {K.is_effective(K.commit(K.HShown{10n, 100n}, 9999n)) == False{} : Bool}

law reopen_withdrawn_m:
  {K.is_withdrawn(K.receive(K.HWithdrawn{}, 10n, 5000n)) == True{} : Bool}

law withdraw_shown_m:
  {K.is_effective(K.commit(K.withdraw(K.HShown{10n, 5000n}), 9999n)) == False{} : Bool}

law restart_shown_m:
  {K.is_effective(K.commit(K.restart(K.HShown{10n, 5000n}), 9999n)) == False{} : Bool}
