# rex-kanban — changes since 0.2.0

* Any unreadable ledger line now fails closed instead of being silently
  skipped: the board stops (`stopped=1`), increments `bad`, records the
  first damaged `stop_line`, preserves open questions while blocking
  approvals, and shows a `LEDGER DAMAGE` banner on the terminal screen.
  Eight Bend laws replace the former `unreadable_leaves_state` law.
* Unsigned `stop`, `dismiss` and `withdraw` CLI commands without
  `--owner` are now refused immediately (`requires --owner`, exit 1, zero
  inbox rows written) instead of returning success and being dropped by
  the inbox gate. Nine Bend laws and an adapter mutant
  (`adapter-cli-route-unsigned-accepts-stop`) enforce the routing.

# rex-kanban 0.2.0

## Changes since the previous candidate

* A request waiting for H no longer stalls an earlier, acknowledged request.
  It still cannot make that request take effect early.
* Phone offline files now use the current edition. Reopen the phone page
  online after upgrading. Refresh any open desktop tab before approving.
* Inbox lines can contain up to 1 MiB before the newline. The writer skips
  a longer line, records one refusal and continues with the next line.
* `kanban status` escapes spaces and equals signs in names. A name stays
  in its field. Approval now compares the nonce returned by the page.
* See `SECURITY.md` for limits on clock accuracy, card names in the list,
  same-account changes and what the ledger records.

## Earlier changes since 0.1.0

* `sign-text` now shows a checked preview on a terminal. Redirect it to
  a regular file or pipe for the actual signing bytes. A `>` row continues
  the previous row. `~s` counts spaces, `~n` counts escaped line breaks,
  and `~u` gives a decimal character code. Only the board draws `[END]`.
* Read the whole web approval on the writer terminal and press **H** to
  start the timer, even when the document fits. Press **x** to withdraw.
  After H the timer can complete without another key.
* The list keeps your selection by card. Check the selection again after
  an update. Missing card keys or question numbers now fail before posting.
  A closed question can no longer generate a signing document.
* Stop the old web service as well as the writer before upgrading. The
  installer checks both locks and reports the SHA-256 of `kanban.c`.

* Read the whole question and attachment before deciding. Long lines wrap.
  Jumping to the bottom no longer counts as seeing the middle. The final
  web dialog includes the one-time code and expiry before the passkey prompt.
* One pending approval per target. Withdrawing it also cancels older active
  copies. A clock jump or a long pause can require a fresh signature.
* The writer reserves its own event names. If it cannot record a new step,
  it stops rather than silently repeating it.
* Phone and desktop get separate live-update slots. If slots fill, the page
  can ask for a fresh copy. English and Chinese choices appear as notes,
  never as approvals.
* The terminal and desktop show fingerprints of signer rules. An ordinary
  SSH key can still approve immediately. Keep untrusted workers under a
  separate account.

**Before upgrading:** stop the writer and web server, save a private backup,
and remove the old phone proxy rule. Use the private `web/phone.sock` instead
of `phonePort`. Check board and file permissions. Read and sign outstanding
answers again: v4 includes the attachment itself, so protect the ledger like
the original document. For steps see [README.md](README.md) and
[SECURITY.md](SECURITY.md).

**Known limits.** Login options still list credential identifiers, which
another local process can see. These are not private keys. Older enrollments
did not require discoverable credentials, so removing the list could lock
out existing users. Text can still mislead, and fonts can make distinct
characters look alike. Ordinary SSH signatures still skip the delay.
The installer can detect the old server only if it holds the board's
`web/server.lock`; always stop older services manually.

<!-- SPDX-License-Identifier: CC0-1.0 -->
