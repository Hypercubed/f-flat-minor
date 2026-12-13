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
   here (precedent: `factNat`/`fact` + helpers in `num.ffp`), with
   one exception: the `log` cluster (the `shr`/`tdiv` countdown
   plumbing plus the four floor mirrors
   `floor_log2_base/step`/`floor_log10_base/step`, proven directly
   from `Real.log` with no model) lives here, because it is shared
   by `log.ffp` (`ilb`/`ilog`) and `exp.ffp` (`__log2`) — one source
   of truth in `Fbm.Arith`, imported by every generated file, instead
   of duplicated `@lean` blocks (which break any file importing both,
   e.g. `exp.test.ffp`). It moved here from `ff/lib/math/log.ffp`
   2026-12-08. The sqrt cluster (`isqrt`/`Fbm.sqrt`/`floor_sqrt`)
   lives in `ff/lib/math/sqrt.ffp`. The generic pieces this file
   used to carry — `Fbm.floor` and the `⌊e⌋₀` notation — live here
   instead.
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

/- Log-floor cluster (moved here from `ff/lib/math/log.ffp`'s `@lean`
   block 2026-12-08): the `shr`/`tdiv` countdown plumbing plus the
   generic `floor_log_step_aux` and the four floor mirrors
   (`floor_log2_base/step`, `floor_log10_base/step`), all proven
   directly from `Real.log` with no model. Shared by `log.ffp`
   (`ilb`/`ilog`) and `exp.ffp` (`__log2`); this file is the single
   source of truth, imported by every generated file. Names are kept
   exactly as they were in `log.ffp` so the `>>1` / `/ 10` induction
   arms in `EffectMacro.lean` (which splice `shr_toNat`/`shr_nonneg`/
   `tdiv10_toNat`/`tdiv10_nonneg` by bare name) keep working, and so
   generated files reference them with no per-file copies. The four
   mirrors are `@[simp]`: `FbmVerify.localEqThms` only collects
   current-file `Eq` theorems, so plain theorems here would be
   invisible to `tryArithUnfold` — but the `simp_all` closer in
   `fbm_verify` picks up `@[simp]` lemmas from anywhere. The step
   mirrors terminate as simp rules (each rewrite halves the
   argument, and the `1 < N` side condition fails once it drops
   to `≤ 1`). `floor_log_step_aux` stays plain: it is only used
   as a `have` inside the mirror proofs. -/
/-- `shr a 1` on `toNat` is `a.toNat / 2` for `0 ≤ a` (program
    `1 >>` meets spec `n/2`). Via `shiftRight_eq_div_pow` + the
    `natCast_ediv` bridge. Axioms: standard only. -/
@[simp] theorem shr_toNat (a : Int) (h : 0 ≤ a) :
    (shr a 1).toNat = a.toNat / 2 := by
  unfold shr
  simp only [show (0 : Int) ≤ 1 by decide, ite_true]
  have h1 : (1 : Int).toNat = 1 := rfl
  rw [h1, Int.shiftRight_eq_div_pow]
  simp
  have h2 : ((2 : Nat) : Int) = (2 : Int) := by norm_cast
  rw [← h2]
  have ha : a = (a.toNat : Int) := (Int.toNat_of_nonneg h).symm
  rw [ha, ← Int.natCast_ediv, Int.toNat_natCast, Int.toNat_natCast]

/-- `0 ≤ shr a 1` for `0 ≤ a`: the countdown stays nonneg. `@[simp]`
    so `simp_all` discharges the `shr_toNat` side condition in
    decrease goals. -/
@[simp] theorem shr_nonneg (a : Int) (h : 0 ≤ a) : 0 ≤ shr a 1 := by
  unfold shr
  simp only [show (0 : Int) ≤ 1 by decide, ite_true]
  have h1 : (1 : Int).toNat = 1 := rfl
  rw [h1]
  exact Int.le_shiftRight_of_nonneg h

/-- `tdiv a 10` on `toNat` is `a.toNat / 10` for `0 ≤ a` (program
    `10 /` meets spec `n/10`). The `tdiv = ediv` bridge (`tmod10` +
    the `emod_add_mul_ediv` roundtrip, then `natCast_ediv`) is inlined
    as `have`s: no file-local `Eq` lemma mentions bare `tdiv`, so
    `tryArithUnfold` cannot rewrite program `tdiv` terms to ediv `/`
    and break the `floor_log10_step` match in the induction closer.
    Axioms: standard only. -/
