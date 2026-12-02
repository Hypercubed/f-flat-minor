#!/usr/bin/env python3
"""Verify @effect statements via Lean, emitting TAP.

    python3 check.py in.ff [--lean LEAN_BIN]
    ../shell/ff-preprocess.sh --pp BACKEND FILE | python3 check.py --stdin [--lean LEAN_BIN]

Two input modes: a real file on disk (read directly -- the flat
prelude cache and standalone files like the primitives test), or
the already-flattened program on stdin (the shell helper inlines
all definitions; the chomp layer runs it, never this file).
check.py pipes the text via `emitter.py` (file arg or `--stdin`
to match) and uses `<stdin>` as the provenance marker for piped
input. Pass `--generator <script>` to use a different generator.

Runs the generator on the file, passes the generated Lean to
`lake env lean --json`, and reports each result as a TAP version
13 test -- one per emitted theorem, in file order, named by the
effect text -- so `prove` can run it:

    prove --exec "python3 check.py" in.ff

The generator emits a `/-- word: @effect <effect> -/` doc comment
above every theorem. check.py finds the nearest doc comment above
each Lean error's line in the generated file (theorem order), so a
failing test reads e.g.:

    not ok 11 - bury: a b c == c a b
    # bury_effect: unsolved goals
    #   a b c : Int
    #   rest : Stack
    #   ⊢ b = a ∧ a = b

TAP is the only output (there is no --tap flag and no friendly
report): stdout is pure TAP, so `prove` and `chomp` can consume
it directly. Exit code 0 when every emitted theorem proves and
the generator reported no problems, 1 otherwise. The generated
Lean is kept in a temp file (its path is printed to stderr when
anything fails) so the reported statement can be opened at the
failing theorem.

This file is the checker; the generator stays a pure translator
(no Lean invocation, no JSON parsing in emitter.py).
"""

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
GENERATOR = HERE / "emitter.py"

THEOREM_RE = re.compile(r"^(?:theorem|axiom|fbm_effect) (\S+)")
DOC_RE = re.compile(r"^/--? (.*) -/$")
ASSUMED_RE = re.compile(r"^-- ASSUMED:\s*(.*)$")
# (2.1c-ii) `fbm_effect ... @by-axiom "<justification>"` declarations
# carry the assumption in the clause itself (plus the `-- ASSUMED:`
# source comment the generator writes above them).
FBM_ASSUME_RE = re.compile(r"@(?:by-axiom|assume)\s+\"((?:[^\"\\\\]|\\\\.)*)\"")
SUMMARY_RE = re.compile(r"(\d+) theorem\(s\) emitted, (\d+) problem\(s\)")


def resolve_lean(explicit):
    """Find the Lean binary: --lean, PATH, or ~/.elan/bin/lean."""
    if explicit:
        return explicit
    found = shutil.which("lean")
    if found:
        return found
    elan = Path.home() / ".elan" / "bin" / "lean"
    if elan.exists():
        return str(elan)
    return None


def resolve_lake(explicit):
    """Find the Lake binary: --lake, PATH, or ~/.elan/bin/lake."""
    if explicit:
        return explicit
    found = shutil.which("lake")
    if found:
        return found
    elan = Path.home() / ".elan" / "bin" / "lake"
    if elan.exists():
        return str(elan)
    return None


def run_generator(src_path, generator=GENERATOR, cache=None):
    """Run the generator (emitter.py by default, or --generator)
    on src_path. Returns (lean_text, stderr, returncode)."""
    cmd = [sys.executable, str(generator)]
    if cache is not None:
        cmd += ["--cache", str(cache)]
    cmd += [str(src_path)]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    return proc.stdout, proc.stderr, proc.returncode


def run_generator_stdin(flat_text, generator=GENERATOR, cache=None):
    """Run the generator --stdin on flattened text (read from stdin).
    The theorems are named by effect text; provenance comments
    use the generator's `<stdin>` marker. Returns (lean_text,
    stderr, returncode)."""
    cmd = [sys.executable, str(generator)]
    if cache is not None:
        cmd += ["--cache", str(cache)]
    cmd += ["--stdin"]
    proc = subprocess.run(cmd, input=flat_text, capture_output=True, text=True)
    return proc.stdout, proc.stderr, proc.returncode


