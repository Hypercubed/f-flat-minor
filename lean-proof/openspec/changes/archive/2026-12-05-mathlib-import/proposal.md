# Proposal: mathlib-import

## Why

The 9 opaque transcendental spec functions in lean-proof/Fbm/Arith.lean (exp, cosh, sinh, atan, atan_ratio, atanh, atanh_ratio, ln, log10) need a Real type, which core Lean does not have. Mathlib provides the only mature, proven Real for Lean 4. This change brings Mathlib into the project as the Real foundation, so the follow-up real-definitions-transcendental change can define those 9 functions (and the pi representation) against it.

This is the implementation of the Real foundation decision - option (a) of real-definitions-transcendental task 1 (the other options: (b) in-project Cauchy Real, (c) axiomatized Real, (d) rational error bounds with no Real, (e) status quo opaque + property axioms). The decision is Mathlib, recorded here with its rationale.

A measurement (scratch worktree, removed after; Mathlib v4.36.0 via cache, 9,117 prebuilt oleans, never built from source) established the cost is small: one-time setup 73s + 7.4GB disk; no-op lake build Fbm 0.13s to 0.65s; full 21-file gate 57s to 69s (+21 percent). The cost objection falls away; the decision is about sequencing, not build time.

## What Changes

1. **Mathlib v4.36.0 as a lake dependency** (lean-proof/lakefile.toml require block, git, rev v4.36.0, exact toolchain match for Lean 4.36.0), fetched via lake exe cache get (prebuilt oleans; never built from source).
2. **Real-module imports in lean-proof/Fbm/Arith.lean** (Mathlib.Basic.Real.Basic, Mathlib.Analysis.Complex.Exponential, Mathlib.Analysis.SpecialFunctions.Log.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic) so Real plus Real.exp / Real.log / Real.pi are available to the spec layer (Trigonometric.Arctan deferred at archive time: it broke log.ffp #97 via simp-set pollution. UNBLOCKED 2026-12-05 after archive: exact culprit diagnosed as Order.lt_two_iff with insulation (attribute [-simp] Order.lt_two_iff in LEAN_HEADER, emitter.py); Arctan import is back in Fbm.Arith.lean. See design.md diagnosis.)
3. **.lake/ added to lean-proof/.gitignore** (the fetched Mathlib + dependency oleans are not committed).
4. **No definitions, no effect changes.** The 9 opaque functions stay opaque; no effect annotations change. Defining them is the follow-up real-definitions-transcendental change, gated on this one.

## Capabilities

### Modified Capabilities

- lean-effect-prover: Mathlib Real available to the spec layer (Fbm/Arith.lean); build and verification loop unchanged in shape, slightly slower in wall time.

## Impact

- lean-proof/lakefile.toml (Mathlib require block), lean-proof/lake-manifest.json (resolved manifest), lean-proof/.gitignore (.lake/).
- lean-proof/Fbm/Arith.lean (Mathlib imports only; no definitions or effects changed).
- lean-proof/.lake/ (fetched packages; git-ignored, not committed).
- Build: lake build Fbm green; full 21-file gate green, Tests=1603, pins OK.
- Explicitly NOT in this change: defining any of the 9 transcendental functions (follow-up real-definitions-transcendental); the pi representation decision (same follow-up); any effect change; release/publish steps.
