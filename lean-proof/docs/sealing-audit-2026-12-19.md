# Sealing audit baseline (2026-12-19)

Audit-mode inventory for the `sealed-definitions` OpenSpec change
(task 1.1), run over the full 21-file gate on `lean` at `1d60347`
with `FBM_SEALING_AUDIT=1`. No enforcement, no `@unfolding`, no
rulesets: the prover ran exactly as today and verdicts were
identical with audit on and off (Files=21, Tests=1599, PASS both
ways).

## How to read this

A theorem **leaks** when its finished proof term traverses a
public word's `Prog` definition without applying that word's
effect theorem, applies an effect theorem for a word it does not
directly call, references a model definition or equation lemma
beyond its statement (own-word models exempt), or its proof body
statically unfolds a sealed definition (`unfold`/`delta`/
`simp [NAME]`/`show`/`change` forms, comments and strings masked).
Own body and same-file private (`_`-prefixed) helpers are exempt,
per design D1. Simp lemmas consumed are counted separately: they
size the future default ruleset and are not by themselves
contract leakage.

Headline interpretation: leakage is concentrated in automation
strategy, not missing contract facts. The most-traversed
definitions are core shuffle/branch words (`over`, `swapd`,
`slip`, `not`, `rot`, `branch`, `zero?`, `choose`, `dip`) that
`fbm_verify` peels token-by-token when they appear inline in an
append chain, because auto-callee application only closes
whole-program same-shape goals. Enforcing sealing therefore
mostly means teaching the prover to compose direct callees
through their effects mid-chain (or exempting eval-free shuffles
by design decision), not strengthening dozens of effects.
Non-direct callee application is rare (12), model leakage is
confined to `ncosh`/`nsinh` referencing `nexpM`/`nexpK`, and
static unfolding forms only in the exp proof macros.

Limits, stated plainly: proof-term inspection cannot see
unfolding that leaves no constant trace (e.g. `simp_all`
unfolding a model definition whose equation lemma does not
survive into the proof term), and the static scan is a lint over
enumerated forms, not a proof of absence. Counts are a baseline
for enforcement sequencing, not a kernel guarantee.

- Theorems audited: 153 proven across 18 files
- Leaking theorems: 69 (84 clean)
- Clean files (enforceable with no exceptions): 2/18 — pi.ffp, primitives.test.ffp
- Sealed Prog traversals: 158 (33 distinct definitions)
- Non-direct callee applications: 12 (7 distinct)
- Model/equation references beyond statement: 4
- Static unfolding forms in proof bodies: 6
- Distinct simp lemmas consumed: 63

## Per-file debt

| file | theorems | leaking | sealed Prog | non-direct | model refs | static |
|---|---|---|---|---|---|---|
| ack.ffp | 4 | 1 | 0 | 1 | 0 | 0 |
| arith.ffp | 7 | 5 | 11 | 0 | 0 | 0 |
| atan-core.ffp | 1 | 1 | 4 | 0 | 0 | 0 |
| atan-shared.ffp | 12 | 10 | 20 | 1 | 0 | 0 |
| atan.ffp | 1 | 1 | 3 | 0 | 0 | 0 |
| cbrt.ffp | 4 | 3 | 6 | 1 | 0 | 0 |
| core.ff | 52 | 25 | 45 | 4 | 0 | 0 |
| exp.ffp | 14 | 9 | 35 | 1 | 4 | 0 |
| gcd.ffp | 1 | 1 | 1 | 0 | 0 | 0 |
| log.ffp | 3 | 2 | 4 | 2 | 0 | 0 |
| num.ffp | 2 | 2 | 5 | 1 | 0 | 0 |
| pi.ffp | 1 | 0 | 0 | 0 | 0 | 0 |
| precision.ffp | 5 | 2 | 3 | 0 | 0 | 0 |
| pred.ffp | 5 | 2 | 3 | 1 | 0 | 0 |
| primes.ffp | 2 | 1 | 3 | 0 | 0 | 0 |
| primitives.test.ffp | 34 | 0 | 0 | 0 | 0 | 0 |
| print.ffp | 1 | 1 | 9 | 0 | 0 | 0 |
| sqrt.ffp | 4 | 3 | 6 | 0 | 0 | 0 |

## Most-traversed sealed definitions

