# What the checks mean

`kanban laws` verifies every file in the compiled-in `Evidence.manifest()`
(sources, compiled web assets, receipts, `.license` sidecars, and `.toml`
config) and walks `src/`, `core/`, `rules/`, `history/`, `flow/`, and `web/`
to reject any unlisted regular file or symlink (only self-generated
`src/evidence.bend` is excluded from its own hash list). `kanban web` refuses
to start if the installed evidence tree fails this check or contains foreign
Bun/Node config files (`bunfig.toml`, `package.json`, `tsconfig.json`,
`node_modules`, `.env*`). This detects drift or planted files, not a forged
executable. To re-run the provers, run `python3 verify.py replay`. To try
specific changes to real callers, run `python3 verify.py adapter`. A mapping
from each law to a test is an index, not evidence about every possible caller.

## Review, writers and clocks

[Review](rules/review/LAWS.bend) has 24 laws and two
[handwritten AnTT theorems](rules/review/clients/coverage.antt). `advance`
extends the prefix only when an unclipped window starts at or before its
end and extends beyond it. If a row was not in any reported window and
was not in the initial prefix, `missed` bounds the final prefix by its index.
`every_drawn_line` then rules out completion for an arbitrary list of lines
containing that row. This is about *reported* rows, not physical pixels.

| Contract | Boundary that still needs tests |
| --- | --- |
| `displayed_text_unique` in [BendTT](LAWS.bend) applies directly to `wrap_document` at any two widths. | `verified` decodes the actual framed rows and compares them with the signed text. A mismatch returns no rows, not an approvable view. A shared, nonempty accepted row list therefore determines one input string. This is not a proof of correct input selection, total rendering, glyph shape or UTF-8 decoding. |
| `unattended_never_starts` and `timer_requires_complete_view` constrain `start_timer` for every length. | The writer supplies the H event, terminal status, hold identifier, dimensions and coverage. The PTY test separately exercises the real event loop and withdrawal. A key is not proof of human presence. |
| `no_clipping`, `jump_does_not_advance`, `continuous_progress`, `incomplete`, `missed_line`, `every_drawn_line` constrain a sequence of windows. | The JS adapter relies on DOM rectangles and foreground status. The terminal relies on the reported size, cell widths and output writes; it excludes the header and the “more” row. Neither detects an obscuring window, missing font glyphs or inattention. |
| `one_live_target`, `cancel_every_copy`, `cancel_leaves_other` cover active flags and a matching target. | The real writer must derive the right operation and question, serialize admission, and retire all matching entries, including older duplicates. A new signature can start a new hold. |
| `writer_namespace`, `writer_only`, `writer_unaffected` protect membership of **one writer receipt** over any list of typed inputs. | The running parser classifies both inboxes by the reserved prefix. The tests also check position and content binding. This is not equality of the entire board: a legitimate job update changes it. Randomness, line formatting, persistence and the single writer lock are trusted. |
| `desktop_independent` and `phone_independent` isolate event-stream quotas. | The host counts streams by listener and credential. CPU, disk and the network are still shared. |
| `foreign_refused` and `shared_write_refused` constrain ownership and mode facts. | POSIX metadata, directory traversal, group membership, changes after a check, and proxy permissions are OS assumptions. |
| `changed_signer_snapshot` and `removed_signer_snapshot` cover changes and removal of the last signer, over arbitrary snapshot strings. | This is a decision to synchronize rule-line digests, not proof of actual display, identity or protection from the same account. |
| `no_implicit_tcp` rejects a configured phone port. | The operator must remove the old proxy rule and use the private socket. |
| `choice_registers` admits recognized choices as notes. | Localization, serialization, parsing and associating notes with prompts are tested separately. Notes are not decisions. |
| `clock_rollback` and `sleep_gap` reject the modeled discontinuities. | The writer samples both clocks. This cannot detect every short pause, gradual drift or a change entirely between samples. |