@[simp] theorem tdiv10_toNat (a : Int) (h : 0 ≤ a) :
    (tdiv a 10).toNat = a.toNat / 10 := by
  have tmod10 : tmod a 10 = a % 10 := by
    unfold tmod
    have hn : ¬ a < 0 := by omega
    simp only [hn, ite_false]
    have ha : ((a.natAbs : Nat) : Int) = a := Int.natAbs_of_nonneg h
    have h10 : (10 : Int).natAbs = 10 := rfl
    rw [h10]
    have hcast : ((Nat.mod a.natAbs 10 : Nat) : Int)
        = ((a.natAbs : Int) % ((10 : Nat) : Int)) := by
      show ((a.natAbs % 10 : Nat) : Int) = _
      rw [Int.natCast_emod]
    rw [hcast, ha]
    norm_cast
  have tdiv10 : tdiv a 10 = a / 10 := by
    unfold tdiv
    simp only [show (10 : Int) ≠ 0 by decide, ite_false]
    rw [tmod10]
    have hround : a % 10 + 10 * (a / 10) = a := Int.emod_add_mul_ediv a 10
    have hsub : a - a % 10 = 10 * (a / 10) := by omega
    rw [hsub, Int.mul_comm]
    exact Int.mul_ediv_cancel _ (by decide : (10 : Int) ≠ 0)
  rw [tdiv10]
  have ha : a = (a.toNat : Int) := (Int.toNat_of_nonneg h).symm
  rw [ha]
  have h10 : (10 : Int) = ((10 : Nat) : Int) := by norm_cast
  rw [h10, ← Int.natCast_ediv, Int.toNat_natCast, Int.toNat_natCast]

/-- `0 ≤ tdiv a 10` for `0 ≤ a`: the countdown stays nonneg. `@[simp]`
    so `simp_all` discharges the `tdiv10_toNat` side condition.
    Same inlined bridge as `tdiv10_toNat` (see above). -/
@[simp] theorem tdiv10_nonneg (a : Int) (h : 0 ≤ a) : 0 ≤ tdiv a 10 := by
  have tmod10 : tmod a 10 = a % 10 := by
    unfold tmod
    have hn : ¬ a < 0 := by omega
    simp only [hn, ite_false]
    have ha : ((a.natAbs : Nat) : Int) = a := Int.natAbs_of_nonneg h
    have h10 : (10 : Int).natAbs = 10 := rfl
    rw [h10]
    have hcast : ((Nat.mod a.natAbs 10 : Nat) : Int)
        = ((a.natAbs : Int) % ((10 : Nat) : Int)) := by
      show ((a.natAbs % 10 : Nat) : Int) = _
      rw [Int.natCast_emod]
    rw [hcast, ha]
    norm_cast
  have tdiv10 : tdiv a 10 = a / 10 := by
    unfold tdiv
    simp only [show (10 : Int) ≠ 0 by decide, ite_false]
    rw [tmod10]
    have hround : a % 10 + 10 * (a / 10) = a := Int.emod_add_mul_ediv a 10
    have hsub : a - a % 10 = 10 * (a / 10) := by omega
    rw [hsub, Int.mul_comm]
    exact Int.mul_ediv_cancel _ (by decide : (10 : Int) ≠ 0)
  rw [tdiv10]
  exact Int.ediv_nonneg h (by decide : (0 : Int) ≤ 10)

/-- Decrease for the `ilog` countdown: `tdiv a 10` shrinks `toNat`
    for `10 ≤ a`. Via `tdiv10_toNat` + `Nat.div_lt_self`. -/
theorem tdiv10_toNat_lt (a : Int) (h0 : 0 ≤ a) (h10 : 10 ≤ a) :
    (tdiv a 10).toNat < a.toNat := by
  rw [tdiv10_toNat a h0]
  have hpos : 0 < a.toNat := by omega
  have := Nat.div_lt_self hpos (by decide : 1 < 10)
  omega

