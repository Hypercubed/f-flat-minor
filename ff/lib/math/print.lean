import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

macro "needs_zero_proof" : tactic => `(tactic| fbm_unscoped (
   have hE : ∀ N : Int, 0 ≤ (if 1 < N then (1:Int) else 0) * (N - 1) := (by intro N; split; omega; omega);
   fbm_verify
))
