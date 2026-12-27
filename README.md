# rex-kanban

Author: Audrey Tang <au@civic.ai>

A terminal board where a script can ask a question and wait for your answer.
**A yes belongs to the plan you read.** If the plan changes while you decide,
the old answer must not authorize the new one.

## What if we skip the seal check?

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

The broken check accepts the old answer. Read the
[refutation](rules/receipts/mutants.json) without installing anything.
The [general receipt](rules/receipts/general.json) records AnTT's proof of a stronger claim:
for any version and seal, the next seal cannot match the one on display.
It also records what three compiled programs returned on the supplied cases.

| What you expect | Mistake caught | Law in Bend | Refuted mutant |
| --- | --- | --- | --- |
| Yes applies to this plan | Accept the previous seal | `different_seal` | `ignore-seal` |
| An open question comes first | Hide it when work continues | `question_wins` | `hide-question` |
| Fresh reports stay visible | Bury an unread update | `unread_report` | `reverse-unread` |
| Newest first, ties stay put | Reverse tied cards | `stable_tie` | `flip-ties` |
| Only the writer appends | Let a follower write directly | `one_writer` | `two-writers` |
| A retry stays a retry after later events | Forget an older receipt | [`keep_history`](history/LAWS.bend) | `forget-older` |
| Replaying a row leaves the card alone | Restart its wait | [`replay_skipped`](flow/attention/LAWS.bend) | `restart-on-replay` |
| A later update stays unread | Accept a read for the previous revision | [`later_unread`](flow/attention/LAWS.bend) | `accept-older-ack` |
| Waiting cards point to a way forward | Call a cycle a missing card | [`trace_complete` and `trace_path`](flow/trace/clients/path.antt) | `report-visited-card-as-missing` |
| Only complete lines count | Display a torn final record | `partial_tail` | `read-torn-tail` |
| A tap belongs to its row | Activate the button above | `outside_row` | `tap-next-row` |

