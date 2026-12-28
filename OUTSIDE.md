# What stays outside the proofs

The source laws speak about values supplied to functions. They do not
establish where those values came from. [LAWS.md](LAWS.md) separates the
formal statements from the checks on the callers. A named test per law is
an index, not a measure of all possible calls or failures.

| Boundary | Code to inspect | Assumption or sampled behavior |
| --- | --- | --- |
| Board, ledger and terminal | `src/board_guard.c`, `src/native.c`, `src/record.c` | POSIX account and file metadata, locks, open/read/write, random input, timestamps, terminal dimensions, raw input, notifications and OpenSSH. These C fragments compile inside `kanban.c`. |
| Web launch | `src/web.c`, `web/empty.bunfig.toml` | Private evidence directory, trusted Bun executable, environment, config and integrity checks. The embedded manifest is only as reliable as the executable containing it. |
| Authorization | `web/account.mjs`, `web/passkey.mjs`, `web/gate/gate.mjs` | Credentials, binary parsing, signature verification, cookie and session lifetime, invite files, nonce records and JS inputs to the compiled gate. |
| Transport | `web/server.mjs`, `web/resources.mjs`, `web/actions.mjs` | Origin, HTTPS, headers, role and key identity, stream counts, private Unix socket, data files and forwarding to the writer. Proxy configuration is external. |
| Screen | `web/page/{view,card,review,door,phone,answers,context}.js`, HTML and CSS | Rendered text, dimensions and visibility, input events, translations, notes, browser storage and authenticator prompts. The PTY test reads emitted bytes, not terminal pixels. The browser uses test data and cancels without signing. |
| Summaries and offline UI | `flow/flow.mjs`, `flow/trace/trace.mjs`, `web/page/{chart,signs,i18n,sw}.js` | Conversion to kernel inputs, drawing, language, badges, public shell cache and network state. |
| Distribution | `install.sh`, `rex-kanban.lua`, `rebuild.py`, `verify.py`, `adapter-check.mjs`, `web/check-review.mjs`, `test-install.sh`, `tests/` | Packaging, compiler and checker implementations, fixture fidelity, test selection and observation. |

`rebuild.py` regenerates the browser board and Flow modules, the production
WebAssembly gate and JS bindings, the embedded evidence manifest and native
C source. The comparison harness in a proof receipt exports test probes;
its Wasm hash is not the production gate hash. `tests/check.sh` compares
the production files independently. Comparing finite native, Rust and Wasm results is not
a proof that a compiled binary implements its source. No machine-code proof
is claimed. Trust the OS, hardware, filesystem, browser profile, Bun, SSH,
time sources, authenticator, TLS setup and operator as described in
[SECURITY.md](SECURITY.md).

<!-- SPDX-License-Identifier: CC0-1.0 -->
