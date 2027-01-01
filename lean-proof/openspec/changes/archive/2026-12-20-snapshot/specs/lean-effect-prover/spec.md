# Spec Delta

## ADDED Requirements

### Requirement: `@snapshot` assertions parse as local contracts in definition bodies

The system SHALL parse `@snapshot` comments inside a definition body as mid-body assertions with the grammar: optional name, stack picture in existing notation (bottom-to-top, framed rest markers), optional queue picture after `|`, optional `ensures` proposition, optional `decreases` expression, optional `@ruleset` clauses when the `sealed-definitions` change has landed (no `@unfolding` clause in the initial introduction), and optional single proof clause, in that fixed order. The picture SHALL carry no `==` and no word name. A snapshot outside a definition body, a malformed or out-of-order clause, a duplicate snapshot name, a witness name colliding with an effect binder, or an unbound name in the picture or `ensures` SHALL be a clean problem naming the word, file, and line.

#### Scenario: Named strong-form snapshot

- **WHEN** a body contains `/* @snapshot refined: x guess' ensures guess' = (x / guess + guess) / 2 */`
- **THEN** the generator records a snapshot named `refined` whose stack picture is `x guess'` and whose `ensures` fact relates the witness `guess'` to the already-bound `x` and `guess`

#### Scenario: Snapshot outside a definition

- **WHEN** top-level code carries a `@snapshot` comment
- **THEN** the generator reports a clean problem and emits no theorem for it

### Requirement: Snapshots are cut points with segment obligations

The system SHALL split a snapshotted body into segments at each snapshot and emit one obligation per segment per effect case: the first segment from the effect inputs and `requires` to the first snapshot, each middle segment from one snapshot to the next, and the final segment from the last snapshot to the effect outputs and `ensures`. Segment results SHALL compose through `Spec.seq` / `execQ_append` to prove the final `@effect` with its statement unchanged. The suffix segment proof SHALL start from the snapshot state without unfolding the prefix segment.

#### Scenario: `rot` proved through its snapshot

- **WHEN** `rot: bury /* @snapshot c a b */ swap ;` is processed under its `@effect`
- **THEN** the generator emits a `bury` segment obligation ending at stack `c a b`, a `swap` segment obligation starting from `c a b`, and composes them into the unchanged final `rot` effect theorem

#### Scenario: Two snapshots, three segments

- **WHEN** a word body carries two `@snapshot` comments
- **THEN** the generator emits three segment obligations in body order and composes all three into the final effect

### Requirement: Weak and strong assertion forms

The system SHALL treat primed variables (`guess'`) in a snapshot picture as fresh existential witnesses that become stable named values for the `ensures` clause and all later segments. Names already bound by the effect inputs or an earlier snapshot SHALL refer to the same values. A new unprimed unbound name SHALL be a clean problem. The weak form (picture only) SHALL assert stack and queue shape and order; the strong form SHALL additionally assert the `ensures` proposition, which later segments may use as a hypothesis.

#### Scenario: Shape error caught by a snapshot

- **WHEN** a snapshot claims a stack shape the preceding segment does not produce
- **THEN** that segment obligation fails, while a snapshot with the correct shape proves

#### Scenario: Strong-form fact carries the suffix

- **WHEN** a snapshot asserts `ensures 0 < guess'` and the following segment divides by `guess'`
- **THEN** the suffix segment proof may use the positivity fact without re-deriving it from the prefix

### Requirement: Per-segment proof ladder and default automation

The system SHALL prove a segment with no proof clause by default automation at plain-`@effect` strength (`fbm_verify` over direct-callee effect theorems with arithmetic and rewriting closers and snapshot facts as hypotheses). A snapshot SHALL accept `@by-proof`, `@by-induction`, `@by-axiom`, `@assume`, or `@by-shape` covering its segment with the same payload and justification rules as on `@effect`. When snapshots are present, a proof clause on the `@effect` SHALL cover only the final segment (final-segment rule, decided 2026-12-19), with no whole-word bypass; words without snapshots SHALL keep whole-word clause meaning. An admitted segment SHALL taint the composed final effect as assumed, with the segment named in the report.