The strengthened `rules/answer_bound` compares two accepted snapshots:
their seal, revision and numerical digest must agree, and the asked and
current versions must agree. The caller separately compares the complete
digest strings. `different_seal` rejects any unequal seals independently
of all other inputs to `matches_view`. `writer_requires_lock` derives a
positive lock result and non-follower role from permission. Neither this
nor the separate follower law establishes OS lock exclusivity.

## What failed when we changed the board rules (`rules`)

Every row below links a decision in [the running kernel](rules/kernel.bend)
to a [general law](rules/LAWS.bend) or a
[closed counterexample](rules/MutantLaws.bend). Both the terminal writer
(`src/io_tui.bend`) and the web server (`web/actions.mjs` → `web/page/board.bend`)
call `matches_view` through `src/model.bend` (`match_view_str`) so card
revision and context SHA-256 binding share one proved predicate, and
`settled` enforces the 3-second post-change cooldown before `y` is accepted.

| What could go wrong | Bend check on the original | Changed rule → refuted law |
| --- | --- | --- |
| The plan changed after I read it. | `matches(2,2,2,41,42) == False` | `ignore-seal` → `changed_plan` |
| The underlying work moved on. | `matches(2,2,3,41,41) == False` | `ignore-update` → `changed_version` |
| The proposal's version differs. | `matches(2,3,2,41,41) == False` | `ignore-question` → `changed_question` |
| Card fields changed while reading. | `matches_view(2,2,2,41,41,3,4,9,9) == False` | `ignore-card-rev` → `changed_card_rev` |
| Context file changed while reading. | `matches_view(2,2,2,41,41,3,3,9,10) == False` | `ignore-context-digest` → `changed_context` |
| A keypress lands right after the question changes. | `settled(1200,1000,3000) == False` | `ignore-settle-cooldown` → `early_after_change` |
| Clock rollback bypasses the post-change cooldown. | `settled(999,1000,0) == False` | `ignore-settle-rollback` → `clock_before_change` |
| Startup ignores the lock result. | `writer(False,False) == False` | `no-writer-lock` → `no_lock` |
| An open question disappears from Needs you. | `waiting(False,True) == True` | `hide-question` → `hidden_question` |
| A new report gets filed as read. | `review(4,3) == True` | `reverse-unread` → `bury_update` |
| Equal timestamps swap rows. | `before(7,7) == True` | `flip-ties` → `tie` |
| Older news moves above newer news. | `before(8,7) == True` | `oldest-first` → `order` |
| A follower writes directly. | `to_ledger(True) == False` | `two-writers` → `second_writer` |
| Half a line advances the board. | `complete(6,True) == 5` | `read-torn-tail` → `torn_record` |
| An equal revision displaces the screen. | `advance(5,5) == False` | `replace-on-tie` → `equal_revision` |
| A click misses the last row. | `hit(4,5,5) == True` | `miss-last-row` → `bottom_edge` |
| The next row triggers this button. | `hit(4,5,6) == False` | `tap-next-row` → `below` |

[Rules proof and 30 cross-target cases](rules/receipts/general.json) ·
[17 refutations](rules/receipts/mutants.json).

## Channel non-interference and monotonic risk floors (`rules/channel`)

[The channel kernel](rules/channel/kernel.bend) defines a join-semilattice of
principals (`ChAgent <= ChOwner`), event admission (`admits`) covering
`EkWork`, `EkAnswerYes`, `EkAnswerNo`, `EkOwnerNote`, `EkSeen`, `EkDismiss`,
`EkStop`, and `EkGovern`, and monotonic risk floors (`RlLocal <= RlProtected <= RlUnknown`
via `effective_risk`). Its [18 source laws](rules/channel/LAWS.bend) and
[AnTT trace proof](rules/channel/clients/noninterference.antt) prove that no
sequence of agent-channel events can ever admit an owner note, answer, seen,
dismiss, stop, or governance event, and that an agent-supplied `--kind` can
never lower a board or card risk floor.

