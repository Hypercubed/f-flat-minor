# Design

## Context

`generate.py` (9,193 lines) grew by doing proof search in Python: `_prepare_*` machinery, `_emit_spec_*` emitters, `_sim_runq*` simulators, and the `_fbm_effect_migratable` gate with ~25 per-word name boxes plus lib-word flags (`_fbm_effect_runq/_cond/_branch/_between/_compose/_cf/_loop_plain` — named after lib families, not primitives). Deleting names one box at a time bottoms out at shape routing, which is the same assumption one layer down (proven by the withdrawn Phase 1: `_is_cond_shape` reads the program's quotation-token set, so a redefined `choose` without `?` fails the gate). The routing layer cannot be refactored into independence; it is replaced by a minimal checker built alongside it.

## What is kept vs thrown away

KEEP (salvageable — interpreter model, contract language, evidence): `Fbm/Interp.lean` (`Tok`/`step`/`exec`/`execQ`, tested against the TS engine); `Spec`/`SpecErr`/`SpecExit` predicates (frame-polymorphic, fuel-abstracted); `fbm_verify` head-peeling for primitives and sequence (probe-verified sound: W2 ~40 reorderings GREEN, wrong contracts rightly refused); `@effect` syntax and `Prog` emission; `check.py` TAP reporting; the 162 theorems as a regression suite — evidence the contracts are true, not baggage.

THROW AWAY at the migration criterion (baggage — Python doing proof work): `_prepare_*` machinery, per-word gates, lib-word flags, `_sim_runq*` simulators, per-word macro tails. Old system stays green alongside the new checker until the criterion is met, then deletes.

## The new checker (alongside, not a refactor)

- **Minimal emitter** (new file, ~200 lines): parse `@effect` + defs → emit `Prog` def + one `fbm_effect` declaration. No flags, no routing, no shape predicates. Primitives-only special-casing (fixed `Tok` semantics); lib words never special-cased.
- **Generic verification** (Lean, in `Fbm/Prover.lean` or the macro): peel `Prog` token by token — primitive `Tok` → its `Spec` lemma; `Tok.call` → callee effect theorem; `Tok.eval`/`Tok.cond`/`Tok.cons` → quotation rules for those primitives with generic fuel/frame/dispatch plumbing. The eval-point rule (body hypothesis at the dispatch stack with leftover fuel/queue, prefix-aware per the v35 finding) is the one unbuilt piece: two candidate shapes, (A) macro-emitted dispatch terms (explicitly temporary) converging to (B) Lean-side prefix simulation. Prototype decides.
- **Convergence test for (A)→(B)**: `myorelse`/`mydip` GREEN via the macro path under (B), not (A). If (B) fails, report the per-family blocker instead of landing (A) permanently.

## Global constraints (whole change)

- **No new Python proof emitters.** Anything the generic checker cannot close stays parked/assumed/hand-proved — never a new Python path.
- **`needs @by-proof` is a terminal state** (the TypeScript cast — gradual opt-in working as designed).
- **Primitives-only flags.** Special-case `Tok` semantics (fixed by `Interp.lean`); never lib-word families. If any lib-word flag must stay, name it and prove it is not a lib assumption — default is delete.
- **Two-number measurement** where lines are claimed: name-gated lines deleted (gate scope + file net); proof logic moved to Lean. No number pinned without a measured scratch-copy cut + parsed-equal TAP.

## Migration order

1. **Prototype**: new emitter + eval-point rule; `choose`, redefined-`choose` (different implementation, same effect), `bi2`, `loop` GREEN from scratch; old suite parsed-equal alongside.
2. **Migrate** core word by word (new checker proves, parsed-equal TAP each step).
3. **Delete** the old routing layer at the coverage criterion (new checker covers core): gates, flags, prepares, sims, per-word tails. Residual-emitter deletion is owned here.
4. **Docs**: `HELP.md` (contract-system docs, gradual opt-in, escape hatches, tool boundary), `README.md` (pipeline shape).

## Tool boundary (stated, not deleted)

Automatically checkable: definitions whose proof is compositional from callee contracts (straight-line, cond, plain, loop-plain, quotation words once the eval-point rule lands). NOT automatically checkable: induction-principle variety (N-1, R.length, countdown, well-founded remainder, mutual recursion), arithmetic identities needing hand lemmas, `requires`-on-`?`, 3+-`eval` words, `where`+`eval` combos, IO/nondeterminism. These stay human-proved via `@by-proof`/`@by-induction`/`@by-axiom` — boundary of the tool, not deletion failure.

## Alternatives considered

- **Refactor generate.py box by box (withdrawn Phase 1):** rejected after review — shape routing fails the choose-redefinition test; implementation-independence is unreachable on that path. Retained only as regression evidence (W1–W4, macro-path probes) and optional cleanup with no independence claim.
- **Richer effects (annotation carries proof structure):** rejected — the structural predicates already exist; cost was gate deletion, and even that proved insufficient. The new checker needs no new annotation burden.
- **Big-bang rewrite:** rejected — old suite stays green alongside; migration is word-by-word with a parsed-equal gate at each step.
