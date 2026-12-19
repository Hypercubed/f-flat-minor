# Proposal

## Why

A long word body is one opaque block: when its final `@effect` fails, the failure says "the effect is wrong somewhere in this 20-token body" and gives no hint where. A `@snapshot` comment inside the body splits it into checkable steps. Each snapshot is a claim about the stack *at that point* — a wrong snapshot fails on *that snapshot's* lemma, so you know the bug is in the segment *before* it, not somewhere in the whole word. The same chaining turns a proof too big for `rfl`/`simp` in one go into a chain of small ones.

The concept is already proved by hand: the prototype's `Snapshot.lean` (PLAN.md §2, §3.3) proves `rot_snapshot_bury` (after `bury`, the stack is `c a b`) by `rfl` with no axioms, and proves the final `rot` effect *through* it using the proved chaining lemma. This change makes the generator emit what was hand-written there.

`@snapshot` is not implemented today (verified: no `snapshot` support in `emitter.py`, `check.py`, or `Fbm/EffectMacro.lean`).

## What Changes

- Parse `@snapshot` comments inside a definition body; each one splits the body at that point.
- Emit one lemma per snapshot, named by position (`<word>_snapshot_1`, `<word>_snapshot_2`, …), each about the prefix up to that point, and chain them with `execQ_append` to prove the final `@effect`.
- Weak form first: primed variables (`guess'`) are fresh names — the snapshot says the stack is `[x, guess']` for *some* `guess'`. That catches shape errors (wrong number/order of values) and is provable by `rfl`/`simp`.
- Acceptance: the regenerated `Snapshot.lean` compiles clean, and a deliberately wrong snapshot fails naming that snapshot (not the final effect).
- Out of scope: `where` on `@snapshot` (the strong form; follow-up change), and `@given` / top-level snapshots (`given-top-level` change).

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: `@snapshot` lemmas inside definition bodies, chained with `execQ_append` to prove the final `@effect`.

## Impact

- `lean-proof/emitter.py` (parse `@snapshot` in definition bodies, split the body at each snapshot, emit one lemma per snapshot + the `execQ_append` chaining step to the final `@effect`).
- `lean-proof/Fbm/Prover.lean` (no change expected — `execQ_append` already exists and is the chaining lemma; if the snapshot shape needs a new lemma, that is named here as a follow-up, not smuggled in).
- `lean-proof/HELP.md` (`@snapshot` syntax, weak-form rule, lemma naming).
- Test file with a two-snapshot word (e.g. `rot` with a snapshot after `bury`), regenerating the prototype's `Snapshot.lean` by the generator instead of by hand.
- Follow-ups (not in this change): the strong form (`where` on `@snapshot`), `@given` / top-level snapshots.
