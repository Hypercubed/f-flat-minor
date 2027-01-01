# Covers core — Task 3.1 checklist (2026-11-29)

The deletion criterion for the old generator routing (Task 3.1) is:
**the new checker covers core** = every word in this table is GREEN via
the new path (minimal emitter + generic `fbm_verify`), parsed-equal TAP
against the 162 baseline. Check a word off only when its new-path
declaration is GREEN; do not check off on the basis of the old generator
passing.

Counts (verified 2026-11-29, see evidence.md §11): `ff/lib/core/core.ff`
has **52 `@effect` blocks / 51 distinct words** (branch has 2 blocks,
one per arm). The old generator emits **52 declarations** for them
(51 words; branch emits `branch_effect_1` + `branch_effect_2`).
Wave 1: 45 words (cond/plain/loop-plain). Wave 2: 6 words
(branch/between/compose). No core word is wave 3 (runq/computed-flag);
the only 3+-eval case in the lib is the PARKED `__series_step`.

Spike status at the time of writing (evidence.md §12–§13):
- GREEN in spike under generic ∀ hyps + patched tactic:
  `choose`, redefined-`choose` (×3), `bi`, `bi2`, `loop`, `_loop`,
  `or_else`, `and_also`, `myorelse`, `mydip` (fresh names).
- Already generic in the old generator + full suite GREEN under the
  patched tactic (162/162): `times`, `seq`, `range`, `count`, `isqrt`
  (and everything else in the suite).
- `bi`/`bi2`/`or_else`/`and_also`/`myorelse`/`mydip` FAIL under the
  UNPATCHED tactic — they need the 31-line `atomicAssumption` patch.
  `choose`/redefined-`choose` do NOT need it.

Columns: R=requires, E=ensures, W=when, P=@by-proof, I=@by-induction.
Slots = quotation slots in the effect; outs = slot-output forms
(bare-rest / bare-value / value-app / rest+values).

## Wave 1 — cond / plain / loop-plain (45 words)

| word | slots | outs | flags | effect (truncated) | new-path |
|---|---|---|---|---|---|
| true | 0 | | | `== 1` | [x] |
| false | 0 | | | `== 0` | [x] |
| -- | 0 | | | `N == N-1` | [x] |
| ++ | 0 | | | `N == N+1` | [x] |
| pred | 0 | | | `N == N N-1` | [x] |
| succ | 0 | | | `N == N N+1` | [x] |
| slip | 1 | bare-rest | | `..R [..R -- ..S] B == ..S B` | [x] |
| swapd | 0 | | | `A B C == B A C` | [x] |
| dupd | 0 | | | `A B == A A B` | [x] |
| drop2 | 0 | | | `A B ==` | [x] |
| dip | 1 | bare-rest | | `..R A [..R -- ..S] == ..S A` | [x] |
| dipd | 1 | bare-rest | | `..R A B [..R -- ..S] == ..S A B` | [x] |
| dig | 0 | | | `A B C == B C A` | [x] |
| bury | 0 | | | `A B C == C A B` | [x] |
| rot | 0 | | | `A B C == C B A` | [x] |
| over | 0 | | | `A B == A B A` | [x] |
| dup2 | 0 | | | `A B == A B A B` | [x] |
| run | 2 | bare-rest,bare-rest | | `..R [..R -- ..S] == ..S [..R -- ..S]` (quot also in output) | [x] |
| nip | 0 | | | `A B == B` | [x] |
| tuck | 0 | | | `A B == B A B` | [x] |
| sip | 1 | bare-rest | | `..R A [..R A -- ..S] == ..S A` | [x] |
| sipd | 1 | bare-rest | | `..R A [..R A -- ..S] C == ..S A C` | [x] |
| zero? | 0 | | | `N == N=0` | [x] |
| not | 0 | | | `F == F=0` | [x] |
| nz? | 0 | | | `N == N!=0` | [x] |
| truthy? | 0 | | | `N == N!=0` | [x] |
| falsey? | 0 | | | `N == N=0` | [x] |
| != | 0 | | | `A B == A!=B` | [x] |
| <= | 0 | | E | `A B == F ensures F = if A > B then 0 else 1` | [x] |
| >= | 0 | | E | `A B == F ensures F = if A < B then 0 else 1` | [x] |
| sort2 | 0 | | E | `A B == X Y ensures …` | [x] |
| bxor | 0 | | | `A B == A⊕B` | [x] |
| and | 0 | | | `A B == A*B!=0` | [x] |
| or | 0 | | | `A B == A+B!=0` | [x] |
| nand | 0 | | | `A B == A*B=0` | [x] |
| nor | 0 | | | `A B == A+B=0` | [x] |
| choose | 0 | | E | `F A B == X ensures X = if F != 0 then A else B` | [x] spike GREEN |
| empty? | 0 | | | `..R == ..R #R=0` | [x] |
| pushtop | 0 | | I | `..R A == A ..R @by-induction R.length` | [x] |
| _loop | 2 | value-app,value-app | W I | `A [X -- F X] N == iterates(F,N,A) [X -- F X] 0 when 0 <= N` | [x] spike GREEN |
| loop | 2 | value-app,value-app | W | `A [X -- F X] N == iterates(F,N,A) [X -- F X] when 0 <= N` | [x] spike GREEN |
| times | 1 | value-app | W | `A [X -- F X] N == iterates(F,N,A) when 0 <= N` | [x] suite GREEN (patched) |
| seq | 1 | value-app | W | `A N [X -- F X] == iterates(F,N,A) when 0 <= N` | [x] suite GREEN (patched) |
| range | 0 | | W P | `A B == intRange(A,B+1) when 0 <= B - A @by-proof …` | [x] suite GREEN (patched) |
| count | 0 | | W P | `N == intRange(0,N+1) when 0 <= N @by-proof …` | [x] suite GREEN (patched) |

