#!/usr/bin/env python3
# SPDX-License-Identifier: CC0-1.0
"""Replay rex-kanban receipts without replacing the originals."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parent
KERNELS = ("rules", "rules/channel", "rules/hold", "rules/review", "history", "flow", "flow/attention", "flow/trace", "web/gate")
COMMAND = ["b2r", "verify", "kernel.bend", "--proof", "antt", "--require-core"]


def require(condition: bool, message: str) -> None:
    if not condition:
        raise SystemExit(message)


def digest(path: Path) -> str:
    return sha256(path.read_bytes()).hexdigest()


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def inputs(directory: Path, receipt: dict) -> dict[str, str]:
    files = dict(receipt["translation"]["bendInputs"])
    if cases := receipt.get("comparison"):
        files["cases.json"] = cases["casesSha256"]
        if probe := cases.get("harness"):
            files[probe["path"]] = probe["sha256"]
    if plan := receipt.get("mutations"):
        files["mutants/mutations.json"] = plan["planSha256"]
    if receipt.get("clients"):
        files["clients/clients.json"] = receipt["clientsManifestSha256"]
        for item in receipt["clients"]:
            files["clients/" + item["file"]] = item["sha256"]
    for name, expected in files.items():
        path = directory / name
        require(path.resolve().is_relative_to(directory) and path.is_file() and digest(path) == expected,
                f"MISMATCH: {directory.name}/{name} does not match the receipt.")
    return files


def validate(directory: Path, receipt: dict) -> None:
    require(receipt["format"] == "b2r-assurance-v1" and receipt["status"] == "passed"
            and receipt["version"] == "0.5.0", "Expected a successful b2r 0.5.0 receipt.")
    inputs(directory, receipt)
    rb = receipt["readBack"]
    proof = receipt["antt"]
    trust = proof["trust"]
    require(receipt["requireCore"] and rb["equations"] == rb["confirmed"]
            and not rb["unread"] and not rb["outside"] and not rb["fallback"]
            and proof["source"]["checkedLaws"] and proof["source"]["checkedSpec"]
            and not trust["cacheUsed"] and not trust["axioms"] and not trust["holes"]
            and receipt["rattle"] == "not-run" and receipt["binaryEquivalence"] == "not-proved",
            "Read-back, proof or trust boundary changed.")
    require(receipt["coverage"] and all(law["readBack"] == "core" for law in receipt["coverage"]),
            "Missing core law coverage.")
    if comparison := receipt.get("comparison"):
        require(comparison["results"] and all(row[key] == row["expected"]
                for row in comparison["results"] for key in ("native", "rust", "wasm")),
                "Cross-target cases did not agree.")
    if plan := receipt.get("mutations"):
        expected = load(directory / "mutants/mutations.json")["mutations"]
        require([(m["name"], m["expect"]["law"]) for m in expected] ==
                [(m["name"], m["target"]["law"]) for m in plan["results"]],
                "The receipt does not cover this plan.")
        for m in plan["results"]:
            require(any(r["name"] == m["target"]["law"] and r["status"] == "refuted"
                        for r in m["refuted"]), "Missing refutation: " + m["name"])


def replay(directory: Path, receipt: dict, temp: Path) -> None:
    validate(directory, receipt)
    cmd = [*COMMAND, "--crate-name", receipt["translation"]["crateName"],
           "--laws", receipt["sourceProof"]["laws"]]
    if receipt.get("clients"):
        clients = temp / "clients"
        clients.mkdir()
        for name in ["clients.json", *(c["file"] for c in receipt["clients"])]:
            shutil.copyfile(directory / "clients" / name, clients / name)
        cmd.extend(["--clients", str(clients)])
    if receipt.get("mutations"):
        cmd.extend(["--mutations", "mutants"])
    if comparison := receipt.get("comparison"):
        cmd.extend(["--compare", "native,wasm,rust"])
        if probe := comparison.get("harness"):
            cmd.extend(["--compare-harness", probe["path"]])
    target = temp / "fresh.json"
    subprocess.run([*cmd, "--receipt", str(target)], cwd=directory, check=True, timeout=1200)
    fresh = load(target)
    validate(directory, fresh)
    for key in sorted(receipt.keys() | fresh.keys()):
        require(key in receipt and key in fresh and fresh[key] == receipt[key],
                f"Different {key}: {directory.relative_to(ROOT)}. Use the release toolchain.")


def change(temp: Path, mutant: bool) -> None:
    original = ROOT / "rules"
    for name in ("kernel.bend", "MutantLaws.bend"):
        shutil.copyfile(original / name, temp / name)
    plan = load(original / "mutants/mutations.json")
    edit = next(m for m in plan["mutations"] if m["name"] == "ignore-seal")
    print(f'{edit["name"]}: {edit["find"]} -> {edit["replace"]}', flush=True)
    cmd = [*COMMAND, "--crate-name", "terminal_rules", "--laws", "MutantLaws.bend",
           "--receipt", "trial.json"]
    if mutant:
        (temp / "mutants").mkdir()
        plan["mutations"] = [edit]
        (temp / "mutants/mutations.json").write_text(json.dumps(plan))
        subprocess.run([*cmd, "--mutations", "mutants"], cwd=temp, check=True, timeout=240)
        trial = load(temp / "trial.json")
        validate(temp, trial)
        results = trial["mutations"]["results"][0]["refuted"]
    else:
        kernel = temp / "kernel.bend"
        text = kernel.read_text()
        require(text.count(edit["find"]) == 1, "Cannot make an unambiguous edit.")
        kernel.write_text(text.replace(edit["find"], edit["replace"]))
        run = subprocess.run(cmd, cwd=temp, text=True, capture_output=True, timeout=240)
        require(run.returncode != 0 and not (temp / "trial.json").exists(),
                "The broken rule unexpectedly passed.")
        refusal = json.loads(run.stderr)
        require(refusal["stage"] == "antt" and refusal["kind"] == "antt-declaration-failed",
                run.stderr)
        results = refusal["antt"]["laws"]
    witness = next((r for r in results if r["name"] == "changed_plan" and r["status"] == "refuted"), None)
    require(witness is not None, "A failure is not enough: changed_plan must be refuted.")
    print("REFUTED changed_plan:", witness["detail"])
    print("You saw seal 41. The plan now has seal 42. The broken check accepts the old answer.")


def validate_adapter_mutants() -> list[dict]:
    plan_path = ROOT / "adapter-mutants.json"
    require(plan_path.is_file(), "Missing adapter-mutants.json.")
    plan = load(plan_path)
    require(plan.get("format") == "rk-adapter-mutants-v1" and isinstance(plan.get("mutations"), list),
            "Invalid adapter-mutants.json format.")
    required_laws: set[tuple[str, str]] = set()
    for name in KERNELS:
        receipt = load(ROOT / name / "receipts/general.json")
        for row in receipt["coverage"]:
            required_laws.add((name, row["law"]))
    covered: set[tuple[str, str]] = set()
    names_seen: set[str] = set()
    for m in plan["mutations"]:
        mname = m.get("name", "")
        require(bool(mname) and mname not in names_seen, f"Duplicate or empty adapter mutant name: {mname}")
        names_seen.add(mname)
        kernel = m.get("kernel", "")
        require(kernel in KERNELS, f"Unknown kernel in adapter mutant {mname}: {kernel}")
        rel = m.get("file", "")
        target = (ROOT / rel).resolve()
        require(target.is_relative_to(ROOT) and target.is_file(), f"Missing adapter file in {mname}: {rel}")
        find = m.get("find", "")
        replace = m.get("replace", "")
        require(bool(find) and find != replace, f"Invalid find/replace in {mname}")
        text = target.read_text(encoding="utf-8")
        require(text.count(find) == 1, f"Adapter mutant {mname} find string matched {text.count(find)} times in {rel}")
        probe = m.get("probe", "")
        require(probe == "bend" or probe.startswith("js:"), f"Invalid probe in {mname}: {probe}")
        laws = m.get("laws", [])
        require(isinstance(laws, list) and len(laws) > 0, f"Adapter mutant {mname} must name at least one law.")
        for law in laws:
            require((kernel, law) in required_laws, f"Adapter mutant {mname} names unknown law {kernel}:{law}")
            covered.add((kernel, law))
    missing = sorted(required_laws - covered)
    require(not missing, f"Laws without an adapter mutant ({len(missing)}): " +
            ", ".join(f"{k}:{l}" for k, l in missing[:10]))
    return plan["mutations"]


def run_probe(tree: Path, probe: str) -> subprocess.CompletedProcess:
    if probe == "bend":
        with tempfile.TemporaryDirectory() as out_dir:
            js_out = Path(out_dir) / "ac.mjs"
            comp = subprocess.run(["bend", "adapter-check.bend", "-o", str(js_out)],
                                  cwd=tree, text=True, capture_output=True, timeout=120)
            require(comp.returncode == 0, f"Probe did not compile:\n{comp.stdout}\n{comp.stderr}")
            return subprocess.run(
                ["bun", "-e",
                 f"import m from {json.dumps(str(js_out))}; const r = m.check_all(); console.log(r); if (r !== 'OK') process.exit(1);"],
                cwd=tree, text=True, capture_output=True, timeout=30)
    _, name = probe.split(":", 1)
    return subprocess.run(["bun", "adapter-check.mjs", name],
                          cwd=tree, text=True, capture_output=True, timeout=60)


def check_adapters() -> None:
    mutations = validate_adapter_mutants()
    # Baseline: unmodified adapters must pass every probe.
    clean_bend = run_probe(ROOT, "bend")
    require(clean_bend.returncode == 0, f"Clean Bend adapter check failed:\n{clean_bend.stdout}\n{clean_bend.stderr}")
    clean_js = subprocess.run(["bun", "adapter-check.mjs"], cwd=ROOT, text=True, capture_output=True, timeout=60)
    require(clean_js.returncode == 0, f"Clean JS adapter check failed:\n{clean_js.stdout}\n{clean_js.stderr}")
    print("clean adapters OK", flush=True)
    for m in mutations:
        with tempfile.TemporaryDirectory() as folder:
            copy = Path(folder) / "tree"
            shutil.copytree(ROOT, copy, symlinks=True)
            target = copy / m["file"]
            text = target.read_text(encoding="utf-8")
            require(text.count(m["find"]) == 1, f"Ambiguous edit for {m['name']}")
            target.write_text(text.replace(m["find"], m["replace"], 1), encoding="utf-8")
            run = run_probe(copy, m["probe"])
            require(run.returncode != 0,
                    f"SURVIVED adapter mutant {m['name']} ({m['file']} -> {m['probe']}): check unexpectedly passed!")
            if reason := m.get("failure"):
                require(reason in run.stdout + run.stderr, f"Unexpected failure for {m['name']}: {run.stdout} {run.stderr}")
            print(f"REFUTED {m['name']} ({m['kernel']}: {len(m['laws'])} law(s))", flush=True)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("replay", "mutant", "change", "check", "adapter"))
    mode = parser.parse_args().mode
    start = time.monotonic()
    if mode == "check" and ((ROOT / "kanban.c").exists() or (ROOT / "KANBAN-C.sha256").exists()):
        require((ROOT / "kanban.c").is_file() and (ROOT / "KANBAN-C.sha256").is_file() and
                (ROOT / "KANBAN-C.sha256").read_text(encoding="ascii") == f"{digest(ROOT / 'kanban.c')}  kanban.c\n",
                "MISMATCH: kanban.c checksum. Verify the release archive.")
        print("check OK: kanban.c digest")
    if mode not in ("check", "adapter"):
        require(subprocess.check_output(["b2r", "--version"], text=True, timeout=30).strip() == "0.5.0",
                "Use bend2rattle 0.5.0.")
    if mode in ("mutant", "change"):
        with tempfile.TemporaryDirectory() as folder:
            change(Path(folder).resolve(), mode == "mutant")
    elif mode == "adapter":
        check_adapters()
    else:
        for name in KERNELS:
            directory = ROOT / name
            for kind in ("general", "mutants"):
                receipt = load(directory / "receipts" / (kind + ".json"))
                if mode == "check":
                    validate(directory, receipt)
                else:
                    with tempfile.TemporaryDirectory() as folder:
                        replay(directory, receipt, Path(folder).resolve())
                print(f"{mode} OK: {name}/{kind}", flush=True)
        mutations = validate_adapter_mutants()
        print(f"check OK: adapter-mutants ({len(mutations)} mutants covering all kernel laws)", flush=True)
        if mode == "replay":
            require(subprocess.check_output(["bend", "version"], text=True, timeout=20).strip()
                    == "bend 2.0.41", "Use Bend 2.0.41.")
            for proof in ("PROOF.bend", "flow/attention/bridge.bend", "flow/model-agreement.bend"):
                result = subprocess.check_output(["bend", proof, "--verdict"], cwd=ROOT,
                                                 text=True, timeout=600)
                require("ALL PROOFS CHECK" in result.splitlines(), result)
                print("BendTT:", proof, result.strip())
    print(f"{time.monotonic()-start:.1f} s")


if __name__ == "__main__":
    main()
