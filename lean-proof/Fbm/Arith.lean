/- Fbm.Arith: proven-once computational arithmetic identities.

   Home for the shared computational arithmetic identities
   (   `int_pow_two`, `int_shl_one`, `int_double`) that generated
   `@effect` proofs need, plus the spec-side helpers shared across files
   (`Fbm.gcd`, the transcendental specs, `Fbm.pi`). It imports
   `Fbm.Interp` (for `shl` etc.) and Mathlib's Real modules -- NEVER
   `Fbm.Prover`.
   Generated files carry `import Fbm.Arith` (see `LEAN_HEADER` in
   `emitter.py`).

   Single-file helpers live in their files' `@lean` blocks, not
   here (precedent: `factNat`/`fact` + helpers in `num.ffp`): the
   `log` cluster (the `shr`/`tdiv` countdown plumbing plus the four
   floor mirrors `floor_log2_base/step`/`floor_log10_base/step`,
   proven directly from `Real.log` with no model) lives in
   `ff/lib/math/log.ffp`; the sqrt cluster (`isqrt`/`Fbm.sqrt`/
   `floor_sqrt`) lives in `ff/lib/math/sqrt.ffp`. The generic
   pieces it used to carry —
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
-- Mathlib Real foundation (real-definitions-transcendental, option A).
-- Provides `Real` plus `Real.exp` / `Real.log` / `Real.pi` / `Real.arctan` /
-- `Real.artanh`, which the transcendental spec definitions below are
-- stated in. (`log10` is `Real.log x / Real.log 10` by change-of-base, so
-- no `Log.Base` (`Real.logb`) import is needed — see design.md §2.1.)
-- `Trigonometric.Arctan` needs the `Order.lt_two_iff` insulation in
-- `LEAN_HEADER` (emitter.py): its import chain activates that simp lemma
-- for `Int` (via `SuccAddOrder Int`), which rewrites `< 2` to `<= 1`
-- and breaks `log.ffp` #97 (`ilb`). The erasure must live in each
-- generated file (same-module `attribute`); an erasure here in
-- `Fbm.Arith` does not take effect in importing files (verified).
import Mathlib.Basic.Real.Basic
import Mathlib.Analysis.Complex.Exponential
import Mathlib.Analysis.SpecialFunctions.Log.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic
import Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan
import Mathlib.Analysis.SpecialFunctions.Artanh

