# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law absent_up:
  {K.webauthn_flags_valid(4n, False{}) == False{} : Bool}

law absent_uv:
  {K.webauthn_flags_valid(1n, False{}) == False{} : Bool}

law attested_bit:
  {K.webauthn_flags_valid(69n, False{}) == False{} : Bool}

law trailing_without_ed:
  {K.webauthn_flags_valid(5n, True{}) == False{} : Bool}

law at_expiry:
  {K.accepts(K.Live{3n, 1n, 9n, 2n}, 3n, 1n, 9n, 3n, 1n) == False{} : Bool}

law removed_key_session:
  {K.admit(10n, 2n, 5n, 100n, 50n, False{}) == False{} : Bool}

law before_start:
  {K.invite_ok(1n, 2n, 10n, K.InvMask{True{}, True{}}, K.RoleLogin{}) == False{} : Bool}

law second_role_enrol:
  {K.invite_ok(3n, 2n, 10n, K.spend_role(K.InvMask{True{}, True{}}, K.RoleLogin{}), K.RoleLogin{}) == False{} : Bool}

law other_board:
  {K.accepts(K.Live{3n, 1n, 9n, 2n}, 4n, 1n, 9n, 2n, 1n) == False{} : Bool}

law other_purpose:
  {K.accepts(K.Live{3n, 1n, 9n, 2n}, 3n, 2n, 9n, 2n, 1n) == False{} : Bool}

law wrong_nonce:
  {K.accepts(K.Live{3n, 1n, 9n, 2n}, 3n, 1n, 10n, 2n, 1n) == False{} : Bool}

law survives_restart:
  {K.lookup(K.pool_entries(K.restart_pool(K.mint_pool(K.empty_pool(), 3n, 1n, 9n, 2n, 10n, 4n))), 1n) == K.Unissued{} : K.Slot}

law second_use:
  {K.accepted_of_take(K.take_pool(K.pool_of_take(K.take_pool(K.mint_pool(K.empty_pool(), 3n, 1n, 9n, 2n, 10n, 4n), 1n, 3n, 1n, 9n, 2n, 10n)), 1n, 3n, 1n, 9n, 2n, 10n)) == False{} : Bool}

law stranger_isolated:
  {K.lookup(K.pool_entries(K.owners_of(K.mint_stranger(K.empty_dual(), 3n, 1n, 9n, 2n, 10n, 4n))), 1n) == K.Unissued{} : K.Slot}

law pool_exceeds_cap:
  {Nat.is_le(K.entries_len(K.pool_entries(K.mint_pool(K.mint_pool(K.empty_pool(), 3n, 1n, 9n, 2n, 10n, 1n), 3n, 1n, 10n, 3n, 10n, 1n))), 1n) == True{} : Bool}

law expired_not_pruned:
  {K.entries_len(K.prune(K.Entry{1n, 3n, 1n, 9n, 2n, K.Empty{}}, 12n, 10n)) == 0n : Nat}

law id_reused_after_mint:
  {Nat.is_lt(1n, K.pool_next(K.mint_pool(K.empty_pool(), 3n, 1n, 9n, 2n, 10n, 4n))) == True{} : Bool}

law stopped_board_sign:
  {K.may_sign_answer(True{}, 5n, 5n, 10n) == False{} : Bool}

law expired_board_sign:
  {K.may_sign_answer(False{}, 10n, 5n, 10n) == False{} : Bool}
