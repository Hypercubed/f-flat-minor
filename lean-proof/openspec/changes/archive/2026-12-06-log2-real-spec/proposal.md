# Proposal

## Why

`ilb` is the only integer-log word whose `@effect` names its own countdown helper (`ilog2(N)`) instead of the ideal real value (`⌊log2(N)⌋₀`) that `ilog`, `isqrt`, `icbrt`, and the transcendental words all state against. The plain comment already promises `⌊log2(x)⌋`; the formal effect under-promises. There is no `Fbm.log2` real definition to name yet, so the floor spelling is inexpressible. Lifting `ilb` (and its dependent `iln`) to the real floor closes that gap and makes the log family uniform: countdowns stay as proof helpers, effects state mathematics.

## What Changes

- Add `Fbm.log2 : Int → Real` in `lean-proof/Fbm/Arith.lean` as `Real.log x / Real.log 2` (change-of-base, same pattern as existing `Fbm.log10`), plus `log2` in the emitter spec-name table.
- Rewrite effects in `ff/lib/math/log.ffp`:
  - `ilb: N == ⌊log2(N)⌋₀ requires 0 <= N` (was `N == ilog2(N)`).
  - `iln: X == ⌊log2(X)⌋₀*69314718055994530941/100000000000000000000 requires 0 <= X` (was `ilog2(X)*…`; user-confirmed in scope).
  - `__ln2: == ⌊10^20 * ln(2)⌋₀` (was `== 69314718055994530941`; body stays the literal push, user-confirmed option B).
- Keep `ilbNat` / `ilog2` / unfolds / `shr` bridge lemmas as the private induction helper; add the bridge theorem `ilog2(N) = ⌊log2(N)⌋₀` that the re-verification goes through.
- Re-verify `ilb` through the bridge (induction on `N >> 1` + real-floor lemma); `ilog` is untouched.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `lean-effect-prover`: the real-definition requirement currently names 9 transcendental spec functions (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`). This change adds `log2` to that family and moves `ilb`/`iln` effects to the `⌊…⌋₀` floor spelling against it.

## Impact

- Affected code: `lean-proof/Fbm/Arith.lean` (new `log2` def), `lean-proof/emitter.py` (`_FBM_SPECS` entry), `lean-proof/Fbm/EffectMacro.lean` (check whether `log2` needs an allow-list entry), `ff/lib/math/log.ffp` (`ilb`/`iln` effects + bridge lemma in `@lean` block), generated Lean for `log.ffp`.
- Proof status: `ilb` goes from proved-via-countdown to proved-via-countdown-plus-bridge (temporarily `@by-axiom` if the bridge lands later than the effect rewrite; green suite preserved via TAP assumed-annotation).
- No runtime behavior change: `ilb`/`iln`/`__ln2` word bodies are untouched; only specs and proofs move. `nln2` body is untouched and referenced as the computed pin (`log.test.ffp:42` pins `20 nln2` to the `__ln2` literal at runtime).
- Out of scope: `ilog` (already floor-stated, still `@by-axiom` on `tdiv` countdown), `nln2` body/series, pi/exp/atan families.
