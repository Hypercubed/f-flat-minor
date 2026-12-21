# Tasks: sealed-definitions

## 1. Probe and inventory

- [x] 1.1 Inventory current leakage (done 2026-12-19, PR #79: opt-in `FBM_SEALING_AUDIT=1` over the full gate, baseline in `lean-proof/docs/sealing-audit-2026-12-19.md`; 153 proven theorems, 69 leaking / 84 clean, only `pi.ffp` and `primitives.test.ffp` fully clean, 63 distinct simp lemmas consumed): instrument or statically analyse a full gate run to list, per theorem, sealed-candidate definitions unfolded through `whnf` and non-default ambient lemmas consumed by simplification. Report counts per file; this is the audit-mode baseline and the input to the default ruleset contents.
- [x] 1.2 Probe the enforcement mechanism on one pilot file: allowance encoding on `fbm_effect`, `fbm_verify` candidate restriction, permitted-unfolding check in the `whnf` path, and `simp only` over a named set in place of `simp_all`. Decide whether sealed definitions also carry `irreducible` in generated code, with the owning proof reopening its own definition. Record the decision and measured gate-time effect in design.md before building further. (done 2026-12-20, `lean-sealed-probe`: allowance encoding, candidate restriction, permitted-unfolding check, and `simp only` ruleset piloted in `lean-proof/probes/sealed-probe.lean`; `irreducible` decided against with evidence; mid-chain composition spike default-on and gate-identical, traversals 159→129, task 3.1 not ticked — see design.md probe section)
- [x] 1.3 Probe the `@by-proof` audit forms against current ff/lib proof bodies and proof macros (done as part of PR #79: static scan with comments/strings masked found 6 forms, all `unfold nexpM`/`nexpK` in exp proof macros; proof-term inspection limits stated in the audit report): enumerate the direct unfolding forms to catch, confirm each is detectable by text scan without false positives on comments and strings, and name any form that cannot be caught so the docs can state the limit.
- [ ] 1.4 Inventory sidecar definitions across ff/lib (model leakage measured as confined to `ncosh`/`nsinh` referencing `nexpM`/`nexpK`): which are model functions to seal, which are helper lemmas that form their public interface, and which names currently need `FbmEff.stoplist` entries. Name every special case in design.md; no new silent stoplist entries.

## 2. Emitter: ruleset clauses and allowances

No `@unfolding` clause is parsed or accepted in the initial introduction (design D8, decided 2026-12-19); tasks for it are deferred until the D8 trigger evidence exists.

- [ ] 2.1 Parse `@ruleset NAME` clauses on `@effect`, in the clause position and multiplicity rules from design D2. Malformed placement and unresolvable ruleset names are clean problems naming the effect and line.
- [ ] 2.2 Compute the inferred allowance per theorem from design D2: own `Prog`, reachable same-file private helpers with the recursive-call exception, direct callees' effect theorems, default ruleset. File ownership comes from the existing boundary marks; public/private status from the `_` prefix rule.
- [ ] 2.3 Emit the allowance as `fbm_effect` metadata in the encoding chosen by task 1.2, so the prover and the audit consume exactly what the emitter computed. Generated theorem statements are unchanged.
- [ ] 2.4 Declare named rulesets beside their lemmas in the form chosen by the probe, with enumerable contents, single owning file, and unknown-name references reported as clean problems. Build the default ruleset from the task 1.1 measurements (63 distinct simp lemmas consumed).

## 3. Prover enforcement and audit

- [ ] 3.1 Implement mid-chain callee composition in `fbm_verify` (design D3, the enforcement prerequisite from the audit): a direct public callee appearing inline in an append chain is composed through its effect theorem at its chain position instead of peeled token-by-token, including eval-free shuffles, which stay sealed with no transparent-vocabulary exemption. Validate against the audit baseline: sealed `Prog` traversals (158 across 33 definitions) should collapse toward zero in audit mode without verdict changes.
- [ ] 3.2 Restrict `fbm_verify` to the allowance: candidate callee lemmas from the allowance set, `Prog` unfolding refused for sealed definitions, simplification via `simp only` over allowance rulesets plus segment equation lemmas. Arithmetic closers unchanged.
- [ ] 3.3 Record per-theorem dependencies actually used (definitions unfolded, callee theorems applied, rulesets consumed) and surface them to `check.py` through the existing Lean JSON message channel or the mechanism the probe validates.
- [ ] 3.4 Promote the `@by-proof` audit from task 1.3 to enforcement, including proof-macro bodies, reporting sealed unfolding as a clean problem naming the definition.
- [ ] 3.5 Implement bounded trial diagnostics from design D5: single-admission trials over goal/segment candidates under a step budget, diagnostic-only reporting that names the preferred fix, and a residual-goal report when no single admission closes the proof.

## 4. Checker modes and debt report

- [x] 4.1 Add audit mode to `check.py` (done 2026-12-19, PR #79: opt-in `FBM_SEALING_AUDIT=1`, per-file/per-theorem violation reporting, verdicts identical on and off): today's proving behaviour, with per-file reporting of would-be violations, without failing the file.
- [ ] 4.2 Add per-file enforcement selection and the contract-debt report: measured audit-violation count per file in gate output, per-theorem detail in the full report. A debt increase is visible, never silent.
- [ ] 4.3 Pins in `lean-proof/pins/`: undeclared public-callee unfolding fails naming the definition; a callee body change preserving its `@effect` leaves a sealed caller proof passing untouched; a caller composing an eval-free shuffle through its effect mid-chain passes sealed; a trial diagnostic names the missing contract fact; an unknown `@ruleset` reference is a clean problem. Wire the pins into the existing `pins` chomp task.

## 5. Migration

- [x] 5.1 Run audit mode over the full gate and publish the per-file baseline (done 2026-12-19, PR #79: `core.ff` 25/52 leaking, `atan-shared.ffp` 10/12, `exp.ffp` 9/14; clean files `pi.ffp` and `primitives.test.ffp` are the enforcement pilots).
- [ ] 5.2 Enforce the two already-clean files (`pi.ffp`, `primitives.test.ffp`) first; they need no exceptions and prove the enforcement path end to end.
- [ ] 5.3 After mid-chain composition (task 3.1) lands, re-run the audit and migrate remaining files to enforcement as their audit empties, applying the fix preference order (stronger `@effect`, snapshot, helper lemma) where composition is not sufficient. One file per step with the per-file gate green at each step, until enforcement is the default for every file and audit mode remains only as a diagnostic. No effect statement is weakened; any effect strengthened during migration is listed with its before/after text. Files that still leak stay in audit mode; there is no declared-exception shortcut (design D8).
- [ ] 5.4 Confirm the final debt report: measured violations are zero under enforcement, or any file still in audit mode is named with its remaining violations as the starting debt for future effect/prover work and as evidence for or against the deferred `@unfolding` decision (design D8).

## 6. Docs and regression

- [ ] 6.1 Document sealing in HELP.md and EFFECT-GUIDE.md: what is sealed where (eval-free shuffles included), what may unfold normally, `@ruleset` syntax, the fix preference order, trial diagnostics, audit/enforcement modes, the measured debt report, the deferred status of `@unfolding`, and the stated limit that sealing is proof policy, not a kernel guarantee.
- [ ] 6.2 Full suite green (`chomp test:lean` including pins) with enforcement as the default, parsed-equal TAP except for debt-report lines, and gate timing compared against the task 1.1 baseline with any regression explained.
- [ ] 6.3 Cross-check interaction points: sidecar model sealing (`lean-sidecar-files` has landed) and, if `snapshot` has landed by implementation time, segment allowances and snapshot `@ruleset` clauses; otherwise record that segment allowances transfer to that change.
