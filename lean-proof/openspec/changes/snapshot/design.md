# Design

## Context

PLAN.md §3.3 (decided 2026-11-17) specifies `@snapshot`: it appears inside the body, in order; each one splits the body at that point; the generator emits one lemma per snapshot, named by position, and chains them to prove the final `@effect`. The picture is the existing stack notation, unchanged: bottom-to-top, `...` for rest, `|` for queue state. No `==`, no word name — it is a claim about the stack *at that point*, not about a word.

The prototype's `Snapshot.lean` (PLAN.md §2) is the hand-written proof of concept: `rot_snapshot_bury` (after `bury`, stack is `c a b`) by `rfl`, no axioms; the final effect proved through it using the proved chaining lemma. The current codebase's chaining lemma is `execQ_append` (`lean-proof/Fbm/Prover.lean`), which runs `p1 ++ p2` as `p1` then `p2` on the result — the queue-aware successor of the prototype's `exec_append`.

## Goals / Non-Goals

**Goals:** `@snapshot` parsed in definition bodies; one lemma per snapshot, named by position; chaining via `execQ_append` to the final `@effect`; weak form first (primed variables as fresh names); a wrong snapshot fails naming that snapshot.
**Non-Goals:** the strong form (`where` on `@snapshot`); top-level snapshots / `@given`; any change to `@effect` itself; statement-shape changes.

## Decisions

- **Lemma naming by position**: `<word>_snapshot_1`, `<word>_snapshot_2`, … in body order (PLAN.md §7 item 3, position is the proposal — versus naming by the segment it follows). Position is stable under body edits that do not reorder the snapshots.
- **Chaining via `execQ_append`**: the existing Prover lemma, not a new one. Each snapshot lemma states the prefix program's result; the final `@effect` is proved by rewriting with the snapshot lemmas in order through `execQ_append` applications.
- **Weak form first**: primed variables are fresh names (existentials), so a snapshot catches shape errors and proves by `rfl`/`simp`. The strong form (`where` giving the relation, e.g. `guess' = (x / guess + guess) / 2`) is a follow-up, not here.
- **Failure attribution names the snapshot**: a wrong snapshot is a `not ok` on that snapshot's lemma, so the failure points at the segment *before* it — the same attribution rule as `@effect` failures (word name, file, line, which directive failed).

## Risks / Trade-offs

- **Risk**: the chaining step needs a lemma `execQ_append` does not already provide (e.g. a snapshot mid-quotation or across a queue boundary). → **Mitigation**: probe-first (hand-write the chaining for the `rot` two-snapshot shape in `/tmp`); if a new lemma is needed, name it precisely and park the generalization — do not smuggle a new Prover lemma into this change.
- **Risk**: snapshot lemmas duplicate work the final effect's proof already does, slowing the suite. → **Mitigation**: snapshots are opt-in per word (only words with `@snapshot` comments pay for them); the per-file gate measures the cost, and a slow snapshot is a reason to narrow the word, not to drop the feature.