CACHE_PATH = HERE / ".proof-cache.json"
CACHE_VERSION = 1
# Words whose recorded dep list misapplies when replayed through the
# explicit-dep path (bare `apply`, no same-shape/strict-backtracking
# guards that tryAutoCallee has), so replay regresses vs bare search.
# They keep bare search (correct, just not faster) per the receipt-cache
# design gap rule; the gap is reported, not papered over. Future work:
# use the guarded apply (`apply <dep> <;> (first | ...)`) in the explicit
# loop so replay matches auto-apply discipline, then drop this list.
# - dipd: recorded [dip_effect] (legit callee) but explicit replay strands
#   midpoint metas (`Spec dipProg ... = _fvar ...` stuck); bare passes.
REPLAY_DENYLIST = frozenset({"dipd_effect"})

RECEIPT_RE = re.compile(r"^RECEIPT\s+(?:auto\s+|explicit\s+)?(\S+)\s*$")
RECEIPT_HASH_RE = re.compile(r"^receipt-hash\s+(\S+)\s+([0-9a-f]+)\s*$")
RECEIPT_STATUS_RE = re.compile(r"^receipt-status\s+(\S+)\s+(replayed|searched)\s*$")
RECEIPT_COUNTS_RE = re.compile(r"receipt-cache:\s+replayed\s+(\d+),\s+searched\s+(\d+)")


def load_receipt_cache(path=None):
    p = Path(path) if path is not None else CACHE_PATH
    try:
        raw = p.read_text()
    except OSError:
        return {"version": CACHE_VERSION, "entries": {}}
    try:
        data = json.loads(raw)
    except ValueError:
        return {"version": CACHE_VERSION, "entries": {}}
    if not isinstance(data, dict) or data.get("version") != CACHE_VERSION:
        return {"version": CACHE_VERSION, "entries": {}}
    entries = data.get("entries")
    if not isinstance(entries, dict):
        return {"version": CACHE_VERSION, "entries": {}}
    return {"version": CACHE_VERSION, "entries": entries}


