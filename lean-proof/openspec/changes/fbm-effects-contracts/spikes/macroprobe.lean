import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
-- @lean from <stdin>:106, pasted verbatim
def factNat : Nat → Int
  | 0 => 1
  | n + 1 => ((n + 1 : Nat) : Int) * factNat n
def fact (n : Int) : Int := factNat n.toNat
@[simp] theorem fact_zero : fact 0 = 1 := rfl
theorem factNat_succ (n : Nat) : factNat (n + 1) = ((n + 1 : Nat) : Int) * factNat n := rfl
theorem fact_step (N : Int) (h : 1 ≤ N) : fact N = N * fact (N - 1) := by
  have hN : N.toNat = (N - 1).toNat + 1 := by omega
  unfold fact
  rw [hN, factNat_succ]
  have h3 : (((N - 1).toNat + 1 : Nat) : Int) = N := by
    rw [show ((N - 1).toNat + 1 : Nat) = N.toNat by omega,
        Int.toNat_of_nonneg (by omega : (0 : Int) ≤ N)]
  rw [h3]
theorem fact_ne_zero (M : Int) : fact M ≠ 0 := by
  have hN : ∀ n : Nat, factNat n ≠ 0 := by
    intro n; induction n with
    | zero => decide
    | succ k ih => rw [factNat_succ]; exact Int.mul_ne_zero (by omega) ih
  exact hN M.toNat

-- @lean from <stdin>:190, pasted verbatim
theorem sub2_toNat (a : Int) (h : 0 < a) : (a - 2).toNat = a.toNat - 2 := by
  have h0 : 0 ≤ a := by omega
  have ha : a = ((a.toNat : Nat) : Int) := (Int.toNat_of_nonneg h0).symm
  have h2 : (2 : Int) = ((2 : Nat) : Int) := by norm_cast
  rw [ha, h2, Int.toNat_sub, Int.toNat_natCast]
theorem sub2_toNat_lt (a : Int) (h : 0 < a) (m : Nat)
    (e : a.toNat = m) : (a - 2).toNat < m := by
  have h1 := sub2_toNat a h
  omega
def tailP (u2 p q odd v2 : Int) : Int :=
  if 0 < odd then tailP u2 ((q*v2) - (p*(odd*u2))) (q*(odd*v2)) (odd-2) v2 else p
termination_by odd.toNat
decreasing_by simp_wf; omega
def tailQ (u2 p q odd v2 : Int) : Int :=
  if 0 < odd then tailQ u2 ((q*v2) - (p*(odd*u2))) (q*(odd*v2)) (odd-2) v2 else q
termination_by odd.toNat
decreasing_by simp_wf; omega
theorem tailP_base (u2 p q odd v2 : Int) (h : ¬ 0 < odd) :
    tailP u2 p q odd v2 = p := by
  rw [tailP.eq_def]
  simp [h]
theorem tailP_step (u2 p q odd v2 : Int) (h : 0 < odd) :
    tailP u2 p q odd v2 =
      tailP u2 ((q*v2) - (p*(odd*u2))) (q*(odd*v2)) (odd-2) v2 := by
  rw [tailP.eq_def]
  simp [h]
theorem tailQ_base (u2 p q odd v2 : Int) (h : ¬ 0 < odd) :
    tailQ u2 p q odd v2 = q := by
  rw [tailQ.eq_def]
  simp [h]
theorem tailQ_step (u2 p q odd v2 : Int) (h : 0 < odd) :
    tailQ u2 p q odd v2 =
      tailQ u2 ((q*v2) - (p*(odd*u2))) (q*(odd*v2)) (odd-2) v2 := by
  rw [tailQ.eq_def]
  simp [h]

-- @lean from <stdin>:418, pasted verbatim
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
/-- Truncation at spec level: takes the toward-zero truncation of
    an exact-root spec function. On `Int` this is the identity —
    it exists so the `⌊...⌋₀` notation has a target and the
    exact-vs-truncated distinction is explicit in effect text.
    Named `Fbm.floor` for uniformity with `Fbm.sqrt`/`Fbm.gcd`
    (the Lean-side name is unchanged, so the `floor_sqrt` bridge
    below is untouched); effects never write the `floor(`
    spelling (it is a clean problem). Bare `⌊...⌋` (floor toward
    -inf) is reserved and rejected — always write `⌊...⌋₀`.
    Not `@[simp]`; rewrite via `floor_sqrt`. -/
def Fbm.floor (a : Int) : Int := a
namespace Fbm
/-- `⌊e⌋₀`: toward-zero truncation of an exact-root spec
    expression (F♭m effects write `⌊sqrt(X)⌋₀` for the integer
    root). Elaborates to the `Fbm.floor` application above (same
    target as before, surface change only: F♭m integer arithmetic
    truncates toward zero, while bare `⌊⌋` universally means floor
    toward -inf, which core Lean cannot represent — so bare `⌊...⌋`
    is reserved). `scoped` so a future Mathlib import can't
    collide; generated files enable it via `open scoped Fbm` (see
    `LEAN_HEADER` in `generate.py`). Closed-bracket form, so no
    precedence interaction with the generated expression grammar.
    (Lean 4.36.0 `scoped notation` form: bare `e` binder, `=>`
    target resolved at definition site.) -/
scoped notation "⌊" e "⌋₀" => Fbm.floor e
end Fbm
/-- Connecting lemma: truncating the exact root is the integer root.
    Marked `@[simp]` so the `fbm_verify` closer rewrites stated
    `⌊sqrt X⌋₀` goals to the `isqrt X` form the composition
    lemmas produce. Axioms: standard only. -/
@[simp] theorem floor_sqrt (a : Int) : Fbm.floor (Fbm.sqrt a) = isqrt a := rfl

-- @lean from <stdin>:634, pasted verbatim
/-- Binary log on Nat by countdown (`ilb` spec): `ilbNat n = 0` for
    `n < 2`, else `ilbNat (n/2)+1`. Mirrors the F♭m `ilb` recursion
    (`1 >> ilb ++`) on `toNat` (see `shr_toNat` below). Terminates
    since `n/2 < n` for `n ≥ 2` (`omega`). Axioms: standard only. -/
def ilbNat (n : Nat) : Nat :=
  if n < 2 then 0 else ilbNat (n / 2) + 1
termination_by n
decreasing_by simp_wf; omega
/-- Decimal log on Nat by countdown (`ilog` spec): `ilog10Nat n = 0`
    for `n < 10`, else `ilog10Nat (n/10)+1`. Mirrors the F♭m `ilog`
    recursion (`10 / ilog ++`) on `toNat` (see `tdiv_toNat` below).
    Axioms: standard only. -/
def ilog10Nat (n : Nat) : Nat :=
  if n < 10 then 0 else ilog10Nat (n / 10) + 1
termination_by n
decreasing_by simp_wf; omega
/-- Binary log on Int (F♭m `ilog2(X)` in effects). Defined from
    `ilbNat` on `toNat`; callers require `0 ≤ X` so the conversion
    is exact. Same pattern as `isqrt`/`igcd`. -/
def ilog2 (a : Int) : Int := (ilbNat a.toNat : Int)
/-- Decimal log on Int (F♭m `ilog10(X)` in effects). Defined from
    `ilog10Nat` on `toNat`; callers require `0 ≤ X`. -/
def ilog10 (a : Int) : Int := (ilog10Nat a.toNat : Int)
/-- Unfold for `ilbNat`: mirrors the program branch. -/
theorem ilbNat_unfold (n : Nat) :
    ilbNat n = if n < 2 then 0 else ilbNat (n / 2) + 1 := by
  unfold ilbNat
  rw [ilbNat.eq_def]
/-- Unfold for `ilog10Nat`. -/
theorem ilog10Nat_unfold (n : Nat) :
    ilog10Nat n = if n < 10 then 0 else ilog10Nat (n / 10) + 1 := by
  unfold ilog10Nat
  rw [ilog10Nat.eq_def]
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
/-- `tmod a 10 = a % 10` (emod) for `0 ≤ a`: trunc mod meets
    Euclidean mod on nonneg. Via `natCast_emod`. Axioms: standard. -/
