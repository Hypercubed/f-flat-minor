/- Fbm.Arith: proven-once computational arithmetic identities.

   Home for the shared computational arithmetic identities
   (`int_pow_two`, `int_shl_one`, `int_double`) that generated
   `@effect` proofs need,    plus the opaque spec-side helper shared across files (`Fbm.gcd`). It imports only `Fbm.Interp` (for `shl`
   etc.) and core Lean -- NEVER `Fbm.Prover`, never Mathlib.
   Generated files carry `import Fbm.Arith` (see `LEAN_HEADER` in
   `emitter.py`). When Mathlib arrives, that import line switches
   to the Mathlib import, `ring` replaces these lemmas, and this
   file is deleted.

   Single-file helpers live in their files' `@lean` blocks, not
   here (precedent: `factNat`/`fact` + helpers in `num.ffp`): the
   `ilog` cluster (`ilbNat`/`ilog10Nat`/`ilog2`/`ilog10` + unfolds,
   bridges, decrease lemmas) lives in `ff/lib/math/log.ffp`; the
   sqrt cluster (`isqrt`/`Fbm.sqrt`/`floor_sqrt`) lives in
   `ff/lib/math/sqrt.ffp`. The generic pieces it used to carry —
   `Fbm.floor` and the `⌊e⌋₀` notation — live here instead.
   Each lemma moved there is `@[simp]` or plain exactly as it was here, and
   `tryArithUnfold` picks up file-local `Eq` helpers generically,
   so no tactic changes were needed. Spelling-aligned calls
   (`gcd`→`Fbm.gcd`, `sqrt`→`Fbm.sqrt` under `⌊...⌋₀`) resolve via
   the emitter's `_FBM_SPECS` table
   (generated files carry `@lean` blocks verbatim and
   `open scoped Fbm`), so no import changes were needed either.

   Each lemma is `@[simp]` so the existing `simp_all` closer in
   `fbm_verify` picks it up with zero tactic changes. Each proof
   closes with core-Lean-only tactics (no Mathlib, no new solvers).

   Left out as needing-Mathlib: the `tdiv`/`tmod` roundtrip
   (`tdiv a b * b + tmod a b = a`) needs divisibility reasoning
   beyond `simp`/`omega`/`decide` (verified: `simp_all` makes no
   progress on the unfolded goal). -/
import Fbm.Interp

/- `Fbm`-scoped spec helper(s). The namespace exists so generated
   files can `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
   The `⌊e⌋₀` truncation notation and its `Fbm.floor` target live
   here (moved from `sqrt.ffp`'s `@lean` block 2026-11-30: generic
   math belongs here, sqrt-specific defs stay with sqrt). Bare
   `⌊e⌋` (floor toward -inf) is reserved. -/
/-- Truncation at spec level: takes the toward-zero truncation of
    an exact-root spec function. On `Int` this is the identity —
    it exists so the `⌊...⌋₀` notation has a target and the
    exact-vs-truncated distinction is explicit in effect text.
    Named `Fbm.floor` for uniformity with `Fbm.sqrt`/`Fbm.gcd`
    (the Lean-side name is unchanged, so the `floor_sqrt` bridge
    in `sqrt.ffp` is untouched); effects never write the `floor(`
    spelling (it is a clean problem). Bare `⌊...⌋` (floor toward
    -inf) is reserved and rejected — always write `⌊...⌋₀`.
    Not `@[simp]`; rewrite via `floor_sqrt`. -/
def Fbm.floor (a : Int) : Int := a
namespace Fbm
/-- Greatest common divisor on Int (F♭m `gcd(A,B)` in effects).
    Defined from `Nat.gcd` on magnitudes; `Fbm.gcd` is the Lean-side
    name so the `gcd(...)` effect spelling emits with no per-function
    mapping branch (same pattern as `land`/`lor`). Not `@[simp]`: it
    is an opaque spec function for assumed/proved lemmas, not
    computed by `step`. -/
def gcd (a b : Int) : Int := (Nat.gcd a.natAbs b.natAbs : Int)
/-- `⌊e⌋₀`: toward-zero truncation of an exact-root spec
    expression (F♭m effects write `⌊sqrt(X)⌋₀` for the integer
    root). Elaborates to the `Fbm.floor` application above: F♭m
    integer arithmetic truncates toward zero, while bare `⌊⌋`
    universally means floor toward -inf, which core Lean cannot
    represent — so bare `⌊...⌋` is reserved. `scoped` so a future
    Mathlib import can't collide; generated files enable it via
    `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
    Closed-bracket form, so no precedence interaction with the
    generated expression grammar. (Lean 4.36.0 `scoped notation`
    form: bare `e` binder, `=>` target resolved at definition
    site.) -/
scoped notation "⌊" e "⌋₀" => Fbm.floor e
end Fbm

/-- `N ^ 2 = N * N` (unblocks `sqr: N == N^2`, whose ladder leaves
    `(N * N) :: rest` against the stated `(N ^ 2) :: rest`).
    Proved by two core `Int.pow` rewrites; the `[simp]` direction is
    `^`-to-`*` (the direction core `Int.pow_*` lemmas unfold), and no
    core simp lemma matches a literal `^ 2`, so it cannot loop with
    them. Axioms: standard only. -/
@[simp] theorem int_pow_two (N : Int) : N ^ 2 = N * N := by
  rw [Int.pow_succ, Int.pow_one]

/-- `shl N 1 = N * 2` (for the coming `<<1` family: one left shift
    is doubling). `Interp.shl` computes `N * (2 ^ (1).toNat)` here;
    `simp` discharges the `0 ≤ 1` guard and the literal
    `toNat` / `^` reductions. Axioms: standard only. -/
@[simp] theorem int_shl_one (N : Int) : shl N 1 = N * 2 := by
  unfold shl
  simp

/-- `N + N = 2 * N` (for the coming doubling family: `dup +`
    leaves `N + N` where effects state `2 * N`). Linear, so `omega`
    closes it. Axioms: standard only. -/
@[simp] theorem int_double (N : Int) : N + N = 2 * N := by
  omega
