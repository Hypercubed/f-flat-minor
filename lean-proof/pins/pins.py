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
  proof-macro.ff — proof macros via fbm_unscoped: a macro body
      referencing use-site binders (`rest`, `qq`) and a callee
      effect theorem by plain name, with internal-name shadowing,
      must prove (`inc2`); a body referencing a nonexistent name
      must FAIL with `Unknown identifier` (`badinc`); a proof
      macro whose name ends in `Prog` (`helperProg`) must be
      invoked as-is, not rewritten by the literal-text `...Prog`
      substitution (`inc3` proves). Commented-out and raw-string
      example definitions must not be registered (no duplicate /
      unused diagnostics). Expected exit code 1 — the file
      intentionally contains a failing proof.
  proof-macro-diagnostics.ff — a duplicate proof-macro definition
      and a defined-but-unused proof macro must both be reported
      as emitter problems naming the macro (and both definition
      lines for the duplicate), with no theorem emitted for the
      ambiguous reference. Expected exit code 1.
  proof-macro-rejected-comment.ff — a commented-out macro copy in
      a rejected @lean block must not poison the live definition:
      the theorem is emitted, rejection is the only problem.
      Emitter-level (check.py aborts on generator problems).
"""
import re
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
    # Emitter diagnostics surface on stderr; TAP on stdout.
    return proc.returncode, proc.stdout + proc.stderr


def has_ok(out, word, number=None):
    """True iff a TAP success line for `word` is present. Anchored
    at line start so a `not ok` line (which contains `ok` as a
    substring) never counts as success."""
    num = number if number is not None else r"\d+"
    return re.search(rf"^ok {num} - {re.escape(word)}:", out,
                     re.M) is not None


def main():
    failures = []

    # W3b: both spellings prove.
    rc, out = run_pin("sugar-explicit.ff")
    if rc != 0:
        failures.append("sugar-explicit: expected exit 0, got "
                        f"{rc}\n{out}")
    for word in ("myzero_sugar", "myzero_explicit"):
        if not has_ok(out, word):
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
    if not has_ok(out, "mynip2", 2):
        failures.append("caught-false: mynip2 control did not "
                        f"prove\n{out}")

    # Proof macros: fbm_unscoped use-site resolution proves;
    # unknown name in a body fails loudly.
    rc, out = run_pin("proof-macro.ff")
    if rc == 0:
        failures.append("proof-macro: expected exit 1 (badinc must "
                        f"fail), got 0\n{out}")
    if not has_ok(out, "inc2", 2):
        failures.append("proof-macro: inc2 did not prove via "
                        f"fbm_unscoped use-site resolution\n{out}")
    if "not ok 3 - badinc:" not in out:
        failures.append("proof-macro: badinc did not fail as "
                        f"expected\n{out}")
    if "Unknown identifier" not in out or "no_such_name_xyz" not in out:
        failures.append("proof-macro: badinc failure is not the "
                        f"unknown-name error\n{out}")
    if not has_ok(out, "inc3", 4):
        failures.append("proof-macro: inc3 did not prove via the "
                        f"Prog-suffixed proof macro helperProg\n{out}")
    if "defined twice" in out or "defined but never used" in out:
        failures.append("proof-macro: commented/quoted example "
                        f"definition was registered as a proof "
                        f"macro\n{out}")

    # Proof-macro diagnostics: duplicate and unused definitions
    # reported by name, ambiguous reference emits no theorem.
    rc, out = run_pin("proof-macro-diagnostics.ff")
    if rc == 0:
        failures.append("proof-macro-diagnostics: expected exit 1 "
                        f"(diagnostics must fire), got 0\n{out}")
    if ("proof macro 'dup_proof' defined twice in the same file "
            "(lines 8 and 9)") not in out:
        failures.append("proof-macro-diagnostics: duplicate "
                        f"definition not reported with both lines\n{out}")
    if "proof macro 'unused_proof' (line 10): defined but never used" \
            not in out:
        failures.append("proof-macro-diagnostics: unused macro "
                        f"not reported\n{out}")
    if "0 theorem(s)" not in out:
        failures.append("proof-macro-diagnostics: ambiguous "
                        f"reference emitted a theorem\n{out}")

    # Rejected-block commented copy must not poison the live macro.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "proof-macro-rejected-comment.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    if "@by-proof (inc2_proof)" not in out:
        failures.append("proof-macro-rejected-comment: theorem "
                        f"not emitted with live macro\n{out}")
    if "1 theorem(s), 0 axiom(s), 1 problem(s)" not in out:
        failures.append("proof-macro-rejected-comment: expected "
                        f"exactly the @lean rejection problem\n{out}")
    if "ambiguously" in out or "defined twice" in out:
        failures.append("proof-macro-rejected-comment: commented "
                        f"copy poisoned the live macro\n{out}")

    if failures:
        print("PINS FAILED:")
        for f in failures:
            print(f"---\n{f}")
        return 1
    print("PINS OK: sugar-explicit 2/2 ok; "
          "caught-false mynip refused (GOAL: B = A), mynip2 ok; "
          "proof-macro inc2/inc3 ok, badinc refused (Unknown "
          "identifier); proof-macro-diagnostics duplicate+unused "
          "reported; rejected-comment copy does not poison")
    return 0


if __name__ == "__main__":
    sys.exit(main())
