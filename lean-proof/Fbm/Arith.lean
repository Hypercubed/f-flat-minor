/- Fbm.Arith: proven-once computational arithmetic identities.

   Home for the shared computational arithmetic identities
   (`int_pow_two`, `int_shl_one`, `int_double`) that generated
   `@effect` proofs need,    plus the opaque spec-side helper shared across files (`Fbm.gcd`). It imports only `Fbm.Interp` (for `shl`
   etc.) and core Lean -- NEVER `Fbm.Prover`, never Mathlib.
   Generated files carry `import Fbm.Arith` (see `LEAN_HEADER` in
   `emitter.py`). When Mathlib arrives, that import line switches
   to the Mathlib import, `ring` replaces these lemmas, and this
   file is deleted.

   Single-file helpers live in their files' `@lean` blocks, not
   here (precedent: `factNat`/`fact` + helpers in `num.ffp`): the
   `ilog` cluster (`ilbNat`/`ilog10Nat`/`ilog2`/`ilog10` + unfolds,
   bridges, decrease lemmas) lives in `ff/lib/math/log.ffp`; the
   sqrt cluster (`isqrt`/`Fbm.sqrt`/`floor_sqrt`) lives in
   `ff/lib/math/sqrt.ffp`. The generic pieces it used to carry —
   `Fbm.floor` and the `⌊e⌋₀` notation — live here instead.
   Each lemma moved there is `@[simp]` or plain exactly as it was here, and
   `tryArithUnfold` picks up file-local `Eq` helpers generically,
   so no tactic changes were needed. Spelling-aligned calls
   (`gcd`→`Fbm.gcd`, `sqrt`→`Fbm.sqrt` under `⌊...⌋₀`) resolve via
   the emitter's `_FBM_SPECS` table
   (generated files carry `@lean` blocks verbatim and
   `open scoped Fbm`), so no import changes were needed either.

   Each lemma is `@[simp]` so the existing `simp_all` closer in
   `fbm_verify` picks it up with zero tactic changes. Each proof
   closes with core-Lean-only tactics (no Mathlib, no new solvers).

   Left out as needing-Mathlib: the `tdiv`/`tmod` roundtrip
   (`tdiv a b * b + tmod a b = a`) needs divisibility reasoning
   beyond `simp`/`omega`/`decide` (verified: `simp_all` makes no
   progress on the unfolded goal). -/
import Fbm.Interp

