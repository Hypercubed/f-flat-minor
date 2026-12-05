#!/usr/bin/env python3
"""Permanent regression pins for the new checker (Task 4.1).

Runs check.py --generator emitter.py on the pin files and asserts
the expected outcomes. Exit 0 iff every pin holds, else 1.

Pins:
  sugar-explicit.ff — W3b: coercion sugar (`N == N=0`) and the
      explicit ensures spelling of the same contract must both
      prove (the emitter elaborates both to the identical
      statement `N == (if (N = 0) then 1 else 0)`).
  caught-false.ff — W3a: a FALSE contract (`mynip` claims swap-drop
      leaves A) must be REFUSED with the residual goal stating the
      falsehood (`GOAL: B = A`); the true control (`mynip2`) must
      prove. Note the expected exit code here is 1 — the file
      intentionally contains a failing proof.
"""
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
CHECK = [sys.executable, str(ROOT / "check.py"),
         "--generator", "emitter.py"]


def run_pin(name):
    proc = subprocess.run([*CHECK, str(HERE / name)],
                          capture_output=True, text=True, cwd=ROOT)
    return proc.returncode, proc.stdout


def main():
    failures = []

    # W3b: both spellings prove.
    rc, out = run_pin("sugar-explicit.ff")
    if rc != 0:
        failures.append("sugar-explicit: expected exit 0, got "
                        f"{rc}\n{out}")
    for word in ("myzero_sugar", "myzero_explicit"):
        if f"ok " not in out or word not in out:
            failures.append(f"sugar-explicit: no ok line for {word}\n{out}")
    if "not ok" in out:
        failures.append(f"sugar-explicit: unexpected failure\n{out}")

    # W3a: false contract refused with the falsehood as residual goal;
    # true control proves.
    rc, out = run_pin("caught-false.ff")
    if rc == 0:
        failures.append("caught-false: expected exit 1 (mynip must "
                        f"fail), got 0\n{out}")
    if "not ok 1 - mynip:" not in out:
        failures.append("caught-false: mynip did not fail as "
                        f"expected\n{out}")
    if "GOAL: B = A" not in out:
        failures.append("caught-false: residual goal is not "
                        f"`GOAL: B = A`\n{out}")
    if "ok 2 - mynip2:" not in out:
        failures.append("caught-false: mynip2 control did not "
                        f"prove\n{out}")

    if failures:
        print("PINS FAILED:")
        for f in failures:
            print(f"---\n{f}")
        return 1
    print("PINS OK: sugar-explicit 2/2 ok; "
          "caught-false mynip refused (GOAL: B = A), mynip2 ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
