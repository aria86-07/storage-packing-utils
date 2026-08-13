#!/usr/bin/env python3
"""Compile StoragePacking.sol with a local solc binary."""

from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import subprocess

ROOT = pathlib.Path(__file__).resolve().parent
SOURCE = ROOT / "StoragePacking.sol"
OUTPUT = ROOT / "build"


def resolve_solc(explicit: str | None) -> str:
    path = explicit or shutil.which("solc")
    if not path:
        raise SystemExit("solc not found; pass --solc /path/to/solc")
    return path


def compile_source(solc: str, optimize: bool) -> dict:
    OUTPUT.mkdir(exist_ok=True)
    command = [solc, "--combined-json", "abi,bin", str(SOURCE)]
    if optimize:
        command += ["--optimize", "--optimize-runs", "200"]
    result = subprocess.run(command, capture_output=True, text=True)
    if result.returncode != 0:
        raise SystemExit(result.stderr.strip() or "solc failed")
    payload = json.loads(result.stdout)
    (OUTPUT / "StoragePacking.json").write_text(json.dumps(payload, indent=2) + "\n")
    return payload


def main() -> int:
    parser = argparse.ArgumentParser(description="Compile the packing contract")
    parser.add_argument("--solc", help="path to the solc binary")
    parser.add_argument("--optimize", action="store_true")
    args = parser.parse_args()
    solc = resolve_solc(args.solc)
    payload = compile_source(solc, args.optimize)
    contracts = payload.get("contracts", {})
    print(f"compiled {len(contracts)} contract(s) into build/")
    return 0 if contracts else 1


if __name__ == "__main__":
    raise SystemExit(main())