/-- Generic log-floor step (direct from `Real.log`, no model): for base
    `b > 1`, reduced argument `q ≥ 1`, and `N` with `b*q ≤ N < b*(q+1)`,
    `⌊log N / log b⌋ = ⌊log q / log b⌋ + 1`. The step is an inequality
    argument, not the identity `log(N/b) = log N - 1` (false in general
    since the division truncates): `b*q ≤ N` gives the lower bound via
    log monotonicity, and `N < b*(q+1)` plus the integrality of `q`
    (`q < b^(k+1)` implies `q+1 ≤ b^(k+1)`) gives the upper bound. -/
theorem floor_log_step_aux (b : ℕ) (hb : 1 < b) (q : ℕ) (hq : 1 ≤ q) (N : ℕ)
    (hlo : b * q ≤ N) (hhi : N < b * (q + 1)) :
    Int.floor (Real.log (N : Real) / Real.log (b : Real))
      = Int.floor (Real.log (q : Real) / Real.log (b : Real)) + 1 := by
  have hbR : (1 : Real) < (b : Real) := by exact_mod_cast hb
  have hbpos : (0 : Real) < (b : Real) := by linarith
  have hbne : (b : Real) ≠ 0 := ne_of_gt hbpos
  have hlb : (0 : Real) < Real.log (b : Real) := Real.log_pos hbR
  have hqR : (1 : Real) ≤ (q : Real) := by exact_mod_cast hq
  have hqpos : (0 : Real) < (q : Real) := by linarith
  have hqne : (q : Real) ≠ 0 := ne_of_gt hqpos
  have hq1pos : (0 : Real) < ((q + 1 : ℕ) : Real) := by
    have h : (0 : ℕ) < q + 1 := by omega
    exact_mod_cast h
  have hq1ne : ((q + 1 : ℕ) : Real) ≠ 0 := ne_of_gt hq1pos
  have hbq : (2 : Real) ≤ ((b * q : ℕ) : Real) := by
    have h2 : (2 : ℕ) ≤ b * q := by
      calc (2 : ℕ) = 2 * 1 := by norm_num
        _ ≤ b * q := Nat.mul_le_mul (by omega : 2 ≤ b) hq
    exact_mod_cast h2
  have hbqpos : (0 : Real) < ((b * q : ℕ) : Real) := by linarith
  have hNge : ((b * q : ℕ) : Real) ≤ (N : Real) := by exact_mod_cast hlo
  have hNpos : (0 : Real) < (N : Real) := by linarith
  have hNlt : (N : Real) < ((b * (q + 1) : ℕ) : Real) := by exact_mod_cast hhi
  set k := Int.floor (Real.log (q : Real) / Real.log (b : Real)) with hk_def
  have hk0 : 0 ≤ k := by
    rw [hk_def]
    exact Int.floor_nonneg.mpr
      (div_nonneg (Real.log_nonneg hqR) (le_of_lt hlb))
  obtain ⟨hkl, hku⟩ := Int.floor_eq_iff.mp hk_def.symm
  have hkn : ((k.toNat : ℕ) : Real) = (k : Real) := by
    have h : (k.toNat : Int) = k := Int.toNat_of_nonneg hk0
    calc ((k.toNat : ℕ) : Real) = ((k.toNat : Int) : Real) := by norm_cast
      _ = (k : Real) := by rw [h]
  have hcast1 : (((k.toNat + 1 : ℕ)) : Real) = (k : Real) + 1 := by
    rw [Nat.cast_add, Nat.cast_one, hkn]
  have hlogN_lo : Real.log (b : Real) + Real.log (q : Real) ≤ Real.log (N : Real) := by
    have hmul : Real.log (((b * q : ℕ) : Real))
        = Real.log (b : Real) + Real.log (q : Real) := by
      rw [Nat.cast_mul]
      exact Real.log_mul hbne hqne
    have hle : Real.log (((b * q : ℕ) : Real)) ≤ Real.log (N : Real) :=
      Real.log_le_log hbqpos hNge
    rw [hmul] at hle
    exact hle
  have hlo_ratio : (k : Real) + 1 ≤ Real.log (N : Real) / Real.log (b : Real) := by
    rw [le_div_iff₀ hlb]
    have hklog : (k : Real) * Real.log (b : Real) ≤ Real.log (q : Real) := by
      rw [← le_div_iff₀ hlb]
      exact hkl
    have h2 : ((k : Real) + 1) * Real.log (b : Real)
        = (k : Real) * Real.log (b : Real) + Real.log (b : Real) := by ring
    rw [h2]
    linarith [hlogN_lo, hklog]
  have hqpow : q + 1 ≤ b ^ (k.toNat + 1) := by
    have hlogq : Real.log (q : Real) < ((k : Real) + 1) * Real.log (b : Real) := by
      rw [← div_lt_iff₀ hlb]
      exact hku
    have hpow : Real.log ((b : Real) ^ (k.toNat + 1))
        = ((k : Real) + 1) * Real.log (b : Real) := by
      rw [Real.log_pow, hcast1]
    have hlt : (q : Real) < (b : Real) ^ (k.toNat + 1) := by
      have hpos : (0 : Real) < (b : Real) ^ (k.toNat + 1) := pow_pos hbpos _
      have h2 : Real.log (q : Real) < Real.log ((b : Real) ^ (k.toNat + 1)) := by
        rw [hpow]
        exact hlogq
      exact (Real.log_lt_log_iff hqpos hpos).mp h2
    have hltN : q < b ^ (k.toNat + 1) := by
      have h2 : (q : Real) < ((b ^ (k.toNat + 1) : ℕ) : Real) := by
        push_cast
        exact hlt
      exact_mod_cast h2
    omega
  have hlogq1 : Real.log ((q + 1 : ℕ) : Real)
      ≤ ((k : Real) + 1) * Real.log (b : Real) := by
    have hle : Real.log ((q + 1 : ℕ) : Real)
        ≤ Real.log (((b ^ (k.toNat + 1) : ℕ)) : Real) := by
      apply Real.log_le_log hq1pos
      exact_mod_cast hqpow
    have hpow2 : Real.log (((b ^ (k.toNat + 1) : ℕ)) : Real)
        = ((k : Real) + 1) * Real.log (b : Real) := by
      rw [Nat.cast_pow, Real.log_pow, hcast1]
    rw [hpow2] at hle
    exact hle
  have hlogN_hi : Real.log (N : Real)
      < Real.log (b : Real) + Real.log ((q + 1 : ℕ) : Real) := by
    have hmul : Real.log (((b * (q + 1) : ℕ) : Real))
        = Real.log (b : Real) + Real.log ((q + 1 : ℕ) : Real) := by
      rw [Nat.cast_mul]
      exact Real.log_mul hbne hq1ne
    have hlt : Real.log (N : Real) < Real.log (((b * (q + 1) : ℕ) : Real)) :=
      Real.log_lt_log hNpos hNlt
    rw [hmul] at hlt
    exact hlt
  have hhi_ratio : Real.log (N : Real) / Real.log (b : Real) < (k : Real) + 2 := by
    rw [div_lt_iff₀ hlb]
    have h2 : ((k : Real) + 2) * Real.log (b : Real)
        = Real.log (b : Real) + ((k : Real) + 1) * Real.log (b : Real) := by ring
    rw [h2]
    linarith [hlogN_hi, hlogq1]
  rw [Int.floor_eq_iff]
  constructor
  · have h1 : (((k + 1 : Int)) : Real) = (k : Real) + 1 := by
      simp only [Int.cast_add, Int.cast_one]
    rw [h1]
    exact hlo_ratio
  · have h2 : (((k + 1 : Int)) : Real) + 1 = (k : Real) + 2 := by
      simp only [Int.cast_add, Int.cast_one]
      ring
    rw [h2]
    exact hhi_ratio

