# Spec Delta

## Purpose

Give `fbm_verify` a generated receipt cache (modelled on Truss's
receipt cache): the dep list that worked for a word is saved once
under an obligation hash and replayed on later runs, so passing
words stop re-paying the full callee scan on every `test:lean`.
Lean still verifies every theorem; the cache only shortcuts the
search inside the tactic, never the verification.

## ADDED Requirements

### Requirement: Obligation hash per @effect word
The system SHALL compute a canonical obligation hash for each
`@effect` word from: the effect text (stack shape, `requires`,
`ensures`, tier / clause text); the word's `Prog` (body tokens
with callee `Prog` refs); the effect statements of its direct
callees; and the versions of the emitter, `Fbm/Prover.lean`,
`Fbm/EffectMacro.lean`, `Fbm/Arith.lean`, and the Lean toolchain.
The word's own name SHALL be excluded from the hash (it is a
label only). A callee's body SHALL NOT enter a caller's hash —
only the callee's effect statement.

#### Scenario: Rename leaves the hash unchanged
- **WHEN** a word is renamed with its effect text and body unchanged
- **THEN** its obligation hash is unchanged (the old cache entry is
  orphaned by name, not wrongly reused)

#### Scenario: Callee body change keeps the caller's hash
- **WHEN** a callee is redefined with a different body but the same
  effect statement
- **THEN** the caller's obligation hash is unchanged

#### Scenario: Callee effect change invalidates the caller
- **WHEN** a direct callee's effect statement changes
- **THEN** the caller's obligation hash changes

### Requirement: Receipt cache file
The system SHALL maintain `lean-proof/.proof-cache.json`, a
versioned JSON file (missing file = empty cache), with one entry
per `@effect` word keyed by its obligation hash and carrying the
ordered dep list (`*_effect` lemmas and `Prog` defs) the tactic
applied on a successful run, plus the word's Lean name as a
label. The file SHALL be gitignored (build output, not source).
Words proved without `fbm_verify` search (`@by-axiom`,
`@by-shape`, `@assume`) SHALL have no entry.

#### Scenario: Cache file absent on first run
- **WHEN** `.proof-cache.json` does not exist
- **THEN** every word is emitted bare (all `searched`) and the
  file is created by the successful run

### Requirement: Emitter replays cached dep lists
The system SHALL emit, for each word whose obligation hash hits
the cache, `fbm_verify [cached list]`; on a miss it SHALL emit
bare `fbm_verify`. The emitted theorem statement SHALL be
identical either way — only the tactic argument changes.

#### Scenario: Cache hit replays
- **WHEN** a word's hash matches a cache entry
- **THEN** the generated Lean proves the word with
  `fbm_verify [cached list]` and the theorem statement is
  byte-identical to the bare emission

### Requirement: Cache update after successful verification only
The system SHALL update the cache only after the Lean run for
that file passes, atomically (temp file + rename), changing only
the entries that were re-searched and pruning entries for
deleted or renamed words. A failed run SHALL NOT write the
cache.

#### Scenario: Failed run leaves the cache untouched
- **WHEN** a Lean run fails for any word in a file
- **THEN** `.proof-cache.json` is byte-identical to before the run

### Requirement: Replay failure falls back to bare search
The system SHALL fall back to full `fbm_verify` search in the
same Lean run when a cached dep list does not close the goal
(the tactic's existing deps-first-then-auto-apply order). A
word SHALL fail only if both the replay and the bare search
fail. A stale or corrupt cache entry SHALL therefore never
fail a word that bare search would pass.

#### Scenario: Corrupt entry falls back
- **WHEN** one cached entry is corrupted and the suite runs
- **THEN** that word re-searches and passes, and the suite result
  is unchanged

#### Scenario: Effect change ignores the old entry
- **WHEN** a word's effect text changes
- **THEN** its old entry is ignored (hash mismatch) and the word
  re-searches

### Requirement: Strict replay mode
The system SHALL provide `check.py --replay-only`, under which a
word with no replaying cached entry fails (TAP `not ok`,
diagnostic naming the word) with no fallback search.

#### Scenario: Strict mode on a cold cache
- **WHEN** `check.py --replay-only` runs with no cache file
- **THEN** every `fbm_verify` word fails with a missing-evidence
  diagnostic and no search is attempted

### Requirement: Replay/search accounting
The system SHALL report, per file on stderr, how many theorems
were `replayed` (cached list emitted) and how many were
`searched` (emitted bare).

#### Scenario: No-op re-run is all replayed
- **WHEN** `test:lean` re-runs with no source changes after a
  successful run
- **THEN** the counts report (near-)all theorems `replayed`

### Requirement: Generated cache replaces hand-written dep lists
The system SHALL NOT add hand-written `fbm_verify [...]` lists
in `.ff` / `.ffp` sources as the dep-list mechanism; the
generated cache is the mechanism. The two remaining hand-written
lists (`range`, `count`) SHALL be deleted from the sources once
their cache entries are seeded. A hand-written list is permitted
only as a diagnosed workaround when the cache demonstrably
cannot serve a word, with a dated comment naming the cause.

#### Scenario: Seeded lists are removed from source
- **WHEN** the cache is seeded from a successful run with the
  `range` / `count` lists in place and those lists are then
  deleted from `ff/lib/core/core.ff`
- **THEN** the suite result is identical (prelude 218/229,
  primitives 34/34, pins OK, same 11 timeouts by name)