theorem tmod10_eq (a : Int) (h : 0 ≤ a) :
    tmod a 10 = a % 10 := by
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
/-- Our `tdiv a 10 = a / 10` (ediv) for `0 ≤ a`. Via `tmod10_eq`
    + the `emod_add_mul_ediv` roundtrip. Axioms: standard only. -/
theorem tdiv10_eq (a : Int) (h : 0 ≤ a) :
    tdiv a 10 = a / 10 := by
  unfold tdiv
  simp only [show (10 : Int) ≠ 0 by decide, ite_false]
  rw [tmod10_eq a h]
  have hround : a % 10 + 10 * (a / 10) = a := Int.emod_add_mul_ediv a 10
  have hsub : a - a % 10 = 10 * (a / 10) := by omega
  rw [hsub, Int.mul_comm]
  exact Int.mul_ediv_cancel _ (by decide : (10 : Int) ≠ 0)
/-- `tdiv a 10` on `toNat` is `a.toNat / 10` for `0 ≤ a` (program
    `10 /` meets spec `n/10`). Via `tdiv10_eq` + the `natCast_ediv`
    bridge. Axioms: standard only. -/
@[simp] theorem tdiv10_toNat (a : Int) (h : 0 ≤ a) :
    (tdiv a 10).toNat = a.toNat / 10 := by
  rw [tdiv10_eq a h]
  have ha : a = (a.toNat : Int) := (Int.toNat_of_nonneg h).symm
  rw [ha]
  have h10 : (10 : Int) = ((10 : Nat) : Int) := by norm_cast
  rw [h10, ← Int.natCast_ediv, Int.toNat_natCast, Int.toNat_natCast]
/-- `0 ≤ shr a 1` for `0 ≤ a`: the countdown stays nonneg. `@[simp]`
    so `simp_all` discharges the `shr_toNat` side condition in
    decrease goals. -/
@[simp] theorem shr_nonneg (a : Int) (h : 0 ≤ a) : 0 ≤ shr a 1 := by
  unfold shr
  simp only [show (0 : Int) ≤ 1 by decide, ite_true]
  have h1 : (1 : Int).toNat = 1 := rfl
  rw [h1]
  exact Int.le_shiftRight_of_nonneg h
/-- `0 ≤ tdiv a 10` for `0 ≤ a`. -/
@[simp] theorem tdiv10_nonneg (a : Int) (h : 0 ≤ a) : 0 ≤ tdiv a 10 := by
  rw [tdiv10_eq a h]
  exact Int.ediv_nonneg h (by decide : (0 : Int) ≤ 10)
/-- Decrease for the `ilb` countdown: `shr a 1` shrinks `toNat`
    for `2 ≤ a`. Via `shr_toNat` + `Nat.div_lt_self`. -/
theorem shr_toNat_lt (a : Int) (h0 : 0 ≤ a) (h2 : 2 ≤ a) :
    (shr a 1).toNat < a.toNat := by
  rw [shr_toNat a h0]
  have hpos : 0 < a.toNat := by omega
  have := Nat.div_lt_self hpos (by decide : 1 < 2)
  omega
/-- Decrease for the `ilog` countdown: `tdiv a 10` shrinks `toNat`
    for `10 ≤ a`. -/
theorem tdiv10_toNat_lt (a : Int) (h0 : 0 ≤ a) (h10 : 10 ≤ a) :
    (tdiv a 10).toNat < a.toNat := by
  rw [tdiv10_toNat a h0]
  have hpos : 0 < a.toNat := by omega
  have := Nat.div_lt_self hpos (by decide : 1 < 10)
  omega
/-- `ilog2` unfold on Int (for `fbm_verify` `tryArithUnfold`):
    pushes the `if` through `toNat`. -/
theorem ilog2_unfold (a : Int) (h0 : 0 ≤ a) :
    ilog2 a = if a < 2 then 0 else ilog2 (shr a 1) + 1 := by
  unfold ilog2
  rw [ilbNat_unfold]
  by_cases hc : a.toNat < 2
  · have hcond : a < 2 := by omega
    simp [hcond, hc]
  · have hcond : ¬ a < 2 := by omega
    simp [hcond, hc, shr_toNat a h0]
/-- `ilog10` unfold on Int. -/
theorem ilog10_unfold (a : Int) (h0 : 0 ≤ a) :
    ilog10 a = if a < 10 then 0 else ilog10 (tdiv a 10) + 1 := by
  unfold ilog10
  rw [ilog10Nat_unfold]
  by_cases hc : a.toNat < 10
  · have hcond : a < 10 := by omega
    simp [hcond, hc]
  · have hcond : ¬ a < 10 := by omega
    simp [hcond, hc, tdiv10_toNat a h0]
theorem ilog2_base (N : Int) (h0 : 0 <= N) (h : N < 2) : ilog2 N = 0 := by
  rw [ilog2_unfold N h0]
  simp [h]
theorem ilog2_step (N : Int) (h0 : 0 <= N) (h : 1 < N) : ilog2 N = ilog2 (shr N 1) + 1 := by
  rw [ilog2_unfold N h0]
  have hc : ¬ N < 2 := by omega
  simp [hc]
theorem ilog10_base (N : Int) (h0 : 0 <= N) (h : N < 10) : ilog10 N = 0 := by
  rw [ilog10_unfold N h0]
  simp [h]
theorem ilog10_step (N : Int) (h0 : 0 <= N) (h : 10 <= N) : ilog10 N = ilog10 (tdiv N 10) + 1 := by
  rw [ilog10_unfold N h0]
  have hc : ¬ N < 10 := by omega
  simp [hc]

