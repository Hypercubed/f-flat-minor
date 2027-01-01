import Fbm.Arith
import Fbm.Prover
open scoped Fbm
attribute [-simp] Order.lt_two_iff

theorem gcd_mod_step {A B : Int} (hA : 0 ≤ A) (hB : 0 < B) :
    Fbm.gcd A B = Fbm.gcd B (tmod A B) := by
  have hmod : tmod A B = A % B := by
    unfold tmod
    have hn : ¬ A < 0 := by omega
    simp only [hn, ite_false]
    have ha' : ((A.natAbs : Nat) : Int) = A := Int.natAbs_of_nonneg hA
    have hb' : ((B.natAbs : Nat) : Int) = B := Int.natAbs_of_nonneg (le_of_lt hB)
    show ((A.natAbs % B.natAbs : Nat) : Int) = A % B
    rw [Int.natCast_emod, ha', hb']
  unfold Fbm.gcd
  have hnn : 0 ≤ tmod A B := by rw [hmod]; exact Int.emod_nonneg A (by omega)
  have hx : (tmod A B).natAbs = A.natAbs % B.natAbs := by
    rw [hmod]
    have : ((A % B).natAbs : Nat) = A.natAbs % B.natAbs := by
      have e1 : (A % B).natAbs = ((A % B).toNat) := by omega
      have e2 : A % B = ((A.natAbs % B.natAbs : Nat) : Int) := by
        rw [Int.natCast_emod]
        have ha' : ((A.natAbs : Nat) : Int) = A := Int.natAbs_of_nonneg hA
        have hb' : ((B.natAbs : Nat) : Int) = B := Int.natAbs_of_nonneg (le_of_lt hB)
        rw [ha', hb']
      omega
    omega
  rw [hx]
  have e : Nat.gcd A.natAbs B.natAbs = Nat.gcd B.natAbs (A.natAbs % B.natAbs) := by
    rw [Nat.gcd_comm A.natAbs B.natAbs, Nat.gcd_rec, Nat.gcd_comm]
  exact_mod_cast e

theorem gcd_mod_zero {A B : Int} (hA : 0 ≤ A) (hB : 0 < B) (h : tmod A B = 0) :
    Fbm.gcd A B = B := by
  have hmod : tmod A B = A % B := by
    unfold tmod
    have hn : ¬ A < 0 := by omega
    simp only [hn, ite_false]
    have ha' : ((A.natAbs : Nat) : Int) = A := Int.natAbs_of_nonneg hA
    have hb' : ((B.natAbs : Nat) : Int) = B := Int.natAbs_of_nonneg (le_of_lt hB)
    show ((A.natAbs % B.natAbs : Nat) : Int) = A % B
    rw [Int.natCast_emod, ha', hb']
  rw [hmod] at h
  have hdvd : B ∣ A := Int.dvd_of_emod_eq_zero h
  have hn : B.natAbs ∣ A.natAbs := Int.natAbs_dvd_natAbs.mpr hdvd
  unfold Fbm.gcd
  have e : Nat.gcd A.natAbs B.natAbs = B.natAbs := Nat.gcd_eq_right hn
  have e2 : ((B.natAbs : Nat) : Int) = B := Int.natAbs_of_nonneg (le_of_lt hB)
  rw [e, e2]


theorem gcd_neg_left (A B : Int) : Fbm.gcd (-A) B = Fbm.gcd A B := by
  unfold Fbm.gcd; simp [Int.natAbs_neg]
theorem gcd_neg_right (A B : Int) : Fbm.gcd A (-B) = Fbm.gcd A B := by
  unfold Fbm.gcd; simp [Int.natAbs_neg]


theorem gcd_abs (A B : Int) : Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) = Fbm.gcd A B := by
  unfold Fbm.gcd
  have hA : (if A < 0 then -1*A else A).natAbs = A.natAbs := by split <;> simp [Int.natAbs_neg]
  have hB : (if B < 0 then -1*B else B).natAbs = B.natAbs := by split <;> simp [Int.natAbs_neg]
  rw [hA, hB]


theorem fbm_gcd_zero_right (X : Int) (h : 0 ≤ X) : Fbm.gcd X 0 = X := by
  unfold Fbm.gcd
  have e : Nat.gcd X.natAbs 0 = X.natAbs := Nat.gcd_zero_right _
  have e2 : ((X.natAbs : Nat) : Int) = X := Int.natAbs_of_nonneg h
  simp only [Int.natAbs_zero]
  rw [e, e2]

