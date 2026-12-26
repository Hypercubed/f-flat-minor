# Design

## Context

See `proposal.md`. Current state on `alongside-checker` @ `5039f4c`:
prelude 218/229, primitives 34/34, pins PINS OK, the only failures
the same 11 whnf timeouts (checker scaling, task 5, JAIC's
domain). Bare `fbm_verify` is the default (Dec 1, user-directed);
the only hand-written dep lists left are `range` and `count` in
`ff/lib/core/core.ff:98,103`, kept because bare search hits an
iteration limit there.

The pipeline is `emitter.py` (parse `@effect` + defs, emit `Prog`
defs + `fbm_effect` theorems) → `check.py` (run
`lake env lean --json` on the generated Lean, attribute errors to
theorems via doc comments, emit TAP). `fbm_verify` is defined in
`Fbm/Prover.lean` (`syntax "fbm_verify" ("[" term,* "]")?`,
`FbmVerify.run`).

One verified mechanism makes the v1 design small: inside the
tactic's step function, explicit deps are tried first and
auto-apply covers the rest — `for dep in _deps do ... if applied
then return true`, followed by `tryAutoCallee` with the comment
"Deps (old path) tried first; auto-apply covers the new path"
(`Fbm/Prover.lean`, `FbmVerify` step). So emitting
`fbm_verify [cached list]` already gives hint-then-search in a
single Lean run: the cached deps are tried first, and if they do
not close the goal the tactic falls back to its normal full
search. V1 therefore needs no new tactic for replay — only a way
to record which deps a successful run applied.

## Goals / Non-Goals

**Goals:**
- A passing word's re-verification replays its cached dep list
  instead of re-paying the full environment scan, in a single
  Lean run per file, with no change to theorem statements.
- The cache is generated, never hand-written; it replaces the two
  remaining hand-written lists and no new ones are added.
- A stale or corrupt entry can never make a false effect pass and
  can never fail a word that bare search would pass: replay
  failure falls back to bare search in ordinary mode.
- Invalidation is exact and content-based: the entry for a word
  is used only when its obligation hash matches.

**Non-Goals:**
- Fixing the 11 whnf timeouts (task 5, JAIC's domain). The cache
  does not fix failing words — there is no successful trace to
  record for them. It makes the 218 passing proofs cheap so the
  timeouts are cheaper to iterate on. The suite gate measures
  whether any of the 11 change status and reports it; none is
  required to pass.
- Changing checker semantics: candidate selection, the
  deps-first/auto-apply order, the 512-iteration limit, and the
  conditional-splitting behaviour are all unchanged.
- A committed cache. The cache file is gitignored (local speedup
  first); a committed/shared cache is a separate decision, not
  this change.
- Redesigning the three tiers (`@by-axiom` / `@by-shape` /
  `@assume`) — that question is parked. The cache is
  tier-agnostic: it applies only to words proved by `fbm_verify`
  search (plain `@effect` and `@by-proof` with `fbm_verify`);
  `@by-axiom`, `@by-shape`, and `@assume` words involve no
  search and get no entry.
- Release / publish steps. No verify-on-Scribe tasks.

## Decisions

- **Dep-list-only v1, not a full step trace.** The cached value
  is the ordered list of callee `*_effect` lemmas (and `Prog`
  defs, as today) the tactic applied. That is exactly what
  `fbm_verify [...]` already consumes, so replay needs no new
  tactic syntax and no new checker. A per-step trace (which
  primitive lemma closed which step) is deferred: if dep-list
  replay proves insufficient for some word, that word keeps bare
  search (correct, just not faster) and the gap is reported, not
  papered over.
- **Key by obligation hash, word name as label only.** The hash
  covers: the effect text (shape, `requires`, `ensures`, tier /
  clause text); the word's `Prog` (body tokens with callee `Prog`
  refs); the effect statements of its direct callees; and the
  versions of the emitter, `Fbm/Prover.lean`,
  `Fbm/EffectMacro.lean`, `Fbm/Arith.lean`, and the Lean
  toolchain. The word's own name is excluded from the hash, so a
  rename orphans the old entry instead of wrongly reusing it.
  Caller invalidation is by callee *effect*, not callee body:
  redefining a callee with the same effect leaves callers'
  hashes unchanged — that is the implementation-independence the
  alongside-checker plan is built for. Hashing a callee body
  into a caller would invalidate callers on every provider
  change and defeat the point.
- **Global invalidation on checker change (v1 simplification).**
  Any change to `Fbm/Prover.lean`, `Fbm/EffectMacro.lean`, or
  `Fbm/Arith.lean` invalidates every entry (cold cache, full
  re-search, still correct). Per-word checker-dependency
  tracking is deferred.
- **Hint by default, strict as an opt-in.** Ordinary mode replays
  the cached list and falls back to bare search on failure.
  `--replay-only` is strict: a word with no replaying entry
  fails, with no fallback search. Strict mode needs a
  tactic-side switch to disable the auto-apply fallback, which
  touches the core proof loop — JAIC review, and if it proves
  too invasive the strict flag is parked and hint-only ships.
- **Update after success only, atomically.** `check.py` writes
  the cache only after the Lean run for that file passes, and
  only the entries that were re-searched change; unchanged words
  keep their entries untouched. A failed run never writes. The
  write is atomic (temp file + rename) so an interrupted run
  cannot leave a half-written cache.
- **Recording channel decided by spike.** Leading candidate:
  the tactic emits the applied dep list via `logInfo`, which
  `check.py` already receives through `lake env lean --json`
  (it parses Lean JSON messages today). Alternatives (a
  tactic-written side file, a second Lean pass) are judged in
  the spike. The spike must also answer whether deps applied
  via the auto-apply path can be logged, not only the explicit
  dep path: if the auto path cannot be logged, recording is
  dep-path-only and words that only ever succeed via auto-apply
  get no useful entry (still correct, reduced coverage — the
  spike reports the coverage).

## Risks / Trade-offs

- **Risk**: the recording channel is unproven — `fbm_verify`
  does not log its trace today. -> **Mitigation**: task 1 is a
  spike that proves per-theorem dep lists can be extracted
  before anything else is built; the rest of the change does
  not start until the spike lands.
- **Risk**: dep-list replay is insufficient for some word (the
  list that worked once does not replay, e.g. order-sensitive
  auto-apply interactions). -> **Mitigation**: ordinary mode
  falls back to bare search in the same run, so the worst case
  is today's behaviour, not a regression. The gate measures
  per-word replay success and reports words that never replay.
- **Risk**: hash too coarse (checker change wipes the whole
  cache). -> **Mitigation**: accepted v1 cost — a cold cache is
  slow but correct, and checker changes are infrequent relative
  to word edits.
- **Risk**: hash too fine (callers invalidated by unrelated
  changes). -> **Mitigation**: hash covers callee effects, not
  callee bodies; task 2 has unit tests for exactly that
  (callee body change with same effect → caller hash unchanged).
- **Risk**: `Prover.lean` recording instrumentation regresses
  the prover. -> **Mitigation**: recording only, no semantic
  change; JAIC review before it lands; full-suite gate after
  (prelude 218/229, primitives 34/34, pins OK, same 11 timeouts
  by name).
- **Risk**: cache file becomes a merge/conflict burden.
  -> **Mitigation**: gitignored from the start; it is build
  output, not source. A first run after a clone pays one full
  search.