/-- Floor base mirror for `ilb`, proven directly from `Real.log` (no model):
    `⌊log2 N⌋₀ = 0` for `0 ≤ N ≤ 1` (so `N = 0` or `1`, both give `log2 = 0`).
    Stated with `N ≤ 1` (equivalent to `N < 2` for `Int`) so the `simp_all`
    closer discharges it by assumption from the induction else-branch
    hypothesis `¬ 1 < N` (normalized by `not_lt`). -/
@[simp] theorem floor_log2_base (N : Int) (h0 : 0 ≤ N) (h : N ≤ 1) :
    Fbm.floor (Fbm.log2 N) = 0 := by
  have hN01 : N = 0 ∨ N = 1 := by omega
  rcases hN01 with rfl | rfl
  · unfold Fbm.log2 Fbm.floor
    simp [Real.log_zero]
  · unfold Fbm.log2 Fbm.floor
    simp [Real.log_one]

/-- Floor step mirror for `ilb`, proven directly via `floor_log_step_aux`:
    `⌊log2 N⌋₀ = ⌊log2 (N >> 1)⌋₀ + 1` for `1 < N`. -/
@[simp] theorem floor_log2_step (N : Int) (h0 : 0 ≤ N) (h : 1 < N) :
    Fbm.floor (Fbm.log2 N) = Fbm.floor (Fbm.log2 (shr N 1)) + 1 := by
  set q := (shr N 1).toNat with hq_def
  have hq_eq : q = N.toNat / 2 := by rw [hq_def, shr_toNat N h0]
  have hq1 : 1 ≤ q := by rw [hq_eq]; omega
  have hlo : 2 * q ≤ N.toNat := by rw [hq_eq]; omega
  have hhi : N.toNat < 2 * (q + 1) := by rw [hq_eq]; omega
  have hstep := floor_log_step_aux 2 (by decide) q hq1 N.toNat hlo hhi
  have hNreal : (N.toNat : Real) = (N : Real) := by
    have h : ((N.toNat : Int)) = N := Int.toNat_of_nonneg h0
    calc (N.toNat : Real) = (((N.toNat : Int)) : Real) := (Int.cast_natCast _).symm
      _ = (N : Real) := by rw [h]
  have hqreal : ((shr N 1 : Int) : Real) = (q : Real) := by
    have h1 : (shr N 1 : Int) = (q : Int) := by
      rw [← Int.toNat_of_nonneg (shr_nonneg N h0), hq_def]
    rw [h1]
    norm_cast
  have hlog2_nonneg : (0 : Real) ≤ Fbm.log2 N := by
    unfold Fbm.log2
    have h1R : (1 : Real) ≤ (N : Real) := by exact_mod_cast (by omega : 1 ≤ N)
    exact div_nonneg (Real.log_nonneg h1R) (le_of_lt (Real.log_pos (by norm_num)))
  have hlog2s_nonneg : (0 : Real) ≤ Fbm.log2 (shr N 1) := by
    unfold Fbm.log2
    have h1R : (1 : Real) ≤ ((shr N 1 : Int) : Real) := by
      rw [hqreal]
      exact_mod_cast hq1
    exact div_nonneg (Real.log_nonneg h1R) (le_of_lt (Real.log_pos (by norm_num)))
  have hf1 : Fbm.floor (Fbm.log2 N) = Int.floor (Fbm.log2 N) := by
    simp [Fbm.floor, hlog2_nonneg]
  have hf2 : Fbm.floor (Fbm.log2 (shr N 1)) = Int.floor (Fbm.log2 (shr N 1)) := by
    simp [Fbm.floor, hlog2s_nonneg]
  rw [hf1, hf2]
  unfold Fbm.log2
  rw [← hNreal, hqreal]
  simpa only [Nat.cast_ofNat] using hstep

