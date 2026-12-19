import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

macro "ntrunc_proof" : tactic => `(tactic| fbm_unscoped (
   have h10 : (10 : Int) ^ N.toNat ≠ 0 := (by induction N.toNat with | zero => decide | succ k ih => rw [Int.pow_succ]; exact Int.mul_ne_zero ih (by decide));
   fbm_verify
))
