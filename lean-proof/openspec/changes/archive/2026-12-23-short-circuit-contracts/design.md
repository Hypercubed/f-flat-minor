# Design: short-circuit-contracts

Probe findings, 2026-12-22. Probe file: `lean-proof/probes/short-circuit-probe.lean` (compiles; gate does not run it). Base: `lean` at `26dc371` (PR #94 primes fix not yet merged; branched off current `lean`, undisturbed).

## Current state

`or_else`/`and_also` (`ff/lib/core/core.ff:75-76`) carry single effects:

```
or_else:  A [A -- B] [A -- C] == F requires (B = 0 ∨ B = 1) ∧ (C = 0 ∨ C = 1)
          ensures F = if B != 0 then 1 else C
and_also: A [A -- B] [A -- C] == F requires (B = 0 ∨ B = 1) ∧ (C = 0 ∨ C = 1)
          ensures F = if B != 0 then C else 0
```

Value-form slots translate via `Effect._generic_body_hyp` (`lean-proof/emitter.py`) to unconditional hypotheses `hbodyB/hbodyC : ∀ (R0 qq0 : Stack), Spec body (st = A :: R0 ∧ ...) (s' = flag :: R0 ∧ ...)`. Conditionality is inexpressible today for two independent reasons: the slot syntax has no way to make one slot's hypothesis depend on another slot's output, and `requires`/`ensures` speak only about flag values, not about whether a body runs. A body that crashes on the input has no `Spec`, so it cannot supply `hbodyC` even when the definition never evaluates it; conversely a rewrite evaluating both bodies satisfies the statement whenever both bodies do behave. The contract neither admits the legitimate crashing-second-quotation caller nor excludes the evaluate-both rewrite.

Callers: two `or_else` sites in `ff/lib/math/primes.ffp` (`__witness_loop2`, `maybe_prime?`), both `@by-axiom`, neither able to use the effect theorem (Miller-Rabin axioms give no flag range); `and_also` has no library callers. No proven caller exists, so contract-shape migration is cheapest now.

Sealing: `core.ff` audit debt 4, exactly `or_else`/`and_also` at 2 each — the free-flag `branch` case-split (sealed-definitions resisting class 3). The quotation (`dip`/`sip`) part already composes since the bound-rest translation (PR #90).

## Candidates

### 1. Conditional body hypothesis (single theorem) — true statement, prover cannot finish

`hbodyC : B = 0 → ∀ (R0 qq0 : Stack), Spec C_body ...` for `or_else` (resp. `B ≠ 0 → ...` for `and_also`), `requires` only on the first flag. Logically the cleanest: one theorem, `if`-post preserved, second contract exactly conditional. Measured: ambient `fbm_verify` progresses through the whole definition and strands one goal — `Spec C_body (st = A :: rest ∧ ...) (s' = (if B = 0 then C else 1) :: rest ∧ ...)` with `hsplit : B = 0` in context. The prover does not instantiate a conditional hypothesis even when its antecedent is in context, and does not simplify the `if` post under the split. Closing this needs prover work (conditional-hypothesis instantiation in the body-commit path) plus emitter syntax for conditional slots. Not recommended as the vehicle; recorded because it is the form a future general mechanism would take.

### 2. Split decided-arm effects — works today, seals

Existing multi-`@effect` machinery, as `branch` already uses:

```
or_else:  A [A -- B] Q == 1 requires B != 0
or_else:  A [A -- B] [A -- C] == C requires B == 0
and_also: A [A -- B] Q == 0 requires B == 0
and_also: A [A -- B] [A -- C] == C requires B != 0
```

The decided arm's second quotation is an untyped stack value `Q`: the emitter generates no `hlookup`/`hbody` for it, so the arm imposes no contract on the unevaluated body — crashing, diverging, and IO bodies are all admissible, which is exactly the short-circuit guarantee. Probe results (hand-written statements identical to emitter output shape, pilot vocabulary from the quotation probe):

- All four arms prove **sealed** with allowance `[ownProg, dip_bound_effect, matching branch arm]`. The flag is decided by `requires`, so `branchOk` admits the arm; the free-flag blocker dissolves rather than being solved.
- **Caller**: a word pushing a decided first quotation and a crashing second quotation (`[drop, push 1, push 0, div]`) then `or_else` composes sealed through arm 1 alone (`caller_effect` in probe).
- **Negative control** (concrete execution, `by decide`): with first body `[drop, push 1]` and crashing second body, `execQ` of `or_else` on `[5, 4, 7]` is `ok [1]`; `execQ` of the evaluate-both rewrite (`biProg ++ orProg`, i.e. `bi` then `or`) on the same stack/defs is `err`. The rewrite therefore cannot prove the decided arm (`== 1` with no second-body contract), while under today's unconditional contract the two programs are indistinguishable — both are judged against an `hbodyC` the crashing body cannot supply.
- **Emitter check**: split-arm text in a scratch copy of `core.ff` proves ambiently through the real emitter for each word alone (`or_else` arms ok; `and_also` arms ok). Together, `or_else`'s split arms in the environment break `and_also`'s ambient proof (wrong-arm commit strands `lookup`/`Spec ?C_body` goals). Likewise sealed with **both** `branch_effect_1/2` in an arm's allowance fails: wrong branch arm committed, `B = 0` side goal against `hw : B ≠ 0`. Allowance inference would list both branch arms (declared-before), so implementation needs arm selection, below.

Cost: callers with an undecided flag case-split instead of applying one `if`-post theorem — the same ergonomics `branch` already imposes. No current caller pays it.

### 3. Trace/acts or fuel encodings — rejected

An acts-trace statement ("second quotation's actions occur only when undecided") only observes IO/randomness bodies; pure crashing or expensive bodies leave no trace, which is the primes failure mode. Fuel/step bounds capture extraneous work directly but are brittle to state and prove per combinator. Neither is needed once the decided arm simply has no second-body contract: non-evaluation is stated by absence of obligation, and execution semantics does the rest.

## Sealing interaction

Helps, decisively: split arms are the first form under which `or_else`/`and_also` seal at all. Expected core debt 4 → 0 and `core.ff` graduation to enforced, total debt 45 → 41, contingent on arm selection and the `choose`/`branch` reorder verifying ambiently. The conditional-hypothesis form would not have touched sealing (internal free-flag `branch` unchanged, plus a hypothesis shape the prover cannot instantiate).

## Implementation sketch and estimate

1. Prover arm selection: among sibling effect theorems for one definition, commit only an arm whose `requires` discharges from context (decided flag in `hw`), in both sealed allowance application and ambient auto-callee paths. This is the substantive work; it also generalizes to `branch` callers.
2. `core.ff`: split effects as above; move `choose`/`branch` above `or_else`/`and_also`; re-verify ambient verdicts file-wide (reorder was measured unsafe for the single-theorem form).
3. Pins: crashing-second-quotation caller proves via decided arm; evaluate-both rewrite refused for decided arm; ambient sibling-arm interaction regression.
4. Re-measure audit; core mode/baseline from measurement; docs.

Estimate: **4–8 active hours**, dominated by arm selection and ambient regression hunting. No emitter syntax change. Risk: arm selection interacting with induction-skeleton branch guards (PR #90) — pin coverage must include `!`-shaped induction.

## Implementation outcome (2026-12-23)

Implemented as sketched, no new syntax, no emitter change. `core.ff` carries the four split arms with `choose`/`branch` moved above `or_else`/`and_also` (definition text unchanged); ambient core verdicts unchanged file-wide (54 proven, +2 arm theorems).

Arm selection (`FbmVerify.dischargeSideGoals`, called from both commit paths in `tryAutoCallee` — strict and quotation-body `okBody` — for sibling-arm and cross-word same-shape candidates) needed three measured refinements beyond "discharge `requires`":

- The flag binder is a free metavariable at apply time (determined neither by goal pre nor post), so selection first grounds it from the body contract: name-guided assumption against the same-named context contract (`hbodyB`/`hbodyC` pictures differ only in output value, so unguided assumption grounds `B := C`), then `lookup` discharge assigning concrete bodies, then nested verify for concrete quotation bodies (skipped under `ih`, where `branchOk` already selected the arm), then re-discharge of the now-determined pure goals.
- The strict closers can simplify a wrong arm's contradictory `requires` to a stranded `False` goal and still succeed as tactics, committing it; every `False` goal left by an apply must now discharge or the attempt rolls back. Likewise discharge itself requires no subgoal to remain: `simp_all` transforming `B = 0` to `False` assigns the original metavariable and must not count as a discharge.
- Cross-word same-shape candidates are in scope, not only siblings: `or_else`'s arms match `and_also`'s program shape (differing only in literal bodies), which is the ambient interference the probe measured; their contradictory `lookup` goals now roll them back.

Pins (`lean-proof/pins/short-circuit-contracts.ff`, ambient and sealed): generic decided callers (`genw`/`genaw`), concrete crashing-second callers (`callw`/`callaw`), and the undecided benign caller (`undokw`) prove; the evaluate-both rewrite (`rewritew` = `biw` + `orw`) cannot prove the decided arm, its crashing-second caller (`badcallw`) fails where `callw` proves, and the undecided crashing caller (`undw`) refuses — those three are the only failures. `cdw` keeps the induction-skeleton branch guard.

Audit re-measured on the full gate: core debt 4 → 0, total debt 45 → 41, leaking 14/153 → 12/155, no file's debt rises. Core does **not** graduate to enforced: its sealed run still fails on `empty?`/`count` (exact-post and snapshot-segment reconciliation), verified pre-existing by running the sealed core check on the pre-split tree, where the same two words fail alongside both old `or_else`/`and_also` effects. Core therefore records `mode = "audit"`, `debt = 0` in `sealing.toml`, like `atan`/`num`; graduation waits on those two sealed proofs, which are outside this change. The four arms themselves prove sealed with both `branch_effect_1/2` in their inferred allowances.

Validation: `lake build Fbm` green (4162 jobs), pins OK, full gate Files=21 Tests=1655 PASS (+42 over 1613: the +2 split-arm theorems counted in every gate file importing core, core itself included — proven theorems 153 → 155), interp core suite passes via bun and `or_else`/`and_also` spot checks return 1/5/0/5 with crashing second quotations unevaluated. The primes interpreter suite still hangs/spams on the pre-existing `lean` regression that PR #94 fixes; #94 was open and undisturbed at implementation time, and this change touches no primes definition and no `or_else`/`and_also` body, so the full interp-in-gate run waits on #94 merging.