/-- Floor base mirror for `ilog`, proven directly from `Real.log` (no model):
    `⌊log10 N⌋₀ = 0` for `0 ≤ N < 10`. -/
@[simp] theorem floor_log10_base (N : Int) (h0 : 0 ≤ N) (h : N < 10) :
    Fbm.floor (Fbm.log10 N) = 0 := by
  by_cases hN0 : N = 0
  · subst hN0
    unfold Fbm.log10 Fbm.floor
    simp [Real.log_zero]
  · have h1le : 1 ≤ N := by omega
    have hNpos : (0 : Real) < (N : Real) := by
      have hpos : (0 : Int) < N := by omega
      exact_mod_cast hpos
    have h1R : (1 : Real) ≤ (N : Real) := by exact_mod_cast h1le
    have h10R : (N : Real) < 10 := by exact_mod_cast h
    have hlogN_nonneg : (0 : Real) ≤ Real.log (N : Real) := Real.log_nonneg h1R
    have hL10 : (0 : Real) < Real.log 10 := Real.log_pos (by norm_num)
    have hlt : Real.log (N : Real) < Real.log 10 :=
      (Real.log_lt_log_iff hNpos (by norm_num)).mpr h10R
    have hlog10_nonneg : (0 : Real) ≤ Fbm.log10 N := by
      unfold Fbm.log10
      exact div_nonneg hlogN_nonneg (le_of_lt hL10)
    have hlog10_lt1 : Fbm.log10 N < 1 := by
      unfold Fbm.log10
      rw [div_lt_one hL10]
      exact hlt
    have hfloor : Fbm.floor (Fbm.log10 N) = Int.floor (Fbm.log10 N) := by
      simp [Fbm.floor, hlog10_nonneg]
    rw [hfloor, Int.floor_eq_iff]
    refine ⟨?_, ?_⟩
    · simpa using hlog10_nonneg
    · simpa using hlog10_lt1