def trueProg : List Tok := [Tok.push 1]
def falseProg : List Tok := [Tok.push 0]
def decProg : List Tok := [Tok.push 1] ++ [Tok.sub]
def incProg : List Tok := [Tok.push 1] ++ [Tok.add]
def predProg : List Tok := [Tok.dup] ++ decProg
def succProg : List Tok := [Tok.dup] ++ incProg
def slipProg : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
def swapdProg : List Tok := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]
def dupdProg : List Tok := [Tok.qpush] ++ [Tok.dup] ++ [Tok.qpull]
def drop2Prog : List Tok := [Tok.drop] ++ [Tok.drop]
def dipProg : List Tok := [Tok.swap] ++ slipProg
def dipdProg (lit0 : Int) : List Tok := [Tok.swap] ++ [Tok.push lit0] ++ dipProg
def digProg : List Tok := swapdProg ++ [Tok.swap]
def buryProg : List Tok := [Tok.swap] ++ swapdProg
def rotProg : List Tok := buryProg ++ [Tok.swap]
def overProg : List Tok := dupdProg ++ [Tok.swap]
def dup2Prog : List Tok := overProg ++ overProg
def runProg : List Tok := [Tok.dup] ++ slipProg
def nipProg : List Tok := [Tok.swap] ++ [Tok.drop]
def tuckProg : List Tok := [Tok.swap] ++ overProg
def sipProg : List Tok := overProg ++ slipProg
def sipdProg (lit0 : Int) : List Tok := [Tok.push lit0] ++ dipProg
def biProg (lit0 : Int) : List Tok := sipdProg lit0 ++ digProg ++ slipProg ++ [Tok.swap]
def bi2Prog (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.eval]
def zero_Prog : List Tok := [Tok.push 0] ++ [Tok.eq]
def notProg : List Tok := zero_Prog
def nz_Prog : List Tok := zero_Prog ++ notProg
def truthy_Prog : List Tok := nz_Prog
def falsey_Prog : List Tok := zero_Prog
def __Prog : List Tok := [Tok.eq] ++ notProg
def leProg : List Tok := [Tok.gt] ++ notProg
def geProg : List Tok := [Tok.lt] ++ notProg
def sort2Prog (lit0 : Int) : List Tok := dup2Prog ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.cond]
def andProg : List Tok := [Tok.mul] ++ truthy_Prog
def between_Prog (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.swap] ++ dupdProg ++ [Tok.lt] ++ buryProg ++ [Tok.lt] ++ andProg
def bxorProg : List Tok := dup2Prog ++ [Tok.lnot] ++ [Tok.land] ++ rotProg ++ [Tok.lnot] ++ [Tok.land] ++ [Tok.lor]
def orProg : List Tok := [Tok.add] ++ truthy_Prog
def nandProg : List Tok := [Tok.mul] ++ zero_Prog
def norProg : List Tok := [Tok.add] ++ zero_Prog
def chooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def branchProg (lit0 : Int) : List Tok := chooseProg lit0 ++ [Tok.eval]
def or_elseProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def and_alsoProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def empty_Prog : List Tok := [Tok.depth] ++ zero_Prog
def pushtopProg (lit0 lit1 : Int) : List Tok := [Tok.depth] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit1] ++ [Tok.cond]
def _loopProg (lit0 lit1 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit1] ++ [Tok.cond]
def loopProg (self__loop : Int) : List Tok := [Tok.call self__loop] ++ [Tok.drop]
def timesProg (self_loop : Int) : List Tok := [Tok.call self_loop] ++ [Tok.drop]
def seqProg (self_times : Int) : List Tok := [Tok.swap] ++ [Tok.call self_times]
def rangeProg (self_seq : Int) (lit0 : Int) : List Tok := overProg ++ [Tok.sub] ++ [Tok.push lit0] ++ [Tok.call self_seq]
def countProg (self_seq : Int) (lit0 : Int) : List Tok := [Tok.push 0] ++ [Tok.swap] ++ incProg ++ [Tok.push lit0] ++ [Tok.call self_seq] ++ [Tok.drop]
def negitive_Prog : List Tok := [Tok.push 0] ++ [Tok.lt]
def positive_Prog : List Tok := [Tok.push 0] ++ [Tok.gt]
def divisor_Prog : List Tok := [Tok.mod] ++ zero_Prog
def even_Prog : List Tok := [Tok.push 2] ++ divisor_Prog
def odd_Prog : List Tok := even_Prog ++ notProg
def sgnProg : List Tok := [Tok.dup] ++ positive_Prog ++ [Tok.swap] ++ negitive_Prog ++ [Tok.sub]
def absProg (lit0 : Int) : List Tok := [Tok.dup] ++ negitive_Prog ++ [Tok.push lit0] ++ [Tok.cond]
def sqrProg : List Tok := [Tok.dup] ++ [Tok.mul]
def minProg (lit0 : Int) : List Tok := sort2Prog lit0 ++ [Tok.drop]
def maxProg (lit0 : Int) : List Tok := sort2Prog lit0 ++ nipProg
def clampProg (lit0 lit1 : Int) : List Tok := digProg ++ maxProg lit0 ++ minProg lit1
def divremProg : List Tok := dup2Prog ++ [Tok.div] ++ rotProg ++ [Tok.swap] ++ [Tok.mod]
def _Prog (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def nckProg (self__ : Int) (lit0 : Int) : List Tok := dup2Prog ++ [Tok.sub] ++ [Tok.call self__] ++ [Tok.swap] ++ [Tok.call self__] ++ [Tok.mul] ++ [Tok.push lit0] ++ dipProg ++ [Tok.div]
def n__SProg : List Tok := [Tok.push 10] ++ [Tok.swap] ++ [Tok.pow]
def n__S2Prog : List Tok := [Tok.push 2] ++ [Tok.mul] ++ n__SProg
def n__KProg : List Tok := [Tok.push 6] ++ [Tok.mul] ++ [Tok.push 4] ++ [Tok.add] ++ [Tok.push 5] ++ [Tok.div] ++ [Tok.push 10] ++ [Tok.add]
def p_q_SProg : List Tok := n__SProg ++ [Tok.swap] ++ rotProg ++ [Tok.mul] ++ [Tok.swap] ++ [Tok.div]
def ntruncProg : List Tok := n__SProg ++ [Tok.div]
def atan_shared_odd_prevProg : List Tok := [Tok.push 2] ++ [Tok.mul] ++ [Tok.push 1] ++ [Tok.sub]
def atan_shared_odd_nextProg : List Tok := [Tok.push 2] ++ [Tok.mul] ++ [Tok.push 1] ++ [Tok.add]
def atan_shared_sqr_keep2Prog : List Tok := overProg ++ sqrProg ++ overProg ++ sqrProg
def atan_shared_odd_from_precisionProg : List Tok := rotProg ++ n__KProg ++ swapdProg
def atan_shared_num_zeroProg : List Tok := drop2Prog ++ [Tok.drop] ++ [Tok.push 0]
def atan_shared_abs_pairProg (lit0 lit1 : Int) : List Tok := absProg lit0 ++ [Tok.swap] ++ absProg lit1 ++ [Tok.swap]
def atan_shared_sign_pair_productProg : List Tok := dup2Prog ++ [Tok.mul] ++ sgnProg
def _atan__needs_pi4Prog : List Tok := dup2Prog ++ [Tok.add] ++ sqrProg ++ buryProg ++ sqrProg ++ [Tok.push 2] ++ [Tok.mul] ++ buryProg ++ [Tok.drop] ++ [Tok.swap] ++ [Tok.gt]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_pi_ffp_8r6301__guard_digitsProg : List Tok := [Tok.push 20]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_atan_ffp_1xx71e0__diff_sumProg : List Tok := overProg ++ overProg ++ [Tok.add] ++ buryProg ++ [Tok.sub] ++ [Tok.swap]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg (lit0 lit1 : Int) : List Tok := [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit1] ++ [Tok.cond]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) : List Tok := [Tok.push 2] ++ [Tok.shr] ++ [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next] ++ [Tok.push 1] ++ [Tok.shl]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__pickProg (lit0 : Int) : List Tok := [Tok.dup] ++ incProg ++ [Tok.dup] ++ [Tok.mul] ++ digProg ++ leProg ++ [Tok.push lit0] ++ [Tok.cond]
def isqrtProg (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next]
def isqrtremProg (self_isqrt : Int) : List Tok := [Tok.dup] ++ [Tok.call self_isqrt] ++ tuckProg ++ [Tok.push 2] ++ [Tok.pow] ++ [Tok.sub]
def nsqrtProg (self_isqrt : Int) (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.swap] ++ n__S2Prog ++ [Tok.mul] ++ [Tok.call self_isqrt]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_cbrt_ffp_1ti7iot__closerProg : List Tok := dup2Prog ++ [Tok.push 2] ++ [Tok.pow] ++ [Tok.div] ++ overProg ++ [Tok.push 2] ++ [Tok.mul] ++ [Tok.add] ++ [Tok.push 3] ++ [Tok.div]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__tProg (lit0 : Int) : List Tok := tuckProg ++ [Tok.mod] ++ [Tok.dup] ++ [Tok.push lit0] ++ [Tok.cond]
def gcdProg (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def lcmProg (self_gcd : Int) : List Tok := dup2Prog ++ [Tok.call self_gcd] ++ [Tok.div] ++ [Tok.mul]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_0Prog : List Tok := [Tok.push 1] ++ [Tok.add]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_1Prog : List Tok := [Tok.push 2] ++ [Tok.add]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_2Prog : List Tok := [Tok.push 2] ++ [Tok.mul]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_3Prog : List Tok := [Tok.push 2] ++ [Tok.swap] ++ [Tok.pow]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__simple_composite_Prog : List Tok := [Tok.dup] ++ [Tok.push 2] ++ divisor_Prog ++ [Tok.swap] ++ [Tok.push 3] ++ divisor_Prog ++ orProg
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__witness_probableProg : List Tok := drop2Prog ++ [Tok.drop] ++ falseProg
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__nProg : List Tok := [Tok.push 20]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__sProg : List Tok := [Tok.push 100000000000000000000]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__ln2Prog : List Tok := [Tok.push 69314718055994530941]
def ilbProg (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def ilogProg (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push 10] ++ geProg ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__nProg : List Tok := [Tok.push 150]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__eProg : List Tok := [Tok.push 2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__termsProg : List Tok := [Tok.push 20] ++ [Tok.add] ++ n__KProg
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__floor_halfProg : List Tok := [Tok.push 1] ++ [Tok.shr]
def iexpProg : List Tok := [Tok.dup] ++ __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__eProg ++ [Tok.swap] ++ [Tok.pow] ++ [Tok.swap] ++ __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__nProg ++ [Tok.mul] ++ n__SProg ++ [Tok.div]
def __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_prn_ffp_1pl6w5y__needs_zeroProg : List Tok := [Tok.dup] ++ [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ rotProg ++ decProg ++ [Tok.swap] ++ [Tok.drop] ++ [Tok.swap] ++ [Tok.dup] ++ rotProg ++ [Tok.mul] ++ digProg ++ [Tok.swap] ++ n__SProg ++ [Tok.lt] ++ andProg
def mychooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def mysort2Prog (lit0 : Int) : List Tok := dup2Prog ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.cond]
def myloopProg (self__loop : Int) : List Tok := [Tok.call self__loop] ++ [Tok.drop]
def myrangeProg (self_seq : Int) (lit0 : Int) : List Tok := overProg ++ [Tok.sub] ++ [Tok.push lit0] ++ [Tok.call self_seq]
def mycountProg (self_seq : Int) (lit0 : Int) : List Tok := [Tok.push 0] ++ [Tok.swap] ++ incProg ++ [Tok.push lit0] ++ [Tok.call self_seq] ++ [Tok.drop]
/- true: @effect == 1 -/
fbm_effect true_effect trueProg :  == 1

/- false: @effect == 0 -/
fbm_effect false_effect falseProg :  == 0

/- --: @effect N == N-1 -/
fbm_effect dec_effect decProg : N == (N-1)

/- ++: @effect N == N+1 -/
fbm_effect inc_effect incProg : N == (N+1)

/-- pred: @effect N == N N-1 -/
theorem pred_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (predProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (N-1) :: (N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [predProg]

/-- succ: @effect N == N N+1 -/
theorem succ_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (succProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (N+1) :: (N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [succProg]

/- slip: @effect ..R [..R -- ..S] B == ..S B -/
fbm_effect slip_effect slipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (B) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (B) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R Q B == .. S B

/- swapd: @effect A B C == B A C -/
fbm_effect swapd_effect swapdProg : A B C == B A C

/- dupd: @effect A B == A A B -/
fbm_effect dupd_effect dupdProg : A B == A A B

/- drop2: @effect A B == -/
fbm_effect drop2_effect drop2Prog : A B == 

/- dip: @effect ..R A [..R -- ..S] == ..S A -/
fbm_effect dip_effect dipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (A) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q == .. S A

/- dipd: @effect ..R A B [..R -- ..S] == ..S A B -/
fbm_effect dipd_effect dipdProg lit0 with (S : Stack) (lit0 : Int) (body : List Tok) (hlookupLit0 : lookup defs lit0 = some dipProg) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (A) :: (B) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: (B) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A B Q == .. S A B

/- dig: @effect A B C == B C A -/
fbm_effect dig_effect digProg : A B C == B C A

/- bury: @effect A B C == C A B -/
fbm_effect bury_effect buryProg : A B C == C A B

/- rot: @effect A B C == C B A -/
fbm_effect rot_effect rotProg : A B C == C B A

/- over: @effect A B == A B A -/
fbm_effect over_effect overProg : A B == A B A

/- dup2: @effect A B == A B A B -/
fbm_effect dup2_effect dup2Prog : A B == A B A B

/- run: @effect ..R [..R -- ..S] == ..S [..R -- ..S] -/
fbm_effect run_effect runProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (Q) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (Q) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R Q == .. S Q

/- nip: @effect A B == B -/
fbm_effect nip_effect nipProg : A B == B

/- tuck: @effect A B == B A B -/
fbm_effect tuck_effect tuckProg : A B == B A B

/- sip: @effect ..R A [..R A -- ..S] == ..S A -/
fbm_effect sip_effect sipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q == .. S A

/- sipd: @effect ..R A [..R A -- ..S] C == ..S A C -/
fbm_effect sipd_effect sipdProg lit0 with (S : Stack) (lit0 : Int) (body : List Tok) (hlookupLit0 : lookup defs lit0 = some sipProg) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (C) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: (C) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q C == .. S A C

/- bi: @effect ..R A [..R A --..S] [..R A --..T] ==..S ..T -/
fbm_effect bi_effect biProg lit0 with (lit0 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some sipProg) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (S1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (S1) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (T1) :: R ∧ q' = (S1) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R S1 T1

/- bi2: @effect ..R A B [..R A B --..S] [..R A B --..T] ==..S ..T -/
fbm_effect bi2_effect bi2Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some dup2Prog) (hlookupLit1 : lookup defs lit1 = some [Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval, Tok.swap, Tok.qpush, Tok.swap, Tok.qpull]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (B) :: (A) :: (B) :: (A) :: R ∧ qu = (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (S1) :: (B) :: (A) :: R ∧ q' = (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (B) :: (A) :: (S1) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (T1) :: (S1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A B QB QC == .. R S1 T1

/- zero?: @effect N == N=0 -/
fbm_effect zero__effect zero_Prog : N == (if (N = 0) then 1 else 0)

/- not: @effect F == F=0 -/
fbm_effect not_effect notProg : F == (if (F = 0) then 1 else 0)

/- nz?: @effect N == N!=0 -/
fbm_effect nz__effect nz_Prog : N == (if (N ≠ 0) then 1 else 0)

/- truthy?: @effect N == N!=0 -/
fbm_effect truthy__effect truthy_Prog : N == (if (N ≠ 0) then 1 else 0)

/- falsey?: @effect N == N=0 -/
fbm_effect falsey__effect falsey_Prog : N == (if (N = 0) then 1 else 0)

/- !=: @effect A B == A!=B -/
fbm_effect ___effect __Prog with (C0 : Int) (hC0 : C0 = (if (A ≠ B) then 1 else 0)) : A B == C0

/- <=: @effect A B == F ensures F = if A > B then 0 else 1 -/
fbm_effect le_effect leProg with (C0 : Int) (hC0 : C0 = (if (A > B) then 0 else 1)) : A B == C0

/- >=: @effect A B == F ensures F = if A < B then 0 else 1 -/
fbm_effect ge_effect geProg with (C0 : Int) (hC0 : C0 = (if (A < B) then 0 else 1)) : A B == C0

/- sort2: @effect A B == X Y ensures X = if A < B then A else B ∧ Y = if A < B then B else A -/
fbm_effect sort2_effect sort2Prog lit0 with (lit0 : Int) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) (hC1 : C1 = (if (A < B) then A else B)) : .. R A B == .. R C1 C0

/- between?: @effect LO HI N == F ensures F = if LO < HI then (if LO < N ∧ N < HI then 1 else 0) else (if HI < N ∧ N < LO then 1 else 0) -/
fbm_effect between__effect between_Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupLit1 : lookup defs lit1 = some (sort2Prog lit0)) (C0 : Int) (hC0 : C0 = (if (LO < HI) then (if ((LO < N) ∧ (N < HI)) then 1 else 0) else (if ((HI < N) ∧ (N < LO)) then 1 else 0))) : .. R LO HI N == .. R C0

/- bxor: @effect A B == A⊕B -/
fbm_effect bxor_effect bxorProg : A B == (xor (A) (B))

/- and: @effect A B == A*B!=0 -/
fbm_effect and_effect andProg with (C0 : Int) (hC0 : C0 = (if ((A * B) ≠ 0) then 1 else 0)) : A B == C0

/- or: @effect A B == A+B!=0 -/
fbm_effect or_effect orProg with (C0 : Int) (hC0 : C0 = (if ((A + B) ≠ 0) then 1 else 0)) : A B == C0

/- nand: @effect A B == A*B=0 -/
fbm_effect nand_effect nandProg with (C0 : Int) (hC0 : C0 = (if ((A * B) = 0) then 1 else 0)) : A B == C0

/- nor: @effect A B == A+B=0 -/
fbm_effect nor_effect norProg with (C0 : Int) (hC0 : C0 = (if ((A + B) = 0) then 1 else 0)) : A B == C0

/- or_else: @effect ..R A [..R A -- B] [..R A -- C] ==..R F ensures F = if B != 0 then 1 else C -/
fbm_effect or_else_effect or_elseProg lit0 lit1 lit2 lit3 with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1]) (hlookupLit2 : lookup defs lit2 = some [Tok.eval]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R (if (B1 ≠ 0) then 1 else C1)

/- and_also: @effect ..R A [..R A -- B] [..R A -- C] ==..R F ensures F = if B != 0 then C else 0 -/
fbm_effect and_also_effect and_alsoProg lit0 lit1 lit2 lit3 with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.eval]) (hlookupLit2 : lookup defs lit2 = some [Tok.drop, Tok.drop, Tok.push 0]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R (if (B1 ≠ 0) then C1 else 0)

/- choose: @effect F A B == X ensures X = if F != 0 then A else B -/
fbm_effect choose_effect chooseProg lit0 with (lit0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : .. R F A B == .. R (if (F ≠ 0) then A else B)

/- branch: @effect ..R F [..R -- ..S] [..R -- ..T] == ..S requires F != 0 -/
fbm_effect branch_effect_1 branchProg lit0 requires (F ≠ 0) with (lit0 : Int) (B1 C1 : List Tok) (S T : Stack) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B1) (hlookupQC : lookup defs QC = some C1) (hbody : Spec B1 (fun st qu _ _ acts d => st = R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R F QB QC == .. S

/- branch: @effect ..R F [..R -- ..S] [..R -- ..T] == ..T requires F == 0 -/
fbm_effect branch_effect_2 branchProg lit0 requires (F = 0) with (lit0 : Int) (B1 C1 : List Tok) (S T : Stack) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B1) (hlookupQC : lookup defs QC = some C1) (hbody : Spec C1 (fun st qu _ _ acts d => st = R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = T ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R F QB QC == .. T

/- empty?: @effect ..R == ..R #R=0 -/
fbm_effect empty__effect empty_Prog exact : .. R == .. R (if ((R.length : Int) = 0) then 1 else 0)

/- pushtop: @effect ..R A == A ..R -/
fbm_effect pushtop_effect pushtopProg lit0 lit1 exact with (self_pushtop : Int) (lit0 lit1 : Int) (hself_pushtop : lookup defs self_pushtop = some (pushtopProg lit0 lit1)) (hlookupLit0 : lookup defs lit0 = some [Tok.call self_pushtop]) (hlookupLit1 : lookup defs lit1 = some [Tok.swap, Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) @by-induction R.length : .. R A == (R) ++ [(A)]

/- _loop: @effect A [X -- F X] N == iterates(F,N,A) [X -- F X] 0 when 0 <= N -/
fbm_effect _loop_effect _loopProg lit0 lit1 requires (0 <= N) with (self__loop : Int) (lit0 lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg lit0 lit1)) (hlookupLit0 : lookup defs lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookupLit1 : lookup defs lit1 = some [Tok.push 1, Tok.sub, Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) @by-induction N - 1 : A Q N == [(0)] ++ [(Q)] ++ (SpecHist2 F N.toNat A rest)

/- loop: @effect A [X -- F X] N == iterates(F,N,A) [X -- F X] when 0 <= N -/
fbm_effect loop_effect loopProg self__loop requires (0 <= N) with (self__loop : Int) (self_loop : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A Q N == [(Q)] ++ (SpecHist2 F N.toNat A rest)

/- times: @effect A [X -- F X] N == iterates(F,N,A) when 0 <= N -/
fbm_effect times_effect timesProg self_loop requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_times : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A Q N == SpecHist2 F N.toNat A rest

/- seq: @effect A N [X -- F X] == iterates(F,N,A) when 0 <= N -/
fbm_effect seq_effect seqProg self_times requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_seq : Int) (self_times : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A N Q == SpecHist2 F N.toNat A rest

/- range: @effect A B == intRange(A,B+1) when 0 <= B - A -/
fbm_effect range_effect rangeProg self_seq lit0 requires (0 <= (B - A)) with (self__loop : Int) (self_loop : Int) (self_range : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_range : lookup defs self_range = some (rangeProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hBA : ((B - A).toNat : Int) = B - A := Int.toNat_of_nonneg hw; have hAdd : A + (B - A) = B := (by omega); fbm_verify [rangeProg, over_effect, dupd_effect, succ_effect, inc_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : A B == (intRange A (B + 1)) ++ (rest)

/- count: @effect N == intRange(0,N+1) when 0 <= N -/
fbm_effect count_effect countProg self_seq lit0 requires (0 <= N) with (self__loop : Int) (self_count : Int) (self_loop : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_count : lookup defs self_count = some (countProg self_seq lit0)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hN : (N + 1).toNat = N.toNat + 1 := (by omega); have hcast : ((N.toNat : Int)) = N := Int.toNat_of_nonneg hw; simp_all; fbm_verify [countProg, inc_effect, succ_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : N == (intRange 0 (N + 1)) ++ (rest)

/-- negitive?: @effect N == N<0 -/
theorem negitive__effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if (N < 0) then 1 else 0)) :
    Spec (negitive_Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [negitive_Prog]

/-- positive?: @effect N == 0<N -/
theorem positive__effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if (0 < N) then 1 else 0)) :
    Spec (positive_Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [positive_Prog]

/-- divisor?: @effect N D == (N%D)=0 requires D!=0 -/
theorem divisor__effect (defs : Defs) (N D : Int) (rest : Stack) (hw : (D ≠ 0)) (qq : Stack) (C0 : Int) (hC0 : C0 = (if ((tmod (N) (D)) = 0) then 1 else 0)) :
    Spec (divisor_Prog) (fun st qu _ _ acts d => st = (D) :: (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [divisor_Prog]

/-- even?: @effect N == (N%2)=0 -/
theorem even__effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if ((tmod (N) (2)) = 0) then 1 else 0)) :
    Spec (even_Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [even_Prog]

/-- odd?: @effect N == (N%2)!=0 -/
theorem odd__effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if ((tmod (N) (2)) ≠ 0) then 1 else 0)) :
    Spec (odd_Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [odd_Prog]

/-- sgn: @effect N == F ensures F = if 0 < N then 1 else if N < 0 then -1 else 0 -/
theorem sgn_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if (0 < N) then 1 else (if (N < 0) then (-1) else 0))) :
    Spec (sgnProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [sgnProg]

/- abs: @effect N == M ensures M = if N < 0 then -1*N else N -/
fbm_effect abs_effect absProg lit0 with (lit0 : Int) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.push (-1), Tok.mul]) (hC0 : C0 = (if (N < 0) then ((-1) * N) else N)) : .. R N == .. R C0

/-- sqr: @effect N == N^2 -/
theorem sqr_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (sqrProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((N ^ 2)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [sqrProg]

/- min: @effect A B == X ensures X = if A < B then A else B -/
fbm_effect min_effect minProg lit0 with (lit0 : Int) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then A else B)) : .. R A B == .. R C0

/- max: @effect A B == Y ensures Y = if A < B then B else A -/
fbm_effect max_effect maxProg lit0 with (lit0 : Int) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) : .. R A B == .. R C0

/- clamp: @effect LO HI X == Y requires LO <= HI ensures Y = if X < LO then LO else if HI < X then HI else X -/
fbm_effect clamp_effect clampProg lit0 lit1 requires (LO <= HI) with (lit0 : Int) (lit1 : Int) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.swap]) (hC0 : C0 = (if (X < LO) then LO else (if (HI < X) then HI else X))) : .. R LO HI X == .. R C0

/-- divrem: @effect A B == Q R requires B!=0 ensures Q = A/B ∧ R = A%B -/
theorem divrem_effect (defs : Defs) (A B : Int) (rest : Stack) (hw : (B ≠ 0)) (qq : Stack) :
    Spec (divremProg) (fun st qu _ _ acts d => st = (B) :: (A) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((tmod (A) (B))) :: ((tdiv (A) (B))) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [divremProg]

/- !: @effect N == M requires 0 <= N ensures M = fact(N) -/
fbm_effect __effect _Prog lit0 lit1 lit2 requires (0 <= N) with (self__ : Int) (lit0 lit1 lit2 : Int) (hself__ : lookup defs self__ = some (_Prog lit0 lit1 lit2)) (hlookupLit0 : lookup defs lit0 = some [Tok.dup, Tok.push 1, Tok.sub, Tok.call self__, Tok.mul]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.push 1]) (hlookupLit2 : lookup defs lit2 = some [Tok.swap]) @by-induction N - 1 : N == fact N

/-- nck: @effect N K == C requires 0 <= K ∧ K <= N ensures C = fact(N)/(fact(K)*fact(N-K)) -/
theorem nck_effect (defs : Defs) (N K : Int) (rest : Stack) (hw : ((0 <= K) ∧ (K <= N))) (self__ : Int) (self_nck : Int) (lit0 : Int) (__lit0 __lit1 __lit2 : Int) (qq : Stack) (hself__ : lookup defs self__ = some (_Prog __lit0 __lit1 __lit2)) (hself_nck : lookup defs self_nck = some (nckProg self__ lit0)) (hlookupLit0 : lookup defs lit0 = some [Tok.call self__]) (hlookup_Lit0 : lookup defs __lit0 = some [Tok.dup, Tok.push 1, Tok.sub, Tok.call self__, Tok.mul]) (hlookup_Lit1 : lookup defs __lit1 = some [Tok.drop, Tok.push 1]) (hlookup_Lit2 : lookup defs __lit2 = some [Tok.swap]) :
    Spec (nckProg self__ lit0) (fun st qu _ _ acts d => st = (K) :: (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((tdiv (fact N) ((fact K * fact (N - K))))) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [nckProg]

/-- n->S: @effect N == M requires 0 <= N ensures M = 10^N -/
theorem n__S_effect (defs : Defs) (N : Int) (rest : Stack) (hw : (0 <= N)) (qq : Stack) :
    Spec (n__SProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((10 ^ (N).toNat)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [n__SProg]

/-- n->S2: @effect N == M requires 0 <= N ensures M = 10^(2*N) -/
theorem n__S2_effect (defs : Defs) (N : Int) (rest : Stack) (hw : (0 <= N)) (qq : Stack) :
    Spec (n__S2Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((10 ^ ((2 * N)).toNat)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [n__S2Prog]

/-- n->K: @effect N == M ensures M = (6*N+4)/5+10 -/
theorem n__K_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (n__KProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (((tdiv (((6 * N) + 4)) (5)) + 10)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [n__KProg]

/-- p/q*S: @effect P Q N == M requires Q != 0 ∧ 0 <= N ensures M = 10^N*P/Q -/
theorem p_q_S_effect (defs : Defs) (P Q N : Int) (rest : Stack) (hw : ((Q ≠ 0) ∧ (0 <= N))) (qq : Stack) :
    Spec (p_q_SProg) (fun st qu _ _ acts d => st = (N) :: (Q) :: (P) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((tdiv (((10 ^ (N).toNat) * P)) (Q))) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [p_q_SProg]

/- ntrunc: @effect X N == M requires 0 <= N ∧ 10^N != 0 ensures M = X/10^N -/
fbm_effect ntrunc_effect ntruncProg requires ((0 <= N) ∧ ((10 ^ (N).toNat) ≠ 0)) @by-proof (have h10 : (10 : Int) ^ N.toNat ≠ 0 := (by induction N.toNat with | zero => decide | succ k ih => rw [Int.pow_succ]; exact Int.mul_ne_zero ih (by decide)); fbm_verify [ntruncProg, n__S_effect]) : X N == (tdiv (X) ((10 ^ (N).toNat)))

/-- atan_shared_odd_prev: @effect N == M ensures M = 2*N-1 -/
theorem atan_shared_odd_prev_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (atan_shared_odd_prevProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (((2 * N) - 1)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_odd_prevProg]

/-- atan_shared_odd_next: @effect N == M ensures M = 2*N+1 -/
theorem atan_shared_odd_next_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (atan_shared_odd_nextProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (((2 * N) + 1)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_odd_nextProg]

/-- atan_shared_sqr_keep2: @effect A B == A B P Q ensures P = A^2 ∧ Q = B^2 -/
theorem atan_shared_sqr_keep2_effect (defs : Defs) (A B : Int) (rest : Stack) (qq : Stack) :
    Spec (atan_shared_sqr_keep2Prog) (fun st qu _ _ acts d => st = (B) :: (A) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((B ^ 2)) :: ((A ^ 2)) :: (B) :: (A) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_sqr_keep2Prog]

/-- atan_shared_odd_from_precision: @effect N U V == U V O ensures O = (6*N+4)/5+10 -/
theorem atan_shared_odd_from_precision_effect (defs : Defs) (N U V : Int) (rest : Stack) (qq : Stack) :
    Spec (atan_shared_odd_from_precisionProg) (fun st qu _ _ acts d => st = (V) :: (U) :: (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (((tdiv (((6 * N) + 4)) (5)) + 10)) :: (V) :: (U) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_odd_from_precisionProg]

/-- atan_shared_num_zero: @effect N U V == Z ensures Z = 0 -/
theorem atan_shared_num_zero_effect (defs : Defs) (N U V : Int) (rest : Stack) (qq : Stack) :
    Spec (atan_shared_num_zeroProg) (fun st qu _ _ acts d => st = (V) :: (U) :: (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_num_zeroProg]

/-- atan_shared_abs_pair: @effect U V == A B ensures A = if U < 0 then -1*U else U ∧ B = if V < 0 then -1*V else V -/
theorem atan_shared_abs_pair_effect (defs : Defs) (U V lit0 lit1 : Int) (R : Stack) (qq : Stack) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.push (-1), Tok.mul]) (hlookupLit1 : lookup defs lit1 = some [Tok.push (-1), Tok.mul]) (hC0 : C0 = (if (V < 0) then ((-1) * V) else V)) (hC1 : C1 = (if (U < 0) then ((-1) * U) else U)) :
    Spec (atan_shared_abs_pairProg lit0 lit1) (fun st qu _ _ acts d => st = (V) :: (U) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: (C1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_abs_pairProg]

/-- atan_shared_sign_pair_product: @effect U V == U V S ensures S = if 0 < U*V then 1 else if U*V < 0 then -1 else 0 -/
theorem atan_shared_sign_pair_product_effect (defs : Defs) (U V : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if (0 < (U * V)) then 1 else (if ((U * V) < 0) then (-1) else 0))) :
    Spec (atan_shared_sign_pair_productProg) (fun st qu _ _ acts d => st = (V) :: (U) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: (V) :: (U) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [atan_shared_sign_pair_productProg]

/-- _atan__needs_pi4: @effect U V == (U+V)^2>2*V^2 -/
theorem _atan__needs_pi4_effect (defs : Defs) (U V : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if (((U + V) ^ 2) > (2 * (V ^ 2))) then 1 else 0)) :
    Spec (_atan__needs_pi4Prog) (fun st qu _ _ acts d => st = (V) :: (U) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [_atan__needs_pi4Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_pi_ffp_8r6301__guard_digits: @effect == 20 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_pi_ffp_8r6301__guard_digits_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_pi_ffp_8r6301__guard_digitsProg) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (20) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_pi_ffp_8r6301__guard_digitsProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_atan_ffp_1xx71e0__diff_sum: @effect U V == D S ensures D = U-V ∧ S = U+V -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_atan_ffp_1xx71e0__diff_sum_effect (defs : Defs) (U V : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_atan_ffp_1xx71e0__diff_sumProg) (fun st qu _ _ acts d => st = (V) :: (U) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((U + V)) :: ((U - V)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_atan_ffp_1xx71e0__diff_sumProg]

-- ASSUMED: same n/4 strong induction as __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next (mutual cluster: neither member proves without it)
/- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base: @effect N == M requires 0 <= N ensures M = 2*⌊sqrt(N>>2)⌋₀ -/
fbm_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next requires (0 <= N) with (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : Int) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 : Int) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next)) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1)) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 = some incProg) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit1 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 = some [Tok.dup, Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0, Tok.cond]) @by-axiom "same n/4 strong induction as __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next (mutual cluster: neither member proves without it)" : N == (2 * ⌊(Fbm.sqrt ((shr (N) (2))))⌋₀)

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__pick: @effect N X == Y ensures Y = if (X+1)*(X+1) <= N then X+1 else X -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__pick_effect (defs : Defs) (N X lit0 : Int) (R : Stack) (qq : Stack) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some incProg) (hC0 : C0 = (if (((X + 1) * (X + 1)) <= N) then (X + 1) else X)) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__pickProg lit0) (fun st qu _ _ acts d => st = (X) :: (N) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__pickProg]

-- ASSUMED: strong induction on n with n/4 step beyond N-1/R.length patterns
/- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next: @effect N == Y requires 0 <= N ensures Y = ⌊sqrt(N)⌋₀ -/
fbm_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg lit0 lit1 requires (0 <= N) with (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : Int) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (lit0 lit1 : Int) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next)) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg lit0 lit1)) (hlookupLit0 : lookup defs lit0 = some incProg) (hlookupLit1 : lookup defs lit1 = some [Tok.dup, Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push lit0, Tok.cond]) @by-axiom "strong induction on n with n/4 step beyond N-1/R.length patterns" : N == ⌊(Fbm.sqrt (N))⌋₀

/-- isqrt: @effect X == M requires 0 <= X ensures M = ⌊sqrt(X)⌋₀ -/
theorem isqrt_effect (defs : Defs) (X : Int) (rest : Stack) (hw : (0 <= X)) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : Int) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (self_isqrt : Int) (lit0 : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 : Int) (qq : Stack) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next)) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1)) (hself_isqrt : lookup defs self_isqrt = some (isqrtProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next lit0)) (hlookupLit0 : lookup defs lit0 = some [Tok.push 1, Tok.push 0, Tok.div]) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 = some incProg) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit1 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 = some [Tok.dup, Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0, Tok.cond]) :
    Spec (isqrtProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next lit0) (fun st qu _ _ acts d => st = (X) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (⌊(Fbm.sqrt (X))⌋₀) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [isqrtProg]

/-- isqrtrem: @effect X == Q R requires 0 <= X ensures Q = ⌊sqrt(X)⌋₀ ∧ R = X-⌊sqrt(X)⌋₀^2 -/
theorem isqrtrem_effect (defs : Defs) (X : Int) (rest : Stack) (hw : (0 <= X)) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : Int) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (self_isqrt : Int) (self_isqrtrem : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 : Int) (isqrt_lit0 : Int) (qq : Stack) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next)) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1)) (hself_isqrt : lookup defs self_isqrt = some (isqrtProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next isqrt_lit0)) (hself_isqrtrem : lookup defs self_isqrtrem = some (isqrtremProg self_isqrt)) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 = some incProg) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit1 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 = some [Tok.dup, Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0, Tok.cond]) (hlookupisqrtLit0 : lookup defs isqrt_lit0 = some [Tok.push 1, Tok.push 0, Tok.div]) :
    Spec (isqrtremProg self_isqrt) (fun st qu _ _ acts d => st = (X) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((X - (⌊(Fbm.sqrt (X))⌋₀ ^ 2))) :: (⌊(Fbm.sqrt (X))⌋₀) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [isqrtremProg]

/-- nsqrt: @effect N X == M requires 0 <= X ∧ 0 <= N ensures M = ⌊sqrt(X*10^(2*N))⌋₀ -/
theorem nsqrt_effect (defs : Defs) (N X : Int) (rest : Stack) (hw : ((0 <= X) ∧ (0 <= N))) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : Int) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : Int) (self_isqrt : Int) (self_nsqrt : Int) (lit0 : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 : Int) (isqrt_lit0 : Int) (qq : Stack) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__baseProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next)) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1)) (hself_isqrt : lookup defs self_isqrt = some (isqrtProg self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next isqrt_lit0)) (hself_nsqrt : lookup defs self_nsqrt = some (nsqrtProg self_isqrt lit0)) (hlookupLit0 : lookup defs lit0 = some [Tok.push 1, Tok.push 0, Tok.div]) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0 = some incProg) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__nextLit1 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit1 = some [Tok.dup, Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__base, Tok.dup, Tok.push 1, Tok.add, Tok.dup, Tok.mul, Tok.qpush, Tok.swap, Tok.qpull, Tok.swap, Tok.gt, Tok.push 0, Tok.eq, Tok.push __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_lit0, Tok.cond]) (hlookupisqrtLit0 : lookup defs isqrt_lit0 = some [Tok.push 1, Tok.push 0, Tok.div]) :
    Spec (nsqrtProg self_isqrt lit0) (fun st qu _ _ acts d => st = (X) :: (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (⌊(Fbm.sqrt ((X * (10 ^ ((2 * N)).toNat))))⌋₀) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  have harg : (0:Int) ≤ X * 10 ^ (N*2).toNat := Int.mul_nonneg hw.1 (Int.pow_nonneg (by decide)); fbm_verify [nsqrtProg, n__S2_effect, n__S_effect, isqrt_effect, __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_sqrt_ffp_1m6zvi0__next_effect]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_cbrt_ffp_1ti7iot__closer: @effect X N == X N T requires N^2 != 0 ensures T = (X/N^2+N*2)/3 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_cbrt_ffp_1ti7iot__closer_effect (defs : Defs) (X N : Int) (rest : Stack) (hw : ((N ^ 2) ≠ 0)) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_cbrt_ffp_1ti7iot__closerProg) (fun st qu _ _ acts d => st = (N) :: (X) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((tdiv (((tdiv (X) ((N ^ 2))) + (N * 2))) (3))) :: (N) :: (X) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_cbrt_ffp_1ti7iot__closerProg]

-- ASSUMED: remainder-decrease needs well-founded induction beyond N-1/R.length patterns
/- gcd: @effect A B == G ensures G = gcd(A,B) -/
fbm_effect gcd_effect gcdProg lit0 with (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t : Int) (self_gcd : Int) (lit0 : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0 : Int) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__tProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0)) (hself_gcd : lookup defs self_gcd = some (gcdProg lit0)) (hlookupLit0 : lookup defs lit0 = some [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t]) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__tLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0 = some [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t]) @by-axiom "remainder-decrease needs well-founded induction beyond N-1/R.length patterns" : A B == (Fbm.gcd (A) (B))