| Mistake | [Law](rules/channel/LAWS.bend) / [proof](rules/channel/clients/noninterference.antt) | [Mutation](rules/channel/mutants/mutations.json) → [witness](rules/channel/MutantLaws.bend) |
| --- | --- | --- |
| Let an agent submit `answer yes` or `no` through `inbox` | `admits_exact`, `agent_trace_noninterference` | `agent-answers-yes`, `agent-answers-no` |
| Let an agent forge an owner `note` | `noninterference_erase_agent` | `agent-forges-note` |
| Let an agent mark reports read (`seen`/`seen_if`), dismiss, or stop | `noninterference_erase_agent` | `agent-marks-seen`, `agent-dismisses`, `agent-stops` |
| Let an agent emit governance events | `admits_exact` | `agent-governs` |
| Invert `ChAgent <= ChOwner` or bypass `admits` | `leq_antisym`, `agent_step_noop` | `invert-clearance`, `bypass-admits` |
| Let agent `--kind local` lower a protected board or card floor | `agent_cannot_lower_board_floor`, `agent_cannot_lower_card_floor`, `protected_board_requires_sig`, `protected_card_requires_sig` | `drop-board-floor`, `drop-card-floor`, `local-skips-protected` |

[Channel proof and 32 cross-target cases](rules/channel/receipts/general.json) ·
[11 refutations](rules/channel/receipts/mutants.json).

## Single passkey door and delayed writer confirmation (`rules/hold`)

[The hold kernel](rules/hold/kernel.bend) unifies two decisions in one proved
core:

1. **Single signed-request admission (`sig_disposition`):** every `yes`,
   `renew`, `resume`, or `reset-clock` signed by a web passkey (`KeyPasskey`)
   is recorded **only** by way of the hold (`DispHold`) and **only** from the
   web format (`FmtWeb`) with a nonce issued by the running server
   (`server_nonce = True`). Passkey signatures over the CLI format (`FmtCli`)
   are always refused (`passkey_cli_always_refused`); CLI format is for plain
   SSH keys (`KeySsh`) only (`ssh_cli_direct`).
2. **Delayed writer hold state machine (`HoldState` + `DisplayWitness` + `min_hold_ms`):**
   every held request clamps its delay to at least `min_hold_ms() = 5000 ms`
   (`KANBAN_HOLD_MS=0` clamps to `5000 ms` and never disables the hold), can
   transition from `HPending` to `HShown` only when `display_complete` holds
   (`has_tty = True`, `total_lines > 0`, `total_lines <= bottom_shown`), and
   treats withdrawal or writer restart as absorbing (`HWithdrawn`).

Its [22 source laws](rules/hold/LAWS.bend) and
[16 AnTT history theorems](rules/hold/clients/history.antt) prove over all
histories (`HoldTrace`) that no passkey sensitive action skips the hold, no
unshown or screenless or clipped hold ever becomes effective, no hold commits
before `max(requested, 5000 ms)` after display, and withdrawal/restart is final.

| Mistake | [Law](rules/hold/LAWS.bend) / [history](rules/hold/clients/history.antt) | [Mutation](rules/hold/mutants/mutations.json) → [witness](rules/hold/MutantLaws.bend) |
| --- | --- | --- |
| Accept a passkey over CLI text format (bypassing hold) | `passkey_cli_always_refused`, `passkey_sensitive_never_direct` | `passkey-cli-direct` → `passkey_cli_refused_m` |
| Skip the hold for a web passkey `yes`/`renew`/`resume`/`reset-clock` | `passkey_web_sensitive_holds`, `passkey_sensitive_never_direct` | `passkey-web-skip-hold` → `passkey_web_holds_m` |
| Accept a web-format signature without a live server nonce | `passkey_without_nonce_refused`, `web_without_nonce_refused` | `web-without-nonce` → `web_nonce_required_m` |
| Allow `KANBAN_HOLD_MS=0` (below 5000 ms) to disable the hold | `min_delay_enforced`, `commit_below_min_delay_denied` | `drop-min-hold-floor`, `ignore-min-delay-on-commit` |
| Mark a hold shown without a real TTY or with clipped lines | `no_tty_never_shown`, `clipped_never_shown` | `ignore-tty-witness`, `ignore-scroll-witness` |
| Make a received approval effective immediately or before shown | `receive_not_effective`, `commit_unshown_denied`, `unshown_trace_never_effective` | `receive-immediate`, `commit-unshown` |
| Commit before the full hold delay or across clock rollback | `commit_before_delay_denied`, `effective_implies_full_delay` | `commit-early`, `skip-elapsed-check`, `commit-clock-rollback` |
| Re-open a withdrawn hold or keep a hold alive across restart | `withdrawn_is_final`, `withdraw_shown_final`, `restart_shown_final` | `reopen-withdrawn`, `ignore-withdraw-shown`, `keep-shown-on-restart` |

