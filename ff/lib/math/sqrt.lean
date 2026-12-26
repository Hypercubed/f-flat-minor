import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

/- `Fbm.floor` + the `⌊e⌋₀` notation live in `Fbm.Arith` (generic
   math); this block keeps the sqrt-specific defs. -/
/-- Integer square root on Int: the computed integer root named by
    `floor_sqrt` below (effects write `⌊sqrt(N)⌋₀` for it).
    Defined from `Nat.sqrt` on `toNat`; callers require `0 ≤ n` so
    the conversion is exact. Same pattern as `igcd`: an opaque spec
    function for assumed/proved lemmas, not computed by `step`,
    hence not `@[simp]`. -/
def isqrt (a : Int) : Int := (Nat.sqrt a.toNat : Int)

/-- Exact (real) square root at spec level (F♭m effects write
    `⌊sqrt(N)⌋₀` for the integer root; `Fbm.sqrt` is the Lean-side
    name so the call emits with no per-function mapping branch).
    Lean core has no `Real`, so the real-number meaning is carried
    by documentation plus `floor_sqrt` below, not by computation:
    `Fbm.sqrt` unfolds to `isqrt`, and the truncation is taken
    explicitly at each use site via the `Fbm`-scoped `⌊e⌋₀`
    notation. Same pattern as `Fbm.gcd`/`isqrt`: opaque spec
    function, never computed by `step`, hence not `@[simp]`. -/
def Fbm.sqrt (a : Int) : Int := isqrt a

/-- Connecting lemma: truncating the exact root is the integer root.
    Marked `@[simp]` so the `fbm_verify` closer rewrites stated
    `⌊sqrt X⌋₀` goals to the `isqrt X` form the composition
    lemmas produce. Axioms: standard only. -/
@[simp] theorem floor_sqrt (a : Int) : Fbm.floor (Fbm.sqrt a) = isqrt a := by
  simp [Fbm.sqrt]