/-- lcm: @effect A B == L requires gcd(A,B) != 0 ensures L = A*(B/gcd(A,B)) -/
theorem lcm_effect (defs : Defs) (A B : Int) (rest : Stack) (hw : ((Fbm.gcd (A) (B)) ≠ 0)) (self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t : Int) (self_gcd : Int) (self_lcm : Int) (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0 : Int) (gcd_lit0 : Int) (qq : Stack) (hself___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t : lookup defs self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t = some (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__tProg __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0)) (hself_gcd : lookup defs self_gcd = some (gcdProg gcd_lit0)) (hself_lcm : lookup defs self_lcm = some (lcmProg self_gcd)) (hlookup__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__tLit0 : lookup defs __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t_lit0 = some [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t]) (hlookupgcdLit0 : lookup defs gcd_lit0 = some [Tok.call self___home_hatch_workspace_repos_f_flat_minor_ff_lib_math_gcd_ffp_rk8jlw__t]) :
    Spec (lcmProg self_gcd) (fun st qu _ _ acts d => st = (B) :: (A) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((A * (tdiv (B) ((Fbm.gcd (A) (B)))))) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [lcmProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_0: @effect N == M ensures M = N+1 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_0_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_0Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((N + 1)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_0Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_1: @effect N == M ensures M = N+2 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_1_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_1Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((N + 2)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_1Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_2: @effect N == M ensures M = 2*N -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_2_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_2Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((2 * N)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_2Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_3: @effect N == M requires 0 <= N ensures M = 2^N -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_3_effect (defs : Defs) (N : Int) (rest : Stack) (hw : (0 <= N)) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_3Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((2 ^ (N).toNat)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_ack_ffp_1n4r6f7__F_3Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__simple-composite?: @effect N == F ensures F = if (N%2)=0 then 1 else if (N%3)=0 then 1 else 0 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__simple_composite__effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) (C0 : Int) (hC0 : C0 = (if ((tmod (N) (2)) = 0) then 1 else (if ((tmod (N) (3)) = 0) then 1 else 0))) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__simple_composite_Prog) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__simple_composite_Prog]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__witness_probable: @effect S N X == B ensures B = 0 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__witness_probable_effect (defs : Defs) (S N X : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__witness_probableProg) (fun st qu _ _ acts d => st = (X) :: (N) :: (S) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (0) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_primes_ffp_1vl47ru__witness_probableProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__n: @effect == 20 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__n_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__nProg) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (20) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__nProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__s: @effect == 100000000000000000000 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__s_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__sProg) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (100000000000000000000) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__sProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__ln2: @effect == 69314718055994530941 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__ln2_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__ln2Prog) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (69314718055994530941) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_log_ffp_rs3or0__ln2Prog]

