# Tasks: quotation-body-contracts

Probe status (2026-12-22): the bound-rest form is probed sealed for `slip`/`dip`/`dipd`/`run`/`sip`/`sipd`/`bi`/`bi2`/`branch` in `lean-proof/probes/quotation-probe.lean`, the old form is proved unsatisfiable there, and a temporary patched emitter plus induction guard was measured per-file and reverted (design.md). Implementation landed 2026-12-22 on the same branch/PR (#90): bound-rest translation, induction guard, core reorder, pin, docs, baselines re-measured (design.md implementation record).

## 1. Emitter: bound-rest stack-form hypothesis

- [x] 1.1 Change `Effect._generic_stack_hyp` in `lean-proof/emitter.py` to bind the slot's named rests and quantify only over the queue: `hbody : ∀ (qq0 : Stack), Spec B_body (st = <in-vals> :: slot.in_rest ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (s' = slot.out_rest ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)`. Correct the docstring (the body produces the named output stack, not an arbitrary stack). No effect syntax changes; value-form, fun, and list slots are untouched.
- [x] 1.2 Confirm emitted statements for `slip`/`dip`/`sip`/`branch` (both arms, second arm binding `T`) match the probe's `*_bound_effect` statements, and that no other emitted statement changes (diff generated output for core before/after; only stack-form `hbody` lines move).

## 2. Prover: induction guard for branch auto-callees

- [x] 2.1 In `FbmVerify.tryAutoCallee` (`lean-proof/Fbm/Prover.lean`), skip `branch_effect_1`/`branch_effect_2` auto-candidates while `ih` or `ih_call` is in the local context, with a comment recording why (bound-rest branch effects are applyable for the first time; committing them inside induction skeletons strands the recursive literal body and times out `!`/`__horner`/`__square_loop2`, measured in the probe). Explicit deps and hand proofs are unaffected.
- [x] 2.2 Verify `num.ffp` (`!`) and `exp.ffp` (`__horner`, `__square_loop2`, downstream `__exp_sq`/`nexp`) pass with the guard and the emitter change together, at or below their recorded debt baselines.

## 3. Core declaration order

- [x] 3.1 Move the logical-operator definitions (`and`/`or`/`nand`/`nor`) above `between?` in `ff/lib/core/core.ff` with no definition-text changes, so `and_effect` enters `between?`'s inferred allowance and `between?` seals. Do not reorder `choose`/`branch` above `or_else`/`and_also` (measured ambient breakage at the free flag; design.md).

## 4. Pins and docs

- [x] 4.1 Add a pin under `lean-proof/pins/` covering: a stack-form slot emits the bound-rest `hbody` shape; a frame-preserving caller seals through `sip`/`slip` and a concrete-quotation caller seals through `dip`; an induction word with a `branch` body still proves. Wire it into the `pins` chomp task deps like the sealed pins.
- [x] 4.2 Update `lean-proof/HELP.md` and `lean-proof/EFFECT-GUIDE.md`: state the stack-form translation exactly (bound rests, queue quantified, and why), replace the `sip`/`bi` known-blocker text with the remaining free-flag `branch` blocker for `or_else`/`and_also`, and note the induction guard where candidate behaviour is documented.

## 5. Validation and baselines

- [x] 5.1 `lake build Fbm` green, probe file compiles, pins OK, full gate Files=21 Tests=1613 PASS with verdicts unchanged except any explicitly recorded candidate-commit regression and its guard or audit-mode reason.
- [x] 5.2 Re-measure the full-gate sealing audit and lower `lean-proof/sealing.toml` baselines to the measured numbers only (probe estimates — core 29, num 3, exp 43, atan-shared 14 — are not baselines). Record per-file deltas and any file whose debt rose, with the reason, in design.md. No file changes mode unless its audit is empty and its sealed run passes.
