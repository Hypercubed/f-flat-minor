# Design: tail-loop-induction

## Context

`__tail_loop` (`ff/lib/math/atan-core.ffp:53-69`):

```fsharp
__tail_loop:
  over positive?
  [
    over
    2 -
    [atan_shared_newq_stack] dip
    swapd
    [__u2_newp] dipd
    dig
    __tail_loop
  ]
  [
    drop2
    [nip] dip
  ]
  branch
```

The recursion is on `ODD - 2` with accumulator updates (`P`, `Q` via
`tailP`/`tailQ`, defined in the file's `@lean` block, lines 19–26, with
`tailP_base`/`tailP_step`/`tailQ_base`/`tailQ_step` bridge lemmas and a
`sub2_toNat`/`sub2_toNat_lt` measure kit, all elaborating). The base arm
closes in isolation. The recursive arm crosses `dip`-nested literal
evals plus the `Tok.call self__tail_loop` boundary, inside a `branch`
(true arm recurses, false arm is the base).

Reference — do not duplicate:

- `composer-ensures` probe result (`archive/2026-12-05-composer-ensures/design.md`
  "Probe result"): two-eval compose + `ensures` already proves with
  zero code changes. The composer path is live; this change assumes it
  and does not touch it.
- Induction-generalization park (`archive/2026-11-28-induction-generalization/`):
  the explicit-measure motive + `ih_call` + base-arm shape this change
  reuses; its doom-loop diagnosis (`iteration limit`, 13 goals,
  unassigned `S`/`defs'` midpoint metas through the nested appends) is
  the failure to beat.
- Existing induction arms (`Fbm/EffectMacro.lean`, `elabInduction`):
  `R.length` (List induction on the rest), `N - 1` (strong induction on
  `N.toNat`, needs `requires 0 <= N`), `N >> 1` (single-var division
  countdown). The by-2 arm follows the countdown family's explicit-motive
  discipline (`have key` + `Nat.strongRecOn` over the measure's `toNat`,
  per-arm dep lists, recursive arm carrying `ih_call`).

## Goals / Non-Goals

**Goals:** by-2 induction arm landed; `@by-induction` accepts quotation
slots and `ensures` where the by-2 arm needs them; recursive arm closes
(no doom-loop); `__tail_loop` proves via its clause (no longer
`@by-axiom` for the composer doom-loop); parsed-equal TAP except the new
`__tail_loop` theorem.
**Non-Goals:** re-proving or re-documenting compose-with-`ensures`
(already live); `__parts`/wrappers/atanh (follow-ups); 3+-eval
composer; statement-shape changes; new clause kinds.

## Decisions

### 1. Transplant pattern again (task 1)

Hand-write the recursive-arm proof for `__tail_loop`'s exact shape
first, in `/tmp` probes against the built oleans — the same playbook as
seq-split and countdown. Generalize into the macro/prover only what the
hand-proof shows is needed. If the hand-proof needs more than the three
listed features (by-2 motive + slots + `ensures` in the motive), park
with the precise missing lemma named rather than widening the change.

### 2. By-2 motive shape (task 2)

Explicit motive over `ODD.toNat` (`∀ (m : Nat) (ODD …accumulators…)
(qq), ODD.toNat = m → Spec …`), no nonneg premise (a by-2 step goes
negative: `ODD = 1` recurses at `-1`), `ih_call := ih ((ODD -
2).toNat) h_lt (ODD - 2)` with the measure ground so it cannot misfire
at the top-level goal. The in-file `sub2_toNat`/`sub2_toNat_lt` kit
already proves the measure facts. Per-arm dep lists follow the
countdown family (recursive arm: branch true arm + `ih_call` + `ih`;
base arm: branch false arm).

### 3. Refusal lifts are scoped to the by-2 arm's needs (tasks 3–4)

