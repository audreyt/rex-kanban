# rex-kanban

Scripts post questions to a terminal board. You can also use a local web page
and a phone. **The five-minute hold protects web approvals only. An ordinary
SSH key in `allowed_signers` can approve directly from the CLI without a
passkey, a review screen or a hold.** A program running as you can change that
file. Keep untrusted agents under a different account. The board lists signer
line fingerprints so you can notice changes; it cannot protect you from your
own account.

For web decisions, read the document on the writer terminal and press
**H** there to start the timer. This is required even for one short screen.
**x** withdraws. Once the timer starts, the decision can take effect
without another keypress. A keypress is not proof of attention.

These are synthetic examples of the current confirmation dialog and the
withdrawal-only banner. The narrow views use a phone-sized Chromium window,
not a paired device.

| Desktop (light) | Desktop (dark) |
| --- | --- |
| ![Desktop web board in light mode](docs/desktop-light.png) | ![Desktop web board in dark mode](docs/desktop-dark.png) |

| Narrow withdrawal view (light) | Narrow withdrawal view (dark) |
| --- | --- |
| ![Phone PWA in light mode](docs/phone-light.png) | ![Phone PWA in dark mode](docs/phone-dark.png) |

## What if we skip a rule?

You read plan 41. The agent replaces it with plan 42. The question and work
versions are still 2. Here is the [Bend check](rules/MutantLaws.bend):

```bend
law changed_plan:
  {K.matches(2n,2n,2n,41n,42n)
    == False{} : Bool}
```