`due_despite_waiting` and `never_early_on_tick` check the selected acknowledged
hold against the supplied clock and minimum delay, with or without another
pending request. This is not a guarantee of scheduling or elapsed real time.
`tests/due.bend` exercises the writer's dispatch and actual renewal state:
one tick before the deadline, then at the deadline while a second hold waits.
The writer still revalidates the request before committing.

[Hold proof and 34 cross-target cases](rules/hold/receipts/general.json) ·
[17 refutations](rules/hold/receipts/mutants.json).

## Web passkey gate (`web/gate`)

The optional web server imports the compiled WebAssembly build of
[the gate kernel](web/gate/kernel.bend) through [gate.mjs](web/gate/gate.mjs).
The laws cover the model inputs, not the bytes or the JS code that prepares
them. Its [17 source laws](web/gate/LAWS.bend) and
[29 AnTT history theorems](web/gate/clients/history.antt) cover:

- session lifetime, idle timeout, clock rollback, and key revocation (`admit`, `expired_forbids_later`),
- single-use invite role masks (`invite_ok`, `spend_role`),
- stopped/expired approval signing guard (`may_sign_answer`),
- bounded, deadline-pruned, strictly-monotonic-ID challenge pools (`DualPool`) used for owner approvals and invite registrations (`pool_size_bounded`, `forgotten_stays_absent`, `one_use`, `restart_denies_old_live`, `stranger_pool_isolated`), and
- raw WebAuthn assertion flag and trailing-byte validation (`flags_ok`, `ext_ok`, `webauthn_flags_valid`).

| Mistake | [Law](web/gate/LAWS.bend) / [history](web/gate/clients/history.antt) | [Mutation](web/gate/mutants/mutations.json) → [witness](web/gate/MutantLaws.bend) |
| --- | --- | --- |
| Accept a used or forgotten challenge twice | `one_use`, `forgotten_stays_absent`, `unissued_denied` | `skip-remove-on-take`, `reuse-next-id`, `accept-unissued` |
| Let stranger floods grow memory past `cap` or hit owner pool | `pool_size_bounded`, `stranger_pool_isolated` | `drop-trim-cap`, `mix-stranger-into-owner` |
| Keep live challenges usable after restart or revocation | `restart_denies_old_live` | `keep-entries-on-restart` |
| Accept a challenge for another purpose, board, nonce, or after expiry | `live_challenge_exact`, `expired_forbids_later` | `ignore-purpose`, `ignore-board`, `ignore-nonce`, `ignore-ttl` |
| Admit a session whose passkey was deleted or expired | `removed_key_denied`, `session_exact` | `ignore-removed-key`, `extend-deadline`, `ignore-clock-rollback` |
| Reuse a spent single-use invite role | `invite_role_spent`, `invite_other_role_kept` | `reuse-invite-role` |
| Approve on a stopped or expired board | `sign_answer_exact` | `sign-while-stopped`, `sign-after-sunset` |
| Accept WebAuthn assertion missing UP/UV or with AT/trailing mismatch | `finger_required`, `flags_exact`, `ext_exact` | `ignore-user-presence`, `ignore-user-verification`, `accept-attested-data`, `accept-trailing-without-ed` |

