import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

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
