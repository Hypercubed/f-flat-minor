# Proposal: primitives-prelude

## Why

Primitive `@effect` declarations live in `ff/__tests__/primitives.test.ffp`, mixed with TAP subtests. They are proven there against the Lean interpreter semantics, but no other file's check loads them: library proofs compose through hardcoded primitive `Spec` lemmas and hardcoded emitter lists (`IO_PRIMS`, the `cons` cascade seed), and the primitive contracts — including their capability flags — have no single legible source. Moving them to one effect-only file loaded as an implicit prelude makes the trusted base explicit, gives the cascade checker a source of truth, and keeps the validation: when the primitives file itself is the check target its effects are proven, exactly the target-vs-include mechanism every other file already uses. Assuming them in their own run would short-circuit that proof, so the gate checks the primitives file directly in prove mode.

## What Changes

- **`ff/lib/primitives.ff`** (new): every primitive `@effect` declaration moved out of `ff/__tests__/primitives.test.ffp`, which keeps only its TAP subtests. Location follows lib conventions (sibling of `ff/lib/prelude.ffp`, inside the sidecar scope); it is not added to `prelude.ffp` imports — the emitter loads it implicitly, no lib file includes it explicitly.
- **Implicit prelude, target proves.** The emitter prepends `primitives.ff` as a marked segment to every check whose target is not the primitives file itself (and which does not already contain it); its effects are emitted as assumed axioms — the trusted base — before the declarations marker, counted separately as `primitives`, never in proven or assumed totals. When `primitives.ff` is the check target, no prelude is prepended and its effects are proven against interpreter semantics as today.
- **Capability flags on primitives.** `cons` declares `+CONS`; `putc`/`getc`/`putn`/`.`/`clock`/`rand`/`exit` declare `+IO` (RHS placement). `+IO` parsing and cascade are implemented: a caller of a `+IO` word or IO primitive, transitively through uneffected intermediates, declares `+IO` on each effect or the emitter reports a cascade violation. Statement kinds are unchanged (the macro `io`/`exit`/`exact` flags still select by primitive name); a proved defined word using an IO primitive is still refused, since the trace is not modeled — `+IO` words in the library remain admitted with that blocker named. `+QUEUE` stays specified-not-implemented; `q<`/`q>` carry no effect (the effect grammar has no queue picture), so no primitive requires it.
- **Cascade source of truth.** The cascade checker reads flagged words from the loaded effects (primitives prelude included) instead of hardcoded `cons`/IO seed lists.
- **Trusted-base accounting.** Primitive assumptions are not admissions: they never enter `admissions.json`, the public cap, or proven-modulo closure. Pins report the trusted-base size derived from `primitives.ff` beside the ledger headline.
- **Gate.** `test:lean` runs `ff/lib/primitives.ff` first in prove mode, replacing `primitives.test.ffp` (no longer annotated); sealing config and gate-count expectations move with it. Library `+IO` cascade annotations land in `print.ffp` and the `primes.ffp` rand chain; ledger effect text regenerated. Word bodies do not change.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: primitives prelude (implicit assumed load, target proves), `+IO` flag parsing/cascade, trusted-base accounting separate from admissions.

## Impact

Emitter prelude loading and capability cascade; `check.py` count line; primitive effect declarations move test file → `ff/lib/primitives.ff`; `+IO` annotations in print/primes; guide, pins, chomp gate, sealing config, ledger effect text. Proven count must not drop and must not inflate from assumed primitives.
