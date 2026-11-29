# Spec Delta

## ADDED Requirements

### Requirement: Prepare-independent fbm_effect emission
The system SHALL compute all `fbm_effect` emission inputs (stacks, binders, `with`-items, `cond_lean`/witness bridges) directly on the uniform emission path, with no reads of `_prepare_*`-computed flags.

#### Scenario: Deleting a prepare router
- **WHEN** a `_prepare_*` method is deleted after this change
- **THEN** all `fbm_effect` emission continues byte-identical (nothing read the deleted state)

#### Scenario: Byte-identical decoupling
- **WHEN** each emitter is decoupled
- **THEN** regenerated output is byte-identical and the suite stays green (refactoring, not migration)
