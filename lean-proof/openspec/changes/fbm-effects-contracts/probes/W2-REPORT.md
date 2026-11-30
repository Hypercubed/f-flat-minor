# W2 — tactic generality boundary (where does fbm_verify stop closing?)

Branch `lean` @ 5e2ef56. All probes: pristine `core.pristine.ff` + ONE added word
(zero framework edits), `ff-preprocess.sh --pp node` flatten, `check.py --stdin`.
Execution verification via `python3 python/execute.py` with needed defs inline
(`.` prints bottom-first, so `[2 1 2]` on input `1 2` reads A=1,B=2 → B A B).

## Headline result

**Both RED cases in scope are wrong-contract REDs — the tactic correctly refuses
false theorems. No execution-verified same-contract RED was found in this sweep
(~40 candidates). Probe B's premise (`tuck2 = over swap`, same contract as
`tuck = swap over`) is refuted by execution: `1 2 tuck` → `[2 1 2]` (B A B)
but `1 2 over swap` → `[1 1 2]` (A A B). Same for this worker's `bury2`:
`5 6 7 swap bury swap` → `[6 7 5]` (B C A = dig's contract), not the claimed
C A B. The stuck goals (`GOAL: A = B`, resp. `A=B, C=A, B=C`) are exactly the
false equations — symbolic execution ran to completion and the closers rightly
failed. There is no head-peel stall in either RED.**

## Verdict table

Execution evidence: prelude
`Q = slip: q< eval q> ; swapd: q< swap q> ; dupd: q< dup q> ; over: dupd swap ;
dig: swapd swap ; bury: swap swapd ; rot: bury swap ; tuck: swap over ;
nip: swap drop ;` then `<inputs> <test> .` (bottom-first print).

| # | candidate (added word) | exec-verified equal? evidence | flatten exit | check exit | TAP | stuck goal verbatim |
|---|---|---|---|---|---|---|
| B | `tuck2: over swap` claimed `A B == B A B` | **N — `1 2 tuck`→`[2 1 2]` vs `1 2 over swap`→`[1 1 2]` (true: A A B)** | 0 | 1 | not-ok 21/53 | `GOAL: A = B` (1 goal) |
| W2b | `mydig: swap swapd` claimed `A B C == B C A` (dig) | **N — `5 6 7 dig`→`[6 7 5]` (B C A) vs `5 6 7 swap swapd`→`[7 5 6]` (C A B = bury)**; re-emitted with TRUE contract `C A B` | 0 | 0 (true contract) | ok 21/53 | — (GREEN) |
| W2a | `sdsT: swap dupd swap` == `B A B` (tuck contract) | **Y — `1 2 swap dupd swap`→`[2 1 2]` = tuck** | 0 | 0 | ok 21/53 | — |
| W2a | `odoT: over drop over` == `A B A` (over contract) | **Y — `1 2 over drop over`→`[1 2 1]` = over** | 0 | 0 | ok 21/53 | — |
| W2a | `dsdT: dig swapd` == `C B A` (rot contract) | **Y — `1 2 3 dig swapd`→`[3 2 1]` = rot** | 0 | 0 | ok 21/53 | — |
| W2a | `swaprot: swap rot` == `B C A` (dig contract) | **Y — `5 6 7 swap rot`→`[6 7 5]` = dig** | 0 | 0 | ok 21/53 | — |
| W2a | `rotswap: rot swap` == `C A B` (bury contract) | **Y — `5 6 7 rot swap`→`[7 5 6]` = bury** | 0 | 0 | ok 21/53 | — |
| W2a | `sbs2: swap bury swap` == `B C A` (dig contract) | **Y — `1 2 3 swap bury swap`→`[2 3 1]` = dig** | 0 | 0 | ok 21/53 | — |
| W2a | `sdis: swap dig swap` == `C A B` (bury contract, 3-callee-token reorder) | **Y — `1 2 3 swap dig swap`→`[3 1 2]` = bury** | 0 | 0 | ok 21/53 | — |
| W2a | `bury swapd`/`swapd bury`/`dig dupd`/`swapd dupd`/`rot swapd`/`swapd rot`/`swapd dig` etc. (queue-op-first/last orders, true contracts) | **Y — e.g. `1 2 3 bury swapd`→`[1 3 2]` (A C B); `1 2 3 swapd rot`→`[3 1 2]` (C A B)** | 0 | 0 | ok 21/53 each | — |
| W2a | dup-family same-contract twins: `dupd swap`==over, `swap tuck`==over, `tuck swap`==`swap dupd` (B B A), `nip dup` (B B), `dup nip` (A B), `tt/tuck tuck`, `oo/over over`==dup2, `ddd/bbb`==identity, `rrr`==rot, `bd/db`==identity, `rr`==identity | **Y — each pairwise-verified, e.g. `1 2 dupd swap`→`[1 2 1]`=over; `1 2 tuck swap`→`[2 2 1]`=`1 2 swap dupd`** | 0 | 0 | ok 21/53 each | — |
| RED | `bury2: swap bury swap` claimed `A B C == C A B` | **N — `5 6 7 swap bury swap`→`[6 7 5]` (B C A); bury itself →`[7 5 6]`** | 0 | 1 | not-ok 21/53 | `GOAL: A = B`, `GOAL: C = A`, `GOAL: B = C` (3 goals) |

Full sweep: every other candidate GREEN (52/53 → 53/53 counting the new word;
only the two wrong-contract rows above are `not ok`). Flatten exit 0 for all.

## Emitted Prog defs (token order is really in the reasoned-about program)

- `def tuck2Prog : List Tok := overProg ++ [Tok.swap]` with
  `overProg := dupdProg ++ [Tok.swap]` (probe-B gen file, line 25).
- `def bury2Prog : List Tok := [Tok.swap] ++ buryProg ++ [Tok.swap]` with
  `buryProg := [Tok.swap] ++ swapdProg`,
  `swapdProg := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]` (gen lines 12/18/25).
- Theorems claim the FALSE post: `tuck2_effect … s' = B :: A :: B …` (actual
  A A B); `bury2_effect … s' = B :: A :: C …` i.e. claimed C A B shape with
  actual B C A content — hence unclosable equation goals.

## Head-peel analysis (Prover.lean IS readable — no guessing)

`stepOnce` (Prover.lean ~2880–2990) order per iteration: `atomicAssumption` →
explicit-dep `apply` → `tryAutoCallee` (same-shape `lemmaProg`/`isDefEq` match
+ strict backtracking) → `normTac` → `headTok` match (`Tok.swap`→`swapTac`,
`Tok.dup`→`dupTac`, `Tok.drop`→`dropTac`, `Tok.qpush/qpull`…, `Tok.call` gated
on `qvOk`) → pure closers (`rfl`, `omega`, `simp_all`, `ac_rfl`, `decide`).
In both REDs the stuck goals are **pure equations over Ints**, not `Spec`
goals — i.e. peeling/symbolic execution COMPLETED (all head tokens consumed,
callee lemmas applied) and only the false final equality remains, which no
closer can prove. Nothing stalls at a head-token match; the tactic is soundly
stuck on a falsehood.

## Judgment (paste-ready paragraph for a change spec)

W2 established that `fbm_verify` closes every execution-verified same-contract
shuffle reordering probed — cross-callee 2-shuffles (`swap dupd swap` ≡ tuck),
callee-extension 3-shuffles (`dig swapd` ≡ rot, `swap rot` ≡ dig,
`rot swap` ≡ bury, `swap bury swap` ≡ dig), 3-callee sandwiches
(`swap dig swap` ≡ bury), queue-op-first/last orders (`swapd rot` ≡ bury,
`rot swapd` ≡ dig, `bury swapd` ≡ A C B), and dup-family twins
(`dupd swap`/`swap tuck` ≡ over, `over over` ≡ dup2, `dig³`/`bury³`/`rot²` ≡
identity) — via head-token peeling plus same-shape callee auto-apply, and
correctly rejects the two RED probes, which execution shows to be
wrong-contract claims (`over swap` proves A A B, not B A B; `swap bury swap`
proves B C A, not C A B) whose stuck goals (`A = B`; `A=B, C=A, B=C`) are the
false equations themselves. The tactic's generality boundary therefore lies
strictly beyond mere token reordering of straight-line shuffle words — no
same-contract RED was found, so no tactic extension is motivated by this
class; a future probe seeking a genuine same-contract RED should look past
shuffle words (e.g. quotation-carrying or conditional compositions) rather
than longer shuffle chains.