/- `Fbm`-scoped spec helper(s). The namespace exists so generated
   files can `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
   The `⌊e⌋₀` truncation notation and its `Fbm.floor` target live
   here (moved from `sqrt.ffp`'s `@lean` block 2026-11-30: generic
   math belongs here, sqrt-specific defs stay with sqrt). Bare
   `⌊e⌋` (floor toward -inf) is reserved. -/
/-- Truncation at spec level: takes the toward-zero truncation of
    a Real spec value to `Int` (floor of the magnitude, sign applied
    after: `⌊r⌋₀ = ⌊r⌋` for `0 ≤ r`, `-⌊-r⌋` otherwise). The nine
    transcendental spec functions (`exp`, `cosh`, `sinh`, `atan`,
    `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`) are
    `Real`-valued (option A), so a scaled effect like
    `⌊10^N * exp(X)⌋₀` truncates the real scaled value — this is what
    makes `nexp(1, 1) = 27` expressible (`10 * e` is `27.18…` as a
    `Real`, truncated toward zero to `27`). `Int` (and `Rat`)
    arguments coerce to `Real`, so an integer-valued `⌊sqrt(X)⌋₀`
    (and `⌊cbrt(X)⌋₀`, whose `Fbm.cbrt` is `Int`-valued) is still
    just `sqrt(X)` (resp. `cbrt(X)`). Bare `⌊...⌋` (floor toward
    -inf) is reserved and rejected — always write `⌊...⌋₀`.
    `noncomputable`: `Real` has no computable floor (Cauchy
    quotient); spec defs are never computed by `step`. Not `@[simp]`;
    rewrite via `floor_sqrt` / `floor_cbrt`. -/
noncomputable def Fbm.floor (r : Real) : Int :=
  if 0 ≤ r then Int.floor r else -Int.floor (-r)

/-- Truncating an integer-valued `Real` is the integer itself
    (so an integer-valued `⌊sqrt(X)⌋₀` is still just `sqrt(X)`).
    Marked `@[simp]` so `floor_sqrt` and the `fbm_verify` closer
    rewrite `⌊↑n⌋₀` goals to `n`. -/
@[simp] theorem Fbm.floor_intCast (n : Int) : Fbm.floor (n : Real) = n := by
  unfold Fbm.floor
  by_cases h : 0 ≤ (n : Real)
  · simp only [h, ite_true, Int.floor_intCast]
  · simp only [h, ite_false]
    have e : Int.floor (-(n : Real)) = -n := by
      have hh : (-(n : Real)) = (((-n) : Int) : Real) := by simp [Int.cast_neg]
      rw [hh]
      exact Int.floor_intCast (-n)
    rw [e, neg_neg]
namespace Fbm
/-- Greatest common divisor on Int (F♭m `gcd(A,B)` in effects).
    Defined from `Nat.gcd` on magnitudes; `Fbm.gcd` is the Lean-side
    name so the `gcd(...)` effect spelling emits with no per-function
    mapping branch (same pattern as `land`/`lor`). Not `@[simp]`: it
    is an opaque spec function for assumed/proved lemmas, not
    computed by `step`. -/
def gcd (a b : Int) : Int := (Nat.gcd a.natAbs b.natAbs : Int)
/-- Real spec definitions for the nine transcendental words (option A,
    2026-12-05; user-approved). Each names the textbook value from
    known-good mathematics (Mathlib's `Real` functions), independent of
    the ff word bodies and the effects — math → spec → effect → word.
    All are `noncomputable` (`Real.exp` etc. are noncomputable) and
    `Real`-valued; words return the toward-zero truncation
    `⌊10^N * f(X)⌋₀` of the scaled real value at the effect boundary.
    Sources: `exp`/`cosh`/`sinh` are Mathlib's exponential / hyperbolic
    functions (`Complex.Exponential`); `atan` is `Real.arctan`
    (`Trigonometric.Arctan`); `atanh` is `Real.artanh`
    (`Artanh`: `artanh x = log √((1 + x) / (1 - x))`); `ln` is `Real.log`
    (natural log, `Log.Basic`); `log10` is change-of-base
    `Real.log x / Real.log 10` (avoids a `Log.Base` import — see
    design.md §2.1). Ratio forms take the ratio as two arguments:
    `atan_ratio(U, V)` is `arctan(u/v)` as a REAL division (writing
    `atan(U / V)` would be integer `tdiv`, which truncates and is the
    wrong statement); division by zero is Real's junk value (`0`) and
    the words' zero/denominator dispatch (`__den_zero`, `_atan__scaled`
    etc.) is stated separately at the effect level. Zero property axioms
    had accumulated against the placeholders these replace (all
    transcendental words are `@by-axiom` at the effect level), so task
    4.1 has nothing to discharge until proofs need properties. -/
noncomputable def exp (x : Int) : Real := Real.exp (x : Real)
noncomputable def cosh (x : Int) : Real := Real.cosh (x : Real)
noncomputable def sinh (x : Int) : Real := Real.sinh (x : Real)
noncomputable def atan (x : Int) : Real := Real.arctan (x : Real)
noncomputable def atan_ratio (u v : Int) : Real := Real.arctan ((u : Real) / (v : Real))
noncomputable def atanh (x : Int) : Real := Real.artanh (x : Real)
noncomputable def atanh_ratio (u v : Int) : Real := Real.artanh ((u : Real) / (v : Real))
noncomputable def ln (x : Int) : Real := Real.log (x : Real)
noncomputable def log10 (x : Int) : Real := Real.log (x : Real) / Real.log 10
noncomputable def log2 (x : Int) : Real := Real.log (x : Real) / Real.log 2
/-- The π representation (task 3, user-approved 2026-12-05): Mathlib's
    `Real.pi`, the textbook circle constant. The 5 π words scale this
    single constant at the effect boundary (`npi` → `⌊10^N·π⌋`, `tau` →
    `2·π`, `half_pi` → `π/2`, `__den_zero` magnitude → `π/2`,
    `__quarter_pi` → `π/4`; see design.md §3.1) — their `@by-axiom`
    effects are rewritten against it in the follow-up `.ffp` step, which
    also wires the emitter's spec-name table (`pi` is not yet an emitter
    spec name; this decl is the Lean-side target). -/
noncomputable def pi : Real := Real.pi
/-- Integer cube root at spec level (F♭m effects write `⌊cbrt(X)⌋₀`).
    The true real cube root is irrational (e.g. `cbrt 2`), so no `Rat`-valued
    function equals it; the spec names the INTEGER result directly, from
    textbook integer-root mathematics independent of the ff word (`cbrt.ffp`)
    and its effect (anti-circularity gate: math → spec → effect → word):
    for `X ≥ 0`, `cbrt X` is the unique `r ≥ 0` with `r^3 ≤ X < (r+1)^3`;
    for `X < 0`, toward-zero truncation `cbrt X = -(cbrtNat |X|)` (so
    `cbrt 2 = 1`, `cbrt (-2) = -1`, `cbrt (-8) = -2`, verified against the
    runtime `icbrt`). Computed by bounded upward search (`cbrtNatAux`),
    fuelled by `n` so core Lean accepts it without Mathlib/well-founded
    machinery. The `⌊cbrt(X)⌋₀` effect form is unchanged: `Int` coerces to
    `Real` under `⌊·⌋₀` and `floor_cbrt` rewrites it to `cbrt X`. -/
def cbrtNatAux (n guess fuel : Nat) : Nat :=
  match fuel with
  | 0 => guess
  | fuel + 1 => if (guess + 1) ^ 3 ≤ n then cbrtNatAux n (guess + 1) fuel else guess
/-- Bounded integer cube root on `Nat`: `cbrtNat n` is the greatest `r` with
    `r^3 ≤ n` (uniqueness/inequality lemmas are future work; the definition
    itself is the real specification). -/
def cbrtNat (n : Nat) : Nat := cbrtNatAux n 0 n
/-- Toward-zero integer cube root on `Int` (the `cbrt(X)` of effects). -/
def cbrt (x : Int) : Int :=
  if 0 ≤ x then (cbrtNat x.toNat : Int) else - (cbrtNat x.natAbs : Int)
/-- Truncating the integer cube root is the integer root itself (mirror of
    `floor_sqrt`). Marked `@[simp]` so the `fbm_verify` closer rewrites
    stated `⌊cbrt X⌋₀` goals to the `cbrt X` form. Axioms: standard only. -/
@[simp] theorem floor_cbrt (x : Int) : Fbm.floor (Fbm.cbrt x) = Fbm.cbrt x :=
  Fbm.floor_intCast _
/-- `⌊e⌋₀`: toward-zero truncation of a Real spec
    expression to `Int` (F♭m effects write `⌊sqrt(X)⌋₀` for the
    integer root, `⌊10^N * exp(X)⌋₀` for the scaled exp).
    Elaborates to the `Fbm.floor` application above: F♭m
    integer arithmetic truncates toward zero, while bare `⌊⌋`
    universally means floor toward -inf — so bare `⌊...⌋` is
    reserved. `scoped` so a future Mathlib import can't collide;
    generated files enable it via `open scoped Fbm`
    (see `LEAN_HEADER` in `emitter.py`).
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