- `overProg`: 17
- `swapdProg`: 14
- `slipProg`: 13
- `notProg`: 11
- `rotProg`: 10
- `branchProg`: 10
- `zero_x3fProg`: 9
- `chooseProg`: 7
- `n_x2d_x3eSProg`: 7
- `dipProg`: 6
- `negitive_x3fProg`: 6
- `digProg`: 5
- `truthy_x3fProg`: 5
- `buryProg`: 4
- `loopProg`: 3
- `absProg`: 3
- `p_x2fq_x2aSProg`: 3
- `dupdProg`: 2
- `andProg`: 2
- `nz_x3fProg`: 2
- `timesProg`: 2
- `nipProg`: 2
- `sqrProg`: 2
- `positive_x3fProg`: 2
- `dup2Prog`: 2

## Most-applied non-direct callee theorems

- `false_effect`: 4
- `_x21_x3d_effect`: 3
- `dig_effect`: 1
- `not_effect`: 1
- `true_effect`: 1
- `_x2b_x2b_effect`: 1
- `sort2_effect`: 1

## Leaking theorems

- `core.ff` `dipd`: unfolds slipProg
- `core.ff` `rot`: applies dig_effect
- `core.ff` `dup2`: unfolds dupdProg
- `core.ff` `sip`: unfolds slipProg
- `core.ff` `sipd`: unfolds dipProg, slipProg
- `core.ff` `bi`: unfolds sipProg, slipProg, digProg
- `core.ff` `bi2`: unfolds slipProg
- `core.ff` `nz?`: unfolds notProg, zero_x3fProg
- `core.ff` `falsey?`: applies not_effect
- `core.ff` `!=`: unfolds notProg
- `core.ff` `<=`: unfolds notProg
- `core.ff` `>=`: unfolds notProg
- `core.ff` `sort2`: unfolds overProg
- `core.ff` `between?`: unfolds slipProg, dupdProg, buryProg, andProg, swapdProg, truthy_x3fProg, nz_x3fProg, notProg, zero_x3fProg
- `core.ff` `bxor`: unfolds overProg, rotProg, swapdProg
- `core.ff` `and`: unfolds truthy_x3fProg, notProg; applies _x21_x3d_effect
- `core.ff` `or`: unfolds truthy_x3fProg, notProg; applies _x21_x3d_effect
- `core.ff` `nand`: unfolds zero_x3fProg
- `core.ff` `nor`: unfolds zero_x3fProg
- `core.ff` `or_else`: unfolds slipProg, branchProg, chooseProg
- `core.ff` `and_also`: unfolds slipProg, branchProg, chooseProg
- `core.ff` `empty?`: unfolds zero_x3fProg
- `core.ff` `seq`: unfolds loopProg
- `core.ff` `range`: unfolds loopProg, timesProg
- `core.ff` `count`: unfolds loopProg, timesProg
- `num.ffp` `!`: unfolds branchProg, chooseProg; applies true_effect
- `num.ffp` `nck`: unfolds overProg, dipProg, slipProg
- `ack.ffp` `__F_0`: applies _x2b_x2b_effect
- `pred.ffp` `divisor?`: unfolds zero_x3fProg
- `pred.ffp` `odd?`: unfolds zero_x3fProg, notProg; applies _x21_x3d_effect
- `arith.ffp` `sgn`: unfolds negitive_x3fProg
- `arith.ffp` `min`: unfolds overProg
- `arith.ffp` `max`: unfolds overProg, nipProg
- `arith.ffp` `clamp`: unfolds maxProg, overProg, nipProg, sort2Prog
- `arith.ffp` `divrem`: unfolds overProg, rotProg, swapdProg
- `precision.ffp` `n->S2`: unfolds n_x2d_x3eSProg
- `precision.ffp` `p/q*S`: unfolds rotProg, swapdProg
- `atan-shared.ffp` `atan_shared_over3`: unfolds slipProg, swapdProg
- `atan-shared.ffp` `atan_shared_sqr_keep2`: unfolds sqrProg, overProg
- `atan-shared.ffp` `atan_shared_newq_stack`: unfolds dipProg, slipProg
- `atan-shared.ffp` `atan_shared_odd_from_precision`: unfolds n_x2d_x3eKProg, swapdProg
- `atan-shared.ffp` `atan_shared_seed_taylor_state`: unfolds dipProg, rotProg, buryProg, slipProg
- `atan-shared.ffp` `atan_shared_mul2_pairs`: unfolds dipProg, slipProg
- `atan-shared.ffp` `atan_shared_scale_tail_result`: unfolds dipProg
- `atan-shared.ffp` `atan_shared_num_zero`: applies false_effect
- `atan-shared.ffp` `atan_shared_abs_pair`: unfolds absProg, negitive_x3fProg
- `atan-shared.ffp` `atan_shared_sign_pair_product`: unfolds overProg, positive_x3fProg, negitive_x3fProg
- `atan-core.ffp` `_atan__needs_pi4`: unfolds overProg, sqrProg, buryProg, swapdProg
- `atan.ffp` `__diff_sum`: unfolds overProg, buryProg, swapdProg
- `cbrt.ffp` `__closer`: unfolds overProg
- `cbrt.ffp` `__loop`: unfolds overProg, dup2Prog; applies sort2_effect
- `cbrt.ffp` `icbrt`: unfolds positive_x3fProg, negitive_x3fProg, overProg
- `gcd.ffp` `lcm`: unfolds overProg
- `exp.ffp` `__log2`: unfolds branchProg, chooseProg; applies false_effect
- `exp.ffp` `iexp`: unfolds n_x2d_x3eSProg
- `exp.ffp` `__horner`: unfolds branchProg, chooseProg
- `exp.ffp` `__square_loop2`: unfolds branchProg, chooseProg
- `exp.ffp` `__exp_sq`: unfolds rotProg, drop2Prog, swapdProg
- `exp.ffp` `nexp`: unfolds absProg, branchProg, rotProg, digProg, drop2Prog, p_x2fq_x2aSProg, swapdProg, negitive_x3fProg, n_x2d_x3eSProg
- `exp.ffp` `__cosh_pair`: unfolds dup2Prog, absProg, branchProg, rotProg, digProg, overProg, negitive_x3fProg, swapdProg
- `exp.ffp` `ncosh`: unfolds rotProg, p_x2fq_x2aSProg, swapdProg, n_x2d_x3eSProg; model refs nexpM, nexpK
- `exp.ffp` `nsinh`: unfolds rotProg, p_x2fq_x2aSProg, swapdProg, n_x2d_x3eSProg; model refs nexpM, nexpK
- `log.ffp` `ilb`: unfolds branchProg, chooseProg; applies false_effect
- `log.ffp` `ilog`: unfolds branchProg, notProg; applies false_effect
- `primes.ffp` `__simple-composite?`: unfolds divisor_x3fProg, zero_x3fProg, truthy_x3fProg
- `print.ffp` `__needs-zero`: unfolds rotProg, digProg, n_x2d_x3eSProg, andProg, swapdProg, truthy_x3fProg, nz_x3fProg, notProg, zero_x3fProg
- `sqrt.ffp` `__pick`: unfolds digProg, notProg
- `sqrt.ffp` `isqrtrem`: unfolds tuckProg, overProg
- `sqrt.ffp` `nsqrt`: unfolds n_x2d_x3eS2Prog, n_x2d_x3eSProg

