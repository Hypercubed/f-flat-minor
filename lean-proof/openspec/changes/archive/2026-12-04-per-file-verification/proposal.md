# Proposal

## Why

`lean-proof/chompfile.toml` now runs per-file suites (`core-flat`,
`math-flat`, `seq-flat`) instead of the single prelude. Each suite
is flattened from its own root, so it inlines its dependencies:
`core.ff`'s words are verified three times per full run (once in
`core-flat`, once in `math-flat`, once in `seq-flat`). The
verification cache (hash word + transitive callee contracts, skip
unchanged) was discussed as one fix, but there is a structural fix
that needs no cache and no content hash: make the **source file**
the unit of verification.

When the emitter runs on an explicit file (say `exp.ffp`), it
already sees the whole flattened program (the preprocessor inlined
the imports). It can emit Prog definitions and effect statements
for every word — so the explicit file's proofs can use its callees'
contracts — while emitting effect *proofs* only for the words
defined in the explicit file itself. Imported words' effects are
asserted as Lean axioms (same name, same statement), trusted
because those words are proven in their own files' runs. Chomp
then runs `check` on each source file we want to verify, instead of
relying on the combined flat suites: each word is proven exactly
once, in its own file's run, and the duplication falls out of the
run structure. This is separate compilation, not a cache.

## What Changes

- The TypeScript preprocessor emits file boundary marks in the
  flattened output, so the emitter can tell which words came
  from which source file. (Boundary marks are structural
  delimiters in the flattened stream, not the old Lean-side
  file:line markers — and they are useful beyond this change,
  for error attribution and tooling.)
- `emitter.py`: gains a prove-only mode. Using the boundary
  marks, it knows which words are local to the explicit file and
  which are imported, then emits Prog definitions for all words
  in the flattened program, effect *proofs* (`fbm_effect`
  theorems) only for the explicit file's words, and imported
  words' effects as Lean `axiom`s (same name, same statement, no
  proof). Every word in the flat file must be classified local or
  imported; an unclassified or missing word fails loudly.
  (Fallback if boundaries are not ready: the emitter reads the
  explicit file to collect its defined word names.)
- `check.py`: threads the explicit file path to the emitter, and
  reports how many theorems were proven vs. assumed in the run,
  so a single-file run's conditional nature is visible.
- `chompfile.toml`: `test:lean` runs `check` per source file
  (each `.ff`/`.ffp` we want to verify) instead of one `prove`
  over the flat suites. The flat files remain the *input* (the
  emitter needs the flattened program), but they are no longer the
  verification unit. Runs are in dependency order (core before
  math before seq); a dependency failure fails the whole
  `test:lean`.
- Docs: HELP.md / README.md pipeline docs updated to the
  per-source-file shape.

## Capabilities

### New Capabilities

- Per-file verification: the emitter proves only the explicit
  file's words and asserts imported effects as axioms, so each
  word is proven exactly once per full run.
- Proven-vs-assumed reporting in `check.py`, so a run says how
  much of it was actually proven.

### Modified Capabilities

- `test:lean` pipeline shape: from one `prove` over the flat
  suites to `check` per source file.

## Relationship to the verification cache

This change is an alternative to the verification cache for the
within-run duplication, not a prerequisite for it. The cache
(hash word + transitive contracts, skip unchanged) would additionally
skip unchanged words *across* runs; this change removes the
within-run 3x duplication structurally, with no cache file and no
staleness risk. The cache remains an open option for across-run
savings and is not decided here.
