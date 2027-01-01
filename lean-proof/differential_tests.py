#!/usr/bin/env python3
"""Differential-test the Lean interpreter model against the TS engine.

The Lean gate proves effects against `Fbm.Interp`; nothing checked
that the model matches the reference engine, so a semantic
divergence would make every proven effect a statement about a
different language. This harness closes that hole: each TAP suite
(ff/__tests__ + ff/lib/**/__tests__) is preprocessed once with the
node preprocessor (trusted, shared; running .ffp is not a goal),
and the identical token stream runs on the TS engine
(node/bin/ff-run.ts --no-preprocess) and on the Lean executable
(fbm-interp). Stdout bytes, outcome class (ok/err/exit), final
stack (Lean outcome line vs the TAP suites' own assertions cover
the TS side; the stack is compared where a case prints it), and
process exit code must agree. A curated edge-case corpus of small
ff programs (underflow, error trace, queue/stash, IO rendering,
exit, undefined words) runs the same comparison with stdin bytes
for getc.

rand/clock: the Lean side draws from a deterministic oracle; the
TS side is nondeterministic. Suites whose TS stdout differs
between two TS runs are classified nondeterministic and compared
on outcome class + TAP verdict (plan present, no non-TODO
`not ok`) instead of exact stdout; the classification is printed,
never silent.

Known divergences, documented rather than modeled:
- Quotation code identity: Lean codes are Defs indices (0 =
  empty quotation); TS user codes are negative, anon codes start
  at 256. A program printing a quotation code, or eval'ing a
  raw numeric opcode, observes the difference. No corpus case
  does this.
- Unbalanced queue borrow is rejected by both sides before
  running (TS compiler validator; Lean parser queue-balance
  validation, `.unsafe` exempting a definition).
- swap with one stack element: the TS engine leaks `undefined`
  onto the stack (only throws when printed); the model errors.
  The model is right; the corpus case prints after, where both
  error.
"""

import concurrent.futures
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEAN_EXE = ROOT / "lean-proof/.lake/build/bin/fbm-interp"
TIMEOUT_S = 180

PREPROCESS = [
    "node",
    "--experimental-strip-types",
    str(ROOT / "node/bin/ff-preprocess.ts"),
]
TS_RUN = [
    "node",
    "--experimental-transform-types",
    "--disable-warning=ExperimentalWarning",
    str(ROOT / "node/bin/ff-run.ts"),
    "--no-preprocess",
]

# Edge cases: (name, ff source, stdin bytes). Each runs on both
# engines; stdout bytes and exit-code class must match exactly.
CASES = [
    ("fact", "fact: dup 1 > [ dup 1 - fact * ] ? ; 10 fact .", b""),
    ("underflow-dup", "dup", b""),
    ("underflow-swap-print", "1 swap .", b""),
    ("underflow-binop", "1 + .", b""),
    ("div-zero", "5 0 /", b""),
    ("mod-zero", "5 0 %", b""),
    ("pow-negative", "2 -1 ^ .", b""),
    ("shift-negative", "5 -1 << . 5 -1 >> .", b""),
    ("trunc-div-mod", "-3 2 % . -3 2 / . 3 -2 % . 3 -2 / .", b""),
    ("bitwise-negative", "-5 3 & . -5 3 | . ~5 .", b""),
    ("undefined-word", "nosuchword", b""),
    ("eval-invalid", "999 eval", b""),
    ("cond-false-invalid", "0 [ nosuch ] ? 42 .", b""),
    ("cond-true-invalid", "1 [ nosuch ] ?", b""),
    ("queue-balanced", "1 2 q< . q> .", b""),
    ("queue-borrow", "q>", b""),
    ("stash-fetch", "1 2 ( 3 ) . .", b""),
    ("stash-nested", "1 ( 2 ( 3 ) . ) .", b""),
    ("fetch-empty", ")", b""),
    ("clr-depth", "1 2 clr depth .", b""),
    ("print-empty", ".", b""),
    ("putc-negative", "-1 putc", b""),
    ("putc-surrogate", "55296 putc", b""),
    ("putc-overflow", "1114112 putc", b""),
    ("getc-echo", "65 putc getc putc getc .", b"xy"),
    ("getc-eof", "getc .", b""),
    ("numbers", "0x10 0b11 + . 1_000 . -0x10 .", b""),
    ("exit-code", "3 exit 9 .", b""),
    ("exit-underflow", "exit", b""),
    ("error-trace", "65 putc dup", b""),
    ("quotation-eval", "[ 2 3 + ] eval .", b""),
    ("cons-eval", "3 [ dup * ] cons eval .", b""),
    ("symbol-push", "[ dup ] 5 swap eval .", b""),
    ("string-literal", "'Hi\\s' putc putc putc", b""),
    ("depth", "5 depth .", b""),
    ("redefine", "x: 1 ; x: 2 ; x .", b""),
]

NOT_OK = re.compile(rb"^\s*not ok\b(.*)$", re.MULTILINE)
PLAN = re.compile(rb"^1\.\.(\d+)\s*$", re.MULTILINE)
OUTCOME = re.compile(rb"outcome (ok|err|exit)(?: (-?\d+))?")


def run(cmd, data: bytes, stdin: bytes) -> subprocess.CompletedProcess:
    return subprocess.run(
        cmd, input=stdin, capture_output=True, timeout=TIMEOUT_S
    )


