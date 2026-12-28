# What an approval means

The hold covers web approvals, not ordinary SSH signatures submitted on the
CLI or a local terminal decision. A process with your account can add its own
key to `allowed_signers` and approve immediately. Fingerprints are a notice,
not a barrier. The board records decisions; it cannot make an agent obey them.

## Read first

An answer now includes the attachment itself, not just a digest. Treat the
ledger, the terminal, `sign-text` output, backups and any shared ledger as
containing that text. Do not put secrets in an attachment. Use UTF-8 text
without NUL, at most 1 MiB. Missing context differs from an empty file.
Reopen and read again if the view changes or the approval expires.

Treat worker text as a quotation, not as the board's controls. Spacing,
look-alike letters and ordinary words can mislead. Read the entire framed
document from `[BEGIN]` to `[END]`. Rows start with `|` or a continuation
`>` and end with `|`. Brackets and the markers themselves appear as
decimal `~u` codes. `~s` counts spaces, `~n` counts escaped line breaks
and `~b` counts consecutive literal line breaks. UTC hints outside the
frame do not replace the signed milliseconds. Warnings cannot detect
every misleading phrase or similar-looking glyph.

`kanban sign-text` checks the output descriptor regardless of stdin.
A terminal receives a preview, not bytes to sign. A regular file or pipe
gets the exact document, which may contain raw controls. Do not display
the redirected stream with a terminal or pager that interprets controls.
Do not assume separate invocations use the same data. Protect the file
you sign and recheck if the card changed. Closed questions have no new
signing document.

The v4 document includes the board, question and version, decision, card
fields and revision, escaped context, its SHA-256, nonce and expiry. The web
confirmation shows the issued words before asking for a passkey. The native
writer reconstructs the words from board data. Both screens use the same
text and progress rules. They wrap text, show control characters visibly,
and count continuous windows from the top. A jump past an unseen section
does not count. The terminal uses the same buffer for accounting and output;
the browser measures its text rectangles. This does not verify the pixels
on a physical display, what you read, or what another program draws on top.
If the view is too small or confusing, cancel instead.

## Which decisions can take effect?

* **Local writer.** A direct keyboard answer is allowed only for low-risk
  questions on unprotected boards and cards. A follower is not the writer.
  After a change, wait for the three-second cooldown and read again.
* **Web passkey.** Login and approval are separate. Approval needs a
  user-verified assertion, the live server, a matching issued nonce, the
  configured active origin and a valid signature. The writer checks it
  independently. A web `yes`, renewal, resume or clock reset goes into a
  hold. Passkeys cannot use the ordinary CLI signature format.
* **Hold.** The writer must report the full document on an interactive
  terminal and receive uppercase **H** for that view before the countdown
  begins, even for a single screen. Once started, an unwatched writer
  can commit without another key. It also tries to notify the desktop;
  delivery is not guaranteed. Default: five minutes. `KANBAN_HOLD_MS` on the
  writer can shorten it, but never below five seconds. Keep the writer in
  view. A second active request for the same operation and question is
  refused. Press `x`, use **Withdraw approval** on either web view, or run
  `kanban cancel-pending HOLD_EID` in an interactive terminal. Withdrawal
  ends all active copies for that target. It cannot undo a completed action.
  A new signature is required to start again. A stale decision is not a
  current one; the writer checks live state again at commit.
* **Time.** A rollback, a gap over 2,000 ms between monotonic samples, or
  disagreement over 250 ms between wall and monotonic elapsed time cancels
  pending holds. A busy machine can cancel a valid hold. This is not a
  trusted clock and does not detect all drift or short pauses.
* **Plain SSH.** `kanban sign-text` and `--signature FILE` are a separate,
  direct path. Keep a distinct key per board and remove unneeded rules.
  Compare the displayed SHA-256 values with the actual lines of the signer
  file; they are not SSH public-key fingerprints. Check the file directly
  before trusting a new rule. Use `kanban protect` only with a usable key.
* **Phone.** Reading, marking a displayed revision read, withdrawing a hold
  and adding notes or choices are allowed. A phone cannot sign an approval.
  Never treat a note, checkbox, draft or free-form message as an instruction
  to perform a task. A person holding an unlocked phone can read and veto.

## The board directory

Use a private account and a local filesystem with working POSIX locks. Keep
parent directories trusted. The normal directory mode is `0700`; use `0600`
for ledger, inbox, `web.json`, `allowed_signers` and other private files.
Keep `web/` and `sigs/` at `0700`. Use ordinary files, not links. Native
board commands check the directory, inbox, ledger and relevant private
paths before dispatch. Help, the in-memory demo and evidence checks do not
open a board. A check at open time cannot exclude later changes to the path.

