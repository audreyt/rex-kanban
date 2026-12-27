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
KERNELS = ("rules", "history", "flow/attention", "flow/trace")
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
        # b2r expects exactly the manifest and listed proof modules.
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
    # Wasm code generation may differ by toolchain. Compare the answers and
    # report the digest separately, never substitute the saved binary.
    for key in ("version", "locks", "translation", "readBack", "coverage", "sourceProof",
                "clients", "clientsManifestSha256", "antt", "mutations", "comparison"):
        require(fresh.get(key) == receipt.get(key), f"Different {key}: {directory.name}")
    if comparison and fresh["wasm"]["sha256"] != receipt["wasm"]["sha256"]:
        print("Different Wasm build; all supplied answers still agree.")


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


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("replay", "mutant", "change", "check"))
    mode = parser.parse_args().mode
    start = time.monotonic()
    if mode != "check":
        require(subprocess.check_output(["b2r", "--version"], text=True, timeout=30).strip() == "0.5.0",
                "Use bend2rattle 0.5.0.")
    if mode in ("mutant", "change"):
        with tempfile.TemporaryDirectory() as folder:
            change(Path(folder).resolve(), mode == "mutant")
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
        if mode == "replay":
            require(subprocess.check_output(["bend", "version"], text=True, timeout=20).strip()
                    == "bend 2.0.41", "Use Bend 2.0.41.")
            for proof in ("PROOF.bend", "flow/attention/bridge.bend"):
                result = subprocess.check_output(["bend", proof, "--verdict"], cwd=ROOT,
                                                 text=True, timeout=600)
                require("ALL PROOFS CHECK" in result.splitlines(), result)
                print("BendTT:", proof, result.strip())
    print(f"{time.monotonic()-start:.1f} s")


if __name__ == "__main__":
    main()
