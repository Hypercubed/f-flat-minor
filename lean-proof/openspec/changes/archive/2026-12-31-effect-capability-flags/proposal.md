# Proposal: effect-capability-flags

## Why

Words are never redefined and `defs` is append-only: quotation construction (`cons`) appends new bodies, existing lookups never change. The effect theorem shape nevertheless conditioned most postconditions on `d' = defs` (no growth), with an implicit `grow`/`exactgrow` macro flag (sequence-slot change, #119) weakening only sequence-slot-output effects to extension. That split broke composition: an exact `compose`/`in` admission regressed proven downstream words (`length`/`emptyq?`/`sum`/`product`) whose effects claimed `d = defs`, because the prover cannot compose through an existential grow post while the caller claims equality — so `compose`/`in`/`last` stayed `@by-shape`.

A uniform extension postcondition for every effect was tried and rejected: it weakens every contract and breaks unflagged-word automation (core proven count dropped). Growth is a capability of specific words and should be declared explicitly, per effect, so unflagged effects keep defs equality unchanged and callers of growing words declare the capability themselves (cascade).

## What Changes

- **Capability flags on the `@effect` line.** Immediately after the `word:` prefix, an effect may declare `+CONS`, `+IO`, and/or `+QUEUE` capability flags, e.g. `/* @effect compose: +CONS [..F -- ..S] [..S -- ..T] == [..F -- ..T] */`. Unknown or duplicated flags are emitter problems. This change implements `+CONS`; `+IO` and `+QUEUE` are specified here and rejected by the emitter as not yet implemented (their postconditions are not the defs-extension mechanism: `+IO` needs an acts/input trace post, `+QUEUE` a queue-extension post).
- **`+CONS` semantics.** A `+CONS` effect's postcondition states defs extension (`∃ extra : Defs, d' = defs ++ extra`, existing lookups stable via `lookup_ext`) instead of defs equality. An unflagged effect keeps `d' = defs` exactly. The `cons` primitive declares `+CONS`; its statement already pins the exact appended body.
- **Cascade rule.** A caller of a `+CONS` word (or of the `cons` primitive, transitively through uneffected intermediates) SHALL declare `+CONS` on each of its effects. The emitter checks this over the definition token graph and reports violations as problems; no theorem is emitted for a violating effect.
- **Sequence-slot outputs require `+CONS`.** The implicit grow/exactgrow inference from sequence-slot output is replaced: a sequence/code-slot output without `+CONS` is an emitter error naming the missing flag; with `+CONS` the extension postcondition rides the statement as before.
- **Library annotation.** `cons` and its cascade in `ff/lib/seq/seq.ffp` are annotated `+CONS`. `compose`/`in`/`last` move from `@by-shape` to exact `@by-axiom` if downstream composition now closes; discharge where a proof closes, exact blockers otherwise. Word bodies do not change.
- **Guide and pins.** EFFECT-GUIDE documents the `+` flags, cascade rule, and defs semantics. Pins cover flag parsing, missing-flag and cascade violations rejected, and the exact `compose` statement shape.
- **Ledger.** Admissions ledger regenerated; counts before/after reported; proven count must not drop.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: explicit `+CONS` capability flag (with `+IO`/`+QUEUE` specified) replacing implicit grow inference; cascade rule; `compose`/`in`/`last` exact.

## Impact

Emitter effect parsing and statement-flag selection; `DefsExt`/`lookup_ext` and extension-composition automation in `Fbm/Prover.lean`; effect annotations in `ff/lib/seq/seq.ffp` and `ff/__tests__/primitives.test.ffp`; guide, pins, ledger. Unflagged theorem shapes are unchanged.