/- ilb: @effect N == M requires 0 <= N ensures M = ilog2(N) -/
fbm_effect ilb_effect ilbProg lit0 lit1 lit2 requires (0 <= N) with (self_ilb : Int) (lit0 lit1 lit2 : Int) (hself_ilb : lookup defs self_ilb = some (ilbProg lit0 lit1 lit2)) (hlookupLit0 : lookup defs lit0 = some [Tok.push 1, Tok.shr, Tok.call self_ilb, Tok.push 1, Tok.add]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.push 0]) (hlookupLit2 : lookup defs lit2 = some [Tok.swap]) @by-induction N >> 1 : N == ilog2 N

/-- ilog: @effect N == M requires 0 <= N ensures M = ilog10(N) -/
theorem ilog_effect (defs : Defs) (N : Int) (rest : Stack) (hw : (0 <= N)) (self_ilog : Int) (lit0 lit1 lit2 : Int) (qq : Stack) (hself_ilog : lookup defs self_ilog = some (ilogProg lit0 lit1 lit2)) (hlookupLit0 : lookup defs lit0 = some [Tok.push 10, Tok.div, Tok.call self_ilog, Tok.push 1, Tok.add]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.push 0]) (hlookupLit2 : lookup defs lit2 = some [Tok.swap]) :
    Spec (ilogProg lit0 lit1 lit2) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (ilog10 N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  have hnn : 0 ≤ N := by omega
  have key : ∀ (m : Nat) (N : Int) (qq : Stack), 0 ≤ N → N.toNat = m → Spec (ilogProg lit0 lit1 lit2) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (ilog10 N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro N qq hnn0 e
      by_cases h : 10 ≤ N
      · have h_lt : (tdiv N 10).toNat < m := by
          have h1 : (tdiv N 10).toNat = N.toNat / 10 := tdiv10_toNat N hnn0
          omega
        have h_nn2 : 0 ≤ tdiv N 10 := tdiv10_nonneg N hnn0
        have ih_call := ih ((tdiv N 10).toNat) h_lt (tdiv N 10) qq h_nn2 rfl
        fbm_verify [ilogProg, branch_effect_1, ih_call, ih]
      · fbm_verify [ilogProg, branch_effect_2]
  exact key N.toNat N qq hnn rfl

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__n: @effect == 150 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__n_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__nProg) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (150) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__nProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__e: @effect == 2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__e_effect (defs : Defs) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__eProg) (fun st qu _ _ acts d => st = rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__eProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__terms: @effect N == M ensures M = (6*(N+20)+4)/5+10 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__terms_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__termsProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (((tdiv (((6 * (N + 20)) + 4)) (5)) + 10)) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__termsProg]

