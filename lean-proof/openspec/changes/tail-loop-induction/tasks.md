# Tasks: tail-loop-induction

## 1. Induction machinery (acceptance: `__tail_loop` proves)

- [ ] 1.1 Probe-first: hand-write the recursive-arm induction proof for
  `__tail_loop`'s exact shape in `/tmp` probes (explicit by-2 motive
  over `ODD.toNat`, slot-scoped midpoints per eval boundary, `ih_call`
  with ground measure), confirming the doom-loop is beaten before any
  macro/prover change. Park with the precise missing lemma named if it
  is not.
  > Status 2026-12-05: PARKED — probe does not close (see
  > `design.md` "Probe result — 1.1 PARKED"). Base arm green;
  > recursive arm grinds (same 8 goals at 60 and 150 iterations,
  > heartbeat burn at 512). Missing, in order: (M1) true
  > checker-computed call-site accumulator shapes, (M2)
  > quote-boundary midpoint grounding (1.3 scope), (M3) oriented
  > step-pair emission. 1.2–1.6 and 2.1 blocked per the task.
  > M1 attempted 2026-12-05: dumps read (verbatim in `design.md` —
  > `__u2_newp` program computes a 6-stack with bare-O subtrahend,
  > contradicting its 3-shape effect; Q2 is prover-path-dependent).
  > Corrected guess (left-nested Q', left-nested-subtrahend P') still
  > heartbeat-burns (~14s, nested-simp/whnf 200k). M1 NOT fixed and
  > not fixable by association correction; park stands, next is M2.
  > M2 attempted 2026-12-05: mechanism validated but NOT fixed
  > (see `design.md` "M2 result"). Generic newq contract proves by
  > `exact` effect and fires in-arm (stated left-nested Q2 grounds
  > the newq boundary; stuck point moves to the `__u2_newp`
  > slip-eval, no burn). The `__u2_newp` boundary is ungroundable
  > probe-side: nested `exact` effect fails by type error
  > (`hlookupLit4` pushes `lit0`, `lit3` required), and nested
  > execution delivers a THIRD shape (8-stack, `Q*V2-P`). Needs an
  > emitter/`.ffp` nested-keying fix (new task, out of scope here);
  > NOT M3. Park stands.
  > Keying fix landed 2026-12-05 (emitter-only `_rebase_lit_block`;
  > no `.ffp` change): nested `exact` now elaborates clean, nested
  > execution delivers step-lemma-shaped `Q*V2-P*(O*U2)` (M1's bare-O
  > was a miskeying artifact), gate 21/1603 PASS, pins OK. M2
  > UNBLOCKED (boundary pinnable); arm still strands at the
  > dipd-slip wrapper (`Spec slipProg`, `?S` unassigned) — next is
  > M3, not more keying. Park stands for 1.1 until the arm closes.
  > M3 attempted 2026-12-05 (see `design.md` "M3 design" + "M3
  > result"): `ih_call` re-associated right-nested
  > (`P'=(Q*V2)-(P*(ODD*U2))`, `Q'=Q*(ODD*V2)`, step-lemma shape) and
  > oriented `rw [tailQ_step … h, tailP_step … h]` emitted probe-side
  > (`/tmp/m3probe.py`, `/tmp/m3_c3_rw.lean`). Cap-60 shows the
  > IDENTICAL 8-goal slipProg core with and without the `rw`; stock
  > 512 burns with the SAME nested-simp/whnf 200k signature (base arm
  > still closes). M3 NOT fixed — the strand is upstream at the
  > dipd-slip wrapper (`h_u2p` never fires), so step-pair orientation
  > is downstream of the blockage. STOP per rubric; park stands, 1.2
  > still blocked. Named next: wrapper-eval grounding (new point),
  > not the 1.4 macro lift.
- [ ] 1.2 Land the by-2 countdown arm in `Fbm/EffectMacro.lean`
  (`@by-induction countdown by 2 on ODD`), alongside the existing
  `R.length` / `N - 1` / `N >> 1` patterns, following the countdown
  family's explicit-motive + arm-filtered-dep discipline. No other
  pattern changes.
- [ ] 1.3 Lift the `@by-induction` quotation-slots refusal
  (`EffectMacro.lean:1130`) scoped to what the by-2 arm needs
  (`__tail_loop`'s recursive arm crosses `dip`-nested literal evals).
  Record any widening in `design.md` before generalizing.
- [ ] 1.4 Lift the `@by-induction` `ensures` refusal (`:1132`) scoped
  to the by-2 arm (accumulator updates ride as `ensures` on the queued
  state into the motive). Witnesses keep substituting into the stacks;
  no statement-shape change.
- [ ] 1.5 Annotate `__tail_loop` (`ff/lib/math/atan-core.ffp:69`) with
  its `ensures` + `@by-induction countdown by 2 on ODD` clause; TAP
  `ok`; `!`/`nck`/`ilb`/`ilog` unaffected. On success the "composer
  doom-loop" `@by-axiom` reason is gone.
- [ ] 1.6 Document the by-2 induction rule in `lean-proof/HELP.md`
  (motive shape, no-nonneg rule, arm dep lists, doom-loop boundary).

## 2. Regression

- [ ] 2.1 Full suite green (math + primitives + prelude), parsed-equal
  TAP except the new `__tail_loop` theorem. `__parts`,
  `_atan__core_scaled`, the wrapper chains, and atanh core explicitly
  out of scope (follow-ups).
