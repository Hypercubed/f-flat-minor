# Tasks: real-definitions-transcendental

## 1. Real foundation decision (GATE — nothing below starts until this is decided)

- [ ] 1.1 Record options (a) Mathlib import, (b) in-project Cauchy Real,
  (c) axiomatized Real, (d) rational error bounds with no Real, (e) status
  quo opaque + property axioms — with tradeoffs and decision criteria, in
  `design.md` §1.
- [ ] 1.2 Make the foundation decision and record the decision + rationale
  + rejected alternatives in `design.md`. Gate: tasks 2–4 cannot start
  until 1.2 is checked.

## 2. Real definitions, one function at a time (gated on 1.2)

- [ ] 2.1 Replace the first opaque function needed by proofs with a real
  definition from known-good mathematics (record source in `design.md`).
  Effects naming the function keep their form. Anti-circularity gate
  applies (math → spec → effect → word).
- [ ] 2.2 Repeat 2.1 for each remaining function (`exp`, `cosh`, `sinh`,
  `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`), in proof
  need order. `Fbm.cbrt`, `Fbm.floor`, `Fbm.gcd`, `Fbm.sqrt`/`isqrt` are
  already real and untouched.

## 3. π representation + the 5 π words (gated on 1.2 AND the π representation decision)

- [ ] 3.1 Decide the π representation against the chosen foundation
  (carry over `real-definitions` design.md §1.1 A–D by reference; record
  the choice + rationale in this change's `design.md` §3).
- [ ] 3.2 Rewrite the 5 π words' effects against it (`npi`, `tau`,
  `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`, `__quarter_pi` in
  `ff/lib/math/atan.ffp`), replacing the "π has no Lean spec" `@by-axiom`
  reasons. Values unchanged; only π stops being unrepresentable.

## 4. Property axioms proved from the real definitions

- [ ] 4.1 For each replaced function, prove every property axiom
  accumulated against its opaque placeholder from the real definition. If
  a property cannot be proved, the definition is wrong — revisit task 2
  for that function. No assumed property survives replacement.

## 5. Regression

- [ ] 5.1 Full suite green (`lake build Fbm`, regenerate prelude, emitter
  is `emitter.py`, `lake env lean` on generated files, `prove`,
  `pins/pins.py`), parsed-equal TAP except the newly stated effects.
  Document the Real foundation rule and π representation in
  `lean-proof/HELP.md`.
