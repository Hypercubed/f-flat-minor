# Proposal

## Why

`ilog` (`@by-induction N / 10`) is the last live user of the Python countdown induction skeleton's explicit dep list (`ilb` already emits through `fbm_effect ... @by-induction N >> 1` with no deps; no by-2 theorem is emitted today). Leave-one-out plus a full-suite probe (Nov 29, 2026) show that list does not need the call-graph walk at all: the skeleton decides which `branch` arm each case is, so each arm needs exactly its own arm lemma (`branch_effect_1` on the recursive true arm, `branch_effect_2` on the base false arm) plus the pre-built `ih_call`. Every transitive callee (`ge`/`not`/`zero_`, `choose`/`rot`/`bury`/`swapd`) is inert.

This change was originally scoped as a Prover hook that would make `ilog` prove dep-free. That route is parked with evidence, not silently dropped: four tactic variants were built and measured (`design.md`, "Why not the tactic route"), and each fails because `tryAutoCallee` requires a fully closing instantiation while a branch lemma must leave a body `Spec` goal; permitting partial application lets the lemma re-unify with its own deferred body goal. Fixing that is a `Fbm/Prover.lean` restructuring and an alternative to this change, not a prerequisite for it. The emission rule below delivers the same unblocker for `thin-generator` 1.3 with a three-line generator change.

## What Changes

- `generate.py` `_emit_induction_skeleton`: for the two division-countdown skeletons (`shr` / `X >> 1` and `tdiv` / `X / 10`) emit fixed arm dep lists — `[<word>Prog, branch_effect_1, ih_call, ih]` (recursive arm) and `[<word>Prog, branch_effect_2]` (base arm) — instead of filtering `deps + hbodies`.
- Leave the by-2 skeleton and the generic countdown fallback on `deps + hbodies` (no measured case exists for either).
- Acceptance: `chomp test:lean` 162/162 with unchanged TAP; `lake build` clean; the generated `ilog` arms name no callee lemma. No `Fbm/Prover.lean` change.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: division-countdown arm dep lists become syntactic (arm lemma only), and the decoupling requirement's "`ilog`'s dep chain SHALL remain untouched" clause is amended accordingly.

## Impact

- `lean-proof/generate.py` (`_emit_induction_skeleton`, two list constructions), regenerated `ilog` theorem text only.
- Unblocks: `thin-generator` 1.3's countdown consumer (arms stop reading `deps`).
- Not in scope: `Fbm/Prover.lean` (the parked dep-free tactic route), the by-2 skeleton (`__tail_loop`, parked), and the generic countdown fallback.
