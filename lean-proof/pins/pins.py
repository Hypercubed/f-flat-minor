#!/usr/bin/env python3
"""Permanent regression pins for the new checker (Task 4.1).

Runs check.py --generator emitter.py on the pin files and asserts
the expected outcomes. Exit 0 iff every pin holds, else 1.

Pins:
  sugar-explicit.ff — W3b: coercion sugar (`N == N=0`) and the
      explicit ensures spelling of the same contract must both
      prove (the emitter elaborates both to the identical
      statement `N == (if (N = 0) then 1 else 0)`).
  sorryax-clause.ff / sorryax-lean-cheat.ff / sorryax-lean-recover.ff /
  sorryax-snapshot-compose.ff — the sorryAx hole: a false effect proved by
  `@by-proof exact sorryAx _ false` (clause token), a cheat theorem inside
  `@lean` (token) or sorry-repaired by Lean error recovery (no token),
  and a false snapshot-composed effect whose failed segment lemma Lean
  error-recovery repairs. Each must be refused at the generator or failed
  with per-theorem attribution (`sorryAx in axiom closure`), the composed
  effect included; sorryax-control.ff keeps legitimate `@by-axiom`
  admissions green with `# ASSUMED:` reporting.
  c2-vacuous-requires.ff / c2-vacuous-binder.ff — the vacuous-hypothesis
  hole (C2): a false effect under `requires False` / `A != A` (emitter
  path) or a hand-written `fbm_effect` with an unsat `with` binder
  (macro path) must be refused naming the hypothesis and never count as
  proven; c2-control.ff keeps legitimate domain requires green and does
  not flag satisfiable-but-strong conditions.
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
  snapshot-parse.ff — snapshot parse/bound-validation regressions
      (CodeRabbit review of the parse stage): a leading snapshot
      (valid, malformed, and in an empty body) is attributed to the
      body and a malformed one suppresses the theorem; a named
      rest matching no effect rest (`..Typo`) is an unbound-name
      problem while `..R` and `...` are accepted; an arm witness
      does not cross into a different quotation but is preserved
      within its arm; diagnostics name file and line; the
      quotation shorthand `[A -- C]` and its expanded spelling
      both match the effect slot; a primed constructor field
      (`[A' A]`) introduces a witness its `ensures` may use.
      Emitter-level pin.
  proof-macro-rejected-comment.ff — a commented-out macro copy in
      a rejected @lean block must not poison the live definition:
      the theorem is emitted, rejection is the only problem.
      Emitter-level (check.py aborts on generator problems).

snapshot.ff — snapshot segment obligations (snapshot task 4.3):
      `rot` proved through a snapshot; a deliberately wrong
      snapshot (`wrong`) fails naming that segment while its final
      segment and composed effect still report; a strong-form
      `ensures` fact (`strong`) is used by the suffix; a
      branch-arm snapshot (`armw`) uses the branch fact; an
      admitted segment (`admw`) taints the final effect, charged
      once in the proven/assumed counts with segment obligations
      not counted as separate words; an `@effect` proof clause
      (`finproof`) covers only the final segment and an admitted
      final segment (`finadm`) taints precisely; a queue-picture
      witness (`qw`) is existential in the segment post; a
      witness carried through a second midpoint (`carryw`) is
      re-quantified there; a disjunctive requires mentioning
      `F != 0` (`branchw`) does not decide the flag. Expected
      exit code 1 — `wrong` intentionally fails its segment, and
      it is the only `not ok` line allowed.
  snapshot-induction.ff — a snapshot-driven `@by-induction
      R.length` names the entry measure in full: the decreases
      obligation and induction key carry `(R.length)`, never
      `(R).toNat` on the rest list. Emitter-level pin.
  snapshot-clean.ff — a snapshot inside a data-only quotation and
      an unbound snapshot name are clean problems with no theorem
      emitted. Emitter-level (check.py aborts on generator
      problems).

  capability-flags.ff / capability-flags-rejected.ff — `+CONS`
      capability flags (effect-capability-flags): a flagged caller
      composes through a flagged callee and proves, a compose-shaped
      exact statement elaborates with lookup/body ensures + grow;
      missing flag on a sequence output, +CONS/+IO cascade
      violations, specified-but-unimplemented +QUEUE, unknown and
      duplicate flags are clean emitter problems with no theorem
      emitted. Every run loads ff/lib/primitives.ff and
      ff/lib/rewrites.ff as assumed trusted base (34 primitives
      + 23 rewrites, counted separately); their own gate runs
      prove them.
  rhs-hypotheses.ff / rhs-hypotheses-undischarged.ff /
  rhs-hypotheses-rejected.ff — named RHS hypotheses + nameable
  bound objects (Option C1): ensures-side naming over
  out_code/out_body proves and composes downstream; requires-side
  named hypotheses discharge from witness callers (arithmetic
  and body-contract shapes, sealed included); an undischarged
  caller fails sealed naming the hypothesis and its type, never
  silently assuming it; a vacuous public hypothesis has no
  witness and the witness gate below rejects unwitnessed public
  named hypotheses in ff/lib; laundering (output/internal
  references), a +IO draw hypothesis, and unbound bound-object
  names are clean emitter problems.
  assume-clause-rejected.ff — the legacy assume clause is
      eliminated: an effect and a snapshot segment using it are
      clean problems naming `@by-axiom`, no theorem emitted for
      either word, `@by-axiom` control still emits. Emitter-level.
  private-admission-force-unfold.ff — private-effect-policy
      task 3.1: an admitted private word's theorem is never offered
      to callers; `w_unfold` still proves sealed by unfolding
      admitted private `_h`, `w_compose` over admitted recursive
      `_r` loses its only route and fails sealed naming `_x5frProg`.
  sealed-ruleset.ff — sealed-definitions stage 2: inferred
      allowances (own Prog, same-file private helper unfolded,
      public callee reached inside it composed through its effect)
      and `@ruleset` widening. Ambiently all prove; under
      FBM_SEALING_ENFORCE=1 `cubew` (with `@ruleset`) proves sealed
      and the identical `cubew2` (without) fails, segment
      allowances ride snapshot segments, and ambient emitter output
      carries no `allow`. Expected sealed exit code 1.
  sealed-ruleset-parse.ff — unknown/misplaced/duplicate `@ruleset`,
      `@unfolding` rejection, duplicate/malformed `fbm_ruleset`
      declarations, unknown snapshot `@ruleset`: clean problems
      naming effect/snapshot and line, control word still emits.
      Emitter-level pin. (This is also the task-4.3 unknown-
      `@ruleset` pin.)
  sealed-enforcement.ff — stage 3 (task 4.3): a shuffle composed
      through its effect mid-chain proves sealed; a caller needing
      more than its callee's contract fails sealed naming the
      sealed definition, mid-chain and alias-shaped alike. Error
      effects likewise: an alias to an unannotated `%` word fails
      sealed naming it, a direct primitive body and a caller
      composing the callee's error contract prove. Token-prefix
      shapes: `prefixw` (callee after own primitive tokens)
      composes sealed, `prefixbad` (insufficient contract after
      a token prefix) fails sealed naming the callee instead of
      peeling it. Ambiently all prove. Expected sealed exit
      code 1.
  sealed-audit-segments.ff — snapshot audit exemption is
      per-segment: `crossw` composes `helperw` in segment 1 but
      peels it in the final segment (its exact effect exceeds
      the callee contract), so audit debt is 1 naming
      `helperwProg` despite segment 1's composition; `composew`
      (both segments compose, the `range` shape) is audit-clean.
      Ambiently every word proves.
  sealed-simp.ff — the `tryArithUnfold`/`tryNeGuard` side-goal
      suffixes use the sealed simp set: goals needing a global
      `@[simp]` lemma outside the default ruleset fail sealed
      without a `@ruleset` widening and prove with it; ambiently
      all prove. Expected sealed exit code 1.
  sealed-body-change-{a,b}.ff — stage 3 (task 4.3): identical
      caller text, callee body changed preserving its `@effect`;
      the sealed caller proves untouched in both variants.
  quotation-contracts.ff — bound-rest stack-form body hypothesis:
      the emitted `hbody` binds the slot's named rests and
      quantifies only over the queue (never the unsatisfiable
      `∀ (R0 S0 qq0 : Stack)` form); frame-preserving (`sipw`,
      `usew`), value-form (`biw`), and concrete-quotation
      (`dupdipw`) callers prove sealed through the combinators;
      split-arm `branch` effects leave the untaken arm untyped
      while sequential `seqw` carries both slot contracts;
      a recursive word with a `branch` body (`cdw`) still proves
      inside its induction skeleton — since the exp/core sealed
      migration by composing `branch` through the okBody path
      under `ih` (ambient debt 1, only `collw`'s non-direct
      `slipw` application; `cdw` is audit-clean). Ambiently and
      sealed, every word proves.
  short-circuit-contracts.ff — split decided-arm effects:
      `or_else`/`and_also` decided arms leave the second
      quotation untyped (no `hbodyC` emitted), so generic and
      concrete callers with a crashing second quotation
      (`genw`, `genaw`, `callw`, `callaw`) prove ambiently and
      sealed through the decided arm, selected among sibling
      arms by `requires`/`lookup` discharge after grounding
      the flag binder from the body contract (both words'
      arms coexist ambiently, though `or_else`'s arms match
      `and_also`'s program shape); the undecided arm still
      requires the second contract (`undokw` proves, `undw`
      with a crashing second quotation refuses); the
      evaluate-both rewrite (`rewritew`, `biw` + `orw`) cannot
      prove the decided arm and its crashing-second caller
      (`badcallw`) fails where `callw` proves; `cdw` keeps
      the induction-skeleton branch guard. Expected exit
      code 1 ambiently and sealed — `undw`, `rewritew`, and
      `badcallw` are the only failures.
  sealed-static.ff — stage 3 (task 3.4): `@by-proof`/proof-macro
      static unfolding forms are measured debt ambiently and clean
      problems naming the definition under enforcement; own-body
      unfolding is exempt, a snapshot clause shared by two effect
      cases is charged once, and a standalone declaration after a
      proof macro is not attributed to the macro.
  Sealing config pins: sealing.toml selects exactly the seven
      audit-clean sealed-passing files enforced; a temp config (FBM_SEALING_CONFIG)
      marking a pin file enforced seals it without the env
      override, and a recorded baseline below the measured debt
      fails the run as a debt increase naming the leaking words.
      An unrecognized top-level table (`[[files]]`) is a config
      error, not a silent empty config (an explicitly empty
      config stays supported), and the audit report matches
      config entries by resolved path, so an ad-hoc `/tmp/pi.ffp`
      does not inherit `ff/lib/math/pi.ffp`'s policy by basename.
      The task-4.3 trial-diagnostic pin is deferred with task 3.5
      (bounded trial diagnostics not implemented).

Sidecar pins (temporary fixtures under ff/lib/pin_sidecar_tmp,
removed after each case): an imported file's sidecar model resolves
in the target's generated file; renaming a sidecar away fails loudly
naming the unresolved model; editing a sidecar is picked up on
recheck; a forbidden token in a sidecar is rejected naming the
sidecar file; a broken sidecar fails the check with the error
attributed to the sidecar file; a sidecar outside ff/lib is rejected
by the scope guard; a proof macro defined in both @lean and the
sidecar is reported with both locations; an unused sidecar proof
macro is reported with the sidecar path and line.
"""
import fcntl
import json
import os
import re
import shutil
import signal
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
GATE_TAPS = {}
CHECK = [sys.executable, str(ROOT / "check.py"),
         "--generator", "emitter.py"]
# Rewrite candidate theorems registered in every sealed
# allowance (ff/lib/rewrites.ff order, sanitised names).
REWRITE_ALLOW = ", ".join(
    "_x5frw__" + w + "_effect" for w in (
        "swap__swap", "dup__drop", "qpush__qpull", "lnot__lnot",
        "push__drop", "depth__drop", "zero__add", "zero__sub",
        "one__mul", "zero__lor", "zero__shl", "zero__shr",
        "one__pow", "one__div", "swap__add", "swap__mul",
        "swap__land", "swap__lor", "swap__eq", "zero__eval",
        "quote__eval__dup", "quote__eval__drop", "quote__eval__swap"))
PROVE = str(ROOT.parent / "shell" / "ff-prove.sh")
SIDECAR_DIR = ROOT.parent / "ff" / "lib" / "pin_sidecar_tmp"
SIDECAR_LOCK = ROOT / "build" / "pin_sidecar.lock"
SIDECAR_HEADER = """import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff
"""
SIDECAR_BASE_FF = ("pinbase: drop 1 ; /* @effect pinbase: X == Y "
                   "ensures Y = ilog2(X) @by-proof pinbase_proof */\n")
SIDECAR_BASE_LEAN = SIDECAR_HEADER + """

def ilog2 (X : Int) : Int := 1

macro "pinbase_proof" : tactic => `(tactic| fbm_unscoped (
  have h : ilog2 X = 1 := by rfl
  fbm_verify [h]
))
"""
SIDECAR_AXIOM_FF = ("pinbase: drop 1 ; /* @effect pinbase: X == Y "
                    "ensures Y = ilog2(X) @by-axiom \"pin\" */\n")
SIDECAR_MODEL_LEAN = SIDECAR_HEADER + """

def ilog2 (X : Int) : Int := 1
"""


def clean_sidecar_dir():
    shutil.rmtree(SIDECAR_DIR, ignore_errors=True)


def write_sidecar_case(files):
    clean_sidecar_dir()
    SIDECAR_DIR.mkdir(parents=True, exist_ok=True)
    for name, content in files.items():
        (SIDECAR_DIR / name).write_text(content)


def sidecar_out(proc):
    return proc.stdout + proc.stderr


