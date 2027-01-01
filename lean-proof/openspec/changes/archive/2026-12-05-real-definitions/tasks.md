# Tasks

## 1. π representation decision + the 5 π words

- [ ] 1.1 Decide the π representation (what π is in Lean, and how the `⌊10ⁿ*π⌋`-style values are stated), recording the choice, the alternatives considered, and the rationale in `design.md`. π is a real constant, not an `Int`, so the `Int → Rat` opaque form does not apply. BLOCKED 2026-12-05: §1.1 A–D analysis stands; only Real foundation works, ruled out without Mathlib/scoped-Real decision (see §1.2).
- [ ] 1.2 Rewrite the 5 π words' effects against the chosen representation (`npi`, `tau`, `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`, `__quarter_pi` in `ff/lib/math/atan.ffp`), replacing the "π has no Lean spec" `@by-axiom` reasons. Effects keep their stated values; only the π they name stops being unrepresentable. BLOCKED 2026-12-05 on 1.1 (parked, reasons kept).

## 2. Real definitions, one function at a time

- [x] 2.1 Replace the first opaque function with a real definition from known-good mathematics (starting with the ones the atan/log/`nexp` chains need), in `Fbm/Arith.lean` (or the file-local `@lean` block if word-local wins). Record the definition's source in `design.md`. The effects naming the function are unchanged in form. DONE 2026-12-05: `Fbm.cbrt` (`cbrtNatAux`/`cbrtNat`/toward-zero `cbrt`, `floor_cbrt`) from textbook integer-root math; runtime cross-checked (ff-run vs #eval); `icbrt` effect form unchanged.
- [ ] 2.2 Repeat 2.1 for each remaining opaque function (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`, `cbrt`), in the order the proofs need them. `Fbm.floor` is already a real definition and is not touched. PARTIAL 2026-12-05: `cbrt` done; `exp`/`cosh`/`sinh`/`atan`/`atan_ratio`/`atanh`/`atanh_ratio`/`ln`/`log10` BLOCKED on Real (per-decl notes in `Arith.lean`); `gcd`/`sqrt`/`isqrt`/`Fbm.floor` verified already real, untouched.

## 3. Property axioms proved from the real definitions

- [x] 3.1 For each replaced function, prove every property axiom accumulated against its opaque placeholder from the real definition, so no assumed property survives the replacement. If a property axiom cannot be proved from the candidate definition, the definition is wrong — revisit 2.1 for that function. DONE 2026-12-05 (vacuous): zero property axioms accumulated against `cbrt`/nine as of this pass (effect-level `@by-axiom`s only); `icbrt` left `@by-axiom` naming exact gap (parked `__closer` line 8 via `__loop`/`__cbrtn` → prove-assumed-contracts 2.1).

## 4. Regression

- [x] 4.1 Full suite green, parsed-equal TAP except the newly stated π effects and the replaced definitions. Document the real-definition rule (where definitions live, the anti-circularity gate, the π representation) in `lean-proof/HELP.md`. DONE 2026-12-05: `lake build Fbm` green; `chomp test:lean` 21 files / 1603 tests PASS; `pins.py` PINS OK; emitter on `cbrt.ffp` closure 64 theorems / 3 axioms / 0 problems with `lake env lean` 0 errors; TAP unchanged except `icbrt` reason string (still ASSUMED) — no theorem added/removed/renamed; HELP.md real-definitions paragraph appended.
