# Tasks

## 1. Real log2 foundation

- [x] 1.1 Add `noncomputable def log2 (x : Int) : Real := Real.log x / Real.log 2` to `Fbm/Arith.lean` next to `log10` and verify `lake build Fbm` passes with no effect changes.
- [x] 1.2 Add `"log2": ("Fbm.log2", 1)` to `emitter.py:_FBM_SPECS` mirroring `log10` and verify a scratch `⌊log2(N)⌋₀` effect elaborates with no macro error.
- [x] 1.3 Check `Fbm/EffectMacro.lean` allow-list for `log2` and verify `ilb`'s floor spelling emits without a new allow-list entry, adding one only if the macro rejects `log2(`.

## 2. Effect rewrites (bodies unchanged)

- [x] 2.1 Rewrite `ilb` effect to `N == ⌊log2(N)⌋₀ requires 0 <= N` (was `ilog2(N)`) and verify the file emits with at most a named assumed-bridge justification and `chomp test:lean` stays green.
- [x] 2.2 Rewrite `iln` effect to `⌊log2(X)⌋₀*69314718055994530941/100000000000000000000 requires 0 <= X` and verify TAP stays green with the scaling assumption recorded.
- [x] 2.3 Rewrite `__ln2` effect to `== ⌊10^20 * ln(2)⌋₀` keeping the literal body and verify the suite stays green with the literal-equals-floor assumption and `log.test.ffp:42` still pins `20 nln2` to the literal.

## 3. Bridge lemma (the priced spike)

- [x] 3.1 Prove `ilog2(N) = ⌊log2(N)⌋₀` for `0 <= N` in the `log.ffp` `@lean` block (base `N < 2` with `N = 0`/`1` cases plus `N / 2` step via `shr_toNat`/`shr_toNat_lt`) and verify it closes in Lean with core + Mathlib log lemmas only.
- [x] 3.2 Re-verify `ilb` through the bridge plus the existing `N >> 1` induction, flipping it from assumed-bridge to proved, and verify its TAP line goes from `# ASSUMED` to `ok` with no other line changing state.
- [x] 3.3 Record the bridge cost in `design.md` (which Real.log lemmas were needed, what fought back) as the evidence for the deferred Real-only jump decision and verify the note names the exact lemmas used.

## 4. Integration

- [x] 4.1 Run the full gate (`chomp test:lean`, `ff/lib/math/__tests__/log.test.ffp` via TAP, pins) and verify parsed-equal TAP except the newly stated floor effects plus `ilb` flipped to proved.