macro "nsqrt_proof" : tactic => `(tactic| fbm_unscoped (
   have harg : (0:Int) ≤ X * 10 ^ (N*2).toNat := Int.mul_nonneg hw.1 (Int.pow_nonneg (by decide));
   fbm_verify
))


/-! ## sqrt discharge: strong induction on n/4 (port of lean-proof/outputs/Isqrt.lean) -/

theorem mul_two_sq (s : Nat) : (2 * s) * (2 * s) = 4 * (s * s) := by
  simp [Nat.mul_assoc, Nat.mul_comm, Nat.mul_left_comm]

/-- One step of the algorithm, in pure Nat: if `s` is the square root of
    `n / 4`, then `pick`ing from `2 * s` gives the square root of `n`. -/
theorem sqrt_step (n q s : Nat)
    (hmod : n = 4 * q + n % 4)
    (hs1 : s * s ≤ q) (hs2 : q < (s + 1) * (s + 1)) :
    (if (2 * s + 1) * (2 * s + 1) ≤ n then 2 * s + 1 else 2 * s)
      * (if (2 * s + 1) * (2 * s + 1) ≤ n then 2 * s + 1 else 2 * s) ≤ n
    ∧ n < ((if (2 * s + 1) * (2 * s + 1) ≤ n then 2 * s + 1 else 2 * s) + 1)
      * ((if (2 * s + 1) * (2 * s + 1) ≤ n then 2 * s + 1 else 2 * s) + 1) := by
  have hlow : (2 * s) * (2 * s) ≤ n := by
    rw [mul_two_sq]
    have hle : 4 * (s * s) ≤ 4 * q := Nat.mul_le_mul_left 4 hs1
    omega
  have hup : n < (2 * s + 2) * (2 * s + 2) := by
    have h2e : (2 * s + 2) * (2 * s + 2) = 4 * ((s + 1) * (s + 1)) := by
      have e : 2 * s + 2 = 2 * (s + 1) := by omega
      rw [e, mul_two_sq]
    rw [h2e]
    omega
  by_cases hpick : (2 * s + 1) * (2 * s + 1) ≤ n
  · rw [if_pos hpick]
    constructor
    · exact hpick
    · have e : 2 * s + 1 + 1 = 2 * s + 2 := by omega
      rw [e]; exact hup
  · rw [if_neg hpick]
    constructor
    · exact hlow
    · exact Nat.lt_of_not_ge hpick

theorem nat_sqrt_step (n : Nat) :
    Nat.sqrt n = if (2 * Nat.sqrt (n / 4) + 1) * (2 * Nat.sqrt (n / 4) + 1) ≤ n
      then 2 * Nat.sqrt (n / 4) + 1 else 2 * Nat.sqrt (n / 4) := by
  have hmod : n = 4 * (n / 4) + n % 4 := (Nat.div_add_mod n 4).symm
  have hs1 : Nat.sqrt (n / 4) * Nat.sqrt (n / 4) ≤ n / 4 := by
    simpa [Nat.pow_two] using Nat.sqrt_le' _
  have hs2 : n / 4 < (Nat.sqrt (n / 4) + 1) * (Nat.sqrt (n / 4) + 1) := by
    simpa [Nat.pow_two] using Nat.lt_succ_sqrt' _
  have step := sqrt_step n (n / 4) (Nat.sqrt (n / 4)) hmod hs1 hs2
  exact ((Nat.eq_sqrt ..).mpr step).symm

theorem shr2_toNat (a : Int) (h : 0 ≤ a) : (shr a 2).toNat = a.toNat / 4 := by
  unfold shr
  simp only [show (0 : Int) ≤ 2 by decide, ite_true]
  have h1 : (2 : Int).toNat = 2 := rfl
  rw [h1, Int.shiftRight_eq_div_pow]
  simp
  have h2 : ((4 : Nat) : Int) = (4 : Int) := by norm_cast
  rw [← h2]
  have ha : a = (a.toNat : Int) := (Int.toNat_of_nonneg h).symm
  rw [ha, ← Int.natCast_ediv, Int.toNat_natCast, Int.toNat_natCast]

theorem shr2_nonneg (a : Int) (h : 0 ≤ a) : 0 ≤ shr a 2 := by
  unfold shr
  simp only [show (0 : Int) ≤ 2 by decide, ite_true]
  have h1 : (2 : Int).toNat = 2 := rfl
  rw [h1]
  exact Int.le_shiftRight_of_nonneg h

theorem isqrt_small (N : Int) (h : 0 ≤ N) (h2 : N ≤ 1) : isqrt N = N := by
  unfold isqrt
  have h5 : Nat.sqrt N.toNat = N.toNat := by
    rcases (by omega : N.toNat = 0 ∨ N.toNat = 1) with hh | hh <;> rw [hh] <;> simp
  rw [h5]
  exact ((Int.toNat_of_nonneg h).symm).symm
theorem isqrt_step_int (N : Int) (hN : 0 ≤ N) :
    isqrt N = if (2 * isqrt (shr N 2) + 1) * (2 * isqrt (shr N 2) + 1) ≤ N
      then 2 * isqrt (shr N 2) + 1 else 2 * isqrt (shr N 2) := by
  have hs := nat_sqrt_step N.toNat
  have hq : (shr N 2).toNat = N.toNat / 4 := shr2_toNat N hN
  have hnq : 0 ≤ shr N 2 := shr2_nonneg N hN
  have hcast : isqrt (shr N 2) = ((Nat.sqrt (N.toNat / 4) : Nat) : Int) := by
    unfold isqrt
    rw [hq]
  rw [hcast]
  have hbase : ((Nat.sqrt N.toNat : Nat) : Int) = isqrt N := rfl
  rw [← hbase, hs]
  have hN' : N = ((N.toNat : Nat) : Int) := (Int.toNat_of_nonneg hN).symm
  by_cases hp : (2 * Nat.sqrt (N.toNat / 4) + 1) * (2 * Nat.sqrt (N.toNat / 4) + 1) ≤ N.toNat
  · have hX : (2 * ((Nat.sqrt (N.toNat / 4) : Nat) : Int) + 1) * (2 * ((Nat.sqrt (N.toNat / 4) : Nat) : Int) + 1) ≤ N := by
      push_cast
      rw [hN']
      exact Int.ofNat_le.mpr hp
    rw [if_pos hp, if_pos hX]
    push_cast
    ring
  · have hX : ¬ ((2 * ((Nat.sqrt (N.toNat / 4) : Nat) : Int) + 1) * (2 * ((Nat.sqrt (N.toNat / 4) : Nat) : Int) + 1) ≤ N) := by
      push_cast
      rw [hN']
      exact fun h => hp (Int.ofNat_le.mp h)
    rw [if_neg hp, if_neg hX]
    push_cast
    ring


@[simp] theorem isqrt_zero : isqrt 0 = 0 := by unfold isqrt; decide
@[simp] theorem isqrt_one : isqrt 1 = 1 := by unfold isqrt; decide

macro "sqrt_base_proof" : tactic => `(tactic| fbm_unscoped (
  have joint : ∀ (m : Nat) (N : Int) (qq : Stack) (rest2 : Stack), 0 ≤ N → N.toNat = m →
      Spec (_x5f__baseProg self__x5f__next)
        (fun st qu x x_1 acts d => st = N :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs)
      ∧ Spec (_x5f__nextProg _x5f__next_lit0 _x5f__next_lit1)
        (fun st qu x x_1 acts d => st = N :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro N qq rest2 hN hm
      have hshr : 0 ≤ shr N 2 := shr2_nonneg N hN
      have hshrq : (shr N 2).toNat = N.toNat / 4 := shr2_toNat N hN
      by_cases h2 : N < 2
      · clear ih hm m
        have hsmall : isqrt N = N := isqrt_small N hN (by omega)
        have hshrle : shr N 2 ≤ 1 := shr2_le_one N hN h2
        have hshrsmall : isqrt (shr N 2) = shr N 2 := isqrt_small _ hshr hshrle
        have hnext0 : Spec (_x5f__nextProg _x5f__next_lit0 _x5f__next_lit1)
              (fun st qu x x_1 acts d => st = shr N 2 :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.dup_head (Spec.push_head (Spec.gt_head (Spec.push_head (Spec.cond_zero_head (flag_small _ hshrle) (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have hf : ⌊↑(Fbm.sqrt (shr N 2))⌋₀ = shr N 2 := floor_sqrt_small (shr N 2) hshr hshrle; refine ⟨?_, hq, ha, hd⟩; rw [hf]; exact hs))))))
        constructor
        · exact Spec.push_head (Spec.shr_head (Spec.call_head hself__x5f__next hnext0 (Spec.push_head (Spec.shl_head (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have he : shl ⌊↑(Fbm.sqrt (shr N 2))⌋₀ 1 = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ := shl_one _; rw [he] at hs; exact ⟨hs, hq, ha, hd⟩))))))
        · fbm_peel; have hflag0 : (if N > 1 then (1:Int) else 0) = 0 := flag_small N (by omega); exact Spec.cond_zero_head hflag0 (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have hf2 : ⌊↑(Fbm.sqrt N)⌋₀ = N := floor_sqrt_small N hN (by omega); refine ⟨?_, hq, ha, hd⟩; rw [hf2]; exact hs))
      · have hlt : (shr N 2).toNat < m := by
          rw [hshrq]
          have h4 : N.toNat / 4 < N.toNat := by omega
          omega
        have j4 := ih ((shr N 2).toNat) hlt (shr N 2) qq rest2 hshr rfl
        have ihNext2 := (ih ((shr N 2).toNat) hlt (shr N 2) qq (N :: rest2) hshr rfl).2
        clear hlt ih hm m
        have ihNext := j4.2
        have baseN : Spec (_x5f__baseProg self__x5f__next)
              (fun st qu x x_1 acts d => st = N :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.push_head (Spec.shr_head (Spec.call_head hself__x5f__next ihNext (Spec.push_head (Spec.shl_head (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have he : shl ⌊↑(Fbm.sqrt (shr N 2))⌋₀ 1 = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ := shl_one _; rw [he] at hs; exact ⟨hs, hq, ha, hd⟩))))))
        constructor
        · exact baseN
        · fbm_peel
          have hflag : (if N > 1 then (1:Int) else 0) ≠ 0 := flag_gt N (by omega)
          have hrr : 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ = 2 * isqrt (shr N 2) := by rw [floor_sqrt_isqrt]
          have hstep := isqrt_step_int N hN
          have hC0eq : (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) = ⌊↑(Fbm.sqrt N)⌋₀ := by rw [hrr, floor_sqrt_isqrt N]; exact hstep.symm
          have hpostc : ∀ (s' q' : Stack) (acts' : List IOAction) (d' : Defs),
            (s' = (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) →
            (s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
            intro s' q' acts' d' h
            obtain ⟨h1, h2, h3, h4⟩ := h
            rw [hC0eq] at h1
            exact ⟨h1, h2, h3, h4⟩
          have baseN2 : Spec (_x5f__baseProg self__x5f__next)
              (fun st qu x x_1 acts d => st = N :: N :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: N :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.push_head (Spec.shr_head (Spec.call_head hself__x5f__next ihNext2 (Spec.push_head (Spec.shl_head (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have he : shl ⌊↑(Fbm.sqrt (shr N 2))⌋₀ 1 = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ := shl_one _; rw [he] at hs; exact ⟨hs, hq, ha, hd⟩))))))
          have hpick := _x5f__pick_effect defs N (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) rest2 qq _x5f__next_lit0 (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) hlookup_x5f__nextLit0 rfl
          have hpickc := Spec.conseq hpick (fun s q inp orc acts defs h => h) hpostc
          have hbody : Spec [Tok.dup, Tok.call self__x5f__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push _x5f__next_lit0, Tok.cond] (fun st qu x x_1 acts d => st = N :: rest2 ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest2 ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.dup_head (Spec.call_head hself__x5f__base baseN2 hpickc)
          exact Spec.cond_nonzero_head hflag hlookup_x5f__nextLit1 hbody (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; exact ⟨hs, hq, ha, hd⟩))
  exact (joint N.toNat N qq rest hw rfl).1
))

macro "sqrt_next_proof" : tactic => `(tactic| fbm_unscoped (
  have joint : ∀ (m : Nat) (N : Int) (qq : Stack), 0 ≤ N → N.toNat = m →
      Spec (_x5f__baseProg self__x5f__next)
        (fun st qu x x_1 acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs)
      ∧ Spec (_x5f__nextProg lit0 lit1)
        (fun st qu x x_1 acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro N qq hN hm
      have hshr : 0 ≤ shr N 2 := shr2_nonneg N hN
      have hshrq : (shr N 2).toNat = N.toNat / 4 := shr2_toNat N hN
      by_cases h2 : N < 2
      · clear ih hm m
        have hsmall : isqrt N = N := isqrt_small N hN (by omega)
        have hshrle : shr N 2 ≤ 1 := shr2_le_one N hN h2
        have hshrsmall : isqrt (shr N 2) = shr N 2 := isqrt_small _ hshr hshrle
        have hnext0 : Spec (_x5f__nextProg lit0 lit1)
              (fun st qu x x_1 acts d => st = shr N 2 :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.dup_head (Spec.push_head (Spec.gt_head (Spec.push_head (Spec.cond_zero_head (flag_small _ hshrle) (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have hf : ⌊↑(Fbm.sqrt (shr N 2))⌋₀ = shr N 2 := floor_sqrt_small (shr N 2) hshr hshrle; refine ⟨?_, hq, ha, hd⟩; rw [hf]; exact hs))))))
        constructor
        · exact Spec.push_head (Spec.shr_head (Spec.call_head hself__x5f__next hnext0 (Spec.push_head (Spec.shl_head (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have he : shl ⌊↑(Fbm.sqrt (shr N 2))⌋₀ 1 = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ := shl_one _; rw [he] at hs; exact ⟨hs, hq, ha, hd⟩))))))
        · fbm_peel; have hflag0 : (if N > 1 then (1:Int) else 0) = 0 := flag_small N (by omega); exact Spec.cond_zero_head hflag0 (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have hf2 : ⌊↑(Fbm.sqrt N)⌋₀ = N := floor_sqrt_small N hN (by omega); refine ⟨?_, hq, ha, hd⟩; rw [hf2]; exact hs))
      · have hlt : (shr N 2).toNat < m := by
          rw [hshrq]
          have h4 : N.toNat / 4 < N.toNat := by omega
          omega
        have j4 := ih ((shr N 2).toNat) hlt (shr N 2) qq hshr rfl
        clear hlt ih hm m
        have ihNext := j4.2
        have baseN : Spec (_x5f__baseProg self__x5f__next)
              (fun st qu x x_1 acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.push_head (Spec.shr_head (Spec.call_head hself__x5f__next ihNext (Spec.push_head (Spec.shl_head (Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; have he : shl ⌊↑(Fbm.sqrt (shr N 2))⌋₀ 1 = 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ := shl_one _; rw [he] at hs; exact ⟨hs, hq, ha, hd⟩))))))
        constructor
        · exact baseN
        · fbm_peel
          have hflag : (if N > 1 then (1:Int) else 0) ≠ 0 := flag_gt N (by omega)
          have hrr : 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ = 2 * isqrt (shr N 2) := by rw [floor_sqrt_isqrt]
          have hstep := isqrt_step_int N hN
          have hC0eq : (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) = ⌊↑(Fbm.sqrt N)⌋₀ := by rw [hrr, floor_sqrt_isqrt N]; exact hstep.symm
          have hpostc : ∀ (s' q' : Stack) (acts' : List IOAction) (d' : Defs),
            (s' = (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) →
            (s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
            intro s' q' acts' d' h
            obtain ⟨h1, h2, h3, h4⟩ := h
            rw [hC0eq] at h1
            exact ⟨h1, h2, h3, h4⟩
          have hpick := _x5f__pick_effect defs N (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) rest qq lit0 (if ((2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) * (2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1) ≤ N) then 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀ + 1 else 2 * ⌊↑(Fbm.sqrt (shr N 2))⌋₀) hlookupLit0 rfl
          have hpickc := Spec.conseq hpick (fun s q inp orc acts defs h => h) hpostc
          have hbase := _x5f__base_effect defs N (N :: rest) hN qq self__x5f__base self__x5f__next lit0 lit1 hself__x5f__base hself__x5f__next hlookupLit0 hlookupLit1
          have hbody : Spec [Tok.dup, Tok.call self__x5f__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push lit0, Tok.cond] (fun st qu x x_1 acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.dup_head (Spec.call_head hself__x5f__base hbase hpickc)
          exact Spec.cond_nonzero_head hflag hlookupLit1 hbody (show Spec [] (fun s q _ _ a0 d0 => s = ⌊↑(Fbm.sqrt N)⌋₀ :: rest ∧ q = qq ∧ a0 = [] ∧ d0 = defs) (fun s' q' acts' d' => s' = ⌊↑(Fbm.sqrt N)⌋₀ :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) from Spec.nil_close (fun s q inp orc a0 d0 hpre => by obtain ⟨hs, hq, ha, hd⟩ := hpre; exact ⟨hs, hq, ha, hd⟩))
  exact (joint N.toNat N qq hw rfl).2
))


theorem flag_small (s : Int) (h : s ≤ 1) : (if s > 1 then (1:Int) else 0) = 0 := by
  have h2 : ¬ (s > 1) := by omega
  simp [h2]

theorem floor_sqrt_small (a : Int) (h : 0 ≤ a) (h2 : a ≤ 1) : ⌊↑(Fbm.sqrt a)⌋₀ = a := by
  simp [Fbm.sqrt]
  rw [isqrt_small a h h2]


theorem shr2_le_one (N : Int) (hN : 0 ≤ N) (h2 : N < 2) : shr N 2 ≤ 1 := by
  have hshrq : (shr N 2).toNat = N.toNat / 4 := shr2_toNat N hN
  have hz : N.toNat / 4 = 0 := by omega
  have h5 : (shr N 2).toNat = 0 := by rw [hshrq]; exact hz
  have e6 : shr N 2 = (((shr N 2).toNat : Nat) : Int) := (Int.toNat_of_nonneg (shr2_nonneg N hN)).symm
  rw [e6, h5]
  omega


theorem shl_one (a : Int) : shl a 1 = 2 * a := by
  unfold shl
  simp
  omega


theorem flag_gt (N : Int) (h : 1 < N) : (if N > 1 then (1:Int) else 0) ≠ 0 := by
  simp [h]

theorem floor_sqrt_isqrt (a : Int) : ⌊↑(Fbm.sqrt a)⌋₀ = isqrt a := by
  simp [Fbm.sqrt]
