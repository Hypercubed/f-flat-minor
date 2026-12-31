# Tasks: effect-capability-flags

## 1. Baseline and theorem shape

- [x] 1.1 Inspect the uniform defs-extension salvage; keep `DefsExt`/`lookup_ext`, defs-semantics guide material, and the OpenSpec draft adapted to `+` flags; revert uniform-conversion automation that breaks unflagged words. Baseline green first (gate components, pins), proven count 207 effects / 153 proven.
- [x] 1.2 Emitter parses `+CONS` (and specifies `+IO`/`+QUEUE`, rejected as not yet implemented); flagged effects state the extension postcondition, unflagged equality unchanged.
- [x] 1.3 Replace implicit grow/exactgrow inference: sequence-slot outputs require `+CONS` (emitter error if missing). Cascade check over the token graph; violations reported as problems.

## 2. Library annotation and composition

- [x] 2.1 Annotate `cons` and its caller cascade `+CONS`; word bodies unchanged.
- [x] 2.2 `compose`/`in`/`last` exact `@by-axiom` if composition closes; discharge what closes, exact blockers otherwise. Proven count must not drop.

## 3. Guide, pins, ledger

- [x] 3.1 EFFECT-GUIDE `+` flags section (syntax, cascade, defs semantics, `+IO`/`+QUEUE` specified).
- [x] 3.2 Pins: flag parsing, missing-flag/cascade violation rejected, `compose` exact statement shape.
- [x] 3.3 Ledger regen, counts before/after; `lake build Fbm` before gate; gate green, pins OK; sync spec and archive change.

## Outcome (implementation PR)

`+CONS` implemented end to end: emitter parsing/cascade/sequence-output requirement, extension-composition automation gated on extension posts (`DefsExt`/`lookup_ext`, `Spec.seqExt`/`seqExtEns`, contract transport, ext head peeling), guide section, capability-flag pins (flagged caller proves; missing-flag/cascade/`+IO`/`+QUEUE`/unknown/duplicate rejected), ledger regenerated. `+IO`/`+QUEUE` specified only, rejected as not yet implemented (neither is the defs-extension mechanism).

Library: 20 `+CONS` words (`cons` plus 19 in `ff/lib/seq/seq.ffp`); word bodies unchanged. `unit`, `pair`, and `compose` discharged by hand proofs (the ensures `d'` now scopes onto the post lambda's final defs in `EffectMacro`, and bound ensures/with idents no longer collect as theorem binders — previously the ensures clause constrained an auto-bound separate `Defs`). `in` and `last` exact `@by-axiom` (blocker: `in` construction / `in` callee). `sum`/`product`/`foldl!` composition closes conditional on their admitted callees. `length`/`emptyq?` exact `@by-axiom` with the empty-quotation premise: their previous conditional status rested on the vacuous `@by-shape` `last` statement, and the `compose`/`in` contracts do not apply to the depth/clr body (framed contract false for arbitrary frame/rest); discharge needs stack-capture unfolding with induction.

Counts: seq proven 7 → 10, assumed 73 → 70; ledger 67 → 66 entries (public 34 → 33, private 33; `@by-shape` 6 → 3, `@by-axiom` 61 → 63; `unit`/`pair`/`compose` entries leave as discharges, `length`/`emptyq?` enter as exact admissions distinguished from the `@by-shape` migration). Gate files otherwise match checked-in count expectations; in this VM `core` sealing debt, `num`, `exp`, and `log` fail identically on the unmodified baseline (heartbeat/environment), verified by swapping baseline emitter/macro/prover back in.

Spec delta synced into `openspec/specs/lean-effect-prover/spec.md`; change archived with `in`/`length` discharge as the named follow-up.
