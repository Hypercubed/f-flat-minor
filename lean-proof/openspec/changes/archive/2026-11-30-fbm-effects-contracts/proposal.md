# Proposal

## Why

The `lean-effect-macro` + `thin-generator` project proved 162/162 core theorems but built the wrong thing: per-word name gates in `generate.py::_fbm_effect_migratable` decide, in Python, what kind of proof each word needs. A first-draft successor (this change's Phase 1: delete name gates, route on shape predicates) was reviewed and withdrawn before implementation, because it moves the assumption rather than removing it: fresh names with the *same implementation shape* prove, but redefining `choose` with a *different implementation* that still meets its effect fails the shape check (`_is_cond_shape` reads the program's quotation-token set — an implementation shape, not the effect). Name-independence is not implementation-independence, and the goal demands the latter.

The owner's reframed goal (Nov 29 2026): **effect contracts for F♭m in Lean, like TypeScript is for JS but stronger and verifiable.** An `@effect` is a contract written in the `.ff` file; Lean machine-checks that the definition satisfies it, using the definition plus the contracts of the words it calls — no other information. Gradual and opt-in: when the checker cannot close a goal, a human supplies `@by-proof` / `@by-induction` / `@by-axiom`, or the word stays unchecked — the escape hatch is the system working, not failing.

This change builds that system: a minimal checker alongside the old generator, migrating words over one by one, deleting the old routing when the new checker covers core.

## What Changes

- **New minimal emitter** (~200 lines, new file alongside `generate.py`, not a refactor of it): parse `@effect` + definitions in, emit `Prog` def + one `fbm_effect` declaration out. No flags, no routing, no shape predicates, no proof search. Special-cases primitives only (their semantics are fixed by `Interp.lean`); never special-cases lib defined words.
- **Generic Lean checker**: `fbm_verify` extended with the eval-point rule (quotation-body hypothesis applied at the eval dispatch stack with leftover fuel/queue/frame — `Spec.eval_head` exists; the dispatch computation moves into Lean or into macro-emitted terms). Token-by-token peeling for everything else already exists and is probe-verified sound.
- **Prototype gate**: four words from scratch through the new checker — `choose`, a *redefined* `choose` (different implementation, same effect — the test the withdrawn Phase 1 fails), `bi2`, `loop`. All four GREEN via the new path, old suite untouched alongside.
- **Migration + deletion criterion**: words migrate one by one (new checker proves, parsed-equal TAP); the old routing layer (`_prepare_*`, per-word gates, lib-word flags) deletes when the new checker covers core. Residual-emitter deletion is owned by this migration, not a follow-up.
- **Global rules carried over**: no new Python proof emitters; `needs @by-proof` is a terminal state; primitives-only flags (special-case `Tok` semantics, never lib-word families); tool-boundary section (induction variety, arithmetic identities, IO stay human-proved).
- The withdrawn Phase 1 box-deletion plan is superseded, not patched: its probe evidence (W1–W4, macro-path probes) is retained as regression data, its routing-deletion boxes are recast as optional cleanup with no independence claim.

## Capabilities

### New Capabilities
- `lean-effect-prover`: minimal alongside checker — flag-free emission plus generic token-by-token verification, covering `choose`, redefined-`choose`, `bi2`, `loop` from scratch with zero per-word Python.
- `lean-effect-prover`: implementation-independence — a redefined word meeting its effect verifies with no framework edits of any kind (name, shape, or flag).

### Modified Capabilities
- `lean-effect-prover`: every word the generic checker cannot close fails with a word-naming clean problem or terminal `needs @by-proof`; no new Python proof path is ever added.

## Impact

- New: minimal emitter file + `fbm_verify` eval-point rule in `Fbm/Prover.lean` (or macro-emitted dispatch terms as explicitly temporary stepping stone with convergence test).
- Untouched during prototype: `generate.py`, old suite, `check.py`, `ff/lib/**` (old system stays green alongside).
- Deleted at migration criterion: old routing layer (`_prepare_*` machinery, per-word gates, `_fbm_effect_*` lib-word flags, deleted-fallback emitters stay deleted).
- `lean-proof/HELP.md` + `README.md` (contract-system docs: gradual opt-in, escape hatches, tool boundary).
- All `@effect` suites stay green throughout (`chomp test:lean` parsed-equal gate; 162 theorems are regression evidence, not baggage).

## Non-goals

- No refactor of `generate.py` into independence (withdrawn path — shape routing cannot reach implementation-independence).
- No automatic induction/arithmetic/IO reasoning (human-supplied clauses; tool boundary, stated).
- No lib re-annotation or definition changes.
