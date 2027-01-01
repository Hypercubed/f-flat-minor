# Proposal: rhs-hypotheses (Option C1)

## Why

The RHS of an `@effect` cannot name the objects its own theorem binds. Slot notation generates body hypotheses (`hbody`, `hbodyB`, …) and sequence/constructed-quotation outputs existentialize an allocated code and body contract in the postcondition, but an effect author cannot reference those hypotheses or that output body in `requires`/`ensures`, cannot strengthen a body contract, and cannot state a relation between input and output quotation bodies beyond the slot shape. `in` is the standing example: its exact `+CONS` statement elaborates, but the construction discharge cannot be handed the connecting fact about the existential output body. Option C1 (Dec 31 spec) extends `requires`/`ensures` with named hypotheses and nameable bound objects — ensures-side first, requires-side gated — without a new clause keyword and without redesigning `Spec`.

## What Changes

- **Named hypotheses.** `requires hname : <Lean prop>` binds `hname` in the proof context for `@by-proof` bodies (`ensures` names the bound objects themselves; a hypothesis is a proof, not a proposition). Unnamed `requires` keeps today's `hw` behavior; several `requires` clauses may appear, unnamed conditions conjoining as today. A named hypothesis is a caller obligation: composing through the callee either discharges it from context or fails naming the undischarged hypothesis — never a silent assumption.
- **Nameable bound objects.** `requires`/`ensures` Lean text may reference what the theorem already binds: input slot body hypotheses (`hbody`, `hbodyB`, … as generated), slot codes/bodies and their `hlookup` facts, `defs`, named rests, and — for sequence/constructed-quotation outputs — the allocated code and body under the stable names `out_code`/`out_body` (numbered `out_code1`/`out_body1`, … for later outputs), with author `ensures` elaborated inside the output-body existential so the relation is statable. Referencing an unbound or reserved bound-object name is a clean emitter problem, never silent universal quantification.
- **Vacuity guards.** Ensures-side naming is preferred (it can only strengthen). A requires-side named hypothesis on a public word is gated by a satisfiability witness: the pins gate lists every public named hypothesis beside the ledger headline and fails when one has no discharging witness caller. A named hypothesis mentioning only outputs or internal construction (hypothesis laundering, the `maybe_prime?` draw shape) is rejected for public words; named hypotheses on `+IO` effects are rejected while the IO trace is unmodeled. Private words may carry requires-side hypotheses as documentation under the existing force-unfold policy.
- **Allowance inference** includes helper lemmas named in `requires`/`ensures` text, so a sealed proof is not refused for citing the lemma its own contract names.
- **Real-word target.** `in` gets a `@by-proof` attempt naming its input/output body contracts: success discharges it (proven-modulo through admitted `stack` at best), failure sharpens the admission blocker to a named missing lemma. `last`, then `map`/`filter`/`reverse`/`tail`/`first`, are re-checked for cascade discharge; what closes, closes. `maybe_prime?` is unchanged — the negative example.
- **Pins.** Five permanent pins: (a) ensures-side naming on a sequence word proves and composes downstream; (b) requires-side hypothesis with a satisfiability-witness caller discharges, and an undischarged caller fails naming the hypothesis; (c) a vacuous public requires hypothesis without a witness is rejected by the gate; (d) the laundering form is rejected; (e) a draw hypothesis under `+IO` is rejected.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: named RHS hypotheses, nameable bound objects (`hbody*`, `out_code`/`out_body`, `defs`), vacuity/laundering/+IO guards, witness-gated public requires hypotheses, allowance inference over contract-named lemmas.

## Impact

Emitter clause parsing/validation/emission; generated binder names for sequence outputs (`Qseq0`/`seqBody0` become the stable `out_code`/`out_body` — alpha-renaming only, statements otherwise identical); pins and gate-count expectations if `in`/`last`/cascade words discharge; admissions ledger regenerated for any discharged or reworded admissions; EFFECT-GUIDE section. Word bodies do not change. Proven count must not drop. If exposing stable body-contract names requires redesigning `Spec`'s statement form, that is the stopping point: report, do not redesign.