Run untrusted workers as a different account. Give them their own program
installation and a dedicated group; allow traversal of the board's parents
only where appropriate. While stopped, set the board and its `inbox` to that
group. Set board mode `0710` and inbox mode `0620`. Only `job`, `done`,
`ask` and `replace` need this posting access. For `status` or `--wait`, also
share the ledger with that group at `0640` (this exposes its **entire**
contents). `0750` on the directory additionally allows listing. For web
access to a group board set `"allowAgentGroup": true` in private `web.json`.
Reapply directory sharing after installation; the installer sets `0700`.

Group write permission is not append-only. A worker can damage the inbox,
post misleading text or replace a question. The writer tracks consumed bytes
and checks for changes while running. Do not rotate it while running.
Incoming lines with NUL or invalid UTF-8 are skipped, not repaired. This
does not rewrite historical ledger entries. List updates retain selection by
key where possible and briefly block opening a card. Check the title again;
a card can disappear. Changed questions also have a cooldown for No and Dismiss.
The writer reserves `wr_` identifiers for its own events, binds them to
position and content with fresh randomness, and checks progress before
continuing. If it stops, preserve the files and investigate rather than
discarding the ledger. Do not post custom IDs in the reserved namespace.

## Local web and phone

Stop both services before upgrading. The installer probes the writer and
existing `web/server.lock` at install time. This does not prevent a later
start or detect versions not using that lock. Check the archive digest
separately from the `kanban.c` hash printed at installation. `kanban laws`
does not authenticate that file or the running binary.

Web access is optional. `kanban web` checks installed evidence, changes into
the private evidence directory and launches Bun with a restricted environment.
Use a trusted absolute PATH to select Bun. Its directory and executable must
be owned by root or the current user and not group- or world-writable. Native
SSH, digest and notification helpers are restricted to root-owned programs in
`/usr/bin` or `/bin`. These checks cannot make the account itself trustworthy.

The desktop listens on both loopback families. Another user may take an
unused HTTP port while the server is down. Cookies and passkey relying-party
identities are not isolated by port. Prefer a private HTTPS origin on a
shared machine: configure `tlsCert` and `tlsKey` in `web.json`, use a private
`0600` key and trust only a CA you control. Keeping the listener running
helps only while it is alive. Do not expose the desktop through a proxy.
The login options expose the enrolled credential IDs to local processes.
These identifiers are not private keys but can link visits to the same
installation. Existing keys may require this list. Another website is
not an authorized client: the server checks host and request origin, and
authenticated requests require the session and a separate in-memory key.

Remove `phonePort` and the old TCP proxy rule **before** enabling the new
phone service. Use a bare HTTPS `phoneOrigin`, and a proxy running as the
owner that preserves `Host` and `Origin` and connects exclusively to
`<board>/web/phone.sock` (`0600`, full path at most 103 bytes). If the
socket is unavailable, return an error. Never fall back to a TCP upstream.
Restrict network access and keep the pairing link private.

Desktop and phone have separate event-stream allowances (12 each; up to
six per credential per surface). A busy stream endpoint can fall back to
snapshots. These limits do not guarantee availability: different clients
can share a credential, disk, CPU, network, or a proxy.

## Known limits

* **Clock.** The hold deadline trusts the system wall clock. The writer
  checks for large jumps against a monotonic clock, but a smoothly fast
  wall clock can shorten the real waiting time. Do not rely on a full
  five minutes if you do not trust the system clock.
* **Terminal list.** A worker can choose a card name that looks like a
  heading or a hold notice. The list is not the framed approval document.
  Check the actual request and its frame before pressing H.
* **Same account.** A program running as you can add a signer and approve
  before any notice appears. The notice is a report after the fact, not an
  opportunity to veto. “New” on the web means new to this view, including
  existing rules seen for the first time after login.
* **Shared inbox.** An oversized line is discarded through the next LF
  and recorded once as `oversize`. This bounds one input line, not total
  disk use or availability. A group writer can still damage the inbox or
  prevent useful work. Disallowed group-agent commands dropped at admission
  leave no ledger trace. Do not use the ledger as a log of every attempt.

## Lost device or suspect browser

1. Withdraw pending approvals; run `kanban web revoke` to end sessions.
2. Stop web service and disable the phone proxy. Clear the browser's site
   data, including cookies, storage, caches, drafts and service workers.
3. Remove the lost key from the relevant `web/*-keys.json` and its approval
   rule, if any, from `allowed_signers`. Check the ledger and other signers.
4. Restart from a trusted installation and enroll replacement keys. Revoking
   sessions alone does not remove an enrolled key or repair a compromised host.

See [LAWS.md](LAWS.md) for the proof limits and [OUTSIDE.md](OUTSIDE.md)
for the code and assumptions outside those proofs.

<!-- SPDX-License-Identifier: CC0-1.0 -->
