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
import Mathlib.Computability.Ackermann

/- `Fbm`-scoped spec helper(s). The namespace exists so generated
   files can `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
   The `⌊e⌋₀` truncation notation and its `Fbm.floor` target live
   here (moved from `sqrt.ffp`'s `@lean` block 2026-11-30: generic
   math belongs here, sqrt-specific defs stay with sqrt). Bare
   `⌊e⌋` (floor toward -inf) is reserved. -/
/-- Truncation at spec level: takes the toward-zero truncation of
    a Real spec value to `Int` (floor of the magnitude, sign applied
    after: `⌊r⌋₀ = ⌊r⌋` for `0 ≤ r`, `-⌊-r⌋` otherwise). The real
    transcendental spec functions (`exp`, `cosh`, `sinh`, `atan`,
    `atanh`, `ln`, `log10`) are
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

/-- Least common multiple on Int (F♭m `lcm(A,B)` in effects).
    Positive least common multiple via the gcd product formula
    |A*B/gcd(A,B)|; gcd divides B so the truncating division is exact.
    Not `@[simp]`: opaque spec function for proved lemmas. -/
def lcm (a b : Int) : Int := |a * tdiv b (gcd a b)|

/-- Knuth tetration on `Nat` (`A^^B` model): height-0 tower is 1 and
    `A^^(B+1) = A ^ (A^^B)`. Right-associated, matching interpreter grid. -/
def tetrationNat : Nat → Nat → Nat
  | _, 0 => 1
  | a, b + 1 => a ^ tetrationNat a b

/-- Knuth pentation on `Nat` (`A^^^B` model): height-0 is 1 and
    `A^^^(B+1) = A^^(A^^^B)`. -/
def pentationNat : Nat → Nat → Nat
  | _, 0 => 1
  | a, b + 1 => tetrationNat a (pentationNat a b)

/-- Buck's finite-row dispatch on `Nat`, matching `__F` inside its
    stated domain `m <= 5`. Outside rows are junk; the effect requires
    excludes them. -/
def buckFNat : Nat → Nat → Nat
  | 0, n => n + 1
  | 1, n => n + 2
  | 2, n => 2 * n
  | 3, n => 2 ^ n
  | 4, n => tetrationNat 2 n
  | 5, n => pentationNat 2 n
  | _, _ => 0

/-- Knuth tetration on `Int`; outside `0 <= A ∧ 0 <= B` the model is
    junk 0 because the effect requires excludes that domain. -/
def tetration (a b : Int) : Int :=
  if 0 ≤ a ∧ 0 ≤ b then (tetrationNat a.toNat b.toNat : Int) else 0

/-- Knuth pentation on `Int`; outside domain junk 0. -/
def pentation (a b : Int) : Int :=
  if 0 ≤ a ∧ 0 ≤ b then (pentationNat a.toNat b.toNat : Int) else 0

/-- Buck finite rows on `Int`, domain `0 <= M ∧ M <= 5 ∧ 0 <= N`; junk 0 outside. -/
def buckF (m n : Int) : Int :=
  if 0 ≤ m ∧ m ≤ 5 ∧ 0 ≤ n then (buckFNat m.toNat n.toNat : Int) else 0

/-- Mathlib Ackermann on `Int`; domain `0 <= M ∧ 0 <= N`, junk 0 outside. -/
def mathlibAck (m n : Int) : Int :=
  if 0 ≤ m ∧ 0 ≤ n then (_root_.ack m.toNat n.toNat : Int) else 0

/-- Public Ackermann model: same Mathlib function. -/
def ack (m n : Int) : Int := mathlibAck m n

@[simp] theorem tetration_zero_right (a : Int) (h : 0 ≤ a) : Fbm.tetration a 0 = 1 := by
  unfold Fbm.tetration
  rw [if_pos (by omega)]
  simp [tetrationNat]

@[simp] theorem pentation_zero_right (a : Int) (h : 0 ≤ a) : Fbm.pentation a 0 = 1 := by
  unfold Fbm.pentation
  rw [if_pos (by omega)]
  simp [pentationNat]

theorem tetration_nonneg (a b : Int) (ha : 0 ≤ a) (hb : 0 ≤ b) :
    Fbm.tetration a b = (tetrationNat a.toNat b.toNat : Int) := by
  unfold Fbm.tetration
  rw [if_pos (by omega)]

theorem pentation_nonneg (a b : Int) (ha : 0 ≤ a) (hb : 0 ≤ b) :
    Fbm.pentation a b = (pentationNat a.toNat b.toNat : Int) := by
  unfold Fbm.pentation
  rw [if_pos (by omega)]

theorem tetNat_pos (k : Nat) : 3 <= tetrationNat 2 (k + 3) := by
  induction k with
  | zero => simp [tetrationNat]
  | succ k ih =>
      have hdef : tetrationNat 2 (k + 3 + 1) = 2 ^ tetrationNat 2 (k + 3) := by simp [tetrationNat]
      rw [hdef]
      exact Nat.le_trans ih (tetrationNat 2 (k + 3)).lt_two_pow_self.le

theorem ack_four_closed (n : Nat) : _root_.ack 4 n = tetrationNat 2 (n + 3) - 3 := by
  induction n with
  | zero => simp [_root_.ack, tetrationNat]
  | succ k ih =>
      rw [_root_.ack_succ_succ, _root_.ack_three, ih]
      have hp := tetNat_pos k
      have heq : k + 1 + 3 = k + 3 + 1 := by omega
      have hdef : tetrationNat 2 (k + 3 + 1) = 2 ^ tetrationNat 2 (k + 3) := by simp [tetrationNat]
      have hexp : tetrationNat 2 (k + 3) - 3 + 3 = tetrationNat 2 (k + 3) := by omega
      rw [heq, hdef, hexp]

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
    design.md §2.1). Ratio inputs take the ratio directly: `atan(U / V)` is real division
    with `Int` operands coerced to `Real`; division by zero is Real's junk value (`0`) and
    the words' zero/denominator dispatch (`__den_zero`, `_atan__scaled`
    etc.) is stated separately at the effect level. Zero property axioms
    had accumulated against the placeholders these replace (all
    transcendental words are `@by-axiom` at the effect level), so task
    4.1 has nothing to discharge until proofs need properties. -/
noncomputable def exp (x : Int) : Real := Real.exp (x : Real)
noncomputable def cosh (x : Int) : Real := Real.cosh (x : Real)
noncomputable def sinh (x : Int) : Real := Real.sinh (x : Real)
noncomputable def atan (x : Real) : Real := Real.arctan x
noncomputable def atanh (x : Real) : Real := Real.artanh x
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

section GeneralMathHelpers
open scoped Fbm

/- Horner-series model functions and Taylor partial-sum identities
   (moved from `exp.ffp`). `hornerQ_step`/`hornerP_step` remain local
   to `exp.ffp` because `tryArithUnfold` only collects file-local `Eq`
   lemmas. -/
def hornerQNat (V Q : Int) : Nat → Int
  | 0 => Q
  | n + 1 => hornerQNat V (V * ((n + 1 : Nat) : Int) * Q) n

def hornerQ (V Q : Int) (N : Int) : Int := hornerQNat V Q N.toNat

def hornerPNat (U V P Q : Int) : Nat → Int
  | 0 => P
  | n + 1 => hornerPNat U V (V * ((n + 1 : Nat) : Int) * Q + U * P) (V * ((n + 1 : Nat) : Int) * Q) n

def hornerP (U V P Q : Int) (N : Int) : Int := hornerPNat U V P Q N.toNat

theorem hornerQNat_succ (V Q : Int) (n : Nat) :
    hornerQNat V Q (n + 1) = hornerQNat V (V * ((n + 1 : Nat) : Int) * Q) n := rfl

theorem hornerPNat_succ (U V P Q : Int) (n : Nat) :
    hornerPNat U V P Q (n + 1) = hornerPNat U V (V * ((n + 1 : Nat) : Int) * Q + U * P) (V * ((n + 1 : Nat) : Int) * Q) n := rfl

/-- Closed form for `hornerQNat` (Nat-factorial form):
    `hornerQNat V Q n = Q * V^n * n!` (so `hornerQ V Q N = Q * V^N.toNat * (N.toNat)!`). -/
theorem hornerQNat_closed (V Q : Int) (n : Nat) :
    hornerQNat V Q n = Q * V ^ n * (Nat.factorial n : Int) := by
  induction n generalizing Q with
  | zero => simp [hornerQNat]
  | succ k ih =>
    rw [hornerQNat_succ, ih, Nat.factorial_succ, pow_succ]
    push_cast
    ring

/-- Closed form for `hornerQ` at `Q = 1` (with effective count `N.toNat`, so negative `N` yields `1`). -/
theorem hornerQ_1 (V : Int) (N : Int) :
    hornerQ V 1 N = V ^ N.toNat * (Nat.factorial N.toNat : Int) := by
  show hornerQNat V 1 N.toNat = _
  rw [hornerQNat_closed]
  simp

/-- Ratio identity for `hornerPNat` (Nat-level, Finset form): the Horner
    loop's `P` is `U^n * P + Q * Σ_{j<n} U^j * V^(n-j) * (n!/j!)`. -/
theorem hornerPNat_ratio (U V P Q : Int) (n : Nat) :
    hornerPNat U V P Q n
      = U ^ n * P + Q * ∑ j ∈ Finset.range n,
          (U ^ j * V ^ (n - j) * ((Nat.factorial n / Nat.factorial j : Nat) : Int)) := by
  induction n generalizing P Q with
  | zero => simp [hornerPNat]
  | succ k ih =>
    rw [hornerPNat_succ, ih, Finset.sum_range_succ]
    have hfact : ∀ j : Nat, j ≤ k →
        Nat.factorial (k + 1) / Nat.factorial j
          = (k + 1) * (Nat.factorial k / Nat.factorial j) := by
      intro j hj
      have hdvd := Nat.factorial_dvd_factorial hj
      have h2 : Nat.factorial (k + 1)
          = ((k + 1) * (Nat.factorial k / Nat.factorial j)) * Nat.factorial j := by
        calc Nat.factorial (k + 1) = (k + 1) * Nat.factorial k := Nat.factorial_succ k
          _ = (k + 1) * ((Nat.factorial k / Nat.factorial j) * Nat.factorial j) := by rw [Nat.div_mul_cancel hdvd]
          _ = ((k + 1) * (Nat.factorial k / Nat.factorial j)) * Nat.factorial j := by ring
      rw [h2]
      exact Nat.mul_div_left _ (Nat.factorial_pos j)
    have hsum : ∑ j ∈ Finset.range k,
          (U ^ j * V ^ (k + 1 - j) * ((Nat.factorial (k + 1) / Nat.factorial j : Nat) : Int))
        = V * ((k + 1 : Nat) : Int) * ∑ j ∈ Finset.range k,
          (U ^ j * V ^ (k - j) * ((Nat.factorial k / Nat.factorial j : Nat) : Int)) := by
      rw [Finset.mul_sum]
      apply Finset.sum_congr rfl
      intro j hj
      have hjk : j ≤ k := le_of_lt (Finset.mem_range.mp hj)
      have hV : V ^ (k + 1 - j) = V * V ^ (k - j) := by
        rw [show k + 1 - j = (k - j) + 1 by omega, pow_succ]; ring
      rw [hfact j hjk, hV]
      push_cast
      ring
    have hk1 : Nat.factorial (k + 1) / Nat.factorial k = k + 1 := by
      rw [Nat.factorial_succ]; exact Nat.mul_div_left _ (Nat.factorial_pos k)
    rw [hsum, show k + 1 - k = 1 by omega, pow_one, hk1, pow_succ]
    push_cast
    ring

/-- Taylor partial-sum numerator at `P = Q = 1` (with effective count `N.toNat`). -/
theorem hornerP_11 (U V : Int) (N : Int) :
    hornerP U V 1 1 N
      = ∑ j ∈ Finset.range (N.toNat + 1),
          (U ^ j * V ^ (N.toNat - j) * ((Nat.factorial N.toNat / Nat.factorial j : Nat) : Int)) := by
  have hn1 : Nat.factorial N.toNat / Nat.factorial N.toNat = 1 :=
    Nat.div_self (Nat.factorial_pos N.toNat)
  show hornerPNat U V 1 1 N.toNat = _
  rw [Finset.sum_range_succ, hornerPNat_ratio, show N.toNat - N.toNat = 0 by omega, pow_zero, hn1]
  simp only [mul_one, one_mul]
  ring

/-- Real partial-sum identity: the Horner ratio is the Taylor partial
    sum `Σ_{j≤N.toNat} (U/V)^j / j!` (using `N.toNat`, so negative `N` sums to `1`). -/
theorem horner_ratio_real (U V : Int) (hV : (V : Real) ≠ 0) (N : Int) :
    (hornerP U V 1 1 N : Real) / (hornerQ V 1 N : Real)
      = ∑ j ∈ Finset.range (N.toNat + 1),
          ((U : Real) / (V : Real)) ^ j / (Nat.factorial j : Real) := by
  set n := N.toNat
  have hQ : (hornerQ V 1 N : Real) = (V : Real) ^ n * (Nat.factorial n : Real) := by
    rw [hornerQ_1]; push_cast; ring
  have hPint := hornerP_11 U V N
  have hP : (hornerP U V 1 1 N : Real)
      = ∑ j ∈ Finset.range (n + 1),
          ((U : Real) ^ j * (V : Real) ^ (n - j)
            * ((Nat.factorial n / Nat.factorial j : Nat) : Real)) := by
    rw [show ((hornerP U V 1 1 N : Int) : Real) = ((∑ j ∈ Finset.range (n + 1), (U ^ j * V ^ (n - j) * ((Nat.factorial n / Nat.factorial j : Nat) : Int)) : Int) : Real) by rw [hPint]]
    simp only [Int.cast_sum, Int.cast_mul, Int.cast_pow, Int.cast_natCast]
  rw [hP, hQ, div_eq_mul_inv, Finset.sum_mul]
  apply Finset.sum_congr rfl
  intro j hj
  have hjle : j ≤ n := Nat.lt_succ_iff.mp (Finset.mem_range.mp hj)
  have hfact : ((Nat.factorial n / Nat.factorial j : Nat) : Real) * (Nat.factorial j : Real)
      = (Nat.factorial n : Real) := by
    exact_mod_cast Nat.div_mul_cancel (Nat.factorial_dvd_factorial hjle)
  have hjne : (Nat.factorial j : Real) ≠ 0 := by exact_mod_cast Nat.factorial_ne_zero j
  have hVn : (V : Real) ^ n ≠ 0 := pow_ne_zero n hV
  rw [div_eq_mul_inv]
  field_simp
  rw [div_pow, ← mul_div_assoc, eq_div_iff (pow_ne_zero j hV)]
  have eV : (V : Real) ^ (n - j) * (V : Real) ^ j = (V : Real) ^ n := by
    rw [← pow_add, Nat.sub_add_cancel hjle]
  linear_combination (↑U ^ j * ↑n.factorial) * eV
    + (↑V ^ (n - j) * ↑V ^ j * ↑U ^ j) * hfact

/-- `10^K ≤ (K + 1)!` for `22 ≤ K`. -/
theorem factorial_ge_pow10 (K : Nat) (hK : 22 ≤ K) : 10 ^ K ≤ Nat.factorial (K + 1) := by
  induction K, hK using Nat.le_induction with
  | base => decide
  | succ k hk ih =>
    rw [Nat.factorial_succ, pow_succ']
    calc 10 * 10 ^ k ≤ (k + 2) * 10 ^ k := Nat.mul_le_mul_right _ (by omega)
      _ ≤ (k + 2) * Nat.factorial (k + 1) := Nat.mul_le_mul_left _ ih

/-- `Real.exp 1 < 3`. -/
theorem exp_one_lt_three' : Real.exp 1 < 3 := by
  have h := Real.exp_bound (x := (1 : Real)) (by norm_num) (n := 5) (by norm_num)
  have hsum : ∑ m ∈ Finset.range 5, (1 : Real) ^ m / (m.factorial : Real) = 65 / 24 := by
    norm_num [Finset.sum_range_succ]
  rw [hsum] at h
  have h' : Real.exp 1 - 65 / 24 ≤ |Real.exp 1 - 65 / 24| := le_abs_self _
  norm_num at h
  linarith

/-- Bounds on toward-zero truncation `⌊r⌋₀`. -/
theorem trunc_bounds (r : Real) :
    (⌊r⌋₀ : Real) - 1 < r ∧ r < (⌊r⌋₀ : Real) + 1 ∧
      (0 < ⌊r⌋₀ → (⌊r⌋₀ : Real) ≤ r) ∧
      (⌊r⌋₀ < 0 → r ≤ (⌊r⌋₀ : Real)) := by
  unfold Fbm.floor
  by_cases hr : 0 ≤ r
  · rw [ite_eq_left hr]
    refine ⟨?_, Int.lt_floor_add_one r, fun _ => Int.floor_le r, fun h => ?_⟩
    · linarith [Int.floor_le r]
    · have := Int.floor_nonneg.mpr hr; omega
  · have hr' : r < 0 := lt_of_not_ge hr
    rw [ite_eq_right hr]
    have h1 : Int.floor (-r) ≤ -r := Int.floor_le (-r)
    have h2 : -r < Int.floor (-r) + 1 := Int.lt_floor_add_one (-r)
    refine ⟨?_, ?_, fun h => ?_, fun _ => ?_⟩
    · push_cast; linarith
    · push_cast; linarith
    · have := Int.floor_nonneg.mpr (by linarith : 0 ≤ -r); omega
    · push_cast; linarith

/-- Two reals within `< 1` have toward-zero truncations within `≤ 1`. -/
theorem trunc_sub_abs_le_one {a b : Real} (h : |a - b| < 1) :
    |⌊a⌋₀ - ⌊b⌋₀| ≤ 1 := by
  have key : ∀ u v : Real, |u - v| < 1 → ⌊u⌋₀ - ⌊v⌋₀ ≤ 1 := by
    intro u v huv
    by_contra hnot
    have hge : 2 ≤ ⌊u⌋₀ - ⌊v⌋₀ := by omega
    obtain ⟨hu1, _, hu3, _⟩ := trunc_bounds u
    obtain ⟨_, hv2, _, hv4⟩ := trunc_bounds v
    have hgeR : (2 : Real) ≤ (⌊u⌋₀ : Real) - (⌊v⌋₀ : Real) := by exact_mod_cast hge
    have hdiff : (1 : Real) < u - v := by
      by_cases hvpos : 0 ≤ ⌊v⌋₀
      · have := hu3 (by omega); linarith
      · by_cases hunonpos : ⌊u⌋₀ ≤ 0
        · have := hv4 (by omega); linarith
        · have := hu3 (by omega)
          have := hv4 (by omega)
          have : (1 : Real) ≤ (⌊u⌋₀ : Real) := by exact_mod_cast (by omega : 1 ≤ ⌊u⌋₀)
          have : (⌊v⌋₀ : Real) ≤ -1 := by exact_mod_cast (by omega : ⌊v⌋₀ ≤ -1)
          linarith
    linarith [le_abs_self (u - v)]
  rw [abs_le]
  exact ⟨by have := key b a (by rwa [abs_sub_comm]); omega, key a b h⟩

theorem trunc_eq_of_nonneg {r : Real} {q : Int} (hq : 0 ≤ q)
    (h1 : (q : Real) ≤ r) (h2 : r < (q : Real) + 1) :
    ⌊r⌋₀ = q := by
  have hr : 0 ≤ r := le_trans (by exact_mod_cast hq) h1
  unfold Fbm.floor
  rw [ite_eq_left hr, Int.floor_eq_iff]
  exact ⟨h1, h2⟩

theorem trunc_eq_of_nonpos {r : Real} {q : Int} (hq : q ≤ 0)
    (h1 : (q : Real) - 1 < r) (h2 : r ≤ (q : Real)) :
    ⌊r⌋₀ = q := by
  by_cases hr : 0 ≤ r
  · have hq0 : q = 0 := by
      have hqR : (q : Real) ≤ 0 := by exact_mod_cast hq
      exact_mod_cast (by linarith : (q : Real) = 0)
    have hr0 : r = 0 := by rw [hq0] at h2; simp only [Int.cast_zero] at h2; linarith
    rw [hr0, hq0]; simp [Fbm.floor]
  · unfold Fbm.floor
    rw [ite_eq_right hr]
    have hfloor : Int.floor (-r) = -q := by
      rw [Int.floor_eq_iff]
      constructor <;> push_cast <;> linarith
    rw [hfloor, neg_neg]

/-- Sign symmetry of `tdiv` on the numerator for `0 < b`. -/
theorem tdiv_neg_left (a b : Int) (ha : a < 0) (hb : 0 < b) :
    tdiv a b = -tdiv (-a) b := by
  unfold tdiv tmod
  have hb0 : b ≠ 0 := by omega
  have h1 : ¬ (-a < 0) := by omega
  simp only [hb0, ite_false, ha, ite_true, h1, Int.natAbs_neg]
  have hmod : ((Nat.mod a.natAbs b.natAbs : Nat) : Int) = (-a) % b := by
    show ((a.natAbs % b.natAbs : Nat) : Int) = (-a) % b
    rw [Int.natCast_emod, ← Int.natAbs_neg,
      Int.natAbs_of_nonneg (by omega : (0 : Int) ≤ -a),
      Int.natAbs_of_nonneg hb.le]
  have hdvd : b ∣ (-a - ((Nat.mod a.natAbs b.natAbs : Nat) : Int)) := by
    refine ⟨(-a) / b, ?_⟩
    have := Int.mul_ediv_add_emod (-a) b
    rw [hmod]; omega
  rw [show a - -((Nat.mod a.natAbs b.natAbs : Nat) : Int)
      = -(-a - ((Nat.mod a.natAbs b.natAbs : Nat) : Int)) by ring,
    Int.neg_ediv_of_dvd hdvd]

/-- `tdiv a b = ⌊a / b⌋₀` for `0 < b`. -/
theorem tdiv_eq_trunc_div (a b : Int) (hb : 0 < b) :
    tdiv a b = ⌊(a : Real) / (b : Real)⌋₀ := by
  have hbR : (0 : Real) < b := by exact_mod_cast hb
  by_cases ha : 0 ≤ a
  · rw [tdiv_eq_ediv ha hb]
    symm
    apply trunc_eq_of_nonneg (Int.ediv_nonneg ha hb.le)
    · rw [le_div_iff₀ hbR]
      have hR : ((a / b * b : Int) : Real) ≤ (a : Real) := by
        exact_mod_cast Int.ediv_mul_le (b := b) a (by omega)
      push_cast at hR; linarith [hR]
    · rw [div_lt_iff₀ hbR]
      have hR : (a : Real) < (((a / b + 1) * b : Int) : Real) := by
        exact_mod_cast (Int.ediv_lt_iff_lt_mul hb).mp (lt_add_one (a / b))
      push_cast at hR; linarith [hR]
  · have ha' : a < 0 := lt_of_not_ge ha
    rw [tdiv_neg_left a b ha' hb, tdiv_eq_ediv (by omega) hb]
    symm
    apply trunc_eq_of_nonpos (by have := Int.ediv_nonneg (show (0:Int) ≤ -a by omega) hb.le; omega)
    · rw [show ((-(-a / b) : Int) : Real) - 1 = -(((-a / b : Int) : Real) + 1) by push_cast; ring,
          lt_div_iff₀ hbR]
      have hR : ((-a : Int) : Real) < (((-a / b + 1) * b : Int) : Real) := by
        exact_mod_cast (Int.ediv_lt_iff_lt_mul hb).mp (lt_add_one (-a / b))
      push_cast at hR; nlinarith [hR]
    · rw [div_le_iff₀ hbR]
      have hR : (((-a / b) * b : Int) : Real) ≤ ((-a : Int) : Real) := by
        exact_mod_cast Int.ediv_mul_le (b := b) (-a) (by omega)
      push_cast at hR; push_cast; nlinarith [hR]

/-- `tdiv a b = ⌊a / b⌋₀` for every nonzero denominator: the effect
language spells `/` as real division and truncation as `⌊·⌋₀`, so the
primitive's truncating integer division must equal the toward-zero
truncation of the real quotient. -/
@[simp] theorem tdiv_real_floor (a b : Int) :
    tdiv a b = ⌊(a : Real) / (b : Real)⌋₀ := by
  by_cases hbz : b = 0
  · subst hbz
    unfold tdiv
    simp
  · have hb : b ≠ 0 := hbz
    by_cases hbp : 0 < b
    · exact tdiv_eq_trunc_div a b hbp
    · have hbn : b < 0 := by omega
      have ht : tdiv a b = - tdiv a (-b) := by
        have hb0 : b ≠ 0 := by omega
        have hmod : tmod a b = tmod a (-b) := by
          unfold tmod
          simp only [Int.natAbs_neg]
        unfold tdiv
        simp only [hb0, ite_false]
        have hb0n : (-b) ≠ 0 := by omega
        simp only [hb0n, ite_false]
        rw [hmod, Int.ediv_neg]
        ring
      have hs := tdiv_eq_trunc_div a (-b) (by omega : 0 < -b)
      rw [ht, hs]
      have hfn : ∀ r : Real, Fbm.floor (-r) = - Fbm.floor r := by
        intro r
        by_cases hz : r = 0
        · subst hz
          unfold Fbm.floor
          simp
        · unfold Fbm.floor
          by_cases hr : 0 ≤ r
          · have hrp : 0 < r := lt_of_le_of_ne hr (Ne.symm hz)
            have hnn : ¬ (0 ≤ -r) := by linarith
            rw [if_pos hr, if_neg hnn]
            ring
          · have hr' : r < 0 := by linarith
            have hp : 0 ≤ -r := by linarith
            rw [if_neg hr, if_pos hp]
            ring
      have e1 : -⌊((a : Real) / (((-b : Int) : Real)))⌋₀
          = ⌊-((a : Real) / (((-b : Int) : Real)))⌋₀ := (hfn _).symm
      rw [e1]
      have heq : -((a : Real) / (((-b : Int) : Real))) = (a : Real) / (b : Real) := by
        have hbR : (b : Real) ≠ 0 := by exact_mod_cast (by omega : b ≠ 0)
        push_cast
        field_simp
      rw [heq]

/-- `⌊Fbm.log2 |X|⌋₀ = Nat.log2 X.natAbs`. -/
theorem floor_log2_natAbs (X : Int) :
    ⌊Fbm.log2 (X.natAbs : Int)⌋₀ = Nat.log2 X.natAbs := by
  by_cases ha : X.natAbs = 0
  · simp [ha, Fbm.log2, Fbm.floor]
  · have ha1 : 1 ≤ X.natAbs := by omega
    have hpow_le : 2 ^ Nat.log2 X.natAbs ≤ X.natAbs := by
      rw [Nat.log2_eq_log_two]; exact Nat.pow_log_le_self 2 ha
    have hlt_pow : X.natAbs < 2 ^ (Nat.log2 X.natAbs + 1) := by
      rw [Nat.log2_eq_log_two]
      simpa [Nat.succ_eq_add_one] using Nat.lt_pow_succ_log_self (b := 2) (by norm_num) X.natAbs
    have hlog2pos : (0 : Real) < Real.log 2 := Real.log_pos (by norm_num)
    have hlower : (Nat.log2 X.natAbs : Real) ≤ Fbm.log2 (X.natAbs : Int) := by
      unfold Fbm.log2
      rw [le_div_iff₀ hlog2pos]
      have h := Real.log_le_log (by positivity : (0 : Real) < (2 : Real) ^ Nat.log2 X.natAbs)
        (by exact_mod_cast hpow_le : (2 : Real) ^ Nat.log2 X.natAbs ≤ (X.natAbs : Real))
      rw [Real.log_pow] at h
      simp only [Int.cast_natCast] at h ⊢
      linarith [h]
    have hupper : Fbm.log2 (X.natAbs : Int) < (Nat.log2 X.natAbs : Real) + 1 := by
      unfold Fbm.log2
      rw [div_lt_iff₀ hlog2pos]
      have h := Real.log_lt_log (by exact_mod_cast ha1 : (0 : Real) < (X.natAbs : Real))
        (by exact_mod_cast hlt_pow : (X.natAbs : Real) < (2 : Real) ^ (Nat.log2 X.natAbs + 1))
      rw [Real.log_pow] at h
      simp only [Int.cast_natCast] at h ⊢
      push_cast at h; linarith [h]
    unfold Fbm.floor
    rw [ite_eq_left (le_trans (by positivity) hlower), Int.floor_eq_iff]
    exact ⟨by exact_mod_cast hlower, by simp only [Int.cast_natCast]; linarith [hupper]⟩

/- Integer cube-root properties for `Fbm.cbrt` (moved from `cbrt.ffp`). -/
/-- `Fbm.cbrtNatAux` returns a value satisfying the cube-root bounds,
    provided the starting guess is below the root and fuel suffices
    to reach a guess whose cube exceeds `n`. -/
theorem cbrtNatAux_spec (n guess fuel : Nat) (hguess : guess ^ 3 ≤ n)
    (hfuel : n < (guess + fuel + 1) ^ 3) :
    (Fbm.cbrtNatAux n guess fuel) ^ 3 ≤ n ∧
      n < (Fbm.cbrtNatAux n guess fuel + 1) ^ 3 := by
  induction fuel generalizing guess with
  | zero =>
    simp only [Fbm.cbrtNatAux]
    exact ⟨hguess, by simpa using hfuel⟩
  | succ fuel ih =>
    simp only [Fbm.cbrtNatAux]
    by_cases h : (guess + 1) ^ 3 ≤ n
    · simp only [h, if_true]
      apply ih
      · exact h
      · have : guess + 1 + fuel + 1 = guess + (fuel + 1) + 1 := by omega
        rwa [this]
    · simp only [h, if_false]
      push Not at h
      exact ⟨hguess, h⟩

/-- `Fbm.cbrtNat n` is the greatest `r` with `r^3 ≤ n` (lower bound). -/
theorem cbrtNat_cube_le (n : Nat) : (Fbm.cbrtNat n) ^ 3 ≤ n := by
  unfold Fbm.cbrtNat
  have h := cbrtNatAux_spec n 0 n (by simp) (by
    have : (0 + n + 1 : Nat) ^ 3 = (n + 1) ^ 3 := by simp
    rw [this]
    have h1 : n + 1 ≤ (n + 1) ^ 3 := by
      calc n + 1 = (n + 1) ^ 1 := by simp
        _ ≤ (n + 1) ^ 3 := by
          apply Nat.pow_le_pow_right (by omega : 0 < n + 1) (by omega)
    omega)
  exact h.1

/-- `Fbm.cbrtNat n` is the greatest `r` with `r^3 ≤ n` (upper bound). -/
theorem cbrtNat_lt_succ (n : Nat) : n < (Fbm.cbrtNat n + 1) ^ 3 := by
  unfold Fbm.cbrtNat
  have h := cbrtNatAux_spec n 0 n (by simp) (by
    have : (0 + n + 1 : Nat) ^ 3 = (n + 1) ^ 3 := by simp
    rw [this]
    have h1 : n + 1 ≤ (n + 1) ^ 3 := by
      calc n + 1 = (n + 1) ^ 1 := by simp
        _ ≤ (n + 1) ^ 3 := by
          apply Nat.pow_le_pow_right (by omega : 0 < n + 1) (by omega)
    omega)
  exact h.2

/-- `Fbm.cbrtNat n ≥ 1` for `n ≥ 1` (used to show the Newton iterate stays positive). -/
theorem cbrtNat_pos {n : Nat} (hn : 1 ≤ n) : 1 ≤ Fbm.cbrtNat n := by
  by_contra h
  push_neg at h
  have h0 : Fbm.cbrtNat n = 0 := by omega
  have hlt := cbrtNat_lt_succ n
  rw [h0] at hlt
  simp at hlt
  omega

/-- `Fbm.cbrt X` cubed is `≤ X` (for `X ≥ 0`): the lower half of the root characterization. -/
theorem cbrt_cube_le {X : Int} (hX : 0 ≤ X) : (Fbm.cbrt X) ^ 3 ≤ X := by
  have hdef : Fbm.cbrt X = (Fbm.cbrtNat X.toNat : Int) := by
    unfold Fbm.cbrt
    rw [if_pos hX]
  rw [hdef]
  have h := cbrtNat_cube_le X.toNat
  have hX2 : (X.toNat : Int) = X := Int.toNat_of_nonneg hX
  have h' : ((Fbm.cbrtNat X.toNat ^ 3 : Nat) : Int) ≤ (X.toNat : Int) := by
    exact_mod_cast h
  rw [hX2] at h'
  push_cast at h'
  exact h'

/-- `X < (Fbm.cbrt X + 1)^3` (for `X ≥ 0`): the upper half of the root characterization. -/
theorem cbrt_lt_succ_cube {X : Int} (hX : 0 ≤ X) : X < (Fbm.cbrt X + 1) ^ 3 := by
  have hdef : Fbm.cbrt X = (Fbm.cbrtNat X.toNat : Int) := by
    unfold Fbm.cbrt
    rw [if_pos hX]
  rw [hdef]
  have h := cbrtNat_lt_succ X.toNat
  have hX2 : (X.toNat : Int) = X := Int.toNat_of_nonneg hX
  have h' : (X.toNat : Int) < ((Fbm.cbrtNat X.toNat + 1) ^ 3 : Nat) := by
    exact_mod_cast h
  rw [hX2] at h'
  push_cast at h'
  exact h'

/-- `Fbm.cbrt X ≥ 0` for `X ≥ 0`. -/
theorem cbrt_nonneg {X : Int} (hX : 0 ≤ X) : 0 ≤ Fbm.cbrt X := by
  have hdef : Fbm.cbrt X = (Fbm.cbrtNat X.toNat : Int) := by
    unfold Fbm.cbrt
    rw [if_pos hX]
  rw [hdef]
  exact Nat.cast_nonneg _

/-- `Fbm.cbrt X ≤ X / 3` for `X ≥ 3`: the `__cbrtn` starting value is at or
    above the root, so `__loop`'s `cbrt(X) ≤ N` precondition holds there. -/
theorem cbrt_le_div3 {X : Int} (hX : 3 ≤ X) : Fbm.cbrt X ≤ X / 3 := by
  rw [Int.le_ediv_iff_mul_le (by omega : (0 : Int) < 3)]
  have hcube := cbrt_cube_le (by omega : (0 : Int) ≤ X)
  by_cases hr : Fbm.cbrt X ≤ 1
  · have h1 : Fbm.cbrt X * 3 ≤ 3 := by omega
    omega
  · push Not at hr
    have h3 : Fbm.cbrt X * 3 ≤ (Fbm.cbrt X) ^ 3 := by
      nlinarith [hr, cbrt_nonneg (by omega : (0 : Int) ≤ X),
        mul_nonneg (show (0 : Int) ≤ Fbm.cbrt X - 2 by omega)
          (show (0 : Int) ≤ Fbm.cbrt X - 2 by omega)]
    omega

/-- `Fbm.cbrt X ≤ 1` for `0 ≤ X ≤ 2` (the small-`X` `__cbrtn` branch, where the
    starting value is `sgn X = 1`). -/
theorem cbrt_le_one {X : Int} (hX : 0 ≤ X) (hX2 : X ≤ 2) : Fbm.cbrt X ≤ 1 := by
  by_contra hcon
  push Not at hcon
  have h8 : (2 : Int) ^ 3 ≤ (Fbm.cbrt X) ^ 3 :=
    cube_mono (by omega) (by omega : (2 : Int) ≤ Fbm.cbrt X)
  have hle := cbrt_cube_le hX
  omega

/-- `Fbm.cbrt` is odd: `cbrt(-X) = -cbrt(X)`. -/
theorem cbrt_neg {X : Int} : Fbm.cbrt (-X) = -Fbm.cbrt X := by
  unfold Fbm.cbrt
  by_cases h : 0 ≤ X
  · rw [if_pos h]
    by_cases h0 : X = 0
    · subst h0; rfl
    · rw [if_neg (by omega : ¬ (0 : Int) ≤ -X)]
      congr 1
      have e1 : (-X).natAbs = X.natAbs := Int.natAbs_neg X
      have e2 : X.natAbs = X.toNat := by
        apply Nat.cast_injective (R := Int)
        rw [Int.natAbs_of_nonneg h, Int.toNat_of_nonneg h]
      rw [e1, e2]
  · push Not at h
    rw [if_neg (by omega : ¬ (0 : Int) ≤ X), if_pos (by omega : (0 : Int) ≤ -X)]
    congr 1
    have e1 : (-X).toNat = X.natAbs := by
      apply Nat.cast_injective (R := Int)
      rw [Int.toNat_of_nonneg (by omega : (0 : Int) ≤ -X), ← Int.natAbs_neg,
        Int.natAbs_of_nonneg (by omega : (0 : Int) ≤ -X)]
    rw [e1, neg_neg]

/-- `Fbm.cbrt X = X` for `|X| ≤ 1` (the `icbrt` small case). -/
theorem cbrt_small {X : Int} (h : X ≤ 1 ∧ -1 ≤ X) : Fbm.cbrt X = X := by
  rcases (by omega : X = -1 ∨ X = 0 ∨ X = 1) with rfl | rfl | rfl <;> rfl

end GeneralMathHelpers

/-- Mathlib-style addition formula for `Real.artanh`, the tanh-branch mirror
    of `arctan_add` (`x * y < 1`): for `|x| < 1` and `|y| < 1` (so
    `|x * y| < 1`), `artanh x + artanh y = artanh ((x + y) / (1 + x * y))`.
    The `|x * y| < 1` branch condition keeps `1 + x * y > 0`, which is what
    the combined argument needs. Pinned Mathlib v4.36 `Artanh` has no addition
    lemma, so the identity is proved here once for the atanh family; ratio
    decompositions (`atanh(u/v) + atanh(s/t) = atanh((u*t+s*v)/(v*t+u*s))`)
    reduce to it with `x = u/v`, `y = s/t`. Not `@[simp]`: it rewrites sums
    of `artanh`s, which the `simp_all` closer must not fire on spec goals
    opportunistically. -/
theorem artanh_add {x y : ℝ} (h : |x * y| < 1) (hx : |x| < 1) (hy : |y| < 1) :
    Real.artanh x + Real.artanh y = Real.artanh ((x + y) / (1 + x * y)) := by
  -- Branch condition from `h` (`1 + x * y > 0`), clearing the division in
  -- `hsum`; the tanh route below never unfolds `artanh`'s log junk.
  have h1 : (1 : ℝ) + x * y ≠ 0 := by
    have hxy := abs_lt.mp h
    nlinarith
  have htx : Real.tanh (Real.artanh x) = x :=
    Real.tanh_artanh (by simpa using abs_lt.mp hx)
  have hty : Real.tanh (Real.artanh y) = y :=
    Real.tanh_artanh (by simpa using abs_lt.mp hy)
  have htanhadd : ∀ a b : ℝ,
      Real.tanh (a + b) = (Real.tanh a + Real.tanh b) / (1 + Real.tanh a * Real.tanh b) := by
    intro a b
    rw [Real.tanh_eq_sinh_div_cosh, Real.tanh_eq_sinh_div_cosh, Real.tanh_eq_sinh_div_cosh,
      Real.sinh_add, Real.cosh_add]
    field_simp
  have hsum : Real.tanh (Real.artanh x + Real.artanh y) = (x + y) / (1 + x * y) := by
    rw [htanhadd, htx, hty, div_eq_div_iff h1 h1]
  rw [← Real.artanh_tanh (Real.artanh x + Real.artanh y), hsum]
