#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
# Run from a clean extraction: python3 -B rebuild.py
"""Regenerate the browser kernels, evidence catalog and portable C source."""
import json
import subprocess
import tempfile
from hashlib import sha256
from pathlib import Path
from typing import Final

ROOT: Final = Path(__file__).resolve().parent
TREES: Final = {"src", "core", "rules", "history", "flow", "web"}
FILES: Final = {
    "kanban.bend", "PROOF.bend", "LAWS.bend", "verify.py",
    "adapter-mutants.json", "adapter-check.bend", "adapter-check.mjs",
}


def generate(source: str, target: str, license_line: str) -> None:
    subprocess.run(["bend", source, "-o", target], cwd=ROOT, check=True, timeout=180)
    dest = ROOT / target
    dest.write_bytes(license_line.encode() + b"\n" + dest.read_bytes())


def build_gate() -> None:
    gate = ROOT / "web/gate"
    with tempfile.TemporaryDirectory() as tmp:
        crate = Path(tmp) / "gate"
        subprocess.run([
            "b2r", "--structural", "--read-back", "--require-core", "--crate-name", "web_gate",
            "--kernel", "kernel.bend", "--wasm", "--out", str(crate),
        ], cwd=gate, check=True, timeout=180)
        for name in ("index.wasm", "host.js", "batch.js", "index.js"):
            prefix = b"// SPDX-License-Identifier: CC0-1.0\n" if name.endswith(".js") else b""
            (gate / "compiled/wasm" / name).write_bytes(prefix + (crate / "wasm" / name).read_bytes())


def definition(name: str, lines: list[str]) -> str:
    chunks = [json.dumps("".join(lines[i:i + 4])) for i in range(0, len(lines), 4)]
    return f"def {name}() -> String:\n  String.concat([\n    " + ",\n    ".join(chunks) + "])\n"


def embed() -> None:
    manifest: list[str] = []
    catalog: list[str] = []
    for path in sorted(ROOT.rglob("*")):
        rel = path.relative_to(ROOT)
        if rel.parts[0] not in TREES and rel.as_posix() not in FILES:
            continue
        if path.is_symlink():
            raise SystemExit(f"Unexpected link: {rel}")
        if not path.is_file() or rel.as_posix() == "src/evidence.bend":
            continue
        digest = sha256(path.read_bytes()).hexdigest()
        manifest.append(f"{digest}  {rel}\n")
        if path.parent.name != "receipts" or path.suffix != ".json":
            continue
        info = json.loads(path.read_bytes())
        catalog.append(f"{rel}  [{digest[:12]}]\n")
        if plan := info.get("mutations"):
            catalog.extend(f"  {m['name']} -> {m['target']['law']}\n" for m in plan["results"])
        else:
            catalog.extend(f"  {law['law']}\n" for law in info["coverage"])
            catalog.append(f"  {len(info['comparison']['results'])} native / Rust / Wasm cases\n")
    source = "# SPDX-License-Identifier: CC0-1.0\nimport Base\n\n"
    source += definition("manifest", manifest) + "\n" + definition("catalog", catalog)
    (ROOT / "src/evidence.bend").write_text(source, encoding="utf-8")


def main() -> None:
    worker = (ROOT / "web/page/sw.js").read_text()
    if worker.count("__PHONE_EDITION__") != 1 or "const VERSION = 'rex-kanban-shell-__PHONE_EDITION__';" not in worker:
        raise SystemExit("Expected one phone edition placeholder in the service worker cache name")
    version = subprocess.check_output(["bend", "version"], text=True, timeout=20).strip()
    if version != "bend 2.0.41":
        raise SystemExit("Expected Bend 2.0.41.")
    if subprocess.check_output(["b2r", "--version"], text=True, timeout=20).strip() != "0.5.0":
        raise SystemExit("Expected bend2rattle 0.5.0.")
    build_gate()
    header = "// SPDX-License-Identifier: CC0-1.0 AND Apache-2.0"
    generate("web/page/board.bend", "web/page/gen/board.mjs", header)
    for directory in ("flow", "flow/attention", "flow/trace"):
        generate(f"{directory}/kernel.bend", f"{directory}/kernel.mjs", header)
    embed()
    generate("kanban.bend", "kanban.c", "/* SPDX-License-Identifier: CC0-1.0 AND Apache-2.0 */")
    checksum = sha256((ROOT / "kanban.c").read_bytes()).hexdigest()
    (ROOT / "KANBAN-C.sha256").write_text(f"{checksum}  kanban.c\n", encoding="ascii")
    subprocess.run(["python3", "-B", "verify.py", "check"], cwd=ROOT, check=True, timeout=60)
    print("Rebuilt browser modules, WebAssembly, embedded evidence and C source.")


if __name__ == "__main__":
    main()
