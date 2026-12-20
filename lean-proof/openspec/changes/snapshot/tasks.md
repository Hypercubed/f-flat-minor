# Tasks: snapshot

## 1. Probe segment obligations

- [x] 1.1 Hand-write segment obligations and composition for `rot` with a snapshot after `bury`, one branch word with a snapshot inside an arm and one after the merge, and one recursive word with an invariant snapshot and a `decreases` measure. Confirm `Spec.seq` / `execQ_append` compose every shape, or name and prove the exact additional composition lemma needed. Record findings in design.md before emitter work. (Done 2026-12-20: `lean-proof/probes/snapshot-probe.lean`; verdict and findings in design.md "Probe findings". One additional lemma needed, `Spec.seqMid` for non-equational `ensures`, proved in the probe.)
- [x] 1.2 Confirm snapshot picture spellings against current effect notation: framed rest, preserved queue, exact-stack and exact-queue markers, queue picture after `|`. Decide `ensures` versus `where` aliasing per design D2 and record the decision. (Done 2026-12-20: spellings confirmed in design.md probe findings; `where` alias accepted via the emitter's existing normalization.)
- [x] 1.3 Confirm segment emission route: reuse `fbm_effect` statement machinery per segment where the shape allows, or a sibling segment declaration in `Fbm/EffectMacro.lean` where it does not. The final effect statement must remain unchanged either way. (Done 2026-12-20: reuse `fbm_effect` where the shape allows; raw `Spec` statement for non-equational-`ensures` segments and duplicate-output pictures, per probe findings.)

## 2. Parse snapshots and segment bodies

- [x] 2.1 Extract `@snapshot` comments with body positions before ordinary comment stripping, attributing each to its definition and source file. A snapshot outside a definition body is a clean problem (top-level snapshots belong to the `given-top-level` change).
- [x] 2.2 Parse the assertion grammar from design D2: optional name, stack picture, optional queue picture, optional `ensures`, optional `decreases`, optional `@ruleset` clauses (no `@unfolding` clause; see sealed-definitions design D8), optional single proof clause, in fixed clause order. Malformed clauses, duplicate snapshot names, witness/binder collisions, unbound names in the picture or `ensures`, and a new unprimed unbound name are clean problems naming the word, file, and line.
- [x] 2.3 Segment the parsed token tree at snapshot points, recognising straight-line, conditional-arm, executed-quotation, and recursive-call placements structurally. A snapshot inside a data-only quotation or an unmodelled nested quotation is a clean problem naming the placement.

## 3. Emit segment obligations and composition

- [x] 3.1 Emit one obligation per segment per effect case: first segment from effect inputs and `requires`, middle segments snapshot-to-snapshot, final segment to effect outputs and `ensures`, each in the effect's `Spec` family with witness binders for primed names and `ensures` facts carried as hypotheses for later segments.
- [x] 3.2 Compose segment results through `Spec.seq` / `execQ_append` (plus any lemma named in task 1.1) into the final `@effect` theorem with its statement unchanged. Segment theorem naming follows design D1.
- [x] 3.3 Default segment automation at plain-`@effect` strength: `fbm_verify` over direct-callee effect theorems with arithmetic/rewriting closers and snapshot facts available. A segment that default automation cannot close fails with the residual goal in snapshot terms.
- [x] 3.4 Per-segment proof ladder: `@by-proof`, `@by-induction`, `@by-axiom`, `@assume`, and `@by-shape` on a snapshot cover its segment with the same payload and justification rules as on `@effect`. With snapshots present, an `@effect` proof clause covers only the final segment (final-segment rule, decided 2026-12-19, design D5). Admitted segments taint the composed effect as assumed.
- [x] 3.5 `decreases` handling per design D5: recursive words only, snapshot before a recursive-call segment only, measure over snapshot-bound values, strict-decrease obligation generated for the induction skeleton. Any other placement or an unconsumable measure is a clean problem.

## 4. Reporting

- [x] 4.1 Per-segment TAP attribution in `check.py`: word, effect case where applicable, ending snapshot name or position, file and line. The composed final effect is reported as today.
- [x] 4.2 Proven/assumed counting per design D6: admitted segments charged once, final effect assumed when any segment is admitted, segment obligations not counted as separate proven words, detailed report listing segment outcomes.
- [x] 4.3 Pins in `lean-proof/pins/`: `rot` proved through a snapshot; deliberately wrong snapshot fails naming that segment; strong-form `ensures` fact used by the suffix; branch-arm snapshot using the branch fact; admitted segment taints the final effect; data-only-quotation snapshot is a clean problem; unbound snapshot name is a clean problem; `@effect` proof clause with snapshots present proves only the final segment (and an admitted final segment taints precisely). Wire the pins into the existing `pins` chomp task.

## 5. Pilots

- [ ] 5.1 Choose pilots from current `@by-proof` words per design D7 (at least one shape-plus-arithmetic word, at least one wrapper word, plus `rot` as the notation example) and record the choice with current proof-macro sizes.
- [ ] 5.2 Convert the pilots to snapshots, deleting or shrinking their proof macros, and record before/after proof-body sizes, segment counts, and which segments default automation closed. A pilot whose hand proof merely relocates is reported as a finding and addressed by stronger segment automation or better snapshot points before the change is called done.
- [ ] 5.3 Confirm pilot word bodies and effect statements are unchanged except for added snapshot comments and removed or shrunk proof material, with per-file gates green for every touched file.

## 6. Docs and regression

- [ ] 6.1 Document snapshots in HELP.md and EFFECT-GUIDE.md: syntax and clause order, weak versus strong form, witness naming, placement semantics, per-segment proof clauses and the final-segment rule for `@effect` clauses including the re-scoping hazard when adding a first snapshot to a word with an existing `@by-proof`, `decreases` restrictions, failure attribution, and guidance on assertion strength and when to prefer a snapshot over a helper word or stronger effect.
- [ ] 6.2 Full suite green (`chomp test:lean` including pins), parsed-equal TAP for words without snapshots, and gate timing compared before/after with any material regression explained.
- [ ] 6.3 Cross-check the `sealed-definitions` interaction if it has landed by implementation time: segment allowances inferred per segment and snapshot `@ruleset` clauses (no snapshot `@unfolding` clause in the initial introduction). If it has not landed, record that segment allowances transfer to that change.
