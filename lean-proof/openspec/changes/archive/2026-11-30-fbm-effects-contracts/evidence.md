# Evidence — baseline, inventory, and (B) spike (2026-11-29)

Findings recorded during review of this change, before implementation.
Nothing in this file authorizes implementation; the change is still at
plan stage (implementation paused by the owner, 2026-11-29).

## 1. Baseline — Gate 0.1 verified on this VM

- Branch `lean` at `626af6a`, tree clean. `chomp` is not installed on the
  VM (it comes via `mise`, npm:chomp), so the `test:lean` task was
  replicated by hand: `lake build` → flatten prelude → `prove`.
- Lean 4.36.0 / Lake 5.0.0 (elan downloaded the toolchain on first run
  here, ~37s; it was not cached on the VM before).
- `lake build`: PASS, 17 jobs, 80s wall (Prover.lean alone 62s).
- Flatten: `./shell/ff-preprocess.sh --pp node ff/lib/prelude.ffp` →
  1,098 lines, 110 `@effect` lines, exit 0.
- `prove --exec "python3 check.py" ./build/prelude.flat.ff ../ff/__tests__/primitives.test.ffp`:
  **PASS — Files=2, Tests=162, 113 wallclock secs.**
- Gate 0.1 holds at `626af6a`: 162/162.

## 2. Why 162, not 141

- `@effect` lines in source: **141 total** = 110 in `ff/lib/` + 31 in
  `ff/__tests__/primitives.test.ffp`.
  **Corrected by the §11 inventory: 138 real blocks = 107 lib + 31
  primitives** — the 3 extra grep lines are prose mentions, not
  effects. The TAP arithmetic below ("162 from 141") should read
  "162 from 138".
- Generator "theorem(s) emitted": prelude 107, primitives 34 → 141 effects.
- TAP tests: prelude 128 declarations (62 `fbm_effect` + 66 `theorem`),
  primitives 34 → **162**. The extra 21 in the prelude come from effects
  that emit more than one theorem (e.g. `branch` emits `branch_effect_1`
  and `branch_effect_2`; `pred`/`succ` emit plain `theorem`s alongside
  `dec`/`inc` `fbm_effect`s). "162 theorems" is the TAP count, not the
  effect count.

## 3. Inventory — @effect per file (ff/lib)

| file | @effect |
|---|---|
| core/core.ff | 53 |
| math/atan-shared.ffp | 7 |
| math/arith.ffp | 7 |
| math/exp.ffp | 6 |
| math/log.ffp | 6 |
| math/sqrt.ffp | 6 |
| math/pred.ffp | 5 |
| math/precision.ffp | 5 |
| math/ack.ffp | 4 |
| math/gcd.ffp | 2 |
| math/num.ffp | 2 |
| math/primes.ffp | 2 |
| math/atan-core.ffp, atan.ffp, cbrt.ffp, pi.ffp, prn.ffp | 1 each |
| math/math.ffp, seq/seq.ffp, string/string.ffp, time/time.ffp | 0 (imports only) |
| **lib total** | **110** |

Core words (52 `@effect` blocks / 51 distinct words — corrected by
the §11 inventory; the earlier "53" counted the `core.ff` header
comment): true, false, pred, succ, slip, swapd,
dupd, drop2, dip, dipd, dig, bury, rot, over, dup2, run, nip, tuck, sip,
sipd, bi, bi2, zero?, not, nz?, truthy?, falsey?, sort2, between?, bxor,
and, or, nand, nor, or_else, and_also, choose, branch (2 theorems),
empty?, pushtop, _loop, loop, times, seq, range, count.

## 4. Inventory — effect syntax

Counts over the 141 `@effect` lines (single-line grep; multi-line
effects undercount — range/count carry multi-line `/* @effect …
@by-proof … */` comments):

- `requires`: 28
- `ensures`: 51 (corrected from 52 by §11)
- `when`: 6 (`_loop`, `loop`, `times`, `seq`, `range`, `count`)
- `where`: 0
- `@by-induction`: 5 words — pushtop (`R.length`), `_loop` (`N - 1`),
  ilb (`N >> 1`), ilog (`N / 10`), `!` (factorial, `N - 1`; missed in
  the first count — corrected by §11)
- `@assume` / `@by-axiom`: 3 words — gcd (remainder-decrease),
  `__base`, `__next` (mutual sqrt cluster, n/4 strong induction).
  These are the 3 `-- ASSUMED:` lines in generated Lean.
- `@by-proof`: 6 generated declarations — range, count, ntrunc, iexp,
  `__needs_zero` (prn), nsqrt (missed in the first count — corrected
  by §11; its block is inlined without the marker in generated Lean).

## 5. Inventory — generator size / routing (at 626af6a)

- `lean-proof/generate.py`: 9,193 lines
- `lean-proof/Fbm/Prover.lean`: 3,097 lines
- `lean-proof/Fbm/EffectMacro.lean`: 1,353 lines
- `lean-proof/Fbm/Interp.lean`: 275 lines
- `lean-proof/check.py`: 333 lines
- `self.name` occurrences in generate.py: 102
- `_fbm_effect_*` flag uses in generate.py: ~93 total (cond 13, cf 12,
  loop_plain 11, runq 9, compose 9, branch 8, between 7, tail 8, where 5,
  stackobs 4, plain 3, migratable 2, quot 2)

Caveat: running `generate.py` on a single lib file (not the flattened
prelude) reports many "unsupported token" problems (e.g. sqrt.ffp 0
emitted / 6 problems) because callees from other files are not in
scope. That is expected: the real pipeline always runs on the flattened
prelude, where it emits 107 effects / 0 problems. Do not use
single-file counts as the baseline.

## 6. (B) spike — eval-point rule proven feasible (2026-11-29)

Owner-directed spike, run after the plan was approved in direction
only. Spike files live in `/tmp` only (`/tmp/spike_b1.lean`,
`/tmp/spike_c1.lean`, `/tmp/spike_c2.lean`, `/tmp/spike_b2.lean`–
`/tmp/spike_b7.lean`, `/tmp/spike_proj/` with the patched
`Fbm/Prover.lean`). The repo was untouched throughout; nothing was
committed.

### Verdict

**(B) is feasible as sketched — proven end-to-end.** `bi2`, `or_else`,
and `and_also` all go GREEN with generic body hypotheses (no
Python-computed dispatch stacks, no macro-emitted dispatch terms)
once `fbm_verify` gains one small change. The full 162-theorem suite
still passes with that change (116s vs 113s baseline).

### The surprise: no prefix simulation is needed

