# Proposal

## Why

`fbm_verify` re-searches on every run. For each `@effect` word it
peels the word's `Prog` token by token, and at each step it
auto-applies callee `*_effect` lemmas found by scanning the
environment — the full-environment scan behind the current 11 whnf
timeouts. The 218 passing proofs re-pay that search on every
`test:lean` run, so the suite is slow and the real failures (the
11 timeouts, task 5, JAIC's domain) are expensive to iterate on.

The hand-written explicit `fbm_verify [...]` lists are the manual
version of the fix: `range` and `count` keep theirs because bare
search hits an iteration limit there (130/124 goals). But
hand-written lists go stale on renames — the Dec 1 stale-identifier
failures (`__next_effect` / `__e_effect`) were exactly that cost —
and the Dec 1 policy is now to stop writing them by default.

Truss solves the same problem with a receipt cache
(`docs/compiler/proof-checker.md`, "Receipt caches"): proof search
runs once, the winning derivation is saved as a certificate keyed
by a digest of the obligation, and later runs replay the
certificate against the reconstructed obligation, searching afresh
only on a miss or a failed replay. This change ports that shape to
Fbm: a generated, per-word cache of the dep list that worked,
keyed by an obligation hash, replayed by the emitter. Lean still
verifies every theorem; the cache only shortcuts the search
inside `fbm_verify`, never the verification itself.

## What Changes

- A versioned, gitignored cache file,
  `lean-proof/.proof-cache.json`: one entry per `@effect` word,
  keyed by an obligation hash, carrying the ordered dep list
  (`*_effect` lemmas + `Prog` defs) the tactic actually applied
  on a successful run.
- `emitter.py`: computes the obligation hash per word; on a cache
  hit emits `fbm_verify [cached list]`, on a miss emits bare
  `fbm_verify`. Theorem statements are unchanged — only the
  tactic argument changes.
- `Fbm/Prover.lean`: records which deps the tactic applied on a
  successful run (recording only; no change to candidate
  selection or proof semantics). The recording channel is proven
  by a spike before the rest is built.
- `check.py`: extracts the recorded lists from a successful Lean
  run, updates the cache atomically, reports `replayed` /
  `searched` counts, and gains a `--replay-only` strict mode
  (fail any word with no replaying entry, no fallback search).
- Migration: seed the cache from a full successful run with the
  two hand-written lists (`range`, `count` in `ff/lib/core/core.ff`)
  still in place, then delete those lists from the sources — the
  cache becomes the mechanism, and no new hand-written lists are
  added.

## Capabilities

### New Capabilities

- `fbm-verify-receipt-cache`: generated per-word dep-list cache
  for `fbm_verify`, keyed by obligation hash, with replay-first
  emission, atomic update after successful verification, and a
  strict `--replay-only` mode.

### Modified Capabilities

## Impact

- `lean-proof/emitter.py` (obligation hash, cache read, cached
  list emission).
- `lean-proof/Fbm/Prover.lean` (recording which deps applied;
  JAIC review — it touches the core proof loop).
- `lean-proof/check.py` (recorded-list extraction, atomic cache
  update, counts, `--replay-only`).
- `lean-proof/.proof-cache.json` (new, gitignored) and
  `lean-proof/.gitignore` (ignore it).
- `ff/lib/core/core.ff` (delete the two hand-written
  `fbm_verify [...]` lists once the cache is seeded).
- `lean-proof/HELP.md`, `README.md` (cache docs).
