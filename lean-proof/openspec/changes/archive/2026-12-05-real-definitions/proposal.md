# Proposal

## Why

PR #59 (merged Dec 2, 2026) replaced opaque placeholders with readable values: 10 opaque transcendental spec functions in `lean-proof/Fbm/Arith.lean` (`Fbm.exp`, `Fbm.cosh`, `Fbm.sinh`, `Fbm.atan`, `Fbm.atan_ratio`, `Fbm.atanh`, `Fbm.atanh_ratio`, `Fbm.ln`, `Fbm.log10`, `Fbm.cbrt`, all `Int → Rat`, ratio forms two-arg) plus `Fbm.floor` (Rat→Int toward-zero truncation), and 23 `@by-axiom` effects were rewritten to real inline outputs (e.g. `icosh: X == ⌊cosh(X)⌋₀`). The effects are now readable, but opaque makes the effect readable and proves nothing about the word: an `opaque` declares nothing, so a proof against it cannot catch a bad ff definition. The chosen middle ground is opaque functions plus property axioms added lazily only when a proof needs one — no Mathlib (too large), no big custom library that could be incorrect. The next step is to close that middle ground: replace each opaque function with a REAL definition from known-good mathematics, one function at a time, driven by which proofs need it, and have the real definition PROVE the property axioms that accumulated against the placeholder.

The 5 π words (`npi`, `tau`, `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`, `__quarter_pi` in `ff/lib/math/atan.ffp`) were never rewritten to the opaque form at all, because π is a real constant, not an `Int` — they still carry `@by-axiom` reasons saying "π has no Lean spec". The π representation decision is part of this change; without it, none of the 5 words can be stated.

## What Changes

- Replace the opaque spec functions with real definitions from known-good mathematics, one function at a time, in the order the proofs need them — starting with the ones the atan/log/`nexp` chains need (`exp`, `atan`, `atanh`, `ln`, `log10`, `cbrt`, `cosh`, `sinh`). Each replacement lands in `Fbm/Arith.lean` (or the file-local `@lean` block if word-local wins, same decision rule as `fact`), and the effects that name the function are unchanged in form — only the function they name stops being opaque.
- Decide the π representation (π as a real constant needs its own design decision) and rewrite the 5 π words' effects against it (`npi`, `tau`, `half_pi`, `__den_zero`, `__quarter_pi`).
- Prove the accumulated property axioms from the real definitions: every property axiom added lazily against an opaque function is discharged by the real definition that replaces it, so no assumed property survives the replacement.
- The binding anti-circularity rule: a spec definition must come from known-good mathematics independent of the ff code and the effect — never copy the effect or the ff word's behaviour — or the proof proves nothing and cannot catch a bad ff definition.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: real (non-opaque) definitions for the transcendental spec functions; π representation and the 5 π words' effects; property axioms proved from the real definitions.

## Impact

- `lean-proof/Fbm/Arith.lean` (each opaque `decl` replaced by a real definition; `Fbm.floor` unchanged — it is already a real definition).
- `ff/lib/math/*.ffp` (the 23 rewritten effects keep their form; the 5 π words' effects rewritten against the π representation).
- `lean-proof/HELP.md` (real-definition rule: where definitions live, the anti-circularity gate, the π representation).
- Out of scope (not in this change): proving the assumed contracts themselves (task 10, separate `prove-assumed-contracts` change — this change supplies the definitions task 10 proves against); the fixed-point error-bound form (`|result - true_value| < ε`, which PLAN.md Phase 8 notes needs real analysis — only if a definition genuinely needs it).
