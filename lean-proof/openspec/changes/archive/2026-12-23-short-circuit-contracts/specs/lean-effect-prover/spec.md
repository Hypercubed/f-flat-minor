# Spec Delta

## ADDED Requirements

### Requirement: Short-circuit combinators state conditional evaluation via decided-arm effects

The system SHALL allow a short-circuit combinator to state conditional evaluation as split decided-arm effects: the decided arm (first flag determines the result) SHALL leave the unevaluated quotation untyped so that no body hypothesis is generated for it, imposing no contract on a body that never runs; the undecided arm SHALL carry the second quotation's body contract. For `or_else` the arms are `A [A -- B] Q == 1 requires B != 0` and `A [A -- B] [A -- C] == C requires B == 0`; for `and_also`, `A [A -- B] Q == 0 requires B == 0` and `A [A -- B] [A -- C] == C requires B != 0`. No new effect syntax is introduced.

#### Scenario: Caller with crashing second quotation composes

- **WHEN** a caller applies `or_else` with a first quotation whose flag is decided nonzero and a second quotation that crashes on the input
- **THEN** the caller proof composes through the decided arm without supplying any contract for the second body

#### Scenario: Evaluate-both rewrite cannot prove the decided arm

- **WHEN** a definition evaluates both quotations and combines the flags (e.g. `bi` then `or`)
- **THEN** it does not prove the decided-arm effect, because its execution errors on a crashing second body where the short-circuit definition returns the decided result

#### Scenario: Decided arms seal

- **WHEN** each `or_else`/`and_also` arm is proved under sealing with its inferred allowance
- **THEN** the proof composes `dip` and the matching `branch` arm through their effect theorems and does not unfold a sealed `Prog` definition

### Requirement: Sibling effect arms are selected by requires discharge

When several effect theorems for one definition are proof candidates (sibling arms), the prover SHALL commit only an arm whose `requires` is dischargeable from the local context, in both sealed allowance application and ambient auto-callee selection, rather than committing the first shape match and stranding side goals.

#### Scenario: Both branch arms in allowance

- **WHEN** a decided-arm proof's allowance lists both `branch_effect_1` and `branch_effect_2` and the context decides the flag
- **THEN** the prover applies the matching arm and does not strand a contradictory flag side goal

#### Scenario: Sibling arms ambiently

- **WHEN** `or_else` and `and_also` both carry split arms and `and_also` is proved ambiently with `or_else`'s arms in the environment
- **THEN** the ambient proof succeeds with verdicts unchanged
