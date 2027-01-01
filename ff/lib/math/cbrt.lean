import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

/-- The Newton step, as the word computes it (all divisions are
    truncating; for `0 ≤ X`, `0 < N` they are Euclidean `/`). -/
def newtonStep (X N : Int) : Int := tdiv (tdiv X (N ^ 2) + N * 2) 3

/-- Newton step strictly decreases when `N` is above the root
    (`N ^ 3 > X`, i.e. `N > cbrt X`). -/
theorem newton_step_lt {X N : Int} (hX : 0 ≤ X) (hN : 1 ≤ N)
    (hgt : X < N ^ 3) : newtonStep X N < N := by
  unfold newtonStep
  have hN2 : (0 : Int) < N ^ 2 := pow_pos (by omega : (0 : Int) < N) 2
  have hnum : (0 : Int) ≤ X / N ^ 2 + N * 2 :=
    add_nonneg (Int.ediv_nonneg hX (le_of_lt hN2)) (by omega)
  rw [tdiv_eq_ediv hX hN2, tdiv_eq_ediv hnum (by omega : (0 : Int) < 3)]
  have hq : X / N ^ 2 < N := by
    rw [Int.ediv_lt_iff_lt_mul hN2]
    have hmul : N * N ^ 2 = N ^ 3 := by ring
    rw [hmul]
    exact hgt
  have hq1 : X / N ^ 2 ≤ N - 1 := by omega
  omega

/-- Newton step stays at or above the root when `N` is above it. -/
theorem newton_step_ge_root {X N : Int} (hX : 0 ≤ X) (hN : 1 ≤ N)
    (hgt : X < N ^ 3) : Fbm.cbrt X ≤ newtonStep X N := by
  have hdef : Fbm.cbrt X = (Fbm.cbrtNat X.toNat : Int) := by
    unfold Fbm.cbrt
    rw [if_pos hX]
  rw [hdef]
  unfold newtonStep
  have hN2 : (0 : Int) < N ^ 2 := pow_pos (by omega : (0 : Int) < N) 2
  have hnum : (0 : Int) ≤ X / N ^ 2 + N * 2 :=
    add_nonneg (Int.ediv_nonneg hX (le_of_lt hN2)) (by omega)
  rw [tdiv_eq_ediv hX hN2, tdiv_eq_ediv hnum (by omega : (0 : Int) < 3)]
  set r : Int := (Fbm.cbrtNat X.toNat : Int) with hr
  have hr3 : r ^ 3 ≤ X := by
    have h := cbrtNat_cube_le X.toNat
    have h2 : ((Fbm.cbrtNat X.toNat ^ 3 : Nat) : Int) ≤ (X.toNat : Int) := by
      exact_mod_cast h
    rw [Nat.cast_pow, Int.toNat_of_nonneg hX] at h2
    rw [hr]
    exact h2
  have hrN : r < N := by
    by_contra hcon
    push Not at hcon
    have hN3 : N ^ 3 ≤ r ^ 3 := by
      apply pow_le_pow_left₀ (by omega : (0 : Int) ≤ N) hcon 3
    omega
  have hkey : (3 * r - 2 * N) * N ^ 2 ≤ r ^ 3 := by
    have hd : N = r + (N - r) := by omega
    have hd1 : 1 ≤ N - r := by omega
    have hfactor : (3 * r - 2 * N) * N ^ 2
        = r ^ 3 - (3 * r * (N - r) ^ 2 + 2 * (N - r) ^ 3) := by
      rw [hd]; ring
    rw [hfactor]
    have hnn : 0 ≤ 3 * r * (N - r) ^ 2 + 2 * (N - r) ^ 3 := by positivity
    omega
  have hq : 3 * r - 2 * N ≤ X / N ^ 2 := by
    by_cases hc : 3 * r - 2 * N ≤ 0
    · have hq0 : 0 ≤ X / N ^ 2 := Int.ediv_nonneg hX (le_of_lt hN2)
      omega
    · push Not at hc
      rw [Int.le_ediv_iff_mul_le hN2]
      have : (3 * r - 2 * N) * N ^ 2 ≤ r ^ 3 := hkey
      omega
  omega

/-- Newton step does not decrease when `N` is at or below the root
    (`N ^ 3 ≤ X`, i.e. `N ≤ cbrt X`). -/
theorem newton_step_ge {X N : Int} (hX : 0 ≤ X) (hN : 1 ≤ N)
    (hle : N ^ 3 ≤ X) : N ≤ newtonStep X N := by
  unfold newtonStep
  have hN2 : (0 : Int) < N ^ 2 := pow_pos (by omega : (0 : Int) < N) 2
  have hnum : (0 : Int) ≤ X / N ^ 2 + N * 2 :=
    add_nonneg (Int.ediv_nonneg hX (le_of_lt hN2)) (by omega)
  rw [tdiv_eq_ediv hX hN2, tdiv_eq_ediv hnum (by omega : (0 : Int) < 3)]
  have hq : N ≤ X / N ^ 2 := by
    rw [Int.le_ediv_iff_mul_le hN2]
    have hmul : N * N ^ 2 = N ^ 3 := by ring
    rw [hmul]
    exact hle
  omega

