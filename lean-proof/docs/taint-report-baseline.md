# Baseline `#print axioms` taint report — public words (private-effect-policy task 1)

Date 2026-12-26. Branch `pep-taint` @ b4fefe0 (OpenSpec change private-effect-policy), worktree /tmp/pep-taint.
Baseline run before any rule change (design D4): per public word, clean vs modulo-admissions, admission set named for each tainted word.

## Method

- Unit of verification: the gate's per-file `--prove-file` run (`shell/ff-prove.sh` pipeline: preprocess `--pp node` | `emitter.py --stdin --prove-file FILE` | `lake env lean --json`), one run per annotated ff/lib file; 20 files. Every run: generator rc 0, zero Lean errors, zero sorry warnings (check.py promotes sorry warnings to errors, so zero errors means none), 1578/1578 declarations closed by `#print axioms`.
- `#print axioms` appended per emitted declaration exactly as check.py does (one per declaration, deduped); info messages parsed the same way check.py parses `axioms_by_name`. 1578/1578 emitted declarations produced a closure result; nothing counted clean on a missing result.
- Clause counts are not used anywhere; every verdict below is an actual `#print axioms` result.
- Conditional-run artifacts: in a `--prove-file` run every imported word's effect is emitted as an axiom (`@by-axiom "imported from …"`, or the word's own clause for `@by-shape`). Such an axiom is resolved to the word's own-file run before counting taint: dependence on a proven-elsewhere word contributes nothing unless that word's own closure is admitted (transitively). Cross-file private imports (preprocessor `__<path>_<hash>__` mangled tokens, e.g. `__u2_newp` from atanh-core.ffp into atanh.ffp) resolve to the defining word's own-file declarations, segments included.
- Validation: whole-closure flat runs (no `--prove-file`, every word proven in-run) reproduce the resolved verdicts exactly — core-flat 58/58 declarations identical; seq-flat public-word admission sets 0 mismatches vs the per-file resolved report. math-flat whole-closure hits the default heartbeat timeout, so per-file runs (the gate's own unit of verification) are the baseline measure.
- Standard logic axioms `propext`, `Classical.choice`, `Quot.sound` appear in nearly every closure (Mathlib lemmas pulled by the proofs); they are excluded from admission sets and listed here once instead of per word.
- Scope: public (non-underscore) words with emitted effect declarations in ff/lib. Private words' own taint is out of scope (private proof is downstream-driven); only their admissions leaking into public words count.

## Baseline counts

- public words with emitted effect declarations across ff/lib: 141
- clean (closure empty modulo the standard logic axioms): 95
- admitted on own clause (`@by-axiom` / `@by-shape` / `@assume` on the word itself): 41 — exactly the 41 public admissions in lean-proof/admissions.json
- depending on another word's **private** admission: 3 — isqrt, isqrtrem, nsqrt, all via `__next` (`@assume`, ADM-064)
- depending on another word's **public** admission: 2 — emptyq?, length, via `last` (`@by-shape`, ADM-081)
- unsound (sorryAx / native_decide anywhere in a closure): 0

## Per-word table

| word | file | verdict | admission set (`#print axioms` declaration names; ff word in parentheses) |
|---|---|---|---|
| != | ff/lib/core/core.ff | clean | — |
| ++ | ff/lib/core/core.ff | clean | — |
| -- | ff/lib/core/core.ff | clean | — |
| <= | ff/lib/core/core.ff | clean | — |
| >= | ff/lib/core/core.ff | clean | — |
| and | ff/lib/core/core.ff | clean | — |
| and_also | ff/lib/core/core.ff | clean | — |
| between? | ff/lib/core/core.ff | clean | — |
| bi | ff/lib/core/core.ff | clean | — |
| bi2 | ff/lib/core/core.ff | clean | — |
| branch | ff/lib/core/core.ff | clean | — |
| bury | ff/lib/core/core.ff | clean | — |
| bxor | ff/lib/core/core.ff | clean | — |
| choose | ff/lib/core/core.ff | clean | — |
| count | ff/lib/core/core.ff | clean | — |
| dig | ff/lib/core/core.ff | clean | — |
| dip | ff/lib/core/core.ff | clean | — |
| dipd | ff/lib/core/core.ff | clean | — |
| drop2 | ff/lib/core/core.ff | clean | — |
| dup2 | ff/lib/core/core.ff | clean | — |
| dupd | ff/lib/core/core.ff | clean | — |
| empty? | ff/lib/core/core.ff | clean | — |
| false | ff/lib/core/core.ff | clean | — |
| falsey? | ff/lib/core/core.ff | clean | — |
| loop | ff/lib/core/core.ff | clean | — |
| nand | ff/lib/core/core.ff | clean | — |
| nip | ff/lib/core/core.ff | clean | — |
| nor | ff/lib/core/core.ff | clean | — |
| not | ff/lib/core/core.ff | clean | — |
| nz? | ff/lib/core/core.ff | clean | — |
| or | ff/lib/core/core.ff | clean | — |
| or_else | ff/lib/core/core.ff | clean | — |
| over | ff/lib/core/core.ff | clean | — |
| pred | ff/lib/core/core.ff | clean | — |
| pushtop | ff/lib/core/core.ff | clean | — |
| range | ff/lib/core/core.ff | clean | — |
| rot | ff/lib/core/core.ff | clean | — |
| run | ff/lib/core/core.ff | clean | — |
| seq | ff/lib/core/core.ff | clean | — |
| sip | ff/lib/core/core.ff | clean | — |
| sipd | ff/lib/core/core.ff | clean | — |
| slip | ff/lib/core/core.ff | clean | — |
| sort2 | ff/lib/core/core.ff | clean | — |
| succ | ff/lib/core/core.ff | clean | — |
| swapd | ff/lib/core/core.ff | clean | — |
| times | ff/lib/core/core.ff | clean | — |
| true | ff/lib/core/core.ff | clean | — |
| truthy? | ff/lib/core/core.ff | clean | — |
| tuck | ff/lib/core/core.ff | clean | — |
| zero? | ff/lib/core/core.ff | clean | — |
| ack | ff/lib/math/ack.ffp | own-admission [by-axiom] | `ack_effect` (ack) |
| abs | ff/lib/math/arith.ffp | clean | — |
| clamp | ff/lib/math/arith.ffp | clean | — |
| divrem | ff/lib/math/arith.ffp | clean | — |
| max | ff/lib/math/arith.ffp | clean | — |
| min | ff/lib/math/arith.ffp | clean | — |
| sgn | ff/lib/math/arith.ffp | clean | — |
| sqr | ff/lib/math/arith.ffp | clean | — |
| atan_shared_abs_pair | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_mul2_pairs | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_newq_stack | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_num_zero | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_odd_from_precision | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_odd_next | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_odd_prev | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_over3 | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_scale_tail_result | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_seed_taylor_state | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_sign_pair_product | ff/lib/math/atan-shared.ffp | clean | — |
| atan_shared_sqr_keep2 | ff/lib/math/atan-shared.ffp | clean | — |
| atan-inv | ff/lib/math/atan.ffp | own-admission [by-axiom] | `atan_x2dinv_effect` (atan-inv) |
| iatan | ff/lib/math/atan.ffp | own-admission [by-axiom] | `iatan_effect` (iatan) |
| natan | ff/lib/math/atan.ffp | own-admission [by-axiom] | `natan_effect` (natan) |
| qatan | ff/lib/math/atan.ffp | own-admission [by-axiom] | `qatan_effect` (qatan) |
| atanh-inv | ff/lib/math/atanh.ffp | own-admission [by-axiom] | `atanh_x2dinv_effect` (atanh-inv) |
| qatanh | ff/lib/math/atanh.ffp | own-admission [by-axiom] | `qatanh_effect` (qatanh) |
| icbrt | ff/lib/math/cbrt.ffp | clean | — |
| icosh | ff/lib/math/exp.ffp | clean | — |
| iexp | ff/lib/math/exp.ffp | clean | — |
| isinh | ff/lib/math/exp.ffp | clean | — |
| ncosh | ff/lib/math/exp.ffp | clean | — |
| nexp | ff/lib/math/exp.ffp | clean | — |
| nsinh | ff/lib/math/exp.ffp | clean | — |
| gcd | ff/lib/math/gcd.ffp | clean | — |
| lcm | ff/lib/math/gcd.ffp | clean | — |
| ilb | ff/lib/math/log.ffp | clean | — |
| iln | ff/lib/math/log.ffp | own-admission [by-axiom] | `iln_effect` (iln) |
| ilog | ff/lib/math/log.ffp | clean | — |
| nln2 | ff/lib/math/log.ffp | own-admission [by-axiom] | `nln2_effect` (nln2) |
| ! | ff/lib/math/num.ffp | clean | — |
| ^^ | ff/lib/math/num.ffp | own-admission [by-shape] | `_x5e_x5e_effect` (^^) |
| ^^^ | ff/lib/math/num.ffp | own-admission [by-shape] | `_x5e_x5e_x5e_effect` (^^^) |
| nck | ff/lib/math/num.ffp | clean | — |
| half_pi | ff/lib/math/pi.ffp | own-admission [by-axiom] | `half__pi_effect` (half_pi) |
| npi | ff/lib/math/pi.ffp | own-admission [by-axiom] | `npi_effect` (npi) |
| tau | ff/lib/math/pi.ffp | own-admission [by-axiom] | `tau_effect` (tau) |
| n->K | ff/lib/math/precision.ffp | clean | — |
| n->S | ff/lib/math/precision.ffp | clean | — |
| n->S2 | ff/lib/math/precision.ffp | clean | — |
| nfrac | ff/lib/math/precision.ffp | clean | — |
| ntrunc | ff/lib/math/precision.ffp | clean | — |
| p/q*S | ff/lib/math/precision.ffp | clean | — |
| divisor? | ff/lib/math/pred.ffp | clean | — |
| even? | ff/lib/math/pred.ffp | clean | — |
| negitive? | ff/lib/math/pred.ffp | clean | — |
| odd? | ff/lib/math/pred.ffp | clean | — |
| positive? | ff/lib/math/pred.ffp | clean | — |
| maybe_prime? | ff/lib/math/primes.ffp | own-admission [by-axiom] | `maybe__prime_x3f_effect` (maybe_prime?) |
| next-prime | ff/lib/math/primes.ffp | own-admission [by-axiom] | `next_x2dprime_effect` (next-prime) |
| prime? | ff/lib/math/primes.ffp | own-admission [by-axiom] | `prime_x3f_effect` (prime?) |
| th-prime | ff/lib/math/primes.ffp | own-admission [by-axiom] | `th_x2dprime_effect` (th-prime) |
| nputn | ff/lib/math/print.ffp | own-admission [by-axiom] | `nputn_effect` (nputn) |
| qputn | ff/lib/math/print.ffp | own-admission [by-axiom] | `qputn_effect` (qputn) |
| isqrt | ff/lib/math/sqrt.ffp | private-admission | `_x5f__next_effect` (__next) |
| isqrtrem | ff/lib/math/sqrt.ffp | private-admission | `_x5f__next_effect` (__next) |
| nsqrt | ff/lib/math/sqrt.ffp | private-admission | `_x5f__next_effect` (__next) |
| compose | ff/lib/seq/seq.ffp | own-admission [by-shape] | `compose_effect` (compose) |
| emptyq? | ff/lib/seq/seq.ffp | public-admission | `last_effect` (last) |
| filter | ff/lib/seq/seq.ffp | own-admission [by-shape] | `filter_effect` (filter) |
| first | ff/lib/seq/seq.ffp | own-admission [by-shape] | `first_effect` (first) |
| foldl | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `foldl_effect` (foldl) |
| foldl! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `foldl_x21_effect` (foldl!) |
| foldr | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `foldr_effect` (foldr) |
| foldr! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `foldr_x21_effect` (foldr!) |
| in | ff/lib/seq/seq.ffp | own-admission [by-shape] | `in_effect` (in) |
| last | ff/lib/seq/seq.ffp | own-admission [by-shape] | `last_effect` (last) |
| last! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `last_x21_effect` (last!) |
| length | ff/lib/seq/seq.ffp | public-admission | `last_effect` (last) |
| map | ff/lib/seq/seq.ffp | own-admission [by-shape] | `map_effect` (map) |
| pair | ff/lib/seq/seq.ffp | own-admission [by-shape] | `pair_effect` (pair) |
| product | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `product_effect` (product) |
| product! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `product_x21_effect` (product!) |
| reduce! | ff/lib/seq/seq.ffp | clean | — |
| reduce_l! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `reduce__l_x21_effect` (reduce_l!) |
| reduce_r! | ff/lib/seq/seq.ffp | clean | — |
| reverse | ff/lib/seq/seq.ffp | own-admission [by-shape] | `reverse_effect` (reverse) |
| stack | ff/lib/seq/seq.ffp | own-admission [by-shape] | `stack_effect` (stack) |
| sum | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `sum_effect` (sum) |
| sum! | ff/lib/seq/seq.ffp | own-admission [by-axiom] | `sum_x21_effect` (sum!) |
| tail | ff/lib/seq/seq.ffp | own-admission [by-shape] | `tail_effect` (tail) |
| unit | ff/lib/seq/seq.ffp | own-admission [by-shape] | `unit_effect` (unit) |

## Tainted words — admission sets named

- **isqrt** (ff/lib/math/sqrt.ffp) — private-admission; admission set: `_x5f__next_effect` (__next) [ADM-064 assume]
- **isqrtrem** (ff/lib/math/sqrt.ffp) — private-admission; admission set: `_x5f__next_effect` (__next) [ADM-064 assume]
- **nsqrt** (ff/lib/math/sqrt.ffp) — private-admission; admission set: `_x5f__next_effect` (__next) [ADM-064 assume]
- **emptyq?** (ff/lib/seq/seq.ffp) — public-admission; admission set: `last_effect` (last) [ADM-081 by-shape]
- **length** (ff/lib/seq/seq.ffp) — public-admission; admission set: `last_effect` (last) [ADM-081 by-shape]

Own-clause admissions (41) are the ledger's public admissions; each word's admission set is its own declaration, e.g. `ack` -> `ack_effect` (`@by-axiom`, ADM-005), `^^` -> `_x5e_x5e_effect` (`@by-shape`, ADM-035). A rerun after the force-unfold rule and dispositions must show no public word resting on a private admission: the isqrt family clean or downgraded naming `__next`, and every other public word either clean, own-clause admitted, or relabeled by an explicit public downgrade.