#### Scenario: Segment hand proof stays local

- **WHEN** one segment of a snapshotted word carries `@by-proof` and the other segments carry no clause
- **THEN** the hand proof discharges only its segment and the remaining segments are proved by default automation

#### Scenario: Effect clause covers only the final segment

- **WHEN** a snapshotted word carries an `@effect` proof clause and earlier segments carry no clause
- **THEN** the clause discharges only the final segment, earlier segments are proved by their own routes, and an admitted `@effect` clause taints only the final segment

#### Scenario: Admitted segment taints the effect

- **WHEN** a snapshot carries `@by-axiom` with a justification and every other segment proves
- **THEN** the final effect is reported as assumed, naming the admitted segment, and the assumption is charged once in the proven/assumed counts

### Requirement: Placement semantics for branches, quotations, and recursion

The system SHALL give a snapshot the meaning that the assertion holds every time execution reaches that point, specialised by placement. A snapshot inside a conditional arm SHALL apply only on that path and its segment may use the branch fact; a snapshot after a merge SHALL be discharged on all paths. A snapshot inside a quotation executed by the enclosing segment SHALL apply on every evaluation of that quotation, including recursive entries. A snapshot inside a quotation constructed only as data, or inside a nested quotation whose execution the segment proof does not model, SHALL be a clean problem naming the placement.

#### Scenario: Branch-arm snapshot uses the branch fact

- **WHEN** a snapshot sits inside the nonzero arm of a conditional and asserts a fact that only holds when the flag is nonzero
- **THEN** the segment obligation for that arm may use the nonzero branch fact and the other arm is unaffected

#### Scenario: Data-quotation snapshot rejected

- **WHEN** a snapshot sits inside a quotation literal that the word only pushes as data
- **THEN** the generator reports a clean problem naming the unsupported placement and emits no segment obligation for it

### Requirement: `decreases` measures feed induction only

The system SHALL accept a `decreases` clause only in a recursive word, on a snapshot whose following segment contains a recursive call to the same word, with the measure expressed over values bound at that snapshot. The generated obligation SHALL require the measure to strictly decrease at the recursive call under the snapshot facts, for consumption by the existing `@by-induction` skeletons. A `decreases` clause in any other placement, or a measure the skeleton cannot consume, SHALL be a clean problem.

#### Scenario: Loop invariant with measure

- **WHEN** a recursive word carries a snapshot asserting its loop invariant with `decreases N` before the recursive call segment
- **THEN** the induction obligation includes showing the recursive call's measure is strictly below `N` under the invariant facts

#### Scenario: Misplaced decreases rejected

- **WHEN** a non-recursive word carries a snapshot with a `decreases` clause
- **THEN** the generator reports a clean problem naming the snapshot

### Requirement: Per-segment failure attribution and counting

The system SHALL report a failing segment against its ending snapshot (name or position), or against the final effect for the last segment, naming word, effect case where applicable, file, and line, with the residual goal stated in snapshot terms where names can be mapped back. Proven/assumed counting SHALL charge each admitted segment once, count the final effect as assumed when any segment is admitted, and SHALL NOT count segment obligations as separate proven words. Words without `@snapshot` comments SHALL emit and report exactly as before.

#### Scenario: Deliberately wrong snapshot

- **WHEN** a snapshot's claimed stack does not match the preceding segment's actual stack
- **THEN** the check reports `not ok` on that segment naming the snapshot, locating the bug in the segment before it rather than in the whole word

#### Scenario: Correct snapshot, failing suffix

- **WHEN** every snapshot holds but the final segment cannot reach the effect outputs
- **THEN** the failure is attributed to the final segment, locating the bug after the last snapshot