The `:1130` (slots) and `:1132` (`ensures`) refusals stay for every
other `@by-induction` pattern; each lifts only where the by-2 arm (or
its crossing through `branch` + literal evals) requires. A lift that
turns out to be needed generally (rather than by this word's shape) is
recorded in `design.md` before it is widened — no silent generalization.

### 4. Doom-loop debug is evidence-led (task 5)

The recorded failure is unassigned midpoint metas through nested
appends. The current statement architecture substitutes `ensures`
witnesses into the stacks (no existentials), so the first probe
re-runs the recursive arm against the substituted motive before
assuming the old diagnosis still holds. If the loop reproduces, the
hand-proof pins each midpoint at its own eval boundary (the mitigation
the `composer-ensures` design named) and only that pinning generalizes.

## Probe result — 1.1 PARKED (2026-12-05)

The recursive-arm hand-proof does **not** close. Per the task
instruction no macro/prover changes were made; 1.2–1.6 and 2.1 are
blocked. Probe harness: `/tmp/mkfast.py` (clean rebuildable
builder) generating `/tmp/tl_fast.lean` from `/tmp/tl_gen.lean`
(the change's exact statement shape: explicit by-2 motive over
`ODD.toNat`, `ih_call` with ground measure, `ensures`-substituted
post with `tailP`/`tailQ`), plus `/tmp/tl_lim60.log`,
`/tmp/tl_lim150.log`, `/tmp/tl_metaacc.log`, `/tmp/goals150.txt`.

Measured facts (all against built oleans, `lake env lean`):

- Skeleton + `ih_call` elaborate instantly. Trimmed sorry-pair and
  full-arg `ih_call` probes run in ~2s. The motive shape, the
  `sub2_toNat` measure kit, and the `h_lt` ground-measure argument
  are all sound — none of them is the blocker.
- Base arm closes via plain `fbm_verify [prog]` (needs between 60
  and 150 loop iterations; green at 150). The `cond_zero` path +
  `tailP_base`/`tailQ_base` reconciliation works unassisted.
- Recursive arm grinds, it does not close. With a temporary loop
  cap of 60: `fbm_verify: iteration limit, 8 goals` (fast). With a
  cap of 150: the **same 8 goals** — zero net progress across 90
  further iterations. With the stock 512 cap: 200k-heartbeat burn
  (`whnf` / `isDefEq` / nested-`simp` timeouts). Temporary cap
  edits were reverted; `Fbm` rebuilt at stock 512 afterward.
- Stuck core after 150 iterations (see `/tmp/goals150.txt`): a
  `Spec slipProg` hbody with unassigned midpoint metas (later a
  `Spec []` with meta-laden computed stacks), the dig+call tail
  `Spec [qpush…/qpul…/call self]` with `?S` unassigned, deferred
  `Stack`/`ℤ` goals, and a nil-equation
  `?mid = [tailQ …] ++ [tailP …] ++ …`. Quote-boundary midpoint
  metas (`?S`, `?defs'`, operand fvars) are never assigned because
  the call-site hbody never fires.
- `tryArithUnfold`'s bare `rw [tailQ_step]` is unusable here
  (micro-measured): it rewrites the already-stepped occurrence
  and strands the unprovable side condition `0 < ODD - 2`. The
  oriented closes (`exact tailQ_step … h`, stated-side rewrite)
  cost ~1s. Pre-rewriting the stated post (rw-first probe) still
  burns — orientation alone is not sufficient.
- The checker's computed accumulator shapes do not match the
  guessed `P' = (Q*V2)-(P*(ODD*U2))`, `Q' = Q*(ODD*V2)`: the dumped
  `Spec []` pre shows different association (3-factor products),
  so the guessed `ih_call` pre can never unify with the computed
  call-site stack regardless of fuel.

Precise missing pieces (no single lemma closes it — three are
needed, in order):

1. **M1 — true call-site stack shapes.** Read the checker's
   computed new-P/new-Q term shapes (association/order) off a
   `Spec []`-style dump and restate `ih_call`'s explicit
   accumulators (and, if they disagree, the `@lean` step-lemma RHS
   shapes) to match. Nothing downstream can unify until this
   matches syntactically.
2. **M2 — quote-boundary midpoint grounding.** The dip/dig
   inner-eval hbody goals and their `?S`/`?defs'`/operand metas
   need the slot-scoped hbody contracts (the 1.3 lift) or
   equivalent prover support; without them the call site never
   grounds and the 512-loop grinds heartbeat-eating `isDefEq`/
   `whnf` unfolds of the WF-defined `tailP`/`tailQ`.
3. **M3 — oriented step-pair application.** The macro's by-2 arm
   must emit the stated-side `tailP_step`/`tailQ_step`
   instantiations (side condition `h`) before `fbm_verify`; the
   prover's bare-`rw` discovery demonstrably selects the wrong
   occurrence.

Resume playbook: fix M1 first (dump shapes, correct the guess in
`/tmp/mkfast.py`, re-run `verify` — expect fast no-progress or a
new stuck point, not a burn), then M2, then M3. Only a probe that
closes end-to-end unblocks 1.2.

### M1 work — NOT fixed (2026-12-05)

Controlled straight-line dumps (new harness `/tmp/m1dump.py` reusing
`/tmp/tl_gen.lean` pieces; stock 512 prover; no repo files touched):

- newq effect-stated post (`tl_gen.lean:424`, verbatim):
  `[(V)] ++ [(((Q * O) * V))] ++ [(O)] ++ [(Q)] ++ [(P)] ++ (rest)`
  — Q2 LEFT-nested `(Q*O)*V`.
- newq program-executed (`d_newq_false` no-progress dump, verbatim):
  `V :: Q * (O * V) :: O :: Q :: P :: rest` — Q2 RIGHT-nested.
  (Both `d_newq_right` and `d_newq_left` close via conseq+ring, so
  candidate-assertion cannot distinguish; the false post forces
execution and reads the true shape.)
- u2_newp effect-stated post (`tl_gen.lean:456`, verbatim):
  `U2 P2 V2` with `P2` free (unconstrained).
- u2_newp program-executed (`d_u2p_false` dump, verbatim; `d_u2p_six`
  asserting exactly this shape CLOSES):
  `V2 :: (Q * V2 - O) :: U2 :: O :: P :: U2 :: rest` — SIX stack
  elements, P-ish term `Q*V2 - O` with a BARE-O subtrahend. The
  program does not deliver its effect's 3-shape.
- Full-probe intermediates (`goals150.txt`, lim60; fvar map U=414
  V=417 U2=420 P=423 Q=426 ODD=429 V2=432 rest=435 qq=438, via the
  queue `(429-2)::438` plus the 9-stack slipProg goal matching the
  initial stack order): top E1 `_fvar.426 * _fvar.429 * _fvar.432`
  (no parens ⇒ LEFT-nested `(Q*ODD)*V2`, i.e. the dip used newq's
  EFFECT shape, not program execution), third E3
  `(_fvar.423 * _fvar.432 - _fvar.429)` (`P*V2 - ODD`, bare-O
  subtrahend).
- Step-lemma RHS verdict: right-nested `(q*(odd*v2))` matches PROGRAM
  execution; effect-stated is left-nested. Left unchanged — changing
  them breaks their proofs and their agreement with execution.

Corrected guess in `/tmp/mkfast.py` (verify arm, everything else
identical): `P' = ((Q * V2) - ((P * ODD) * U2))`,
`Q' = ((Q * ODD) * V2)`.

Re-run (stock 512): deterministic 200k-heartbeat timeouts in nested
`simp` + tactic execution + `whnf` after ~14s wall — NO
iteration-limit grind, NO new stuck point, NOT closed. Per the rubric
the correction is wrong-or-incomplete.

Verdict: M1 NOT fixed and NOT fixable by association correction. No
`P'`/`Q'` instantiation bridges a 6-vs-7 element-count mismatch with
residue plus a bare-O subtrahend: the `__u2_newp` program's computed
output shape contradicts its effect's `[V2,P2,U2]` promise, and `Q'`
is prover-path-dependent (effect-application ⇒ left-nested,
execution ⇒ right-nested). The true blocker is program-vs-effect
divergence at `__u2_newp`, which belongs to M2 (slot-scoped hbody
contracts pinning the boundary to a stated shape), not
guess-tweaking. Park stands; next point is M2 as anticipated.
(Harness note, out of scope: the `metaacc` arm in `mkfast.py` emits
invalid syntax — placeholder/`else` parse errors, never ran; not
touched.)

### M2 design — slot-scoped hbody contracts (2026-12-05, pre-probe)

Mechanism (already in-prover): `FbmVerify.tryAutoCallee` skips
metavariable programs (`Spec ?body`, `Prover.lean`, guard 1), so
every `Tok.eval`-head inner goal `Spec ?body R S` can only close by
`atomicAssumption` against a LOCAL hyp; global `*_effect` theorems
are invisible to it. The `(B) SPIKE` in `atomicAssumption`
instantiates `∀`-contracts with fresh metas (data binders only,
`Spec`/`SpecExact` body — `ih` stays on its guarded path), so a
general contract both grounds `?body` and assigns `S`/`defs'` in
one unification. No prover change is needed for the mechanism —
only the contracts, supplied as local `have`s before `fbm_verify`
(the 1.3 macro lift emits exactly these; the probe hand-writes
them).

Contract shape (one per dip/dig inner-eval body, `∀`-frame
so the unifier computes the dispatch stack below the inputs):

- `h_newq : ∀ (P0 Q0 O0 V0 : Int) (rest0 : Stack),
  Spec (atan__shared__newq__stackProg lit0 lit1)
    (pre `V0 :: O0 :: Q0 :: P0 :: rest0`)
  (post stated `[V0] ++ [((Q0 * O0) * V0)] ++ [O0] ++ [Q0] ++ [P0] ++ rest0)`
  justified by `exact atan__shared__newq__stack_effect` (nested
  mappings Lit0/Lit1 are consistent with the effect's
  requirements — checked verbatim against the `__tail_loop`
  `with` items). Pins the newq boundary R-prefix to
  `V::O::Q::P` and S to the stated left-nested Q2.
- `h_u2p : ∀ (P0 Q0 O0 V20 P2 : Int) (rest0 : Stack),
  Spec (_x5f__u2__newpProg lit3 lit4 lit5 lit6 lit7 lit8)
    (pre `V20 :: O0 :: Q0 :: P0 :: U20 :: rest0`)
  (post stated `V20 :: P2 :: U20 :: rest0`, P2 caller-chosen —
  the effect ∀-binds it)
  justified by `exact _x5f__u2__newp_effect` **iff** the nested
  hlookup set satisfies the effect's requirements. PREDICTED
  BLOCKER (read off the `__tail_loop` `with` items before
  running): the effect applied at `l0:=lit3` requires
  `lookup lit4 = [push lit3, swap, qpush, eval, qpull]`, but
  `hlookupLit4` states `[push lit0, …]` with `lit0 → dup2Prog`
  versus `lit3 → overProg` — distinct progs force
  `lit0 ≠ lit3`, so the requirement is unsatisfiable at the
  nested site. If the probe confirms this (`exact` fails;
  nested-execution dump differs from standalone), no
  probe-side contract can pin `__u2_newp`'s boundary to
  `[V2,P2,U2]` — that needs an emitter/`.ffp` fix (out of
  scope: no `Fbm/`, `emitter.py`, or `.ffp` changes in this
  prompt), and M2 stops there with the mechanism validated
  (newq grounds) but the fix blocked.

