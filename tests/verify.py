"""Run from a fresh extraction. Write generated datasets and logs outside the source."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("out", type=Path, help="new directory outside this project")
parser.add_argument("--godot", default="godot", help="Godot 4.8 binary on PATH or absolute path")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
out = args.out.resolve()
if out == root or root in out.parents or out.exists():
    parser.error("Use a new external output folder")
out.mkdir(parents=True)


def run(tag, script, *params, lang="en"):
    cmd = [args.godot, "--headless", "--language", lang]
    if script:
        cmd.extend(["--script", f"res://{script}.gd"])
    else:
        cmd.extend(["--fixed-fps", "30" if "--test-life" in params else "50"])
    if params:
        cmd.extend(["--", *map(str, params)])
    result = subprocess.run(cmd, cwd=root, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=240)
    (out / (tag + ".log")).write_bytes(result.stdout)
    text = result.stdout.decode("utf-8", errors="replace")
    if result.returncode or any(key in text for key in ("ERROR:", "WARNING:", "FAIL ")):
        sys.exit(f"Check failed. See {tag}.log")
    print(tag, text.strip().splitlines()[-1][:160], flush=True)
    return text


def signatures(folder):
    return {f.name: hashlib.sha256(f.read_bytes()).hexdigest()
            for f in folder.iterdir() if f.is_file()}


for locale in ("en", "de"):
    run("yard_" + locale, None, "--test-life", lang=locale)
    run("workshop_" + locale, None, "--test-ui", lang=locale)
for script in (
    "tests/rig", "tests/provider", "tests/appearance", "tests/lineages",
    "motion/check", "crowd/turn_check", "crowd/job_check", "crowd/check",
    "crowd/reuse", "population/check", "population/models", "tests/map_check",
    "models/check", "tests/workshop05", "tests/yardtext", "tests/body05",
    "tests/causes", "tests/contact_life", "tests/ledger", "tests/traffic05",
    "tests/provider_life", "tests/sweeps06", "parity06/grid", "parity06/replay",
    "host06/probe",
):
    run(script.replace("/", "_"), script)
probe = run("life", "tests/life")
summary = json.loads(next(s[11:] for s in probe.splitlines() if s.startswith("LIFE_PROBE ")))
if (summary["native"] or summary["calls"] or summary["receipts"] != 249 or
        summary["signature"] != "4c03633fbd48ffd331b87bc2c626b4c59313c60e06de5eaa092c3fe3384e7e6c"):
    sys.exit("Unexpected default ledger or provider")
run("core", "tests/core_test", out / "validation")
def check_batch(name, size):
    folder = out / name
    files = signatures(folder)
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    if set(files) != {"population.csv", "population.json", "population.tres", "manifest.json"}:
        sys.exit("Unexpected files in " + name)
    del files["manifest.json"]
    if manifest["sha256"] != files or manifest["count"] != size:
        sys.exit("Manifest mismatch in " + name)


for key in ("one", "two"):
    run(key, "core/bulk", "--count", 5000, "--seed", 84, "--out", out / key)
    check_batch(key, 5000)
digest = signatures(out / "one")
if digest != signatures(out / "two"):
    sys.exit("Non-reproducible output")
rows = json.loads((out / "one/population.json").read_text(encoding="utf-8"))
if len(rows) != 5000 or len({p["id"] for p in rows}) != 5000:
    sys.exit("Unexpected population size or duplicate ID")
print("Identical exports", digest["population.json"], flush=True)
run("mix", "core/bulk", "--count", 32, "--seed", 102, "--animals", 4,
    "--config", root / "core/example.json", "--out", out / "mix")
check_batch("mix", 44)
print("All offline checks passed.")
