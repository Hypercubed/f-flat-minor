# Tasks: tail-loop-induction

## 1. Induction machinery (acceptance: `__tail_loop` proves)

- [ ] 1.1 Probe-first: hand-write the recursive-arm induction proof for
  `__tail_loop`'s exact shape in `/tmp` probes (explicit by-2 motive
  over `ODD.toNat`, slot-scoped midpoints per eval boundary, `ih_call`
  with ground measure), confirming the doom-loop is beaten before any
  macro/prover change. Park with the precise missing lemma named if it
  is not.
- [ ] 1.2 Land the by-2 countdown arm in `Fbm/EffectMacro.lean`
  (`@by-induction countdown by 2 on ODD`), alongside the existing
  `R.length` / `N - 1` / `N >> 1` patterns, following the countdown
  family's explicit-motive + arm-filtered-dep discipline. No other
  pattern changes.
- [ ] 1.3 Lift the `@by-induction` quotation-slots refusal
  (`EffectMacro.lean:1130`) scoped to what the by-2 arm needs
  (`__tail_loop`'s recursive arm crosses `dip`-nested literal evals).
  Record any widening in `design.md` before generalizing.
- [ ] 1.4 Lift the `@by-induction` `ensures` refusal (`:1132`) scoped
  to the by-2 arm (accumulator updates ride as `ensures` on the queued
  state into the motive). Witnesses keep substituting into the stacks;
  no statement-shape change.
- [ ] 1.5 Annotate `__tail_loop` (`ff/lib/math/atan-core.ffp:69`) with
  its `ensures` + `@by-induction countdown by 2 on ODD` clause; TAP
  `ok`; `!`/`nck`/`ilb`/`ilog` unaffected. On success the "composer
  doom-loop" `@by-axiom` reason is gone.
- [ ] 1.6 Document the by-2 induction rule in `lean-proof/HELP.md`
  (motive shape, no-nonneg rule, arm dep lists, doom-loop boundary).

## 2. Regression

- [ ] 2.1 Full suite green (math + primitives + prelude), parsed-equal
  TAP except the new `__tail_loop` theorem. `__parts`,
  `_atan__core_scaled`, the wrapper chains, and atanh core explicitly
  out of scope (follow-ups).
