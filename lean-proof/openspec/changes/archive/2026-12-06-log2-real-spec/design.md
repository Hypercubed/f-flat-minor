# Design

## Context

See `proposal.md` for motivation. Current state:
- `Fbm/Arith.lean` defines `Fbm.ln` and `Fbm.log10 := Real.log x / Real.log 10` (Mathlib `Real`, change-of-base, no `Log.Base` import). No `log2`.
- `emitter.py:_FBM_SPECS` maps `"log10" -> (Fbm.log10, 1)`; no `"log2"` entry, so `⌊log2(N)⌋₀` does not elaborate today.
- `ff/lib/math/log.ffp` `@lean` block owns the countdown specs `ilbNat`/`ilog10Nat`/`ilog2`/`ilog10` plus unfolds and `shr`/`tdiv10` bridges; `ilb` proves by `@by-induction N >> 1`, `ilog` sits at `@by-axiom` against `⌊log10(N)⌋₀`.
- `Fbm.floor` (`⌊·⌋₀`, toward-zero) already handles the boundary; `@[simp] Fbm.floor_intCast` rewrites integer-valued floors.

## Goals / Non-Goals

**Goals:**
- `Fbm.log2` as textbook change-of-base reals, effects for `ilb`/`iln` in floor spelling, countdown kept as the induction engine with a proved bridge.

**Non-Goals:**
- Proving `ilog`'s `tdiv` countdown, changing `nln2`'s series body, pi/exp/atan families, or changing any word body (`ilb`/`iln`/`__ln2` bodies all stay).
- The full Real-only jump (deleting the countdown helpers and proving direct to `Real.log`). This change is the bridge as priced spike: it isolates the unknown Real cost to one lemma (the `ilog2 = ⌊log2⌋₀` bridge) with `ilb` still green, so the jump is decided with evidence after the bridge lands.

## Decisions

- **Def: `noncomputable def log2 (x : Int) : Real := Real.log x / Real.log 2`** in `Fbm/Arith.lean`, next to `log10`. Alternative (import `Real.logb`) rejected: same reason as `log10` — avoids the `Log.Base` import (see `Arith.lean` header + transcendental design §2.1).
- **Emitter: add `"log2": ("Fbm.log2", 1)`** mirroring `log10`. Alternative (reuse `ilog2` name for the real) rejected: `ilog2` already names the `Int`-valued countdown; `Fbm`-scoped `floor` notation distinguishes `⌊log2(N)⌋₀` emission.
- **Macro: check `Fbm/EffectMacro.lean:45` allow-list.** `ilog2`/`ilog10` are listed for unfold support (`tryArithUnfold`). Floor-form `⌊Fbm.log2 N⌋₀` takes the `Fbm.floor` path, not the unfold path — verify no entry is needed; add only if the macro rejects `log2(`.
- **Effects: `ilb: N == ⌊log2(N)⌋₀ requires 0 <= N`; `iln: X == ⌊log2(X)⌋₀*69314718055994530941/100000000000000000000 requires 0 <= X`.** Keep the `0 <=` guard (matches `ilog`/`isqrt` convention); the `N = 0` case relies on Mathlib junk `Real.log 0 = 0`, pinned by an explicit scenario/lemma, not assumed.
- **`__ln2` effect restated, body kept: `__ln2: == ⌊10^20 * ln(2)⌋₀`, body stays `69314718055994530941`.** Elaboration is already covered (`emitter.py` maps `"ln"`, and `nln2` states `⌊10^N * ln(2)⌋₀`). Alternative (body := `__n nln2`) rejected: re-runs the `atanh-inv` series on every `iln` call and drags `__ln2` into the `atanh-inv` dep chain for no new assurance. Runtime pin stays `log.test.ffp:42` (`20 nln2` equals the literal). The restated effect carries `@by-axiom "literal equals real floor unproven"`, matching `nln2`'s existing assumption.
- **Bridge over replacement: keep `ilbNat`/`ilog2` and prove `ilog2(N) = ⌊log2(N)⌋₀` for `0 <= N`.** Alternative (delete countdown, prove directly against reals) rejected: loses the working induction skeleton (`shr_toNat`, `shr_toNat_lt`, `ilog2_unfold`) that currently closes `ilb`.
- **Proof route: `ilb` re-verified via `ilog2` bridge + induction.** If the bridge lands after the effect rewrite, `ilb` temporarily carries `@by-axiom "bridge ilog2 = floor-log2 pending"` so `chomp test:lean` stays green with a visible assumption (same pattern as `iln` today).

