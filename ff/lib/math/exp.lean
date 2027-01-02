import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

/-- Step lemmas for `hornerQ` and `hornerP`, stated in the word's exact
    multiplication order (`Q * V * N`, `Q * V * N + P * U`) so
    `fbm_verify`'s `tryArithUnfold` closes `@by-induction` step cases
    (collected via `localEqThms`, which now also sees imported
    `ff.lib.*` sidecar lemmas). -/
theorem hornerQ_step (N V Q : Int) (h : 1 ≤ N) :
    hornerQ V Q N = hornerQ V (Q * V * N) (N - 1) := by
  have hN : N.toNat = (N - 1).toNat + 1 := by omega
  unfold hornerQ
  rw [hN, hornerQNat_succ]
  have h3 : (((N - 1).toNat + 1 : Nat) : Int) = N := by
    rw [show ((N - 1).toNat + 1 : Nat) = N.toNat by omega,
        Int.toNat_of_nonneg (by omega : (0 : Int) ≤ N)]
  rw [h3, show V * N * Q = Q * V * N by ac_rfl]

theorem hornerP_step (N U V P Q : Int) (h : 1 ≤ N) :
    hornerP U V P Q N = hornerP U V (Q * V * N + P * U) (Q * V * N) (N - 1) := by
  have hN : N.toNat = (N - 1).toNat + 1 := by omega
  unfold hornerP
  rw [hN, hornerPNat_succ]
  have h3 : (((N - 1).toNat + 1 : Nat) : Int) = N := by
    rw [show ((N - 1).toNat + 1 : Nat) = N.toNat by omega,
        Int.toNat_of_nonneg (by omega : (0 : Int) ≤ N)]
  rw [h3, show V * N * Q + U * P = Q * V * N + P * U by ac_rfl,
      show V * N * Q = Q * V * N by ac_rfl]

/-- Square-loop helpers (used by `tryArithUnfold` via `localEqThms`). -/
theorem shl_one_pow (n : Int) (h : 0 ≤ n) : shl 1 n = 2 ^ n.toNat := by
  unfold shl
  rw [ite_eq_left h, one_mul]

theorem sq_step_nat (P : Int) (k : Nat) :
    (P * P) ^ (((2 : Int) ^ k).toNat) = P ^ (((2 : Int) ^ (k + 1)).toNat) := by
  have e : ((2 : Int) ^ k) = ((2 ^ k : Nat) : Int) := by norm_cast
  have e2 : ((2 : Int) ^ (k + 1)) = ((2 ^ (k + 1) : Nat) : Int) := by norm_cast
  rw [e, Int.toNat_natCast, e2, Int.toNat_natCast, pow_succ, pow_mul, mul_pow, pow_two]

/-- Taylor-error bound for `nexp`: with `K = N + 2*|X| + 40`, the scaled
    Taylor error after `m` successive squarings stays below 1 ulp at scale `10^N`. -/
