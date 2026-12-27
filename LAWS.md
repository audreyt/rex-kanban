# What the checks mean

`kanban laws` reads the evidence installed with this program, or the
checkout when run from its root. `kanban laws DIRECTORY` selects a tree
explicitly. Only files on the compiled-in checklist are checked: a missing
or changed entry fails, but edits to the checklist source (`src/evidence.bend`)
or the `*.license` sidecars do not. This detects drift, not a forged executable.
It does not invoke a prover. To do that, run `python3 verify.py replay`.

## What failed when we changed the rules

Every row below links a decision in [the running kernel](rules/kernel.bend)
to a [general law](rules/LAWS.bend) or a
[closed counterexample](rules/MutantLaws.bend). The
[mutation plan](rules/mutants/mutations.json) changes one expression per run.
The [original receipt](rules/receipts/general.json) records native, Rust and
Wasm answers. The [mutation receipt](rules/receipts/mutants.json) records
each refutation. The closed checks are not extra general theorems.

| What could go wrong | Bend check on the original | Changed rule → refuted law |
| --- | --- | --- |
| The plan changed after I read it. | `matches(2,2,2,41,42) == False` | `ignore-seal` → `changed_plan` |
| The underlying work moved on. | `matches(2,2,3,41,41) == False` | `ignore-update` → `changed_version` |
| The proposal's version differs. | `matches(2,3,2,41,41) == False` | `ignore-question` → `changed_question` |
| An open question disappears from Needs you. | `waiting(False,True) == True` | `hide-question` → `hidden_question` |
| A new report gets filed as read. | `review(4,3) == True` | `reverse-unread` → `bury_update` |
| Equal timestamps swap rows. | `before(7,7) == True` | `flip-ties` → `tie` |
| Older news moves above newer news. | `before(8,7) == True` | `oldest-first` → `order` |
| A follower writes directly. | `to_ledger(True) == False` | `two-writers` → `second_writer` |
| Half a line advances the board. | `complete(6,True) == 5` | `read-torn-tail` → `torn_record` |
| An equal revision displaces the screen. | `advance(5,5) == False` | `replace-on-tie` → `equal_revision` |
| A click misses the last row. | `hit(4,5,5) == True` | `miss-last-row` → `bottom_edge` |
| The next row triggers this button. | `hit(4,5,6) == False` | `tap-next-row` → `below` |

The table abbreviates constructors and literals. Read the exact `law`
statements in the linked files. The first three compare supplied version,
question version, current version, displayed seal and stored seal, in that
order. A match is necessary, not sufficient to authorize an action. The
terminal dispatches on mouse press, not a later release.

## A retry after other events

An event ID selects a bucket. The [membership test](history/kernel.bend)
then compares the full ID. The [history laws](history/LAWS.bend) say that
adding a new ID cannot erase an old match. The
[inbox replay law](LAWS.bend) uses that result inside the full ledger fold:
after the writer records the event, intervening lines cannot make the same
request pending again. This is not a promise about external side effects.

| Mistake | [Witness in Bend](history/MutantLaws.bend) | [Mutant](history/mutants/mutations.json) |
| --- | --- | --- |
| Skip the first delivery | `first_delivery` | `suppress-first` |
| Reapply an older request after a newer one | `replay_behind_newer` | `forget-older` |
| Treat the first ID in a bucket as a match for every ID | `unseen_in_bucket` | `bucket-is-identity` |

[History proof and eight probe cases](history/receipts/general.json) ·
[Three refutations](history/receipts/mutants.json). The
[probe](history/probe.bend) constructs small lists. The AnTT proof is
about the lookup, not the probe.

## What did I read?

The [attention kernel](flow/attention/kernel.bend) separates a revision from
the wall clock. Two reports can have the same timestamp. The second still
increments the revision. When a follower opens the old report, the writer
checks the version in its queue immediately before appending. A stale read
cannot hide the new report. On replay, an event that was already recorded
still takes up a physical line but leaves the folded application unchanged.
The [BendTT bridge](flow/attention/bridge.bend) checks those two statements
on the writer and real fold, not just on flags.