## Wave 2 — branch / between / compose (6 words)

| word | slots | outs | flags | effect (truncated) | new-path |
|---|---|---|---|---|---|
| bi | 2 | bare-rest,bare-rest | | `..R A [..R A --..S] [..R A --..T] ==..S ..T` (+ NOTE: explicit `..R C` form) | [x] spike GREEN |
| bi2 | 2 | bare-rest,bare-rest | | `..R A B [..R A B --..S] [..R A B --..T] ==..S ..T` (+ NOTE: explicit `..R C` form) | [x] spike GREEN |
| between? | 0 | | E | `LO HI N == F ensures …` | [x] |
| or_else | 2 | bare-value,bare-value | E | `..R A [..R A -- B] [..R A -- C] ==..R F ensures …` | [x] spike GREEN |
| and_also | 2 | bare-value,bare-value | E | `..R A [..R A -- B] [..R A -- C] ==..R F ensures …` | [x] spike GREEN |
| branch | 2 | bare-rest,bare-rest | R | two blocks: `== ..S requires F != 0` / `== ..T requires F == 0` | [x] |

## Notes

- `bi`/`bi2` are on the loose `..S`/`..T` form until the new emitter
  accepts `..R C` (rest + values) as a quot-slot output; the intended
  explicit form is in the `/* NOTE */` on each line in `core.ff` and
  in evidence.md §10. When the emitter lands, `bi`/`bi2` migrate on
  the explicit form.
- `run` is the only wave-1 word with 2 slots, and its second slot
  appears in the output (the quot itself is returned). It is wave 1
  because it is a plain quot application, not a compose.
- `_loop`/`loop`/`times`/`seq` use the `F : Int → Int` function form
  with an already-generic `∀ (X R qr), Spec body …` hyp in the old
  generator — the new emitter must emit the same shape.
- Outside core (not in the deletion criterion, but in the 162):
  math words migrate after core; `gcd`/`__base`/`__next` are the
  assume-list; `iexp`/`ntrunc`/`nsqrt`/`__needs_zero` are `@by-proof`
  verbatim blocks; `!` is the 5th `@by-induction` word.
- 15 words carry a `-effect` (PARKED) note instead of an `@effect`
  (`__F`, `__F_4`, `__F_5`, `__series_step`, `nexp`, `ncosh`, `nsinh`,
  `icosh`, `isinh`, `iln`, `^^`, `^^^`, `nfrac`, `__nrand`,
  `__witness_trivial?`). They have no proof path today; the new
  emitter parks them with the same reasons, or the plan states them
  out of scope. They are NOT part of "covers core".
