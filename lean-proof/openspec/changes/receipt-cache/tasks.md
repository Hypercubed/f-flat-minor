# Tasks

## 0. Gate (do first)

- [x] 0.1 Confirm branch `alongside-checker` @ `5039f4c` (or
  later): `git status` clean, baseline suite recorded on the real
  files — prelude 218/229, primitives 34/34, pins PINS OK, the
  11 whnf timeouts by name. If the baseline differs, stop — this
  change waits for a re-baseline.
- [x] 0.2 This change is reviewed by the user before any
  implementation begins (spec-first). No task below starts
  until the review lands.

## 1. Spike — prove the recording channel

- [x] 1.1 In a scratch copy (not the real `Prover.lean`), prove
  that a successful `fbm_verify` run can report, per theorem,
  the ordered dep list it actually applied — covering deps
  applied via the explicit-dep path AND via auto-apply.
  Leading candidate: `logInfo` from the tactic, read through
  `lake env lean --json` (which `check.py` already parses).
  Judge the alternatives (tactic-written side file, second Lean
  pass) and record the decision with the reason.
- [x] 1.2 If the auto-apply path cannot be logged, record that
  explicitly with the coverage consequence (dep-path-only
  recording; words that only succeed via auto-apply get no
  useful entry) and proceed on that basis — do not fake the
  data. The spike report names which of the 218 passing words
  would get a recordable entry.

## 2. Obligation hash (`emitter.py`)

- [x] 2.1 Implement the canonical obligation hash per word with
  exactly the inputs in the spec delta: effect text (shape,
  `requires`, `ensures`, tier / clause text); the word's `Prog`;
  the effect statements of its direct callees; emitter,
  `Fbm/Prover.lean`, `Fbm/EffectMacro.lean`, `Fbm/Arith.lean`,
  and Lean toolchain versions. The word's own name is excluded
  (label only).
- [x] 2.2 Unit tests on fixtures: renaming a word leaves its hash
  unchanged; changing the effect text changes the hash; changing
  a callee's body while its effect stays the same leaves the
  caller's hash unchanged; changing a callee's effect changes
  the caller's hash; changing `Fbm/Prover.lean` changes every
  hash.

## 3. Emitter replay

- [x] 3.1 `emitter.py` reads `lean-proof/.proof-cache.json`
  (missing file = empty cache, no error). On a hash hit it emits
  `fbm_verify [cached list]`; on a miss it emits bare
  `fbm_verify`, exactly as today. Theorem statements are
  byte-identical either way — only the tactic argument changes.
- [x] 3.2 A cache entry whose hash matches but whose list
  fails to replay is never an error at emission time: the
  tactic's existing deps-first-then-auto-apply order falls back
  to full search in the same run.

## 4. `check.py` — update, counts, strict mode

- [x] 4.1 `check.py` extracts the recorded dep lists from a
  successful Lean run (channel per the spike, task 1) and
  updates the cache atomically (temp file + rename) and only
  after the run for that file passes. Only re-searched entries
  change; orphan entries for deleted/renamed words are pruned.
  A failed run never writes.
- [x] 4.2 `check.py` reports `replayed` / `searched` counts on
  stderr per file (replayed = theorems whose cached list was
  emitted; searched = theorems emitted bare).
- [x] 4.3 `check.py --replay-only`: a word with no replaying
  cached entry fails (TAP `not ok`, diagnostic naming the
  word), with no fallback search. Requires the tactic-side
  strict switch (disable auto-apply fallback); JAIC review.
  If the switch proves too invasive, park this task, ship
  hint-only, and record the decision — do not hold the rest of
  the change for it.

## 5. `Prover.lean` recording instrumentation

- [x] 5.1 Port the spike's recording into the real
  `Fbm/Prover.lean` (recording only; no change to candidate
  selection, order, iteration limit, or splitting). JAIC review
  before landing — this touches the core proof loop. Full-suite
  gate after: prelude 218/229, primitives 34/34, pins OK, same
  11 timeouts by name.

## 6. Migration — seed the cache, delete the hand-written lists

- [x] 6.1 Run the full suite with the two hand-written lists
  (`range`, `count`) still in place; the recorded traces seed
  the initial cache entries for them.
- [x] 6.2 Delete the two `fbm_verify [...]` lists from
  `ff/lib/core/core.ff` (lines 98, 103). Re-run the suite: the
  emitter now emits the cached lists, results identical
  (prelude 218/229, primitives 34/34, pins OK, same 11 timeouts
  by name). No new hand-written lists are added anywhere.
- [x] 6.3 Add `.proof-cache.json` to `lean-proof/.gitignore`.
  Confirm `git status` shows the cache file untracked-ignored.

## 7. Gates + docs

- [x] 7.1 Full suite on the real files via the pipeline:
  prelude 218/229, primitives 34/34, pins OK, same 11 timeouts
  by name. Report whether any of the 11 changed status
  (pass/fail); none is required to pass.
- [x] 7.2 No-op re-run: second consecutive `test:lean` with no
  source changes reports (near-)all theorems `replayed` and
  measures the wall-time improvement over the task 0 baseline.
  Report the numbers; no time target is promised.
- [x] 7.3 Cold-cache run: delete `.proof-cache.json`, re-run —
  results identical to task 7.1 (all `searched`), cache
  regenerated.
- [x] 7.4 Tamper tests: corrupt one cached entry → the word
  falls back to search and the suite still passes; change one
  word's effect text → its entry is ignored (hash mismatch) and
  the word re-searches.
- [x] 7.5 Update `HELP.md` + `README.md` (cache file, hash
  inputs, `--replay-only`, counts). `openspec validate` clean.
  Full regression green.
