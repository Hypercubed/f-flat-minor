# W3 — effect-strengthen/weaken with body fixed (what breaks, exactly?)

Body fixed, effect text changed. Distinguishes "wrong contract caught" (prover working
as designed) from "true contract unprovable" (prover reach limit) from "generation
refused" (gate-park). Scratch copies only; repo untouched (`lean` @ 5e2ef56).
Pipeline: `shell/ff-preprocess.sh --pp node` (flatten) → `lean-proof/check.py --stdin` (TAP).

## Verdict table

| probe | exact effect diff (vs pristine) | flatten exit | check exit | TAP | Lean error verbatim on failure |
|---|---|---|---|---|---|
| W3a — STRENGTHEN (false), `nip: swap drop`, effect `A B == B` → `A B == C ensures C = A` (claims output equals the *dropped* element — FALSE in general) | `nip: A B == B` → `nip: A B == C ensures C = A` | 0 | 1 | 51 ok / 1 not-ok (of 52) | `not ok 19 - nip: A B == C ensures C = A` + `# nip_effect: fbm_verify: no progress, 1 goals:` + `#   GOAL: B = A` (defs, A B : Int, rest qq : Stack; `left… = B :: rest`, i.e. the real program leaves `B` on top while the contract demands `A`) |
| W3b — sugar→explicit (same truth), `zero?: 0 =`, effect `N == N=0` → `N == F ensures F = if N = 0 then 1 else 0` | `zero?: N == N=0` → `zero?: N == F ensures F = if N = 0 then 1 else 0` | 0 | 0 | 52 ok / 0 not-ok (of 52) | — (GREEN) |
| W3c — REQUIRES tighten, new `mychoose` (clone of `choose` body `rot [ swap ] ? drop`), effect `choose`'s + `requires F != 0` | added line `mychoose: rot [ swap ] ? drop ; .inline /* @effect mychoose: F A B == X requires F != 0 ensures X = if F != 0 then A else B */` | 0 | 1 | 52 ok / 1 not-ok (of 53) | `not ok 53 - mychoose: a runQ cond effect takes no when clause yet` — generator-side refusal, **no theorem emitted** (`generator: problems (no theorem emitted for these)`), so no Lean error exists |
| W3c-control — same `mychoose`, *without* the `requires` (effect text identical to `choose`) | added line `mychoose: … /* @effect mychoose: F A B == X ensures X = if F != 0 then A else B */` | 0 | 0 | 53 ok / 0 not-ok (of 53) | — (GREEN) |

## Emitted-program evidence (mutated tokens really reasoned about)

- W3a `generate.py` output: `def nipProg : List Tok := [Tok.swap] ++ [Tok.drop]` (body unchanged) with `/-- nip: @effect A B == C ensures C = A -/` + `theorem nip_effect … : Spec (nipProg) (fun st … => st = (B) :: (A) :: rest …) (fun s' … => s' = (A) :: rest …) := by fbm_verify [nipProg]` — the false postcondition (`s' = A :: rest`) is in the proved statement; tactic reduced it to exactly the false equation `B = A` and stopped. Python-path `Spec` theorem, not the `fbm_effect` macro path.
- W3b `generate.py` output: `def zero_Prog : List Tok := [Tok.push 0] ++ [Tok.eq]` (body unchanged) with `theorem zero__effect … : Spec (zero_Prog) … (fun s' … => s' = ((if (N = 0) then 1 else 0)) :: rest …) := by fbm_verify [zero_Prog]`. Pristine form emitted the macro path instead (`fbm_effect zero__effect zero_Prog : N == (if (N = 0) then 1 else 0)`). Same theorem modulo surface syntax; both GREEN.
- W3c-control: `def mychooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]` + `theorem mychoose_effect … (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : Spec (mychooseProg lit0) … := by fbm_verify [mychooseProg]` — GREEN via the runQ-cond Python path.
- W3c-tightened: generator stderr `mychoose: a runQ cond effect takes no when clause yet` from `generate.py:3183` in `_prepare_runq_cond` (single-`?` path; only the multi-`?` compositional path accepts a `when` clause, as an `hw` hypothesis).

## Incidental grammar findings (malformed first attempts, kept for the spec)

- `ensures B = A` reusing the *input* var `B` as the ensures-LHS is rejected at generation: `where cannot constrain 'B', which is an input; use when for a precondition on inputs` (this is what forced the well-formed W3a `== C ensures C = A` formulation).
- Clause order is canonical-only: `ensures … requires …` (reversed) dies in the effect parser with `trailing tokens in 'if F != 0 then A else B when F != 0'` — `requires` must precede `ensures`, matching all `ff/lib` usage (`ilb`, `ilog`, `!`, …). Neither is a prover failure; both are front-end grammar gates.

## Judgment (one paragraph for the change spec)

W3a is **caught-false**: the control behaves exactly as a sound verifier must — a well-formed but false contract (`C = A` for a word that keeps `B`) fails with the residual goal `B = A` stating precisely the falsehood, proving the tactic checks the *written* contract against the *actual* body rather than assuming the effect. W3b is **neither failure mode — full pass**: coercion-sugar (`N=0`) and explicit-ensures (`F = if N = 0 then 1 else 0`) elaborate to the same theorem and both prove, so effect authors may restate contracts explicitly without penalty (noting the elaborator routes the two spellings through different emission paths — macro vs `Spec`-theorem — which the spec should pin as equivalent). W3c is **gate-park, not a prover limit**: adding `requires` to a single-`?` runQ-cond word is refused by the generator (`_prepare_runq_cond`, L3183: "takes no when clause yet") before Lean ever runs, while the identical word without `requires` proves GREEN — so the spec's done-means must treat "true contract with `requires` on a `?`-dispatch word" as *inexpressible today* (a generator-shape boundary in the same family as probe D's `..R` finding), distinct from both "caught-false" (W3a, verdict: working as designed) and "true-but-unprovable" (probe B's `A = B` tactic-generality wall, the genuine reach-limit case).