def save_receipt_cache_atomic(entries, path=None):
    p = Path(path) if path is not None else CACHE_PATH
    data = {"version": CACHE_VERSION, "entries": entries}
    tmp = p.with_name(p.name + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")
    tmp.rename(p)


def run_lean(lake_bin, lean_bin, lean_path):
    """Run `lake env lean --json` on lean_path from lean-proof/. Returns (errors, infos, raw_stdout, returncode).

    errors is a list of (line, column, message) for severity == "error".
    infos is a list of (line, column, message) for severity == "information"
    whose data starts with "RECEIPT" (the tactic's recorded dep list,
    receipt-cache 1.1/5.1). A line that is not JSON is kept as a raw
    message (defensive: Lean should only emit one JSON object per line
    with --json)."""
    proc = subprocess.run(
        [lake_bin, "env", lean_bin, "--json", str(lean_path)],
        capture_output=True, text=True, cwd=str(HERE))
    errors = []
    infos = []
    for line in proc.stdout.splitlines():
        line = line.strip()
        if not line:
            continue
        try:
            obj = json.loads(line)
        except json.JSONDecodeError:
            errors.append((0, 0, line))
            continue
        if obj.get("severity") == "error":
            pos = obj.get("pos") or {}
            errors.append((pos.get("line", 0), pos.get("column", 0),
                           obj.get("data", "")))
        elif obj.get("severity") == "information":
            data = obj.get("data", "")
            if isinstance(data, str) and data.startswith("RECEIPT"):
                pos = obj.get("pos") or {}
                infos.append((pos.get("line", 0), pos.get("column", 0), data))
    return errors, infos, proc.stdout, proc.returncode


def parse_theorems(lean_text):
    """Emitted theorems (and assumed axioms) in file order.

    Returns a list of (gen_line, theorem, name, assumed).     The name is
    the effect text from the nearest `/-- word: @effect <effect> -/`
    doc comment (or `/- word: @effect <effect> -/` provenance
    comment above an `fbm_effect` declaration) above the
    theorem/axiom (the `@effect ` tag word is
    stripped so it reads as the effect text); when no doc comment
    is found (e.g. a multi-line effect body), the name falls back
    to the theorem name. `assumed` is the `-- ASSUMED: <justification>`
    text above an axiom, or None for proven theorems."""
    lines = lean_text.splitlines()
    theorems = []
    for i, line in enumerate(lines):
        m = THEOREM_RE.match(line)
        if not m:
            continue
        theorem = m.group(1)
        is_axiom = line.startswith("axiom")
        name = theorem
        assumed = None
        for back in lines[max(0, i - 6):i]:
            d = DOC_RE.match(back)
            if d and ": @effect " in d.group(1):
                name = d.group(1).replace(": @effect ", ": ", 1)
        if is_axiom:
            for back in lines[max(0, i - 3):i]:
                a = ASSUMED_RE.match(back)
                if a:
                    assumed = a.group(1).strip()
        elif line.startswith("fbm_effect"):
            for back in lines[max(0, i - 3):i]:
                a = ASSUMED_RE.match(back)
                if a:
                    assumed = a.group(1).strip()
            if assumed is None:
                m2 = FBM_ASSUME_RE.search(line)
                if m2:
                    assumed = m2.group(1).strip()
        theorems.append((i + 1, theorem, name, assumed))
    return theorems


def theorem_for(theorems, gen_line):
    """The nearest theorem at or above gen_line (tolerant of Lean's
    line numbering being off by one from the file's)."""
    best = None
    for theorem in theorems:
        if theorem[0] <= gen_line + 1:
            best = theorem
        else:
            break
    return best


def emit_tap(theorems, grouped, problem_lines, unmapped):
    """Print pure TAP version 13 to stdout: one test per emitted
    theorem in file order, named by effect text, generator problems
    as extra `not ok` tests after them, and unmapped errors (no
    theorem above them) last. Lean messages become `#` diagnostics
    under their failing test. Returns the number of failed tests.
    Nothing but TAP goes to stdout."""
    n = 0
    failed = 0
    for entry in theorems:
        _gen, theorem, name = entry[0], entry[1], entry[2]
        assumed = entry[3] if len(entry) > 3 else None
        n += 1
        messages = grouped.get(theorem)
        if messages:
            failed += 1
            print(f"not ok {n} - {name}")
            for message in messages:
                first, *rest = message.splitlines() or [""]
                header = f"{theorem}: {first}" if theorem else first
                print(f"# {header}")
                for line in rest:
                    print(f"#   {line}")
        else:
            print(f"ok {n} - {name}")
            if assumed:
                print(f"# ASSUMED: {assumed}")
    for line in problem_lines:
        n += 1
        failed += 1
        desc = line.strip()
        if desc.startswith("- "):
            desc = desc[2:].strip()
        print(f"not ok {n} - {desc}")
    for gen_line, message in unmapped:
        n += 1
        failed += 1
        print(f"not ok {n} - (generated Lean, line {gen_line})")
        for line in message.splitlines():
            print(f"# {line}")
    return n, failed


def main():
    parser = argparse.ArgumentParser(
        description="Verify @effect statements via Lean, emitting "
                    "TAP version 13 on stdout.")
    parser.add_argument("input", nargs="?",
                        help=".ff / .ffp file with @effect comments "
                             "(a flat prelude cache or a standalone file; "
                             "omit with --stdin)")
    parser.add_argument("--stdin", action="store_true",
                        help="read the already-flattened program from stdin "
                             "instead of a file")
    parser.add_argument("--lean", default=None,
                        help="Lean binary (default: lean on PATH, else ~/.elan/bin/lean)")
    parser.add_argument("--lake", default=None,
                        help="Lake binary (default: lake on PATH, else ~/.elan/bin/lake)")
    parser.add_argument("--generator", default=None,
                        help="generator script (default: emitter.py)")
    parser.add_argument("--replay-only", action="store_true",
                        help="strict receipt-cache mode: a word with no "
                             "replaying cached entry fails with no fallback "
                             "search (v1: check.py-level; tactic-side "
                             "no-search is parked, see receipt-cache 4.3)")
    parser.add_argument("--cache", default=None,
                        help="receipt cache path (default: .proof-cache.json)")
    args = parser.parse_args()

    generator = HERE / args.generator if args.generator else GENERATOR

    if args.stdin:
        flat_text = sys.stdin.read()
        lean_text, gen_stderr, gen_rc = run_generator_stdin(
            flat_text, generator, args.cache)
    else:
        if not args.input:
            print("usage: python3 check.py in.ff | "
                  "../shell/ff-preprocess.sh --pp BACKEND FILE | "
                  "python3 check.py --stdin", file=sys.stderr)
            return 2
        src_path = Path(args.input)
        if not src_path.exists():
            print(f"check: no such file: {src_path}", file=sys.stderr)
            return 1
        lean_text, gen_stderr, gen_rc = run_generator(
            src_path, generator, args.cache)

    lean_bin = resolve_lean(args.lean)
    if lean_bin is None:
        print("check: Lean not found (not on PATH, no ~/.elan/bin/lean); "
              "pass --lean PATH", file=sys.stderr)
        return 1

    lake_bin = resolve_lake(args.lake)
    if lake_bin is None:
        print("check: Lake not found (not on PATH, no ~/.elan/bin/lake); "
              "pass --lake PATH", file=sys.stderr)
        return 1

    if gen_rc != 0:
        print("check: generator failed:", file=sys.stderr)
        print(gen_stderr, file=sys.stderr)
        return 1

    # Generator problems (statements dropped before Lean ever saw
    # them) are reported as-is; the Lean run below still checks
    # the theorems that were emitted.
    n_theorems = n_problems = None
    summary = SUMMARY_RE.search(gen_stderr)
    if summary:
        n_theorems, n_problems = int(summary.group(1)), int(summary.group(2))
    problem_lines = [l for l in gen_stderr.splitlines()
                     if l.strip().startswith("- ")]

    with tempfile.NamedTemporaryFile(prefix="lean-check-", suffix=".lean",
                                     mode="w", delete=False) as f:
        f.write(lean_text)
        lean_path = Path(f.name)

    # Receipt-cache metadata from the generator (4.1/4.2): theorem->hash,
    # per-theorem replayed/searched status, and totals. Missing lines
    # (old generator) mean all searched.
    hash_by_theorem = {}
    status_by_theorem = {}
    replayed = searched = None
    for line in gen_stderr.splitlines():
        s = line.strip()
        m = RECEIPT_HASH_RE.match(s)
        if m:
            hash_by_theorem[m.group(1)] = m.group(2)
            continue
        m = RECEIPT_STATUS_RE.match(s)
        if m:
            status_by_theorem[m.group(1)] = m.group(2)
            continue
        m = RECEIPT_COUNTS_RE.search(s)
        if m:
            replayed, searched = int(m.group(1)), int(m.group(2))
    theorems = parse_theorems(lean_text)
    if replayed is None or searched is None:
        # Old generator without receipt lines: everything was searched.
        replayed, searched = 0, len(theorems)
        for _gen, thm, _name, _ass in theorems:
            status_by_theorem.setdefault(thm, "searched")
    print(f"receipt-cache: replayed {replayed}, searched {searched}",
          file=sys.stderr)

    # Strict mode v1 (4.3, check.py-level): a word with no replaying
    # entry fails without accepting a fallback search result. The
    # tactic-side switch to disable auto-apply is parked (needs JAIC
    # review); here searched theorems are forced to fail even if the
    # Lean run below would pass via search. Cold cache (all searched)
    # skips the Lean run entirely, so no search is attempted, per spec.
    # Partial-miss still runs Lean (limitation -- full no-search for
    # partial needs the parked tactic switch).
    if args.replay_only and searched and replayed == 0 and theorems:
        print("TAP version 13")
        print(f"1..{len(theorems)}")
        for i, (_gen, thm, name, _ass) in enumerate(theorems, 1):
            print(f"not ok {i} - {name}")
            print(f"# {thm}: missing receipt cache entry "
                  f"(--replay-only, no search attempted)")
        print(f"receipt-cache: replayed {replayed}, searched {searched}",
              file=sys.stderr)
        return 1
    strict_fail = set()
    if args.replay_only:
        for _gen, thm, name, _ass in theorems:
            if status_by_theorem.get(thm, "searched") != "replayed":
                strict_fail.add(thm)

    errors, infos, _raw, _lean_rc = run_lean(lake_bin, lean_bin, lean_path)

    # Group errors by theorem (several Lean errors can come from
    # one theorem, e.g. bxor's two type mismatches plus the
    # unsolved goal left behind).
    grouped = {}  # theorem -> [messages]
    unmapped = []
    for gen_line, _col, message in errors:
        hit = theorem_for(theorems, gen_line)
        if hit is None:
            unmapped.append((gen_line, message))
            continue
        _gen, theorem = hit[0], hit[1]
        grouped.setdefault(theorem, []).append(message)
    if strict_fail:
        for thm in strict_fail:
            grouped.setdefault(thm, []).append(
                f"{thm}: missing receipt cache entry "
                f"(--replay-only, no fallback search)")

    # Recorded dep lists per theorem, in application order, deduplicated
    # (4.1). Attribution uses the info position's nearest theorem above,
    # exactly like errors, so per-theorem lists stay ordered.
    recorded = {}  # theorem -> [dep, ...]
    for gen_line, _col, data in infos:
        m = RECEIPT_RE.match(data.strip())
        if not m:
            continue
        dep = m.group(1)
        hit = theorem_for(theorems, gen_line)
        if hit is None:
            continue
        thm = hit[1]
        if dep == thm:
            # Self-dep can never replay (circular reference breaks the
            # macro elaboration, e.g. termination check). It arises from
            # same-shape auto-apply attribution noise; drop it -- the
            # word keeps bare search (correct, just not faster).
            continue
        lst = recorded.setdefault(thm, [])
        if dep not in lst:
            lst.append(dep)

    # Cache update after successful verification only (4.1): atomic
    # temp+rename, only re-searched entries change, orphans pruned.
    # A failed run never writes. Strict failures also never write.
    tap_failed_preview = bool(grouped) or bool(problem_lines) or bool(unmapped)
    if (not tap_failed_preview) and (not strict_fail):
        try:
            cache = load_receipt_cache(args.cache)
            entries = dict(cache.get("entries", {}))
            # No cross-file orphan pruning in v1: check.py runs per file
            # (prelude, primitives separately) and only knows that file's
            # theorems, so deleting other files' entries would wipe the
            # cache on every run. Stale entries (deleted words, old
            # versions) linger harmlessly -- they never hit (hash mismatch)
            # except renames, which share the hash and correctly reuse the
            # same deps. A manual cache delete resets if ever needed.
            # Only re-searched entries change; replayed hits stay untouched.
            # Empty lists are stored for primitive-only words (no callee
            # deps) so --replay-only passes them after seeding; assumed/
            # shape words never reach here as replayable and get no entry.
            for thm, h in hash_by_theorem.items():
                if status_by_theorem.get(thm) == "replayed":
                    continue
                if thm in REPLAY_DENYLIST:
                    continue
                deps = recorded.get(thm, [])
                entries[h] = {"word": thm, "deps": list(deps)}
            save_receipt_cache_atomic(entries, args.cache)
        except Exception as ex:
            print(f"check: receipt cache update skipped ({ex})", file=sys.stderr)

    # Pure TAP on stdout (the plan, then one test per theorem
    # in file order, problems and unmapped errors after them).
    # Nothing else may go to stdout or prove cannot parse it;
    # the temp-file path goes to stderr instead.
    total = len(theorems) + len(problem_lines) + len(unmapped)
    print("TAP version 13")
    print(f"1..{total}")
    _n, tap_failed = emit_tap(theorems, grouped, problem_lines, unmapped)
    if tap_failed:
        print(f"generated Lean kept at {lean_path}", file=sys.stderr)
        return 1
    lean_path.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