/- `Fbm`-scoped spec helper(s). The namespace exists so generated
   files can `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
   The `⌊e⌋₀` truncation notation and its `Fbm.floor` target live
   here (moved from `sqrt.ffp`'s `@lean` block 2026-11-30: generic
   math belongs here, sqrt-specific defs stay with sqrt). Bare
   `⌊e⌋` (floor toward -inf) is reserved. -/
/-- Truncation at spec level: takes the toward-zero truncation of
    a Rational spec value to `Int`. The nine transcendental spec
    functions (`exp`, `cosh`, `sinh`, `atan`, `atan_ratio`, `atanh`,
    `atanh_ratio`, `ln`, `log10`) are `Rat`-valued, so a scaled effect
    like `⌊10^N * exp(X)⌋₀` truncates the rational scaled value —
    this is what makes `nexp(1, 1) = 27` expressible (`10 * e`
    is `27.18…` as a `Rat`, truncated toward zero to `27`).
    `Int` arguments coerce to `Rat`, so an integer-valued
    `⌊sqrt(X)⌋₀` (and `⌊cbrt(X)⌋₀`, whose `Fbm.cbrt` is `Int`-valued)
    is still just `sqrt(X)` (resp. `cbrt(X)`). Bare `⌊...⌋` (floor
    toward -inf) is reserved and rejected — always write
    `⌊...⌋₀`. Not `@[simp]`; rewrite via `floor_sqrt` / `floor_cbrt`. -/
def Fbm.floor (r : Rat) : Int := Int.tdiv r.num (r.den : Int)

/-- Truncating an integer-valued `Rat` is the integer itself
    (so an integer-valued `⌊sqrt(X)⌋₀` is still just `sqrt(X)`).
    Marked `@[simp]` so `floor_sqrt` and the `fbm_verify` closer
    rewrite `⌊↑n⌋₀` goals to `n`. -/
@[simp] theorem Fbm.floor_intCast (n : Int) : Fbm.floor (n : Rat) = n := by
  unfold Fbm.floor
  simp
namespace Fbm
/-- Greatest common divisor on Int (F♭m `gcd(A,B)` in effects).
    Defined from `Nat.gcd` on magnitudes; `Fbm.gcd` is the Lean-side
    name so the `gcd(...)` effect spelling emits with no per-function
    mapping branch (same pattern as `land`/`lor`). Not `@[simp]`: it
    is an opaque spec function for assumed/proved lemmas, not
    computed by `step`. -/
def gcd (a b : Int) : Int := (Nat.gcd a.natAbs b.natAbs : Int)
/-- Opaque spec functions for the nine transcendental words (`exp`,
    `cosh`/`sinh`, `atan`/`atanh`, `ln`/`log10`). Each is
    a placeholder name so effects can state the value they
    compute (`X == ⌊cosh(X)⌋₀`) instead of an opaque `M` — the
    effect is readable, but the `opaque` declares nothing, so it
    proves nothing about the word yet. They are `Rat`-valued:
    the true exp / cosh / sinh / atan / atanh / ln / log10
    are fractional, and an `Int`-valued spec cannot state
    a scaled effect (`10 * exp(1)` is a multiple of 10, never
    27 for `nexp(1, 1)`); the word returns the toward-zero
    truncation `⌊10^N * f(X)⌋₀` of the rational scaled value.
    `cbrt` is NOT opaque anymore: `Fbm.cbrt` below is the real
    integer-cube-root specification (`Int → Int`), since the true
    cube root is algebraic and its integer truncation is statable
    in core Lean (unlike the transcendental nine, which need `Real`).
    `atan_ratio`/`atanh_ratio` take the ratio as two arguments
    (`atan_ratio(U, V)` is `atan(u/v)` as a real ratio); writing
    `atan(U / V)` would be integer `tdiv`, which truncates and
    is the wrong statement. The `π` words (`npi`, `tau`,
    `half_pi`, `__den_zero`, `__quarter_pi`) are NOT covered
    here: `π` is a real constant, not an `Int`, and needs its
    own design decision. When a real definition replaces an
    `opaque` here, it MUST come from known-good mathematics
    (the textbook definition), never from the ff word's body or
    effect — a definition derived from the code would make the
    verification circular (it would prove the word equals
    itself) and could not catch a bad definition in the ff lib.
    The dependency is math → spec → effect → word, never
    word → spec. -/
-- Real-definition blocker (2026-12-05, real-definitions): the nine below are
-- TRANSCENDENTAL and stay `opaque` until a Real foundation exists. Core Lean
-- 4.36.0 (`Fbm/*` imports core only, no Mathlib per proposal) has no `Real`,
-- no limits/series, so a true real definition is unstatable here. Each names
-- the effect-level `@by-axiom` liability only; zero property axioms have
-- accumulated against these placeholders as of 2026-12-05 (all transcendental
-- words are `@by-axiom` at the effect level, e.g. `nexp`/`ncosh`/`nsinh`
-- via unproven `__parts`, `_atan__scaled` family, `atanh`/`nln2` via unproven
-- series callees), so 3.1 has nothing to discharge until 2.x lands.
opaque exp (x : Int) : Rat -- blocked on Real; no property axioms yet (nexp unproven at effect level)
opaque cosh (x : Int) : Rat -- blocked on Real; no property axioms yet (ncosh via unproven nexp)
opaque sinh (x : Int) : Rat -- blocked on Real; no property axioms yet (nsinh via unproven nexp)
opaque atan (x : Int) : Rat -- blocked on Real; no property axioms yet (_atan__scaled unproven)
opaque atan_ratio (u v : Int) : Rat -- blocked on Real; no property axioms yet (range-reduction unproven)
opaque atanh (x : Int) : Rat -- blocked on Real; no property axioms yet (series callee unproven)
opaque atanh_ratio (u v : Int) : Rat -- blocked on Real; no property axioms yet (series callee unproven)
opaque ln (x : Int) : Rat -- blocked on Real; no property axioms yet (nln2/atanh chain unproven)
opaque log10 (x : Int) : Rat -- blocked on Real; no property axioms yet (ilog-based approximation, not true floor)
/-- Integer cube root at spec level (F♭m effects write `⌊cbrt(X)⌋₀`).
    The true real cube root is irrational (e.g. `cbrt 2`), so no `Rat`-valued
    function equals it; the spec names the INTEGER result directly, from
    textbook integer-root mathematics independent of the ff word (`cbrt.ffp`)
    and its effect (anti-circularity gate: math → spec → effect → word):
    for `X ≥ 0`, `cbrt X` is the unique `r ≥ 0` with `r^3 ≤ X < (r+1)^3`;
    for `X < 0`, toward-zero truncation `cbrt X = -(cbrtNat |X|)` (so
    `cbrt 2 = 1`, `cbrt (-2) = -1`, `cbrt (-8) = -2`, verified against the
    runtime `icbrt`). Computed by bounded upward search (`cbrtNatAux`),
    fuelled by `n` so core Lean accepts it without Mathlib/well-founded
    machinery. The `⌊cbrt(X)⌋₀` effect form is unchanged: `Int` coerces to
    `Rat` under `⌊·⌋₀` and `floor_cbrt` rewrites it to `cbrt X`. -/
def cbrtNatAux (n guess fuel : Nat) : Nat :=
  match fuel with
  | 0 => guess
  | fuel + 1 => if (guess + 1) ^ 3 ≤ n then cbrtNatAux n (guess + 1) fuel else guess
/-- Bounded integer cube root on `Nat`: `cbrtNat n` is the greatest `r` with
    `r^3 ≤ n` (uniqueness/inequality lemmas are future work; the definition
    itself is the real specification). -/
def cbrtNat (n : Nat) : Nat := cbrtNatAux n 0 n
/-- Toward-zero integer cube root on `Int` (the `cbrt(X)` of effects). -/
def cbrt (x : Int) : Int :=
  if 0 ≤ x then (cbrtNat x.toNat : Int) else - (cbrtNat x.natAbs : Int)
/-- Truncating the integer cube root is the integer root itself (mirror of
    `floor_sqrt`). Marked `@[simp]` so the `fbm_verify` closer rewrites
    stated `⌊cbrt X⌋₀` goals to the `cbrt X` form. Axioms: standard only. -/
@[simp] theorem floor_cbrt (x : Int) : Fbm.floor (Fbm.cbrt x) = Fbm.cbrt x :=
  Fbm.floor_intCast _
/-- `⌊e⌋₀`: toward-zero truncation of a Rational spec
    expression to `Int` (F♭m effects write `⌊sqrt(X)⌋₀` for the
    integer root, `⌊10^N * exp(X)⌋₀` for the scaled exp).
    Elaborates to the `Fbm.floor` application above: F♭m
    integer arithmetic truncates toward zero, while bare `⌊⌋`
    universally means floor toward -inf, which core Lean cannot
    represent — so bare `⌊...⌋` is reserved. `scoped` so a future
    Mathlib import can't collide; generated files enable it via
    `open scoped Fbm` (see `LEAN_HEADER` in `emitter.py`).
    Closed-bracket form, so no precedence interaction with the
    generated expression grammar. (Lean 4.36.0 `scoped notation`
    form: bare `e` binder, `=>` target resolved at definition
    site.) -/
scoped notation "⌊" e "⌋₀" => Fbm.floor e
end Fbm

/-- `N ^ 2 = N * N` (unblocks `sqr: N == N^2`, whose ladder leaves
    `(N * N) :: rest` against the stated `(N ^ 2) :: rest`).
    Proved by two core `Int.pow` rewrites; the `[simp]` direction is
    `^`-to-`*` (the direction core `Int.pow_*` lemmas unfold), and no
    core simp lemma matches a literal `^ 2`, so it cannot loop with
    them. Axioms: standard only. -/
@[simp] theorem int_pow_two (N : Int) : N ^ 2 = N * N := by
  rw [Int.pow_succ, Int.pow_one]

/-- `shl N 1 = N * 2` (for the coming `<<1` family: one left shift
    is doubling). `Interp.shl` computes `N * (2 ^ (1).toNat)` here;
    `simp` discharges the `0 ≤ 1` guard and the literal
    `toNat` / `^` reductions. Axioms: standard only. -/
@[simp] theorem int_shl_one (N : Int) : shl N 1 = N * 2 := by
  unfold shl
  simp

/-- `N + N = 2 * N` (for the coming doubling family: `dup +`
    leaves `N + N` where effects state `2 * N`). Linear, so `omega`
    closes it. Axioms: standard only. -/
@[simp] theorem int_double (N : Int) : N + N = 2 * N := by
  omega