theorem fbm_abs_ite (x : Int) : |x| = if x < 0 then -x else x := by
  by_cases h : x < 0
  · rw [abs_of_neg h]; simp [h]
  · have h2 : 0 ≤ x := by omega
    rw [abs_of_nonneg h2]; simp [h]

theorem fbm_abs_mul_rev (a b : Int) : |a| * |b| = |a * b| := by rw [abs_mul]

macro "gcd_t_proof" : tactic => `(tactic| fbm_unscoped (
  have key : ∀ (m : Nat) (A B : Int) (qq : Stack), 0 ≤ A → 0 < B → (A.natAbs + 2*B.natAbs) = m →
    Spec (_x5f__tProg lit0)
      (fun st qu x x_1 acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [0] ++ [Fbm.gcd A B] ++ rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro A B qq hA hB hm
      have hmod : tmod A B = A % B := by
        unfold tmod
        have hn : ¬ A < 0 := by omega
        simp only [hn, ite_false]
        have ha' : ((A.natAbs : Nat) : Int) = A := Int.natAbs_of_nonneg hA
        have hb' : ((B.natAbs : Nat) : Int) = B := Int.natAbs_of_nonneg (le_of_lt hB)
        show ((A.natAbs % B.natAbs : Nat) : Int) = A % B
        rw [Int.natCast_emod, ha', hb']
      have hrnn : 0 ≤ tmod A B := by rw [hmod]; exact Int.emod_nonneg A (by omega)
      have hrlt : tmod A B < B := by rw [hmod]; exact Int.emod_lt_of_pos A hB
      have hgcdstep : Fbm.gcd A B = Fbm.gcd B (tmod A B) := gcd_mod_step hA hB
      if hr : tmod A B ≠ 0 then
        have hlt : B.natAbs + 2*(tmod A B).natAbs < A.natAbs + 2*B.natAbs := by
          have hcase : A < B ∨ B ≤ A := by omega
          rcases hcase with hlt2 | hge
          · have heq : tmod A B = A := by rw [hmod]; exact Int.emod_eq_of_lt hA hlt2
            have h3 : (tmod A B).natAbs = A.natAbs := by omega
            omega
          · have h4 : (tmod A B).natAbs < B.natAbs := by omega
            omega
        have hrpos : 0 < tmod A B := by omega
        have hltm : B.natAbs + 2*(tmod A B).natAbs < m := by omega
        have ihCall := ih (B.natAbs + 2*(tmod A B).natAbs) hltm B (tmod A B) qq (by omega) hrpos rfl
        have hpostc : ∀ (s' q' : Stack) (acts' : List IOAction) (d' : Defs),
            (s' = [0] ++ [Fbm.gcd B (tmod A B)] ++ rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) →
            (s' = [0] ++ [Fbm.gcd A B] ++ rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
          intro s' q' acts' d' h
          obtain ⟨h1, h2, h3, h4⟩ := h
          rw [← hgcdstep] at h1
          exact ⟨h1, h2, h3, h4⟩
        have ihCall2 := Spec.conseq ihCall (fun s q inp orc acts defs h => h) hpostc
        rw [hgcdstep]
        clear hmod hrnn hrlt hgcdstep hpostc ihCall2
        fbm_peel
        exact Spec.cond_nonzero_head hr hlookupLit0 (Spec.call_head hself__x5f__t ihCall (@Spec.nil (s0 := 0 :: Fbm.gcd B (tmod A B) :: rest) (q0 := qq) (a0 := []) (d0 := defs))) (@Spec.nil (s0 := 0 :: Fbm.gcd B (tmod A B) :: rest) (q0 := qq) (a0 := []) (d0 := defs))
      else
        have hzero : tmod A B = 0 := by omega
        have hg : Fbm.gcd A B = B := gcd_mod_zero hA hB hzero
        rw [hg]
        clear hmod hrnn hrlt hgcdstep hg
        fbm_peel
        rw [hzero]
        exact Spec.cond_zero_head rfl (@Spec.nil (s0 := 0 :: B :: rest) (q0 := qq) (a0 := []) (d0 := defs))
  exact key (A.natAbs + 2*B.natAbs) A B qq (by omega) (by omega) rfl
))

macro "gcd_proof" : tactic => `(tactic| fbm_unscoped (
  by_cases hfB : B ≠ 0
  · have hg : Fbm.gcd A B = Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) := by
      exact (gcd_abs A B).symm
    rw [hg]
    have hCbne : (if B < 0 then -1*B else B) ≠ 0 := by split <;> omega
    have hpos : 0 < (if B < 0 then -1*B else B) := by split <;> omega
    have hposA : (0:Int) ≤ (if A < 0 then -1*A else A) := by split <;> omega
    have h1 := abs_effect defs B (A :: rest) qq lit0 (if B < 0 then -1*B else B) hlookupLit0 rfl
    have h2 := abs_effect defs A ((if B < 0 then -1*B else B) :: rest) qq lit1 (if A < 0 then -1*A else A) hlookupLit1 rfl
    have hcall := _x5f__t_effect defs (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) rest (⟨hposA, hpos⟩) qq self__x5f__t _x5f__t_lit0 hself__x5f__t hlookup_x5f__tLit0
    refine Spec.seq (p1 := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond]) (p2 := [Tok.swap] ++ [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit1] ++ [Tok.cond] ++ [Tok.swap] ++ [Tok.dup] ++ [Tok.push lit2] ++ [Tok.cond] ++ [Tok.drop]) h1 ?_
    refine Spec.swap_head ?_
    refine Spec.seq (p1 := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit1] ++ [Tok.cond]) (p2 := [Tok.swap] ++ [Tok.dup] ++ [Tok.push lit2] ++ [Tok.cond] ++ [Tok.drop]) h2 ?_
    refine Spec.swap_head ?_
    refine Spec.dup_head ?_
    refine Spec.push_head ?_
    refine Spec.seq (p1 := [Tok.cond]) (p2 := [Tok.drop]) (Spec.cond_nonzero_head hCbne hlookupLit2 (Spec.call hself__x5f__t hcall) (@Spec.nil (s0 := 0 :: Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) :: rest) (q0 := qq) (a0 := []) (d0 := defs))) ?_
    refine Spec.drop_head ?_
    exact @Spec.nil (s0 := Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) :: rest) (q0 := qq) (a0 := []) (d0 := defs)
  · have hz : (if B < 0 then -1*B else B) = 0 := by split <;> omega
    have hg : Fbm.gcd A B = Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) := by
      exact (gcd_abs A B).symm
    have hz0 : Fbm.gcd (if A < 0 then -1*A else A) (if B < 0 then -1*B else B) = (if A < 0 then -1*A else A) := by
      have hb : (if B < 0 then -1*B else B) = 0 := hz
      rw [hb]
      exact fbm_gcd_zero_right _ (by split <;> omega)
    rw [hg, hz0]
    have hposA : (0:Int) ≤ (if A < 0 then -1*A else A) := by split <;> omega
    have h1 := abs_effect defs B (A :: rest) qq lit0 (if B < 0 then -1*B else B) hlookupLit0 rfl
    have h2 := abs_effect defs A ((if B < 0 then -1*B else B) :: rest) qq lit1 (if A < 0 then -1*A else A) hlookupLit1 rfl
    refine Spec.seq (p1 := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond]) (p2 := [Tok.swap] ++ [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit1] ++ [Tok.cond] ++ [Tok.swap] ++ [Tok.dup] ++ [Tok.push lit2] ++ [Tok.cond] ++ [Tok.drop]) h1 ?_
    refine Spec.swap_head ?_
    refine Spec.seq (p1 := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit1] ++ [Tok.cond]) (p2 := [Tok.swap] ++ [Tok.dup] ++ [Tok.push lit2] ++ [Tok.cond] ++ [Tok.drop]) h2 ?_
    refine Spec.swap_head ?_
    refine Spec.dup_head ?_
    refine Spec.push_head ?_
    refine Spec.seq (p1 := [Tok.cond]) (p2 := [Tok.drop]) (Spec.cond_zero_head hz (@Spec.nil (s0 := (if B < 0 then -1*B else B) :: (if A < 0 then -1*A else A) :: rest) (q0 := qq) (a0 := []) (d0 := defs))) ?_
    refine Spec.drop_head ?_
    exact @Spec.nil (s0 := (if A < 0 then -1*A else A) :: rest) (q0 := qq) (a0 := []) (d0 := defs)
))

macro "lcm_proof" : tactic => `(tactic| fbm_unscoped (
  unfold Fbm.lcm
  fbm_verify_sealed [dup2_effect, gcd_effect, abs_effect, fbm_abs_ite, fbm_abs_mul_rev]
))
