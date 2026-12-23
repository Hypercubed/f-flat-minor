#!/usr/bin/env python3
"""Run the ff/lib interpreter TAP suites and fail on any real failure.

The Lean gate proves effects; it does not execute the library. A word
can therefore be rewritten into a form its effect proves while the
word itself breaks (primes __witness_trivial?, Dec 2026: the dup/or
rewrite dropped X, prime? crashed with stack underflow, and the gate
stayed green). This runner closes that hole: every
ff/lib/**/__tests__/*.test.ffp suite is preprocessed and executed, and
the run fails on a nonzero exit, a timeout, a missing TAP plan, or a
`not ok` line that is not marked TODO/SKIP (the interpreter exits 0
even when TAP assertions fail, so exit code alone is not enough).

Uses the node preprocessor/runner directly, matching the chomp gate
box; no mise required.
"""

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TIMEOUT_S = 120

PREPROCESS = [
    "node",
    "--experimental-strip-types",
    str(ROOT / "node/bin/ff-preprocess.ts"),
]
RUN = [
    "node",
    "--experimental-transform-types",
    "--disable-warning=ExperimentalWarning",
    str(ROOT / "node/bin/ff-run.ts"),
    "--no-preprocess",
    "-",
]

NOT_OK = re.compile(r"^\s*not ok\b(.*)$")
PLAN = re.compile(r"^1\.\.(\d+)\s*$", re.MULTILINE)


def run_suite(path: Path) -> list[str]:
    rel = path.relative_to(ROOT)
    try:
        pp = subprocess.run(
            PREPROCESS + [str(path)],
            capture_output=True,
            text=True,
            timeout=TIMEOUT_S,
        )
    except subprocess.TimeoutExpired:
        return [f"{rel}: preprocess timed out after {TIMEOUT_S}s"]
    if pp.returncode != 0:
        return [f"{rel}: preprocess exit {pp.returncode}\n{pp.stderr[-2000:]}"]
    try:
        run = subprocess.run(
            RUN,
            input=pp.stdout,
            capture_output=True,
            text=True,
            timeout=TIMEOUT_S,
        )
    except subprocess.TimeoutExpired:
        return [f"{rel}: run timed out after {TIMEOUT_S}s"]
    problems = []
    if run.returncode != 0:
        problems.append(f"{rel}: run exit {run.returncode}\n{run.stderr[-2000:]}")
    if not PLAN.search(run.stdout):
        problems.append(f"{rel}: no TAP plan in output\n{run.stdout[-2000:]}")
    for line in run.stdout.splitlines():
        m = NOT_OK.match(line)
        if m and "# TODO" not in m.group(1) and "# SKIP" not in m.group(1):
            problems.append(f"{rel}: {line.strip()}")
    return problems


def main() -> int:
    suites = sorted((ROOT / "ff/lib").glob("**/__tests__/*.test.ffp"))
    if not suites:
        print("interp_tests: no suites found", file=sys.stderr)
        return 1
    failures = []
    for suite in suites:
        problems = run_suite(suite)
        status = "FAIL" if problems else "ok"
        print(f"{status} {suite.relative_to(ROOT)}")
        failures.extend(problems)
    for failure in failures:
        print(failure, file=sys.stderr)
    print(f"interp_tests: {len(suites)} suites, {len(failures)} failures")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