theorem nexp_taylor_error (N : Nat) (X : Int) (m K : Nat)
    (hx : |(X : Real) / (2 : Real) ^ m| ≤ 1)
    (hm : (2 : Real) ^ m ≤ 2 * max 1 |(X : Real)|)
    (hK : K = N + 2 * X.natAbs + 40) :
    |(10 : Real) ^ N * Real.exp (X : Real)
      - (10 : Real) ^ N * (∑ j ∈ Finset.range (K + 1), ((X : Real) / (2 : Real) ^ m) ^ j / (j.factorial : Real)) ^ (2 ^ m)| < 1 := by
  set x' : Real := (X : Real) / (2 : Real) ^ m
  set S : Real := ∑ j ∈ Finset.range (K + 1), x' ^ j / (j.factorial : Real)
  set n : Nat := 2 ^ m
  set A : Nat := X.natAbs
  have hK22 : 22 ≤ K := by rw [hK]; omega
  have hfpos : (0 : Real) < (Nat.factorial (K + 1) : Real) := by positivity
  have hfact : (10 : Real) ^ K ≤ (Nat.factorial (K + 1) : Real) := by
    exact_mod_cast factorial_ge_pow10 K hK22
  have hXabs : |(X : Real)| = (A : Real) := int_abs_cast_natAbs X
  have hdelta : |Real.exp x' - S| ≤ 2 / (Nat.factorial (K + 1) : Real) := by
    have hb := Real.exp_bound (x := x') hx (n := K + 1) (by omega)
    have hpow : |x'| ^ (K + 1) ≤ 1 := pow_le_one₀ (abs_nonneg _) hx
    have hfrac : (↑(Nat.succ (K + 1)) : Real) / (↑(Nat.factorial (K + 1)) * ↑(K + 1))
        ≤ 2 / (Nat.factorial (K + 1) : Real) := by
      have hK1 : (0 : Real) < ((K + 1 : Nat) : Real) := by positivity
      have hsucc : (↑(Nat.succ (K + 1)) : Real) = (K : Real) + 2 := by push_cast; ring
      rw [show (↑(Nat.succ (K + 1)) : Real) / (↑(Nat.factorial (K + 1)) * ↑(K + 1))
          = ((↑(Nat.succ (K + 1)) : Real) / ↑(K + 1)) * (1 / ↑(Nat.factorial (K + 1))) by field_simp,
          show (2 : Real) / (Nat.factorial (K + 1) : Real) = 2 * (1 / (Nat.factorial (K + 1) : Real)) by ring]
      apply mul_le_mul_of_nonneg_right _ (by positivity)
      rw [div_le_iff₀ hK1, hsucc]
      push_cast; linarith
    calc |Real.exp x' - S|
        ≤ |x'| ^ (K + 1) * (↑(Nat.succ (K + 1)) / (↑(Nat.factorial (K + 1)) * ↑(K + 1))) := hb
      _ ≤ 1 * (2 / (Nat.factorial (K + 1) : Real)) := mul_le_mul hpow hfrac (by positivity) (by positivity)
      _ = 2 / (Nat.factorial (K + 1) : Real) := one_mul _
  have hexp : Real.exp (X : Real) = (Real.exp x') ^ n := by
    have hX : (X : Real) = x' * (2 : Real) ^ m := by dsimp [x']; field_simp
    have hcast : ((n : Nat) : Real) = (2 : Real) ^ m := by dsimp [n]; push_cast; ring
    rw [hX, ← hcast, mul_comm x' ((n : Nat) : Real)]
    exact Real.exp_nat_mul x' n
  have hmax : max |Real.exp x'| |S| ≤ 4 := by
    have hexp_le : Real.exp x' ≤ Real.exp 1 := Real.exp_le_exp.mpr (le_trans (le_abs_self _) hx)
    have hexp_abs : |Real.exp x'| = Real.exp x' := abs_of_pos (Real.exp_pos _)
    have hdelta1 : 2 / (Nat.factorial (K + 1) : Real) ≤ 1 := by
      rw [div_le_one hfpos]
      have hK10 : (10 : Real) ^ 22 ≤ (10 : Real) ^ K := pow_le_pow_right₀ (by norm_num) hK22
      linarith [show (2 : Real) ≤ (10 : Real) ^ 22 by norm_num]
    have hS_le : |S| ≤ 4 := by
      have htri : |S| ≤ |Real.exp x'| + |Real.exp x' - S| := by
        simpa [sub_sub_cancel] using abs_sub (Real.exp x') (Real.exp x' - S)
      rw [hexp_abs] at htri
      linarith [lt_of_le_of_lt hexp_le exp_one_lt_three']
    exact max_le (by rw [hexp_abs]; linarith [exp_one_lt_three']) hS_le
  have hn_le : n ≤ 2 * max 1 A := by
    have h1 : ((n : Nat) : Real) ≤ 2 * max 1 (A : Real) := by
      rw [show ((n : Nat) : Real) = (2 : Real) ^ m by dsimp [n]; push_cast; ring, ← hXabs]; exact hm
    exact_mod_cast (show ((n : Nat) : Real) ≤ ((2 * max 1 A : Nat) : Real) by
      simpa only [Nat.cast_mul, Nat.cast_ofNat, Nat.cast_max, Nat.cast_one] using h1)
  have hamp : (n : Real) * (4 : Real) ^ (n - 1) ≤ (32 : Real) ^ (A + 1) := by
    have hM : max 1 A ≤ A + 1 := by omega
    have hA1 : ((A + 1 : Nat) : Real) ≤ (2 : Real) ^ A := by exact_mod_cast (Nat.lt_two_pow_self : A + 1 ≤ 2 ^ A)
    have h4n : (4 : Real) ^ (n - 1) ≤ (16 : Real) ^ (max 1 A) := by
      calc (4 : Real) ^ (n - 1) ≤ (4 : Real) ^ n := pow_le_pow_right₀ (by norm_num) (Nat.sub_le n 1)
        _ ≤ (4 : Real) ^ (2 * max 1 A) := pow_le_pow_right₀ (by norm_num) hn_le
        _ = (16 : Real) ^ (max 1 A) := by rw [pow_mul]; norm_num
    have hnR : (n : Real) ≤ 2 * ((max 1 A : Nat) : Real) := by
      simpa [Nat.cast_mul] using (show (n : Real) ≤ ((2 * max 1 A : Nat) : Real) by exact_mod_cast hn_le)
    calc (n : Real) * (4 : Real) ^ (n - 1)
        ≤ (2 * ((max 1 A : Nat) : Real)) * (16 : Real) ^ (max 1 A) := by gcongr
      _ ≤ (2 * (A + 1 : Real)) * (16 : Real) ^ (A + 1) :=
          mul_le_mul (by exact_mod_cast (by omega : 2 * max 1 A ≤ 2 * (A + 1))) (pow_le_pow_right₀ (by norm_num) hM) (by positivity) (by positivity)
      _ = 32 * (((A + 1 : Nat) : Real) * (16 : Real) ^ A) := by rw [pow_succ]; push_cast; ring
      _ ≤ 32 * ((2 : Real) ^ A * (16 : Real) ^ A) := by gcongr
      _ = (32 : Real) ^ (A + 1) := by
          rw [pow_succ, show (32 : Real) ^ A = (2 : Real) ^ A * (16 : Real) ^ A by rw [← mul_pow]; norm_num]; ring
  have hpowerr : |Real.exp (X : Real) - S ^ n| ≤ (2 / (Nat.factorial (K + 1) : Real)) * (32 : Real) ^ (A + 1) := by
    have h1 := abs_pow_sub_pow_le (Real.exp x') S n
    rw [← hexp] at h1
    have h2 : max |Real.exp x'| |S| ^ (n - 1) ≤ (4 : Real) ^ (n - 1) := pow_le_pow_left₀ (by positivity) hmax _
    calc |Real.exp (X : Real) - S ^ n|
        ≤ |Real.exp x' - S| * ((n : Real) * max |Real.exp x'| |S| ^ (n - 1)) := by
          simpa [mul_assoc] using h1
      _ ≤ (2 / (Nat.factorial (K + 1) : Real)) * ((n : Real) * (4 : Real) ^ (n - 1)) := by gcongr
      _ ≤ (2 / (Nat.factorial (K + 1) : Real)) * (32 : Real) ^ (A + 1) := by gcongr
  have hscaled : |(10 : Real) ^ N * Real.exp (X : Real) - (10 : Real) ^ N * S ^ n|
      ≤ (10 : Real) ^ N * ((2 / (Nat.factorial (K + 1) : Real)) * (32 : Real) ^ (A + 1)) := by
    rw [show (10 : Real) ^ N * Real.exp (X : Real) - (10 : Real) ^ N * S ^ n
        = (10 : Real) ^ N * (Real.exp (X : Real) - S ^ n) by ring,
      abs_mul, abs_of_nonneg (by positivity)]
    gcongr
  have hfinal : (10 : Real) ^ N * ((2 / (Nat.factorial (K + 1) : Real)) * (32 : Real) ^ (A + 1)) < 1 := by
    have hKpow : (10 : Real) ^ K = (10 : Real) ^ N * (100 : Real) ^ A * (10 : Real) ^ 40 := by
      rw [hK, pow_add, pow_add, show (10 : Real) ^ (2 * A) = (100 : Real) ^ A by rw [pow_mul]; norm_num]
    have hdom : (2 : Real) * (10 : Real) ^ N * (32 : Real) ^ (A + 1) < (Nat.factorial (K + 1) : Real) := by
      have h1 : (32 : Real) ^ A * 64 < (100 : Real) ^ A * (10 : Real) ^ 40 := by
        calc (32 : Real) ^ A * 64 ≤ (100 : Real) ^ A * 64 := by gcongr; norm_num
          _ < (100 : Real) ^ A * (10 : Real) ^ 40 := by gcongr; norm_num
      calc (2 : Real) * (10 : Real) ^ N * (32 : Real) ^ (A + 1)
          = (10 : Real) ^ N * ((32 : Real) ^ A * 64) := by rw [pow_succ]; ring
        _ < (10 : Real) ^ N * ((100 : Real) ^ A * (10 : Real) ^ 40) := by gcongr
        _ = (10 : Real) ^ K := by rw [hKpow]; ring
        _ ≤ (Nat.factorial (K + 1) : Real) := hfact
    rw [show (10 : Real) ^ N * ((2 / (Nat.factorial (K + 1) : Real)) * (32 : Real) ^ (A + 1))
        = ((2 : Real) * (10 : Real) ^ N * (32 : Real) ^ (A + 1)) / (Nat.factorial (K + 1) : Real) by field_simp,
      div_lt_one hfpos]
    exact hdom
  exact lt_of_le_of_lt hscaled hfinal

/- Calculator-grade `nexp` model and bound. -/
def nexpM (X : Int) : Nat :=
  if 1 < X.natAbs then Nat.log2 X.natAbs + 1 else 0

def nexpK (N X : Int) : Nat :=
  N.toNat + 2 * X.natAbs + 40

noncomputable def nexpTaylor (N X : Int) : Real :=
  (10 : Real) ^ N.toNat *
    (∑ j ∈ Finset.range (nexpK N X + 1),
      ((X : Real) / (2 : Real) ^ nexpM X) ^ j / (j.factorial : Real)) ^
        (2 ^ nexpM X)

noncomputable def nexpCalc (N X : Int) : Int :=
  ⌊nexpTaylor N X⌋₀

theorem nexpM_reduced_abs_le_one (X : Int) :
    |(X : Real) / (2 : Real) ^ nexpM X| ≤ 1 := by
  by_cases h : 1 < X.natAbs
  · have hlt : X.natAbs < 2 ^ (Nat.log2 X.natAbs + 1) := by
      rw [Nat.log2_eq_log_two]
      simpa [Nat.succ_eq_add_one] using Nat.lt_pow_succ_log_self (b := 2) (by norm_num) X.natAbs
    unfold nexpM
    rw [ite_eq_left h, abs_div, abs_pow, show |(2 : Real)| = 2 by norm_num,
        int_abs_cast_natAbs, div_le_one (by positivity)]
    exact (show (X.natAbs : Real) < (2 : Real) ^ (Nat.log2 X.natAbs + 1) by exact_mod_cast hlt).le
  · unfold nexpM
    rw [ite_eq_right h, pow_zero, div_one, int_abs_cast_natAbs]
    exact_mod_cast (show X.natAbs ≤ 1 by omega)

theorem nexpM_pow_le (X : Int) :
    (2 : Real) ^ nexpM X ≤ 2 * max 1 |(X : Real)| := by
  by_cases h : 1 < X.natAbs
  · have hle : 2 ^ Nat.log2 X.natAbs ≤ X.natAbs := by
      rw [Nat.log2_eq_log_two]; exact Nat.pow_log_le_self 2 (by omega)
    have hleR : (2 : Real) ^ Nat.log2 X.natAbs ≤ (X.natAbs : Real) := by exact_mod_cast hle
    unfold nexpM
    rw [ite_eq_left h, pow_succ, int_abs_cast_natAbs]
    linarith [le_max_right 1 (X.natAbs : Real)]
  · unfold nexpM
    rw [ite_eq_right h, pow_zero]
    linarith [le_max_left 1 |(X : Real)|]

/-- Calculator-grade bound: `nexpCalc N X` is within 1 ulp of the
    truncated true scaled exponential. -/
theorem nexp_off_by_one (N X : Int) (_hN : 0 ≤ N) :
    |nexpCalc N X - ⌊(10 : Real) ^ N.toNat * Fbm.exp X⌋₀| ≤ 1 := by
  have herr := nexp_taylor_error N.toNat X (nexpM X) (nexpK N X)
    (nexpM_reduced_abs_le_one X) (nexpM_pow_le X) rfl
  unfold nexpCalc nexpTaylor Fbm.exp
  apply trunc_sub_abs_le_one
  rwa [abs_sub_comm] at herr

/-- Bridge from the Taylor model to the exact integer rational the word forms. -/
theorem nexpCalc_eq_tdiv (N X : Int) (_hN : 0 ≤ N) :
    nexpCalc N X =
      tdiv (10 ^ N.toNat *
          (hornerP X (2 ^ nexpM X) 1 1 (nexpK N X : Int)) ^
            (shl 1 (nexpM X : Int)).toNat)
        ((hornerQ (2 ^ nexpM X) 1 (nexpK N X : Int)) ^
          (shl 1 (nexpM X : Int)).toNat) := by
  set m := nexpM X with hm
  set K := nexpK N X
  set V : Int := 2 ^ m
  set P : Int := hornerP X V 1 1 (K : Int) with hP
  set Q : Int := hornerQ V 1 (K : Int) with hQ
  have hVpos : 0 < V := by dsimp [V]; positivity
  have hQpos : 0 < Q := by
    dsimp [Q]; rw [hornerQ_1]; simp only [Int.toNat_natCast]; positivity
  have hshl : (shl 1 (m : Int)).toNat = 2 ^ m := by
    rw [shl_one_pow (m : Int) (by exact_mod_cast Nat.zero_le m)]
    have hcast : ((2 ^ m : Nat) : Int) = (2 : Int) ^ m := by norm_cast
    simp only [Int.toNat_natCast]; rw [← hcast, Int.toNat_natCast]
  rw [hshl, tdiv_eq_trunc_div _ _ (pow_pos hQpos _)]
  unfold nexpCalc nexpTaylor
  congr 1
  have hratio := horner_ratio_real X V (by exact_mod_cast hVpos.ne') (K : Int)
  simp only [Int.toNat_natCast] at hratio
  rw [show (V : Real) = (2 : Real) ^ m by dsimp [V]; push_cast; ring] at hratio
  rw [← hratio, ← hm, ← hP, ← hQ]
  have hQreal : (Q : Real) ≠ 0 := by exact_mod_cast hQpos.ne'
  push_cast; rw [div_pow]; field_simp

/- Calculator-grade `ncosh` and `nsinh` models and bounds.
   Defined from the scaled reduced Taylor partial sums of `exp(X)` and `exp(-X)`:
   `cosh(x) = (exp(x) + exp(-x)) / 2`, `sinh(x) = (exp(x) - exp(-x)) / 2`.
   Reuses `nexpM`/`nexpK`, which are invariant under negation of `X`. -/
theorem nexpM_neg (X : Int) : nexpM (-X) = nexpM X := by
  unfold nexpM; simp [Int.natAbs_neg]

theorem nexpK_neg (N X : Int) : nexpK N (-X) = nexpK N X := by
  unfold nexpK; simp [Int.natAbs_neg]

/-- Interface equations for the proof macros: the halving count
    and term count the word computes, stated without unfolding
    the model definitions in macro bodies (sealed-definitions
    static scan: helper lemmas are the model interface). -/
theorem nexpM_eq (X : Int) :
    (if 1 < |X| then ⌊Fbm.log2 |X|⌋₀ + 1 else 0) = (nexpM X : Int) := by
  if h : 1 < X.natAbs then
    have hX : 1 < |X| := by
      rw [Int.abs_eq_natAbs]; exact_mod_cast h
    rw [if_pos hX]; unfold nexpM; rw [if_pos h]; push_cast
    rw [Int.abs_eq_natAbs, floor_log2_natAbs]
  else
    have hX : ¬ 1 < |X| := by
      rw [Int.abs_eq_natAbs]; exact_mod_cast h
    rw [if_neg hX]; unfold nexpM; rw [if_neg h]; simp

theorem nexpK_eq (N X : Int) (hw : 0 ≤ N) :
    |X| * 2 + (N + 40) = (nexpK N X : Int) := by
  unfold nexpK; rw [Int.abs_eq_natAbs]
  have hN' : ((N.toNat : Nat) : Int) = N := Int.toNat_of_nonneg hw
  push_cast; omega

noncomputable def ncoshTaylor (N X : Int) : Real :=
  (nexpTaylor N X + nexpTaylor N (-X)) / 2

noncomputable def nsinhTaylor (N X : Int) : Real :=
  (nexpTaylor N X - nexpTaylor N (-X)) / 2

noncomputable def ncoshCalc (N X : Int) : Int :=
  ⌊ncoshTaylor N X⌋₀

noncomputable def nsinhCalc (N X : Int) : Int :=
  ⌊nsinhTaylor N X⌋₀

theorem ncosh_taylor_error (N X : Int) :
    |(10 : Real) ^ N.toNat * Fbm.cosh X - ncoshTaylor N X| < 1 := by
  have hpos := nexp_taylor_error N.toNat X (nexpM X) (nexpK N X)
    (nexpM_reduced_abs_le_one X) (nexpM_pow_le X) rfl
  have hneg := nexp_taylor_error N.toNat (-X) (nexpM (-X)) (nexpK N (-X))
    (nexpM_reduced_abs_le_one (-X)) (nexpM_pow_le (-X)) rfl
  have hc : Fbm.cosh X = (Real.exp (X : Real) + Real.exp ((-X : Int) : Real)) / 2 := by
    unfold Fbm.cosh; rw [Real.cosh_eq]; push_cast; ring
  have hsplit : (10 : Real) ^ N.toNat * Fbm.cosh X - ncoshTaylor N X =
      (((10 : Real) ^ N.toNat * Real.exp (X : Real) - nexpTaylor N X) +
       ((10 : Real) ^ N.toNat * Real.exp ((-X : Int) : Real) - nexpTaylor N (-X))) / 2 := by
    rw [hc]; unfold ncoshTaylor; ring
  rw [hsplit, abs_div, show |(2 : Real)| = 2 by norm_num]
  have htri := abs_add_le
    ((10 : Real) ^ N.toNat * Real.exp (X : Real) - nexpTaylor N X)
    ((10 : Real) ^ N.toNat * Real.exp ((-X : Int) : Real) - nexpTaylor N (-X))
  unfold nexpTaylor at htri ⊢
  linarith

theorem nsinh_taylor_error (N X : Int) :
    |(10 : Real) ^ N.toNat * Fbm.sinh X - nsinhTaylor N X| < 1 := by
  have hpos := nexp_taylor_error N.toNat X (nexpM X) (nexpK N X)
    (nexpM_reduced_abs_le_one X) (nexpM_pow_le X) rfl
  have hneg := nexp_taylor_error N.toNat (-X) (nexpM (-X)) (nexpK N (-X))
    (nexpM_reduced_abs_le_one (-X)) (nexpM_pow_le (-X)) rfl
  have hs : Fbm.sinh X = (Real.exp (X : Real) - Real.exp ((-X : Int) : Real)) / 2 := by
    unfold Fbm.sinh; rw [Real.sinh_eq]; push_cast; ring
  have hsplit : (10 : Real) ^ N.toNat * Fbm.sinh X - nsinhTaylor N X =
      (((10 : Real) ^ N.toNat * Real.exp (X : Real) - nexpTaylor N X) -
       ((10 : Real) ^ N.toNat * Real.exp ((-X : Int) : Real) - nexpTaylor N (-X))) / 2 := by
    rw [hs]; unfold nsinhTaylor; ring
  rw [hsplit, abs_div, show |(2 : Real)| = 2 by norm_num]
  have htri := abs_sub
    ((10 : Real) ^ N.toNat * Real.exp (X : Real) - nexpTaylor N X)
    ((10 : Real) ^ N.toNat * Real.exp ((-X : Int) : Real) - nexpTaylor N (-X))
  unfold nexpTaylor at htri ⊢
  linarith

/-- Calculator-grade bound: `ncoshCalc N X` is within 1 ulp of the
    truncated true scaled hyperbolic cosine. -/
theorem ncosh_off_by_one (N X : Int) (_hN : 0 ≤ N) :
    |ncoshCalc N X - ⌊(10 : Real) ^ N.toNat * Fbm.cosh X⌋₀| ≤ 1 := by
  unfold ncoshCalc
  apply trunc_sub_abs_le_one
  rw [abs_sub_comm]
  exact ncosh_taylor_error N X

/-- Calculator-grade bound: `nsinhCalc N X` is within 1 ulp of the
    truncated true scaled hyperbolic sine. -/
theorem nsinh_off_by_one (N X : Int) (_hN : 0 ≤ N) :
    |nsinhCalc N X - ⌊(10 : Real) ^ N.toNat * Fbm.sinh X⌋₀| ≤ 1 := by
  unfold nsinhCalc
  apply trunc_sub_abs_le_one
  rw [abs_sub_comm]
  exact nsinh_taylor_error N X

/-- Shared shift-conversion and powered Horner-ratio proof for the even/odd bridges. -/
private theorem nexp_shift_horner_pow (m K : Nat) (U : Int) :
    0 < hornerQ (2 ^ m : Int) 1 (K : Int) ∧
    (shl 1 (m : Int)).toNat = 2 ^ m ∧
    (∑ j ∈ Finset.range (K + 1),
        ((U : Real) / (2 : Real) ^ m) ^ j / (j.factorial : Real)) ^ (2 ^ m) =
      ((hornerP U (2 ^ m : Int) 1 1 (K : Int) : Real) /
        (hornerQ (2 ^ m : Int) 1 (K : Int) : Real)) ^ (2 ^ m) := by
  have hVpos : (0 : Int) < 2 ^ m := by positivity
  have hQpos : 0 < hornerQ (2 ^ m : Int) 1 (K : Int) := by
    rw [hornerQ_1]; simp only [Int.toNat_natCast]; positivity
  have hshl : (shl 1 (m : Int)).toNat = 2 ^ m := by
    rw [shl_one_pow (m : Int) (by exact_mod_cast Nat.zero_le m)]
    have hcast : ((2 ^ m : Nat) : Int) = (2 : Int) ^ m := by norm_cast
    simp only [Int.toNat_natCast]; rw [← hcast, Int.toNat_natCast]
  have hr := horner_ratio_real U (2 ^ m : Int) (by exact_mod_cast hVpos.ne') (K : Int)
  simp only [Int.toNat_natCast] at hr
  rw [show ((2 ^ m : Int) : Real) = (2 : Real) ^ m by push_cast; ring] at hr
  exact ⟨hQpos, hshl, by rw [← hr]⟩

/-- Bridge from the even Taylor model to the exact integer rational `ncosh` forms. -/
theorem ncoshCalc_eq_tdiv (N X : Int) (_hN : 0 ≤ N) :
    ncoshCalc N X =
      tdiv (10 ^ N.toNat *
          ((hornerP X (2 ^ nexpM X) 1 1 (nexpK N X : Int)) ^
              (shl 1 (nexpM X : Int)).toNat +
           (hornerP (-1 * X) (2 ^ nexpM X) 1 1 (nexpK N X : Int)) ^
              (shl 1 (nexpM X : Int)).toNat))
        (2 * (hornerQ (2 ^ nexpM X) 1 (nexpK N X : Int)) ^
          (shl 1 (nexpM X : Int)).toNat) := by
  set m := nexpM X with hm
  set K := nexpK N X with hK
  obtain ⟨hQpos, hshl, hrp⟩ := nexp_shift_horner_pow m K X
  obtain ⟨_, _, hrn⟩ := nexp_shift_horner_pow m K (-X)
  have h2Qpos : 0 < 2 * (hornerQ (2 ^ m : Int) 1 (K : Int)) ^ 2 ^ m :=
    mul_pos (by norm_num) (pow_pos hQpos _)
  rw [hshl, tdiv_eq_trunc_div _ _ h2Qpos]
  unfold ncoshCalc ncoshTaylor nexpTaylor
  congr 1
  rw [nexpM_neg, nexpK_neg, ← hm, ← hK, hrp, hrn, show (-X : Int) = -1 * X by ring]
  have hQreal : (hornerQ (2 ^ m : Int) 1 (K : Int) : Real) ≠ 0 := by exact_mod_cast hQpos.ne'
  push_cast; rw [div_pow, div_pow]; field_simp

/-- Bridge from the odd Taylor model to the exact integer rational `nsinh` forms. -/
theorem nsinhCalc_eq_tdiv (N X : Int) (_hN : 0 ≤ N) :
    nsinhCalc N X =
      tdiv (10 ^ N.toNat *
          ((hornerP X (2 ^ nexpM X) 1 1 (nexpK N X : Int)) ^
              (shl 1 (nexpM X : Int)).toNat -
           (hornerP (-1 * X) (2 ^ nexpM X) 1 1 (nexpK N X : Int)) ^
              (shl 1 (nexpM X : Int)).toNat))
        (2 * (hornerQ (2 ^ nexpM X) 1 (nexpK N X : Int)) ^
          (shl 1 (nexpM X : Int)).toNat) := by
  set m := nexpM X with hm
  set K := nexpK N X with hK
  obtain ⟨hQpos, hshl, hrp⟩ := nexp_shift_horner_pow m K X
  obtain ⟨_, _, hrn⟩ := nexp_shift_horner_pow m K (-X)
  have h2Qpos : 0 < 2 * (hornerQ (2 ^ m : Int) 1 (K : Int)) ^ 2 ^ m :=
    mul_pos (by norm_num) (pow_pos hQpos _)
  rw [hshl, tdiv_eq_trunc_div _ _ h2Qpos]
  unfold nsinhCalc nsinhTaylor nexpTaylor
  congr 1
  rw [nexpM_neg, nexpK_neg, ← hm, ← hK, hrp, hrn, show (-X : Int) = -1 * X by ring]
  have hQreal : (hornerQ (2 ^ m : Int) 1 (K : Int) : Real) ≠ 0 := by exact_mod_cast hQpos.ne'
  push_cast; rw [div_pow, div_pow]; field_simp

/- Exactness proof for `iexp` on `0 ≤ X < 340`.
   The 150-digit literal `__e` satisfies `e150 / 10^150 ≤ Real.exp 1 < (e150 + 1) / 10^150`,
   verified from the 97-term rational Taylor partial sum via `Real.exp_bound`.
   A 160-digit fixed-point outward-rounded interval multiplication checked by Lean's kernel
   (`by decide`, no `native_decide`) proves `⌊(e150 / 10^150)^X⌋₀ = ⌊Real.exp X⌋₀` for all
   integers `0 ≤ X < 340`; `X = 340` is the first input where `__e` drifts by `-1`. -/
def iexpE150 : Nat :=
  2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260

private def iexpD150 : Nat := 10 ^ 150
private def iexpS : Nat := 10 ^ 160
private def iexpRLoS : Nat := iexpE150 * 10 ^ 10
private def iexpEHiS : Nat :=
  27182818284590452353602874713526624977572470936999595749669676277240766303535475945713821785251664274274663919320030599218174135966290435729003342952606059193691

/-- Exact rational partial sum `(P_k, Q_k)` for `∑ j ∈ range (k+1), 1 / j!`. -/
private def ePartial : Nat → Nat × Nat
  | 0 => (1, 1)
  | k + 1 =>
    let (p, q) := ePartial k
    (p * (k + 1) + 1, q * (k + 1))

private theorem ePartial_snd (k : Nat) : (ePartial k).2 = k.factorial := by
  induction k with
  | zero => rfl
  | succ k ih => simp [ePartial, Nat.factorial_succ, ih, Nat.mul_comm]

private theorem ePartial_ratio (k : Nat) :
    ((ePartial k).1 : Real) / ((ePartial k).2 : Real) =
      ∑ j ∈ Finset.range (k + 1), (1 : Real) / (j.factorial : Real) := by
  induction k with
  | zero => simp [ePartial]
  | succ k ih =>
    rw [Finset.sum_range_succ, ← ih]
    simp only [ePartial]
    have hq : ((ePartial k).2 : Real) ≠ 0 := by
      rw [ePartial_snd]; exact_mod_cast (Nat.factorial_pos k).ne'
    have hk : ((k + 1 : Nat) : Real) ≠ 0 := by positivity
    rw [ePartial_snd, Nat.factorial_succ]
    push_cast
    field_simp

private theorem exp_one_enclosure_partial (k : Nat) (hk : 1 ≤ k) :
    ((ePartial k).1 : Real) / ((ePartial k).2 : Real) ≤ Real.exp 1 ∧
    Real.exp 1 < (((ePartial k).1 + 1 : Nat) : Real) / ((ePartial k).2 : Real) := by
  have hsum := ePartial_ratio k
  have hq : (0 : Real) < ((ePartial k).2 : Real) := by
    rw [ePartial_snd]; exact_mod_cast Nat.factorial_pos k
  have hbd := Real.exp_bound (x := (1 : Real)) (n := k + 1) (by norm_num) (by omega)
  have hterm : |Real.exp 1 - ∑ j ∈ Finset.range (k + 1), (1 : Real) / (j.factorial : Real)| ≤
      1 ^ (k + 1) * (((k + 1).succ : Real) / (((k + 1).factorial : Real) * (k + 1 : Real))) := by
    simpa [one_pow] using hbd
  rw [← hsum] at hterm
  have hlow : ∑ j ∈ Finset.range (k + 1), (1 : Real) / (j.factorial : Real) ≤ Real.exp 1 := by
    have := Real.sum_le_exp_of_nonneg (x := (1 : Real)) (by norm_num) (k + 1)
    simpa [one_pow] using this
  have hrem : 1 ^ (k + 1) * (((k + 1).succ : Real) / (((k + 1).factorial : Real) * (k + 1 : Real))) <
      1 / ((ePartial k).2 : Real) := by
    rw [ePartial_snd, one_pow, one_mul, Nat.factorial_succ]
    have hfk : (0 : Real) < (k.factorial : Real) := by exact_mod_cast Nat.factorial_pos k
    have hk1 : (0 : Real) < ((k + 1 : Nat) : Real) := by positivity
    have hineq : ((k + 1).succ : Real) < ((k + 1 : Nat) : Real) * ((k + 1 : Nat) : Real) := by
      have : (k + 1).succ < (k + 1) * (k + 1) := by nlinarith
      exact_mod_cast this
    rw [div_lt_div_iff₀ (by positivity) hfk]
    push_cast at hineq ⊢
    nlinarith
  have hhi : Real.exp 1 < ((ePartial k).1 : Real) / ((ePartial k).2 : Real) + 1 / ((ePartial k).2 : Real) := by
    have hsub := (abs_le.mp hterm).2
    linarith
  constructor
  · rwa [hsum]
  · rw [show (((ePartial k).1 + 1 : Nat) : Real) / ((ePartial k).2 : Real) =
        ((ePartial k).1 : Real) / ((ePartial k).2 : Real) + 1 / ((ePartial k).2 : Real) by
        push_cast; ring]
    exact hhi

set_option maxRecDepth 2000 in
/-- Verified 150-digit enclosure for `Real.exp 1`. -/
theorem iexp_e150_enclosure :
    (iexpE150 : Real) / (iexpD150 : Real) ≤ Real.exp 1 ∧
    Real.exp 1 < ((iexpE150 + 1 : Nat) : Real) / (iexpD150 : Real) := by
  have hlo : iexpE150 * (ePartial 97).2 ≤ iexpD150 * (ePartial 97).1 := by
    rw [show iexpD150 = 10 ^ 150 from rfl]; decide
  have hhi : iexpD150 * ((ePartial 97).1 + 1) ≤ (iexpE150 + 1) * (ePartial 97).2 := by
    rw [show iexpD150 = 10 ^ 150 from rfl]; decide
  have hq : (0 : Real) < ((ePartial 97).2 : Real) := by
    rw [ePartial_snd]; exact_mod_cast Nat.factorial_pos 97
  have hd : (0 : Real) < (iexpD150 : Real) := by unfold iexpD150; positivity
  have hloR : (iexpE150 : Real) * ((ePartial 97).2 : Real) ≤
      (iexpD150 : Real) * ((ePartial 97).1 : Real) := by exact_mod_cast hlo
  have hhiR : (iexpD150 : Real) * (((ePartial 97).1 + 1 : Nat) : Real) ≤
      ((iexpE150 + 1 : Nat) : Real) * ((ePartial 97).2 : Real) := by exact_mod_cast hhi
  have hencl := exp_one_enclosure_partial 97 (by omega)
  constructor
  · calc (iexpE150 : Real) / (iexpD150 : Real)
        ≤ ((ePartial 97).1 : Real) / ((ePartial 97).2 : Real) := by
          rw [div_le_div_iff₀ hd hq]; linarith
      _ ≤ Real.exp 1 := hencl.1
  · calc Real.exp 1
        < (((ePartial 97).1 + 1 : Nat) : Real) / ((ePartial 97).2 : Real) := hencl.2
      _ ≤ ((iexpE150 + 1 : Nat) : Real) / (iexpD150 : Real) := by
          rw [div_le_div_iff₀ hq hd]; linarith

set_option maxRecDepth 2000 in
private theorem iexp_exp_lt_eHiS : Real.exp 1 < (iexpEHiS : Real) / (iexpS : Real) := by
  have hcheck : iexpS * ((ePartial 97).1 + 1) ≤ iexpEHiS * (ePartial 97).2 := by
    rw [show iexpS = 10 ^ 160 from rfl]; decide
  have hreal : (iexpS : Real) * (((ePartial 97).1 + 1 : Nat) : Real) ≤
      (iexpEHiS : Real) * ((ePartial 97).2 : Real) := by exact_mod_cast hcheck
  have hq : (0 : Real) < ((ePartial 97).2 : Real) := by
    rw [ePartial_snd]; exact_mod_cast Nat.factorial_pos 97
  have hs : (0 : Real) < (iexpS : Real) := by unfold iexpS; positivity
  calc Real.exp 1
      < (((ePartial 97).1 + 1 : Nat) : Real) / ((ePartial 97).2 : Real) :=
        (exp_one_enclosure_partial 97 (by omega)).2
    _ ≤ (iexpEHiS : Real) / (iexpS : Real) := by
        rw [div_le_div_iff₀ hq hs]; linarith

/-- Fixed-point 160-digit outward-rounded interval check across `k = 0 .. n-1`. -/
private def iexpCheckStep (lo hi : Nat) : Nat → Bool
  | 0 => true
  | n + 1 =>
    (lo / iexpS == hi / iexpS) &&
    iexpCheckStep ((lo * iexpRLoS) / iexpS) ((hi * iexpEHiS + iexpS - 1) / iexpS) n

set_option maxRecDepth 2000 in
private theorem iexpCheck_340 : iexpCheckStep iexpS iexpS 340 = true := by decide

private theorem iexpCheckStep_sound (n lo hi k : Nat)
    (hcheck : iexpCheckStep lo hi n = true) (hk : k < n)
    (r e : Real) (hr0 : 0 ≤ r) (he0 : 0 ≤ e)
    (hlo : (lo : Real) / (iexpS : Real) ≤ r)
    (hhi : e ≤ (hi : Real) / (iexpS : Real))
    (hre : r ≤ e) :
    ⌊r * ((iexpE150 : Real) / (iexpD150 : Real)) ^ k⌋₀ =
    ⌊e * (Real.exp 1) ^ k⌋₀ := by
  induction n generalizing lo hi k r e with
  | zero => omega
  | succ n ih =>
    simp only [iexpCheckStep, Bool.and_eq_true, beq_iff_eq] at hcheck
    obtain ⟨heq, hrest⟩ := hcheck
    have hSposN : 0 < iexpS := by unfold iexpS; positivity
    have hSpos : (0 : Real) < (iexpS : Real) := by exact_mod_cast hSposN
    cases k with
    | zero =>
      simp only [pow_zero, mul_one]
      have hfloor_lo : ((lo / iexpS : Nat) : Int) ≤ Int.floor r := by
        rw [Int.le_floor]
        have hdm : ((lo / iexpS : Nat) : Real) ≤ (lo : Real) / (iexpS : Real) := by
          rw [le_div_iff₀ hSpos]
          exact_mod_cast Nat.div_mul_le_self lo iexpS
        rw [Int.cast_natCast]; linarith
      have hfloor_hi : Int.floor e ≤ ((hi / iexpS : Nat) : Int) := by
        have hlt : e < ((hi / iexpS + 1 : Nat) : Real) := by
          have hmul : hi < (hi / iexpS + 1) * iexpS := by
            have := Nat.lt_mul_div_succ hi hSposN
            simpa [Nat.mul_comm] using this
          have hdiv_lt : (hi : Real) / (iexpS : Real) < ((hi / iexpS + 1 : Nat) : Real) := by
            rw [div_lt_iff₀ hSpos]; exact_mod_cast hmul
          linarith
        have hfl_lt : Int.floor e < ((hi / iexpS + 1 : Nat) : Int) := by
          exact Int.floor_lt.mpr (by push_cast at hlt ⊢; exact hlt)
        omega
      have hmono : Int.floor r ≤ Int.floor e := Int.floor_mono hre
      have hq : ((lo / iexpS : Nat) : Int) = ((hi / iexpS : Nat) : Int) := by exact_mod_cast heq
      have hfl_eq : Int.floor r = Int.floor e := by omega
      unfold Fbm.floor
      simp only [hr0, he0, ite_true, hfl_eq]
    | succ k' =>
      have hr1_nn : (0 : Real) ≤ (iexpE150 : Real) / (iexpD150 : Real) := by
        unfold iexpE150 iexpD150; positivity
      have he1_nn : (0 : Real) ≤ Real.exp 1 := (Real.exp_pos 1).le
      have hre1 : (iexpE150 : Real) / (iexpD150 : Real) ≤ Real.exp 1 := iexp_e150_enclosure.1
      have hlo_step : (((lo * iexpRLoS) / iexpS : Nat) : Real) / (iexpS : Real) ≤
          r * ((iexpE150 : Real) / (iexpD150 : Real)) := by
        have h1 : (((lo * iexpRLoS) / iexpS : Nat) : Real) * (iexpS : Real) ≤
            (lo : Real) * (iexpRLoS : Real) := by
          exact_mod_cast Nat.div_mul_le_self (lo * iexpRLoS) iexpS
        have h2 : (iexpRLoS : Real) / (iexpS : Real) = (iexpE150 : Real) / (iexpD150 : Real) := by
          unfold iexpRLoS iexpS iexpD150; push_cast; field_simp; ring
        have h3 : (((lo * iexpRLoS) / iexpS : Nat) : Real) / (iexpS : Real) ≤
            ((lo : Real) / (iexpS : Real)) * ((iexpRLoS : Real) / (iexpS : Real)) := by
          rw [div_mul_div_comm, div_le_div_iff₀ hSpos (mul_pos hSpos hSpos)]
          nlinarith
        calc (((lo * iexpRLoS) / iexpS : Nat) : Real) / (iexpS : Real)
            ≤ ((lo : Real) / (iexpS : Real)) * ((iexpRLoS : Real) / (iexpS : Real)) := h3
          _ = ((lo : Real) / (iexpS : Real)) * ((iexpE150 : Real) / (iexpD150 : Real)) := by rw [h2]
          _ ≤ r * ((iexpE150 : Real) / (iexpD150 : Real)) :=
              mul_le_mul_of_nonneg_right hlo hr1_nn
      have hhi_step : e * Real.exp 1 ≤
          (((hi * iexpEHiS + iexpS - 1) / iexpS : Nat) : Real) / (iexpS : Real) := by
        have hceil : hi * iexpEHiS ≤ ((hi * iexpEHiS + iexpS - 1) / iexpS) * iexpS := by
          have hmod := Nat.div_add_mod (hi * iexpEHiS + iexpS - 1) iexpS
          have hlt := Nat.mod_lt (hi * iexpEHiS + iexpS - 1) hSposN
          rw [Nat.mul_comm] at hmod
          omega
        have h1 : (hi : Real) * (iexpEHiS : Real) ≤
            (((hi * iexpEHiS + iexpS - 1) / iexpS : Nat) : Real) * (iexpS : Real) := by
          exact_mod_cast hceil
        have h3 : ((hi : Real) / (iexpS : Real)) * ((iexpEHiS : Real) / (iexpS : Real)) ≤
            (((hi * iexpEHiS + iexpS - 1) / iexpS : Nat) : Real) / (iexpS : Real) := by
          rw [div_mul_div_comm, div_le_div_iff₀ (mul_pos hSpos hSpos) hSpos]
          nlinarith
        calc e * Real.exp 1
            ≤ ((hi : Real) / (iexpS : Real)) * ((iexpEHiS : Real) / (iexpS : Real)) :=
              mul_le_mul hhi iexp_exp_lt_eHiS.le he1_nn (by positivity)
          _ ≤ (((hi * iexpEHiS + iexpS - 1) / iexpS : Nat) : Real) / (iexpS : Real) := h3
      have hstep := ih ((lo * iexpRLoS) / iexpS) ((hi * iexpEHiS + iexpS - 1) / iexpS) k'
        hrest (by omega)
        (r * ((iexpE150 : Real) / (iexpD150 : Real)))
        (e * Real.exp 1)
        (mul_nonneg hr0 hr1_nn)
        (mul_nonneg he0 he1_nn)
        hlo_step hhi_step
        (mul_le_mul hre hre1 hr1_nn he0)
      simpa [pow_succ', mul_assoc] using hstep

/-- Exact floor theorem for `iexp` across all integers `0 ≤ X < 340`. -/
theorem iexp_exact_floor (X : Int) (hX0 : 0 ≤ X) (hX340 : X < 340) :
    tdiv ((iexpE150 : Int) ^ X.toNat) ((10 : Int) ^ (X * 150).toNat) = ⌊Fbm.exp X⌋₀ := by
  have h10pos : (0 : Int) < (10 : Int) ^ (X * 150).toNat := by positivity
  rw [tdiv_eq_trunc_div _ _ h10pos]
  have hSpos : (0 : Real) < (iexpS : Real) := by unfold iexpS; positivity
  have hbase := iexpCheckStep_sound 340 iexpS iexpS X.toNat iexpCheck_340 (by omega)
    1 1 (by norm_num) (by norm_num)
    (by rw [div_self hSpos.ne'])
    (by rw [div_self hSpos.ne'])
    (le_refl 1)
  have hpow_lhs : ((iexpE150 : Real) ^ X.toNat) / ((10 : Real) ^ (X * 150).toNat) =
      1 * ((iexpE150 : Real) / (iexpD150 : Real)) ^ X.toNat := by
    have hmul : (X * 150).toNat = 150 * X.toNat := by omega
    rw [one_mul, div_pow, hmul, show iexpD150 = 10 ^ 150 from rfl, Nat.cast_pow, Nat.cast_ofNat, ← pow_mul]
  have hpow_rhs : Fbm.exp X = 1 * (Real.exp 1) ^ X.toNat := by
    unfold Fbm.exp
    rw [one_mul, ← Real.exp_nat_mul, mul_one]
    congr 1
    have hXnat : ((X.toNat : Nat) : Int) = X := Int.toNat_of_nonneg hX0
    calc (X : Real) = (((X.toNat : Nat) : Int) : Real) := by rw [hXnat]
      _ = (X.toNat : Real) := by push_cast; rfl
  rw [show (((iexpE150 : Int) ^ X.toNat : Int) : Real) = (iexpE150 : Real) ^ X.toNat by push_cast; rfl,
      show (((10 : Int) ^ (X * 150).toNat : Int) : Real) = (10 : Real) ^ (X * 150).toNat by push_cast; rfl,
      hpow_lhs, hpow_rhs]
  exact hbase

macro "iexp_proof" : tactic => `(tactic| fbm_unscoped (
   have h10 : (10 : Int) ^ (X*150).toNat ≠ 0 := (by positivity);
   fbm_peel;
   intro s q inp orc acts defs' hpre;
   obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre;
   exact ⟨congrArg (· :: rest) (by simpa [iexpE150] using iexp_exact_floor X hw.1 hw.2), rfl, rfl, rfl⟩
))

macro "nexp_proof" : tactic => `(tactic| fbm_unscoped (
   have hM : (if 1 < |X| then ⌊Fbm.log2 |X|⌋₀ + 1 else 0) = (nexpM X : Int) := nexpM_eq X; have hK : |X| * 2 + (N + 40) = (nexpK N X : Int) := nexpK_eq N X hw; have hAbs : 0 ≤ |X| := abs_nonneg X; have hKnn : 0 ≤ |X| * 2 + (N + 40) := (by omega); set m : Int := if 1 < |X| then ⌊Fbm.log2 |X|⌋₀ + 1 else 0; have hmnn : 0 ≤ m := (by dsimp [m]; if hm1 : 1 < |X| then (rw [if_pos hm1]; have h1 : ⌊Fbm.log2 |X|⌋₀ = (Nat.log2 X.natAbs : Int) := (by rw [Int.abs_eq_natAbs]; exact floor_log2_natAbs X); omega) else rw [if_neg hm1]); unfold nexpProg; simp only [List.append_assoc, List.singleton_append]; refine Spec.seq (p1 := [Tok.swap, Tok.dup, Tok.qpush, Tok.swap, Tok.dup, Tok.dup, Tok.push 0, Tok.lt, Tok.push lit0, Tok.cond, Tok.dup, Tok.push 1, Tok.gt, Tok.push lit1, Tok.push lit2, Tok.swap, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.push lit3, Tok.cond, Tok.drop, Tok.eval]) (s1 := m :: X :: N :: rest) (q1 := N :: qq) (acts1 := []) (d1 := defs) (by fbm_peel; refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: X :: N :: rest) (q1 := N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X < 0 <;> [(refine Spec.cond_nonzero_head (by simp [hX]) hlookupLit0 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_neg hX]); (refine Spec.cond_zero_head (by simp [hX]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_nonneg (le_of_not_gt hX)])]) ?_; fbm_peel; if h : 1 < |X| then (have hflag : (if |X| > 1 then (1 : Int) else 0) = 1 := (by simp [h]); refine Spec.cond_nonzero_head (by omega) hlookupLit3 (by fbm_peel) ?_; fbm_peel; refine Spec.eval_head (S := (⌊Fbm.log2 |X|⌋₀ + 1) :: X :: N :: rest) (defs' := defs) hlookupLit1 (by refine Spec.call_head (S := ⌊Fbm.log2 |X|⌋₀ :: X :: N :: rest) (defs' := defs) hself__x5f__log2 (by exact _x5f__log2_effect defs |X| (X :: N :: rest) hAbs (N :: qq) self__x5f__log2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 hself__x5f__log2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2) ?_; fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h]) else (have hflag : (if |X| > 1 then (1 : Int) else 0) = 0 := (by simp [h]); refine Spec.cond_zero_head hflag ?_; fbm_peel; refine Spec.eval_head (S := (0 : Int) :: X :: N :: rest) (defs' := defs) hlookupLit2 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h])) ?_; fbm_peel; refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: X :: (N + 40) :: m :: rest) (q1 := m :: N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X < 0 <;> [(refine Spec.cond_nonzero_head (by simp [hX]) hlookupLit4 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_neg hX]); (refine Spec.cond_zero_head (by simp [hX]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_nonneg (le_of_not_gt hX)])]) ?_; fbm_peel; refine Spec.call_head (S := (hornerQ ((2 : Int) ^ m.toNat) 1 (|X| * 2 + (N + 40))) :: (hornerP X ((2 : Int) ^ m.toNat) 1 1 (|X| * 2 + (N + 40))) :: ((2 : Int) ^ m.toNat) :: X :: rest) (defs' := defs) hself__x5f__horner (by exact _x5f__horner_effect defs X ((2 : Int) ^ m.toNat) 1 1 (|X| * 2 + (N + 40)) rest hKnn (m :: N :: qq) self__x5f__horner _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 hself__x5f__horner hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2) ?_; fbm_peel; refine Spec.call_head (S := ((hornerQ ((2 : Int) ^ m.toNat) 1 (|X| * 2 + (N + 40))) ^ ((shl 1 m).toNat)) :: ((hornerP X ((2 : Int) ^ m.toNat) 1 1 (|X| * 2 + (N + 40))) ^ ((shl 1 m).toNat)) :: ((2 : Int) ^ m.toNat) :: X :: rest) (defs' := defs) hself__x5f__square__loop2 (by exact _x5f__square__loop2_effect defs (hornerP X ((2 : Int) ^ m.toNat) 1 1 (|X| * 2 + (N + 40))) (hornerQ ((2 : Int) ^ m.toNat) 1 (|X| * 2 + (N + 40))) m (((2 : Int) ^ m.toNat) :: X :: rest) hmnn (N :: qq) self__x5f__square__loop2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__square__loop2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2) ?_; have hQne : ((hornerQ ((2 : Int) ^ m.toNat) 1 (|X| * 2 + (N + 40))) ^ ((shl 1 m).toNat)) ≠ 0 := (by apply pow_ne_zero; rw [hornerQ_1]; exact ne_of_gt (mul_pos (pow_pos (pow_pos (by norm_num : (0:Int) < 2) _) _) (by exact_mod_cast Nat.factorial_pos _))); fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; refine ⟨nexpCalc N X, ?_, rfl, rfl, rfl, nexp_off_by_one N X hw⟩; rw [nexpCalc_eq_tdiv N X hw, hM, hK]; simp only [Int.toNat_natCast]
))

macro "cosh_pair_proof" : tactic => `(tactic| fbm_unscoped (
   have hM : (if 1 < |X| then ⌊Fbm.log2 |X|⌋₀ + 1 else 0) = (nexpM X : Int) := nexpM_eq X;
   have hK : |X| * 2 + (N + 40) = (nexpK N X : Int) := nexpK_eq N X hw;
   have hAbs : 0 ≤ |X| := abs_nonneg X;
   have hAbsN : |-1 * X| = |X| := (by rw [show (-1 : Int) * X = -X by ring, abs_neg]);
   have hKnn : 0 ≤ |X| * 2 + (N + 40) := (by omega);
   set m : Int := if 1 < |X| then ⌊Fbm.log2 |X|⌋₀ + 1 else 0;
   have hmnn : 0 ≤ m := (by dsimp [m]; if hm1 : 1 < |X| then (rw [if_pos hm1]; have h1 : ⌊Fbm.log2 |X|⌋₀ = (Nat.log2 X.natAbs : Int) := (by rw [Int.abs_eq_natAbs]; exact floor_log2_natAbs X); omega) else rw [if_neg hm1]);
   have hMn : nexpM X = m.toNat := (by omega);
   set V : Int := (2 : Int) ^ m.toNat;
   set K : Int := |X| * 2 + (N + 40);
   set Pp : Int := (hornerP X V 1 1 K) ^ (shl 1 m).toNat;
   set Pn : Int := (hornerP (-1 * X) V 1 1 K) ^ (shl 1 m).toNat;
   set Q : Int := (hornerQ V 1 K) ^ (shl 1 m).toNat;
   have hbr1 : Spec [Tok.cond, Tok.drop, Tok.eval] (fun s q _ _ a d => s = lit3 :: (if |X| > 1 then (1 : Int) else 0) :: lit1 :: lit2 :: |X| :: X :: N :: rest ∧ q = N :: X :: N :: qq ∧ a = [] ∧ d = defs) (fun s' q' a d => s' = m :: X :: N :: rest ∧ q' = N :: X :: N :: qq ∧ a = [] ∧ d = defs) := (by if h : 1 < |X| then (have hflag : (if |X| > 1 then (1 : Int) else 0) = 1 := (by simp [h]); refine Spec.cond_nonzero_head (by rw [hflag]; decide) hlookupLit3 (by fbm_peel) ?_; fbm_peel; refine Spec.eval_head (S := (⌊Fbm.log2 |X|⌋₀ + 1) :: X :: N :: rest) (defs' := defs) hlookupLit1 (by refine Spec.call_head (S := ⌊Fbm.log2 |X|⌋₀ :: X :: N :: rest) (defs' := defs) hself__x5f__log2 (by exact _x5f__log2_effect defs |X| (X :: N :: rest) hAbs (N :: X :: N :: qq) self__x5f__log2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 hself__x5f__log2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2) ?_; fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h]) else (have hflag : (if |X| > 1 then (1 : Int) else 0) = 0 := (by simp [h]); refine Spec.cond_zero_head hflag ?_; fbm_peel; refine Spec.eval_head (S := (0 : Int) :: X :: N :: rest) (defs' := defs) hlookupLit2 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h]));
   have hbr2 : Spec [Tok.cond, Tok.drop, Tok.eval] (fun s q _ _ a d => s = lit8 :: (if |X| > 1 then (1 : Int) else 0) :: lit6 :: lit7 :: |X| :: (-1 * X) :: N :: Pp :: Q :: rest ∧ q = N :: qq ∧ a = [] ∧ d = defs) (fun s' q' a d => s' = m :: (-1 * X) :: N :: Pp :: Q :: rest ∧ q' = N :: qq ∧ a = [] ∧ d = defs) := (by if h : 1 < |X| then (have hflag : (if |X| > 1 then (1 : Int) else 0) = 1 := (by simp [h]); refine Spec.cond_nonzero_head (by rw [hflag]; decide) hlookupLit8 (by fbm_peel) ?_; fbm_peel; refine Spec.eval_head (S := (⌊Fbm.log2 |X|⌋₀ + 1) :: (-1 * X) :: N :: Pp :: Q :: rest) (defs' := defs) hlookupLit6 (by refine Spec.call_head (S := ⌊Fbm.log2 |X|⌋₀ :: (-1 * X) :: N :: Pp :: Q :: rest) (defs' := defs) hself__x5f__log2 (by exact _x5f__log2_effect defs |X| ((-1 * X) :: N :: Pp :: Q :: rest) hAbs (N :: qq) self__x5f__log2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 hself__x5f__log2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2) ?_; fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h]) else (have hflag : (if |X| > 1 then (1 : Int) else 0) = 0 := (by simp [h]); refine Spec.cond_zero_head hflag ?_; fbm_peel; refine Spec.eval_head (S := (0 : Int) :: (-1 * X) :: N :: Pp :: Q :: rest) (defs' := defs) hlookupLit7 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [m, h]));
   unfold _x5f__cosh__pairProg;
   simp only [List.append_assoc, List.singleton_append];
   fbm_peel;
   refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: X :: N :: rest) (q1 := N :: X :: N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X < 0 <;> [(refine Spec.cond_nonzero_head (by simp [hX]) hlookupLit0 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_neg hX]); (refine Spec.cond_zero_head (by simp [hX]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_nonneg (le_of_not_gt hX)])]) ?_;
   fbm_peel;
   refine Spec.seq hbr1 ?_;
   fbm_peel;
   refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: X :: (N + 40) :: m :: rest) (q1 := N :: X :: N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X < 0 <;> [(refine Spec.cond_nonzero_head (by simp [hX]) hlookupLit4 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_neg hX]); (refine Spec.cond_zero_head (by simp [hX]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; simp [abs_of_nonneg (le_of_not_gt hX)])]) ?_;
   fbm_peel;
   refine Spec.call_head (S := Pp :: Q :: rest) (defs' := defs) hself__x5f__exp__sq (by exact _x5f__exp__sq_effect defs V K m X rest ⟨hKnn, hmnn⟩ (N :: X :: N :: qq) self__x5f__exp__sq self__x5f__horner self__x5f__square__loop2 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__exp__sq hself__x5f__horner hself__x5f__square__loop2 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2) ?_;
   fbm_peel;
   refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: (-1 * X) :: N :: Pp :: Q :: rest) (q1 := N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X * -1 < 0 <;> [(refine Spec.cond_nonzero_head (by rw [if_pos (by omega)]; decide) hlookupLit5 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; rw [show |X| = |X * -1| by rw [Int.mul_comm, hAbsN], abs_of_neg hX]; exact ⟨by ring, rfl, rfl, rfl⟩); (refine Spec.cond_zero_head (by rw [if_neg (by omega)]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; rw [show |X| = |X * -1| by rw [Int.mul_comm, hAbsN], abs_of_nonneg (le_of_not_gt hX)]; exact ⟨by ring, rfl, rfl, rfl⟩)]) ?_;
   fbm_peel;
   refine Spec.seq hbr2 ?_;
   fbm_peel;
   refine Spec.seq (p1 := [Tok.cond]) (s1 := |X| :: (-1 * X) :: (N + 40) :: m :: Pp :: Q :: rest) (q1 := N :: qq) (acts1 := []) (d1 := defs) (by by_cases hX : X * -1 < 0 <;> [(refine Spec.cond_nonzero_head (by rw [if_pos (by omega)]; decide) hlookupLit9 (by fbm_peel) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; rw [show |X| = |X * -1| by rw [Int.mul_comm, hAbsN], abs_of_neg hX]; exact ⟨by ring, rfl, rfl, rfl⟩); (refine Spec.cond_zero_head (by rw [if_neg (by omega)]) ?_; fbm_peel; intro s q inp orc acts defs' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; rw [show |X| = |X * -1| by rw [Int.mul_comm, hAbsN], abs_of_nonneg (le_of_not_gt hX)]; exact ⟨by ring, rfl, rfl, rfl⟩)]) ?_;
   fbm_peel;
   refine Spec.call_head (S := Pn :: Q :: Pp :: Q :: rest) (defs' := defs) hself__x5f__exp__sq (by exact _x5f__exp__sq_effect defs V K m (-1 * X) (Pp :: Q :: rest) ⟨hKnn, hmnn⟩ (N :: qq) self__x5f__exp__sq self__x5f__horner self__x5f__square__loop2 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__exp__sq hself__x5f__horner hself__x5f__square__loop2 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2) ?_;
   fbm_peel;
   intro s q inp orc acts defs' hpre;
   obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre;
   refine ⟨?_, rfl, rfl, rfl⟩;
   have hshl1 : shl 1 (nexpM X : Int) = V := (by rw [shl_one_pow (nexpM X : Int) (by exact_mod_cast Nat.zero_le _), Int.toNat_natCast, hMn]);
   have hshl2 : (shl 1 (nexpM X : Int)).toNat = (shl 1 m).toNat := (by rw [← hM]);
   rw [hshl2, hshl1];
   dsimp only [Pn, Pp, Q];
   rw [← hK]; simp only [Int.mul_comm (hornerQ V 1 K ^ (shl 1 m).toNat) 2]
))

macro "ncosh_proof" : tactic => `(tactic| fbm_unscoped (
   have hQpos : 0 < (hornerQ (shl 1 (nexpM X : Int)) 1 (nexpK N X : Int)) ^ (shl 1 (nexpM X : Int)).toNat := (by rw [shl_one_pow (nexpM X : Int) (by exact_mod_cast Nat.zero_le _)]; apply pow_pos; rw [hornerQ_1]; simp only [Int.toNat_natCast]; positivity);
   have h2Qne : 2 * (hornerQ (shl 1 (nexpM X : Int)) 1 (nexpK N X : Int)) ^ (shl 1 (nexpM X : Int)).toNat ≠ 0 := (by omega);
   unfold ncoshProg;
   simp only [List.append_assoc, List.singleton_append];
   refine Spec.call_head (S := _) (defs' := defs) hself__x5f__cosh__pair (by exact _x5f__cosh__pair_effect defs N X rest hw qq self__x5f__cosh__pair self__x5f__exp__sq self__x5f__horner self__x5f__log2 self__x5f__square__loop2 _x5f__cosh__pair_lit0 _x5f__cosh__pair_lit1 _x5f__cosh__pair_lit2 _x5f__cosh__pair_lit3 _x5f__cosh__pair_lit4 _x5f__cosh__pair_lit5 _x5f__cosh__pair_lit6 _x5f__cosh__pair_lit7 _x5f__cosh__pair_lit8 _x5f__cosh__pair_lit9 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__cosh__pair hself__x5f__exp__sq hself__x5f__horner hself__x5f__log2 hself__x5f__square__loop2 hlookup_x5f__cosh__pairLit0 hlookup_x5f__cosh__pairLit1 hlookup_x5f__cosh__pairLit2 hlookup_x5f__cosh__pairLit3 hlookup_x5f__cosh__pairLit4 hlookup_x5f__cosh__pairLit5 hlookup_x5f__cosh__pairLit6 hlookup_x5f__cosh__pairLit7 hlookup_x5f__cosh__pairLit8 hlookup_x5f__cosh__pairLit9 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2) ?_;
   fbm_peel;
   intro s q inp orc acts defs' hpre;
   obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre;
   refine ⟨ncoshCalc N X, ?_, rfl, rfl, rfl, ncosh_off_by_one N X hw⟩;
   rw [ncoshCalc_eq_tdiv N X hw, shl_one_pow (nexpM X : Int) (by exact_mod_cast Nat.zero_le _)]; simp only [Int.toNat_natCast]
))

macro "nsinh_proof" : tactic => `(tactic| fbm_unscoped (
   have hQpos : 0 < (hornerQ (shl 1 (nexpM X : Int)) 1 (nexpK N X : Int)) ^ (shl 1 (nexpM X : Int)).toNat := (by rw [shl_one_pow (nexpM X : Int) (by exact_mod_cast Nat.zero_le _)]; apply pow_pos; rw [hornerQ_1]; simp only [Int.toNat_natCast]; positivity);
   have h2Qne : 2 * (hornerQ (shl 1 (nexpM X : Int)) 1 (nexpK N X : Int)) ^ (shl 1 (nexpM X : Int)).toNat ≠ 0 := (by omega);
   unfold nsinhProg;
   simp only [List.append_assoc, List.singleton_append];
   refine Spec.call_head (S := _) (defs' := defs) hself__x5f__cosh__pair (by exact _x5f__cosh__pair_effect defs N X rest hw qq self__x5f__cosh__pair self__x5f__exp__sq self__x5f__horner self__x5f__log2 self__x5f__square__loop2 _x5f__cosh__pair_lit0 _x5f__cosh__pair_lit1 _x5f__cosh__pair_lit2 _x5f__cosh__pair_lit3 _x5f__cosh__pair_lit4 _x5f__cosh__pair_lit5 _x5f__cosh__pair_lit6 _x5f__cosh__pair_lit7 _x5f__cosh__pair_lit8 _x5f__cosh__pair_lit9 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__cosh__pair hself__x5f__exp__sq hself__x5f__horner hself__x5f__log2 hself__x5f__square__loop2 hlookup_x5f__cosh__pairLit0 hlookup_x5f__cosh__pairLit1 hlookup_x5f__cosh__pairLit2 hlookup_x5f__cosh__pairLit3 hlookup_x5f__cosh__pairLit4 hlookup_x5f__cosh__pairLit5 hlookup_x5f__cosh__pairLit6 hlookup_x5f__cosh__pairLit7 hlookup_x5f__cosh__pairLit8 hlookup_x5f__cosh__pairLit9 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2) ?_;
   fbm_peel;
   intro s q inp orc acts defs' hpre;
   obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre;
   refine ⟨nsinhCalc N X, ?_, rfl, rfl, rfl, nsinh_off_by_one N X hw⟩;
   rw [nsinhCalc_eq_tdiv N X hw, shl_one_pow (nexpM X : Int) (by exact_mod_cast Nat.zero_le _)]; simp only [Int.toNat_natCast]
))

macro "icosh_proof" : tactic => `(tactic| fbm_unscoped (
   unfold icoshProg;
   simp only [List.append_assoc];
   fbm_peel;
   intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre;
   obtain ⟨hs, hq, ha, hd⟩ := hpre;
   rw [hs, hq, ha, hd];
   obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ := ncosh_effect defs 0 X rest (by omega) qq self__x5f__cosh__pair self__x5f__exp__sq self__x5f__horner self__x5f__log2 self__x5f__square__loop2 self_ncosh _x5f__cosh__pair_lit0 _x5f__cosh__pair_lit1 _x5f__cosh__pair_lit2 _x5f__cosh__pair_lit3 _x5f__cosh__pair_lit4 _x5f__cosh__pair_lit5 _x5f__cosh__pair_lit6 _x5f__cosh__pair_lit7 _x5f__cosh__pair_lit8 _x5f__cosh__pair_lit9 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__cosh__pair hself__x5f__exp__sq hself__x5f__horner hself__x5f__log2 hself__x5f__square__loop2 hself_ncosh hlookup_x5f__cosh__pairLit0 hlookup_x5f__cosh__pairLit1 hlookup_x5f__cosh__pairLit2 hlookup_x5f__cosh__pairLit3 hlookup_x5f__cosh__pairLit4 hlookup_x5f__cosh__pairLit5 hlookup_x5f__cosh__pairLit6 hlookup_x5f__cosh__pairLit7 hlookup_x5f__cosh__pairLit8 hlookup_x5f__cosh__pairLit9 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2 Rr qq2 inp orc [] defs (X :: 0 :: rest) qq ⟨rfl, rfl, rfl, rfl⟩;
   obtain ⟨Y, hs1, hq1, ha1, hd1, hY⟩ := hpost;
   refine ⟨fb + 1, s1, q1, a1, d1, ⟨Y, hs1, hq1, ha1, hd1, (by simpa using hY)⟩, ?_⟩;
   intro inp1 orc1;
   simp only [execQ, hself_ncosh, sysCont_dispatchBody hself_ncosh];
   simpa using hue inp1 orc1
))

macro "isinh_proof" : tactic => `(tactic| fbm_unscoped (
   unfold isinhProg;
   simp only [List.append_assoc];
   fbm_peel;
   intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre;
   obtain ⟨hs, hq, ha, hd⟩ := hpre;
   rw [hs, hq, ha, hd];
   obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ := nsinh_effect defs 0 X rest (by omega) qq self__x5f__cosh__pair self__x5f__exp__sq self__x5f__horner self__x5f__log2 self__x5f__square__loop2 self_nsinh _x5f__cosh__pair_lit0 _x5f__cosh__pair_lit1 _x5f__cosh__pair_lit2 _x5f__cosh__pair_lit3 _x5f__cosh__pair_lit4 _x5f__cosh__pair_lit5 _x5f__cosh__pair_lit6 _x5f__cosh__pair_lit7 _x5f__cosh__pair_lit8 _x5f__cosh__pair_lit9 _x5f__horner_lit0 _x5f__horner_lit1 _x5f__horner_lit2 _x5f__log2_lit0 _x5f__log2_lit1 _x5f__log2_lit2 _x5f__square__loop2_lit0 _x5f__square__loop2_lit1 _x5f__square__loop2_lit2 hself__x5f__cosh__pair hself__x5f__exp__sq hself__x5f__horner hself__x5f__log2 hself__x5f__square__loop2 hself_nsinh hlookup_x5f__cosh__pairLit0 hlookup_x5f__cosh__pairLit1 hlookup_x5f__cosh__pairLit2 hlookup_x5f__cosh__pairLit3 hlookup_x5f__cosh__pairLit4 hlookup_x5f__cosh__pairLit5 hlookup_x5f__cosh__pairLit6 hlookup_x5f__cosh__pairLit7 hlookup_x5f__cosh__pairLit8 hlookup_x5f__cosh__pairLit9 hlookup_x5f__hornerLit0 hlookup_x5f__hornerLit1 hlookup_x5f__hornerLit2 hlookup_x5f__log2Lit0 hlookup_x5f__log2Lit1 hlookup_x5f__log2Lit2 hlookup_x5f__square__loop2Lit0 hlookup_x5f__square__loop2Lit1 hlookup_x5f__square__loop2Lit2 Rr qq2 inp orc [] defs (X :: 0 :: rest) qq ⟨rfl, rfl, rfl, rfl⟩;
   obtain ⟨Y, hs1, hq1, ha1, hd1, hY⟩ := hpost;
   refine ⟨fb + 1, s1, q1, a1, d1, ⟨Y, hs1, hq1, ha1, hd1, (by simpa using hY)⟩, ?_⟩;
   intro inp1 orc1;
   simp only [execQ, hself_nsinh, sysCont_dispatchBody hself_nsinh];
   simpa using hue inp1 orc1
))
