# Proposal

## Why

Inside a definition, the `@effect` binds the variables. Outside a definition there is nothing doing that binding, so a snapshot or effect on top-level code is meaningless on its own: `/* @snapshot c a b */` after top-level `a b c rot` has no binder for `a`, `b`, `c`. Two cases need covering. The concrete case (the common one) is just literals and needs no binder at all — the generator checks it directly and Lean proves it by `rfl`. The symbolic case needs a binder, and the proposed directive mirrors Lean's own `variable` command: `/* @given a b c : Int */`, `/* @given rest : Stack */`, becoming the binder line exactly as `@effect` produces it.

`@given` is not implemented today (verified: no `@given` support in the emitter or checker).

This change settles the open scope decision (PLAN.md §7 item 1, still unanswered): whether `@given` applies whole-file from that point on (the proposal, matching Lean's `variable` rule) or only to the next snapshot/effect. That decision is recorded in the design below and confirmed as the first task, before any implementation.

## What Changes

- Concrete top-level snapshots first: literals only, no binder needed, a theorem with no binders, proved by `rfl`.
- Then `@given`: parse it, emit it as the binder line (Lean `variable` / explicit binders) for the snapshots and effects that follow, per the decided scope.
- Acceptance: a test file containing a concrete snapshot and a symbolic one both compile clean, and a `@given` changed mid-file correctly re-binds the variables for what follows.
- Out of scope: `@snapshot` inside definitions (`snapshot` change), and the `.effect` command syntax (`dot-effect` change).

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: top-level snapshots and effects, with `@given` binders for the symbolic case.

## Impact

- `lean-proof/emitter.py` (parse top-level snapshots/effects; parse `@given` and emit it as the binder line for what follows, per the decided scope).
- `lean-proof/HELP.md` (`@given` syntax, scope rule, concrete vs symbolic top-level snapshots).
- Test file with a concrete top-level snapshot and a symbolic one (a top-level program fragment in a `.ff` file).
- Follow-ups (not in this change): `@snapshot` inside definitions; the `.effect` command syntax.
