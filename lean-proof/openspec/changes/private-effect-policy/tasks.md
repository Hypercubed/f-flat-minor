# Tasks: private-effect-policy

## 1. Taint report

- [ ] 1.1 Produce a `#print axioms` report per public word: clean vs modulo-admissions, with the admission set named for each tainted word. Record the baseline in the implementation PR body; clause counts are not accepted as evidence of proven-ness.

## 2. Sqrt discharge

- [ ] 2.1 Discharge `__base`/`__next` in `ff/lib/math/sqrt.ffp` by strong induction on n/4, porting the `lean-proof/outputs/Isqrt.lean` reference. Both `@assume` spellings disappear by proof, and `isqrt`/`isqrtrem`/`nsqrt` become genuinely proven or their remaining blocker is named exactly.

## 3. Force-unfold rule

- [ ] 3.1 Change emitter allowance inference so an admitted (`@by-axiom`/`@by-shape`) private word's theorem is never included in any caller's allowance. Callers unfold the private body or fail. Pin the rule: a public word composing through an admitted private helper no longer proves by that route, and the same word proving by unfolding still passes.
- [ ] 3.2 Disposition every surfaced dependence in preference order: (a) discharge the private word, (b) downgrade the public word to `@by-axiom` naming the private blocker, (c) restructure (inline, move same-file, change algorithm). List each case and its disposition in the implementation PR body. A downgrade adds a newly explicit public admission as its own ledger entry while the private admission remains documented; an increased ledger count from such downgrades is accepted and distinguished from existing private dependencies.

## 4. `@assume` elimination and guide policy

- [ ] 4.1 Remove `@assume` from emitter acceptance, rejected with a clear error naming `@by-axiom` as the only full-statement admission spelling. `@by-shape` acceptance is unchanged. Pin the rejection.
- [ ] 4.2 Add the EFFECT-GUIDE policy section: every definition states an `@effect`, always written and elaborated; proving a private word's effect is optional and downstream-driven, discharged only when shown to help a downstream public definition; `@by-axiom` is the only full-statement admission spelling, `@by-shape` is preserved as a distinct shape-only admission (constraints dropped, quotations opaque), and `@assume` is eliminated; public words must not silently rest on private admissions. Remove `@assume` references from the guide.
- [ ] 4.3 Regen the admissions ledger; remove an unused private admission only where ablation (removing the clause changes no public verdict) shows no consumer AND the helper's `@effect` and its successful check are both preserved without the admission. Otherwise retain the admission as documentation, consistent with the private-effect policy.
- [ ] 4.4 Rerun the taint report: no public word's proof term depends on a private admission. Report admissions count before/after, gate result, and pins result in the implementation PR body.

## 5. Ledger accounting

- [x] 5.1 Headline ledger count and cap cover public admissions only; private-word entries remain documentation with justification/category machine-checked but excluded from headline count, cap, and gate summary debt number; private count reported separately, uncapped.
- [x] 5.2 Add proven-modulo entries: public words whose proof composes through still-admitted callees (public or private) are listed with their admission set, derived from proof-term axiom dependence (`#print axioms` closure), not hand-maintained; public headline reports public admitted, public proven-modulo, public proven-clean.
- [x] 5.3 Pins updated: private admission without entry still fails documentation discipline; stale/drift and category machine checks unchanged; cap applies to public count; private count uncapped. EFFECT-GUIDE/HELP state ledger semantics and the three-number headline.