`python3 verify.py change` removes one comparison in a temporary copy of the
[same function](rules/kernel.bend) used to decide whether work can start.
Here’s what [**b2r**](https://www.npmjs.com/package/bend2rattle), which translates Bend rules for AnTT to prove, found:

```text
ignore-seal:
  Nat.is_eq(shown, seal) -> True{}
REFUTED changed_plan:
  … specs.matches 2 2 2 41 42 ≡ false
```

The broken check accepts the old answer. Here are examples of the rules we
check. [LAWS.md](LAWS.md) describes what each model leaves to the real screen,
the operating system and the people using it.

| What you expect | Mistake caught | Law in Bend / AnTT | Refuted mutant |
| --- | --- | --- | --- |
| Review needs continuous **reported** rows, not proof that anyone read them | Count a jump over unreported rows | [`jump_does_not_advance`, `every_drawn_line`](rules/review/LAWS.bend), [`complete_requires_draw`](rules/review/clients/coverage.antt) | [Review controls](rules/review/mutants/mutations.json) |
| The numerical question, seal, revision and digest checks must match | Ignore a changed number or skip the cooldown | [`answer_bound`, `different_seal`, `change_cooldown_blocks_early`](rules/LAWS.bend) | `ignore-seal`, `ignore-card-rev`, `ignore-context-digest`, `ignore-settle-cooldown` |
| Displaying a short hold is not enough to start its timer | Skip the writer key or reuse the wrong display | [`unattended_never_starts`, `timer_requires_complete_view`](rules/review/LAWS.bend) | `unattended-timer`, `stale-timer-key` |
| Passkey approvals enter only through the hold on a real screen | Skip hold via CLI format, skip server nonce, disable hold with `KANBAN_HOLD_MS=0`, or mark shown without TTY/full scroll | [`passkey_cli_always_refused`](rules/hold/LAWS.bend), [`passkey_web_sensitive_holds`](rules/hold/LAWS.bend), [`min_delay_enforced`](rules/hold/LAWS.bend), [`no_tty_never_shown`](rules/hold/LAWS.bend), [`clipped_never_shown`](rules/hold/LAWS.bend), [`withdrawn_is_final`](rules/hold/LAWS.bend) | `passkey-cli-direct`, `passkey-web-skip-hold`, `drop-min-hold-floor`, `ignore-tty-witness`, `ignore-scroll-witness`, `reopen-withdrawn` |
| A used approval cannot be replayed | Accept a used or forgotten challenge twice or across restart | [`one_use`](web/gate/clients/history.antt), [`forgotten_stays_absent`](web/gate/LAWS.bend), [`restart_denies_old_live`](web/gate/clients/history.antt) | `skip-remove-on-take`, `reuse-next-id`, `keep-entries-on-restart`, `ignore-nonce` |
| Agents cannot speak or act as the owner (via `inbox`; CLI owner verbs also require an interactive TTY — see `SECURITY.md` for same-UID limits) | Admit agent `answer`, `note`, `seen`, `seen_if`, `dismiss`, `withdraw`, `stop`, or `hold_*` through `inbox` | [`noninterference_erase_agent`](rules/channel/LAWS.bend), [`inbox_never_admits_seen`](LAWS.bend), [`inbox_never_admits_dismiss`](LAWS.bend), [`inbox_never_admits_stop`](LAWS.bend), [`inbox_never_admits_hold_start`](LAWS.bend) | `agent-answers-yes`, `agent-forges-note`, `agent-marks-seen`, `agent-dismisses`, `agent-stops` |
| Agents cannot lower signature requirements | Downgrade a protected board or card back to unsigned `local` | [`agent_cannot_lower_board_floor`](rules/channel/LAWS.bend), [`agent_cannot_lower_card_floor`](rules/channel/LAWS.bend), [`protected_board_requires_sig`](rules/channel/LAWS.bend), [`protected_card_requires_sig`](rules/channel/LAWS.bend) | `drop-board-floor`, `drop-card-floor`, `local-skips-protected` |
| The approval and enrollment pools compare numeric board, purpose and nonce values; login uses a separate JS path | Ignore one of the supplied values | [`live_challenge_exact`](web/gate/LAWS.bend) | `ignore-purpose`, `ignore-board`, `ignore-nonce`, `adapter-feed-stored-nonce` |
| The flag checks require user verification; the signature model requires a nonempty origin | Accept missing UP/UV, attested/trailing bytes, or an empty origin | [`finger_required`](web/gate/LAWS.bend), [`flags_exact`](web/gate/LAWS.bend), [`ext_exact`](web/gate/LAWS.bend), `webauthn_sig_requires_uv`, `webauthn_sig_requires_nonempty_origin` | `ignore-user-verification`, `accept-attested-data`, `accept-trailing-without-ed` |
| Sessions expire and end when keys are removed | Admit expired or revoked passkey sessions | [`session_exact`](web/gate/LAWS.bend), [`removed_key_denied`](web/gate/LAWS.bend), [`expired_forbids_later`](web/gate/LAWS.bend) | `ignore-removed-key`, `extend-deadline`, `ignore-clock-rollback` |
| Invite requests have their own pool | Grow that pool without limit or mix it with approvals | [`pool_size_bounded`](web/gate/LAWS.bend), [`stranger_pool_isolated`](web/gate/LAWS.bend) | `drop-trim-cap`, `mix-stranger-into-owner` |
| An open question comes first | Hide a question on a done card | [`waiting_wins`](flow/LAWS.bend) | `hide-waiting` |
| 24 h WIP counts handoffs honestly | Hide simultaneous arrivals/departures | [`wip_balance`](flow/LAWS.bend) | `net-wip-hides-handoff` |
| Fresh reports stay visible | Accept a read for an older revision | [`later_unread`](flow/attention/LAWS.bend) | `accept-older-ack` |
| Write permission requires the lock result and a non-follower role | Ignore the lock result or let a follower write | [`writer_requires_lock`, `follower_cannot_write`](rules/LAWS.bend) | `no-writer-lock`, `two-writers` |
| A retry stays a retry | Forget an older receipt | [`keep_history`](history/LAWS.bend) | `forget-older` |
| Waiting cards trace a real path | Call a cycle a missing card | [`trace_path`](flow/trace/clients/path.antt) | `report-visited-card-as-missing` |

[All laws, counterexamples and receipts](LAWS.md) · [Security model](SECURITY.md) ·
[What stays outside Bend](OUTSIDE.md) · [Terminal pictures as text](TERMINAL.md) ·
[Install](#install-or-upgrade)

## Try it, then check it

```text
rex-kanban j/k Move Enter Open q Quit
Needs you (1)
▸ Local backup
  Keep a second copy?
Ready to review (1)
  Review notes
  Two changes to read
In progress (1)
  Build preview
```

The board records answers; it never runs the proposed task. The terminal
edition needs no network, account or JavaScript runtime. After installation,
try `kanban demo` or `kanban demo no` to test an answer in memory without
touching your ledger. `kanban laws` checks the installed manifest entries,
including compiled web assets, adapter-mutation plans and 18 receipts across nine kernels
using `sha256sum` or `shasum`; `kanban web` refuses to start if installed web
files fail this check or if foreign config files (`bunfig.toml`, `package.json`,
`tsconfig.json`, `node_modules`, `.env*`) exist in the evidence directory.

`kanban laws` **does not check `kanban.c` or the executable**. Verify the
archive against the separately approved SHA-256 first. In the extraction,
run `shasum -a 256 -c KANBAN-C.sha256` (or `sha256sum -c KANBAN-C.sha256`).
The installer prints the C digest and requires a match. A checksum inside
an untrusted archive cannot authenticate that archive.

### Reproduce the evidence

From the extracted directory, use Python 3.11 or later. The proof tools and
browser are separate from the normal installation. See [CHANGES.md](CHANGES.md)
for upgrade requirements and [the full check](tests/check.sh) for tool names.
For byte comparisons, use the release build environment: Linux arm64,
Bend 2.0.41, Bun 1.4.5, b2r 0.5.0 and Rust nightly-2026-08-15 with the
`wasm32-unknown-unknown` target. Other toolchains can produce different
Wasm hashes even with matching test results. Replay compares every field;
it does not discard these differences.

| Command | What happens | Tools and time |
| --- | --- | --- |
| `python3 verify.py check` | Check 18 saved receipts and map each source law to at least one named caller test | Python only |
| `python3 -B rebuild.py` | Regenerate all browser kernels, evidence catalog and C | Bend + Bun + b2r + Rust/Wasm |
| `python3 verify.py adapter` | Confirm unmodified probes pass, then try 69 edits in disposable copies | Bend + Bun + C compiler |
| `python3 verify.py change` | Edit a copy, require AnTT to refute `changed_plan` | b2r + AnTT, ~4 s |
| `python3 verify.py mutant` | Check the original, then run `ignore-seal` | b2r + AnTT, ~11 s |
| `python3 verify.py replay` | Rebuild and compare 18 receipts and run three BendTT checks | Bend 2.0.41, b2r 0.5.0, AnTT, Rust/Wasm and Lean |

| Evidence | Boundary |
| --- | --- |
| **Proved models** | Nine kernels: 150 source statements, 93 client theorems and 103 named kernel mutations. BendTT separately checks the [terminal and display laws](LAWS.bend), [writer replay](flow/attention/bridge.bend) and [flow/model agreement](flow/model-agreement.bend). |
| **Tested examples** | 296 native/Rust/WebAssembly cases and 69 named mutations in the caller suite. Real PTYs and Chromium at two widths sample text layout and review progress. The browser fixture cancels before signing. These checks do not prove human attention or exercise a real authenticator. |
| **Trusted** | Checkers, compilers, Bun (only for `kanban web`), browser WebAuthn, OS (`flock`, `O_NOFOLLOW`, `0600`/`0700`, loopback ports), clock, OpenSSH, Rex and any reverse proxy or local TLS CA you configure. Rattle machine-code verification did not run. See [OUTSIDE.md](OUTSIDE.md). |

## Install or upgrade

The shell command stays `kanban`. Rex displays **rex-kanban** (`rex_kanban`
as Lua action ID). Use a private local account on 64-bit Linux (glibc 2.34+)
or macOS with **Clang 13+ or GCC 15+** (a compiler supporting
`__attribute__((musttail))` before `return`), `strip` and POSIX shell tools.
`install.sh` probes `$CC`, `cc`, `clang`, `gcc-15` and `gcc-16` with a
three-line `musttail` check before writing anything, and checks for a running
writer and an existing `web/server.lock` via `flock(1)` (or a tiny compiled `flock(2)` probe on macOS and
systems without `flock(1)`). On Debian 12, Ubuntu 24.04 or Debian 13 (whose
default `gcc` is 12–14), install Clang first: `sudo apt install clang`
(Fedora: `sudo dnf install clang`; Arch: `sudo pacman -S clang`). **No Bun,
Node or browser is required to install or run the terminal edition.**

```sh
# In the extracted rex-kanban directory:
sh install.sh
export PATH="$HOME/.local/bin:$PATH"
```

The installer compiles `kanban` from the included `kanban.c`, copies the
evidence and prebuilt `web/` files into `~/.local/share/rex-kanban/evidence/`,
checks all hashes via `kanban laws`, and never modifies your Rex config or
starts any network listener.

### Upgrading from v0.1.0 or an earlier candidate

1. Withdraw pending web approvals. Quit the writer and `--follow` views (`q`),
   stop `kanban web` and disable any phone proxy that points to a TCP port.
2. Make a private backup of the entire board before writing new entries.
3. Move only the three managed installation paths aside (keep `ledger`,
   `inbox`, `allowed_signers` and any `context/` untouched):
   ```sh
   backup=$(mktemp -d "$HOME/.local/share/rex-kanban-backup.XXXXXXXX")
   mv ~/.local/bin/kanban ~/.local/share/rex-kanban/rex-kanban.lua ~/.local/share/rex-kanban/evidence "$backup/"
   ```
4. Extract the new archive and run `sh install.sh`. Make the private board
   directory `0700`, private files `0600`, and remove `phonePort` from
   `web.json`. See [SECURITY.md](SECURITY.md) for group access and phone setup.
5. Run `kanban laws` from outside the checkout to verify the installed files,
   then reopen `kanban` and check `kanban status`. Make fresh signatures
   for outstanding questions. To roll back, stop all processes and restore
   matching programs and the pre-upgrade data backup. Keep later work separately.

### Removal

1. Quit any running `kanban` writer, `--follow` viewer, and `kanban web` process.
2. Remove the installed binary, Rex action, and evidence tree:
   ```sh
   rm -rf ~/.local/bin/kanban ~/.local/share/rex-kanban/rex-kanban.lua ~/.local/share/rex-kanban/evidence
   ```
3. If you added `dofile(...rex-kanban.lua)` to Rex `init.lua`, remove that line.
4. Clear site data for the board origin in your browser (cookies, storage,
   cache, and any service workers) and delete the enrolled `rex-kanban`
   passkeys in your browser/OS authenticator.
5. To delete board history, keys, and any upgrade backups too, remove your
   board directory (`~/.local/share/rex-kanban` or `--dir`, which holds
   `ledger`, `inbox`, `web/`, `context/`, `sigs/`, and `allowed_signers`),
   any private backups, and uninstall the phone
   PWA.

## Five minutes in the terminal

Ensure Clang 13+ or GCC 15+ is available (`install.sh` checks automatically).
Open the board in a Rex pane (or run `~/.local/bin/kanban` in any terminal):

```sh
rex do -s "$REX_BLOCK" -b "$REX_BLOCK" ~/.local/share/rex-kanban/rex-kanban.lua --action rex_kanban split=right
```

In your original shell:

```sh
kanban job draft --name "Release notes" --state running --next "Review the draft"
kanban ask draft --kind local --title "Keep this draft?" --details "Save a local copy." --wait
```

Press **Enter**, read the proposal, attachment and approval text in order,
then press **y** on the board. After a list update, the selection follows
the same card if it is still present. Wait three seconds before opening it.
The waiting command
prints `yes`.
Try `kanban done draft --report "Draft saved"`, press **b**, review the card,
and open **Done**. Keys: `j`/`k` move, `Enter` open, `y`/`n`/`d` yes/no/dismiss,
`x` cancel pending web approval, `S` stop board, `b` back, `q` quit. Use
`@after KEY` as the first line of `--next` to show a prerequisite wait chain.

To keep the Rex action permanently, add to Rex `init.lua` and run `rex config reload`:

```lua
dofile(os.getenv("HOME") .. "/.local/share/rex-kanban/rex-kanban.lua")
```

## Optional local web board and phone PWA

The web surface is **off by default** and requires Bun only
when you run `kanban web`. The terminal edition continues to work without Bun.
Read [SECURITY.md](SECURITY.md) before enabling `kanban web` or exposing a
phone endpoint.

### 1. Local desktop browser (loopback `127.0.0.1` + `[::1]` exclusively)

With your `kanban` writer running in one terminal, start the web server in a
second terminal for the same board directory:

```sh
kanban web
```

`kanban web` verifies installed file integrity via `kanban laws`, changes into
the private evidence directory, clears inherited environment variables
(`BUN_*`, `NODE_OPTIONS`, `LD_*`, `DYLD_*`, inherited `PATH`), takes an
exclusive kernel `flock(2)` on `web/server.lock`, binds **both** `127.0.0.1`
and `[::1]` on the configured port (refusing to start if either address is
occupied), and serves `http://rex-kanban.localhost:7430` (or `https://…` when
`tlsCert` and `tlsKey` are configured in `web.json`). On Safari on macOS,
which does not resolve `*.localhost` subdomains automatically, set
`"host": "localhost"` in `web.json`. On first run, it prints a 15-minute setup
link in your terminal. Open it in your browser to enroll two separate passkeys:

1. **Login passkey** — opens the board (12 h lifetime, 4 h idle timeout;
   sessions live in server memory only and `X-Kanban-Key` lives in page memory
   only, never in `localStorage` or on disk).
2. **Approval passkey** — signs every web approval, mandate renewal, board
   resume, and clock reset in OpenSSH `sk-ecdsa` format, verified independently
   by the native writer for WebAuthn UV flag, origin, board ID, single-use
   nonce, expiry, card revision, and context digest.

**Delayed writer confirmation (`rules/hold`).** Every web-signed `yes`,
`renew`, `resume`, or `reset-clock` enters a pending hold (default **5 minutes**,
configurable via `KANBAN_HOLD_MS`, with a hard **5-second minimum floor** —
`KANBAN_HOLD_MS=0` clamps to 5 seconds and never disables the hold). The native
writer itself displays the complete signed text on a real interactive terminal
(scrollable with `j`/`k`/`Space`/`PgDn`/`G`) and requests an OS notification
(`notify-send` / `osascript`). **After the last line, press uppercase H
on the writer to start the countdown.** Neither scrolling nor a follower's
keypress starts it. During the hold, any surface —
pressing `x` in the writer terminal, clicking **Withdraw approval** in desktop
web or phone PWA, or running `kanban cancel-pending HOLD_EID` from an
interactive terminal — withdraws all active copies for that target. A second
signature for the same target is refused while one is pending. A detected
clock jump or long pause cancels pending holds; read and sign again.

**Preventing origin squatting on multi-user machines.** Because plain HTTP on
a loopback port can be answered by another local user while `kanban web` is
stopped, choose one of the two protections in [SECURITY.md](SECURITY.md):
1. **Private local TLS (`tlsCert` + `tlsKey`, `0600`)** — e.g. with `mkcert`
   on Linux or macOS; another user cannot read your `0600` key and therefore
   cannot impersonate the origin even while the server is down.
2. **Persistent owner listener** — keep `kanban web` running from login via a
   `systemd --user` service (Linux) or `LaunchAgent` (macOS).
The hold cannot authenticate a web page. Prefer TLS on a shared host.

Issue a new 15-minute local setup link any time with `kanban web enrol`, or
immediately terminate all active web and phone sessions with
`kanban web revoke` (followed by clearing site data in the browser after any
suspected compromise). Use `--dir` / `KANBAN_DIR` and `--port` (or `web.json`)
to run separate boards on separate ports.

### 2. Installable phone PWA (your own HTTPS proxy)

Phone access is disabled by default with no built-in host. To enable it for a
board, create a short `web.json` inside that board directory:

```json
{
  "port": 7430,
  "phoneOrigin": "https://board.example.com"
}
```

Set `web.json` to `0600`. Remove the old TCP upstream completely. Run your
HTTPS proxy as the board owner and forward to the private Unix socket
`<board>/web/phone.sock`, preserving `Host` and `Origin`. Do not fall back to
another listener if the socket is unavailable. The full socket path must be
at most 103 bytes. Restart `kanban web`, then generate a 15-minute phone
pairing link on your computer:

```sh
kanban web pair-phone
```

Open the link on your phone (or paste the setup code), enroll a phone-only
login passkey, and choose **Add to Home Screen** to install the standalone
PWA. Phones can read cards, mark displayed revisions read, withdraw a pending
web approval, and send non-approval notes or checkbox choices (with local
offline drafts that wait for your review on reconnect and are cleared on
sign-out or revocation). Phones cannot approve questions, open files, or type
into a terminal.

In `kanban status` a blocked card name is one field. Space, `=` and other
non-plain characters use `~u` plus their decimal code and `;`. For example,
`Plan A=B` is `Plan~u32;A~u61;B`. The same escaping applies to the board ID.
Each physical inbox line is limited to 1 MiB before the newline. A longer
line is skipped through the newline, with one `oversize` rejection.

## Optional CLI signatures and renewal

On a terminal, `kanban sign-text QID yes` shows a preview, **not** a file
to copy into a signing tool. Only a regular file or pipe gets the original
bytes. Never send that raw stream to a terminal. Read the preview directly.
If the board or attachment changes before signing, start over.

The board draws `[BEGIN]` and `[END]`. A `|` at the left starts a source
line; `>` continues it. The right `|` shows where trailing spaces end.
`~s12;` represents twelve spaces; `~n3;` represents three escaped line
breaks; `~b3;` represents three literal line breaks. `~u91;` is decimal
character 91, a left bracket. The delimiter itself is encoded. Dates above
the frame are UTC reading aids, not part of the signature.

The shared formatter decodes its own framed rows before showing them.
The [display law](LAWS.bend) says that two identical nonempty accepted
row lists imply identical input strings, even at different widths.
This does not prove which question supplied the text, how a font paints
it, or that a later signing command saw the same snapshot. The writer
checks the signed document against current data again.

Questions and affirmative answers require an active authorization period
(initially 7 days). On a board without `allowed_signers` or `kanban protect`,
only `local`, `draft`, `work`, `choice` and `setting` can accept unsigned `y`
from the terminal writer's keyboard (bound to the live card revision and
context digest). Once `allowed_signers` has a key, or you run
`kanban protect [KEY]`, or a card has previously asked a protected question,
agents cannot lower that floor. Agents posting to the untrusted `inbox` can
only post `job`, `ask`, and `replace` — never `answer`, `note`, `seen`,
`dismiss`, `withdraw`, or `stop`. From the CLI, you can sign `kanban sign-text`
output with an ordinary OpenSSH key (`ssh-keygen -Y sign -n kanban -f "$key"`)
and pass `--signature FILE` to `answer`, `renew`, `resume` or `reset-clock`.
Keep `allowed_signers` private and use a distinct key per board.

## 臺灣正體中文

終端機版本不需任何額外執行時期，安裝時需要支援 `__attribute__((musttail))`
的編譯器（Clang 13+ 或 GCC 15+；Debian/Ubuntu 可先安裝 `sudo apt install clang`），
依 `KANBAN_LANG` / `LC_ALL` / `LANG` 自動切換正體中文（或執行
`KANBAN_LANG=zh-TW kanban`）。基本操作：`j`/`k` 移動、`Enter` 開卡、
`y`/`n`/`d` 同意／不同意／略過、`x` 撤回待核准的網頁同意、`S` 暫停看板、
`b` 返回、`q` 離開；終端機的 `y` 與網頁核准同樣綁定卡片修訂號與脈絡檔案
SHA-256 雜湊。請依序讀完完整簽署文字，直接跳到底不會解鎖。`kanban laws`
核對清單與 9 個核心的 18 份收據。一般 SSH 金鑰可直接核准，不受網頁保留期限制。

需要網頁介面時（須先安裝 Bun），另開終端機執行 `kanban web`，會先核對安裝檔
（含偵測未列冊檔案）、切換至受保護的證據目錄並清除外部環境變數，以核心 `flock(2)`
鎖定並同時綁定 `127.0.0.1` 與 `[::1]`（`http://rex-kanban.localhost:7430`，或在
`web.json` 設定 `tlsCert`／`tlsKey` 啟用本機 HTTPS）。每次網頁 passkey 核准、續期、
恢復或校時都必須先在寫入端終端機逐行顯示全文，再按大寫 `H` 才開始倒數，短文也一樣。
倒數後不必再按鍵即可生效（預設 5 分鐘，由 `KANBAN_HOLD_MS` 調整且硬性下限為 5 秒，設為 0
仍保留 5 秒），期間任何介面皆可永久撤回。問題或脈絡變動後同意鍵會鎖定 3 秒並提示
變更；工作階段與 `X-Kanban-Key` 僅存於記憶體。手機代理必須改接 `web/phone.sock`；
遺失或懷疑外洩時請執行 `kanban web revoke` 並清除瀏覽器網站資料。

## License

The author dedicates original code, proofs, examples, icons and documentation
to the public domain under [CC0-1.0](LICENSE), which grants no patent or
trademark rights. Bend’s runtime/Base and the Rust standard library / `dlmalloc`
portions inside `web/gate/compiled/wasm/index.wasm` are redistributed under
[Apache-2.0](LICENSE-BEND). See [NOTICES.md](NOTICES.md) for the complete
file-by-file inventory. The makers of Rex neither made nor endorsed rex-kanban.

<!-- SPDX-License-Identifier: CC0-1.0 -->