macro "cbrt_loop_proof" : tactic => `(tactic| fbm_unscoped (
(have hX : (0 : Int) < X := (by omega); have hN : (0 : Int) < N := (by omega); have hle : Fbm.cbrt X ≤ N := (by omega); have hX0 : (0 : Int) ≤ X := (by omega); have hN1 : (1 : Int) ≤ N := (by omega); have key : ∀ (m : Nat) (N : Int) (qq : Stack), 0 < N → Fbm.cbrt X ≤ N → N.toNat = m → Spec (_x5f__loopProg lit0) (fun st qu x x_1 acts d => st = N :: X :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = [tdiv (tdiv X (Fbm.cbrt X ^ 2) + Fbm.cbrt X * 2) 3] ++ [Fbm.cbrt X] ++ [X] ++ rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := (by intro m; induction m using Nat.strongRecOn with | ind m ih => (intro N qq hN hle htoNat; have hN1i : (1 : Int) ≤ N := (by omega); if hT : tdiv (tdiv X (N ^ 2) + N * 2) 3 < N then (have hN3 : X < N ^ 3 := (by by_contra hcon; push_neg at hcon; have hge : tdiv (tdiv X (N ^ 2) + N * 2) 3 ≥ N := newton_step_ge hX0 hN1i hcon; omega); have hTge : Fbm.cbrt X ≤ tdiv (tdiv X (N ^ 2) + N * 2) 3 := newton_step_ge_root hX0 hN1i hN3; have hTpos : 0 < tdiv (tdiv X (N ^ 2) + N * 2) 3 := (by have hc1 : 1 ≤ Fbm.cbrt X := (by have hdef : Fbm.cbrt X = (Fbm.cbrtNat X.toNat : Int) := (by unfold Fbm.cbrt; rw [if_pos hX0]); rw [hdef]; have h := cbrtNat_pos (n := X.toNat) (by omega : 1 ≤ X.toNat); exact_mod_cast h); omega); have hTtoNat : (tdiv (tdiv X (N ^ 2) + N * 2) 3).toNat < m := (by rw [← htoNat]; exact (Int.toNat_lt_toNat (by omega : (0 : Int) < N)).mpr hT); have ihCall := ih (tdiv (tdiv X (N ^ 2) + N * 2) 3).toNat hTtoNat (tdiv (tdiv X (N ^ 2) + N * 2) 3) qq hTpos hTge rfl; fbm_verify [_x5f__closer_effect, ihCall, ih]) else (have hNeq : N = Fbm.cbrt X := (by by_contra hne; have hgt : Fbm.cbrt X < N := (by omega); have hN3 : X < N ^ 3 := (by have h1 : X < (Fbm.cbrt X + 1) ^ 3 := cbrt_lt_succ_cube hX0; have hc0 : (0 : Int) ≤ Fbm.cbrt X := cbrt_nonneg hX0; have h2 : (Fbm.cbrt X + 1) ^ 3 ≤ N ^ 3 := cube_mono (by omega : (0 : Int) ≤ Fbm.cbrt X + 1) (by omega : Fbm.cbrt X + 1 ≤ N); omega); have hTlt : tdiv (tdiv X (N ^ 2) + N * 2) 3 < N := newton_step_lt hX0 hN1i hN3; omega); fbm_verify [_x5f__closer_effect]))); (simp only [tdiv_real_floor] at key; exact key N.toNat N qq hN hle rfl))
)) 

macro "cbrt_cbrtn_proof" : tactic => `(tactic| fbm_unscoped (
(
  have hX0 : (0 : Int) ≤ X := (by omega);
  if h : tdiv X 3 = 0 then
    (have hXlt3 : X < 3 := (by have h1 : X / 3 = 0 := (by rw [← tdiv_eq_ediv hX0 (by omega : (0 : Int) < 3)]; exact h); omega);
     have hcr1 : Fbm.cbrt X ≤ 1 := cbrt_le_one hX0 (by omega : X ≤ 2);
     fbm_verify [_x5f__loop_effect])
  else
    (have hX3 : 3 ≤ X := (by have h1 : X / 3 ≠ 0 := (by rw [← tdiv_eq_ediv hX0 (by omega : (0 : Int) < 3)]; exact h); omega);
     have hcr : Fbm.cbrt X ≤ tdiv X 3 := (by rw [tdiv_eq_ediv hX0 (by omega : (0 : Int) < 3)]; exact cbrt_le_div3 hX3);
     have hNpos : 0 < tdiv X 3 := (by rw [tdiv_eq_ediv hX0 (by omega : (0 : Int) < 3)]; omega);
     fbm_verify [_x5f__loop_effect])
)
)) 

macro "cbrt_icbrt_proof" : tactic => `(tactic| fbm_unscoped (
(
  if hpos : 0 < X then
    (if h1 : 1 < X then
       (fbm_verify [_x5f__cbrtn_effect])
     else
       (have hX1 : X = 1 := (by omega);
        have hcr : Fbm.cbrt X = 1 := (by rw [hX1]; exact cbrt_small ⟨by omega, by omega⟩);
        fbm_verify [_x5f__cbrtn_effect]))
  else
    (if hzero : X = 0 then
       (subst hzero; fbm_verify [_x5f__cbrtn_effect])
     else
       (have hneg : X < 0 := (by omega);
        if h1 : -X > 1 then
          (have hcr : (-1 : Int) * Fbm.cbrt (-X) = Fbm.cbrt X := (by rw [cbrt_neg]; ring);
           fbm_verify [_x5f__cbrtn_effect])
        else
          (have hXm1 : X = -1 := (by omega);
           have hcr : Fbm.cbrt X = -1 := (by rw [hXm1]; exact cbrt_small ⟨by omega, by omega⟩);
           fbm_verify [_x5f__cbrtn_effect])))
)
)) 