## Static findings in proof macros

- `exp.ffp` macro `nexp_proof`: unfold nexpM
- `exp.ffp` macro `nexp_proof`: unfold nexpM
- `exp.ffp` macro `nexp_proof`: unfold nexpK
- `exp.ffp` macro `cosh_pair_proof`: unfold nexpM
- `exp.ffp` macro `cosh_pair_proof`: unfold nexpM
- `exp.ffp` macro `cosh_pair_proof`: unfold nexpK

## Simp lemmas consumed (default-ruleset sizing)

- `eq_self`: 52
- `and_self`: 51
- `List.cons.injEq`: 25
- `not_false_eq_true`: 25
- `and_true`: 24
- `mul_one`: 7
- `one_mul`: 7
- `List.append_assoc`: 6
- `not_true_eq_false`: 5
- `Nat.cast_one`: 5
- `mul_neg`: 5
- `int_pow_two`: 5
- `ite_not`: 4
- `neg_mul`: 4
- `true_and`: 4
- `floor_log2_step`: 4
- `pow_pos`: 4
- `pow_zero`: 4
- `Nat.cast_zero`: 4
- `MulZeroClass.mul_zero`: 3
- `Nat.cast_add`: 3
- `Nat.zero_le`: 3
- `mul_ite`: 2
- `false_or`: 2
- `SpecHist2_succ_range`: 2
- `Int.ofNat_toNat`: 2
- `sup_of_le_left`: 2
- `intRange_succ_of_le`: 2
- `shr_toNat`: 2
- `shr_nonneg`: 2
- `floor_log2_base`: 2
- `pow_one`: 2
- `Int.pred_toNat`: 2
- `CharP.cast_eq_zero`: 2
- `Nat.cast_mul`: 2
- `abs_nonneg`: 2
- `Nat.cast_pos'`: 2
- `List.append_nil`: 2
- `and_false`: 2
- `SpecHist2_push`: 1
