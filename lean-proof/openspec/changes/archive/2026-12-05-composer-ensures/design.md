# Design

## Context

Compose-shape probe `_prepare_runq_compose` (generate.py; `_emit_spec_compose` deleted Nov 29 2026 by `lean-effect-macro` vii): splits the program at each of two evals, each body becoming a `p1` in an `execQ_append` application, remainder as `p2`, nested. Body hypotheses are universally quantified over leftover input/oracle. Currently gates `where_text is not None → problem`. New work lands in the `fbm_effect` tail + `fbm_verify`, not in the deleted emitter. The induction-generalization park showed the rest works: explicit-measure motive, `ih_call`, base arm all close; only the witness-carrying recursive arm fails (composer doom-loop: `iteration limit, 13 goals`, unassigned `S`/`defs'` midpoint metas — the midpoints existentially bound by `ensures` have nowhere to go through `execQ_append`).

## Goals / Non-Goals

**Goals:** `ensures` witnesses bound per eval slot, threaded through the nested append; `__tail_loop` green via clause; parsed-equal TAP throughout.
**Non-Goals:** 3+-eval composer; arbitrary nesting (target is the `dip`-nested two-eval shape); statement-shape changes; `__parts`/wrappers (follow-ups).

## Decisions

- **Witnesses as slot-scoped existentials**: each quotation slot's `where`-equations become existentials bound at that slot's `p1`/`p2` boundary (same equational witness mechanism as straight-line `where`, but scoped per eval instead of per theorem). The nested append composes them outward; the outer theorem's `ensures` is the conjunction the final post already states.
- **Reuse the induction skeleton's explicit measure**: `__tail_loop` already has a working explicit-measure motive + base arm (landed, in-file). This change supplies only the missing recursive-arm crossing — no induction work.
- **Acceptance order**: `__tail_loop` (atan core) → atanh core explicitly after (same rule as before) → `__parts` as follow-up change, not here.
- **Transplant pattern again**: hand-write the witness threading for `__tail_loop`'s shape first (in `/tmp` probes), then generalize to the two-eval path. Same playbook as seq-split and countdown.

## Risks / Trade-offs

- **Risk**: midpoint metas (`S`, `defs'`) unassignable through nested appends — the observed doom-loop. → **Mitigation**: slot-scoped existentials pin each midpoint at its own boundary (the doom-loop came from unscoped midpoints with nowhere to unify); atomic rollback per split already bounds exploration.
- **Risk**: `dip`-nested bodies need deeper surgery than two-level append nesting. → **Mitigation**: probe-first (hand-write for `__tail_loop`'s exact shape); if the shape needs more than witness threading + existing append nesting, park with the precise missing lemma named.

## Probe result (2026-12-05, task 1.1 — CLOSES the composer half)

A two-eval compose word (`bi` body `sipd dig slip swap`, plus a
trailing `+` so the program actually computes the ensured value)
carrying `/* @effect probe_bi_ens: ..R A [A -- C] [A -- D] == ..R E
ensures E = C+D */` was run through the per-file pipeline
(`ff-preprocess.sh --pp node` + `emitter.py --stdin --prove-file` +
`check.py`): **TAP `ok`, zero code changes.** Mechanism:

- The emitter already substitutes equational `where`/`ensures` clauses
  into the output stack (`E := C+D`, so no `ensures` rides the macro
  declaration) and adds the peel guide `@by-proof (fbm_verify [prog])`
  (`_needs_peel_guide`: a `where`-eq substituted a compound term into
  the output).
- The macro's generic path accepts it: the two quotation bodies ride
  as `with` hypotheses (`hbodyB`/`hbodyC` over `QB`/`QC`), so the
  quotation-shape gate (`elabQuot`: "takes no ensures") never fires.
  The old `_prepare_runq_compose` "takes no where clause yet" refusal
  is gone with `generate.py` (deleted Nov 29 2026; `emitter.py` is the
  only generator).
- `fbm_verify` closes it: both bodies apply through the nested
  composition and the final arithmetic join (`D :: C :: R` vs
  `(C + D) :: R` shape) closes via the pure-goal closers. (An
  ill-formed variant without the trailing `+` — program pushes two
  values, effect claims one — correctly fails, decomposing through
  both evals and stalling only on the genuinely false join.)

Conclusion: the two-eval compose-with-`ensures` capability this change
proposed to build already works via the Nov 29 thin-generator
migration. The remaining `__tail_loop` acceptance is NOT a composer
gap: `__tail_loop` needs `@by-induction countdown by 2 on ODD`, which
does not exist (macro has no by-2 arm and rejects `@by-induction`
with quotation slots at `EffectMacro.lean:1130` and with `ensures` at
`:1132`; the by-2 skeleton was Python-only and died with
`generate.py`). That is induction-machinery work, moved to the
`tail-loop-induction` change. This change is closed unimplemented on
the composer half — correctly, since there was nothing to implement.