/-- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__floor_half: @effect X == M ensures M = X>>1 -/
theorem __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__floor_half_effect (defs : Defs) (X : Int) (rest : Stack) (qq : Stack) :
    Spec (__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__floor_halfProg) (fun st qu _ _ acts d => st = (X) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((shr (X) (1))) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__floor_halfProg]

/- iexp: @effect X == M requires 0 <= X ∧ 10^(X*150) != 0 ensures M = 2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260^X/10^(X*150) -/
fbm_effect iexp_effect iexpProg requires ((0 <= X) ∧ ((10 ^ ((X * 150)).toNat) ≠ 0)) @by-proof (have h10 : (10 : Int) ^ (X*150).toNat ≠ 0 := (by induction (X*150).toNat with | zero => decide | succ k ih => rw [Int.pow_succ]; exact Int.mul_ne_zero ih (by decide)); fbm_verify [iexpProg, __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__e_effect, __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_exp_ffp_drk5h9__n_effect, n__S_effect]) : X == (tdiv ((2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260 ^ (X).toNat)) ((10 ^ ((X * 150)).toNat)))

/- __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_prn_ffp_1pl6w5y__needs-zero: @effect X N == F ensures F = if N <= 1 then 0 else if X < 10^(N-1) then 1 else 0 -/
fbm_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_prn_ffp_1pl6w5y__needs_zero_effect __home_hatch_workspace_repos_f_flat_minor_ff_lib_math_prn_ffp_1pl6w5y__needs_zeroProg with (C0 : Int) (hC0 : C0 = (if (N <= 1) then 0 else (if (X < (10 ^ ((N - 1)).toNat)) then 1 else 0))) @by-proof (have hE : ∀ N : Int, 0 ≤ (if 1 < N then (1:Int) else 0) * (N - 1) := (by intro N; split; omega; omega); fbm_verify [__home_hatch_workspace_repos_f_flat_minor_ff_lib_math_prn_ffp_1pl6w5y__needs_zeroProg, rot_effect, bury_effect, swapd_effect, dec_effect, dig_effect, n__S_effect, and_effect, truthy__effect, nz__effect, zero__effect, not_effect]) : X N == C0

