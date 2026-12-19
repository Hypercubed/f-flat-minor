# Spec Delta

## ADDED Requirements

### Requirement: `@snapshot` parsing in definition bodies
The system SHALL parse `@snapshot` comments inside a definition body and split the body into segments at each snapshot, in order. The snapshot picture is the existing stack notation (bottom-to-top, `...` for rest, `|` for queue state); it carries no `==` and no word name. A snapshot outside a definition body is a clean problem.

#### Scenario: Snapshot after `bury` in `rot`
- **WHEN** `rot: bury /* @snapshot c a b */ swap ;` is processed
- **THEN** the generator splits the body at the snapshot, with `bury` as the prefix segment and `swap` as the remainder

### Requirement: One lemma per snapshot, named by position
The system SHALL emit one lemma per snapshot, named by position (`<word>_snapshot_1`, `<word>_snapshot_2`, … in body order), each stating the stack at that point for the prefix up to that snapshot.

#### Scenario: Two snapshots in one word
- **WHEN** a word body carries two `@snapshot` comments
- **THEN** the generator emits `<word>_snapshot_1` for the first prefix and `<word>_snapshot_2` for the second, in body order

### Requirement: Chaining snapshots to the final `@effect`
The system SHALL prove the final `@effect` by chaining the snapshot lemmas with `execQ_append`, rewriting with the snapshot lemmas in order. The final theorem's statement is unchanged.

#### Scenario: `rot` proved through its snapshot
- **WHEN** `rot` has a snapshot after `bury` and its final `@effect`
- **THEN** the generator emits `rot_snapshot_1` for the `bury` prefix and proves the final `rot` effect through it via `execQ_append`

### Requirement: Weak form — primed variables are fresh names
The system SHALL treat primed variables (`guess'`) in a snapshot as fresh names in the weak form: the snapshot says the stack is `[x, guess']` for *some* `guess'`, catching shape errors (wrong number/order of values) and proving by `rfl`/`simp`.

#### Scenario: Shape error caught by a snapshot
- **WHEN** a snapshot claims a stack shape the prefix does not produce
- **THEN** that snapshot's lemma fails (shape mismatch), while a snapshot with the correct shape proves

### Requirement: Failure attribution names the snapshot
The system SHALL report a wrong snapshot as a failure on that snapshot's lemma, naming the snapshot (word, file, line, which snapshot) — not as a failure of the final `@effect`.

#### Scenario: Deliberately wrong snapshot
- **WHEN** a snapshot's claimed stack does not match the prefix's actual stack
- **THEN** the check reports `not ok` on that snapshot's lemma, so the bug is located in the segment *before* it
