# Tasks: mathlib-import

## 1. Dependency (acceptance: Mathlib v4.36.0 is a lake dependency, fetched via cache)

- [x] 1.1 Add Mathlib v4.36.0 as a lake dependency in lean-proof/lakefile.toml (require, git, rev v4.36.0, exact toolchain match for Lean 4.36.0). [DONE - lakefile.toml]
- [x] 1.2 Fetch via cache (lake update + lake exe cache get, prebuilt oleans; never built from source). lean-proof/lake-manifest.json resolved. [DONE - manifest lists mathlib; .lake/packages/mathlib present]
- [x] 1.3 Add .lake/ to lean-proof/.gitignore (fetched packages are not committed). [DONE]

## 2. Imports (acceptance: Real available to the spec layer, no definitions changed)

- [x] 2.1 Add the Real-module imports to lean-proof/Fbm/Arith.lean after import Fbm.Interp (Mathlib.Basic.Real.Basic, Mathlib.Analysis.Complex.Exponential, Mathlib.Analysis.SpecialFunctions.Log.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan), with a dependency-only comment. No definitions or effects changed. [DONE - Arith.lean, unstaged. Arctan UNBLOCKED 2026-12-05: exact culprit diagnosed as Order.lt_two_iff (activated for Int via SuccPred.Int's SuccAddOrder instance; rewrites < 2 to <= 1 in fbm_verify's simp_all); insulation is attribute [-simp] Order.lt_two_iff in LEAN_HEADER (emitter.py), same-module erasure (Arith.lean-scope erasure verified ineffective). Full gate green with all 5 imports.]

## 3. Regression

- [x] 3.1 lake build Fbm green with Mathlib. [DONE - verified 2026-12-05 on be-quite-900: Build completed successfully (4162 jobs), exit 0]
- [x] 3.2 Full 21-file gate green (prove --exec ./check-file.sh over the 21 files), Tests=1603, pins OK. [DONE 2026-12-05 - Files=21 Tests=1603 Result: PASS (80 wallclock secs); pins.py PINS OK. Culprit diagnosed to the exact lemma (Order.lt_two_iff, see design.md); gate green with all 5 imports + LEAN_HEADER insulation (79s on re-verify). No deferral remains.]