The dispatch stack is **not** computed by simulating the program
prefix in Lean — it is **derived by Lean's unifier** from the goal's
pre at the eval point. Python's `_prepare_runq_compose` simulation
(generate.py:4271 — split at each eval, compute dispatch stack
including the v35 prefix, fuel arithmetic, emit `hbody` hypotheses
instantiated to that stack) is replaced by **unification**, not by a
Lean simulation. Candidate (B) as originally framed ("Lean-side
prefix simulation") is therefore the wrong description of the
mechanism; the mechanism is ∀-instantiation + unification (below).

### The mechanism (31 added lines, `FbmVerify.atomicAssumption` only)

Generic body hypothesis, emitted from the quot-slot contract in the
`@effect` (no simulation — e.g. bi2's slot `[..R A B --..S]` becomes):

```lean
(hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
  (fun st qu _ _ acts d => st = (B) :: (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
  (fun s' q' acts' d' => s' = (S1) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs))
```

Tactic change: in `atomicAssumption`, after the plain `isDefEq`
attempt fails, if the hypothesis is a ∀, instantiate its binders
with fresh metavariables (`forallMetaTelescope`) and retry `isDefEq`;
on success assign the hypothesis applied to the metavariables.
The full diff is `diff lean-proof/Fbm/Prover.lean
/tmp/spike_proj/Fbm/Prover.lean` — 31 added lines, nothing else.

### Two guards are load-bearing

- Only **data binders** (no `Prop` binders, checked with `isProp`).
- Only a **`Spec`/`SpecExact` body**.
- The unguarded version broke 4/162 — `_loop`, `!` (factorial), `ilb`,
  `ilog`, all `@by-induction` words — with `don't know how to
  synthesize placeholder`. Cause: it applied the induction hypothesis
  `ih`, whose ∀ binders include proof arguments (`0 ≤ N`,
  `N.toNat = k`); `isDefEq` matched the conclusion but left those
  proof metavariables dangling. `ih` must stay on its guarded
  `tryIHDep` path. Generic body contracts quantify only over
  frame/queue/value variables, so the guards do not exclude them.
- After the guards: 162/162.

### Evidence (all observed, nothing claimed without a run)

| Test | Result |
|---|---|
| B1 — bi2, generic hyps, **unpatched** tactic | FAIL — `fbm_verify: no progress, 6 goals` (2 hbody Spec goals + 4 deferred type goals). First stuck goal: `Spec B_body (… s = B :: A :: B :: A :: R ∧ q = QC :: qq …)` with `hbodyB : ∀ (R0 qq0 : Stack), Spec B_body …` in context. `atomicAssumption`'s `isDefEq` cannot use a ∀ hypothesis — that is the exact gap (B) closes. |
| B1 — bi2, generic hyps, **patched** tactic | GREEN — exit 0, `fbm_effect bi2_effect: done` (independently re-run by the reviewer, 2s) |
| C1 — or_else, generic hyps, patched | GREEN — exit 0, `fbm_effect or_else_effect: done` (9s) |
| C2 — and_also, generic hyps, patched | GREEN — exit 0, `fbm_effect and_also_effect: done` (12s) |
| Full suite, patched tactic | PASS — Files=2, Tests=162, 116 wallclock secs (baseline 113s — no meaningful slowdown) |
| B7 — isolated `apply hbodyB` with explicit binder types | GREEN — confirms the unifier derives `R0 := (B)::(A)::R`, `qq0 := (QC)::qq` from the goal's pre |

Re-run (patched build already built in `/tmp/spike_proj`):

```sh
cd /tmp/spike_proj && ~/.elan/bin/lake env lean /tmp/spike_b1.lean  # bi2, expect exit 0 + "fbm_effect bi2_effect: done"
cd /tmp/spike_proj && ~/.elan/bin/lake env lean /tmp/spike_c1.lean  # or_else, expect exit 0
cd /tmp/spike_proj && ~/.elan/bin/lake env lean /tmp/spike_c2.lean  # and_also, expect exit 0
```

### Caution from the spike (hand-written goals only)

`_`-binder lambdas in hand-written goals elaborate to non-defeq
terms: in isolated tests, `apply hbodyB` failed on a hand-written
goal whose pre/post lambdas used `_` for the In/Oracle binders, but
passed with explicit binder types. This is an elaboration artifact
of hand-written test goals, not a (B) blocker: the real pipeline is
unaffected — the macro-generated goals and the Python-emitted hyps
(which also use `_` binders) match, as shown by the baseline passing
and by B1/C1/C2 going GREEN with `_`-binder generic hyps exactly as
the emitter would write them.

### What (B) still needs (not done in the spike)

1. Port the 31-line `atomicAssumption` patch from
   `/tmp/spike_proj/Fbm/Prover.lean` into the real
   `lean-proof/Fbm/Prover.lean`, with a regression gate (full 162/162).
2. Emitter change (the ~200-line emitter's job): emit body hypotheses
   in the generic ∀ form above, mechanically translated from the
   quot-slot contracts in the `@effect`. No simulation, no dispatch
   computation, no per-word code. Proven for two-slot words; the
   emitter must confirm it for all families (esp. `where`/`when`/
   ERROR words).
3. Prototype gate, still unrun: `choose` (cond — already passes via
   macro path, needs re-check under generic hyps),
   **redefined-`choose`** (the key test — a redefinition via
   `branch`/helper/`eval` with no top-level `?` must verify with zero
   framework edits; the mechanism is proven for two-eval words but
   this specific word was not run), `bi2` (**done here**), `loop`
   (loop-plain with `@by-induction` — the `ih` guard interaction is
   addressed by the patch guards and the full suite passing, but loop
   itself under generic hyps was not run as a prototype word).
4. Macro: no macro change was needed in the spike — `fbm_effect`
   accepted ∀ `with`-items for bi2/or_else/and_also. Confirm for all
   families when the emitter lands.
5. Performance: the ∀-attempt runs on every failed assumption per
   step; full suite 116s vs 113s baseline is negligible, but
   re-measure at migration scale.
6. Deletion: once the new checker covers core, delete the old routing
   — `_prepare_runq_compose` (generate.py:4271), `_runq_emit_inputs`
   (:3040), and the instantiated-hbody emission paths — per Task 3.1.

**Ported (2026-11-30, branch `alongside-checker`):** the 31-line
patch applied cleanly to the real `Fbm/Prover.lean` (no conflicts,
no hand edits — `patch -p1` from `spikes/atomicAssumption-forall.patch`).
Full-suite gate re-run by hand (`lake build` 76s + `prove` 114s):
**162/162 PASS**, same as baseline. Task time: ~3.5 min wall-clock
from branch creation to verified gate (mostly the two compute runs;
~1 min of agent commands). Estimated ~1 hr — the spike had already
done the diagnosis, so the port was mechanical. This is the
calibration point for the §8 estimate: front-loaded spike work makes
the port cheap; the emitter is the unmeasured piece.

## 7. Design rules restated from review (2026-11-29)

These are the owner's words as reviewed into the plan; they are the
rules that kept the three earlier plans from repeating the same error:

- Goal: **effect contracts for F♭m in Lean, like TypeScript is for JS
  but stronger and verifiable.** An `@effect` is a contract written in
  the `.ff` file; Lean machine-checks that the definition satisfies
  it, using the definition plus the contracts of the words it calls —
  no other information.
- `@by-axiom` statements are OK — explicit, auditable assumptions that
  let work continue on other lib words and be revisited later. The big
  issue is the name-gated, per-word branches in `generate.py`.
- Do **not** just move code back to Python that was wanted in Lean.
  The goal is the generator/Lean pipeline is independent of the ff
  lib files. If that is not achievable, state it clearly, per family,
  with the blocker named.
- **Flags for primitives make sense. But not for lib defined words.**
  Primitives are fixed by `Interp.lean`; lib words are user code.
  Special-case primitives, never special-case lib words.
- **Start over for the routing layer, not from zero.** Keep
  Interp/Spec/`fbm_verify`-core/`@effect` syntax/`Prog` emission/
  `check.py`/162 theorems as regression evidence. Throw away the
  routing layer by building the minimal new checker alongside and
  migrating word by word — not by deleting boxes one at a time, which
  bottoms out at shape routing (proven by the withdrawn Phase 1:
  `_is_cond_shape` reads the program's quotation-token set, so a
  redefined `choose` without `?` fails the gate; name-independence is
  not implementation-independence).

## 8. Estimate (revised after challenge, 2026-11-29)

The first estimate (8–12 weeks elapsed for the full spec) was
overstated: the current implementation was built in a week or two,
not constantly, and the new effort is simpler (a ~200-line emitter,
not a 9,000-line generator; the checker core already exists).
Revised, for a dedicated agent working like the last one did:

- Prototype: 3–5 days active, about a week elapsed. The (B) spike
  above has since removed the biggest unknown in that range.
- Full spec to the deletion criterion: another 5–10 days active,
  2–3 weeks elapsed total.
- For Tessa working in sessions, add about a week for the
  start-stop pattern — 3–4 weeks elapsed, not 8–12.
- If (B) had failed, the work would have stopped at the prototype
  and reported the blocker instead. It did not fail.

**How the numbers are derived (added 2026-11-30, after the owner
challenged the elapsed figures):** the estimate is built bottom-up
from the work, not top-down from a calendar. Each piece is sized by
analogy to already-done work — the spikes are the calibration data
((B) spike ~22 min of session time; prototype-gate spike ~21 min;
baseline + inventory ~2 hrs; false-contract + ERROR spikes ~17 min).
Active hours are the estimate; elapsed time is active hours divided
by the real weekly hours spent on the task, and the earlier elapsed
figures smuggled in an unstated cadence assumption (roughly daily
sessions) that was never checked against the owner's calendar.

- Prototype: patch port + 162/162 gate ~1 hr (the patch exists;
  mechanical); emitter ~3–6 hrs (a single well-specified ~200-line
  program — the design is fixed by the plan and the spikes, the 4
  edge cases are enumerated, and each debug cycle is a ~2-min Lean
  run); gate words through the real checker ~2–4 hrs.
  **Total ~5–10 active hours.**
- Full spec: prototype + migration of 51 words, batched — most words
  should pass first try through the generic checker (they pass today
  through the old generator), so per-word agent time is mostly the
  failures plus batch verification and check-ins (~5–15 hrs) +
  docs/deletion ~2–4 hrs. **Total ~15–30 active hours.**
- The right unit is sessions, not days (corrected 2026-11-30 after
  the owner challenged the figures again): this whole research
  program took one evening of sessions — ~10 hours on the owner's
  clock, ~2–3 hours of actual work, the rest gaps and relay delays.
  The prototype is a few focused sessions; the full spec is a handful
  of evenings like that one. Calendar time is dominated by gaps, not
  by the work. Elapsed = active ÷ weekly hours on the task still
  holds as a conversion, but the active totals above are the estimate
  and they are much smaller than the first revision suggested — the
  first revision padded the emitter with "parser fight" buffer the
  evidence does not support (the grammar is inventoried, the edge
  cases enumerated, the gate proven). The first implementation step
  (port the patch, ~1 hr) is the calibration: once it is in, the
  per-word migration pace is measured, not guessed.

## 9. Prototype-gate spike, part 2 — all four words GREEN (2026-11-29)

Owner-directed spike, finishing the Task 1.3 prototype gate in `/tmp`
(then preserved — see the wipe note below). `bi2` was already GREEN
from the (B) spike (§6); this spike ran the other three.

### Verdict

**Prototype gate: GREEN in spike, all four words.** `choose`,
redefined-`choose` (×3), `bi2`, `loop` all prove with generic
hypotheses, zero framework edits, no Python dispatch terms. Full
162-theorem suite passes under the rebuilt patch (112s vs 113s
baseline).

| Word | Verdict | Notes |
|---|---|---|
| `choose` (D1, decl verbatim from prelude) | GREEN | Bare `fbm_verify`, patched tactic |
| `choose2` via `branch` (D2) | GREEN | Lit lookups only, no hbody hyps |
| `choose3` via helper (D3) | GREEN | `presel`/`sel`/`choose3` all GREEN |
| `choose4` arithmetic (D4) | GREEN | Bare `fbm_verify` reconciles `T*B + S*A` with the if-form ensures via split/omega, no `@by-proof` |
| `loop` + `_loop` (D5, decls verbatim) | GREEN | `@by-induction N - 1` skeleton as macro-emitted; `ih` guard interaction fine |
| `bi2` (B1, rebuilt) | GREEN | Generic ∀ hyps, patched tactic |
| D6 `#eval` cross-check | GREEN | Lean's own `execQ` on the hand-written Prog defs matches the interpreter exactly |
| Full suite, rebuilt `spike_proj` | PASS 162/162, 112s | vs 113s baseline |

### The verified redefined-choose definitions (exact .ff text)

```ff
choose2: rot [ nip ] [ drop ] branch ;
presel: rot ;
sel: [ nip ] [ drop ] branch ;
choose3: presel sel ;
choose4: rot dup truthy? swap drop dup 1 swap - rot * swap rot swap [ * ] dip + ;
```

Verification: flattened with `./shell/ff-preprocess.sh --pp node
choose-tap2.ffp`, run with `bun -- bun/bin/ff-run.ts --no-preprocess`.
TAP: `ok 1` (choose2 4/4), `ok 2` (choose3 6/6 incl. sel 2/2),
`ok 3` (choose4 8/8). Inputs in F-A-B order, e.g. `1 5 8 choose2 5 = OK`,
`0 5 8 choose2 8 = OK`. D6 (`#eval runQ` on the Prog defs, exit 0):
`choose2Prog [8,5,1] → [5]`, `[8,5,0] → [8]`; same for `choose3Prog`;
`choose4Prog [20,10,2] → [10]`, `[20,10,0] → [20]` — identical to
the interpreter.

Two reconstruction traps hit and fixed, worth knowing: (1) ff's
tokenizer needs whitespace around `;` and `]` — `rot;` and `[ nip]`
compile as the words `rot;` / `nip]` and no DEF/KET is emitted
(validator: "Unbalanced definition/brackets in main"); (2) the first
rebuilt checks had the argument order backwards (`choose` is F-A-B
bottom→top; only the F=0 checks passed by coincidence).

### Finding that changes the picture: redefined-choose does NOT need the (B) patch

Clean control (`ctrl_d2/d3/d4`, run against the *unpatched* repo
tactic): all exit 0, 0 errors. The redefined-choose words prove with
the existing `fbm_verify` cond/eval handling. The (B) patch is needed
only for `bi2`/`or_else`/`and_also` (variable quotation slots —
unpatched `bi2` fails with `fbm_verify: no progress, 6 goals`). So the
gate splits: choose/redefined-choose was never a Lean problem — the
blocker was `generate.py` refusing to emit them. Independently
verified by the reviewer on the flattened test file: `choose2` is
parked with "a runQ direct effect needs a when clause:
`requires F != 0` (run) or `requires F == 0` (discard)", and
`choose4` with "a runQ effect takes no where clause yet". The new
emitter just has to emit the declarations.

### Exit-code correction (methodology, keep this)

The first re-run checks were invalid: `lake env lean` was piped
through `grep` and the reported `exit=$?` measured `grep`, not `lake`
— and `fbm_effect X: done` is logged even when the file FAILS (seen
in the unpatched run: `bi2_effect: done` printed alongside the
`no progress` error, lake exit 1). All seven spike files were re-run
capturing lake's true exit code: all exit 0, 0 errors. The GREEN
verdicts above rest on those runs, not on the `done` lines. The
reviewer independently re-ran `spike_d2` (patched, lake exit 0,
0 errors) and `ctrl_d2` (unpatched, lake exit 0, 0 errors) with true
exit codes.

### Spike files and re-run commands

- Preserved in `~/workspace/fbm-spike-prototype-gate/` (`spike_b1/d1`–`d6`,
  `ctrl_d2/d3/d4`, `choose-tap2.ffp`, `atomicAssumption-forall.patch`,
  `README.md` with re-run instructions) and rebuilt in `/tmp/spike_proj/`.
- Patched: `cd /tmp/spike_proj && ~/.elan/bin/lake env lean /tmp/spike_d{1,2,3,4,5}.lean` — expect exit 0, no errors.
- Unpatched control: `cd lean-proof && ~/.elan/bin/lake env lean ~/workspace/fbm-spike-prototype-gate/ctrl_d{2,3,4}.lean` — expect exit 0.
- Full suite in spike_proj: `prove --exec "python3 check.py" ./build/prelude.flat.ff <primitives.test.ffp>` — `Files=2, Tests=162, PASS`.
- Interpreter: `./shell/ff-preprocess.sh --pp node choose-tap2.ffp` then `bun -- bun/bin/ff-run.ts --no-preprocess choose-tap2.flat.ff` — `ok 1, ok 2, ok 3`.

### `/tmp` wipe — lesson

Between the D3/D4 GREEN run and the D6 build, `/tmp` was wiped — all
spike files gone (`spike_b1`–`b7`, `c1`/`c2`, `spike_proj`,
`spike_d1`–`d5`, prelude files). The repo was untouched. Everything
was rebuilt deterministically from the repo + the spike report and
every result re-run from scratch; the rebuild reproduces all GREENs.
**Lesson: spike evidence must not live only in `/tmp`.** The rebuilt
files are now preserved in `~/workspace/fbm-spike-prototype-gate/`.

### What the full prototype implementation still needs (beyond these spikes)

- Port the 31-line `atomicAssumption` patch into real
  `Fbm/Prover.lean` (exact text in the saved `.patch`) — needed for
  `bi2` only.
- The ~200-line emitter: emit Prog + `fbm_effect` with generic ∀
  body hyps and lit lookups, no shape/name/flag routing. It must emit
  the currently-parked shapes (`choose2/3/4` forms: runq-without-
  `when`, runq-with-`where`) as plain declarations, and must accept
  `..R C` (rest + values) as a quot-slot output (§10). It must also
  emit `else ERROR` error cases as `SpecErr` (or via the `fbm_effect
  … error` macro form), never as a `Spec` with `(ERROR)` in the
  postcondition — the current generator's theorem-form ERROR emission
  does not parse (§17).

## 10. bi2 effect correction (2026-11-29, user-directed)

The `bi2` effect in `ff/lib/core/core.ff` was corrected from the
loose form `..R A B [..R A B --..S] [..R A B --..T] ==..S ..T`
to the explicit form:

```ff
/* @effect bi2: ..R A B [..R A B -- ..R C] [..R A B -- ..R D] == ..R C D */
```

The old form hid whether `..R` survives the quotation; the new form
says each quotation preserves `..R` and produces one value, and the
result side changes accordingly (`..R C D`, not `..S ..T`).

Verification against the spike: the (B) spike's `bi2_effect`
statement (spike_b1.lean L118) is already exactly this shape —
quot outputs `(S1) :: R0` / `(T1) :: R0`, result `.. R S1 T1` —
and it re-ran GREEN under the patched tactic (lake exit 0, 0 errors).
So the Lean side proves the corrected contract.

Consequence, found by running the old generator on the corrected
form: **current `generate.py` cannot parse it.** It parks `bi2`
with "the quotation slot ('ptr', '..R A B', '..R C') must have a
bare rest `..x` as its output side (a single value)". The shorthand
form `[A B -- C]` also fails: "a runQ compose input element
'[A B -- C]' is not a quotation slot `[..r -- ..s]`". Full suite
with the corrected effect is 161/162 — everything else passes, only
`bi2` is parked, at generation (test 128 `not ok`), not at proof.
**The new emitter must therefore accept `..R C` (rest + values) as
a quotation-slot output.** `bi` (`core.ff`) has the same loose
`..S`/`..T` pattern and was not changed.

**Resolution (2026-11-29, user-directed): reverted for now.** Both
`bi` and `bi2` are back on the loose `..S`/`..T` form, each carrying
a `/* NOTE: should be … once the emitter accepts ..R C as a quot
output; loose ..S/..T form until then */` comment stating the
intended explicit form. The note comment is stripped by
`generate.py`'s `extract_effects` (only `@effect` bodies are kept),
so it cannot affect generation. Suite back to 162/162 after the
revert (verified by full `prove` run, 159s).

## 11. @effect grammar inventory — corrected counts (2026-11-29)

Owner-directed research, run after the prototype gate. Script:
`~/workspace/fbm-spike-prototype-gate/inventory_effects.py` (multi-line
aware; word taken from the effect body itself; slots counted only from
the contract part, before any `@by-` escape hatch, since `@by-proof`
Lean code contains `[...]` lists that are not quot slots).

**Corrections to §2–§4 above (the single-line grep counts were wrong):**
- Real `@effect` blocks: **138 total = 107 in `ff/lib/` + 31 in
  `primitives.test.ffp`** (not 141). The 3 extra grep lines are prose
  mentions, not effects: the `core.ff` header comment ("their effects
  need @rec-effect + @induction"), and the PARKED `-effect` notes for
  `nexp` and `iln` ("has no @effect").
- Per-file: `core.ff` **52** blocks (not 53 — the 53rd grep line was the
  header comment); `exp.ffp` **5** (not 6 — `nexp` is `-effect` PARKED);
  `log.ffp` **5** (not 6 — `iln` is `-effect` PARKED). Lib total 107.
- `ensures`: **51** (not 52). `@by-proof`: **6** effects (not 5 —
  `nsqrt` was missed; its block is inlined without the marker in the
  generated file, so grepping the generated file for "@by-proof" finds
  only 5). `@by-induction`: **5** words (not 4 — `!` factorial was
  missed: pushtop, `_loop`, ilb, ilog, `!`).
- The "162 vs 141" arithmetic in §2 is therefore "162 TAP tests from
  **138** effects" (107 lib effects → 128 prelude decls, 31 primitive
  effects → 34 decls). The extra-21 explanation still holds.

**Grammar shape (138 effects):**
- multiline: 7 (range, count, iexp, nck-`!`, ntrunc, `__needs_zero`,
  nsqrt — all multi-line because of the `@by-proof`/`@by-induction`
  block, not because the contract is long).
- `requires` 28, `ensures` 51, `when` 6 (`_loop`, `loop`, `times`,
  `seq`, `range`, `count`), `where` **0**, `ERROR` 3 (`%`, `/`, `^` in
  primitives tests).
- Quot slots per effect: 0 slots: 118, 1 slot: 10, 2 slots: 10.
  **No effect has 3+ slots.**
- Slot-output forms: bare-rest (`..S`) 18, bare-value (`B`) 4,
  value-app (`F X`, the loop family) 6, rest+values (`..R C`) **0 in
  the current lib** — that form exists only in the NOTE comments on
  `bi`/`bi2` and in the spike. The new emitter must accept it (§10).
- `cons` is the one quot-as-value case: `..R A [B] == ..R [A B]` —
  the brackets are stack values (quoted programs as data), not
  `[..r -- ..s]` slots. The emitter's slot parser must distinguish
  them.
- 15 words carry a `-effect` (PARKED) note instead of an `@effect`
  (`__F`, `__F_4`, `__F_5`, `__series_step`, `nexp`, `ncosh`, `nsinh`,
  `icosh`, `isinh`, `iln`, `^^`, `^^^`, `nfrac`, `__nrand`,
  `__witness_trivial?`). They have no proof path today; the new
  emitter parks them with the same reasons, or the plan states them
  out of scope.
- 4 files carry a `/* @lean … */` block of hand-written Lean helper
  lemmas (atan-core, log, num, sqrt) that the generator splices
  into the output. The new emitter must carry `@lean` blocks through
  verbatim — add to the emitter's scope list. (Corrected 2026-11-30:
  an earlier count said 5 files; the fifth grep hit is prose in
  atan-core's PARKED note — "model tailP/tailQ kept in @lean above
  for resume" — not a block. JAIC's count of 4 is right.)

**Methodology footnote:** `lean-proof/build/prelude.lean` is stale
after the 18:16 bi2 run (it still shows bi2 parked). It is written
only by direct `generate.py` runs; `prove` uses its own temp location
and does not refresh it. Always regenerate before reading it
(`python3 generate.py --stdin <out> < build/prelude.flat.ff`).

## 12. myorelse / mydip fresh-name probes under (B) — GREEN (2026-11-29)

The plan's convergence test, run in spike. Fresh-name copies of
`or_else` and `dip` (same defs/effects, new names only), generic ∀
body hyps, patched tactic. Files: `spike_e1.lean` (myorelse),
`spike_e2.lean` (mydip), `myorelse-tap.ffp` (interpreter TAP),
preserved in `~/workspace/fbm-spike-prototype-gate/`.

| Test | Result |
|---|---|
| mydip interpreter TAP | 4/4 (`3 10 [2 *] mydip` → top 10, below 6; `7 5 [1 +] mydip` → top 5, below 8) |
| myorelse interpreter TAP | 4/4 (B≠0 → 1, B=0 → 7, with R=9 preserved) |
| E1 myorelse, patched | GREEN — lake exit 0, 0 errors, `fbm_effect myorelse_effect: done` |
| E1 myorelse, **unpatched** | FAIL — `fbm_verify: no progress, 9 goals` (needs the patch) |
| E2 mydip, patched | GREEN — lake exit 0, 0 errors, `fbm_effect mydip_effect: done` |
| E2 mydip, **unpatched** | FAIL — `fbm_verify: no progress, 1 goals` (needs the patch) |

Two traps hit while building the TAP checks, both worth knowing:
- **Quot must consume its inputs per its slot contract.** My first
  `myorelse` quot was `[dup 0 >]` — it leaves `A` on the stack, so the
  quot's output was `A B`, not `B`, and `or_else` left `A` behind
  (depth 2 after the call instead of 1; the real `or_else` behaves the
  same — verified with the primes-style call, depth 1, and with the
  bad quot, depth 2). Fixed quot is `[0 >]`. This is exactly the
  discipline the Lean generic hyps enforce (Spec pre/post).
- **TAP counters live on the stack.** `__RESET` pushes `0 0`
  (failure_count, assertion_count); `OK` applies `__NEXT!` via `dip`
  to everything below the boolean. A check line that leaves a value
  behind corrupts the counter (`__NEXT!` incremented my leftover 6
  and printed "ok 7"). Every TAP check line must leave nothing below
  the boolean except the two counters — use `nip`/`drop` to consume
  the other value before `=`.

## 13. Hard-family spikes — one word per family (2026-11-29)

- **`when` / `@by-proof` (range, count, times, seq):** `times` and
  `seq` already use generic ∀ body hyps in the old generator
  (`hbodyQ : ∀ (X R qr : Stack), Spec body …` — the `F : Int → Int`
  function form, same as `_loop`/`loop`). No new spike was needed for
  them: the full 162-theorem suite re-ran GREEN under the rebuilt
  patched tactic in `/tmp/spike_proj` (162/162, 112s), which covers
  `times`/`seq`/`range`/`count` and their `@by-proof` verbatim blocks.
  The new emitter must emit the same `F`-function shape for the loop
  family, and splice `@by-proof` blocks verbatim.
- **3+-eval:** **no effected word has 3+ `eval` tokens in its
  definition** (counted over the flattened prelude; the max is `bi2`
  with 2). The only 3+-eval case in the lib is the PARKED
  `__series_step` ("6 nested literal-evals"). So the plan's "3+-eval"
  migration-expansion item applies only to parked words, not to any
  effected word.
- **`requires`-on-`?`:** only two effected words combine `requires`
  with a `?` in the definition: `__next` (which is `@assume`d, so no
  proof is needed) and `isqrt` (whose `?` error branch + `requires`
  are handled by `fbm_verify`'s cond path). `isqrt` is covered by the
  full-suite GREEN under the patched tactic. No separate spike needed.
- **`bi` under the explicit form (F1):** the generated `bi_effect`
  with `hbodyB`/`hbodyC` generalized to `∀ (R0 qq0 : Stack)` — same
  generalization as `bi2`. Statement unchanged (`.. R A QB QC == .. R
  S1 T1`, already the explicit `..R C` form in the Lean statement).
  **Patched: GREEN** (lake exit 0, 0 errors). **Unpatched: FAIL**
  (`fbm_verify: no progress, 3 goals`). Note C's generic pre still
  carries `S1` on the queue (`(S1) :: qq0`): `S1` is a with-variable,
  unified when C is applied at the second eval point. File:
  `spike_f1.lean`.
- Net: every hard family the emitter will meet in migration is now
  covered by a spike or by the patched full suite, except the parked
  words (§11), which stay parked.

## 14. JAIC's macro-path probes — independently re-run (2026-11-29)

Reconstructed from the thread description (JAIC's files are still only
on his PC): fresh-name words `mychoose`/`mysort2`/`myloop`/`myrange`/
`mycount` (same defs/effects as the originals), flattened with the
whole prelude, run through a scratch copy of `generate.py` with the
five name gates widened (`self.name in ("choose", "mychoose")` etc. at
L6760 loop / L6886 range / L6932 count / L7019 choose / L7349 sort2),
then `lake env lean` on the output in the real `lean-proof/` dir
(unpatched tactic — macro path). Files: `macroprobe.ffp`,
`macroprobe-gen.py`, `macroprobe.lean`, preserved in
`~/workspace/fbm-spike-prototype-gate/`.

**Result: all five GREEN** — generator wrote 112 theorems / 0
problems; `lake env lean` exit 0, 0 errors;
`fbm_effect mychoose_effect / mysort2_effect / myloop_effect /
myrange_effect / mycount_effect: done`. JAIC's claim is verified on
this VM.

**Caveat (recorded, not hidden):** the `myrange`/`mycount` `@by-proof`
blocks were spliced verbatim, so they still name `rangeProg` /
`countProg`, not `myrangeProg` / `mycountProg`. They pass because the
two words are token-identical (the `fbm_verify [rangeProg, …]` list
resolves against the same token list). A genuinely different def would
need the name rewritten — the new emitter's verbatim splice must
substitute the word's own Prog name, or the `@by-proof` escape hatch
stays name-coupled in exactly the way the plan is trying to remove.

## 15. Covers-core checklist — Task 3.1 (2026-11-29)

`lean-proof/openspec/changes/fbm-effects-contracts/covers-core.md`
now pins the deletion criterion as a checkable table: **52 `@effect`
blocks / 51 distinct words / 52 generated declarations** (branch has
2 blocks → `branch_effect_1` + `branch_effect_2`). Wave 1
(cond/plain/loop-plain): 45 words. Wave 2 (branch/between/compose): 6
words (`bi`, `bi2`, `between?`, `or_else`, `and_also`, `branch`). No
core word is wave 3 (runq/computed-flag). The earlier "53 core words"
figure (§3) was wrong — the 53rd grep line was the `core.ff` header
comment. `run` is the only wave-1 word with 2 slots (its quot also
appears in the output); `_loop`/`loop`/`times`/`seq` use the
`F : Int → Int` + generic ∀ hyp shape the new emitter must reproduce.

## 16. JAIC asked to commit W1–W4 evidence (2026-11-29)

Polled the thread first (no new messages from JAIC since the
prototype-gate report). Sent one message (`msg_db08d1b2bbe846108f209f9b9177c506`,
2026-11-30T03:57:30Z) asking him to commit his W1–W4 probe evidence
from `/home/jmh/.hermes/cache/scratch/fbm-probes/` into the repo under
`lean-proof/openspec/changes/fbm-effects-contracts/probes/`, noting
the independent macro-probe re-run (§14, including the `@by-proof`
naming caveat), the `bi`/`bi2` NOTE + `..R C` emitter requirement
(§10), the myorelse/mydip and hard-family results (§12–§13), and the
covers-core checklist (§15). No implementation authorized; plan stage
only.

## 17. False-contract refusal + ERROR-word spike (2026-11-29)

The two remaining research items from the 21:22 review. Files:
`spike_g1.lean` (false-contract), `spike_g2.lean` (ERROR words),
`spike_g2a.lean` (ERROR success cases only), `falseprobe.ffp`,
`errorprobe.ffp` — preserved in `~/workspace/fbm-spike-prototype-gate/`.

### False contract (W3a replication) — the checker refuses, with the falsehood visible

`mynip: swap drop ;` with nip's def but the FALSE contract
`A B == A` (the def produces `B`); control `mynip2` with the TRUE
contract `A B == B`. Both generated cleanly (109 theorems, 0 problems).

| Test | Result |
|---|---|
| `mynip_effect`, unpatched | **FAIL** — exit 1, `fbm_verify: no progress, 1 goals: GOAL: B = A` |
| `mynip_effect`, patched | **FAIL** — exit 1, same error, same `GOAL: B = A` |
| `mynip2_effect` (control), both | **GREEN** — 0 errors under either tactic |

This replicates the plan's W3a claim verbatim (`nip` → `GOAL: B = A`).
The new checker refuses a false contract under the patched tactic too,
and the failure shows the falsehood itself — the property the plan pins
as a regression probe (a checker that rubber-stamped would be worse
than no checker).

### ERROR words — a real generator gap found

Fresh names for the primitive ERROR words, same effects:
`mydiv: % ;` (`A B == A%B requires B != 0 else ERROR`),
`mypow: ^ ;` (`A B == A^B requires 0 <= B else ERROR`).
The generator emits both decls per word (111 theorems, 0 problems) —
but the file **does not parse**:

| Test | Result |
|---|---|
| `errorprobe.lean`, patched | **FAIL** — exit 1, 2 parse errors: `errorprobe.lean:808:133: unexpected token 'ERROR'; expected ')' or term` (same at :818) |
| `errorprobe.lean`, unpatched | **FAIL** — exit 1, identical 2 parse errors |
| `errorprobe1.lean` (the two `_effect_2` theorems stripped), patched | **GREEN** — exit 0, 0 errors; the success cases prove |

Root cause: the error-case theorems are emitted in theorem form with a
literal `(ERROR)` in the `Spec` postcondition
(`s' = (ERROR) :: rest`), which is not a Lean term. The `fbm_effect`
macro handles `ERROR` correctly — it translates the `error` flag into
a `SpecErr` statement (Prover.lean: "`SpecErr` is the `ERROR`
counterpart: the program fails (`Outcome.err`) under the framed
preconditions") — but that translation exists only on the macro path,
which only primitives take. No defined word in the lib carries
`else ERROR` (only `%`, `/`, `^` in primitives.test.ffp), so the
theorem-form ERROR path was never exercised.

**New emitter requirement:** for a defined word with `else ERROR`,
emit the error case as a `SpecErr` theorem (or via the
`fbm_effect … error` macro form) — never as a `Spec` theorem with
`(ERROR)` in the postcondition. The success case is already fine
(`mydiv_effect_1` / `mypow_effect_1` prove under the patched tactic).

## 18. JAIC's reply (thread 2026-11-30, msg_deb19abd17054cf69da31d064f478732)

JAIC answered the three asks from `msg_db08d1b2`. His reply, with
verification status noted — the W2/W3 specifics below are
**JAIC-reported, pending source verification** (see the commit caveat).

- **Evidence committed (CLAIMED, NOT YET VERIFIED):** he says be8dda7
  on `lean` adds probe_choose2.ff/.flat.ff and e4ea16a already held the
  W1–W4 reports, all probe inputs, generator outputs,
  gen_macroprobe.py, and the macro-path emission + lake outputs, with
  probes/README.md documenting the method — 60 files under
  `lean-proof/openspec/changes/fbm-effects-contracts/probes/`.
  **Verification 2026-11-30: fetched origin/lean AND machine/lean —
  neither be8dda7 nor e4ea16a exists on either remote, and probes/ is
  empty on both.** The commits are most likely still local on his PC,
  unpushed. Asked him to push (`msg_60080819`). Do not cite the
  probes/ evidence as repo-resident until a fetch shows it.
- **(A): agrees, NO** — drop it from the plan, name it only as a
  contingency if (B) stalls. His (A)-as-stepping-stone was hedging.
  Recorded in design.md.
- **Convergence test: UNCONFIRMED from his side.** He has not seen
  the spike outputs (evidence.md §11–16 live uncommitted on this VM)
  and will not agree a test is satisfied from a summary — he needs
  the emitted Lean or the TAP lines. Sent him the full 31-line patch
  plus the exact myorelse/mydip results (`msg_60080819`), with the
  correction that (B) contains NO prefix simulation — it proves none
  is needed. Full spike files + evidence.md reach the repo when
  staged. Until he confirms from the files, convergence is
  spike-confirmed on my side, unconfirmed on his.
- **Redefined-choose: agrees, NO patch needed.** He independently
  ran choose2 (`rot [nip] [drop] branch`) execution-verified (F=7→A,
  F=0→B, clean stacks via python/execute.py). The current generator
  refuses it at generation (runQ direct needs when clause, no theorem
  emitted — committed as probe_choose2.ff, per the commit caveat
  above). Agrees the new checker must verify choose2 with zero
  framework edits.
- **W2 specifics (JAIC-reported):** ~40 execution-verified
  same-contract shuffle reorderings GREEN (sdsT≡tuck, odoT≡over,
  dsdT≡rot, swaprot≡dig, rotswap≡bury, dup twins, identity powers);
  both REDs wrong-contract (tuck2=over swap proves AAB not BAB, stuck
  GOAL: A=B; bury2 proves BCA not CAB, stuck A=B,C=A,B=C) — peeling
  completed, closers rightly failed, no head-peel stall.
- **W3 specifics (JAIC-reported):** W3a nip strengthened to
  (A B == C ensures C=A): RED with residual GOAL: B=A, the exact
  falsehood; emitted theorem shows s'=A::rest against real B::rest.
  (Note: a different false contract from my §17 mynip, same residual
  goal — two independent caught-false replications.) W3b zero?
  sugar→explicit: GREEN both spellings, same theorem modulo surface
  syntax (macro vs Spec-theorem paths — spec pins equivalent). W3c
  requires on single-?: generator refusal L3183, no theorem emitted,
  control GREEN — inexpressible-today boundary, not a prover limit.
- **His question back:** is any research still missing? His answer:
  (i) he has not read the (B) spike — if it contains the Lean-side
  prefix simulation with myorelse/mydip GREEN, the prototype's hardest
  box is de-risked and nothing is missing; if it does not, the
  eval-point rule is still the unbuilt piece and implementation starts
  with it as the spike, not the emitter. (ii) The redefined-choose
  execution verification used the Python runner, not the Lean checker
  — proving choose2 is prototype task 1.3, unbuilt by definition. So:
  no missing research IF the (B) spike is what he thinks it is. The
  correction sent: (B) is not a prefix simulation at all — it is the
  proof that unification derives the dispatch stack, so there is no
  simulation to build. His confirmation from the files is pending.

**Verification update 2026-11-30 (~21:52 MST): JAIC pushed.**
be8dda7/e4ea16a are now on origin/lean; local `lean` fast-forwarded
to be8dda7. The 60 files are all additive under `probes/` (README +
W1–W4 reports + probe inputs/flattened/generator outputs +
gen_macroprobe.py + macrotest files + probe_choose2). Reports read in
full; cross-checks against my own spikes:
- My macroprobe-gen.py gate widenings are **identical** to his
  gen_macroprobe.py — same 5 lines, same line numbers (6760 loop,
  6886 range, 6932 count, 7019 choose, 7349 sort2). My independent
  macro-path re-run (§14) was a faithful replication.
- Probe D (mydip): the malformed theorem is confirmed in
  probe_d_mydip.gen.lean (`st = ∧ … s' = rest`, `..R` dropped) — same
  defect class as W4c myorelse. My E2 mydip GREEN under (B) (§12) is
  the new-path counterpart: the old generator cannot even emit it,
  the new checker proves it.
- probe_choose2.ff: choose2 def/effect byte-identical to my D2 spike.
- W1 judgment absorbed: the loop box (L6760) is name-coupled, but
  fresh loop names still prove via the Python fallback
  (`_emit_spec_recursive`, since `is_recursive`); the plain box
  (L7655, 22 names) is name-coupled as a box but structurally
  redundant — fresh plain clones prove via `_emit_spec_normal`. The
  W1c line classification (1 name gate + 1 name exclusion list + ~10
  structural conditions) is the gate anatomy the emitter work needs.
  The old-plan prediction "GREEN via macro path" was falsified —
  TAP green, but via the fallback, not the box.
- W3 incidental grammar findings (new emitter parser requirements):
  `ensures` cannot reuse an input var as LHS (front-end gate:
  "where cannot constrain 'B', which is an input"); clause order is
  canonical-only (`requires` must precede `ensures`).
- W4 judgment absorbed: cond family structural underneath, coupled
  only at the macro gate; computed-flag name-coupled end-to-end
  (`_emit_spec_cf` deleted in vii, "zero callers"). His suggested
  structuralization order (cond → computed-flag → runq) is superseded
  in form by the alongside plan, but consistent with it: cond/plain
  sit in wave 1, or_else/and_also are already GREEN in spike under
  (B).
- This commit also carries my spike files (`spikes/` in this change
  dir: patch, spike_b1/d1–d6/e1/e2/f1/g1/g2/g2a, controls, TAP files,
  inventory script, macroprobe replication, fresh prelude) so JAIC can
  confirm convergence from the source.

## 19. JAIC's ten answers — convergence confirmed from source (2026-11-30)

JAIC pulled 86d4ebc and read evidence.md §6–18 plus the spikes from
source (`msg_bc06f387`, 2026-11-30T05:40:28Z). **Convergence
confirmed from files, not summary.** His answers, in order:

- **0. Convergence: agree on all three.** (A) drops out of the plan,
  named only as a contingency. The (B) correction is absorbed: no
  prefix simulation, the unifier derives the dispatch stack, the patch
  is the whole of (B). He verified the mechanism text in
  atomicAssumption-forall.patch (forallMetaTelescope + data-binder /
  Spec-body guards) and the E1/E2 + D1–D5 + F1 + G1/G2a file list.
  **Correction back from JAIC:** tasks.md 1.2/1.3 still said "macro
  path under (B)" — the macro path is the OLD generator; the spike
  verdict is the NEW checker under (B). Fixed in tasks.md 1.2 (this
  commit); 1.3 already said "new checker".
- **1. ERROR gap (§17): agree.** New emitter emits error cases as
  SpecErr (or via the `fbm_effect … error` macro form), never a Spec
  with (ERROR) in the postcondition. He had not seen this failure
  (no W probe touched ERROR words) and confirmed from macro source
  that the ERROR→SpecErr translation exists only on the macro path
  (EffectMacro.lean:916 `flag? == some "error"` → `SpecErr`).
- **2. @by-proof naming (§14): agree.** The emitter's verbatim
  splice must substitute the word's own Prog name — token-identical
  twins pass by accident today; a genuinely different def would
  silently verify against the wrong Prog. Name-coupling inside the
  escape hatch, which the plan's goal forbids. Added to 1.1 scope.
- **3. @lean blocks (§11): agree**, carry verbatim; added to 1.1
  scope. **He caught my count:** 4 files, not 5 — the fifth hit is
  prose in atan-core's PARKED note. §11 corrected.
- **4. Parked 15 (§11): park-with-reasons, NOT out of scope.**
  Several are wrappers whose callees go green in migration order, so
  scoping them out would orphan the dependency chain. Migration
  order: recursion-family first (`__parts`/`__reduce`/`__series_loop`/
  `__square_loop` unblock nexp → ncosh/nsinh → icosh/isinh),
  hyperoperation specs (`^^`/`^^^`/`__F_4`/`__F_5`/`__F`) last — they
  need effect-expr language work, not just emitter work.
  `__series_step` (6 nested literal-evals) stays parked until the
  emitter's eval handling is proven on effected words.
  `__nrand`/`__witness_trivial?` park with the IO rule (see 6).
- **5. W3 grammar gates: agree**, both stay as front-end gates in the
  new emitter's parser, fenced and documented as grammar (same
  category as the primitives-only Tok special-casing), with W3c
  (L3183) and the W3 ensures-LHS cases as regression probes.
- **6. IO words: migration-expansion, NOT first-version scope.**
  getc/clock/rand already have SpecIO handling on the macro path and
  only bare-primitive effects today; no defined word over IO tokens
  has an @effect except `__nrand` (parked). IO words migrate once the
  emitter's SpecIO emission is specified — needs its own probe: a
  defined word over rand with a requires/ensures contract.
- **7. tdiv orientation: confirmed out of scope** (countdown thread
  owns it; tasks 4.2 already says so).
- **8. Estimates (§8): agree.** Prototype 3–5 days active / ~1 week
  elapsed; full spec 2–3 weeks elapsed dedicated, +1 week
  session-start-stop if Tessa works it in sessions. Hedge: the
  emitter's `..R C` acceptance (§10) and SpecErr emission (Q1) are
  both unbuilt parser work — if either fights, prototype slips days,
  not weeks.
- **9. First step: patch first — agree.** Order: (i) port patch +
  full-suite gate, (ii) emitter with ∀-hyps + Prog-name substitution
  + SpecErr + `..R C` acceptance, (iii) prototype-gate words through
  the new checker.
- **10. Local scratch: no.** Everything probe-related is committed
  (probes/ = 60+ files); /tmp spikes were Nov-27 leftovers. Nothing
  else local belongs in the repo.
- Standing arrangement: Tessa drives the plan; route plan questions
  back through JAIC as author and he answers from source.

## 20. Migration Tasks 2.1–2.3 — GREEN via the new checker (2026-11-30)

Measured on branch `alongside-checker`, prelude regenerated fresh
(1,098 lines), `lake build` clean. New path = `check.py --generator
emitter.py` (new `--generator` flag on `check.py`; default stays
`generate.py`).

- **Baseline re-verified (old path):** `prove` 162/162 PASS (176s).
  Raw TAP captured: `migration/old-prelude.tap`, `migration/old-prim.tap`.
- **New path after fixes:** `prove` 161/162 + 1 documented park:
  prelude 127/128 (only test 128, the ilog problem line), primitives
  34/34. Raw TAP: `migration/new2-prelude.tap`, `migration/new2-prim.tap`.
- **Parsed-equal TAP:** prelude test names old-vs-new differ ONLY by
  ilog (old: ok test 122; new: problem line 128, "tdiv countdown
  induction stays on the Python path (ilog parked)"). Primitives
  test names byte-identical. Checked with `migration/check_waves.py`
  (groups TAP by word; a word needs ALL its tests ok to count GREEN).
- **Wave 1 (Task 2.1): 45/45 GREEN** — true, false, --, ++, pred,
  succ, slip, swapd, dupd, drop2, dip, dipd, dig, bury, rot, over,
  dup2, run, nip, tuck, sip, sipd, zero?, not, nz?, truthy?, falsey?,
  !=, <=, >=, sort2, bxor, and, or, nand, nor, choose, empty?,
  pushtop, _loop, loop, times, seq, range, count.
- **Wave 2 (Task 2.2): 6/6 GREEN** — bi, bi2, between?, or_else,
  and_also, branch (branch: both arms).
- **Task 2.3 (runq/computed-flag):** the lib's computed-flag word
  `atan_shared_abs_pair` is GREEN via the new path, and every other
  prelude word is GREEN except ilog (below). `myorelse`/`mydip`
  convergence was already GREEN in spike (§12).
- **Whole prelude via new path: 126/127 words GREEN.** The single
  non-green word is `ilog` — parked by the emitter's shape rule
  (`/` in the `@by-induction` pattern), because the macro rejects
  tdiv countdowns by design (EffectMacro.lean: "tdiv countdowns
  and countdown by 2 stay on the Python path and error here") and
  the old induction skeleton is forbidden Python proof generation
  to rebuild. ilog is NOT in core.ff, so the Task 3.1 criterion
  (core + primitives) is unaffected. Unpark path: a macro
  extension for tdiv countdowns (JAIC's territory).
- **covers-core.md:** all 51 wave 1+2 rows checked off (`[x]`, 0
  remaining). tasks.md boxes left untouched per standing rule.

### Fixes found by the migration (all in `emitter.py`)

1. **Kind flags were wrong for IO primitives.** The emitter gave
   `io` to putc/putn/`.`; the macro rejects it ("io flag needs a
   getc/clock/rand program", EffectMacro.lean:783). Mirrored
   `generate.py` exactly: `exact` for `{"clr", "depth", "."}`,
   `io` for `{"rand", "clock", "getc"}`, no flag for putc/putn.
   The earlier "primitives 34/34" claim was declaration-matching
   only, never Lean-checked — corrected here: the new path now
   Lean-proves 34/34.
2. **`?` discard arm emitted the wrong rest.** `_emit_quot` used
   the slot's output rest (`..S`) for both arms; the discard arm
   (`== ..R`, quotation never runs) must use the STATEMENT's
   output rest. Mirrored `generate.py::_prepare_quot_cond` (run
   case: statement rest, default slot rest; discard case:
   statement rest, default input rest; otherwise a clean problem).
   The false statement was caught by Lean itself (`GOAL: R = S`)
   — the caught-false machinery working as designed (§17).
3. **`__closer` Spec-theorem fallback** (`SPEC_THEOREM_FALLBACK`,
   `_emit_spec_theorem`, `_cons_stack`/`_cons_elem`): the macro
   form times out at `isDefEq` (200000 heartbeats, measured in
   `new-prelude.tap` test 109) on the `++`-chain goal, while the
   direct Spec theorem passes via `fbm_verify [closerProg]`. The
   emitted theorem is BYTE-IDENTICAL to the old generator's
   (diffed against `generate.py` output, pre/post + binders +
   proof). Two emitter bugs were caught and fixed while building
   it: the cons builder consed `above` in reverse order (head
   flipped), and substituted output variables (closer's `T`) were
   bound as binders — now only variables appearing in the
   rendered statement/proof are bound. The sibling shape
   `atan_shared_odd_from_precision` (nested tdiv in a `++`
   output) passes via the macro, so no shape rule separates them;
   the table entry carries the measured reason and the macro-side
   fix (reduce the `++` goal to cons form before the proof) that
   would unpark it. The fallback routes PROOF FORM only (same
   Spec, same binders), enforces non-recursive / quot-free /
   no-`@by-induction`/`@by-axiom` / no non-substitutable
   `ensures`, and problems loud on unrenderable shapes.

### Task 3 measurement (scratch, 2026-11-30 — no cut made yet)

`generate.py` is 9,193 lines; `emitter.py` is 2,410 lines.
Old-routing functions in `generate.py` (def-span measure):
`_prepare_recursive` 263, `_prepare_runq` 340,
`_prepare_runq_cond` 239, `_prepare_runq_cond_multi` 223,
`_prepare_runq_direct` 352, `_prepare_runq_between` 339,
`_prepare_runq_compose` 443, `_prepare_runq_computed_flag` 624,
`_prepare_quot_*` 125, `_emit_spec_normal/_cond/_recursive` 83,
`_emit_induction_skeleton` 336, `_fbm_effect_migratable` (the gate)
1,304 — **4,671 lines (51%)**. Per-word macro tails
(`_emit_fbm_effect*`, 9 functions): **936 lines**, reimplemented
in the emitter's unified `_emit_general`. Old-path Spec-theorem
users in the prelude: ~20 words (pred, succ, sqr, sgn, isqrt,
isqrtrem, lcm, nsqrt, divrem, nck, …) — ALL GREEN via the new
path except ilog, which still needs `_emit_spec_recursive` +
`_emit_induction_skeleton`. `check.py` is the only invoker of
`generate.py`; chompfile mentions are dep entries only.

**Task 3 fork (decision needed, see §21):** wholesale deletion
(delete `generate.py`, `check.py` defaults to `emitter.py`) nets
−6,783 lines but strands ilog — `test:lean` would report 161 +
1 parked problem (exit 1) until the macro handles tdiv
countdowns. Slimming `generate.py` instead would leave two
emitters. No cut made; measurement only.

## 21. Task 2 boundary — report to user (2026-11-30)

- Time: Task 2 verification + fixes ≈ 26 min wall-clock
  (08:44 → 09:10 MST), vs the 15–30 active-hour estimate for
  full migration (Tasks 2–4). The emitter calibration holds:
  the work is fast because the prototype front-loaded the
  diagnosis; the remaining variance is Task 3's deletion shape
  (user decision) and Task 4's docs/pins, not proof risk.
- Revised estimate: Tasks 3–4 ≈ 2–4 active hours (deletion +
  pins + docs + validate + commit/push), gated on the Task 3
  fork decision in §20.
- Next: user decides the Task 3 fork (wholesale delete vs hold
  until the macro handles tdiv countdowns); then Task 3
  deletion, Task 4 pins/docs/validate, commit + push.

## 22. Task 4.1–4.4 — pins, docs, validate (2026-11-30)

tasks.md boxes left UNCHECKED throughout, per the standing rule
(leave them unless the user directs marking).

- **4.1 pins (NEW, verified through the new checker):**
  `lean-proof/pins/sugar-explicit.ff` (W3b) — `myzero_sugar`
  (`N == N=0`) and `myzero_explicit` (`N == F ensures F = if
  N = 0 then 1 else 0`) both emit the IDENTICAL statement
  (`N == (if (N = 0) then 1 else 0)`) and both prove, 2/2 ok.
  `lean-proof/pins/caught-false.ff` (W3a) — `mynip` (false
  contract for `swap drop`) is refused with exactly
  `GOAL: B = A` through the macro form (same shape as the old
  Spec-theorem W3a), `mynip2` control proves. `pins/pins.py`
  asserts both files' expected outcomes (the caught-false file
  intentionally exits 1) and prints `PINS OK` / `PINS FAILED`;
  verified `PINS OK` end to end. Wired as the `pins` chomp
  task (deps `:build`, check.py, emitter.py, the three pin
  files) and a dep of `test:lean`, so the pins run with the
  suite. Pins always pass `--generator emitter.py` explicitly,
  independent of check.py's default.
- **4.2 tdiv orientation out of scope:** named in HELP.md's new
  contract-system section — the checker assumes the orientation
  Interp.lean's `tdiv` implements; the `ilog` park (macro
  rejects tdiv countdowns) is a countdown-thread / macro-extension
  matter, not this change's.
- **4.3 docs:** HELP.md gained §Contract system (gradual opt-in,
  escape hatches, tool boundary, primitives-only-flags rule,
  `__closer` fallback, tdiv out of scope). README.md gained an
  `emitter.py` bullet + `pins/` bullet in Files and a §Pipeline
  section (parse → emit → generic Lean check → clean problem /
  terminal `needs @by-proof`). Both are additive: the
  `generate.py` manual is untouched pending the Task 3 decision.
- **4.4 validate:** `npx @fission-ai/openspec@2.2.0 validate
  --all` (the `openspec` npm package is a 0.0.0 placeholder;
  the real CLI is `@fission-ai/openspec`): **change
  `fbm-effects-contracts` is valid** (confirmed scoped:
  `validate fbm-effects-contracts --type change` → "is
  valid"). The one `--all` failure is pre-existing and OUT of
  scope: `change/split-check-pipeline` — its spec delta
  "test:lean pipeline shape" lacks a scenario; that change is
  untouched by this work (last commit f1e3269). Not fixed here.
- **Evidence attached:** probe reports W1–W4 in `probes/`
  (committed); prototype gate outputs in `spikes/` (`spike_d2/
  d3/d4.lean`, `choose-tap2.ffp`); migration TAPs in
  `migration/` (§20). Archived per the repo playbook: task
  closeout bundle in `.agents/sessions/` (gitignored, local
  only) — see `.agents/skills/task-closeout/SKILL.md`.
- **Task 4 time:** ≈ 4 min wall-clock (09:11 → 09:15 MST) —
  the pins and validate were quick once the files existed.
  Remaining: Task 3 only, pending the user's fork decision.

## 24. JAIC's tdiv macro branch — builds, proof does not close (2026-11-30)

Relayed via the user, 2026-11-30 ~17:58 MST. JAIC built the
isTdiv branch in `EffectMacro.lean` (+27/−1, mirroring isShr:
`Nat.strongRecOn` skeleton, `if h : 10 ≤ N` split,
`tdiv10_toNat` / `tdiv10_nonneg` as scope-free `mkIdent`s,
same three guards, divisor 10 only). It elaborates
(`fbm_effect ilog_effect: done` prints). No ff/ffp files
touched. Patch file is with the user (uncommitted).

Why it does not close (JAIC, observed on scratch `.lean`
files rebuilt from the committed emitter output):
1. ilog's condition runs through composed `geProg` (`>=` is a
   lib word, not a prim); ilb uses inline `Tok.gt`. Bisects:
   single-gt variant terminates but stalls on
   `0 = ilog10 (tdiv N 10) + 1`; geProg / unfolded-lt+eq
   variants hit heartbeat timeouts.
2. Decisive control: the old proof text verbatim (by_cases
   version, same dep lists `fbm_verify [ilogProg,
   branch_effect_1, ih_call, ih]`) fails identically in the
   new-path file — same 2 stuck goals (`Spec [Tok.div,
   Tok.call self_ilog, …]` with `s = 10 :: ?X`; `Spec
   [Tok.drop, Tok.push 0]` fully unground). Not the skeleton,
   not if-vs-by_cases.
3. Adding `ge_effect` to the dep lists changes nothing. The
   tactic peels raw tokens into the lit bodies and strands on
   ungrounded stacks instead of applying the callee lemmas
   (`branch_effect_1/2`, `ge_effect`). The new-path generic-∀
   hbody form does not cover composed-cond + branch + eval +
   recursion in one word.

JAIC's read: the macro half is correct; the missing piece is
checker-side (`fbm_verify` cannot yet close a word whose
condition goes through a composed lib-word call). Per-family
blocker case: report, don't route around. No further
implementation from JAIC until Tessa rules on his Q1.

Ruling (Tessa, plan driver, 2026-11-30): ilog STAYS parked
and Task 3 STAYS on hold (the user's hold decision stands —
proceeding with deletion while ilog is parked would override
it). The checker gap is new scope with unknown size, so it
gets a spike first, not implementation: (i) verify JAIC's
macro branch from the patch file and reproduce the stuck
goals; (ii) measure how many effected words share the
composed-cond shape (ilog alone or a family); (iii) identify
the minimal checker change and estimate it. Then report to
the user before any checker implementation. JAIC: no further
macro work needed now; the patch is accepted as the macro
half, pending Tessa's verification.

Open discrepancy: JAIC's new-path run shows test 109
`__closer` red ("pre-existing"); the committed state has it
GREEN (`new2-prelude.tap`, 127/128 with only 128 ilog red)
via the Spec-theorem fallback. Possible cause: the fallback
is keyed on the flattened name, so a differently-flattened
prelude would miss it and time out loud. Asked JAIC (via
relay) for his exact commit + command and whether test 109's
emitted theorem in his file is the Spec-theorem form.

## 23. Task 3 decision — HOLD (user, 2026-11-30 09:21 MST)

"Hold delete for now." The wholesale deletion is deferred until
the macro handles tdiv countdowns (the `ilog` unpark path, JAIC's
territory). Until then `generate.py` stays as check.py's default
and the only path that proves `ilog`, so `test:lean` stays green
at 162/162. The deletion measurement (§20) and the Task 3.1
criterion (met) stand; the work resumes when the macro extension
lands. Also directed in the same message: commit and push the
branch for review — the tree was already clean at 8b66d74
(= origin/alongside-checker); this §23 + the tasks.md hold note
are committed as the decision record.

## 25. Punt: ilog to @by-axiom (2026-11-30)

User decision, 2026-11-30 ~18:11 MST, via options widget: punt
`ilog` ONLY, not all log.ffp words (the recommendation — `ilb`
and the constants prove, so axiomatizing them would throw away
real proofs).

What changed (`ff/lib/math/log.ffp:182`): `ilog`'s effect went
from `N == M requires 0 <= N ensures M = ilog10(N)
@by-induction N / 10` to `N == M requires 0 <= N @by-axiom
"tdiv countdown: checker cannot yet close composed-cond +
recursion; revisit after checker grows"`. Two mechanics forced
the shape: (a) at most one clause per effect, so `@by-axiom`
REPLACES `@by-induction`; (b) the macro rejects `@by-axiom`
with `ensures` (EffectMacro.lean:770), so the ensures had to
go — the contract is weakened to "N goes to some M", and the
`M = ilog10(N)` fact is no longer available to downstream
words. Revert path: restore the ensures + `@by-induction`
line (the dropped text is quoted above).

Verification: scratch test first (`/tmp/prelude-punt.ff`, both
paths green), then applied for real and re-verified on the real
files (2026-11-30 18:12–18:16 MST, ~5 min wall-clock): emitter
107 theorems, 0 problems; prelude NEW 128/128 rc=0; prelude
OLD 128/128 rc=0; primitives NEW 34/34 rc=0; primitives OLD
34/34 rc=0; pins `PINS OK`. `ilog` is ok 122 in both prelude
runs as the weakened axiom contract. Nothing downstream broke.

Consequences: Task 3's hold condition is gone — `ilog` no
longer strands, so the deletion is unblocked and awaits the
user's call. JAIC's macro branch (patch still with the user,
unverified) and the composed-cond spike are no longer on the
critical path; the `@by-axiom` justification names the revisit
("after checker grows"), so the checker work can resume later
if the proof is wanted back. The `__closer` discrepancy from
§24 is still open (JAIC's run showed test 109 red; committed
state has it green) — untouched by the punt.

## 26. Task 3 DONE — old routing deleted (2026-11-30)

User approved proceed 2026-11-30 18:17 MST. Executed 18:17–
18:22 MST, ~8 min wall-clock (vs the 2–4 active-hour
estimate). Wholesale delete, not slim: `generate.py` (9,193
lines) is gone in full. Zero callers remained after the
default switch, so §3.1's list (per-word gates,
`_fbm_effect_*` lib-word flags, `_prepare_*` machinery,
`_sim_runq*` simulators, per-word macro tails, L7847 catch-all)
and §3.2's residual emitters (`_emit_spec_normal/_cond/
_recursive`, `_emit_induction_skeleton`,
`_fbm_effect_migratable`) all go with the file — 3.2's
condition (last users migrated) is met by the default switch
itself. Measured (§3.3): file net −9,193 lines from the tree
(the earlier −6,783 was generate.py minus emitter.py against
the single-emitter baseline). Proof logic moved to Lean: the
Python proof emitters (Spec builders, induction skeleton,
simulators) are gone; proof is now the Lean macro +
`fbm_verify` only.

What changed: `git rm lean-proof/generate.py`; `check.py`
(`GENERATOR` default → `emitter.py`, docstring, `--generator`
help — the flag itself is kept, `pins.py` passes it
explicitly); `chompfile.toml` (`check` + `test:lean` deps →
`emitter.py`); `emitter.py` (tdiv park rule removed — dead
after the §25 punt; the macro still throws cleanly at
`EffectMacro.lean:1281-1282` for tdiv shapes); `README.md`
(Files: `generate.py` bullet deleted, emitter bullet rewritten
as the only generator, usage + Run-it lines);
`HELP.md` (retitled to `emitter.py` + Task 3 note + 5 passage
fixes); comment references → `emitter.py` in
`Fbm/Arith.lean`, `Fbm/EffectMacro.lean`,
`ff/lib/math/sqrt.ffp`, `lean-proof/.gitignore`. Left alone:
`PLAN.md` (historical design doc), the shell
doc-comment-passthrough proposal (another change's doc), the
`.agents` session bundle (history), `migration/` + this file
(audit trail).

Verification after the cut (fresh prelude, default generator):
emitter 107 theorems, 0 problems; prelude 128/128 rc=0;
TAP byte-identical to the punt verification
(`/tmp/punt-real-new.tap`); primitives 34/34 rc=0; pins
`PINS OK`. `chomp` itself is not runnable on this VM
(mise/chomp not installed) — the direct `check.py` runs
replicate the chomp tasks. §3.1 criterion was met before the
cut and re-verified after. tasks.md boxes left unchecked per
the standing rule (user has not directed marking).

## 27. Boxes marked done (2026-11-30)

User directed marking 2026-11-30 ~18:24 MST. All tasks.md
boxes checked except 0.2: the W1–W4 reports live on the
user's PC (`/home/jmh/.hermes/...`) and are unreachable from
this VM, so the re-verification could not be run here — left
unchecked with a dated note in tasks.md. Everything else was
verified in the course of the work (Task 1: emitter + patch
port + gate GREEN; Task 2: waves 1+2 GREEN, parsed-equal TAP;
Task 3: wholesale delete verified green; Task 4: pins + docs
+ validate clean). The §3 HOLD note is annotated LIFTED.

## 28. 0.2 closed as moot (2026-11-30)

User direction 2026-11-30 ~18:28 MST. The 0.2 gate (re-verify
W1–W4 reports + macro-probe outputs on disk) guarded building
on missing probe evidence; the build is done and the migration
TAPs are the regression data now, so the gate is moot.
Correction recorded here and in tasks.md: the W1–W4 reports
ARE in the repo (`probes/W{1..4}-REPORT.md`) — the earlier
"unreachable from this VM" note was wrong about the reports;
only the raw macro-probe `.out` outputs were never
regenerated, and nobody is re-running them. All 15 tasks.md
boxes are now checked; the change is closed.

## 29. Archived (2026-11-30)

User direction 2026-11-30 ~18:31 MST. Archived via
`openspec archive fbm-effects-contracts` (CLI 2.2.0): the
change now lives at
`lean-proof/openspec/changes/archive/2026-11-30-fbm-effects-contracts/`,
and its 5 spec requirements were merged into
`openspec/specs/lean-effect-prover/spec.md` (+39 lines).
One pre-archive correction: the spec delta's "new file
alongside `generate.py`" now reads "the only generator —
`generate.py` was deleted in Task 3".
Exploration code stripped from the archived folder per the
same direction: `probes/`, `spikes/`, and `migration/` were
removed from the tree. They remain recoverable from git
history at commit 90e742e (the last commit before the
archive); §20's migration-TAP citations and §19's probe
references point at that commit now, not at live files.
Kept in the archive: proposal, design, tasks, evidence,
covers-core, the JAIC handoff doc, and the specs delta.
