#!/usr/bin/env python3
"""Verify @effect statements via Lean, emitting TAP.

    python3 check.py in.ff [--lean LEAN_BIN]
    ../shell/ff-preprocess.sh --pp BACKEND FILE | python3 check.py --stdin [--lean LEAN_BIN]
    ../shell/ff-preprocess.sh --pp node FILE | python3 check.py --stdin --prove-file FILE

Two input modes: a real file on disk (read directly -- the flat
prelude cache and standalone files like primitives.ff), or
the already-flattened program on stdin (the shell helper inlines
all definitions; the chomp layer runs it, never this file).
check.py pipes the text via `emitter.py` (file arg or `--stdin`
to match) and uses `<stdin>` as the provenance marker for piped
input. Pass `--generator <script>` to use a different generator.

`--prove-file FILE` makes FILE the unit of verification: the
generator proves only FILE's words and emits every other
annotated word's effect as an axiom (proven in that word's own
file's run). The run then reports `# proven N, assumed M` in its
TAP output, because such a run is conditional on its
dependencies' runs passing.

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

Every run also reports the file's measured contract debt
(sealed-definitions design D6): one `# sealing-debt:` TAP
diagnostic with the file's mode from `sealing.toml`
(`enforced` files prove sealed, `audit` files prove ambiently),
the measured audit-violation count, and the recorded baseline.
Debt is measured on every run (the generator is run with
`FBM_SEALING_AUDIT=1` unless the caller set it to `0`, in which
case the line says `debt=unmeasured`); per-theorem detail goes
to the JSONL report (`FBM_SEALING_AUDIT_OUT`, aggregated by
`sealing_audit_report.py`). Measured debt above the recorded
baseline is an extra failing TAP test naming the leaking
theorems, so a debt increase is never silent.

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
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
GENERATOR = HERE / "emitter.py"
sys.path.insert(0, str(HERE))
import sealing_config

THEOREM_RE = re.compile(
    r"^(?:theorem|axiom|fbm_effect|"
    r"set_option \S+ \S+ in axiom) (\S+)")
# Emitted declarations start after this line (see emitter.py). Anything
# above it -- the Lean header, pasted `@lean` blocks, Prog defs -- is not
# a theorem this pipeline reports.
DECLARATIONS_MARKER = "-- @ff-effect-declarations"
DOC_RE = re.compile(r"^/--? (.*) -/$")
ASSUMED_RE = re.compile(r"^-- ASSUMED:\s*(.*)$")
# (2.1c-ii) `fbm_effect ... @by-axiom "<justification>"` declarations
# carry the assumption in the clause itself (plus the `-- ASSUMED:`
# source comment the generator writes above them).
FBM_ASSUME_RE = re.compile(r"@(?:by-axiom|assume)\s+\"((?:[^\"\\\\]|\\\\.)*)\"")
SUMMARY_RE = re.compile(
    r"(\d+) theorem\(s\), (\d+) axiom\(s\), "
    r"(\d+) primitive\(s\), (\d+) rewrite\(s\), "
    r"(\d+) problem\(s\)")
# Lean sorry warnings: "declaration uses `sorry`" (explicit sorry/sorryAx
# in a proof term) in either quoting style, or any warning naming sorryAx.
_SORRY_WARN_RE = re.compile(r"declaration uses .?sorry|\bsorryAx\b", re.I)
# `#print axioms NAME` info messages, appended by check.py per emitted
# declaration so a sorryAx-dependent theorem can never count as proven.
AXIOMS_RE = re.compile(r"'([^']+)' depends on axioms: \[(.*)\]", re.S)
AXIOMS_EMPTY_RE = re.compile(r"'([^']+)' does not depend on any axioms")
# Generated files import sidecars (ff.lib.* modules) only when the target
# or an imported/loaded file has a sidecar. Build only those modules (and
# their Lean dependencies via Lake) so unrelated fixtures in ff/lib cannot
# block checking this file.
SIDECAR_IMPORT_RE = re.compile(r"^import (ff\.\S+)", re.M)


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


def generator_env():
    """Environment for the generator subprocess. Debt is measured
    on every run, so audit emission is on unless the caller
    explicitly set FBM_SEALING_AUDIT=0 (the debt line then says
    unmeasured rather than silently skipping)."""
    env = dict(os.environ)
    if env.get("FBM_SEALING_AUDIT") != "0":
        env["FBM_SEALING_AUDIT"] = "1"
    return env


def run_generator(src_path, generator=GENERATOR, prove_file=None):
    """Run the generator (emitter.py by default, or --generator)
    on src_path. Returns (lean_text, stderr, returncode)."""
    cmd = [sys.executable, str(generator), str(src_path)]
    if prove_file:
        cmd += ["--prove-file", str(prove_file)]
    proc = subprocess.run(cmd, capture_output=True, text=True,
                          env=generator_env())
    return proc.stdout, proc.stderr, proc.returncode


def run_generator_stdin(flat_text, generator=GENERATOR, prove_file=None):
    """Run the generator --stdin on flattened text (read from stdin).
    The theorems are named by effect text; provenance comments
    use the generator's `<stdin>` marker. Returns (lean_text,
    stderr, returncode)."""
    cmd = [sys.executable, str(generator), "--stdin"]
    if prove_file:
        cmd += ["--prove-file", str(prove_file)]
    proc = subprocess.run(
        cmd, input=flat_text, capture_output=True, text=True,
        env=generator_env())
    return proc.stdout, proc.stderr, proc.returncode


def run_lean(lake_bin, lean_bin, lean_path):
    """Run `lake env lean --json` on lean_path from lean-proof/. Returns (errors, raw_stdout, returncode, audit, axioms_by_name).

    errors is a list of (line, column, message) for severity == "error",
    plus sorry warnings promoted to errors (unsoundness, not style).
    A line that is not JSON is kept as a raw message (defensive: Lean
    should only emit one JSON object per line with --json)."""
    proc = subprocess.run(
        [lake_bin, "env", lean_bin, "--json", str(lean_path)],
        capture_output=True, text=True, cwd=str(HERE))
    errors = []
    audit = []
    axioms_by_name = {}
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
        elif str(obj.get("data", "")).startswith("FBM_AUDIT\t"):
            audit.append(obj["data"])
        elif obj.get("severity") == "warning" and _SORRY_WARN_RE.search(
                str(obj.get("data", ""))):
            # A sorry warning is unsoundness, not style: treat it as
            # an error so it reaches TAP diagnostics and fails the
            # test it belongs to instead of being dropped.
            pos = obj.get("pos") or {}
            errors.append((pos.get("line", 0), pos.get("column", 0),
                           "sorry warning as error: " + str(obj.get("data", ""))))
        elif obj.get("severity") == "information":
            data = str(obj.get("data", ""))
            m = re.search(r"' depends on axioms: \[(.*)\]\s*$", data,
                          re.S)
            if m:
                name = data[:m.start()]
                if name.startswith("'"):
                    name = name[1:]
                axioms_by_name[name] = [
                    x.strip() for x in
                    re.split(r"[,\n]", m.group(1)) if x.strip()]
            else:
                m2 = re.search(r"' does not depend on any axioms\s*$",
                               data)
                if m2:
                    name = data[:m2.start()]
                    if name.startswith("'"):
                        name = name[1:]
                    axioms_by_name[name] = []
    return errors, proc.stdout, proc.returncode, audit, axioms_by_name


def parse_theorems(lean_text):
    """Emitted theorems (and assumed axioms) in file order.

    Returns a list of (gen_line, theorem, name, assumed, is_segment).
    The name is the effect text from the nearest
    `/-- word: @effect <effect> -/` doc comment (or
    `/- word: @effect <effect> -/` provenance comment above an
    `fbm_effect` declaration) above the theorem/axiom (the
    `@effect ` tag word is stripped so it reads as the effect
    text); when no doc comment is found (e.g. a multi-line effect
    body), the name falls back to the theorem name. Snapshot
    segment obligations carry a `/- word: @snapshot ... -/` doc
    comment naming the word, effect case, ending snapshot, and
    file/line; that text is the TAP name and `is_segment` marks
    the entry so counting can exclude it from proven/assumed
    totals. `assumed` is the `-- ASSUMED: <justification>` text
    above an axiom, or None for proven theorems."""
    lines = lean_text.splitlines()
    theorems = []
    start = 0
    for idx, line in enumerate(lines):
        if line.strip() == DECLARATIONS_MARKER:
            start = idx + 1
            break
    for i, line in enumerate(lines):
        if i < start:
            continue
        m = THEOREM_RE.match(line)
        if not m:
            continue
        theorem = m.group(1)
        is_axiom = "axiom " in line.split(theorem)[0]
        name = theorem
        assumed = None
        is_segment = False
        for back in lines[max(0, i - 6):i]:
            d = DOC_RE.match(back)
            if d and ": @effect " in d.group(1):
                name = d.group(1).replace(": @effect ", ": ", 1)
                is_segment = False
            elif d and ": @snapshot " in d.group(1):
                name = d.group(1)
                is_segment = True
        # The `-- ASSUMED:` comment sits directly above the declaration's
        # doc comment, with a blank line separating declarations: stop the
        # scan at that blank line, or the previous word's axiom would be
        # read as this (proven) word's assumption.
        if is_axiom or line.startswith("fbm_effect"):
            for back in reversed(lines[max(0, i - 3):i]):
                if not back.strip():
                    break
                a = ASSUMED_RE.match(back)
                if a:
                    assumed = a.group(1).strip()
                    break
            if assumed is None and line.startswith("fbm_effect"):
                m2 = FBM_ASSUME_RE.search(line)
                if m2:
                    assumed = m2.group(1).strip()
        theorems.append((i + 1, theorem, name, assumed, is_segment))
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


STANDARD_LOGIC_AXIOMS = {"propext", "Classical.choice", "Quot.sound"}


def admitted_effect_prefixes():
    """Effect declaration prefixes for words still admitted in
    lean-proof/admissions.json; a proven word whose axiom closure
    reaches one of these is a conditional proof and must stay
    visible in the per-word report and counts."""
    try:
        from emitter import lean_name
    except Exception:
        return frozenset()
    ledger_path = HERE / "admissions.json"
    try:
        ledger = json.loads(ledger_path.read_text())
    except Exception:
        return frozenset()
    prefixes = set()
    for entry in ledger:
        word = entry.get("word")
        if not word:
            continue
        base = lean_name(word) + "_effect"
        prefixes.add(base)
        for idx in range(1, 5):
            prefixes.add(f"{base}_{idx}")
    return frozenset(prefixes)


def conditional_admitted(theorems, failed, axioms_by_name, prefixes):
    """Successful declarations whose axiom closure depends on a word
    still admitted in the ledger: declaration -> (TAP name, callees)."""
    own_assumed = {t[1] for t in theorems if len(t) > 3 and t[3]}
    cond = {}
    for t in theorems:
        if len(t) > 4 and t[4]:
            continue
        decl = t[1]
        if decl in failed or decl in own_assumed:
            continue
        closure = (axioms_by_name or {}).get(decl) or []
        callees = sorted({
            a for a in closure
            if a not in STANDARD_LOGIC_AXIOMS and a != decl
            and any(a == pre or a.startswith(pre + "_") for pre in prefixes)})
        if callees:
            cond[decl] = (t[2], callees)
    return cond


def ledger_entries_for_declaration(decl, base_entries):
    """Ledger entries whose effect declaration matches `decl`: the base
    word declaration or any emitted case suffix. Fixed suffix ranges
    would miss later cases and callee closures."""
    hits = []
    for base, entries in base_entries.items():
        if decl == base or re.fullmatch(re.escape(base) + r"_\d+", decl):
            hits.extend(entries)
    return hits


def write_proven_modulo(theorems, grouped, axioms_by_name, prefixes,
                        prove_file):
    """Emit machine-derived proven-modulo accounting for public ff/lib
    words: public admitted / proven-modulo / proven-clean with the
    admission set from the proof-term axiom closure. Never hand-maintained."""
    out_path = os.environ.get("FBM_PROVEN_MODULO_OUT")
    if not out_path or not prove_file:
        return
    try:
        rel = Path(prove_file).resolve().relative_to(HERE.parent).as_posix()
    except ValueError:
        rel = Path(prove_file).as_posix()
    if "/ff/lib/" not in "/" + rel and not rel.startswith("ff/lib/"):
        return
    if rel in ("ff/lib/primitives.ff", "ff/lib/rewrites.ff"):
        # Trusted base: proven in its own run, reported separately;
        # never inflates the public proven-clean headline.
        return
    ledger_path = HERE / "admissions.json"
    try:
        ledger = json.loads(ledger_path.read_text())
    except Exception:
        ledger = []
    base_entries = {}
    for entry in ledger:
        try:
            from emitter import lean_name
            base = lean_name(entry.get("word", "")) + "_effect"
        except Exception:
            continue
        base_entries.setdefault(base, []).append(entry)
    owner_words = set()
    try:
        src_path = Path(prove_file)
        text = src_path.read_text(errors="ignore")
        for m in re.finditer(r"/\*\s*@effect(.*?)\*/", text, re.S):
            body = m.group(1)
            core_raw = body.strip()
            wm = re.match(r"^([^\s:]+):", core_raw, re.DOTALL)
            if wm:
                owner_words.add(wm.group(1))
            else:
                left = core_raw.split("==", 1)[0].split()
                if left:
                    owner_words.add(left[-1])
    except OSError:
        owner_words = set()
    rows = []
    for t in theorems:
        if len(t) > 4 and t[4]:
            continue
        decl, name = t[1], t[2]
        if decl in grouped:
            continue
        word = name.split(":", 1)[0].strip() if ":" in name else name
        if not word or word.startswith("_") or word not in owner_words:
            continue
        closure = (axioms_by_name or {}).get(decl) or []
        assumed = t[3] if len(t) > 3 else None
        if assumed is not None and assumed.strip().startswith("imported from"):
            assumed = None
        callees = sorted({
            a for a in closure
            if a not in STANDARD_LOGIC_AXIOMS and a != decl
            and any(a == pre or a.startswith(pre + "_")
                    for pre in prefixes)})
        if assumed:
            category = "public-admitted"
            own_set = [decl]
            ids = sorted({e["id"]
                          for d in own_set
                          for e in ledger_entries_for_declaration(
                              d, base_entries)})
        elif callees:
            category = "public-proven-modulo"
            ids = sorted({e["id"]
                          for d in callees
                          for e in ledger_entries_for_declaration(
                              d, base_entries)})
        else:
            category = "public-proven-clean"
            ids = []
        admission_set = own_set if assumed else callees
        rows.append({"file": rel, "word": word, "declaration": decl,
                     "category": category, "admission_set": admission_set,
                     "ledger_ids": ids})
    with open(out_path, "a", encoding="utf-8") as f:
        for row in rows:
            f.write(json.dumps(row) + "\n")


def count_results(theorems, grouped, axioms_by_name=None, prefixes=frozenset()):
    """Successful proven/assumed counts for the `# proven N, assumed M`
    summary. A declaration Lean rejected is neither proven nor assumed
    (a failed axiom proves nothing either). A successful proof whose
    axiom closure still reaches an admitted callee is conditional and
    counts as assumed, not clean proven."""
    failed = set(grouped.keys())
    cond = conditional_admitted(theorems, failed, axioms_by_name, prefixes)
    # Snapshot segment obligations are listed in TAP but are not
    # separate proven/assumed words: the composed final effect
    # carries the count, assumed once when any segment is admitted.
    counted = [t for t in theorems
               if not (len(t) > 4 and t[4])]
    n_assumed = sum(1 for t in counted
                    if len(t) > 3 and t[3] and t[1] not in failed
                    or (t[1] not in failed and t[1] in cond))
    n_proven = sum(1 for t in counted
                   if (len(t) <= 3 or not t[3]) and t[1] not in failed
                   and t[1] not in cond)
    return n_proven, n_assumed


def emit_tap(theorems, grouped, problem_lines, unmapped,
             debt_failure=None, conditional=None):
    """Print pure TAP version 13 to stdout: one test per emitted
    theorem in file order, named by effect text, generator problems
    as extra `not ok` tests after them, and unmapped errors (no
    theorem above them) last. Lean messages become `#` diagnostics
    under their failing test. Returns the number of failed tests.
    Nothing but TAP goes to stdout. A successful conditional proof
    carries its admitted-callee dependency as a caller-specific
    assumption diagnostic."""
    n = 0
    failed = 0
    conditional = conditional or {}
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
            else:
                callees = conditional.get(theorem)
                if callees:
                    _tap_name, names = callees
                    print("# CONDITIONAL: proof conditional on still-admitted callees: "
                          + ", ".join(names))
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
    if debt_failure is not None:
        # Contract debt above the recorded baseline: an extra
        # failing test, with the leaking theorems as diagnostics,
        # so the increase is visible in the gate rather than
        # buried in a proof body (design D6). Lowering the
        # baseline in sealing.toml is the reviewed record that
        # debt fell; raising it needs the same review.
        n += 1
        failed += 1
        label, debt, baseline, detail = debt_failure
        print(f"not ok {n} - sealing debt increased for {label}: "
              f"debt {debt} > baseline {baseline} "
              f"(lean-proof/sealing.toml)")
        for line in detail:
            print(f"# {line}")
    return n, failed


def _mask_quotes(text):
    """Blank out double-quoted spans (justifications, strings) so a
    named assumption inside a quoted justification cannot read as a
    declaration reference."""
    out = []
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == '"':
            j = i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == '"':
                    j += 1
                    break
                j += 1
            for k in range(i, j):
                out.append("\n" if text[k] == "\n" else " ")
            i = j
            continue
        out.append(c)
        i += 1
    return "".join(out)


def _decl_blocks(lean_text):
    """Map each emitted declaration name to its source block (from its
    declaration line to the next declaration line), for the
    error-recovery taint scan."""
    blocks = {}
    lean_text = lean_text.split("\n-- @ff-axiom-closure")[0]
    lines = lean_text.splitlines()
    matches = []
    for idx, line in enumerate(lines):
        m = THEOREM_RE.match(line)
        if m:
            matches.append((idx, m.group(1)))
    boundaries = []
    for idx, line in enumerate(lines):
        if THEOREM_RE.match(line):
            continue
        if (line.startswith("fbm_audit_thm")
                or line.startswith("#print axioms")
                or line.startswith("/-")
                or line.startswith("--")):
            boundaries.append(idx)
    bound_set = set(boundaries)
    for k, (idx, name) in enumerate(matches):
        end = matches[k + 1][0] if k + 1 < len(matches) else len(lines)
        for b in boundaries:
            if idx < b < end:
                end = b
                break
        block_lines = lines[idx:end]
        cut = len(block_lines)
        for j, bl in enumerate(block_lines):
            if j > 0 and bl.lstrip().startswith(":"):
                cut = j + 1
                break
        blocks[name] = "\n".join(block_lines[:cut])
    return blocks


def debt_of(records):
    """Measured contract debt and leaking-theorem detail from
    audit records: sealed Prog traversals + non-direct callee
    applications + model references + static unfolding forms.
    Returns (debt, leaking, proven, detail_lines)."""
    debt = 0
    leaking = 0
    proven = 0
    detail = []
    for rec in records:
        violations = (
            len(rec.get("sealed_prog", []))
            + len(rec.get("non_direct_callee", []))
            + len(rec.get("model_refs", []))
            + len(rec.get("static", [])))
        debt += violations
        if rec["kind"] == "proven":
            proven += 1
            if violations:
                leaking += 1
        if violations:
            bits = []
            if rec.get("sealed_prog"):
                bits.append("unfolds "
                            + ", ".join(rec["sealed_prog"]))
            if rec.get("non_direct_callee"):
                bits.append("applies "
                            + ", ".join(rec["non_direct_callee"]))
            if rec.get("model_refs"):
                bits.append("model refs "
                            + ", ".join(rec["model_refs"]))
            if rec.get("static"):
                bits.append("static " + ", ".join(
                    f"{h['form']} {h['name']}"
                    for h in rec["static"]))
            detail.append(f"{rec['word']}: " + "; ".join(bits))
    return debt, leaking, proven, detail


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
    parser.add_argument("--prove-file", default=None, metavar="FILE",
                        help="prove only FILE's words; emit other annotated "
                             "words' effects as axioms (needs a flattened "
                             "input with file boundary marks)")
    args = parser.parse_args()

    generator = HERE / args.generator if args.generator else GENERATOR

    if args.stdin:
        flat_text = sys.stdin.read()
        lean_text, gen_stderr, gen_rc = run_generator_stdin(
            flat_text, generator, args.prove_file)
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
            src_path, generator, args.prove_file)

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
    n_primitives = n_rewrites = 0
    summary = SUMMARY_RE.search(gen_stderr)
    if summary:
        n_theorems = int(summary.group(1))
        n_primitives = int(summary.group(3))
        n_rewrites = int(summary.group(4))
        n_problems = int(summary.group(5))
    problem_lines = [l for l in gen_stderr.splitlines()
                     if l.strip().startswith("- ")]

    sidecar_modules = list(dict.fromkeys(SIDECAR_IMPORT_RE.findall(lean_text)))
    if sidecar_modules:
        build = subprocess.run(
            [lake_bin, "build", *sidecar_modules], capture_output=True,
            text=True, cwd=str(HERE))
        if build.returncode != 0:
            print("check: sidecar build failed:", file=sys.stderr)
            sys.stderr.write(build.stdout or "")
            sys.stderr.write(build.stderr or "")
            return 1

    theorems = parse_theorems(lean_text)
    # Axiom-closure scan: append one `#print axioms` per emitted
    # declaration so a sorryAx-dependent theorem (including one
    # repaired by Lean error recovery) can never count as proven.
    # check.py matches the info messages by declaration name, so a
    # sorryAx in the closure fails exactly that declaration's test.
    seen = set()
    print_lines = []
    for t in theorems:
        name = t[1]
        if name and name not in seen:
            seen.add(name)
            print_lines.append(f"#print axioms {name}")
    with tempfile.NamedTemporaryFile(prefix="lean-check-", suffix=".lean",
                                     mode="w", delete=False) as f:
        f.write(lean_text)
        if print_lines:
            f.write("\n-- @ff-axiom-closure\n")
            f.write("\n".join(print_lines))
            f.write("\n")
        lean_path = Path(f.name)

    errors, _raw, lean_rc, audit_lines, axioms_by_name = run_lean(
        lake_bin, lean_bin, lean_path)
    if lean_rc is not None and (lean_rc < 0 or lean_rc > 1):
        errors.append((0, 0,
                        f"Lean exited abnormally (rc={lean_rc}); the check "
                        f"is incomplete"))

    # Belt: a sorryAx token surviving into the generated declarations
    # (emitter regression) can never pass silently.
    marker_idx = lean_text.find(DECLARATIONS_MARKER)
    if marker_idx < 0:
        marker_idx = 0
    import emitter as _emitter
    belt_text = _emitter._lean_strip_comments(lean_text[marker_idx:])
    if re.search(r"\bsorryAx\b|\bSorryAx\b", belt_text):
        unmapped_early = (0, "generated declarations contain a sorryAx "
                             "token (emitter guard failed)")
    else:
        unmapped_early = None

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

    if unmapped_early is not None:
        unmapped.append(unmapped_early)

    # Axiom-closure failures: a declaration whose axiom closure
    # contains sorryAx (or a native_decide-generated axiom) is
    # unsound however it got there -- explicit sorryAx, an @lean or
    # sidecar cheat theorem, or Lean error recovery repairing a
    # failed segment lemma. Fail exactly that declaration's test.
    test_names = [t[1] for t in theorems]
    for name, axs in axioms_by_name.items():
        if name not in test_names:
            continue
        if name in grouped:
            continue
        bad = [a for a in axs
               if a in ("sorryAx", "SorryAx")
               or "native_decide" in a]
        if bad:
            grouped.setdefault(name, []).append(
                "sorryAx in axiom closure: depends on unsound axiom(s) "
                + ", ".join(bad)
                + " (a sorryAx-dependent theorem never counts as proven)")
    # Uncompleted closure: every emitted declaration must have
    # produced its #print axioms result; a missing record means Lean
    # terminated before the closure check finished, and silence must
    # never read as clean.
    test_names_set = set(test_names)
    for name in test_names_set:
        if name not in axioms_by_name:
            grouped.setdefault(name, []).append(
                "axiom-closure result missing (check incomplete; the "
                "declaration cannot count as proven)")
    # Error-recovery taint: a declaration whose elaboration failed
    # is sorry-repaired by Lean; any later declaration whose proof
    # references it by name inherits the repair even when Lean
    # reports no error on it. Fail the referencing declaration too.
    failed = set(grouped.keys())
    if failed:
        decl_blocks = _decl_blocks(lean_text)
        queue = list(failed)
        while queue:
            failed_name = queue.pop()
            for owner, block in decl_blocks.items():
                if owner in failed or owner == failed_name:
                    continue
                pat = re.compile(r"\b" + re.escape(failed_name) + r"\b")
                block_scan = _mask_quotes(
                    _emitter._lean_strip_comments(block))
                if re.search(r"\b(?:have|let)\s+" + re.escape(failed_name)
                             + r"\b", block_scan):
                    continue
                hit = False
                for m in pat.finditer(block_scan):
                    pre = block_scan[max(0, m.start() - 6):m.start()]
                    post = block_scan[m.end():m.end() + 4]
                    if re.search(r"have\s+$", pre):
                        continue  # local binder, not the declaration
                    if re.match(r"\s*[:=]", post):
                        continue  # binder annotation/ascription
                    hit = True
                    break
                if hit:
                    grouped.setdefault(owner, []).append(
                        "depends on failed declaration " + failed_name
                        + " (error-recovery sorry repair taints this proof)")
                    failed.add(owner)
                    queue.append(owner)

    # Sealing audit + contract debt (design D6, task 4.2):
    # collect fbm_audit_thm info lines and emitter static-scan
    # comments as records on every run (generator_env turns audit
    # emission on unless FBM_SEALING_AUDIT=0). Records go to
    # $FBM_SEALING_AUDIT_OUT as JSONL when set (the full report,
    # aggregated by sealing_audit_report.py); the debt count
    # itself is a TAP diagnostic below, checked against the
    # sealing.toml baseline for the target file.
    label = args.prove_file or (args.input or "<stdin>")
    try:
        sealing_mode, sealing_baseline, sealing_entry = \
            sealing_config.selection(
                args.prove_file or args.input)
    except sealing_config.SealingConfigError as ex:
        print(f"check: {ex}", file=sys.stderr)
        return 1
    debt_label = sealing_entry["path"] if sealing_entry else label
    records = []
    debt_measured = os.environ.get("FBM_SEALING_AUDIT") != "0"
    if debt_measured:
        static = {}
        for line in lean_text.splitlines():
            if line.startswith("-- FBM_AUDIT_STATIC\t"):
                _tag, owner, form, name = line[3:].split("\t")
                static.setdefault(owner, []).append(
                    {"form": form, "name": name})
        attached = set()
        for line in audit_lines:
            parts = line.split("\t")
            rec = {"file": label, "theorem": parts[1],
                   "word": parts[2],
                   "kind": parts[3] if len(parts) > 3 else "?"}
            if rec["kind"] == "proven" and len(parts) >= 8:
                rec["sealed_prog"] = [x for x in parts[4].split(",") if x]
                rec["non_direct_callee"] = [
                    x for x in parts[5].split(",") if x]
                rec["model_refs"] = [x for x in parts[6].split(",") if x]
                rec["simp_lemmas"] = [x for x in parts[7].split(",") if x]
            # Static findings attach to the word's first theorem
            # record only: a word with several effect cases must
            # not multiply its static debt per case.
            if rec["word"] in static and rec["word"] not in attached:
                rec["static"] = static[rec["word"]]
                attached.add(rec["word"])
            else:
                rec["static"] = []
            records.append(rec)
        # Static findings owned by proof macros (not words) ride on
        # their own record so nothing is dropped.
        for owner, hits in static.items():
            if owner not in attached:
                records.append({"file": label, "theorem": "",
                                "word": owner, "kind": "static-only",
                                "static": hits})
        out_path = os.environ.get("FBM_SEALING_AUDIT_OUT")
        if out_path:
            failed_names = set(grouped.keys())
            with open(out_path, "a") as f:
                for rec in records:
                    rec = dict(rec)
                    if rec.get("theorem") in failed_names:
                        rec["tap_verdict"] = "failed"
                    f.write(json.dumps(rec) + "\n")
        elif os.environ.get("FBM_SEALING_AUDIT") == "1":
            leaking = sum(
                1 for r in records if r.get("sealed_prog")
                or r.get("non_direct_callee") or r.get("static"))
            print(f"sealing audit: {len(records)} record(s), "
                  f"{leaking} leaking", file=sys.stderr)
    if debt_measured:
        debt, leaking, proven_audited, debt_detail = debt_of(records)
        baseline_text = (str(sealing_baseline)
                         if sealing_baseline is not None else "none")
        debt_line = (f"# sealing-debt: {debt_label} "
                     f"mode={sealing_mode} debt={debt} "
                     f"baseline={baseline_text} "
                     f"leaking={leaking}/{proven_audited}")
        debt_failure = None
        if sealing_baseline is not None and debt > sealing_baseline:
            debt_failure = (debt_label, debt, sealing_baseline,
                            debt_detail)
    else:
        baseline_text = (str(sealing_baseline)
                         if sealing_baseline is not None else "none")
        debt_line = (f"# sealing-debt: {debt_label} "
                     f"mode={sealing_mode} debt=unmeasured "
                     f"(FBM_SEALING_AUDIT=0) "
                     f"baseline={baseline_text}")
        debt_failure = None

    # Pure TAP on stdout (the plan, then one test per theorem
    # in file order, problems and unmapped errors after them).
    # Nothing else may go to stdout or prove cannot parse it;
    # the temp-file path goes to stderr instead.
    total = (len(theorems) + len(problem_lines) + len(unmapped)
             + (1 if debt_failure is not None else 0))
    prefixes = admitted_effect_prefixes()
    n_proven, n_assumed = count_results(theorems, grouped, axioms_by_name,
                                        prefixes)
    print("TAP version 13")
    print(f"1..{total}")
    # How much of this run was actually proven: with --prove-file the
    # imported words are axioms, so the run is conditional on their own
    # files' runs. Zero assumed is the whole-program (flat suite) mode.
    # Primitives and rewrites are the trusted base (assumed from
    # ff/lib/primitives.ff / ff/lib/rewrites.ff, proven in their
    # own runs), reported separately: never proven or assumed
    # library words.
    print(f"# proven {n_proven}, assumed {n_assumed}, "
          f"primitives {n_primitives}, rewrites {n_rewrites}")
    print(debt_line)
    conditional = conditional_admitted(theorems, set(grouped.keys()),
                                       axioms_by_name, prefixes)
    _n, tap_failed = emit_tap(theorems, grouped, problem_lines,
                              unmapped, debt_failure,
                              conditional=conditional)
    write_proven_modulo(theorems, grouped, axioms_by_name, prefixes,
                        args.prove_file)
    if tap_failed:
        print(f"generated Lean kept at {lean_path}", file=sys.stderr)
        return 1
    lean_path.unlink(missing_ok=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