Attach points: local `have`s in the recursive arm before
`fbm_verify [_x5f__tail__loopProg, h_newq, h_u2p?, ih_call, ih]`.
Expected probe read: newq `?S` grounded (fewer unassigned
midpoint metas than `goals150.txt`'s 8-goal core), remaining
stuck = `__u2_newp` boundary + call-site R mismatch (NOT M3).
A 200k-heartbeat burn means the contracts mis-fire — re-examine
before proceeding. Success bar for M2-fixed: midpoints grounded,
call-site hbody fires, probe closes or reaches a NEW named stuck
point (expected M3 — oriented step-pair emission).

### M2 result — NOT fixed, blocked upstream (2026-12-05)

Probe harness `/tmp/m2probe.py` (all runs stock prover except
cap-60 fast reads; cap reverted, `Fbm` rebuilt at 512, `git diff`
clean under `lean-proof/Fbm/`). Four decisive reads:

1. `b_newq_ok` — generic `∀`-frame newq contract
  (`Spec (newqProg l0 l1)`, R-prefix `V::O::Q::P`, S stated
  left-nested) proven by `exact newq_effect`: ELABORATES CLEAN.
  The mechanism works — `atomicAssumption`'s `(B) SPIKE`
  accepts the shape.
2. `b_u2p_exact` — same attempt for nested `__u2_newp`
  (`exact _x5f__u2__newp_effect … lit3 … lit8 hlookupLit3 …`):
  TYPE ERROR (verbatim): `hlookupLit4` has
  `lookup defs lit4 = some [Tok.push lit0, …]` but
  `some [Tok.push lit3, …]` is expected. The nested hlookup
  set is INCONSISTENT with the effect's requirements
  (`lit0 → dup2Prog` vs `lit3 → overProg` forces `lit0 ≠ lit3`),
  so the effect is inapplicable at the nested site — not a
  guess problem, a keying problem. (A second mismatch of the
  same kind waits behind it at `hlookupLit7`, same `lit0`/`lit3`
  pattern.)
3. `nested_false` (nested hlookups verbatim + `lit0x → dup2Prog`
  standing in for the foreign key, false post): the nested
  program EXECUTES to an 8-stack
  `V2 :: (Q*V2-P) :: O :: P :: O :: U2 :: P :: U2 :: rest`
  (bare-P subtrahend) — a THIRD shape alongside the standalone
  6-stack (`Q*V2-O`, bare-O) and the effect's 3-shape
  `[V2,P2,U2]`. Without `lit0x`'s hlookup the same probe
  strands even earlier on `Spec ?hbody.hbody.body` with post
  `lit0x :: qq` (ungroundable foreign key).
4. `c_arm` (full recursive arm + `h_newq` in deps, cap 60):
  fast iteration-limit stop (8 goals, NO burn). First goal is
  now `Spec slipProg` with pre
  `(Q*ODD)*V2 :: lit9 :: V2 :: ODD :: …` — `h_newq` FIRED
  (stated left-nested Q2 in use at the newq boundary) and the
  stuck point moved EARLIER to the `__u2_newp` slip-eval
  (`lit9` still on stack, `?S`/`?defs'` persisting downstream,
  `ih_call` never firing). Named stuck point: the `__u2_newp`
  nested-quotation boundary — NOT M3.
  (`c2_arm`, attempting an execution-shaped 8-stack contract
  for the nested program, fails inside the have-proof at cap-60
  fuel — inconclusive on association detail, not retried: the
  verdict is already over-determined by read 2.)

Verdict: M2 mechanism VALIDATED (honest contracts ground
midpoints — newq proves it) but M2 NOT FIXED: no probe-side
contract can pin `__u2_newp`'s boundary to `[V2,P2,U2]`.
Pinning needs the nested quotation keys to satisfy the effect
(an emitter/`.ffp` fix: `Lit4`/`Lit7` bodies must key on `lit3`,
or the `__u2_newp` annotation must state the nested shape) —
out of scope for this prompt (no `Fbm/`, `emitter.py`, `.ffp`
changes; no macro lift). Per the prompt's STOP condition this
is recorded as requiring a larger change, not forced. Park
stands; the named next is a NEW task (fix nested `__u2_newp`
quotation keying), not M3 — M3 (oriented step-pair emission)
remains queued behind it.

### Nested quotation keying — determination: emitter-only fix (2026-12-05, pre-implementation)

Traced the generated Lean (`emitter.py` on the flattened
`atan-core.ffp`) and the inliner by hand. The `lit0`/`lit3`
mismatch is produced entirely inside `_inline_tokens`
(`emitter.py`): when a literal's inner token list is hoisted
into the outer word's flat lit namespace, only the TOP-LEVEL
`body_prog` `("lit", k)` tokens are rebased (`base + t[1]`);
`("lit", k)` references BURIED one level deeper — inside an
entry of the hoisted `body_lits` block (e.g. the dip-eval
`push` of `[* *]` inside the `[dig [* *] dip]` body) — keep
their inner-namespace index. They are correct only when the
hoist base is 0 (single-nesting-first-literal coincidence:
`newq`, `over3`, `seed_taylor`, `mul2pairs` all hoist at
base 0, so the whole suite is green despite the bug).
`__u2_newp`'s big literal hoists at base 3, so its `lit4`
body renders `push lit0` (the `over` key) where true ff
execution pushes the `[* *]` key (`lit3`); `__tail_loop`
hoists the same raws at base 6, so nested `lit7` renders
`push lit0` (the `dup2` key) where the callee effect requires
`push lit6`, and nested `lit4` (`[over]`-dip wrapper) is
correct only by the top-level-remap path. The `.ffp`
annotation needs NO change: `__u2_newp`'s stated effect is
fine, and the `with`-clause hlookup bodies are generated, not
written. Determination: fix belongs in `emitter.py` ONLY —
rebase buried refs uniformly by the hoist base in BOTH
hoisting branches (literal branch and defined-word-inline
branch). The rebase is uniform because each recursion starts
from a fresh local `lits` list, so every `("lit", j)` in the
hoisted block indexes the block (`0..m-1`) and lands at
`base+j`; `("call", _)`/prims/ints are untouched, and
`comp_prog_lean` counting is unaffected. Predicted blast
radius: `__u2_newp` standalone `hlookupLit4` (`push lit0` →
`push lit3`) and `__tail_loop` nested `lit7` (`push lit0` →
`push lit6`) change; all base-0 words emit byte-identical
output; proved words with depth-2 nesting at base > 0 (if
any — `loop`/`count`/`range` family to be checked by diff)
re-emit with truer hlookups and must still close in the gate.
If the gate fails, revert — do not widen.

### Nested quotation keying — result: FIXED, M2 unblocked (2026-12-05)

Implemented `_rebase_lit_block` in `_inline_tokens`
(`lean-proof/emitter.py`, both hoisting branches); emitter-only,
no `.ffp` change (the `__u2_newp` effect text was never wrong —
only the generated `with`-clause bodies). Observed blast radius
on the flattened `atan-core.ffp`: exactly the four predicted
lines change (`__u2_newp` `hlookupLit4` `push lit0` → `push lit3`;
`__tail_loop` nested `lit4` `push lit0` → `push lit3`, `lit7`
`push lit0` → `push lit6`, `lit8` `push lit4` → `push lit7` —
the last two were latent: `lit8`'s top-level remap happened to
coincide pre-fix). Everything else byte-identical.

Verification (`/tmp/m2probe_fixed.py` on the fixed emission;
stock 512 prover unless noted):

- (3a) `b_u2p_exact` — `exact _x5f__u2__newp_effect` at the nested
  site (all six nested hlookups, `lit3..lit8`): ELABORATES CLEAN
  (~22s, linter hints only). The `lit0`/`lit3` mismatch at
  `hlookupLit4` is gone; `hlookupLit7` is consistent too. The
  `__u2_newp` boundary is now pinnable to `[V2,P2,U2]` probe-side.
- `nested_false` (fixed keys, false post): the nested program now
  EXECUTES to `(Q*V2 - P*(O*U2)) :: U2 :: rest` (queue `V2 :: qq`
  mid-dip) — right-nested `P*(O*U2)`, i.e. the step-lemma shape
  `(q*v2) - (p*(odd*u2))`. Note: this revises M1's reading — the
  standalone 6-stack with bare-O subtrahend was an artifact of the
  miscompiled keys (dip evaluated the `over` body instead of
  `[* *]`), not the program's true semantics.
- (3b) `c_arm` (fixed `TAIL_LITS` + `h_newq`, cap 60): fast
  iteration-limit stop, 8 goals, NO burn — same `Spec slipProg`
  core as M2's run (`(Q*ODD)*V2 :: lit9 :: …`, `?S` persists).
  `c3_arm` (adds effect-shaped `h_u2p` by `exact`, which elaborates):
  same 8-goal core — `h_u2p` never fires because the strand sits
  one level up at the dipd-slip wrapper. At stock 512, `c3_arm`
  heartbeat-burns (nested-`simp` + tactic-execution + `whnf`
  200k timeouts) — the SAME signature as M1's pre-fix full-arm
  burn, i.e. downstream WF-unfold (`tailP`/`tailQ`) + call-site
  thrash, not keying. Per the prompt rubric the burn was
  re-examined: keying-specific checks pass, so the fix stands and
  the burn names the next blocker, not a fix defect.
- (3c) Full gate: `Files=21, Tests=1603, Result: PASS`
  (78s wall); `pins/pins.py`: `PINS OK`. No proved word regressed.

Verdict: keying FIXED; M2 UNBLOCKED (boundary pins via `exact`
effect). The probe does NOT close. New named stuck point (NOT
more keying): the dipd-slip wrapper eval — `Spec slipProg` with
`?S`/`?defs'` unassigned, `lit9` still on the stack, `ih_call`
never fires — then the downstream call-site R. Next is M3
(oriented step-pair emission), queued behind nothing now.
Park stands for 1.1 until the arm closes.

### M3 design — re-associated guess + oriented step-pairs (2026-12-05, pre-probe)

Re-association (recorded BEFORE implementing step-pairs, per prompt):
the keying fix revised M1's reading — nested `__u2_newp` now EXECUTES
to `(Q*V2 - P*(O*U2)) :: U2 :: rest` (right-nested `P*(O*U2)`), which
is exactly the `tailP_step`/`tailQ_step` RHS shape
(`(q*v2) - (p*(odd*u2))`, `(q*(odd*v2))` in `tl_gen.lean`/`atancore.fixed.lean`).
The old guess `P' = ((Q*V2)-((P*ODD)*U2))`, `Q' = ((Q*ODD)*V2)`
(left-nested subtrahend, left-nested Q') was written pre-fix against
the bare-O miscompilation artifact and can never unify with either
the execution shape or the step-lemma RHS. Corrected guess:
`P' = (Q*V2) - (P*(ODD*U2))` (right-nested subtrahend),
`Q' = Q*(ODD*V2)` (right-nested) — syntactically identical to the
`tailP`/`tailQ` step RHS instantiation at `(u2,P,Q,ODD,V2)`.
Reasoning: the call-site `ih_call` pre must match BOTH the checker's
computed accumulator stacks AND the stated post after the oriented
step rewrite fires; only the right-nested form does both (left-nested
needs `ring`-normalization the unifier never performs at the call site).

Step-pair orientation (probe-level, no macro change): the recursive
arm hand-emits the stated-side instantiations
`rw [tailQ_step U2 P Q ODD V2 h, tailP_step U2 P Q ODD V2 h]` (side
condition `h : 0 < ODD` from the `if`) BEFORE `fbm_verify`, instead of
relying on the prover's bare-`rw` discovery (`tryArithUnfold` picks
the already-stepped `tailP (ODD-2)` occurrence and demands unprovable
`0 < ODD - 2`). Everything else in the probe stays identical to
`c3_arm` (fixed `TAIL_LITS`, `h_newq` + effect-shaped `h_u2p` by
`exact`, `ih_call` with ground measure, deps
`[_x5f__tail__loopProg, h_newq, h_u2p, ih_call, ih]`).
Expected: the stated post unfolds one step so the computed call-site
stacks unify with the corrected `ih_call` pre; the probe closes or
reaches a NEW named stuck point. A 200k heartbeat burn with the same
nested-simp/whnf signature means the step-pairs are wrong-or-incomplete
— re-examine guess + orientation, do not force.

### M3 result — NOT fixed, same strand (2026-12-05)

Probe harness `/tmp/m3probe.py` (patched copy of `m2probe_fixed.py`:
`ih_call` re-associated to `P' = ((Q*V2)-(P*(ODD*U2)))`,
`Q' = (Q*(ODD*V2))`; emissions `/tmp/m3_c3_rw.lean` = full `c3_arm` +
`rw [tailQ_step U2 P Q ODD V2 h, tailP_step U2 P Q ODD V2 h]` before
`fbm_verify`, `/tmp/m3_c3_norw.lean` = corrected guess without `rw`,
`/tmp/m3_c_rw.lean` = no-`h_u2p` variant with `rw`). The `rw` succeeds
(no `rw` error — the stated post carries exactly the
`tailQ U2 P Q ODD V2` / `tailP U2 P Q ODD V2` occurrences); stock 512
prover, cap-60 via temporary `List.range` edit, reverted afterward
(`git diff` clean under `lean-proof/Fbm/`).

- Cap 60: `m3_c3_rw`, `m3_c3_norw`, and `m3_c_rw` all stop at the
  IDENTICAL 8-goal `Spec slipProg` core
  (`(Q*ODD)*V2 :: lit9 :: V2 :: ODD :: …`, `?S`/`?defs'` unassigned,
  `ih_call` never firing) — neither the corrected guess nor the
  oriented `rw` moves the strand a single goal. No new stuck point.
- Stock 512 (`m3_c3_rw`, `/tmp/m3_stock.log`): deterministic 200k-
  heartbeat burn — `simp` nested-error `whnf` timeout at the
  recursive-arm `fbm_verify` (228:1210), cascading
  tactic-execution/whnf timeouts at the enclosing `ind` case (225:15)
  and theorem node (214:0). The SAME nested-simp/whnf signature as
  the pre-M3 `c3_arm` burn. The base arm still closes (no error at
  the `else` line 229).

Verdict: M3 NOT fixed, per the prompt's STOP rubric (no close, no
new stuck point, same burn — do not force a guess). The step-pair
orientation is DOWNSTREAM of the actual blockage: the strand sits one
level up at the dipd-slip wrapper eval, where `h_u2p` (exact-proven,
effect-shaped) never fires and the checker never descends to the
`__u2_newp` boundary — so neither the unfolded post nor the
right-nested `ih_call` pre ever gets to unify. Oriented emission
remains conceptually correct for the macro (task 1.4), but it cannot
be proven from this probe until the wrapper-eval grounding is fixed.
Park stands for 1.1; 1.2 still blocked. Named next is a NEW point
(dipd-slip wrapper midpoint grounding — e.g. a slot-scoped contract
for the `dipdProg lit9` slip-eval, or prover support that sees through
it), not the 1.4 macro lift.

## Risks / Trade-offs

- **Risk**: the doom-loop reproduces and resists pinning (genuine new
  proof machinery, not composition). → **Mitigation**: park with the
  precise missing lemma named, `__tail_loop` keeps a narrowed
  `@by-axiom` reason pointing at it; everything else in this change
  (by-2 arm, lifts) still lands if it proves for simpler shapes.
- **Risk**: the by-2 arm interacts with `branch` arm-filtering (the
  dead arm's conclusion unifies and walks a doomed path). → **Mitigation**:
  probe-first per arm with the countdown family's arm-filtered dep
  discipline; never list the dead arm.
- **Risk**: scope creep into `__parts`/wrappers once `__tail_loop`
  goes green. → **Mitigation**: hard gate — this change ends at the
  `__tail_loop` TAP `ok` + suite green; `__parts` is a follow-up
  change, not a stretch task.
