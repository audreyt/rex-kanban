# SPDX-License-Identifier: CC0-1.0
import Base
import ./kernel.bend as K

law unattended_never_starts:
  for current: Bool
  for total: Nat
  for seen: Nat
  for fits: Bool
  {K.start_timer(False{}, current, total, seen, fits) == False{} : Bool}

law timer_requires_complete_view:
  for +current: Bool
  for +total: Nat
  for +seen: Nat
  for +fits: Bool
  for +pressed: Bool
  for started: {K.start_timer(pressed, current, total, seen, fits) == True{} : Bool}
  {Bool.and(current, Bool.and(fits, Nat.is_le(total, seen))) == True{} : Bool}

law no_clipping:
  for total: Nat
  for seen: Nat
  {K.complete(total, seen, False{}) == False{} : Bool}

law jump_does_not_advance:
  for +seen: Nat
  for +top: Nat
  for bottom: Nat
  for gap: {Nat.is_lt(seen, top) == True{} : Bool}
  {K.advance(seen, top, bottom) == seen : Nat}

law missed_line:
  for +xs: K.Windows
  for +i: Nat
  for +seen: Nat
  for before: {Nat.is_le(seen, i) == True{} : Bool}
  for missed: {K.includes(xs, i) == False{} : Bool}
  {Nat.is_le(K.coverage(xs, seen), i) == True{} : Bool}

law incomplete:
  for +total: Nat
  for +seen: Nat
  for short: {Nat.is_lt(seen, total) == True{} : Bool}
  {K.complete(total, seen, True{}) == False{} : Bool}

law every_drawn_line:
  for +xs: K.Windows
  for +seen: Nat
  for +i: Nat
  for +rows: +List<String>
  for fits: Bool
  for prior: {Nat.is_le(seen, i) == True{} : Bool}
  for inside: {Nat.is_lt(i, K.count_lines(rows)) == True{} : Bool}
  for missed: {K.includes(xs, i) == False{} : Bool}
  {K.can_confirm(xs, seen, rows, fits) == False{} : Bool}

law writer_namespace:
  for payload: String
  {K.allowed(K.space(payload, True{})) == False{} : Bool}

law writer_unaffected:
  for +ids: +List<K.Receipt>
  for +payload: String
  for +busy: Bool
  {K.writer_slot(K.Writer{payload}, ids, busy) == busy : Bool}

law clock_rollback:
  for +prior: Nat
  for +now: Nat
  for delta: Nat
  for backwards: {Nat.is_lt(now, prior) == True{} : Bool}
  {K.clock_ok(prior, now, delta) == False{} : Bool}

law sleep_gap:
  for prior: Nat
  for now: Nat
  for +delta: Nat
  for gap: {Nat.is_lt(2000n, delta) == True{} : Bool}
  {K.clock_ok(prior, now, delta) == False{} : Bool}

law one_live_target:
  {K.available(True{}, True{}) == False{} : Bool}

law cancel_every_copy:
  for xs: +List<Bool>
  {K.any_live(K.cancel_all(xs)) == False{} : Bool}

law cancel_leaves_other:
  for live: Bool
  {K.remains(live, False{}) == live : Bool}

law continuous_progress:
  for +seen: Nat
  for +bottom: Nat
  for forward: {Nat.is_le(seen, bottom) == True{} : Bool}
  {K.advance(seen, seen, bottom) == bottom : Nat}

law writer_only:
  for +id: String
  {K.same_receipt(K.External{id}, K.Writer{id}) == False{} : Bool}

law desktop_independent:
  for +d: Nat
  for p: Nat
  for other: Nat
  for +n: Nat
  {K.stream_slot(False{}, d, p, n) == K.stream_slot(False{}, d, other, n) : Bool}

law phone_independent:
  for +p: Nat
  for d: Nat
  for other: Nat
  for +n: Nat
  {K.stream_slot(True{}, d, p, n) == K.stream_slot(True{}, other, p, n) : Bool}

law shared_write_refused:
  for owner: Bool
  for group: Bool
  {K.trusted(owner, group, True{}) == False{} : Bool}

law foreign_refused:
  for group: Bool
  for world: Bool
  {K.trusted(False{}, group, world) == False{} : Bool}

law changed_signer_snapshot:
  for +prior: String
  for +live: String
  for different: {String.eq(prior, live) == False{} : Bool}
  for nonempty: {String.eq(live, "") == False{} : Bool}
  {K.sync_signers(prior, live) == True{} : Bool}

law removed_signer_snapshot:
  for +prior: String
  for nonempty: {String.eq(prior, "") == False{} : Bool}
  {K.sync_signers(prior, "") == True{} : Bool}

law no_implicit_tcp:
  for socket: Bool
  {K.phone_ready(socket, True{}) == False{} : Bool}

law choice_registers:
  for r: Bool
  for old: Bool
  {K.is_answer(True{}, r, old) == True{} : Bool}
