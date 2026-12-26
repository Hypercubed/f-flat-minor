# Spec Delta

## ADDED Requirements

### Requirement: Prepare-independent fbm_effect emission for migrated families
The system SHALL compute `fbm_effect` emission inputs (stacks, binders, `with`-items, literal codes/bodies, dispatch queues) from the parsed program on the uniform emission path for the five migrated families, with no reads of `_prepare_*`-computed flags for them. Shape routing for those families SHALL classify from the program tokens, not from `_prepare_*` state.

#### Scenario: Covered families emit without prepare state
- **WHEN** `quot` (eval/cons/?), `cond` (sort2/choose/abs/min/max/clamp/pick), `branch`, `between?`, or `runq` (slip/dip/dipd/run/sip/sipd) is emitted
- **THEN** its emission inputs come from the parsed program alone

#### Scenario: Deleting a decoupled prepare router
- **WHEN** `_prepare_runq`, `_prepare_runq_direct`, `_prepare_runq_between`, or `prepare_quot` is deleted
- **THEN** all `fbm_effect` emission continues byte-identical (nothing read the deleted state)

#### Scenario: Byte-identical decoupling
- **WHEN** each of the five families is decoupled
- **THEN** regenerated output is byte-identical and the suite stays green (refactoring, not migration)

### Requirement: Decoupling scope exclusions
The compose/computed-flag tails (`bi`, `bi2`, `or_else`, `and_also`), recursive parts (`_rec_prog_parts`, `_rec_fun_slot_items`), and the `_prepare_runq_cond` path consumed by `emit()` for `atan_shared_abs_pair` SHALL keep their `_prepare_*` routers unchanged; they are excluded from prepare-independent emission and owned by follow-ups. `ilog`'s dep chain SHALL remain untouched.

#### Scenario: Excluded families keep their prepare state
- **WHEN** the compose/cf tails, recursive parts, or the `atan_shared_abs_pair` path are emitted
- **THEN** they use their existing `_prepare_*` routers; this capability makes no claim about their decoupling

#### Scenario: Exclusions carry named owners
- **WHEN** an excluded family's decoupling is scheduled
- **THEN** it is owned by composer-ensures-adjacent or thin-generator direct work (compose/cf), `thin-generator` 1.3 (recursive parts), or `tdiv-countdown` (the cond router)
