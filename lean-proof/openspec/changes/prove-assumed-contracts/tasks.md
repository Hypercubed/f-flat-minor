# Tasks

## 1. Non-transcendental assumed words (no real-definitions dependency)

- [ ] 1.1 Prove `gcd` and `__t` (`ff/lib/math/gcd.ffp`): extend the induction skeleton with the well-founded induction pattern remainder-decrease needs (probe-first in `/tmp`, then generalize the identified pattern only). Both TAP `ok`, suite green.
- [ ] 1.2 Prove `__base` and `__next` (`ff/lib/math/sqrt.ffp`): the `n/4` strong-induction step for the mutual sqrt cluster, following the hand-written `Isqrt.lean` (2026-11-18) as the reference proof. Both TAP `ok`, suite green.

## 2. Parked `-effect` words

- [ ] 2.1 Resolve `__closer` (`ff/lib/math/cbrt.ffp`): full proof if the generic path closes the `isDefEq` timeout, otherwise `@by-shape` with `requires`/`ensures` dropped — decided per word with the reason recorded in the effect. Its callers (`__loop`, `__cbrtn`, `icbrt`) follow once the callee is resolved.
- [ ] 2.2 Resolve `nfrac` (`ff/lib/math/precision.ffp`): full proof if the generator accepts the single-`?` runQ-cond form, otherwise `@by-shape` with the decision recorded.
- [ ] 2.3 Revert `__terms` (`ff/lib/math/exp.ffp`) from TEMPORARY `@assume` to a proved form once the checker scales; if it still times out, update the park reason with the new evidence.

## 3. Transcendental `@by-axiom` words (depends on real-definitions)

- [ ] 3.1 After the `real-definitions` change lands for a function, convert the `@by-axiom` words naming it to proved theorems against the real definition, in dependency order (core before math before seq). Each conversion: the word's TAP goes from assumed to `ok`.
- [ ] 3.2 Convert the 5 π words (`npi`, `tau`, `half_pi`, `__den_zero`, `__quarter_pi`) once the π representation lands.

## 4. Regression

- [ ] 4.1 Full suite green, parsed-equal TAP except the newly proved theorems. Document the per-word conversion rule and the `@by-shape`-vs-proof decisions in `lean-proof/HELP.md`.
