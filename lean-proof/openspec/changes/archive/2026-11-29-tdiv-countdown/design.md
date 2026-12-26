# Design

## Context

`ilog` is the last live user of the Python countdown skeleton's explicit dep list. `ilb` emits as `fbm_effect ilb_effect ilbProg … @by-induction N >> 1` (macro path, no deps), and no by-2 countdown theorem is emitted (`__tail_loop` is parked). Note: the untracked `build/pristine.lean` predates the `ilb` macro migration — it still shows `ilb` as a Python `Spec` theorem, so it is not a current emission baseline.

The skeleton (`generate.py` `_emit_induction_skeleton`) already contains the rule it applies: `rec_deps = deps + hbodies - branch_effect_2` and `base_deps = deps + hbodies - branch_effect_1`, with the comment that the true/nonzero arm needs `branch_effect_1` and the false/zero arm needs `branch_effect_2`. The dead-arm filter exists because the dead arm lemma's fully general conclusion unifies and burns heartbeats. This change keeps the arm selection but drops the walk entirely: the *live* arm lemma is all either arm needs.

## Goals / Non-Goals

**Goals:** division-countdown arms emit a fixed arm-lemma list; TAP byte-identical; no Prover change.
**Non-Goals:** the dep-free tactic route (parked; see below); the by-2 skeleton and generic countdown fallback; deleting the whole dep computation (`thin-generator` 1.3 owns that, and other emitters still read the walk).

## Decisions

**The rule, as implemented.** For a word routed to a division-countdown skeleton:

| case | emitted dep list |
|---|---|
| recursive arm (`by_cases` true: `1 < N` for `shr`, `10 ≤ N` for `tdiv`) | `[<word>Prog, branch_effect_1, ih_call, ih]` |
| base arm (`by_cases` false) | `[<word>Prog, branch_effect_2]` |

Derivation (not a per-word fact): `branch_effect_1` is `branch`'s true-arm lemma (`hf : F ≠ 0`, `hbody : Spec B1 …`), `branch_effect_2` its false-arm lemma (`hf : F = 0`, `hbody : Spec C1 …`); the skeleton always hands the first quotation (the recursive one) to the true case and the second (base) to the false case, so the index follows from the arm alone.

**Precondition (load-bearing):** the word body is written `[rec] [base] branch` with the guard true on recursion. The skeleton does not inspect which quotation recurses; that fixed orientation is what makes the arm index syntactic rather than semantic, and it is the one assumption a future countdown word must keep.

**Measured and applied (Nov 29, 2026).** With exactly those lists, `chomp test:lean` = `Files=2, Tests=162, Result: PASS` (205 s), generated `ilog` arms `[ilogProg, branch_effect_1, ih_call, ih]` / `[ilogProg, branch_effect_2]`, generator 0 problems. The same patch was probed and reverted before landing. So no callee lemma on either arm is load-bearing. The earlier base-arm half (only `branch_effect_2` load-bearing; `fbm_verify [branch_effect_2]` alone closes the base arm) is subsumed by this run.

**Why not the tactic route (measured, not assumed).** Against `ilog`'s exact base-arm theorem:

| Attempt | Change | Measured result |
|---|---|---|
| Closer suffix | `tryAutoCallee`'s atomic suffix += `simp_all`, `ac_rfl` | base arm still diverges (`whnf` timeout, 200k heartbeats) |
| Partial branch apply | apply `branch_effect_1/2` without full closure, keep body `Spec` + deferred type goals | base arm loops (goal count grows 10 → 13 → 16 …); `branch_effect_2`'s own macro proof regresses (`no progress, 2 goals`) |
| Arithmetic guard | `branchOk`: computed (`if`) flag decided by proving `F = 0` / `F ≠ 0` on an isolated goal (`omega`/`simp_all`/`decide`) | guard proves (so `branchOk` passes), but the application re-unifies with its own deferred `Spec ?B1 …` body goal and grows the goal set every round |
| Type-goal fix | same, with deferred `Stack`/`Defs` goals kept instead of "closed" | same loop |

The blocker is structural — `tryAutoCallee` requires a fully closing instantiation, and a branch lemma necessarily leaves a body `Spec` — so a fix needs a one-shot / fixed-program discipline in `Fbm/Prover.lean`. Guard arithmetic is not missing: `simp_all` derives `N < 10` (hence the `ge`-flag value) from `requires` alone.

**Why leave by-2 and the fallback alone.** Neither has a measured emitted user (`__tail_loop` is parked, no by-2 theorem is generated), so a fixed list there would be an unmeasured guess. They keep `deps + hbodies`; `thin-generator` 1.3 treats them as out of scope until they have a green user.

## Risks / Trade-offs

- **Risk:** a future countdown word writes its base case first. → The skeleton would already build the wrong `by_cases` orientation; the rule inherits that documented precondition rather than adding a new one.
- **Risk:** `branch_effect_1/2` are renamed. → The prover's `branchOk` and the walk both depend on those names; a rename breaks them identically, so this change adds no new coupling.
- **Superseded clause:** `generate-decoupling`'s "`ilog`'s dep chain SHALL remain untouched" was scoped to that change; this change edits it deliberately, and the delta spec carries the MODIFIED requirement.
