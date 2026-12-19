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
