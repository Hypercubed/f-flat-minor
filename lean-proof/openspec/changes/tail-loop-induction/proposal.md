# Proposal: tail-loop-induction

## Why

`__tail_loop` (`ff/lib/math/atan-core.ffp:69`) is the highest-yield
unproven word in the library: it unlocks `__parts` →
`_atan__core_scaled` → the `npi`/atan/log/`nexp` wrapper chains. It is
currently `@by-axiom` ("recursive-arm composer doom-loop; `tailP`/`tailQ`
models kept in `@lean` for resume").

The closed `composer-ensures` change (archived as
`archive/2026-12-05-composer-ensures/`) established by probe that the
composer half of this problem is already solved: a two-eval compose word
carrying `ensures` emits and proves end-to-end with zero code changes
(emitter substitutes the `where`-equations into the output stack with a
peel guide; the macro generic path accepts quotation bodies as `with`
hyps; `fbm_verify` closes it; TAP `ok`). The "takes no where clause yet"
refusal no longer exists in the code.

What blocks `__tail_loop` is induction machinery that does not exist.
Its accumulator models (`tailP`/`tailQ` in `atan-core.ffp`'s `@lean`
block, lines 19–26) recurse with `odd-2` under `termination_by
odd.toNat` — a countdown-by-2 on `ODD`. The macro has no by-2 induction
arm (existing patterns: `R.length`, `N - 1`, `N >> 1` only) and
additionally refuses the shape `__tail_loop` needs twice over:
`@by-induction` takes no quotation slots (`Fbm/EffectMacro.lean:1130`)
and takes no `ensures` (`:1132`); the old by-2 skeleton was Python-only
and died with `generate.py` (`:1349` parks tdiv countdown "on the
Python path", which no longer exists). That is three new macro features
plus debugging the recorded recursive-arm doom-loop (`iteration limit`,
13 goals, unassigned midpoint metas through the nested appends).

## What Changes

1. **By-2 countdown induction arm in the macro** (alongside the
   existing `R.length` / `N - 1` / `N >> 1` patterns): an
   explicit-motive skeleton for `@by-induction countdown by 2 on ODD`
   matching the `tailP`/`tailQ` recursion shape.
2. **Allow `@by-induction` with quotation slots** (lift the `:1130`
   refusal for the shapes the by-2 arm needs — `__tail_loop`'s
   recursive arm crosses `dip`-nested literal evals).
3. **Allow `@by-induction` with `ensures`** (lift the `:1132`
   refusal — the accumulator updates are stated as `ensures` on the
   queued state and must survive into the induction motive).
4. **Debug the recursive-arm doom-loop** (transplant pattern: hand-write
   the recursive-arm proof for `__tail_loop`'s exact shape in `/tmp`
   probes first, then generalize the reasoning into `fbm_verify`).
5. **Annotate `__tail_loop`** with its `ensures` + explicit-measure
   `@by-induction countdown by 2 on ODD` clause; TAP `ok`; document the
   by-2 rule in `HELP.md`; full suite green.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: countdown-by-2 induction skeleton;
  `@by-induction` support for quotation slots and `ensures`; doom-loop
  fix in the recursive-arm composition.

## Impact

- `lean-proof/Fbm/EffectMacro.lean` (by-2 arm; the two refusal lifts).
- `lean-proof/Fbm/Prover.lean` (recursive-arm composition support, as
  the hand-proof dictates — nothing preemptively).
- `ff/lib/math/atan-core.ffp` (`__tail_loop` effect: `ensures` +
  `@by-induction countdown by 2 on ODD`; `tailP`/`tailQ` models already
  in-file).
- `lean-proof/HELP.md` (by-2 induction rule + doom-loop boundary).
- Explicitly NOT in this change: the two-eval compose-with-`ensures`
  capability (already works — the `composer-ensures` probe result — and
  is not re-proved or re-documented here); `__parts`,
  `_atan__core_scaled`, and the wrapper chains (follow-ups, unlocked but
  unworked); atanh core (explicitly after atan core lands); 3+-eval
  composition; arbitrary nesting; Mathlib; release/publish steps.