/- mychoose: @effect F A B == X ensures X = if F != 0 then A else B -/
fbm_effect mychoose_effect mychooseProg lit0 with (lit0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : .. R F A B == .. R (if (F ≠ 0) then A else B)

/- mysort2: @effect A B == X Y ensures X = if A < B then A else B ∧ Y = if A < B then B else A -/
fbm_effect mysort2_effect mysort2Prog lit0 with (lit0 : Int) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) (hC1 : C1 = (if (A < B) then A else B)) : .. R A B == .. R C1 C0

/- myloop: @effect A [X -- F X] N == iterates(F,N,A) [X -- F X] when 0 <= N -/
fbm_effect myloop_effect myloopProg self__loop requires (0 <= N) with (self__loop : Int) (self_myloop : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_myloop : lookup defs self_myloop = some (myloopProg self__loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A Q N == [(Q)] ++ (SpecHist2 F N.toNat A rest)

/- myrange: @effect A B == intRange(A,B+1) when 0 <= B - A -/
fbm_effect myrange_effect myrangeProg self_seq lit0 requires (0 <= (B - A)) with (self__loop : Int) (self_loop : Int) (self_myrange : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_myrange : lookup defs self_myrange = some (myrangeProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hBA : ((B - A).toNat : Int) = B - A := Int.toNat_of_nonneg hw; have hAdd : A + (B - A) = B := (by omega); fbm_verify [rangeProg, over_effect, dupd_effect, succ_effect, inc_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : A B == (intRange A (B + 1)) ++ (rest)

/- mycount: @effect N == intRange(0,N+1) when 0 <= N -/
fbm_effect mycount_effect mycountProg self_seq lit0 requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_mycount : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_mycount : lookup defs self_mycount = some (mycountProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hN : (N + 1).toNat = N.toNat + 1 := (by omega); have hcast : ((N.toNat : Int)) = N := Int.toNat_of_nonneg hw; simp_all; fbm_verify [countProg, inc_effect, succ_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : N == (intRange 0 (N + 1)) ++ (rest)