[Gate proof and 38 cross-target cases](web/gate/receipts/general.json) ·
[19 refutations](web/gate/receipts/mutants.json).
`live_challenge_exact` means equality of the model's **numbers** for the
approval and enrollment pools. `gate.mjs` maps string values to 31-bit
hashes plus one. Numeric equality alone cannot establish string equality.
JS maps associate request identifiers with pool slots and keep metadata.
`account.mjs` checks the original board, purpose and nonce strings as well:
the browser returns the nonce from the reviewed words; enrollment returns
the issued request identifier. JS also checks the WebAuthn challenge.

Login is separate: JS issues HMAC challenges, checks their age and uses
`spentLogins` for replay tracking after verification. Those checks and the
JS maps are not proved by `live_challenge_exact`. The pool limits do not
guarantee CPU or network availability. JS prepares the inputs passed to Wasm;
the native writer independently re-checks WebAuthn UV flags, live origin
(`src/webauthn_sig.bend`), server liveness/nonce, and OpenSSH signatures
against `allowed_signers`.

## Web flow, chart and lane rules (`flow`)

The web page shares [the flow kernel](flow/kernel.bend) for lane ordering,
snapshot freshness, 24-hour WIP balance and prerequisite readiness.
[model-agreement.bend](flow/model-agreement.bend) proves in BendTT that its
lane rule agrees with the native model in `src/model.bend`. Its three client
proofs verify [Little's law on finite ticks](flow/clients/little.antt),
[card preservation under sorting](flow/clients/permutation.antt) and
[progress under finished dependencies](flow/clients/progress.antt).

| Mistake | [Law](flow/LAWS.bend) | [Mutation](flow/mutants/mutations.json) → [witness](flow/MutantLaws.bend) |
| --- | --- | --- |
| Hide an open question on a completed card | `waiting_wins` | `hide-waiting` → `waits_even_when_done` |
| Lose a working card while partitioning lanes | `counts_exact` | `drop-working-card` → `working_card_not_lost` |
| Reverse cards with equal wait timestamps | `stable_ties` | `reverse-equal-waits` → `tie_order` |
| Count a card as active on the tick it leaves | `inside_step` | `close-stay-one-tick-late` → `leave_not_occupied` |
| Subtract net WIP and hide simultaneous handoffs | `wip_balance` | `net-wip-hides-handoff` → `handoff_counts_both` |
| Include work time before the 24 h window starts | `area_exact` | `ignore-window-start` → `clipped_not_whole` |
| Treat a future timestamp as a live snapshot | `clock_before_snapshot` | `accept-future-snapshot` → `not_live_from_future` |
| Hide an unfinished dependency edge | `blockers_exact` | `hide-unfinished-edge` → `actual_blocker` |
| Drop WIP area between sample ticks | `finite_little` | `lose-between-sample-area` → `nonzero_between_samples` |
| Treat a missing prerequisite card as finished | `assessment_exact` | `pretend-missing-card-is-done` → `missing_key_blocks` |

[Flow proof and 87 cross-target cases](flow/receipts/general.json) ·
[Ten refutations](flow/receipts/mutants.json).

## A retry after other events (`history`)

An event ID selects a bucket. The [membership test](history/kernel.bend)
then compares the full ID. The [history laws](history/LAWS.bend) say that
adding a new ID cannot erase an old match. The
[inbox replay law](LAWS.bend) uses that result inside the full ledger fold:
after the writer records the event, intervening lines cannot make the same
request pending again.

| Mistake | [Witness in Bend](history/MutantLaws.bend) | [Mutant](history/mutants/mutations.json) |
| --- | --- | --- |
| Skip the first delivery | `first_delivery` | `suppress-first` |
| Reapply an older request after a newer one | `replay_behind_newer` | `forget-older` |
| Treat the first ID in a bucket as a match for every ID | `unseen_in_bucket` | `bucket-is-identity` |

[History proof and eight probe cases](history/receipts/general.json) ·
[Three refutations](history/receipts/mutants.json).

## What did I read? (`flow/attention`)

The [attention kernel](flow/attention/kernel.bend) separates a revision from
the wall clock. Two reports can have the same timestamp; the second still
increments the revision. When a follower or browser opens an old report, the
writer checks the version immediately before appending. A stale read cannot
hide a new report. On replay, an already recorded event still occupies a
physical line but leaves the folded state unchanged. The
[BendTT bridge](flow/attention/bridge.bend) checks those two statements on
the real writer and fold.

| Mistake | [Law](flow/attention/LAWS.bend) | [Mutation](flow/attention/mutants/mutations.json) → [witness](flow/attention/MutantLaws.bend) |
| --- | --- | --- |
| Hide a new report with an old read | `later_unread` | `accept-older-ack` → `intervening_report` |
| Reuse the revision for another update | `next_unread` | `coalesce-updates` → `same_tick` |
| Apply a recorded row again | `replay_skipped` | `restart-on-replay` → `restored_receipt` |
| Accept a different key at the same position | `tap_exact` | `approve-by-position` → `different_row` |
| Use refreshed text for a captured gesture | `tap_exact` | `use-refreshed-button` → `refreshed_under_finger` |
| Treat unobserved time as zero | `gap_unknown` | `plot-gap-as-zero` → `missing_is_not_zero` |
| Call partial observation complete | `outside_right` | `sample-past-disconnect` → `partial_is_not_whole` |

[Proof and 19 cases](flow/attention/receipts/general.json) ·
[Seven refutations](flow/attention/receipts/mutants.json).

## What can go first? (`flow/trace`)

Both the [terminal adapter](src/wait_path.bend) and the web view interpret
`@after` through [the path kernel](flow/trace/kernel.bend). The
[laws](flow/trace/LAWS.bend) and [client proof](flow/trace/clients/path.antt)
check each edge against the original directory and show that a cycle ends on
a key already on the path.

| Mistake | [Mutation](flow/trace/mutants/mutations.json) | [Counterexample](flow/trace/MutantLaws.bend) |
| --- | --- | --- |
| Call a cycle a missing card | `report-visited-card-as-missing` | `closes_mutual_wait`: 1 → 2 → 1 |
| Say a missing prerequisite is ready | `treat-dangling-key-as-actionable` | `names_missing_key`: 1 → 7 |
| Return the last key but lose how to reach it | `drop-route-to-action` | `path_to_action`: 1 → 2 → 3 |

[Proof and 18 cases](flow/trace/receipts/general.json) ·
[Three refutations](flow/trace/receipts/mutants.json).

## Adapter-mutation coupling (`adapter-mutants.json`)

A kernel law is vacuous if its caller ignores the return value, falls back
after a clean stop, or reads a signature from an untrusted file.
[adapter-mutants.json](adapter-mutants.json) maps every one of the 150 source
laws across all nine kernels to a named mutation of a real adapter
(`src/*.bend`, `src/native.c`, `web/page/board.bend`, `flow/*.mjs`,
`web/*.mjs`). `python3 verify.py check` fails if any kernel law lacks an
adapter mutant, and `python3 verify.py adapter` mutates temporary copies of
each real adapter and requires [adapter-check.bend](adapter-check.bend) or
[adapter-check.mjs](adapter-check.mjs) (including a real compiled C probe over
`src/native.c`) to reject all 69 mutations. Two reproduce the scheduler
decisions in the hold kernel; the separate two-hold IO check tests actual
dispatch. `adapter-feed-stored-nonce` substitutes server state for the
client value. A Bend compilation error is
not an accepted refutation. New probes also require the named failure.

In particular, the three Class-1 planted faults are caught as follows:

1. **Hold skipped for one format:** refuted BOTH by core laws in `rules/hold`
   (`passkey-cli-direct` → `passkey_cli_refused_m`, `passkey-web-skip-hold` →
   `passkey_web_holds_m`) AND by real-adapter checks (`adapter-delivery-skip-hold-for-cli-passkey`
   and `adapter-delivery-direct-bound-web-yes` in `adapter-check.bend`).
2. **Origin check loosened after a stop (or TLS fallback to `http:`):** caught
   by real-adapter checks (`adapter-webauthn-fallback-origin-after-stop` and
   `adapter-webauthn-tls-fallback-http` in `adapter-check.bend`, backed by
   BendTT law `webauthn_sig_requires_nonempty_origin`).
3. **`inbox` accepted as a signature file:** caught by a real-adapter C check
   (`adapter-native-accept-inbox-as-sig` mutating `src/native.c`
   `kb_read_sig_path_impl`, caught by `adapter-check.mjs native_sig_dir`).

## Where the formal proof ends and real-screen testing begins

Formal proofs check pure mathematical models:

- `rules/kernel.bend` proves `settled(now, changed_at, settle_ms)` blocks
  approvals during the 3-second cooldown; BendTT proves
  `tui_cooling_blocks_approve` and `tui_yes_requires_full_view`. The latter
  only checks the bottom, not the prefix; the review theorem covers the prefix.
- `rules/hold/kernel.bend` proves `display_complete(Disp{has_tty, total_lines, bottom_shown})`
  blocks `mark_shown` whenever `has_tty == False` or `bottom_shown < total_lines`,
  and AnTT proves `unshown_trace_never_effective`.

**A formal core cannot prove that a real human actually looked at the screen.**
Specifically, formal proofs stop at the boundary where:

- the OS reports `isatty(STDOUT_FILENO)` and terminal dimensions (`ioctl`
  `TIOCGWINSZ`),
- a real terminal emulator renders wrapped lines and scrolling keys
  (`j`/`k`/`Space`/`PgDn`/`G`) without hiding the hold text on an 80×24 pane,
- a real browser lays out `.agent-box`, `.agent-context`, `.review`,
  `.hold-sign-text`, and cooldown buttons without CSS clipping or overlap, and
- a human reads confusable Unicode or agent-written wording on screen.

Real PTY and browser tests can sample these interfaces but cannot establish
these properties in every environment.

## Scope

**Proved.** Across nine b2r kernels (`rules`, `rules/channel`, `rules/hold`, `rules/review`,
`history`, `flow`, `flow/attention`, `flow/trace`, `web/gate`), AnTT checks
150 source law statements plus 93 client theorems and refutes 103 named
kernel mutations on concrete witnesses. BendTT separately checks the 76
terminal laws in `LAWS.bend` (`PROOF.bend`) — including 21-field
`sign_text_view_injective` (the v3 field encoding, not a v4 proof), `read_nat_48_rejects_overflow`,
`boot_rejects_signed`, `boot_rejects_answer`, `board_id_immutable`,
`inbox_never_admits_owner_note`, `inbox_never_admits_answer`,
`inbox_never_admits_seen`, `inbox_never_admits_dismiss`,
`inbox_never_admits_withdraw`, `inbox_never_admits_stop`,
`inbox_never_admits_hold_start`, `inbox_never_admits_hold_shown`,
`inbox_never_admits_hold_commit`, `visible_no_hidden`,
`tui_yes_requires_full_view`, `tui_cooling_blocks_approve`,
`answer_refuses_version_drift`, `webauthn_sig_requires_uv`,
`webauthn_sig_requires_origin`, `webauthn_sig_requires_nonempty_origin`, and
`bound_web_{yes,renew,resume,clock_reset}_never_direct` — plus
`flow/attention/bridge.bend` and `flow/model-agreement.bend`.

**Tested.** Native Bend, Rust and WebAssembly agree on 296 finite probe cases;
`verify.py adapter` refutes all 69 named mutations (including compiled C
native checks). Real PTY and Chromium tests exercise the screen boundary above.

**Not proved.** Rattle machine-code verification did not run. The C, Rust,
Bend and Bun runtimes, browser WebAuthn, OS filesystem and socket locking,
OpenSSH verification, wall clock, any local TLS CA, and any external reverse
proxy are outside the proofs. See [OUTSIDE.md](OUTSIDE.md) and
[SECURITY.md](SECURITY.md).

<!-- SPDX-License-Identifier: CC0-1.0 -->