/-- Floor step mirror for `ilog`, proven directly via `floor_log_step_aux`:
    `⌊log10 N⌋₀ = ⌊log10 (N / 10)⌋₀ + 1` for `10 ≤ N`. -/
@[simp] theorem floor_log10_step (N : Int) (h0 : 0 ≤ N) (h : 10 ≤ N) :
    Fbm.floor (Fbm.log10 N) = Fbm.floor (Fbm.log10 (tdiv N 10)) + 1 := by
  set q := (tdiv N 10).toNat with hq_def
  have hq_eq : q = N.toNat / 10 := by rw [hq_def, tdiv10_toNat N h0]
  have hq1 : 1 ≤ q := by rw [hq_eq]; omega
  have hlo : 10 * q ≤ N.toNat := by rw [hq_eq]; omega
  have hhi : N.toNat < 10 * (q + 1) := by rw [hq_eq]; omega
  have hstep := floor_log_step_aux 10 (by decide) q hq1 N.toNat hlo hhi
  have hNreal : (N.toNat : Real) = (N : Real) := by
    have h : ((N.toNat : Int)) = N := Int.toNat_of_nonneg h0
    calc (N.toNat : Real) = (((N.toNat : Int)) : Real) := (Int.cast_natCast _).symm
      _ = (N : Real) := by rw [h]
  have hqreal : ((tdiv N 10 : Int) : Real) = (q : Real) := by
    have h1 : (tdiv N 10 : Int) = (q : Int) := by
      rw [← Int.toNat_of_nonneg (tdiv10_nonneg N h0), hq_def]
    rw [h1]
    norm_cast
  have hlog10_nonneg : (0 : Real) ≤ Fbm.log10 N := by
    unfold Fbm.log10
    have h1R : (1 : Real) ≤ (N : Real) := by exact_mod_cast (by omega : 1 ≤ N)
    exact div_nonneg (Real.log_nonneg h1R) (le_of_lt (Real.log_pos (by norm_num)))
  have hlog10s_nonneg : (0 : Real) ≤ Fbm.log10 (tdiv N 10) := by
    unfold Fbm.log10
    have h1R : (1 : Real) ≤ ((tdiv N 10 : Int) : Real) := by
      rw [hqreal]
      exact_mod_cast hq1
    exact div_nonneg (Real.log_nonneg h1R) (le_of_lt (Real.log_pos (by norm_num)))
  have hf1 : Fbm.floor (Fbm.log10 N) = Int.floor (Fbm.log10 N) := by
    simp [Fbm.floor, hlog10_nonneg]
  have hf2 : Fbm.floor (Fbm.log10 (tdiv N 10)) = Int.floor (Fbm.log10 (tdiv N 10)) := by
    simp [Fbm.floor, hlog10s_nonneg]
  rw [hf1, hf2]
  unfold Fbm.log10
  rw [← hNreal, hqreal]
  simpa only [Nat.cast_ofNat] using hstep

