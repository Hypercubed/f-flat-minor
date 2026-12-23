# Proposal: short-circuit-contracts

## Why

`or_else`/`and_also` short-circuit: the second quotation never runs when the first quotation's flag decides the result. Their effects do not say so. Both value-form slots get unconditional body hypotheses from the emitter (`Effect._generic_body_hyp`: `hbodyC : ∀ (R0 qq0 : Stack), Spec C_body ...`), and the effects additionally require both flags in {0,1}. That contract is stronger than the definition in two ways: a caller must prove the second body total and pure on the input even when it will never run, and a non-short-circuit rewrite that evaluates both quotations and combines the flags satisfies the same statement while doing extraneous — possibly crashing — work. The primes regression fixed in PR #94 is the concrete instance: a rewrite eliminating `or_else` broke `prime?` on ordinary inputs, and no effect could have caught the short-circuit loss because no effect stated it.

A timeboxed probe (2026-12-22, `lean-proof/probes/short-circuit-probe.lean`, findings in this change's `design.md`) tested three encodings. Verdict: **expressible today, with no new syntax, via split decided-arm effects** — the existing multi-`@effect` machinery `branch` already uses. The decided arm leaves the second quotation untyped, so no body hypothesis for it is generated at all; the undecided arm carries the second body contract as today. All four arms prove sealed in the probe, a caller whose second quotation crashes (division by zero) composes sealed through the decided arm, and concrete execution distinguishes the definitions: `or_else` with a crashing second body returns `1`, the evaluate-both rewrite (`bi` + `or`) errors. A single-theorem conditional body hypothesis (`hbodyC : B = 0 → ∀ R0 qq0, Spec C_body ...`) is logically the cleanest statement but the current prover cannot finish it: it reaches the final `Spec C_body` goal with `B = 0` in context and does not instantiate the conditional hypothesis. Trace/acts and fuel-bound encodings were considered and rejected in the design.

The split form also dissolves the last core sealing blocker. `or_else`/`and_also` are core's entire remaining debt (4 of total 45): the free-flag `branch` case-split. With decided arms the flag is decided by `requires`, `branchOk` admits the matching arm, and all four arms seal in the probe — provided each arm's allowance lists only its matching `branch_effect_1/2`. With both branch arms in the allowance the sealed proof fails (wrong arm committed, `B = 0` side goal against `B ≠ 0`), and ambiently the split arms interact: `or_else` split arms in the environment break `and_also`'s ambient proof, though each word's split arms prove ambiently alone through the real emitter. Implementation therefore needs prover arm-selection by `requires` discharge, not just effect text.

## What Changes

- **Split `or_else`/`and_also` effects into decided arms** in `ff/lib/core/core.ff`, `branch`-style, no new syntax:
  - `or_else: A [A -- B] Q == 1 requires B != 0` and `or_else: A [A -- B] [A -- C] == C requires B == 0`
  - `and_also: A [A -- B] Q == 0 requires B == 0` and `and_also: A [A -- B] [A -- C] == C requires B != 0`
  The decided arm's second quotation is untyped (`Q`), so no `hbodyC` is emitted: a crashing, diverging, or IO second body is admissible exactly when it never runs. The current single theorems' `if`-post and both-flags `requires` go away; callers with an undecided flag case-split, as `branch` callers already do. There are no proven library callers today (two `or_else` call sites in primes, both `@by-axiom`; `and_also` has none), so migration cost is near zero now and grows later.
- **Prover arm selection by `requires` discharge.** When several effect theorems for one definition are auto-candidates (the two `branch` arms, the two `or_else` arms), the prover SHALL prefer/commit only an arm whose `requires` is dischargeable from context, instead of committing the first shape match and stranding side goals. This is the measured blocker both sealed (both branch arms in allowance) and ambient (`or_else` arms breaking `and_also`).
- **`choose`/`branch` declared before `or_else`/`and_also`** in `core.ff` so the branch effects enter the inferred allowances (declared-before rule), once arm selection makes that reorder ambiently safe — the quotation probe measured the reorder unsafe for the single-theorem form, and this change must re-verify ambient verdicts across core.
- **Core graduates to sealed enforcement if the audit empties** (expected debt 4 → 0, total 45 → 41); baselines re-measured, not assumed.
- **Docs**: EFFECT-GUIDE/HELP free-flag blocker text replaced; the short-circuit contract form documented as the way to state conditional evaluation.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: short-circuit combinators state conditional evaluation via decided-arm effects whose decided arm imposes no contract on the unevaluated quotation; the prover selects among sibling effect arms by `requires` discharge.

## Impact

- `ff/lib/core/core.ff` (split effects; move `choose`/`branch` above `or_else`/`and_also`; no definition text changes).
- `lean-proof/Fbm/Prover.lean` (auto-callee arm selection: discharge `requires` before committing a sibling arm).
- `lean-proof/pins/` (pin: decided-arm caller with crashing second quotation proves; evaluate-both rewrite does not prove the decided arm; ambient interaction regression).
- `lean-proof/sealing.toml` (core baseline/mode from re-measured audit).
- `lean-proof/HELP.md`, `lean-proof/EFFECT-GUIDE.md`.
- Out of scope: conditional body hypotheses as general syntax (prover cannot instantiate them today; revisit if a combinator needs a single-theorem conditional contract), trace/fuel encodings, primes axiom discharge.