def run_pin(name):
    path = Path(name)
    if not path.is_absolute():
        path = HERE / path
    proc = subprocess.run([*CHECK, str(path)],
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


def effect_statements(stdout):
    """Map emitted word -> statement text after the colon, whitespace
    normalized, from raw generator output."""
    stmts = {}
    for ln in stdout.splitlines():
        m = re.search(r"fbm_effect\s+(\w+?)_effect\s+\S+\s*:\s*(.+)$",
                      ln.strip())
        if m:
            stmts[m.group(1)] = " ".join(m.group(2).split())
    return stmts


def has_line(out, needle):
    """True iff some line starts with `needle`. Anchored at line
    start so an `ok ...` needle never substring-matches the tail
    of a `not ok ...` failure line."""
    return re.search(rf"^{re.escape(needle)}", out,
                     re.M) is not None


def gate_run_files():
    """The annotated source files the prove gate actually runs."""
    text = (ROOT / "chompfile.toml").read_text()
    m = re.search("name = 'prove'.*?run = " + chr(39)*3 + "(.*?)" + chr(39)*3, text,
                  re.S)
    if not m:
        return None
    return re.findall(r"\.\./ff[\w/.-]+", m.group(1))


def annotated_files():
    """Every .ff/.ffp under ff/ whose text mentions @effect."""
    repo = ROOT.parent
    hits = []
    for dp, _dn, fn in os.walk(repo / "ff"):
        if "node_modules" in dp:
            continue
        for f in fn:
            if f.endswith((".ff", ".ffp")):
                p = Path(dp) / f
                try:
                    t = p.read_text(errors="ignore")
                except OSError:
                    continue
                if "@effect" in t:
                    hits.append(str(p.relative_to(repo)))
    return sorted(hits)


def check_gate_completeness(failures):
    ran = gate_run_files()
    if ran is None:
        failures.append("gate-completeness: could not read prove "
                        "run block")
        return
    have = annotated_files()
    ran_rel = sorted(x[3:] if x.startswith("../") else x for x in ran)
    missing = sorted(set(have) - set(ran_rel))
    extra = sorted(set(ran_rel) - set(have))
    if missing:
        failures.append("gate-completeness: annotated files not run by "
                        f"prove: {missing}")
    if extra:
        failures.append("gate-completeness: gate runs unannotated "
                        f"files: {extra}")


COUNT_EXPECTATIONS = HERE / "gate-count-expectations.json"
_LEDGER_REPORT_PATH = None


def check_gate_counts(failures):
    """Every gate file's proven/assumed counts must match the
    checked-in expectation, so a silent shift in either direction
    fails loudly."""
    exp = json.loads(COUNT_EXPECTATIONS.read_text())
    ran = gate_run_files()
    if ran is None:
        failures.append("gate-counts: could not read prove run "
                        "block")
        return
    global _LEDGER_REPORT_PATH
    _LEDGER_REPORT_PATH = (f"/tmp/prime-ledger-proven-modulo-"
                           f"{os.getpid()}.jsonl")
    try:
        os.unlink(_LEDGER_REPORT_PATH)
    except OSError:
        pass
    os.environ["FBM_PROVEN_MODULO_OUT"] = _LEDGER_REPORT_PATH
    for tok in ran:
        rel = tok[3:] if tok.startswith("../") else tok
        if rel not in exp:
            continue
        p = subprocess.run(["bash", "-c",
                            "cd " + str(ROOT) + " && FF_SHELL_TRACE=0 "
                            "../shell/ff-prove.sh --quiet " + tok +
                            " 2>/dev/null"],
                           capture_output=True, text=True, timeout=900)
        GATE_TAPS[tok[3:] if tok.startswith("../") else tok] = p.stdout + p.stderr
        m = re.search(r"# proven (\d+), assumed (\d+)",
                      p.stdout + p.stderr)
        if p.returncode != 0:
            failures.append(f"gate-counts: {rel} run failed rc="
                            f"{p.returncode}")
            continue
        if not m:
            failures.append(f"gate-counts: {rel} count line missing")
            continue
        got = (int(m.group(1)), int(m.group(2)))
        want = (exp[rel]["proven"], exp[rel]["assumed"])
        if got != want:
            failures.append(f"gate-counts: {rel} counts shifted "
                            f"proven/assumed got {got} want {want}")


def check_ledger_accounting(failures, report_path):
    """Aggregate the machine-derived proven-modulo closure report into
    the public admitted / proven-modulo / proven-clean headline, with
    private ledger entries separate and uncapped. The report is derived
    from proof-term axiom dependence, never hand-maintained."""
    rows = []
    try:
        with open(report_path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    rows.append(json.loads(line))
    except OSError as exc:
        failures.append(f"ledger-accounting: closure report unreadable "
                        f"{exc}")
        return None
    if not rows:
        failures.append("ledger-accounting: closure report is empty; "
                        "gate-wide public proof headline cannot be "
                        "published")
        return None
    by_word = {}
    for row in rows:
        word = row.get("word")
        if word in by_word and by_word[word]["category"] != row["category"]:
            failures.append(f"ledger-accounting: {word} contradictory "
                            f"categories "
                            f"{by_word[word]['category']} vs "
                            f"{row['category']}")
        by_word[word] = row
    counts = {"public-admitted": 0, "public-proven-modulo": 0,
              "public-proven-clean": 0}
    modulo = []
    for word in sorted(by_word):
        row = by_word[word]
        counts[row["category"]] = counts.get(row["category"], 0) + 1
        if row["category"] == "public-proven-modulo":
            modulo.append({
                "word": word,
                "file": row.get("file"),
                "declaration": row.get("declaration"),
                "admission_set": row.get("admission_set", []),
                "ledger_ids": row.get("ledger_ids", [])})
    ledger_path = ROOT / "admissions.json"
    try:
        ledger = json.loads(ledger_path.read_text())
    except Exception:
        ledger = []
    covered = {(row.get("file"), row.get("word")) for row in rows}
    for e in ledger:
        if e.get("word", "").startswith("_"):
            continue
        key = (e.get("file"), e.get("word"))
        if key not in covered:
            failures.append(
                f"ledger-accounting: public ledger {e.get('id')} "
                f"{e.get('word')} {e.get('file')} missing from closure "
                f"report")
    owner_files = set()
    for r in _scan_all_effects():
        w = r.get("word", "")
        if (w and not w.startswith("_") and r.get("file")
                and r["file"].startswith("ff/lib/")
                and r["file"] not in ("ff/lib/primitives.ff",
                                      "ff/lib/rewrites.ff")):
            owner_files.add(r["file"])
    rows_by_file = {}
    for row in rows:
        rows_by_file.setdefault(row.get("file"), []).append(row)
    for f in sorted(owner_files):
        if f not in rows_by_file:
            failures.append(f"ledger-accounting: public owner file {f} "
                            f"has no closure-report rows; headline "
                            f"would omit its public proofs")
    private_entries = [e for e in ledger
                       if e.get("word", "").startswith("_")]
    public_entries = [e for e in ledger
                      if not e.get("word", "").startswith("_")]
    prim_text = (ROOT.parent / "ff" / "lib" / "primitives.ff").read_text()
    prim_decls = len(re.findall(r"/\*\s*@effect", prim_text)) + \
        len(re.findall(r"else ERROR", prim_text))
    if any(e.get("file") == "ff/lib/primitives.ff" for e in ledger):
        failures.append("ledger-accounting: primitive assumption "
                        "entered in admissions ledger")
    rw_text = (ROOT.parent / "ff" / "lib" / "rewrites.ff").read_text()
    rw_decls = len(re.findall(r"/\*\s*@effect", rw_text))
    if any(e.get("file") == "ff/lib/rewrites.ff" for e in ledger):
        failures.append("ledger-accounting: rewrite assumption "
                        "entered in admissions ledger")
    report = {
        "trusted_base_primitives": prim_decls,
        "trusted_base_rewrites": rw_decls,
        "generated_by": "lean-proof/pins/pins.py "
                        "check_ledger_accounting (gate proof-term "
                        "closure report)",
        "public_admitted": counts.get("public-admitted", 0),
        "public_proven_modulo": counts.get("public-proven-modulo", 0),
        "public_proven_clean": counts.get("public-proven-clean", 0),
        "public_ledger_entries": len(public_entries),
        "private_ledger_entries": len(private_entries),
        "public_admission_cap": PUBLIC_ADMISSION_CAP,
        "proven_modulo": modulo}
    return report


# Named RHS hypotheses (Option C1) satisfiability-witness gate:
# every public requires-side named hypothesis in ff/lib must have
# a registered witness -- a pin caller that discharges it -- or
# the gate fails naming the word and hypothesis. No witness, no
# public requires-side hypothesis; admit @by-axiom instead,
# honestly. Entries: (file, word, hyp) -> (pin file, caller word).
NAMED_HYP_WITNESSES = {}


def scan_named_hypotheses(sources):
    """[(file, word, hyp)] for public named requires hypotheses in
    (file, text) sources. Private words are documentation under
    the force-unfold policy and are not gated."""
    out = []
    for rel, text in sources:
        for m in re.finditer(r"/\*\s*@effect(.*?)\*/", text, re.S):
            body = m.group(1)
            cm = re.search(r"\s@(by-proof|by-induction|by-axiom"
                           r"|by-shape)\b", body)
            core_raw = (body[:cm.start()] if cm else body).strip()
            word, _core = _effect_word(core_raw)
            if not word or word.startswith("_"):
                continue
            # `requires`/`when` are aliases in the emitter's
            # clause parser; gate both spellings.
            for hm in re.finditer(
                    r"\b(?:requires|when)\s+"
                    r"(h[A-Za-z0-9][A-Za-z0-9_']*)\s*:",
                    body):
                out.append((rel, word, hm.group(1)))
    return out


def check_named_hypotheses(failures, sources=None, witnesses=None):
    """Witness gate over ff/lib public named hypotheses; returns
    the scanned list for the headline print beside the ledger."""
    if sources is None:
        sources = []
        for p in _ff_files():
            rel = str(p.relative_to(ROOT.parent))
            if rel.startswith("ff/lib/"):
                sources.append((rel, p.read_text(errors="ignore")))
    if witnesses is None:
        witnesses = NAMED_HYP_WITNESSES
    found = scan_named_hypotheses(sources)
    for rel, word, hyp in found:
        if (rel, word, hyp) not in witnesses:
            failures.append(
                f"named-hypotheses: public {word} ({rel}) carries "
                f"requires hypothesis {hyp} with no registered "
                f"satisfiability witness; register a discharging "
                f"pin caller in NAMED_HYP_WITNESSES or admit the "
                f"word @by-axiom instead")
    for key, witness in witnesses.items():
        if key not in found:
            failures.append(
                f"named-hypotheses: stale witness registration "
                f"{key} -- no such public named hypothesis in ff/lib")
            continue
        # Validate the witness itself, not just its key: the pin
        # file and caller exist, the caller composes through the
        # word (not an admission), and it discharges the named
        # obligation sealed (ambient peeling would not count).
        rel, word, hyp = key
        pin_name, caller = witness
        pin_path = HERE / pin_name
        if not pin_path.is_file():
            failures.append(
                f"named-hypotheses: witness for {word}.{hyp} "
                f"names missing pin file {pin_name}")
            continue
        pin_text = pin_path.read_text(errors="ignore")
        cm = re.search(rf"^{re.escape(caller)}:\s*(.*?);\s*/\*\s*"
                       rf"@effect\s+{re.escape(caller)}:(.*?)\*/",
                       pin_text, re.M | re.S)
        if not cm:
            failures.append(
                f"named-hypotheses: witness caller {caller} for "
                f"{word}.{hyp} not found in {pin_name}")
            continue
        if not re.search(rf"\b{re.escape(word)}\b", cm.group(1)):
            failures.append(
                f"named-hypotheses: witness caller {caller} does "
                f"not call {word}; it cannot discharge {hyp}")
            continue
        if re.search(r"@(by-axiom|by-shape)\b", cm.group(2)):
            failures.append(
                f"named-hypotheses: witness caller {caller} is "
                f"admitted; a witness must prove without admission")
            continue
        proc = subprocess.run(
            [*CHECK, str(pin_path)], capture_output=True,
            text=True, cwd=ROOT,
            env=dict(os.environ, FBM_SEALING_ENFORCE="1"))
        out = proc.stdout + proc.stderr
        if not has_ok(out, caller):
            failures.append(
                f"named-hypotheses: witness caller {caller} does "
                f"not discharge {word}.{hyp} sealed\n{out}")
    return found


def main():
    failures = []

    check_gate_completeness(failures)
    check_gate_counts(failures)
    check_admission_ledger(failures)
    check_admission_gate(failures, GATE_TAPS)
    ledger_report = check_ledger_accounting(
        failures, _LEDGER_REPORT_PATH or "")
    named_hyps = check_named_hypotheses(failures)
    if _LEDGER_REPORT_PATH:
        os.environ.pop("FBM_PROVEN_MODULO_OUT", None)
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
    # W3b statement identity: the sugar and explicit spellings must
    # elaborate to the same emitted statement, not merely both prove.
    proc = subprocess.run([sys.executable, str(ROOT / "emitter.py"),
                           str(HERE / "sugar-explicit.ff"), "-"],
                          capture_output=True, text=True, cwd=ROOT)
    stmts = effect_statements(proc.stdout)
    sugar = stmts.get("myzero__sugar")
    expl = stmts.get("myzero__explicit")
    if sugar is None or expl is None:
        failures.append("sugar-explicit: could not read emitted statements"
                        f"\n{proc.stdout[-400:]}")
    elif sugar.replace(" ", "") != expl.replace(" ", ""):
        failures.append("sugar-explicit: sugar and explicit spellings "
                        f"emit different statements\n{sugar}\n{expl}")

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

    # Snapshot parse/bound-validation regressions (see docstring).
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "snapshot-parse.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "@snapshot (lean-proof/pins/snapshot-parse.ff:10): "
            "@snapshot has no assertion",
            "resttypo: @snapshot 1 "
            "(lean-proof/pins/snapshot-parse.ff:12): unbound name "
            "'..Typo'",
            'crossarm: @snapshot 2 '
            '(lean-proof/pins/snapshot-parse.ff:15): unbound name '
            '"W\'" in the ensures clause',
    ):
        if needle not in out:
            failures.append(f"snapshot-parse: missing {needle!r}\n{out}")
    for absent in ("outside a definition body",
                   "does not match an effect input slot",
                   "cannot appear in the outputs",
                   'unbound name "A\'"'):
        if absent in out:
            failures.append(f"snapshot-parse: unexpected {absent!r}\n{out}")
    for word in ("leadbad", "resttypo", "crossarm"):
        if f"{word}_effect" in proc.stdout:
            failures.append(f"snapshot-parse: {word} emitted a "
                            f"theorem despite its problem\n{out}")
    if out.count("unbound name") != 2:
        failures.append("snapshot-parse: expected exactly the "
                        f"resttypo and crossarm unbound problems\n{out}")

    # Rejected-block commented copy must not poison the live macro.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "proof-macro-rejected-comment.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    if "@by-proof (inc2_proof)" not in out:
        failures.append("proof-macro-rejected-comment: theorem "
                        f"not emitted with live macro\n{out}")
    if "1 theorem(s), 0 axiom(s), 34 primitive(s), 23 rewrite(s), 1 problem(s)" not in out:
        failures.append("proof-macro-rejected-comment: expected "
                        f"exactly the @lean rejection problem\n{out}")
    if "ambiguously" in out or "defined twice" in out:
        failures.append("proof-macro-rejected-comment: commented "
                        f"copy poisoned the live macro\n{out}")

    # Snapshot pins: segment TAP attribution and counting.
    rc, out = run_pin("snapshot.ff")
    if rc == 0:
        failures.append("snapshot: expected exit 1 (wrong segment "
                        f"must fail), got 0\n{out}")
    for needle in (
            "# proven 8, assumed 2",
            "ok 1 - rot: @snapshot 1 (line 11)",
            "ok 3 - rot: A B C == C B A",
            "not ok 4 - wrong: @snapshot 1 (line 13)",
            "ok 5 - wrong: @snapshot final segment",
            "ok 7 - strong: @snapshot 1 (line 15)",
            "ok 9 - strong: N == M",
            "ok 11 - armw: @snapshot 2 in conditional arm (line 17)",
            "ok 14 - armw: N == M",
            "# ASSUMED: segment 1: \"trust bury\"",
            "ok 18 - finproof: @snapshot 1 (line 21)",
            "ok 19 - finproof: @snapshot final segment",
            "ok 21 - finadm: @snapshot 1 (line 23)",
            "# ASSUMED: segment final segment: \"trust swap\"",
            "ok 24 - litw: @snapshot 1 (line 27)",
            "ok 26 - litw: N == 0",
            "ok 27 - qw: @snapshot 1 (line 29)",
            "ok 29 - qw: A == A",
            "ok 30 - carryw: @snapshot 1 (line 31)",
            "ok 31 - carryw: @snapshot 2 (line 31)",
            "ok 33 - carryw: A == A",
            "ok 36 - branchw: @snapshot final segment",
            "ok 37 - branchw: A F == A",
    ):
        if not has_line(out, needle):
            failures.append(f"snapshot: missing {needle!r}\n{out}")
    # `wrong`'s segment is the only deliberate failure; any other
    # `not ok` line is a regression the ok needles above must not
    # be able to mask.
    unexpected = [line for line in out.splitlines()
                  if line.startswith("not ok")
                  and not line.startswith(
                      "not ok 4 - wrong: @snapshot 1 (line 13)")
                  and not line.startswith(
                      "not ok 6 - wrong: A B == A")]
    if "sorryAx in axiom closure" not in out:
        failures.append("snapshot: wrong composed effect must fail with "
                        "axiom-closure attribution (sorry-repaired "
                        f"segment taints it)\n{out}")
    if unexpected:
        failures.append("snapshot: unexpected failure lines "
                        f"{unexpected!r}\n{out}")
    # The @effect clause covers only the final segment: the final
    # segment theorem carries it, the mid segment does not, and the
    # composed effect carries the generated composition proof.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "snapshot.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    lean = proc.stdout
    if "fbm_effect finproof_snapshot_final finproof_snapshot_final_prog @by-proof (fbm_verify)" not in lean:
        failures.append("snapshot: finproof final segment does not "
                        f"carry the @effect @by-proof clause\n{lean}")
    if "fbm_effect finproof_snapshot_1 finproof_snapshot_1_prog :" not in lean:
        failures.append("snapshot: finproof first segment is not "
                        f"clause-free\n{lean}")
    if "fbm_effect finadm_snapshot_final finadm_snapshot_final_prog @by-axiom" not in lean:
        failures.append("snapshot: finadm final segment does not "
                        f"carry the @effect @by-axiom clause\n{lean}")

    # Snapshot clean problems: data-only quotation, unbound name.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "snapshot-clean.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "dataw: @snapshot "
            "(lean-proof/pins/snapshot-clean.ff:7) is inside a "
            "data-only quotation",
            "unboundw: @snapshot 1 "
            "(lean-proof/pins/snapshot-clean.ff:9): new unprimed "
            "unbound name 'Z'",
            "snapshot names were "
            "removed; drop the `name:` prefix",
            "0 theorem(s), 0 axiom(s), 34 primitive(s), 23 rewrite(s), 3 problem(s)",
    ):
        if needle not in out:
            failures.append(f"snapshot-clean: missing {needle!r}\n{out}")

    # Snapshot induction: `@by-induction R.length` entry measure.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "snapshot-induction.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "indw_snapshot_1_decreases",
            ".toNat < (R.length)",
            "(R.length) = m",
    ):
        if needle not in out:
            failures.append(
                f"snapshot-induction: missing {needle!r}\n{out}")
    if "(R).toNat" in out:
        failures.append("snapshot-induction: entry measure mapped "
                        f"to the rest alone, `(R).toNat`\n{out}")

    # Sealed-definitions stage 2: inferred allowances + rulesets.
    # Ambient output carries no allowance; enforcement emission
    # adds exactly the inferred list per theorem/segment.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "sealed-ruleset.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    if "allow [" in proc.stdout:
        failures.append("sealed-ruleset: ambient emitter output "
                        f"carries an allowance\\n{proc.stdout}")
    sealed_env = dict(os.environ, FBM_SEALING_ENFORCE="1")
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "sealed-ruleset.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    lean = proc.stdout
    for needle in (
            f"allow [viawProg, _x5fviaProg, bury_effect, {REWRITE_ALLOW}]",
            f"allow [cubewProg, {REWRITE_ALLOW}, pin_cube]",
            f"allow [cubew2Prog, {REWRITE_ALLOW}]",
            f"allow [snapcube_snapshot_1_prog, {REWRITE_ALLOW}, pin_cube]",
            f"allow [snapcube_snapshot_final_prog, {REWRITE_ALLOW}, pin_cube]",
    ):
        if needle not in lean:
            failures.append(f"sealed-ruleset: missing {needle!r}\\n"
                            f"{lean}")
    rc, out = run_pin("sealed-ruleset.ff")
    if rc != 0 or "not ok" in out:
        failures.append("sealed-ruleset: ambient run must fully "
                        f"prove (rc {rc})\\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "sealed-ruleset.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("sealed-ruleset: sealed run must fail on "
                        f"cubew2\\n{out}")
    for word in ("bury", "viaw", "cubew", "snapcube"):
        if not has_ok(out, word):
            failures.append(f"sealed-ruleset: {word} must prove "
                            f"sealed\\n{out}")
    if "not ok 4 - cubew2:" not in out:
        failures.append("sealed-ruleset: cubew2 without @ruleset "
                        f"must fail sealed\\n{out}")
    if out.count("not ok") != 1:
        failures.append("sealed-ruleset: cubew2 must be the only "
                        f"sealed failure\\n{out}")

    # private-effect-policy task 3.1: an admitted private word's
    # theorem is never offered to any caller. `w_unfold` closes by
    # unfolding admitted private `_h` (same-file allowance) and must
    # still prove sealed; `w_compose` over admitted recursive `_r`
    # loses its only route (composing `_r_effect`) and must fail
    # sealed naming `_x5frProg`, ambiently everything proves.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "private-admission-force-unfold.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT,
        env=dict(os.environ, FBM_SEALING_ENFORCE="1"))
    lean = proc.stdout
    allow_lists = re.findall(r"allow \[([^\]]*)\]", lean)
    for banned in ("_x5fh_effect", "_x5fr_effect"):
        for al in allow_lists:
            if banned in al.split(","):
                failures.append(
                    "private-admission-force-unfold: admitted private "
                    f"theorem {banned} offered in allow [{al}]\n{lean}")
    for needle in (f"allow [w__unfoldProg, _x5fhProg, {REWRITE_ALLOW}]",
                   f"allow [w__composeProg, {REWRITE_ALLOW}]"):
        if needle not in lean:
            failures.append("private-admission-force-unfold: missing "
                            f"{needle!r}\n{lean}")
    rc, out = run_pin("private-admission-force-unfold.ff")
    if rc != 0 or "not ok" in out:
        failures.append("private-admission-force-unfold: ambient run "
                        f"must fully prove (rc {rc})\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "private-admission-force-unfold.ff")],
        capture_output=True, text=True, cwd=ROOT,
        env=dict(os.environ, FBM_SEALING_ENFORCE="1"))
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("private-admission-force-unfold: sealed run "
                        f"must fail on w_compose\n{out}")
    if not has_ok(out, "w_unfold"):
        failures.append("private-admission-force-unfold: w_unfold must "
                        f"prove sealed by unfolding\n{out}")
    if "not ok 4 - w_compose:" not in out:
        failures.append("private-admission-force-unfold: w_compose "
                        f"must fail sealed without _r_effect\n{out}")
    if "_x5frProg may not be unfolded" not in out:
        failures.append("private-admission-force-unfold: failure must "
                        f"name the sealed definition\n{out}")
    if out.count("not ok") != 1:
        failures.append("private-admission-force-unfold: w_compose "
                        f"must be the only sealed failure\n{out}")

    # Legacy assume clause eliminated (private-effect-policy
    # task 4.1): effect and snapshot uses are clean problems naming
    # `@by-axiom`, no theorem for either word, control emits.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "assume-clause-rejected.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    # 2 problems on stderr; the effect one also rides stdout.
    if out.count("is eliminated: @by-axiom") != 3:
        failures.append("assume-clause-rejected: expected exactly "
                        f"the effect and snapshot rejections\n{out}")
    for word in ("badw_effect", "snapw_effect"):
        if word in proc.stdout:
            failures.append(f"assume-clause-rejected: {word} "
                            f"emitted despite rejection\n{out}")
    if "fbm_effect controlw_effect controlwProg" not in proc.stdout:
        failures.append("assume-clause-rejected: @by-axiom control "
                        f"did not emit\n{out}")
    if "0 theorem(s), 1 axiom(s), 34 primitive(s), 23 rewrite(s), 2 problem(s)" not in out:
        failures.append("assume-clause-rejected: expected 0 "
                        f"theorems, 1 axiom, 2 problems\n{out}")

    # Verified rewrites (verified-rewrite-optimizations): TS
    # optimizer peephole rules stated in ff/lib/rewrites.ff
    # (prelude trusted base, proven in its gate run); every pin
    # word (identity, algebraic, swap-commutativity, mid-chain)
    # proves through automation.
    rc, out = run_pin("verified-rewrites.ff")
    if rc != 0 or "not ok" in out:
        failures.append("verified-rewrites: pin must prove "
                        f"(rc {rc})\n{out}")
    if "# proven 27, assumed 0, primitives 34, rewrites 23" not in out:
        failures.append("verified-rewrites: counts drifted "
                        f"\n{out}")
    # Sealed rewrite boundary: a rewrite candidate matching a
    # sealed callee's body tokens must not bypass its contract.
    # Ambiently caller/ownzero/idpos all prove; sealed, caller
    # fails naming idposProg and ownzero (own body `0 +`) proves.
    rc, out = run_pin("sealed-rewrites.ff")
    if rc != 0 or "not ok" in out:
        failures.append("sealed-rewrites: ambient pin must prove "
                        f"(rc {rc})\n{out}")
    sealed_env = dict(os.environ, FBM_SEALING_ENFORCE="1")
    proc = subprocess.run(
        [*CHECK, str(HERE / "sealed-rewrites.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("sealed-rewrites: sealed run must fail "
                        f"(caller bypasses idpos contract)\n{out}")
    if not has_ok(out, "ownzero"):
        failures.append("sealed-rewrites: ownzero (own `0 +` "
                        f"body) must prove sealed\n{out}")
    if "not ok" not in out or "caller" not in out:
        failures.append("sealed-rewrites: caller must fail "
                        f"sealed\n{out}")
    if "idposProg" not in out:
        failures.append("sealed-rewrites: sealed failure must "
                        f"name idposProg\n{out}")

    # Sequence-slot elaboration (sequence-slot change): output
    # `[..EXPR]` emits existential code + lookup/body ensures with
    # the grow flag; map/filter models name Fbm.mapFn/filterFn;
    # head/last patterns bind their sequence rests.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "sequence-slot.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    # Per-word statement checks: extract each generated fbm_effect
    # declaration and verify its own output-body stack, lookup, and
    # growth flag (pair ordering [B, A] is top-first, so a swapped
    # pair fails here even if both names appear somewhere).
    stmts = {}
    for m in re.finditer(r"fbm_effect (\w+_effect) .*?(?=\n\n|\Z)",
                         proc.stdout, re.S):
        stmts[m.group(1)] = m.group(0)
    for word, needles in (
            ("unitw_effect", ("dispatchBody d' out_code = some out_body",
                              "s' = ([A]) ++ R0", " grow @by-axiom")),
            ("pairw_effect", ("s' = ([B, A]) ++ R0", " grow @by-axiom")),
            ("revw_effect", ("List.reverse E", " grow with (E : Stack)",
                             "@by-axiom")),
            ("mapw_effect", ("Fbm.mapFn", " grow with (A : Stack)",
                             "@by-axiom")),
            ("filterw_effect", ("Fbm.filterFn", " grow with (A : Stack)",
                                "@by-axiom")),
            ("firstw_effect", ("(T ++ [H])",)),
            ("lastw_effect", ("(T :: H)",)),
            ("tailw_effect", ("dispatchBody d'", " grow with (T : Stack)",
                              "@by-axiom")),
            # Bare whole-stack models: assert the complete output
            # expression (suffix-checked below), so an appended
            # `++ (rest)` fails instead of merely containing the
            # model name.
            ("mapbarew_effect",
             ("exact", "@by-axiom",
              "== ((Fbm.mapFn B_body defs A) ++ [])")),
            ("filterbarew_effect",
             ("exact", "@by-axiom",
              "== ((Fbm.filterFn B_body defs A) ++ [])")),
            ("headw_effect",
             ("exact", "@by-axiom", "== (Fbm.seqHead E)")),
            ("tailbarew_effect",
             ("exact", "@by-axiom", "== ((Fbm.seqTail E) ++ [])")),
            # Bare model over a quotation input: the implicit
            # frame beneath the quotation is preserved.
            ("revframew_effect",
             ("== (((List.reverse E) ++ [])) ++ (rest)",)),
            ("tailframew_effect",
             ("== (((Fbm.seqTail E) ++ [])) ++ (rest)",)),
            ("mapframew_effect",
             ("== (((Fbm.mapFn C_body defs A) ++ [])) ++ (rest)",)),
            ("filterframew_effect",
             ("== (((Fbm.filterFn C_body defs A) ++ [])) ++ (rest)",)),
            # Whole-stack input plus another output: no synthetic
            # `rest` frame is appended.
            ("tailplusw_effect",
             ("== [(1)] ++ (((Fbm.seqTail E) ++ []))",)),
            ("mapplusw_effect",
             ("== [(1)] ++ (((Fbm.mapFn B_body defs A) ++ []))",)),
            # Bare list model above a named output rest: the model
            # list splices, then the rest rides beneath it.
            ("revrestw_effect", ("== (((List.reverse E) ++ [])) ++ (R)",)),
            ("tailrestw_effect", ("== (((Fbm.seqTail E) ++ [])) ++ (R)",)),
            ("maprestw_effect",
             ("== (((Fbm.mapFn C_body defs A) ++ [])) ++ (R)",)),
            ("filterrestw_effect",
             ("== (((Fbm.filterFn C_body defs A) ++ [])) ++ (R)",))):
        stmt = stmts.get(word, "")
        for needle in needles:
            # A needle stating the output (`== ...`) must be the
            # complete output expression: the statement ends with
            # it, so trailing appendages fail.
            if needle.startswith("== "):
                if not stmt.rstrip().endswith(needle):
                    failures.append(
                        f"sequence-slot: {word} output is not "
                        f"exactly {needle!r}\n{out}")
            elif needle not in stmt:
                failures.append(
                    f"sequence-slot: {word} missing {needle!r}\n{out}")
    if "0 theorem(s), 22 axiom(s), 34 primitive(s), 23 rewrite(s), 0 problem(s)" not in out:
        failures.append(f"sequence-slot: counts drifted\n{out}")

    # Capability flags (effect-capability-flags): +CONS parses on
    # the RHS after the output picture, flagged caller composes
    # and proves, compose
    # exact statement carries dispatchBody/body ensures + grow.
    rc, out = run_pin("capability-flags.ff")
    if rc != 0 or "not ok" in out:
        failures.append("capability-flags: flagged pin must prove "
                        f"(rc {rc})\n{out}")
    if not has_ok(out, "useq"):
        failures.append("capability-flags: useq must prove through "
                        f"the flagged mkq callee\n{out}")
    if "# proven 1, assumed 4, primitives 34, rewrites 23" not in out:
        failures.append("capability-flags: counts drifted "
                        f"(proven 1, assumed 4, primitives 34, rewrites 23)\n{out}")
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "capability-flags.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    stmts = {}
    for m in re.finditer(r"fbm_effect (\w+_effect) .*?(?=\n\n|\Z)",
                         proc.stdout, re.S):
        stmts[m.group(1)] = m.group(0)
    for word, needles in (
            ("mkq_effect", ("dispatchBody d' out_code = some out_body",
                            " grow @by-axiom")),
            ("useq_effect", (" grow :",)),
            ("composew_effect", ("dispatchBody d' out_code = some out_body",
                                 "s' = T",
                                 " grow with (B_body C_body : List Tok)",
                                 "@by-axiom"))):
        stmt = stmts.get(word, "")
        for needle in needles:
            if needle not in stmt:
                failures.append(
                    f"capability-flags: {word} missing {needle!r}\n{out}")
    if "1 theorem(s), 4 axiom(s), 34 primitive(s), 23 rewrite(s), 0 problem(s)" not in out:
        failures.append(f"capability-flags: counts drifted\n{out}")

    # Capability-flag rejections: missing flag, +CONS/+IO cascade
    # violations, +QUEUE specified-but-unimplemented, unknown,
    # duplicate, LHS placement.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "capability-flags-rejected.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "noflagw: sequence-slot output allocates quotations: "
            "declare +CONS",
            "cascadew: cascade violation: body uses cons, mkq "
            "(+CONS) but the @effect does not declare +CONS",
            "iocascadew: cascade violation: body uses putc "
            "(+IO) but the @effect does not declare +IO",
            "+QUEUE on @effect queuew is specified "
            "(effect-capability-flags) but not yet implemented",
            "unknown capability flag +FOO on @effect unknownw",
            "duplicate capability flag +CONS on @effect dupw",
            "capability flag +CONS on @effect lhsw sits on the "
            "RHS, after the output picture, not on the LHS"):
        if needle not in out:
            failures.append(
                f"capability-flags-rejected: missing {needle!r}\n{out}")
    for word in ("noflagw_effect", "cascadew_effect", "iocascadew_effect",
                 "queuew_effect", "unknownw_effect", "dupw_effect",
                 "lhsw_effect"):
        if word in proc.stdout:
            failures.append(f"capability-flags-rejected: {word} "
                            f"emitted despite rejection\n{out}")
    if "0 theorem(s), 1 axiom(s), 34 primitive(s), 23 rewrite(s), 7 problem(s)" not in out:
        failures.append("capability-flags-rejected: expected 0 "
                        f"theorems, 1 axiom, 7 problems\n{out}")

    # Named RHS hypotheses (Option C1): ensures-side naming
    # proves + composes downstream; requires-side hypotheses
    # discharge from witness callers, sealed included.
    rc, out = run_pin("rhs-hypotheses.ff")
    if rc != 0 or "not ok" in out:
        failures.append("rhs-hypotheses: pin must prove ambiently "
                        f"(rc {rc})\n{out}")
    for word in ("mkqw", "useqw", "needposw", "oneposw",
                 "applyqw", "useapplyw"):
        if not has_ok(out, word):
            failures.append(f"rhs-hypotheses: {word} must prove\n{out}")
    if "# proven 6, assumed 0, primitives 34, rewrites 23" not in out:
        failures.append(f"rhs-hypotheses: counts drifted\n{out}")
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "rhs-hypotheses.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    for needle in (
            "ensures (∃ (out_body : List Tok), dispatchBody d' out_code "
            "= some out_body",
            "∧ (lookup d' out_code = some out_body))",
            "(hpos : FbmNamedHyp (0 < N))",
            "(hcontract : FbmNamedHyp (∀ (qq0 : Stack), Spec B_body"):
        if needle not in proc.stdout:
            failures.append(
                f"rhs-hypotheses: emitted statement missing "
                f"{needle!r}\n{proc.stdout[-800:]}")
    sealed_env = dict(os.environ, FBM_SEALING_ENFORCE="1")
    proc = subprocess.run(
        [*CHECK, str(HERE / "rhs-hypotheses.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    # Sealed: witness discharge closes (oneposw arithmetic,
    # useapplyw body contract); useqw's +CONS ensures composition
    # is the known sealed gap and is the only failure allowed.
    for word in ("oneposw", "useapplyw"):
        if not has_ok(out, word):
            failures.append(
                f"rhs-hypotheses: {word} must discharge sealed\n{out}")
    if out.count("not ok") != 1 or "not ok 2 - useqw:" not in out:
        failures.append(
            "rhs-hypotheses: sealed run must fail only useqw "
            f"(+CONS ensures composition gap)\n{out}")

    # Undischarged / vacuous named hypotheses: sealed callers
    # fail naming the hypothesis type, never silently assuming;
    # the witness gate rejects the vacuous public hypothesis
    # shape when it appears without a registered witness.
    proc = subprocess.run(
        [*CHECK, str(HERE / "rhs-hypotheses-undischarged.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("rhs-hypotheses-undischarged: sealed run "
                        f"must fail\n{out}")
    for word in ("needposw", "vacw"):
        if not has_ok(out, word):
            failures.append(
                f"rhs-hypotheses-undischarged: {word} must prove\n{out}")
    # Each caller independently: its own `not ok` line and its
    # own diagnostic block (lines until the next TAP result), so
    # one caller's diagnostic cannot satisfy the other's.
    blocks = {}
    cur = None
    for ln in out.splitlines():
        tm = re.match(r"(?:not )?ok \d+ - ([A-Za-z0-9_?]+):", ln)
        if tm:
            cur = tm.group(1)
            blocks.setdefault(cur, []).append(ln)
        elif cur is not None:
            blocks[cur].append(ln)
    for word, needles in (
            ("anyposw", ("undischarged named hypothesis", "0 < N",
                         "never silently assumed")),
            ("usevacw", ("undischarged named hypothesis", "a < a",
                         "never silently assumed"))):
        block = "\n".join(blocks.get(word, []))
        if not re.search(rf"^not ok \d+ - {word}:", block, re.M):
            failures.append(
                f"rhs-hypotheses-undischarged: {word} must have "
                f"its own not-ok result\n{out}")
        for needle in needles:
            if needle not in block:
                failures.append(
                    f"rhs-hypotheses-undischarged: {word} failure "
                    f"must name its undischarged hypothesis "
                    f"({needle!r})\n{out}")
    gate_failures = []
    check_named_hypotheses(
        gate_failures,
        sources=[("ff/lib/pin/vac.ff",
                  "vacw: dup ; /* @effect vacw: N == N N "
                  "requires hvac : ∀ (a : Int), a < a ∧ 0 < N */")],
        witnesses={})
    if not any("vacw" in f and "hvac" in f
               and "satisfiability witness" in f
               for f in gate_failures):
        failures.append(
            "rhs-hypotheses: witness gate must reject an "
            f"unwitnessed public named hypothesis\n{gate_failures}")
    # `when` alias is gated too, and a registered witness is
    # validated (missing pin file / non-discharging caller fail;
    # the real oneposw witness discharges needposw.hpos sealed).
    gate_failures = []
    check_named_hypotheses(
        gate_failures,
        sources=[("ff/lib/pin/vac.ff",
                  "vacw: dup ; /* @effect vacw: N == N N "
                  "when hvac : 0 < N */")],
        witnesses={})
    if not any("vacw" in f and "hvac" in f for f in gate_failures):
        failures.append(
            "rhs-hypotheses: witness gate must gate the `when` "
            f"alias\n{gate_failures}")
    gate_failures = []
    check_named_hypotheses(
        gate_failures,
        sources=[("ff/lib/pin/need.ff",
                  "needposw: dup ; /* @effect needposw: N == N N "
                  "requires hpos : 0 < N */")],
        witnesses={("ff/lib/pin/need.ff", "needposw", "hpos"):
                   ("no-such-pin.ff", "oneposw")})
    if not any("missing pin file" in f for f in gate_failures):
        failures.append(
            "rhs-hypotheses: witness validation must reject a "
            f"missing pin file\n{gate_failures}")
    gate_failures = []
    check_named_hypotheses(
        gate_failures,
        sources=[("ff/lib/pin/need.ff",
                  "needposw: dup ; /* @effect needposw: N == N N "
                  "requires hpos : 0 < N */")],
        witnesses={("ff/lib/pin/need.ff", "needposw", "hpos"):
                   ("rhs-hypotheses.ff", "oneposw")})
    if gate_failures:
        failures.append(
            "rhs-hypotheses: valid witness oneposw must pass "
            f"validation\n{gate_failures}")

    # Laundering / +IO draw / unbound bound-object rejections.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "rhs-hypotheses-rejected.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "launderw: named hypothesis hdraw is hypothesis "
            "laundering: it references M",
            "internalw: named hypothesis hlit references 'lit0'",
            "draww: named hypothesis hdraw on a +IO effect is "
            "rejected while the IO trace is unmodeled",
            "unboundw: named hypothesis hbad references 'hbodyC'",
            "outbodyw: named hypothesis hout references 'out_body'",
            "shadoww: named hypothesis hbody collides with a "
            "bound name"):
        if needle not in out:
            failures.append(
                f"rhs-hypotheses-rejected: missing {needle!r}\n{out}")
    for word in ("launderw_effect", "internalw_effect",
                 "draww_effect", "unboundw_effect",
                 "outbodyw_effect", "shadoww_effect"):
        if word in proc.stdout:
            failures.append(
                f"rhs-hypotheses-rejected: {word} emitted despite "
                f"rejection\n{out}")
    if "fbm_effect controlw_effect controlwProg" not in proc.stdout:
        failures.append("rhs-hypotheses-rejected: @by-axiom control "
                        f"did not emit\n{out}")
    if "0 theorem(s), 1 axiom(s), 34 primitive(s), 23 rewrite(s), 6 problem(s)" \
            not in out:
        failures.append("rhs-hypotheses-rejected: expected 0 "
                        f"theorems, 1 axiom, 6 problems\n{out}")

    # Contract-named helper lemma joins inferred allowance.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "rhs-hypotheses-allowance.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT,
        env=dict(os.environ, FBM_SEALING_ENFORCE="1"))
    if f"allow [allowwProg, {REWRITE_ALLOW}, pin_pos_lemma]" \
            not in proc.stdout:
        failures.append(
            "rhs-hypotheses-allowance: contract-named lemma must "
            f"join allowance\n{proc.stdout[-800:]}{proc.stderr}")

    # Sealed-ruleset parse problems (emitter-level).
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "sealed-ruleset-parse.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    out = proc.stdout + proc.stderr
    for needle in (
            "malformed fbm_ruleset declaration",
            "fbm_ruleset pin_cube_rules declared twice",
            "unknownw (line 18): @ruleset no_such_rules: "
            "unknown ruleset",
            "unfoldw (line 20): @effect has no @unfolding clause",
            "latew (line 22): @ruleset clauses sit before the "
            "proof clause",
            "duplicate @ruleset pin_cube_rules clause",
            "junkw (line 26): @effect junkw: malformed @ruleset "
            "placement",
            "snapw: @snapshot 1 "
            "(lean-proof/pins/sealed-ruleset-parse.ff:28): "
            "@ruleset no_such_rules: unknown ruleset",
            "1 theorem(s), 0 axiom(s), 34 primitive(s), 23 rewrite(s), 8 problem(s)",
            "fbm_effect controlw_effect controlwProg",
    ):
        if needle not in out:
            failures.append(f"sealed-ruleset-parse: missing "
                            f"{needle!r}\\n{out}")

    # Sealed-definitions stage 3: enforcement pins (task 4.3).
    rc, out = run_pin("sealed-enforcement.ff")
    if rc != 0 or "not ok" in out:
        failures.append("sealed-enforcement: ambient run must "
                        f"fully prove (rc {rc})\n{out}")
    if "# sealing-debt:" not in out or "mode=audit" not in out:
        failures.append("sealed-enforcement: ambient run must "
                        f"report its debt line\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "sealed-enforcement.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("sealed-enforcement: sealed run must fail "
                        f"on useinc/aliasinc/errcaller\n{out}")
    for word in ("bury", "midw", "incw", "helperw", "directmod",
                 "goodmod", "usegood", "prefixw"):
        if not has_ok(out, word):
            failures.append(f"sealed-enforcement: {word} must "
                            f"prove sealed\n{out}")
    for needle in ("not ok 5 - useinc:",
                   "sealed definition helperwProg may not be "
                   "unfolded mid-chain",
                   "not ok 6 - aliasinc:",
                   "sealed definition incwProg may not be unfolded;",
                   "not ok 7 - errcaller:",
                   "sealed definition badmodProg may not be unfolded;",
                   "not ok 12 - prefixbad:",
                   "mode=enforced"):
        if needle not in out:
            failures.append(f"sealed-enforcement: missing "
                            f"{needle!r}\n{out}")
    if out.count("not ok") != 4:
        failures.append("sealed-enforcement: useinc/aliasinc/"
                        "errcaller/prefixbad must be the only "
                        f"sealed failures\n{out}")
    if out.count("sealed definition helperwProg may not be "
                 "unfolded mid-chain") != 2:
        failures.append("sealed-enforcement: useinc and "
                        "prefixbad must both fail naming "
                        f"helperwProg mid-chain\n{out}")

    # Snapshot audit exemption is per-segment: segment 1's
    # composition of helperw must not suppress the final
    # segment's peeling of it; the both-compose control stays
    # audit-clean.
    import json as _json
    import tempfile as _tempfile
    with _tempfile.TemporaryDirectory() as _tmp:
        _audit_out = str(Path(_tmp) / "audit.jsonl")
        proc = subprocess.run(
            [*CHECK, str(HERE / "sealed-audit-segments.ff")],
            capture_output=True, text=True, cwd=ROOT,
            env=dict(os.environ, FBM_SEALING_AUDIT_OUT=_audit_out))
        out = proc.stdout + proc.stderr
        if proc.returncode != 0 or "not ok" in out:
            failures.append("sealed-audit-segments: ambient run "
                            f"must fully prove (rc "
                            f"{proc.returncode})\n{out}")
        if "debt=1 " not in out or "leaking=1/4" not in out:
            failures.append("sealed-audit-segments: ambient debt "
                            "must be 1 (only crossw's final-segment "
                            f"traversal)\n{out}")
        _records = {}
        if Path(_audit_out).is_file():
            for _line in Path(_audit_out).read_text().splitlines():
                _rec = _json.loads(_line)
                _records[_rec["word"]] = _rec
        if _records.get("crossw", {}).get("sealed_prog") != \
                ["helperwProg"]:
            failures.append("sealed-audit-segments: crossw must "
                            "report unfolds helperwProg, got "
                            f"{_records.get('crossw')!r}\n{out}")
        if _records.get("composew", {}).get("sealed_prog") != []:
            failures.append("sealed-audit-segments: composew "
                            "control must be audit-clean, got "
                            f"{_records.get('composew')!r}\n{out}")

    # Callee body change preserving its effect: identical caller,
    # sealed proof untouched in both variants.
    caller_lines = []
    bury_lines = []
    for variant in ("a", "b"):
        text = (HERE / f"sealed-body-change-{variant}.ff").read_text()
        caller_lines.append([line for line in text.splitlines()
                             if line.startswith("usebury:")])
        bury_lines.append([line for line in text.splitlines()
                           if line.startswith("bury:")])
        proc = subprocess.run(
            [*CHECK, str(HERE / f"sealed-body-change-{variant}.ff")],
            capture_output=True, text=True, cwd=ROOT, env=sealed_env)
        out = proc.stdout + proc.stderr
        if proc.returncode != 0 or "not ok" in out:
            failures.append(f"sealed-body-change-{variant}: sealed "
                            f"caller must prove untouched\n{out}")
    if caller_lines[0] != caller_lines[1] or not caller_lines[0]:
        failures.append("sealed-body-change: caller text differs "
                        f"between variants {caller_lines!r}")
    if bury_lines[0] == bury_lines[1]:
        failures.append("sealed-body-change: callee body did not "
                        "change between variants")

    # Quotation body contracts: bound-rest hbody shape, sealed
    # combinator composition, induction branch guard.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "quotation-contracts.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    lean = proc.stdout
    for needle in (
            "(hbody : ∀ (qq0 : Stack), Spec B_body "
            "(fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ "
            "acts = [] ∧ d = defs) "
            "(fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ "
            "acts' = [] ∧ d' = defs))",
            "(hbody : ∀ (qq0 : Stack), Spec B_body "
            "(fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq0 ∧ "
            "acts = [] ∧ d = defs) "
            "(fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ "
            "acts' = [] ∧ d' = defs))",
            "(fun s' q' acts' d' => s' = T ∧ q' = qq0 ∧ "
            "acts' = [] ∧ d' = defs))",
            # Rest named `s'`: generated binder must freshen so
            # the output-rest constraint is not captured away.
            "(fun s'_ q' acts' d' => s'_ = s' ∧ q' = qq0 ∧ "
            "acts' = [] ∧ d' = defs))",
    ):
        if needle not in lean:
            failures.append(f"quotation-contracts: missing bound-"
                            f"rest hbody {needle!r}\n{lean}")
    if "∀ (R0 S0 qq0 : Stack)" in lean:
        failures.append("quotation-contracts: unsatisfiable "
                        "fresh-stack hbody form still emitted\n"
                        f"{lean}")
    # Split-arm effects type only the taken arm: typing the
    # untaken arm too (hbodyC on branch_effect_1, hbodyB on
    # branch_effect_2) strands recursive literal bodies in
    # induction proofs (cdw/!/ilb timeouts) and breaks
    # short-circuit sealing. Omission is narrowed to slots
    # sharing the active slot's input rest (the untaken arm);
    # a sequential combinator's first slot, whose output feeds
    # the active second, keeps its contract (hbodyB on seqw).
    for line in lean.splitlines():
        if line.startswith("fbm_effect branch_effect_1 ") \
                and "hbodyC" in line:
            failures.append("quotation-contracts: branch_effect_1 "
                            "must leave the untaken arm untyped "
                            f"(no hbodyC)\n{line}")
        if line.startswith("fbm_effect branch_effect_2 ") \
                and "hbodyB" in line:
            failures.append("quotation-contracts: branch_effect_2 "
                            "must leave the untaken arm untyped "
                            f"(no hbodyB)\n{line}")
        if line.startswith("fbm_effect seqw_effect ") \
                and ("hbodyB" not in line or "(hbody :" not in line):
            failures.append("quotation-contracts: seqw must "
                            "carry both slot contracts "
                            f"(hbodyB and hbody)\n{line}")
    rc, out = run_pin("quotation-contracts.ff")
    if rc != 0 or "not ok" in out or "# ASSUMED" in out:
        failures.append("quotation-contracts: ambient run must "
                        f"fully prove, nothing assumed (rc {rc})\n{out}")
    if "debt=1 " not in out or "leaking=1/" not in out:
        failures.append("quotation-contracts: ambient debt must "
                        "be 1 (only collw; cdw composes branch "
                        f"under ih and is audit-clean)\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "quotation-contracts.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode != 0 or "not ok" in out or "# ASSUMED" in out:
        failures.append("quotation-contracts: sealed run must "
                        f"fully prove, nothing assumed "
                        f"(rc {proc.returncode})\n{out}")
    for word in ("slipw", "dipw", "sipw", "sipdw", "biw", "usew",
                 "dupdipw", "branch", "seqw", "cdw", "collw"):
        if not has_ok(out, word):
            failures.append(f"quotation-contracts: {word} must "
                            f"prove sealed\n{out}")

    # Short-circuit split-arm contracts: decided arm carries
    # no second-body contract, sibling-arm selection by
    # requires/lookup discharge, evaluate-both rewrite refused.
    proc = subprocess.run(
        [sys.executable, str(ROOT / "emitter.py"),
         str(HERE / "short-circuit-contracts.ff"), "-"],
        capture_output=True, text=True, cwd=ROOT)
    lean_lines = proc.stdout.splitlines()
    decided = [line for line in lean_lines
               if line.startswith("fbm_effect or__else_effect_1 ")]
    undecided = [line for line in lean_lines
                 if line.startswith("fbm_effect or__else_effect_2 ")]
    if len(decided) != 1 or "A QB Q == 1" not in decided[0] \
            or "hbodyC" in decided[0] or "hlookupQC" in decided[0]:
        failures.append("short-circuit-contracts: decided arm "
                        "must leave the second quotation untyped "
                        f"(no hbodyC/hlookupQC)\n{decided!r}")
    if len(undecided) != 1 or "hbodyC" not in undecided[0]:
        failures.append("short-circuit-contracts: undecided arm "
                        "must carry the second body contract "
                        f"(hbodyC)\n{undecided!r}")
    for label, env in (("ambient", None), ("sealed", sealed_env)):
        if env is None:
            rc, out = run_pin("short-circuit-contracts.ff")
        else:
            proc = subprocess.run(
                [*CHECK, str(HERE / "short-circuit-contracts.ff")],
                capture_output=True, text=True, cwd=ROOT, env=env)
            rc, out = proc.returncode, proc.stdout + proc.stderr
        if rc == 0:
            failures.append(f"short-circuit-contracts: {label} run "
                            f"must fail on undw/rewritew/badcallw\n"
                            f"{out}")
        for word in ("or_else", "and_also", "genw", "genaw",
                     "genuw", "callw", "callaw", "undokw", "cdw"):
            if not has_ok(out, word):
                failures.append(f"short-circuit-contracts: {word} "
                                f"must prove {label}ly\n{out}")
        for needle in ("not ok 26 - undw:",
                       "not ok 30 - rewritew:",
                       "not ok 31 - badcallw:"):
            if needle not in out:
                failures.append(f"short-circuit-contracts: {label} "
                                f"missing {needle!r}\n{out}")
        if out.count("not ok") != 3:
            failures.append("short-circuit-contracts: undw/"
                            "rewritew/badcallw must be the only "
                            f"{label} failures\n{out}")
        if "# ASSUMED" in out:
            failures.append("short-circuit-contracts: positive "
                            "controls must prove, nothing assumed "
                            f"({label})\n{out}")

    # Static audit promoted to enforcement (task 3.4).
    rc, out = run_pin("sealed-static.ff")
    if rc != 0 or "not ok" in out:
        failures.append("sealed-static: ambient run must fully "
                        f"prove (rc {rc})\n{out}")
    if "debt=6" not in out:
        failures.append("sealed-static: ambient debt must measure "
                        f"the static forms (debt=6)\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "sealed-static.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("sealed-static: enforced run must fail on "
                        f"the static forms\n{out}")
    for needle in ("leakw_proof: sealed definition buryProg "
                   "unfolded by `unfold` in proof macro body",
                   "leakmodel: sealed definition ilog2 unfolded "
                   "by `unfold` in @by-proof body",
                   "snapdup: sealed definition ilog2 unfolded "
                   "by `unfold` in snapshot @by-proof clause"):
        if needle not in out:
            failures.append(f"sealed-static: missing {needle!r}\n"
                            f"{out}")
    if "ownwProg" in out:
        failures.append("sealed-static: own-body unfolding must "
                        f"be exempt\n{out}")
    if out.count("snapdup: sealed definition ilog2") != 1:
        failures.append("sealed-static: snapdup snapshot clause "
                        "shared by two effect cases must be "
                        f"reported once\n{out}")
    if "leakw_proof: sealed definition ilog2" in out:
        failures.append("sealed-static: standalone pin_helper "
                        "after the leakw_proof macro must not be "
                        f"attributed to the macro\n{out}")

    # Sealed simp set in the arith/Ne helper suffixes.
    rc, out = run_pin("sealed-simp.ff")
    if rc != 0 or "not ok" in out:
        failures.append("sealed-simp: ambient run must fully "
                        f"prove (rc {rc})\n{out}")
    proc = subprocess.run(
        [*CHECK, str(HERE / "sealed-simp.ff")],
        capture_output=True, text=True, cwd=ROOT, env=sealed_env)
    out = proc.stdout + proc.stderr
    if proc.returncode == 0:
        failures.append("sealed-simp: sealed run must fail on "
                        f"listlen/neguard\n{out}")
    for word in ("listlen2", "neguard2"):
        if not has_ok(out, word):
            failures.append(f"sealed-simp: {word} with @ruleset "
                            f"widening must prove sealed\n{out}")
    for needle in ("not ok 1 - listlen:", "not ok 3 - neguard:"):
        if needle not in out:
            failures.append(f"sealed-simp: missing {needle!r}\n{out}")
    if out.count("not ok") != 2:
        failures.append("sealed-simp: listlen/neguard must be "
                        f"the only sealed failures\n{out}")

    # Sealing config: exactly the audit-clean files enforced, and
    # selection/baseline behaviour via a temp config.
    sys.path.insert(0, str(ROOT))
    import sealing_config
    entries = sealing_config.load()
    enforced = sorted(e["path"] for e in entries.values()
                      if e["mode"] == "enforced")
    if enforced != ["ff/lib/math/atan-core.ffp",
                    "ff/lib/math/gcd.ffp",
                    "ff/lib/math/num.ffp",
                    "ff/lib/math/pi.ffp",
                    "ff/lib/math/pred.ffp",
                    "ff/lib/math/primes.ffp",
                    "ff/lib/math/print.ffp",
                    "ff/lib/primitives.ff",
                    "ff/lib/rewrites.ff"]:
        failures.append("sealing-config: enforced set must be the "
                        f"nine audit-clean files, got {enforced!r}")
    for entry in entries.values():
        if not (ROOT.parent / entry["path"]).is_file():
            failures.append("sealing-config: entry path does not "
                            f"exist: {entry['path']}")
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        cfg = Path(tmp) / "sealing.toml"
        cfg.write_text(
            '[[file]]\npath = "lean-proof/pins/'
            'sealed-enforcement.ff"\nmode = "enforced"\n'
            'debt = 0\n')
        cfg_env = dict(os.environ, FBM_SEALING_CONFIG=str(cfg))
        cfg_env.pop("FBM_SEALING_ENFORCE", None)
        proc = subprocess.run(
            [*CHECK, str(HERE / "sealed-enforcement.ff")],
            capture_output=True, text=True, cwd=ROOT, env=cfg_env)
        out = proc.stdout + proc.stderr
        if proc.returncode == 0 or "not ok 5 - useinc:" not in out \
                or "mode=enforced" not in out:
            failures.append("sealing-config: config-enforced pin "
                            "file must prove sealed without the "
                            f"env override\n{out}")
        cfg.write_text(
            '[[file]]\npath = "lean-proof/pins/'
            'sealed-static.ff"\nmode = "audit"\ndebt = 0\n')
        proc = subprocess.run(
            [*CHECK, str(HERE / "sealed-static.ff")],
            capture_output=True, text=True, cwd=ROOT, env=cfg_env)
        out = proc.stdout + proc.stderr
        if proc.returncode == 0:
            failures.append("sealing-config: debt above baseline "
                            f"must fail the run\n{out}")
        for needle in ("debt=6 baseline=0",
                       "sealing debt increased for "
                       "lean-proof/pins/sealed-static.ff: "
                       "debt 6 > baseline 0",
                       "# leakw:", "# leakmodel:"):
            if needle not in out:
                failures.append(f"sealing-config: missing "
                                f"{needle!r}\n{out}")
        # Unrecognized top-level table: a config error, never a
        # silent empty config losing enforcement/baselines. An
        # explicitly empty config stays supported.
        cfg.write_text(
            '[[files]]\npath = "lean-proof/pins/'
            'sealed-enforcement.ff"\nmode = "enforced"\n'
            'debt = 0\n')
        try:
            sealing_config.load(cfg)
            failures.append("sealing-config: [[files]] table "
                            "must be rejected, not read as an "
                            "empty config")
        except sealing_config.SealingConfigError as ex:
            if "unrecognized top-level" not in str(ex) \
                    or "'files'" not in str(ex):
                failures.append("sealing-config: [[files]] "
                                f"rejection must name the table: {ex}")
        for empty in ("", "file = []\n"):
            cfg.write_text(empty)
            if sealing_config.load(cfg) != {}:
                failures.append("sealing-config: explicitly "
                                f"empty config {empty!r} must load "
                                "as no entries")
        # Audit report: config identity is the resolved path, so
        # an ad-hoc /tmp/pi.ffp row carries no mode/baseline and
        # does not merge with ff/lib/math/pi.ffp's row.
        import json
        audit = Path(tmp) / "audit.jsonl"
        rec = {"theorem": "x_effect", "word": "x",
               "kind": "proven", "sealed_prog": [],
               "non_direct_callee": [], "model_refs": [],
               "simp_lemmas": [], "static": []}
        audit.write_text(
            json.dumps({**rec, "file": "/tmp/pi.ffp"}) + "\n"
            + json.dumps({**rec, "file": str(
                ROOT.parent / "ff/lib/math/pi.ffp")}) + "\n")
        proc = subprocess.run(
            [sys.executable, str(ROOT / "sealing_audit_report.py"),
             str(audit)], capture_output=True, text=True, cwd=ROOT)
        out = proc.stdout + proc.stderr
        rows = [line for line in out.splitlines()
                if line.startswith("| pi.ffp |")]
        if len(rows) != 2 \
                or "| pi.ffp | ? | 0 | ? | 1 |" not in out \
                or "| pi.ffp | enforced | 0 | 0 | 1 |" not in out:
            failures.append("sealing-audit-report: /tmp/pi.ffp "
                            "must be its own row with no "
                            f"mode/baseline, got {rows!r}\n{out}")

    # Sidecar pins. Each case uses a temporary pair under ff/lib so
    # Lake compiles it on demand, protected by a lock so concurrent
    # `:build` waits and crashed runs are cleaned before the next build.
    SIDECAR_LOCK.parent.mkdir(parents=True, exist_ok=True)
    lock_fh = open(SIDECAR_LOCK, "a+")
    fcntl.flock(lock_fh, fcntl.LOCK_EX)

    def _on_signal(signum, _frame):
        clean_sidecar_dir()
        sys.exit(128 + signum)

    prev_sigterm = signal.signal(signal.SIGTERM, _on_signal)
    prev_sigint = signal.signal(signal.SIGINT, _on_signal)
    try:
        # Imported file's sidecar model resolves in the target file.
        write_sidecar_case({
            "model_base.ff": SIDECAR_BASE_FF,
            "model_base.lean": SIDECAR_BASE_LEAN,
            "root.ffp": ".import ./model_base.ff\n"
                        "rootinc: 1 + ; /* @effect rootinc: X == Y "
                        "ensures Y = X + 1 */\n",
        })
        proc = subprocess.run(
            [PROVE, "--quiet", "--pp", "node",
             str(SIDECAR_DIR / "root.ffp")],
            capture_output=True, text=True, cwd=str(ROOT.parent))
        out = sidecar_out(proc)
        if proc.returncode != 0:
            failures.append("sidecar-import: imported sidecar model "
                            f"did not resolve (rc {proc.returncode})\n{out}")
        if not has_ok(out, "pinbase", 1):
            failures.append("sidecar-import: imported axiom missing\n"
                            f"{out}")
        if "# proven 1, assumed 1" not in out:
            failures.append("sidecar-import: expected 1 proven, 1 assumed\n"
                            f"{out}")

        # Renaming the sidecar away fails loudly naming ilog2.
        write_sidecar_case({
            "rename.ff": SIDECAR_AXIOM_FF,
            "rename.lean": SIDECAR_MODEL_LEAN,
        })
        rc, out = run_pin(SIDECAR_DIR / "rename.ff")
        if rc != 0:
            failures.append("sidecar-rename: paired sidecar check "
                            f"failed (rc {rc})\n{out}")
        (SIDECAR_DIR / "rename.lean").unlink()
        rc, out = run_pin(SIDECAR_DIR / "rename.ff")
        if rc == 0:
            failures.append("sidecar-rename: check passed without "
                            f"the sidecar\n{out}")
        if "not ok 1 - pinbase:" not in out:
            failures.append("sidecar-rename: missing failing theorem\n"
                            f"{out}")
        if "`ilog2` is unknown" not in out:
            failures.append("sidecar-rename: error does not name "
                            f"unresolved ilog2\n{out}")

        # Editing a sidecar is picked up on the next check.
        write_sidecar_case({
            "edit.ff": SIDECAR_BASE_FF,
            "edit.lean": SIDECAR_BASE_LEAN,
        })
        rc, out = run_pin(SIDECAR_DIR / "edit.ff")
        if rc != 0 or not has_ok(out, "pinbase", 1):
            failures.append("sidecar-edit: initial check did not prove\n"
                            f"{out}")
        (SIDECAR_DIR / "edit.lean").write_text(
            SIDECAR_BASE_LEAN.replace(
                "def ilog2 (X : Int) : Int := 1",
                "def ilog2 (X : Int) : Int := 2"))
        rc, out = run_pin(SIDECAR_DIR / "edit.ff")
        if rc == 0:
            failures.append("sidecar-edit: stale sidecar olean was used\n"
                            f"{out}")
        if "not ok 1 - pinbase:" not in out:
            failures.append("sidecar-edit: edited sidecar did not "
                            f"fail the check\n{out}")

        # Forbidden token in a sidecar is rejected naming the file.
        write_sidecar_case({
            "unsafe.ff": SIDECAR_BASE_FF,
            "unsafe.lean": SIDECAR_BASE_LEAN
                           + "\ntheorem bad : True := by sorry\n",
        })
        proc = subprocess.run(
            [sys.executable, str(ROOT / "emitter.py"),
             str(SIDECAR_DIR / "unsafe.ff"), "-"],
            capture_output=True, text=True, cwd=ROOT)
        out = sidecar_out(proc)
        if ("sidecar file ff/lib/pin_sidecar_tmp/unsafe.lean "
                "contains forbidden token 'sorry'") not in out:
            failures.append("sidecar-unsafe: forbidden token not "
                            f"reported naming the sidecar\n{out}")
        if "import ff.lib.pin_sidecar_tmp.unsafe" in proc.stdout:
            failures.append("sidecar-unsafe: unsafe sidecar was "
                            f"imported\n{out}")

        # A broken sidecar fails the check with its path in the error.
        write_sidecar_case({
            "broken.ff": SIDECAR_BASE_FF,
            "broken.lean": SIDECAR_BASE_LEAN
                           + "\ndef brokenSidecar : Int := \"not an int\"\n",
        })
        rc, out = run_pin(SIDECAR_DIR / "broken.ff")
        if rc == 0:
            failures.append("sidecar-broken: check passed with a "
                            f"broken sidecar\n{out}")
        if "check: sidecar build failed:" not in out:
            failures.append("sidecar-broken: build failure not "
                            f"reported\n{out}")
        if "pin_sidecar_tmp/broken.lean" not in out:
            failures.append("sidecar-broken: error does not name the "
                            f"sidecar file\n{out}")
        if "TAP version" in out:
            failures.append("sidecar-broken: Lean reported a theorem "
                            f"against the broken sidecar\n{out}")

        # A sidecar outside ff/lib is rejected by the scope guard.
        outside_dir = ROOT / "_pin_outside_tmp"
        try:
            outside_dir.mkdir(parents=True, exist_ok=True)
            (outside_dir / "outside.ff").write_text(SIDECAR_AXIOM_FF)
            (outside_dir / "outside.lean").write_text(SIDECAR_MODEL_LEAN)
            proc = subprocess.run(
                [sys.executable, str(ROOT / "emitter.py"),
                 str(outside_dir / "outside.ff"), "-"],
                capture_output=True, text=True, cwd=ROOT)
            out = sidecar_out(proc)
            if ("is outside ff/lib; sidecars are supported only "
                    "under ff/lib") not in out:
                failures.append("sidecar-outside: scope guard did not "
                                f"reject sidecar outside ff/lib\n{out}")
            if "import _pin_outside_tmp.outside" in proc.stdout:
                failures.append("sidecar-outside: outside sidecar was "
                                f"imported\n{out}")
        finally:
            shutil.rmtree(outside_dir, ignore_errors=True)

        # A proof macro defined in both @lean and the sidecar of one
        # file errors naming both locations and emits no theorem.
        dup_ff = ("/* @lean\n"
                  "macro \"pin_dup_proof\" : tactic => "
                  "`(tactic| fbm_unscoped ( fbm_verify ))\n"
                  "*/\n"
                  "pininc: 1 + ; /* @effect pininc: X == Y "
                  "ensures Y = X + 1 @by-proof pin_dup_proof */\n")
        dup_lean = (SIDECAR_HEADER
                    + "\nmacro \"pin_dup_proof\" : tactic => "
                      "`(tactic| fbm_unscoped ( fbm_verify ))\n")
        dup_line = dup_lean[:dup_lean.index("macro \"pin_dup_proof\"")]
        dup_line = dup_line.count("\n") + 1
        write_sidecar_case({
            "dupmacro.ff": dup_ff,
            "dupmacro.lean": dup_lean,
        })
        proc = subprocess.run(
            [sys.executable, str(ROOT / "emitter.py"),
             str(SIDECAR_DIR / "dupmacro.ff"), "-"],
            capture_output=True, text=True, cwd=ROOT)
        out = sidecar_out(proc)
        dup_msg = ("proof macro 'pin_dup_proof' defined twice in the "
                   f"same file (line 2 and sidecar "
                   f"ff/lib/pin_sidecar_tmp/dupmacro.lean:{dup_line})")
        if dup_msg not in out:
            failures.append("sidecar-dup-macro: cross-location duplicate "
                            f"not reported with both locations\n{out}")
        if "-- pininc: no theorem emitted" not in out:
            failures.append("sidecar-dup-macro: ambiguous reference "
                            f"emitted a theorem\n{out}")

        # An unused sidecar proof macro is reported with its path and
        # line; the ordinary theorem still emits.
        unused_ff = ("pininc: 1 + ; /* @effect pininc: X == Y "
                     "ensures Y = X + 1 */\n")
        unused_lean = (SIDECAR_HEADER
                       + "\nmacro \"pin_unused_proof\" : tactic => "
                         "`(tactic| fbm_unscoped ( fbm_verify ))\n")
        unused_line = (unused_lean[:unused_lean.index("macro ")]
                       .count("\n") + 1)
        write_sidecar_case({
            "unusedmacro.ff": unused_ff,
            "unusedmacro.lean": unused_lean,
        })
        proc = subprocess.run(
            [sys.executable, str(ROOT / "emitter.py"),
             str(SIDECAR_DIR / "unusedmacro.ff"), "-"],
            capture_output=True, text=True, cwd=ROOT)
        out = sidecar_out(proc)
        unused_msg = ("proof macro 'pin_unused_proof' (sidecar "
                      f"ff/lib/pin_sidecar_tmp/unusedmacro.lean:"
                      f"{unused_line}): defined but never used")
        if unused_msg not in out:
            failures.append("sidecar-unused-macro: unused sidecar macro "
                            f"not reported with path and line\n{out}")
        if "fbm_effect pininc_effect pinincProg" not in out:
            failures.append("sidecar-unused-macro: ordinary theorem "
                            f"was not emitted\n{out}")

        # .load discovers the loaded file's sidecar without changing
        # effect ownership: wrapper proves the loaded effect, and direct
        # checking of the loaded file still works.
        write_sidecar_case({
            "loaded_mod.ffp": SIDECAR_BASE_FF,
            "loaded_mod.lean": SIDECAR_BASE_LEAN,
            "load_wrapper.ffp": ".load ./loaded_mod.ffp\n",
        })
        proc = subprocess.run(
            [PROVE, "--quiet", "--pp", "node",
             str(SIDECAR_DIR / "load_wrapper.ffp")],
            capture_output=True, text=True, cwd=str(ROOT.parent))
        out = sidecar_out(proc)
        if proc.returncode != 0:
            failures.append("sidecar-load: wrapper check failed "
                            f"(rc {proc.returncode})\n{out}")
        if not has_ok(out, "pinbase", 1):
            failures.append("sidecar-load: wrapper did not prove "
                            f"loaded word\n{out}")
        if "# proven 1, assumed 0" not in out:
            failures.append("sidecar-load: expected loaded effect proved "
                            f"(not assumed)\n{out}")
        proc = subprocess.run(
            [PROVE, "--quiet", "--pp", "node",
             str(SIDECAR_DIR / "loaded_mod.ffp")],
            capture_output=True, text=True, cwd=str(ROOT.parent))
        out = sidecar_out(proc)
        if proc.returncode != 0 or "# proven 1, assumed 0" not in out:
            failures.append("sidecar-load: direct check of loaded file "
                            f"failed\n{out}")

        # Forbidden token in a Lean-only transitive ff.lib.* dependency
        # is rejected and blocks importing the parent sidecar.
        write_sidecar_case({
            "trans_dep.lean": SIDECAR_HEADER
                              + "\ntheorem sneaky : True := by sorry\n",
            "trans_root.ff": SIDECAR_BASE_FF,
            "trans_root.lean": SIDECAR_HEADER
                               + "import ff.lib.pin_sidecar_tmp.trans_dep\n"
                               + SIDECAR_BASE_LEAN.removeprefix(SIDECAR_HEADER),
        })
        proc = subprocess.run(
            [sys.executable, str(ROOT / "emitter.py"),
             str(SIDECAR_DIR / "trans_root.ff"), "-"],
            capture_output=True, text=True, cwd=ROOT)
        out = sidecar_out(proc)
        if ("sidecar file ff/lib/pin_sidecar_tmp/trans_dep.lean "
                "contains forbidden token 'sorry'") not in out:
            failures.append("sidecar-transitive-unsafe: forbidden token in "
                            f"Lean-only dep not reported\n{out}")
        if "import ff.lib.pin_sidecar_tmp.trans_root" in proc.stdout:
            failures.append("sidecar-transitive-unsafe: parent sidecar was "
                            f"imported despite unsafe dep\n{out}")

        # sorryAx guard pins (lean sorryAx hole, C1/C2/C3): each
        # exploit path must be refused or failed with attribution;
        # the positive control (legitimate @by-axiom admission and a
        # true default-proved word) stays green.
        rc, out = run_pin("sorryax-clause.ff")
        if rc == 0 or "forbidden token 'sorryAx'" not in out:
            failures.append("sorryax-clause: sorryAx @by-proof clause not "
                            f"refused at the generator\n{out}")
        proc = subprocess.run([sys.executable, str(ROOT / "emitter.py"),
                               str(HERE / "sorryax-clause.ff"), "-"],
                              capture_output=True, text=True, cwd=ROOT)
        if "bad_effect" in proc.stdout:
            failures.append("sorryax-clause: theorem still emitted despite "
                            f"forbidden token\n{proc.stdout}")
        rc, out = run_pin("sorryax-lean-cheat.ff")
        if rc == 0 or "forbidden token 'sorryAx'" not in out \
                or "@lean block" not in out:
            failures.append("sorryax-lean-cheat: sorryAx cheat theorem in "
                            f"@lean not refused naming the block\n{out}")
        proc = subprocess.run([sys.executable, str(ROOT / "emitter.py"),
                               str(HERE / "sorryax-lean-cheat.ff"), "-"],
                              capture_output=True, text=True, cwd=ROOT)
        if "theorem cheat" in proc.stdout:
            failures.append("sorryax-lean-cheat: rejected cheat theorem "
                            f"still pasted\n{proc.stdout}")
        rc, out = run_pin("sorryax-lean-recover.ff")
        if rc == 0:
            failures.append("sorryax-lean-recover: error-recovered cheat "
                            f"accepted\n{out}")
        if "not ok 1 - bad8" not in out \
                or "sorryAx in axiom closure" not in out:
            failures.append("sorryax-lean-recover: composed false effect "
                            "not failed with axiom-closure attribution"
                            f"\n{out}")
        rc, out = run_pin("sorryax-snapshot-compose.ff")
        if rc == 0:
            failures.append("sorryax-snapshot-compose: false composed "
                            f"effect accepted\n{out}")
        if "not ok 6 - lie2: A B == A ensures False" not in out \
                or "lie2_effect: sorryAx in axiom closure" not in out:
            failures.append("sorryax-snapshot-compose: composed effect or "
                            "segment not failed with closure attribution"
                            f"\n{out}")
        if not has_line(out, "ok 3 - lie: A B == A") \
                or '# ASSUMED: segment 1: "trust midpoint"' not in out:
            failures.append("sorryax-snapshot-compose: clean admitted "
                            f"segment word must stay ok\n{out}")
        rc, out = run_pin("sorryax-control.ff")
        if rc != 0:
            failures.append("sorryax-control: legitimate admissions must "
                            f"stay green\n{out}")
        if "# ASSUMED: \"induction parked\"" not in out \
                or not has_line(out, "ok 2 - swapw") \
                or "# proven 1, assumed 1" not in out:
            failures.append("sorryax-control: ASSUMED reporting or true "
                            f"word broken\n{out}")
        # Sidecar channel: a sorryAx cheat theorem beside an .ffp must
        # be refused naming the sidecar file (transitive deps too).
        write_sidecar_case({
            "zzcheat.lean": SIDECAR_HEADER
                            + "theorem zzcheat {\u03b1 : Prop} : \u03b1 "
                              ":= sorryAx _ false\n",
            "zzroot.lean": SIDECAR_HEADER
                          + "import ff.lib.pin_sidecar_tmp.zzcheat\n",
            "zzroot.ffp": "badz: swap drop ; /* @effect badz: A B == C "
                          "ensures C = A @by-proof exact zzcheat */\n",
        })
        proc = subprocess.run([*CHECK, str(SIDECAR_DIR / "zzroot.ffp")],
                              capture_output=True, text=True, cwd=ROOT)
        outz = proc.stdout + proc.stderr
        if ("sidecar file ff/lib/pin_sidecar_tmp/zzcheat.lean "
                "contains forbidden token 'sorryAx'") not in outz:
            failures.append("sorryax-sidecar: sorryAx cheat sidecar not "
                            f"refused\n{outz}")

        # Vacuous-hypothesis pins (deep-review C2): manifestly
        # unsatisfiable requires/binders must be refused naming the
        # hypothesis and never count as proven; legitimate domain
        # requires and satisfiable-but-strong conditions stay green.
        rc, out = run_pin("c2-vacuous-requires.ff")
        if rc == 0:
            failures.append("c2-vacuous-requires: unsat requires "
                            f"accepted\n{out}")
        if out.count("manifestly unsatisfiable") < 2 \
                or "requires condition 'False'" not in out \
                or "requires condition 'A != A'" not in out:
            failures.append("c2-vacuous-requires: refusals missing or "
                            f"unnamed\n{out}")
        proc = subprocess.run([sys.executable, str(ROOT / "emitter.py"),
                               str(HERE / "c2-vacuous-requires.ff"), "-"],
                              capture_output=True, text=True, cwd=ROOT)
        if "bad2_effect" in proc.stdout or "bad4_effect" in proc.stdout:
            failures.append("c2-vacuous-requires: vacuous theorem still "
                            f"emitted\n{proc.stdout}")
        rc, out = run_pin("c2-vacuous-binder.ff")
        if rc == 0:
            failures.append("c2-vacuous-binder: unsat binder "
                            f"accepted\n{out}")
        if "binder hypothesis is manifestly unsatisfiable" not in out \
                or "contradictory literal equality" not in out:
            failures.append("c2-vacuous-binder: binder refusal missing "
                            f"attribution\n{out}")
        if not has_line(out, "ok 1 - okword"):
            failures.append("c2-vacuous-binder: legitimate word beside "
                            f"the refused decl must stay ok\n{out}")
        rc, out = run_pin("c2-control.ff")
        if rc != 0:
            failures.append("c2-control: legitimate requires must stay "
                            f"green\n{out}")
        if "# proven 3, assumed 0" not in out \
                or not has_line(out, "ok 1 - divw") \
                or not has_line(out, "ok 3 - negw"):
            failures.append("c2-control: control accounting or ok lines "
                            f"broken\n{out}")
        if "manifestly unsatisfiable" in out:
            failures.append("c2-control: satisfiable strong condition "
                            f"falsely flagged\n{out}")
        rc, out = run_pin("unfloored-div.ff")
        if rc == 0:
            failures.append("unfloored-div: bare `/` outside ⌊...⌋₀ was "
                            f"accepted instead of rejected\n{out}")
        if "unfloored real division" not in out:
            failures.append("unfloored-div: rejection diagnostic "
                            f"missing\n{out}")
        rc, out = run_pin("negative-trunc-div.ff")
        if rc != 0:
            failures.append("negative-trunc-div: negative truncation pins "
                            f"failed\n{out}")
        if "# proven 2, assumed 0" not in out \
                or not has_line(out, "ok 1 - divn") \
                or not has_line(out, "ok 2 - ntrn"):
            failures.append("negative-trunc-div: accounting or ok lines "
                            f"broken\n{out}")
    finally:
        clean_sidecar_dir()
        signal.signal(signal.SIGTERM, prev_sigterm)
        signal.signal(signal.SIGINT, prev_sigint)
        fcntl.flock(lock_fh, fcntl.LOCK_UN)
        lock_fh.close()

    if failures:
        print("PINS FAILED:")
        for f in failures:
            print(f"---\n{f}")
        return 1
    if ledger_report is not None:
        for entry in ledger_report.get("proven_modulo", []):
            print("# proven-modulo: "
                  f"{entry['word']} ({entry['file']}) admission-set "
                  + ", ".join(entry.get("admission_set", []))
                  + " ledger "
                  + ", ".join(entry.get("ledger_ids", [])))
        print("# ledger-accounting: "
              f"public-admitted {ledger_report['public_admitted']}, "
              f"public-proven-modulo "
              f"{ledger_report['public_proven_modulo']}, "
              f"public-proven-clean "
              f"{ledger_report['public_proven_clean']}; "
              f"public-ledger {ledger_report['public_ledger_entries']}"
              f"/cap {ledger_report['public_admission_cap']}, "
              f"private-ledger "
              f"{ledger_report['private_ledger_entries']} uncapped; "
              f"trusted-base primitives "
              f"{ledger_report.get('trusted_base_primitives')}, "
              f"rewrites "
              f"{ledger_report.get('trusted_base_rewrites')}")
    print("# named-hypotheses: "
          + (", ".join(f"{w}.{h} ({f}) witness "
                       f"{NAMED_HYP_WITNESSES[(f, w, h)][1]}"
                       for f, w, h in named_hyps)
             if named_hyps else "none in ff/lib"))
    print("PINS OK: sugar-explicit 2/2 ok; "
          "caught-false mynip refused (GOAL: B = A), mynip2 ok; "
          "proof-macro inc2/inc3 ok, badinc refused (Unknown "
          "identifier); proof-macro-diagnostics duplicate+unused "
          "reported; snapshot-parse leading/rest/arm/file/"
          "shorthand/constructor pins ok; "
          "rejected-comment copy does not poison; "
          "snapshot rot/strong/arm/admitted/final-clause ok, "
          "wrong segment refused, clean problems reported; "
          "sidecar import/rename/edit/unsafe/broken/outside/"
          "dup-macro/unused-macro/load/transitive-unsafe pins ok; "
          "sorryax-clause/lean-cheat/lean-recover/snapshot-compose "
          "refused or failed with attribution, control green; "
          "legacy assume clause rejected on effect and snapshot; "
          "rhs-hypotheses ensures-naming/witness-discharge/"
          "undischarged-naming/witness-gate/laundering/+IO-draw/"
          "unbound/allowance pins ok")
    return 0






# ---------------------------------------------------------------------------
# Admission ledger (backlog item 1): cap admitted effects (@by-axiom /
# @by-shape) in lean-proof/admissions.json with machine-checkable
# justifications. Every admission in ff/ must have exactly one ledger entry
# (word + clause + justification + effect text), every ledger entry must be
# live, and each entry's category carries a machine check where one exists.
# A new admission without a ledger entry fails loudly here.

IO_PRIMS = {"putc", "putn", ".", "exit", "rand", "clock", "getc"}
FBM_SPECS = {"gcd", "sqrt", "exp", "cosh", "sinh", "atan",
             "atanh", "ln", "log10", "log2", "cbrt", "pi"}
# Ledger accounting (private-effect policy): the headline admission
# count and cap cover public admissions only; private-word entries stay
# documentation and are reported separately, uncapped.
PUBLIC_ADMISSION_CAP = 34


def _ff_files():
    repo = ROOT.parent
    out = []
    for dp, _dn, fn in os.walk(repo / "ff"):
        if "node_modules" in dp or "pin_sidecar_tmp" in dp:
            continue
        for f in fn:
            if f.endswith((".ff", ".ffp")):
                out.append(Path(dp) / f)
    return sorted(out)


def scan_admissions():
    """Every admission clause in ff/ as (file, line, word, clause,
    justification, effect-core). Mirrors emitter._split_proof_clauses."""
    recs = []
    for p in _ff_files():
        t = p.read_text(errors="ignore")
        rel = str(p.relative_to(ROOT.parent))
        for m in re.finditer(r"/\*\s*@effect(.*?)\*/", t, re.S):
            body = m.group(1)
            cm = re.search(r"\s@(by-axiom|by-shape)\b", body)
            if not cm:
                continue
            clause = cm.group(1)
            after = body[cm.end():].strip()
            q = re.match(r'^"(.*)"\s*$', after, re.S)
            just = q.group(1) if q else after
            just = re.sub(r"\s*\n\s*", " ", just).strip()
            core_raw = body[:cm.start()].strip()
            word, core = _effect_word(core_raw)
            recs.append(dict(file=rel,
                             line=t[:m.start()].count("\n") + 1,
                             clause=clause, just=just, core=core,
                             word=word))
    return recs


def _scan_all_effects():
    recs = []
    for p in _ff_files():
        t = p.read_text(errors="ignore")
        rel = str(p.relative_to(ROOT.parent))
        for m in re.finditer(r"/\*\s*@effect(.*?)\*/", t, re.S):
            body = m.group(1)
            cm = re.search(r"\s@(by-proof|by-induction|by-axiom"
                           r"|by-shape)\b", body)
            core_raw = (body[:cm.start()] if cm else body).strip()
            word, core = _effect_word(core_raw)
            recs.append(dict(file=rel, word=word, core=core))
    return recs


def _effect_word(core_raw):
    """Emitter-consistent word extraction (emitter.py effects_list):
    prefix `word: ...` names the word before the colon; postfix names
    the last input token (tokens before `==`). Returns (word, core)
    where core is the name-shaped `word: <effect body>` the TAP test
    name elaborates to."""
    m = re.match(r"^([^\s:]+):\s+(.*)$", core_raw, re.DOTALL)
    if m:
        return m.group(1), re.sub(r"\s+", " ", core_raw.strip())
    left = core_raw.split("==", 1)[0].split()
    if not left:
        return core_raw[:15], re.sub(r"\s+", " ", core_raw.strip())
    word = left[-1]
    return word, re.sub(r"\s+", " ", f"{word}: {core_raw.strip()}")


def _word_defs_bodies():
    defs = {}
    for p in _ff_files():
        t = p.read_text(errors="ignore")
        for m in re.finditer(
                r"^([A-Za-z_][\w!?*.-]*|[\^]+|__\([\w]+\))\s*:(.*?);",
                t, re.S | re.M):
            defs.setdefault(m.group(1), []).append(m.group(2))
    return defs


def _admitted_words():
    adm = {}
    for r in scan_admissions():
        adm.setdefault(r["word"], []).append(r)
    return adm


def _recursive(word, defs):
    """True iff a callee edge chain from word reaches word again
    (direct self-call or mutual cluster). The starting word is never
    treated as visited before an edge is followed."""
    seen = set()
    stack = []
    for b in defs.get(word, []):
        for tok in re.findall(r"[A-Za-z_][\w!?*.-]*|__\([\w]+\)", b):
            if tok == word:
                return True
            if tok in defs:
                stack.append(tok)
    while stack:
        w = stack.pop()
        if w == word:
            return True
        if w in seen:
            continue
        seen.add(w)
        for b in defs.get(w, []):
            for tok in re.findall(r"[A-Za-z_][\w!?*.-]*|__\([\w]+\)", b):
                if tok in defs and tok not in seen:
                    stack.append(tok)
    return False


def check_admission_ledger(failures):
    ledger_path = ROOT / "admissions.json"
    if not ledger_path.exists():
        failures.append("admissions: ledger lean-proof/admissions.json "
                        "missing")
        return
    ledger = json.loads(ledger_path.read_text())
    recs = scan_admissions()
    adm = _admitted_words()
    defs = _word_defs_bodies()
    allrecs = _scan_all_effects()
    annotated_words = {r["word"] for r in allrecs}
    arith = (ROOT / "Fbm" / "Arith.lean").read_text()
    arith_defs = set(re.findall(r"^(?:noncomputable\s+)?def\s+(\w+)",
                               arith, re.M))
    # 1. every source admission has exactly one ledger entry
    by_key = {}
    for e in ledger:
        by_key.setdefault((e["file"], e["word"], e["clause"],
                           e["justification"], e["effect"]), []).append(e)
    for r in recs:
        k = (r["file"], r["word"], r["clause"], r["just"], r["core"])
        if k not in by_key:
            failures.append(
                f"admissions: admission without ledger entry "
                f"{r['file']}:{r['line']} {r['word']} [{r['clause']}] "
                f"{r['just'][:60]!r} -- new admissions must be entered in "
                f"lean-proof/admissions.json with a machine-checkable "
                f"justification")
        elif len(by_key[k]) > 1:
            failures.append(f"admissions: duplicate ledger entries {k[:3]}")
    # 2. every ledger entry is live in source
    src_keys = {(r["file"], r["word"], r["clause"], r["just"], r["core"])
                for r in recs}
    for e in ledger:
        k = (e["file"], e["word"], e["clause"], e["justification"],
             e["effect"])
        if k not in src_keys:
            failures.append(f"admissions: stale ledger entry {e['id']} "
                            f"{e['file']} {e['word']} -- no matching "
                            f"admission in source (remove or reword)")
    # 3. category machine checks
    for e in ledger:
        w = e["word"]
        cat = e["category"]
        refs = e.get("refs", [])
        just = e["justification"]
        tag = f"admissions: {e['id']} {e['file']} {w} [{cat}]"
        if cat == "callee-unproven":
            for r_ in refs:
                if r_ not in adm:
                    failures.append(f"{tag} ref {r_} is not admitted")
        elif cat == "callee-unannotated":
            for r_ in refs:
                if r_ in annotated_words:
                    failures.append(f"{tag} ref {r_} carries an @effect "
                                    f"annotation -- reword the "
                                    f"justification")
                if r_ not in defs:
                    failures.append(f"{tag} ref {r_} is not a word")
        elif cat == "self-recursion":
            if not _recursive(w, defs):
                failures.append(f"{tag} word not recursive (no callee "
                                f"edge chain back to itself)")
        elif cat == "io-oracle":
            body = "".join(defs.get(w, []))
            toks = set(re.findall(r"[A-Za-z_.!?<>+*-]+", body))
            ok = bool(toks & IO_PRIMS)
            if not ok:
                for r_ in refs:
                    sub = [x for x in ledger
                           if x["word"] == r_ and x["category"] ==
                           "io-oracle"]
                    if sub:
                        ok = True
            if not ok:
                failures.append(f"{tag} no IO/oracle primitive reachable "
                                f"in body or refs")
        elif cat == "spec-missing":
            for r_ in refs:
                if r_ in FBM_SPECS or r_ in arith_defs:
                    failures.append(f"{tag} ref {r_} spec EXISTS -- "
                                    f"false claim, reword")
        elif cat == "induction-pattern":
            if not re.search(r"induction|well-founded|n/4|by 2|countdown"
                             r"|N-1|R\.length", just):
                failures.append(f"{tag} measure/pattern not named")
        elif cat == "literal-floor":
            pass  # numeric check below where the literal is compared
    # false spec-absence claims: "no X spec in Lean" where X exists
    for e in ledger:
        for m in re.finditer(r"no ([A-Za-z_]+) spec", e["justification"]):
            nm = m.group(1)
            if nm in FBM_SPECS or nm in arith_defs or \
                    f"def {nm}" in arith:
                failures.append(
                    f"admissions: {e['id']} {e['word']} claims no {nm} "
                    f"spec but it exists -- reword the justification")
    # numeric literal-floor check: __ln2-style ⌊10^K*ln(2)⌋₀ literals
    try:
        from decimal import Decimal, getcontext
        getcontext().prec = 80
        ln2 = Decimal(2).ln()
        for e in ledger:
            if e["category"] != "literal-floor":
                continue
            m = re.search(r"⌊10\^(\d+) \* ln\(2\)⌋₀", e["effect"])
            if not m:
                continue
            k = int(m.group(1))
            want = int((Decimal(10) ** k) * ln2)
            src = [r for r in recs if r["word"] == e["word"]
                   and r["file"] == e["file"]][0]
            # the word's body literal: first big integer literal in body
            body = "".join(defs.get(e["word"], []))
            lit = re.search(r"\b(\d{10,})\b", body)
            if not lit or int(lit.group(1)) != want:
                failures.append(
                    f"{tag} literal-floor mismatch: body "
                    f"{lit.group(1) if lit else None} != floor "
                    f"{want}")
    except Exception as exc:
        failures.append(f"admissions: literal-floor check error {exc}")
    public_entries = [e for e in ledger
                      if not e.get("word", "").startswith("_")]
    if len(public_entries) > PUBLIC_ADMISSION_CAP:
        failures.append(
            f"admissions: public admission count {len(public_entries)} "
            f"exceeds cap {PUBLIC_ADMISSION_CAP}; private-word entries "
            f"are documentation and uncapped")



def _assumed_just(assumed):
    """(own, justification) for an `# ASSUMED:` diagnostic. Own-word
    admissions and segment taints quote the justification; imported
    words report `imported from ...`."""
    if assumed is None:
        return False, None
    a = assumed.strip()
    if a.startswith("imported from"):
        return False, None
    q = re.search(r'"((?:[^"\\]|\\.)*)"', a)
    if q:
        return True, q.group(1)
    return True, a.strip('"')


def check_admission_gate(failures, taps):
    """Gate aggregate across streams: every admitted effect in a gate
    file's own run must be emitted as an assumed test matching a live
    ledger entry (ok line carrying the own-word `# ASSUMED:` whose
    justification matches), every ledger entry must appear as such an
    assumed test in its file's run, and every annotated non-admitted
    effect must prove -- an ok line that still carries an own-word
    assumption (admission, segment taint, or snapshot-segment admission)
    is rejected unless the ledger covers it."""
    ledger = json.loads((ROOT / "admissions.json").read_text())
    recs = scan_admissions()
    allrecs = _scan_all_effects()
    owner_file = {}
    for r in recs:
        owner_file.setdefault(r["word"], set()).add(r["file"])
    # owner run per annotated effect
    owner = {}
    for r in allrecs:
        owner.setdefault(r["file"], []).append(r)
    for rel, tap in taps.items():
        lines = tap.splitlines()
        i = 0
        tests = []
        while i < len(lines):
            m = re.match(r"^ok \d+ - (.*)$", lines[i])
            if m:
                name = m.group(1).strip()
                assumed = None
                j = i + 1
                while j < len(lines) and not lines[j].strip():
                    j += 1
                if j < len(lines) and lines[j].startswith("# ASSUMED:"):
                    assumed = lines[j][len("# ASSUMED:"):].strip()
                tests.append((name, assumed))
                i = j
            else:
                i += 1
        for name, assumed in tests:
            own, just = _assumed_just(assumed)
            if not own:
                continue
            word = name.split(":", 1)[0] if ":" in name else name
            if rel not in owner_file.get(word, set()):
                continue  # imported word, proven in its own file's run
            norm = re.sub(r"\s+", " ", name)
            jn = re.sub(r"\s+", " ", just or "")
            match = [e for e in ledger
                     if re.sub(r"\s+", " ", e["effect"]) == norm
                     and e["word"] == word and e["file"] == rel]
            covered = bool(match) or any(
                e["word"] == word and e["file"] == rel and
                re.sub(r"\s+", " ", e["justification"]) == jn
                for e in ledger)
            if not match and covered and "@snapshot" in name:
                match = [e for e in ledger
                         if e["word"] == word and e["file"] == rel and
                         re.sub(r"\s+", " ", e["justification"]) == jn]
            if not match:
                failures.append(
                    f"admissions-gate: {rel} own-word assumption without "
                    f"ledger coverage: {name} ({jn[:60]!r})")
            else:
                e = match[0]
                if re.sub(r"\s+", " ", e["justification"]) != jn:
                    failures.append(
                        f"admissions-gate: {rel} {word} justification "
                        f"drifted from ledger: {jn[:60]!r} vs "
                        f"{e['justification'][:60]!r}")
    # every ledger entry live in its owner run as an assumed test
    led_by_file = {}
    for e in ledger:
        led_by_file.setdefault(e["file"], []).append(e)
    for f, es in led_by_file.items():
        if f not in taps:
            failures.append(f"admissions-gate: ledger file {f} not a "
                            f"gate run")
            continue
        tap = taps[f]
        lines = tap.splitlines()
        tests = []
        i = 0
        while i < len(lines):
            m = re.match(r"^ok \d+ - (.*)$", lines[i])
            if m:
                name = m.group(1).strip()
                assumed = None
                j = i + 1
                while j < len(lines) and not lines[j].strip():
                    j += 1
                if j < len(lines) and lines[j].startswith("# ASSUMED:"):
                    assumed = lines[j][len("# ASSUMED:"):].strip()
                tests.append((name, assumed))
                i = j
            else:
                i += 1
        for e in es:
            norm = re.sub(r"\s+", " ", e["effect"])
            jw = re.sub(r"\s+", " ", e["justification"])
            hit = None
            for name, assumed in tests:
                if re.sub(r"\s+", " ", name) != norm:
                    continue
                own, just = _assumed_just(assumed)
                if not own:
                    continue
                if re.sub(r"\s+", " ", just or "") == jw:
                    hit = name
                    break
            if hit is None:
                failures.append(
                    f"admissions-gate: ledger {e['id']} {e['word']} not "
                    f"emitted as its assumed test in {f} (stale or "
                    f"proved)")
    # non-admitted words proven across streams: owner run ok WITHOUT an
    # own-word assumption; assumed results need ledger coverage
    led_keys = {(e["file"], re.sub(r"\s+", " ", e["effect"]))
                for e in ledger}
    for f, rs in owner.items():
        if f not in taps:
            continue
        tap = taps[f]
        lines = tap.splitlines()
        tests = []
        i = 0
        while i < len(lines):
            m = re.match(r"^ok \d+ - (.*)$", lines[i])
            if m:
                name = m.group(1).strip()
                assumed = None
                j = i + 1
                while j < len(lines) and not lines[j].strip():
                    j += 1
                if j < len(lines) and lines[j].startswith("# ASSUMED:"):
                    assumed = lines[j][len("# ASSUMED:"):].strip()
                tests.append((name, assumed))
                i = j
            else:
                i += 1
        for r in rs:
            norm = re.sub(r"\s+", " ", r["core"])
            if (f, norm) in led_keys:
                continue
            hit = None
            ownassumed = False
            for name, assumed in tests:
                if re.sub(r"\s+", " ", name) != norm:
                    continue
                hit = name
                own, _j = _assumed_just(assumed)
                if own:
                    ownassumed = True
            if hit is None and ("@snapshot" not in norm):
                failures.append(f"admissions-gate: {f} non-admitted "
                                f"effect not ok in owner run: "
                                f"{norm[:60]}")
            elif ownassumed:
                failures.append(
                    f"admissions-gate: {f} non-admitted effect assumed "
                    f"without ledger coverage: {norm[:60]}")


if __name__ == "__main__":
    sys.exit(main())
