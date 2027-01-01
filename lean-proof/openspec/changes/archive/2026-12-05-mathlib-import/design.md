# Design: mathlib-import

## Context

The 9 opaque transcendental spec functions in lean-proof/Fbm/Arith.lean (lines 110-118, each annotated blocked on Real; no property axioms yet) need a Real type. Core Lean has no Real (it is in Mathlib, not Batteries). The real-definitions-transcendental change task 1 is the Real foundation decision; this change implements option (a) of that decision.

Reference - do not duplicate:

- real-definitions-transcendental (openspec/changes/real-definitions-transcendental/): task 1 records the 5 options (a) Mathlib import, (b) in-project Cauchy Real, (c) axiomatized Real, (d) rational error bounds with no Real, (e) status quo opaque + property axioms. This change is the implementation of option (a).
- Measurement (scratch worktree on be-quite-900, /tmp/f-flat-minor-mathlib-measure, removed after): Mathlib v4.36.0 (tag fc4f59e5, exact toolchain match), cache YES (9,117 prebuilt oleans, never built from source). Clean lake build Fbm baseline 20.36s; no-op incremental 0.13s to 0.65s; one-time setup lake update 73.2s + lake exe cache get 2.9s warm; lake env lean on the Real modules 1.4-2.2s; full 21-file gate 57.2s to 69.1s (+11.9s, +21 percent); disk .lake/ 27MB to 7.4GB; peak RSS 2.49GB for the needed modules (6.78GB for full import Mathlib).

## Decision: Mathlib import (option (a))

Mathlib is the only mature, proven Real for Lean 4. The alternatives were rejected:

- (b) In-project Cauchy Real: weeks of work, a big custom library that could be incorrect - the thing the user ruled out.
- (c) Axiomatized Real: still assuming, not defining - no better than opaque.
- (d) Rational error bounds, no Real: provable in core Lean, but labor-intensive per function and not the textbook definition.
- (e) Status quo opaque + property axioms: the current state; does not unblock the transcendental program.

The measured cost (one-time 73s + 7.4GB; gate +12s) is small enough that the decision is sequencing, not build time.

## What the import is

- lean-proof/lakefile.toml: require block, name mathlib, git https://github.com/leanprover-community/mathlib4.git, rev v4.36.0.
- lean-proof/lake-manifest.json: resolved manifest (includes mathlib + its deps: Cli, Qq, aesop, batteries, importGraph, plausible, proofwidgets, LeanSearchClient).
- lean-proof/.gitignore: .lake/ (the fetched packages are not committed).
- lean-proof/Fbm/Arith.lean: after import Fbm.Interp, a dependency-only comment plus the Real-module imports (Mathlib.Basic.Real.Basic, Mathlib.Analysis.Complex.Exponential, Mathlib.Analysis.SpecialFunctions.Log.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan). No definitions use them yet; they are available for the follow-up change. Trigonometric.Arctan (`Real.arctan`) is imported here (unblocked 2026-12-05, see diagnosis below); the `Order.lt_two_iff` insulation lives in `LEAN_HEADER` (emitter.py).

## Diagnosis: the Arctan/ilb interference (2026-12-05)

Bisected import-by-import (each step: rebuild Fbm, check `log.ffp` #97 via a
single-theorem ilb repro, ~3s per iteration): Arctan -> Trigonometric.Complex
-> Pow.Complex -> Complex.Log -> Complex.Arg -> Trigonometric.Angle ->
Normed.Group.AddCircle -> Topology.Instances.AddCircle.Real ->
Topology.Instances.AddCircle.Defs -> Algebra.Order.ToIntervalMod ->
Order.SuccPred.Int (RED; its sibling deps Archimedean.Basic,
Ring.Periodic, Circular are GREEN, as are both of SuccPred.Int's own deps
Ring.Int and SuccPred.Nat).

Exact culprit: `Order.lt_two_iff`
(Mathlib/Algebra/Order/SuccPred.lean:253,
`@[simp] theorem lt_two_iff [AddMonoidWithOne a] [SuccAddOrder a] [NoMaxOrder a] : x < 2 <-> x <= 1`).
It is already in the green closure (inert) but needs `SuccAddOrder Int`, which
no green module provides (`inferInstance (SuccOrder Int)` fails in green).
`Order.SuccPred.Int` provides `SuccOrder`/`PredOrder`/`SuccAddOrder`/`IsSuccArchimedean`/`IsPredArchimedean`
instances for `Int`, activating the lemma. Its own three `@[simp]` lemmas
(`Int.succ_eq_succ`, `Int.pred_eq_pred`, `Int.natCast_covBy`) are ruled out
(still red with all three disabled).

Mechanism (from `trace.Meta.Tactic.simp.rewrite` diff, red vs green on the
ilb proof): in red, `fbm_verify`'s bare `simp_all` newly and successfully
rewrites `shr N 1 < 2 ==> shr N 1 <= 1` (and `N < 2 ==> N <= 1`); in green the
same rewrite is attempted but fails ("unassigned metavariables", i.e. the
instance is missing), so `< 2` is preserved and the proof closes. The `<= 1`
form derails the subsequent closer/assumption steps, ending stuck
(`fbm_verify: no progress`, first goal `shr _ 1 <= 1` plus deferred
type goals). A red-only `right_eq_add` rewrite
(`1 = ilog2 (shr N 1) + 1 ==> ilog2 (shr N 1) = 0`) is downstream of the
divergence (a consequence, not a cause). Proof of sole causality: with only
`Order.lt_two_iff` erased (same-module `attribute`), full-Arctan red becomes
green and its simp-rewrite lemma set is identical to green.

Fix: keep the Arctan import in `Fbm/Arith.lean` and erase the lemma in every
generated file via `LEAN_HEADER` (emitter.py):
`attribute [-simp] Order.lt_two_iff`. The erasure must be same-module -- an
erasure in `Fbm/Arith` was verified to have no effect in importing files
(`Order.lt_two_iff` still fires there), while a same-module erasure restores
green. In green the lemma never fires, so the erasure is a no-op there.
Full gate with Arctan + insulation: Files=21, Tests=1603, PASS (79s),
pins OK.

## Boundaries

- Dependency + imports only. No definitions, no effect changes, no spec changes.
- Mathlib is fetched via cache (lake exe cache get); it is never built from source in this project.
- Only the Real modules needed are imported (not full import Mathlib, which would be 6.78GB peak RSS); the follow-up change adds more imports only if proofs need them.
- The `Order.lt_two_iff` erasure in `LEAN_HEADER` is load-bearing for the
  Arctan import: removing either the import or the erasure regresses
  `log.ffp` #97. Any future Mathlib import must re-run the gate; if a new
  simp lemma breaks a proof, bisect the same way (import chain, then
  red-vs-green simp-rewrite trace diff, then same-module erase test).