def lean_run(flat: Path, stdin: bytes):
    return run([str(LEAN_EXE), str(flat)], b"", stdin)


def ts_run(flat: Path, stdin: bytes):
    return run(TS_RUN + [str(flat)], b"", stdin)


def outcome_class_lean(stderr: bytes) -> str:
    m = OUTCOME.search(stderr)
    if not m:
        return "?"
    if m.group(1) == b"exit":
        return f"exit {m.group(2).decode()}"
    return m.group(1).decode()


def outcome_class_ts(rc: int) -> str:
    # TS: 0 = ok, program exit code n = exit n, 1 = thrown error
    # or validator rejection. Exit codes 0/1 from the program
    # itself are indistinguishable from ok/error on this side;
    # corpus cases avoid exit 0/1 ambiguity except exit-code (3).
    if rc == 0:
        return "ok"
    if rc == 1:
        return "err"
    return f"exit {rc}"


def tap_verdict_ok(stdout: bytes) -> bool:
    if not PLAN.search(stdout):
        return False
    return all(
        b"# TODO" in m.group(1) or b"# SKIP" in m.group(1)
        for m in NOT_OK.finditer(stdout)
    )


def first_diff(a: bytes, b: bytes) -> str:
    al, bl = a.splitlines(), b.splitlines()
    for i, (x, y) in enumerate(zip(al, bl)):
        if x != y:
            return f"line {i + 1}: lean={x!r} ts={y!r}"
    return f"line counts lean={len(al)} ts={len(bl)}"


def check_case(name: str, src: str, stdin: bytes, tmp: Path) -> list[str]:
    flat = tmp / f"case-{name}.ff"
    flat.write_text(src)
    try:
        lean = lean_run(flat, stdin)
        ts = ts_run(flat, stdin)
    except subprocess.TimeoutExpired:
        return [f"case {name}: timeout"]
    problems = []
    if lean.stdout != ts.stdout:
        problems.append(
            f"case {name}: stdout differs ({first_diff(lean.stdout, ts.stdout)})"
        )
    lc, tc = outcome_class_lean(lean.stderr), outcome_class_ts(ts.returncode)
    # Lean parse rejection (redefine) vs TS runtime throw: both err.
    if lean.returncode == 2:
        lc = "err"
    if lc != tc:
        problems.append(f"case {name}: outcome lean={lc} ts={tc}")
    return problems


def check_suite(path: Path, tmp: Path) -> tuple[list[str], bool]:
    """Returns (problems, nondeterministic)."""
    rel = path.relative_to(ROOT)
    try:
        pp = subprocess.run(
            PREPROCESS + [str(path)], capture_output=True, timeout=TIMEOUT_S
        )
    except subprocess.TimeoutExpired:
        return [f"{rel}: preprocess timeout"], False
    if pp.returncode != 0:
        return [f"{rel}: preprocess exit {pp.returncode}"], False
    flat = tmp / (path.parent.name + "-" + path.name + ".flat.ff")
    flat.write_bytes(pp.stdout)
    try:
        lean = lean_run(flat, b"")
        ts1 = ts_run(flat, b"")
        ts2 = ts_run(flat, b"")
    except subprocess.TimeoutExpired:
        return [f"{rel}: run timeout"], False
    problems = []
    nondet = ts1.stdout != ts2.stdout
    if nondet:
        if not (tap_verdict_ok(lean.stdout) and tap_verdict_ok(ts1.stdout)):
            problems.append(f"{rel}: nondeterministic stdout, TAP verdict differs")
    elif lean.stdout != ts1.stdout:
        problems.append(
            f"{rel}: stdout differs ({first_diff(lean.stdout, ts1.stdout)})"
        )
    lc, tc = outcome_class_lean(lean.stderr), outcome_class_ts(ts1.returncode)
    if lc != tc:
        problems.append(f"{rel}: outcome lean={lc} ts={tc}")
    return problems, nondet


def main() -> int:
    if not LEAN_EXE.exists():
        print(f"differential: {LEAN_EXE} missing; lake build fbm-interp first",
              file=sys.stderr)
        return 1
    start = time.time()
    suites = sorted((ROOT / "ff/__tests__").glob("*.test.ffp")) + sorted(
        (ROOT / "ff/lib").glob("**/__tests__/*.test.ffp")
    )
    failures: list[str] = []
    nondet_suites = []
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        # Node startup dominates; suites/cases are independent.
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
            suite_results = list(ex.map(lambda s: check_suite(s, tmp), suites))
            case_results = list(
                ex.map(lambda c: check_case(c[0], c[1], c[2], tmp), CASES)
            )
        for suite, (problems, nondet) in zip(suites, suite_results):
            rel = suite.relative_to(ROOT)
            if nondet:
                nondet_suites.append(str(rel))
            print(f"{'FAIL' if problems else 'ok'} {rel}"
                  f"{' (nondeterministic stdout; verdict compared)' if nondet else ''}")
            failures.extend(problems)
        for (name, _, _), problems in zip(CASES, case_results):
            print(f"{'FAIL' if problems else 'ok'} case {name}")
            failures.extend(problems)
    for failure in failures:
        print(failure, file=sys.stderr)
    print(
        f"differential: {len(suites)} suites + {len(CASES)} cases, "
        f"{len(nondet_suites)} nondeterministic, {len(failures)} failures, "
        f"{time.time() - start:.1f}s"
    )
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
