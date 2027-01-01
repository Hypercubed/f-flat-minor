# Tasks

## 1. Emission rule

- [x] 1.1 In `lean-proof/generate.py` `_emit_induction_skeleton`, replace the arm-dep filtering for the two division-countdown skeletons with fixed lists: recursive arm `[f"{self.ln}Prog", "branch_effect_1", "ih_call", "ih"]`, base arm `[f"{self.ln}Prog", "branch_effect_2"]`. Leave the by-2 skeleton (`rec2_deps`) and the generic fallback (`all_deps`) on `deps + hbodies`. Gate: generated `ilog` arms name no callee lemma; `chomp test:lean` 162/162 with unchanged TAP; `lake build` clean. Scope note: the countdown family is down to **one** Python-path user, `ilog` — `ilb` already migrated to `fbm_effect … @by-induction N >> 1` (no dep list).
  - **Landed and gated Nov 29, 2026:** `chomp test:lean` = `Files=2, Tests=162, Result: PASS` (205 s), zero `not ok`; generator reported 0 problems; emitted `ilog` arms are `[ilogProg, branch_effect_1, ih_call, ih]` / `[ilogProg, branch_effect_2]`. No `Fbm/Prover.lean` change; the Lean `:build` target was already current (no Lean source touched). The same patch was probed and reverted before landing, so this run is the applied state.
- [x] 1.2 Record the rule where the next implementer reads it: `HELP.md` (`@by-induction` countdown paragraph) and `thin-generator` 1.3's unblocker (ii). Content: the arm-index derivation, the `[rec] [base]` orientation precondition, the by-2/fallback exclusion, and the fact that `ilb` no longer uses the Python skeleton.
  - Done in the Nov 29, 2026 reframe; the design table is the single copy of the measured attempt history.

## 2. Regression

- [x] 2.1 Done Nov 29, 2026: `chomp test:lean` `Files=2, Tests=162, Result: PASS`, zero `not ok`, zero placeholders; generator 0 problems. **TAP byte-diff proof (Nov 29, 2026):** running `python3 check.py` with `generate.py` at `HEAD` and then on the landed tree, on `build/prelude.flat.ff` and on `../ff/__tests__/primitives.test.ffp`, produced byte-identical stdout — `diff` exit 0 for both inputs (133 and 36 lines; 128 + 34 = 162 tests), zero `not ok`, both runs exit 0. TAP names effect text only, so the arm-dep change is invisible to it; the diff proves no effect text moved. Handed to `thin-generator` 1.3: both division-countdown arms stop reading `deps`, but 1.3 still follows 1.2 because the `_emit_spec_*` emitters and the `fbm_effect` tail still read the walk.

## Background: why the tactic route parked

Four hook variants (closer suffix, partial branch apply, guard pre-decision, kept type goals) were built, rebuilt, and run against a minimal probe carrying `ilog`'s exact base-arm goal (~30 s per run). None produced a dep-free `ilog`, two regressed `branch_effect_2`'s own macro proof, and `Fbm/Prover.lean` was reverted to HEAD. The measurement table and the precise missing fact (`tryAutoCallee` needs a one-shot / fixed-program discipline to apply a lemma that must leave a body `Spec` goal) live in `design.md`; this change's scope is now the emission rule, and that restructuring is a separate Prover change.