/- Generic arithmetic helpers moved here 2026-12-13 (sweep of `@lean`
   blocks in `ff/lib`): each was stated in one file's `@lean` block but
   mentions no word, `Prog`, or file constant from that file. They sit
   OUTSIDE `namespace Fbm` so the bare names resolve unchanged in
   generated files (header: `import Fbm.Arith` + `open scoped Fbm`).
   `sub2_toNat`/`sub2_toNat_lt` came from `atan-core.ffp`;
   `cube_mono`, `floor_real_*`, `tdiv_eq_ediv` from `cbrt.ffp`;
   `int_abs_cast_natAbs` from `exp.ffp`. (`shl_one_pow`/`sq_step_nat`
   moved here briefly 2026-12-13, then returned to `exp.ffp`:
   `tryArithUnfold` only picks up file-local `Eq` helpers.) -/

/-- `(a - 2).toNat = a.toNat - 2` for `0 < a`. -/
theorem sub2_toNat (a : Int) (h : 0 < a) : (a - 2).toNat = a.toNat - 2 := by
  have h0 : 0 ≤ a := by omega
  have ha : a = ((a.toNat : Nat) : Int) := (Int.toNat_of_nonneg h0).symm
  have h2 : (2 : Int) = ((2 : Nat) : Int) := by norm_cast
  rw [ha, h2, Int.toNat_sub, Int.toNat_natCast]

/-- `(a - 2).toNat < a.toNat` for `0 < a` (stated against `m = a.toNat`). -/
theorem sub2_toNat_lt (a : Int) (h : 0 < a) (m : Nat)
    (e : a.toNat = m) : (a - 2).toNat < m := by
  have h1 := sub2_toNat a h
  omega

/-- Cubing is monotone on nonneg `Int`. -/
theorem cube_mono {a b : Int} (ha : 0 ≤ a) (hab : a ≤ b) : a ^ 3 ≤ b ^ 3 := by
  nlinarith [hab, ha, mul_nonneg ha ha,
    mul_nonneg ha (show (0 : Int) ≤ b - a by omega),
    mul_nonneg (show (0 : Int) ≤ b - a by omega) (show (0 : Int) ≤ b - a by omega)]

/-- `Fbm.floor` of the `Real` literals `1`, `-1`, `0` (`floor_intCast`
    does not match a `Real` literal argument). -/
@[simp] theorem floor_real_one : Fbm.floor (1 : Real) = 1 := by
  simpa using Fbm.floor_intCast (1 : Int)
@[simp] theorem floor_real_neg_one : Fbm.floor (-1 : Real) = -1 := by
  simpa using Fbm.floor_intCast (-1 : Int)
@[simp] theorem floor_real_zero : Fbm.floor (0 : Real) = 0 := by
  simpa using Fbm.floor_intCast (0 : Int)

/-- `tdiv` is Euclidean division for a nonneg numerator and a positive
    denominator. -/
theorem tdiv_eq_ediv {a b : Int} (ha : 0 ≤ a) (hb : 0 < b) : tdiv a b = a / b := by
  have tmod_eq : tmod a b = a % b := by
    unfold tmod
    have hn : ¬ a < 0 := by omega
    simp only [hn, ite_false]
    have ha' : ((a.natAbs : Nat) : Int) = a := Int.natAbs_of_nonneg ha
    have hb' : ((b.natAbs : Nat) : Int) = b := Int.natAbs_of_nonneg (le_of_lt hb)
    show ((a.natAbs % b.natAbs : Nat) : Int) = a % b
    rw [Int.natCast_emod, ha', hb']
  unfold tdiv
  simp only [show b ≠ 0 by omega, ite_false]
  rw [tmod_eq]
  have hround : a % b + b * (a / b) = a := Int.emod_add_mul_ediv a b
  have hsub : a - a % b = b * (a / b) := by omega
  rw [hsub, Int.mul_comm]
  exact Int.mul_ediv_cancel _ (by omega : b ≠ 0)

/-- The absolute value of an integer cast to `Real` is its `natAbs`. -/
theorem int_abs_cast_natAbs (X : Int) : |(X : Real)| = (X.natAbs : Real) := by
  cases X with
  | ofNat n => simp
  | negSucc n =>
    have h1 : ((Int.negSucc n : Int) : Real) = -((n:Real) + 1) := by push_cast; ring
    have h2 : (Int.negSucc n).natAbs = n + 1 := rfl
    rw [h1, h2, abs_neg]
    push_cast
    apply abs_of_nonneg
    positivity