## Risks / Trade-offs

- [Bridge needs real-log monotonicity] → Mitigation: scope to `0 <= N`, `N < 2` base + `N / 2` step lemmas; reuse `Nat.div_lt_self` decrease pattern already proved.
- [Junk-value `log 0` surprises reviewers] → Mitigation: explicit `ilog2_base`/`floor` correspondence lemma for `N < 2`, with `N = 0` and `N = 1` cases stated.
- [`iln` compounds two assumptions (bridge + fixed-point scaling `ln2/10^20`)] → Mitigation: keep its `@by-axiom` justification naming both; no new proof obligation beyond `ilb`'s bridge.
- [Macro/emitter rejects new `log2(` spelling] → Mitigation: probe emission on a scratch word before rewriting `ilb`; fix table first.

## Migration Plan

1. Land `Fbm.log2` + emitter entry (no effect changes; suite green).
2. Rewrite `ilb`/`iln`/`__ln2` effects to floor spelling (assumed-bridge / assumed-literal-floor if needed; suite green with `# ASSUMED`).
3. Prove bridge, flip `ilb` to proved; `iln` and `__ln2` keep their stated axioms.
4. Rollback: revert the two effect lines; no body changes to unwind.

## Bridge Cost (task 3.3 evidence for the deferred Real-only jump)

The bridge closed with no new imports and no macro/emitter changes beyond 1.2's table entry: the `@by-induction N >> 1` closer picked up `ilog2_eq_floor_log2` + `floor_log2_base`/`floor_log2_step` generically (the 1.3 prediction held — `Fbm` stoplist entry covers qualified `Fbm.log2`).

Mathlib lemmas the bridge needed (all pre-existing in the pinned v4.36.0): `Real.log_le_log`, `Real.log_lt_log_iff` (+ `Real.log_lt_log`, `Real.log_one` confirmed present), `Real.log_pow`, `Real.log_pos`, `Real.log_nonneg`, `Real.log_zero`, `le_div_iff₀`, `div_lt_iff₀`, `Int.floor_eq_iff`, `Nat.cast_le`, `Nat.cast_lt`, `Int.toNat_of_nonneg`, `Int.cast_natCast`, plus `positivity`/`linarith`/`norm_cast`/`exact_mod_cast` (available via `Arith.lean`'s Mathlib import) and core `Nat.strong_induction_on` for `ilbNat_bounds`.

What fought back:
- Div-ordering names use the `₀` subscript (`le_div_iff₀`, `div_lt_iff₀`); the `..._of_pos` names do not exist in this Mathlib (`#check` failures, found via `.lake` grep).
- `if_pos` and `push_neg` are deprecated: floor unfolding goes through `simp [Fbm.floor, h]`, negations through explicit `have h2le : 2 ≤ N := by omega`.
- `Fbm.floor` is a custom def, not `Int.floor`: the proof needs an explicit `Fbm.floor = Int.floor` step plus `eq_comm` before `Int.floor_eq_iff` (whose pattern is `⌊a⌋ = z`, while the goal has the floor on the right).
- `floor_log2_step` collapsed to two `←` bridge rewrites + `exact ilog2_step` — the step shape matches the old countdown helper exactly, so no manual `shr` unfolding was needed.

Jump pricing: the Real-only jump would replay exactly this lemma list per integer-log word, plus the `tdiv` countdown gap that still parks `ilog`. Nothing in the bridge suggests the jump is blocked — but nothing suggests it is cheap either; budget one spike of this size per word.

## Open Questions

None that change specs or approach. Deferred proof detail (exact Mathlib lemma names for `Real.log` monotonicity/division) is answered during implementation, not here.
