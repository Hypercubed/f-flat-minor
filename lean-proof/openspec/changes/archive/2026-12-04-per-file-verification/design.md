# Design

## Context

See `proposal.md`. Today `test:lean` runs one `prove` over the
flat suites (`core.flat.ff`, `math.flat.ff`, `seq.flat.ff`), and
each suite is flattened from its own root, so it inlines its
dependencies. `core.ff`'s words are therefore verified three
times per full run. The emitter takes a flat file and emits one
Lean file proving every annotated word in it; there is no notion
of "this file's words" vs. "imported words", because the flattened
output carries no file boundaries (the file:line markers were
removed in November, and the TS preprocessor emits none). This
change adds boundary marks to the preprocessor output, so the
emitter can classify words by source file.

The verification cache (hash word + transitive callee contracts,
skip unchanged) would fix the duplication by skipping proofs whose
hash matches. This change fixes it structurally instead: the
source file becomes the unit of verification, and imported effects
are trusted statements in a run because their files get their own
runs. No cache file, no hash, no staleness.

## Goals / Non-Goals

**Goals:**
- Each annotated word is proven exactly once per full run, in its
  own source file's run. No word's proof runs twice.
- A file's run can use its callees' contracts (from any file) to
  prove its own words.
- Single-file runs (`chomp check -- <file>`) keep working, with
  their conditional nature visible.
- TAP output stays per-theorem; the full-run gate is still green
  with the same theorem count.
- `test:lean` fails if any file's run fails (the set of runs is
  the unit of trust).

**Non-Goals:**
- A content-hash verification cache (across-run skipping). That
  remains a separate, undecided option; this change removes the
  within-run duplication without it.
- Lean module imports between per-source files. That is the
  deeper fix; this change gets the dedup without restructuring
  the emitter into modules.
- Changing the effect language, `fbm_verify`, or the TAP format.

## Decisions

- **The preprocessor emits file boundary marks.** The TS
  preprocessor marks, in the flattened output, where each source
  file's inlined content begins (structural delimiters, not the
  old Lean-side file:line markers). The marks are useful beyond
  this change, for error attribution and tooling.
- **The emitter classifies words from the boundary marks.**
  The emitter takes the explicit file path (new flag, e.g.
  `--prove-file <path>`), reads the boundary marks in the flat
  file, and treats the words between the explicit file's marks
  as *local* (prove them) and all others as *imported* (assert
  them). Fallback if boundaries are not ready: the emitter reads
  the explicit file itself to collect its defined word names.
  No other preprocessor change is needed.
- **Imported effects are Lean `axiom`s.** Same name and same
  statement the `fbm_effect` theorem would have, so the macro's
  callee lookup finds them exactly as it finds proven theorems.
  The axiom is justified by the file's own run, not by a hash.
  (To verify during implementation: the macro's lookup finds an
  axiom by name the same way it finds a proven theorem. If it
  does not, fall back to `theorem ... := by sorry` or adjust the
  lookup — do not silently re-prove imported words.)
- **Every word is classified, or the run fails.** The emitter
  must account for every word in the flat file as local or
  imported. A word in the explicit file that does not appear in
  the flat file, or a word in the flat file that is neither local
  nor imported, fails loudly. No silent drops.
- **check.py reports proven vs. assumed.** Each run prints how
  many theorems were proven and how many were assumed (e.g. a TAP
  comment `# proven N, assumed M`). A single-file run that
  assumes more than it proves is visibly conditional.
- **Chomp runs `check` per source file, in dependency order.**
  `test:lean` enumerates the `.ff`/`.ffp` files to verify and
  runs `check` on each (flatten + emitter with `--prove-file` +
  `check.py`). Core runs before math before seq. A dependency
  failure fails the whole `test:lean`. The flat suites
  (`core-flat`, `math-flat`, `seq-flat`) remain as flattening
  inputs where useful, but are no longer the verification unit.
- **The import graph is a DAG.** Separate compilation is sound
  only if dependencies are acyclic: a cycle would leave both
  sides assumed and neither proven. The file set is
  topologically ordered (core < math < seq); a cycle is a build
  error, not a silent pass. The emitter or the chomp task list
  asserts this.

## Risks / Trade-offs

- **Risk**: the macro's callee lookup does not find axioms (or
  treats them differently from proven theorems).
  -> **Mitigation**: verify with a small test during
  implementation (a word calling an imported word, with the
  imported effect as an axiom, must prove). Fall back to
  `theorem ... := by sorry` or a lookup adjustment if needed.
- **Risk**: a single-file run passes while a dependency is
  broken, because the dependency's effects are assumed.
  -> **Mitigation**: `check.py` reports assumed counts; HELP.md
  / README.md document that a single-file check is conditional
  on its dependencies' checks passing; `test:lean` runs all
  files, so the full run is sound.
- **Risk**: a mutual import cycle leaves both sides assumed and
  neither proven, and the full run passes vacuously.
  -> **Mitigation**: assert the file set is topologically
  ordered (no cycles) in the emitter or the chomp task list;
  document cycles as unsupported.
- **Risk**: per-file Lean invocations cost more in aggregate
  than the current four-file prove (Lean startup + re-elaboration
  of imported Prog defs per file).
  -> **Mitigation**: Prog defs are cheap to elaborate; the
  expensive part (the proofs) runs once. Measure the full run;
  if per-invocation overhead dominates, batching is future work,
  not this change.
- **Risk**: the emitter's word list from the explicit file misses
  a word (macro-expanded, `.inline`, or otherwise renamed).
  -> **Mitigation**: the classify-every-word check fails loudly
  on any mismatch; the gate below verifies the proven count
  equals the annotated-word count across the full run.
