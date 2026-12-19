import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

macro "range_proof" : tactic => `(tactic| fbm_unscoped (
   have hBA : ((B - A).toNat : Int) = B - A := Int.toNat_of_nonneg hw; have hAdd : A + (B - A) = B := (by omega);
   fbm_verify [seq_effect, succ_effect]
))

macro "count_proof" : tactic => `(tactic| fbm_unscoped (
   have hN : (N + 1).toNat = N.toNat + 1 := (by omega); have hcast : ((N.toNat : Int)) = N := Int.toNat_of_nonneg hw; simp_all;
   fbm_verify [seq_effect, succ_effect]
))