[Board laws](rules/LAWS.bend) · [All counterexamples and receipts](LAWS.md) ·
[Terminal pictures as text](TERMINAL.md) · [Install](#five-minutes-to-a-decision)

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

The board records answers; it never runs the proposed task. No network or
account is needed. After installation, try `kanban demo` or `kanban demo no`.
Both replay the same agent, question and keystroke handler in memory without
opening your ledger. `kanban laws` checks the directory you name, otherwise
the checkout if you run it from its root, or the installed evidence elsewhere.
It lists this build’s laws and receipts using `sha256sum` or `shasum`,
not a compiler or a prover.

### Reproduce the evidence

From the extracted directory, use Python 3.11 or later. Times are measured
on one Linux arm64 machine with the tools already installed. Allow 1 GiB
of temporary space for a proof run, separate from the toolchains. The installed
proof tools here used about 1.2 GiB, not counting system tools and caches.

| Command | What happens | Tools and time |
| --- | --- | --- |
| `python3 verify.py check` | Match inputs to saved receipts; no new proof | Python only, under a second |
| `python3 verify.py change` | Edit a copy, require AnTT to refute `changed_plan`, show why | b2r + AnTT, about 4 s |
| `python3 verify.py mutant` | Check the original, then run just `ignore-seal` | b2r + AnTT, about 11 s |
| `python3 verify.py replay` | Rebuild and compare eight receipts, then check the terminal and writer proofs | Full toolchain, allow 5 min |

For the two short runs use Bun 1.4.4 or later, `bun install -g bend2rattle@0.5.0`, then run
`b2r setup --antt` once. Setup needs Git, Clang 14+ and Rust and downloads
the pinned tools. For replay add `rustup target add wasm32-unknown-unknown`
and put Bend 2.0.41 with its matching BendTT verifier on `PATH`. Installation
of these development tools is separate from running the board. Replay uses
fresh temporary directories and never overwrites the included receipts.

| Evidence | Boundary |
| --- | --- |
| **Proved** | b2r translates Bend to Rattle and AnTT. Bend reads the translation back. AnTT checks 27 law statements across four kernels and refutes 25 named changes on concrete inputs. BendTT separately checks the [47 terminal laws](LAWS.bend) and [writer and replay proofs](flow/attention/bridge.bend). |
| **Tested** | Native Bend, Rust and WebAssembly agree on 68 cases: [23 board](rules/cases.json), [8 receipt lookups](history/cases.json), [19 attention](flow/attention/cases.json) and [18 paths](flow/trace/cases.json). The shared attention kernel also covers gestures and observation gaps, not features of this terminal. Rendering, locking and signing need integration tests. |
| **Trusted** | The checkers, native arithmetic, compiler, OS, local writers, clock, terminal and signing tools. A receipt is a reproducible record, not a signed attestation. Rattle machine-code verification did not run. |

## Five minutes to a decision

The shell command stays `kanban` for short. Rex displays **rex-kanban**; its
Lua action ID must use an underscore (`rex_kanban`), not a hyphen.

Use a private **local** account on 64-bit Linux (glibc 2.34 or later) or
macOS. Have `cc`, `strip` and the usual shell tools installed (on macOS,
Command Line Tools). Rex is optional for the standalone terminal. Inside a
Rex shell, in the directory containing the archive:

```sh
tar -xzf rex-kanban.tar.gz
cd rex-kanban
sh install.sh
export PATH="$HOME/.local/bin:$PATH"
rex do -s "$REX_BLOCK" -b "$REX_BLOCK" ./rex-kanban.lua --action rex_kanban split=right
```

The installer builds locally from the included C and checks its evidence
with `sha256sum` or `shasum`. Allow a minute. It won't edit your Rex
configuration or replace an existing install. The PATH change is for this
shell only. **Look for rex-kanban in the new pane**, not just a block ID.
If there's no Rex, skip `rex do`. If the action is unavailable or exits,
run `~/.local/bin/kanban` in another terminal instead.
Leave the board open. In the original shell:

```sh
kanban job draft --name "Release notes" --state running --next "Review the draft"
kanban ask draft --kind local --title "Keep this draft?" --details "Save a local copy." --wait
```

On the board press **Enter**, then **y**. The waiting command prints `yes`.
Try `kanban done draft --report "Draft saved"` in the original shell. Press
**b**, open the result to mark it read, then go back. Open **Done** to see it.
Running without `--wait` prints a request ID, not the question number.

| Key | Board | Card |
|---|---|---|
| j / k or ↓ / ↑ | Move | Scroll |
| Enter | Open card or toggle Done | |
| y / n / d | | Yes / no / dismiss |
| b or Backspace | | Back |
| q | Quit | Back |

Click a row to open it, the top line to return, or use the scroll wheel.
`no` is an answer. Dismissal closes the question without answering it
(`--wait` prints `dismissed` and exits 2). Only the first open question per
card is shown at a time. `kanban status` lists **all** open numbers after
`open=`. To retract an open question, run `kanban withdraw NUMBER` using
the number shown on the card without `#`. `kanban help` lists commands.

For an agent, **only an exact `yes` with exit 0 is approval**. `no` also
exits 0. `withdrawn`, `dismissed` and `replaced` exit 2. To bound a wait,
use `--wait --timeout 60000` (milliseconds). A timeout exits 124 and leaves
the question open. A request ID means queued, not accepted. A stopped board
can still record a refusal. A follower waits for the writer's ledger.

### What is this card waiting for?

```sh
kanban job layout --state running --next "Check page numbers"
kanban job print --state stopped --next "$(printf '@after layout\nCheck the stock')"
```

Open `print`. You should see `print → layout` and the next step. Only a
literal first line `@after KEY` makes a link. The card follows unfinished
links, names a missing key or shows where a cycle closes. Marking `layout`
done removes the wait unless it has an open question. Replace `--next` with
other nonempty text to remove a link. This is guidance, not a scheduler.

## Keep the action

Add this line once to the Rex server's `init.lua`. `rex config check` shows
the path; create its parent and the file if necessary.

```lua
dofile(os.getenv("HOME") .. "/.local/share/rex-kanban/rex-kanban.lua")
```

Run `rex config reload`, then `rex do rex_kanban` or pick **rex-kanban**.
Optional binding: `rex.bind("ctrl+shift+k", "rex_kanban")` if the key is free.
`split=tab` (default), `right` or `below` (pass `-b "$REX_BLOCK"` from
the CLI so the split has an explicit anchor); `dir=/absolute/path` selects
another existing private directory; `follow=true` opens a second view, not
another writer. `lang=en` or `lang=zh-TW` overrides the server locale.
The pane uses the standard terminal flavor, reports its title and
idle/working/blocked state, and supplies a resume hint when requested by Rex.
Rex can show the current question and card title in its status UI.
After a restart, Rex may restore the pane without restarting its command.
No trust rule is installed. If necessary reopen the board with the same
directory and language. Never run two writers in the same directory.

Data: `~/.local/share/rex-kanban` by default. For another board create a
private local directory, e.g. `mkdir -m 700 "$HOME/My board"`. Use
`rex do rex_kanban dir="$HOME/My board"` and `kanban --dir "$HOME/My board" status`.
Changing `KANBAN_DIR` in one shell does not change an existing Rex server.
Use the same directory in both terminals. The writer holds a directory lock;
do not mix with older programs that rely on PID files alone. Keep
`ledger`, `inbox` and `allowed_signers` separate. Anyone who can write to
the directory is trusted. Use `q` to quit; `stop` pauses authorization and
requires a signed `resume`. Files are plaintext, including signature paths.
Ledger and inbox files use mode `0600`. The next append also makes an
existing file private. Opening a writer replaces a stale PID marker only
after acquiring the directory lock.
`bad=` counts unreadable lines; `running=` counts authorizations, not cards.

To uninstall, quit all panes, remove any config line and binding you added,
then reload. Remove only the executable `~/.local/bin/kanban`, the action
`~/.local/share/rex-kanban/rex-kanban.lua` and the installed source copy
`~/.local/share/rex-kanban/evidence/`. Keep the rest of the data directory.
To upgrade, move those three aside instead, run the new `sh install.sh`
and reload. Upgrade writer and followers together: old ledger lines remain
readable, but the writer rejects unversioned read requests.

## Optional signatures and renewal

Questions and affirmative answers need a current authorization period.
The first one lasts **seven days**. Before it expires, or to renew later,
use an ordinary local OpenSSH signing key and `ssh-keygen` with `-Y sign`,
`find-principals` and `verify`. You can still post job updates without a key.
Only `local`, `draft`, `work`, `choice` and `setting` can accept unsigned
yes. Everything else requires a signature. A script's description isn't
proof that its action is safe.

For a new board with no existing signer list, in a private shell:

```sh
umask 077
dir=${KANBAN_DIR:-"$HOME/.local/share/rex-kanban"}
key="$HOME/.ssh/board-signing"
mkdir -p "$HOME/.ssh"
ssh-keygen -t ed25519 -C board -f "$key"
(set -C; printf 'owner %s\n' "$(cat "$key.pub")" > "$dir/allowed_signers") &&
  chmod 400 "$dir/allowed_signers"
```

Never put a private key in the board. Review the exact text **before**
signing. Use fresh output filenames. In the next example replace `9` with
the number on your protected question. Keep the writer running:

```sh
q=9
tmp=$(mktemp -d "$HOME/rex-kanban-sign.XXXXXXXX") &&
  kanban sign-text "$q" yes > "$tmp/answer" &&
  LC_ALL=C tr -d '\000-\011\013-\037\177' < "$tmp/answer" |
  cmp - "$tmp/answer" && cat "$tmp/answer"
```

Stop on any error or unexpected control character. Inspect unfamiliar
bytes with `od -c "$tmp/answer"`. Only if you agree, in the same shell:

```sh
ssh-keygen -Y sign -n kanban -f "$key" "$tmp/answer" &&
  kanban answer "$q" yes --signature "$tmp/answer.sig"
```

For renewal choose an absolute Unix time in **milliseconds** and sign the
same way: `end=$(( ($(date +%s) + 604800) * 1000 ))`, then
`kanban sign-text renew "$end" > "$tmp/renew"`, review, sign and run
`kanban renew "$end" --signature "$tmp/renew.sig"`. For a pause use
`sign-text resume` then `resume --signature FILE`; for a clock correction
use `sign-text reset-clock MS` then `reset-clock MS --signature FILE` and
renew and resume separately. Signature paths must be absolute and readable
by the writer. Retain them until the command confirms, then remove temporary
files. Use a separate signing key per board: the text does not bind a directory.

## 臺灣正體中文

看板依序讀取 `KANBAN_LANG`、`LC_ALL`、`LC_MESSAGES`、`LANG`，略過空值。
`zh_TW`、`zh-TW`、`zh_Hant`、`zh-Hant` 使用正體中文，其他語系預設英文。
在 Rex 輸入 `rex do rex_kanban lang=zh-TW`，或執行 `KANBAN_LANG=zh-TW kanban`。
另開終端機，輸入 `kanban job draft --name 草稿 --state running`，
再輸入 `kanban ask draft --title 要保留草稿嗎？ --wait`。按 Enter 開卡，
按 y 同意、n 不同意、d 略過。b 回清單，q 離開。首次授權為七天；
要延長期限或核准需要簽章的動作，請依上方步驟用 SSH 金鑰簽章。
`kanban demo no` 可試答「不同意」，不會更動帳本。`kanban laws` 核對本版收據。

## License

The author dedicates the original code, proofs, examples and documentation to the public domain under [CC0-1.0](LICENSE), which grants no patent or trademark rights.
Bend’s runtime, Base and effects remain [Apache-2.0](LICENSE-BEND), other contributors’ material keeps its [own terms](NOTICES.md), and the makers of Rex neither made nor endorsed rex-kanban.

<!-- SPDX-License-Identifier: CC0-1.0 -->