| Mistake | [Law](flow/attention/LAWS.bend) | [Mutation](flow/attention/mutants/mutations.json) → [witness](flow/attention/MutantLaws.bend) |
| --- | --- | --- |
| Hide a new report with an old read | `later_unread` | `accept-older-ack` → `intervening_report` |
| Reuse the revision for another update | `next_unread` | `coalesce-updates` → `same_tick` |
| Apply a recorded row again | `replay_skipped` | `restart-on-replay` → `restored_receipt` |
| Accept a different key at the same position | `tap_exact` | `approve-by-position` → `different_row` |
| Use refreshed text for a captured gesture | `tap_exact` | `use-refreshed-button` → `refreshed_under_finger` |
| Treat unobserved time as zero | `gap_unknown` | `plot-gap-as-zero` → `missing_is_not_zero` |
| Call partial observation complete | `outside_right` | `sample-past-disconnect` → `partial_is_not_whole` |

[Proof and cases](flow/attention/receipts/general.json) ·
[Refutations](flow/attention/receipts/mutants.json).
The last four rows are checks on shared definitions, not a claim about
terminal gesture delivery or a history chart. The terminal has no chart.
It uses the drawn hit map on press. Its own tap proofs are in `LAWS.bend`.

## What can go first?

The [terminal adapter](src/wait_path.bend) interprets `@after`, interns
exact keys and builds a directory for the [path kernel](flow/trace/kernel.bend).
The [laws](flow/trace/LAWS.bend) say erasing a visited key preserves other
lookups, consumes a leaf and leaves enough steps to finish. The
[client proof](flow/trace/clients/path.antt) checks each edge against the
original directory and shows that a cycle ends on a key already on the path.
Directory construction and text rendering are tested, not proved.

| Mistake | [Mutation](flow/trace/mutants/mutations.json) | [Counterexample](flow/trace/MutantLaws.bend) |
| --- | --- | --- |
| Call a cycle a missing card | `report-visited-card-as-missing` | `closes_mutual_wait`: 1 → 2 → 1 |
| Say a missing prerequisite is ready | `treat-dangling-key-as-actionable` | `names_missing_key`: 1 → 7 |
| Return the last key but lose how to reach it | `drop-route-to-action` | `path_to_action`: 1 → 2 → 3 |

[Proof and cases](flow/trace/receipts/general.json) ·
[Refutations](flow/trace/receipts/mutants.json).
The three bound client declarations are counted once, not as extra laws.
The 27 source laws across four general receipts include closed checks.
The 25 mutation witnesses are reported separately.

## Scope

**Proved.** `bend PROOF.bend --verdict` checks the 47 claims in `LAWS.bend`
against the included pure definitions. These cover record round trips and
single lines, folding a suffix, skipping unreadable records, control-free
frames, hit tests and row height, scroll bounds, answer gates, status
priority, clock rules, signature text, replay, prefix delivery, follower
effects and snapshot selection. `src/proof_frame.bend` proves frame cleanliness
for either language. File-slice laws describe pure functions; this edition has
no transfer command. A signature requirement constrains the *verified bit*
in the model. It doesn't prove the verifier or make editable files authentic.

`src/proof_frame.bend` also checks accepted, refused and pending notices.
An answer attempt is not a success receipt. These auxiliary checks are
not extra laws in the count of 47.

**Tested, not proved.** List and detail rendering, lane membership and
order, question identity and actions, locale selection, terminal sizes,
OSC status, local signing and the install flow are integration checks.
Clean frames do not cover CLI output. Run `sh test-install.sh` to exercise
the existing-link guard. This is not the full integration suite.
To regenerate the native source with Bend 2.0.41, run
`bend kanban.bend -o rebuilt.c` here. The packaged C consolidates the
two inline C license labels into one combined file header.
To recheck the proofs use a locally installed BendTT verifier.

**Trusted.** The original proposal and risk label, the only writer, the local
account and files, the clock, advisory locks, the OS and its utilities,
OpenSSH, Rex, terminal cell widths, code generation, verifier translation and
compilation. Don't let untrusted processes write this directory. A recorded
yes is not evidence of the external task's execution. There is no claim of
crash-proof storage, exact Unicode width, or a verified executable.

<!-- SPDX-License-Identifier: CC0-1.0 -->
