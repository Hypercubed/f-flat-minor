# Tasks: sealed-definitions

## 1. Probe and inventory

- [ ] 1.1 Inventory current leakage: instrument or statically analyse a full gate run to list, per theorem, sealed-candidate definitions unfolded through `whnf` and non-default ambient lemmas consumed by simplification. Report counts per file; this is the audit-mode baseline and the input to the default ruleset contents.
- [ ] 1.2 Probe the enforcement mechanism on one pilot file: allowance encoding on `fbm_effect`, `fbm_verify` candidate restriction, permitted-unfolding check in the `whnf` path, and `simp only` over a named set in place of `simp_all`. Decide whether sealed definitions also carry `irreducible` in generated code, with the owning proof reopening its own definition. Record the decision and measured gate-time effect in design.md before building further.
- [ ] 1.3 Probe the `@by-proof` audit forms against current ff/lib proof bodies and proof macros: enumerate the direct unfolding forms to catch, confirm each is detectable by text scan without false positives on comments and strings, and name any form that cannot be caught so the docs can state the limit.
- [ ] 1.4 Inventory `@lean` block definitions across ff/lib: which are model functions to seal, which are helper lemmas that form their public interface, and which names currently need `FbmEff.stoplist` entries. Name every special case in design.md; no new silent stoplist entries.

## 2. Emitter: clauses and allowances

- [ ] 2.1 Parse `@unfolding NAME ... "justification"` and `@ruleset NAME` clauses on `@effect`, in the clause position and multiplicity rules from design D2. Malformed placement, unresolvable names, redundant declarations already covered by inference, and a missing justification for a public-boundary exception are clean problems naming the effect and line.
- [ ] 2.2 Compute the inferred allowance per theorem from design D2: own `Prog`, reachable same-file private helpers with the recursive-call exception, direct callees' effect theorems, default ruleset. File ownership comes from the existing boundary marks; public/private status from the `_` prefix rule.
- [ ] 2.3 Emit the allowance as `fbm_effect` metadata in the encoding chosen by task 1.2, so the prover and the audit consume exactly what the emitter computed. Generated theorem statements are unchanged.
- [ ] 2.4 Declare named rulesets beside their lemmas in the form chosen by the probe, with enumerable contents, single owning file, and unknown-name references reported as clean problems. Build the default ruleset from the task 1.1 measurements.

## 3. Prover enforcement and audit

- [ ] 3.1 Restrict `fbm_verify` to the allowance: candidate callee lemmas from the allowance set, `Prog` unfolding refused for sealed definitions, simplification via `simp only` over allowance rulesets plus segment equation lemmas. Arithmetic closers unchanged.
- [ ] 3.2 Record per-theorem dependencies actually used (definitions unfolded, callee theorems applied, rulesets consumed) and surface them to `check.py` through the existing Lean JSON message channel or the mechanism the probe validates.
- [ ] 3.3 Implement the `@by-proof` audit from task 1.3, including proof-macro bodies, reporting undeclared sealed unfolding as a clean problem naming the definition and the missing declaration.
- [ ] 3.4 Implement bounded trial diagnostics from design D5: single-admission trials over goal/segment candidates under a step budget, diagnostic-only reporting that names the preferred fix, and a residual-goal report when no single admission closes the proof.

## 4. Checker modes and debt report

- [ ] 4.1 Add audit mode to `check.py`: today's proving behaviour, with per-file reporting of would-be violations and the declarations that would cover them, without failing the file.
- [ ] 4.2 Add per-file enforcement selection and the contract-debt report: public-boundary `@unfolding` count per file in gate output, names and justifications in the detailed report. A debt increase is visible, never silent.
- [ ] 4.3 Pins in `lean-proof/pins/`: undeclared public-callee unfolding fails naming the definition; declared `@unfolding` passes and appears in the debt report; a callee body change preserving its `@effect` leaves a sealed caller proof passing untouched; a trial diagnostic names the missing contract fact; a stale `@unfolding` declaration is a clean problem. Wire the pins into the existing `pins` chomp task.

## 5. Migration

- [ ] 5.1 Run audit mode over the full gate and publish the per-file baseline in the change notes: violation counts, the effects whose strengthening would remove the most exceptions, and the pilot file choice with reasoning.
- [ ] 5.2 Migrate the pilot file to enforcement, applying the fix preference order (stronger `@effect`, snapshot, helper lemma, declared `@unfolding`). No effect statement is weakened; any effect strengthened during migration is listed with its before/after text.
- [ ] 5.3 Migrate remaining files to enforcement in audit-count order, one file per step with the per-file gate green at each step, until enforcement is the default for every file and audit mode remains only as a diagnostic.
- [ ] 5.4 Confirm the final debt report: every remaining public-boundary `@unfolding` exception carries a justification naming the missing contract fact, and the total count is recorded as the starting debt for future effect work.

## 6. Docs and regression

- [ ] 6.1 Document sealing in HELP.md and EFFECT-GUIDE.md: what is sealed where, what may unfold normally, `@unfolding` / `@ruleset` syntax and justification rule, the fix preference order, trial diagnostics, audit/enforcement modes, the debt report, and the stated limit that sealing is proof policy, not a kernel guarantee.
- [ ] 6.2 Full suite green (`chomp test:lean` including pins) with enforcement as the default, parsed-equal TAP except for debt-report lines, and gate timing compared against the task 1.1 baseline with any regression explained.
- [ ] 6.3 Cross-check interaction points if the `snapshot` or `lean-sidecar-files` changes have landed by implementation time: segment allowances and snapshot `@unfolding` clauses, sidecar model sealing. If neither has landed, record that the interaction tasks transfer to those changes.
