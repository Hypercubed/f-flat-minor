# Tasks

## 1. π representation decision + the 5 π words

- [ ] 1.1 Decide the π representation (what π is in Lean, and how the `⌊10ⁿ*π⌋`-style values are stated), recording the choice, the alternatives considered, and the rationale in `design.md`. π is a real constant, not an `Int`, so the `Int → Rat` opaque form does not apply.
- [ ] 1.2 Rewrite the 5 π words' effects against the chosen representation (`npi`, `tau`, `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`, `__quarter_pi` in `ff/lib/math/atan.ffp`), replacing the "π has no Lean spec" `@by-axiom` reasons. Effects keep their stated values; only the π they name stops being unrepresentable.

## 2. Real definitions, one function at a time

- [ ] 2.1 Replace the first opaque function with a real definition from known-good mathematics (starting with the ones the atan/log/`nexp` chains need), in `Fbm/Arith.lean` (or the file-local `@lean` block if word-local wins). Record the definition's source in `design.md`. The effects naming the function are unchanged in form.
- [ ] 2.2 Repeat 2.1 for each remaining opaque function (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, `cbrt`), in the order the proofs need them. `Fbm.floor` is already a real definition and is not touched.

## 3. Property axioms proved from the real definitions

- [ ] 3.1 For each replaced function, prove every property axiom accumulated against its opaque placeholder from the real definition, so no assumed property survives the replacement. If a property axiom cannot be proved from the candidate definition, the definition is wrong — revisit 2.1 for that function.

## 4. Regression

- [ ] 4.1 Full suite green, parsed-equal TAP except the newly stated π effects and the replaced definitions. Document the real-definition rule (where definitions live, the anti-circularity gate, the π representation) in `lean-proof/HELP.md`.
