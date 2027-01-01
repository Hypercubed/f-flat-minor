# Spec Delta

## ADDED Requirements

### Requirement: Named proof blocks referenced from @by-proof
The system SHALL support named proof blocks — a `/* @proof NAME …tactic sequence… */` annotation defining a file-local, position-independent tactic sequence — referenced from an effect as `@by-proof NAME`, where the emitter splices the block's body into the effect theorem exactly as if it were written inline (same single-line collapse, parenthesization rules, binder context, and up-front rejection of `sorry` / `admit` / `axiom`), so a long proof lives in its own block and the `@effect` line stays short without any change to proof semantics.

#### Scenario: A long proof moved to a named block
- **WHEN** `__loop`'s strong-induction proof body is defined in a named proof block and its effect ends with `@by-proof NAME` naming that block
- **THEN** the effect is a single line, the generated theorem carries the same proof text as the inline form, and `__loop` proves with TAP `ok` and no `# ASSUMED`

#### Scenario: Inline @by-proof forms unchanged
- **WHEN** an `@effect` ends with `@by-proof fbm_verify`, an inline tactic sequence, or a parenthesised body whose stripped content is not a single identifier naming a defined proof block
- **THEN** the clause is treated as literal tactic text exactly as before this change, with identical generated Lean

#### Scenario: A block referenced by several effects
- **WHEN** two effects in the same file end with `@by-proof NAME` naming the same defined proof block
- **THEN** the block body is spliced into both effect theorems, each proving in its own binder context

### Requirement: Proof-block diagnostics
The system SHALL reject a duplicate proof-block definition in one file with an emitter error naming the block and both definition lines, SHALL report an unused proof block as a problem rather than letting dead proof text accumulate silently, and SHALL apply the forbidden-token check to block bodies at extraction so `sorry` / `admit` / `axiom` in a block is rejected up front.

#### Scenario: Duplicate block definition
- **WHEN** one file defines two proof blocks with the same name
- **THEN** the emitter errors, naming the block and both definition lines, and emits no theorem from the ambiguous name

#### Scenario: Unused block reported
- **WHEN** a proof block is defined in a file but no effect references it
- **THEN** the run reports it as a problem naming the block, rather than passing silently

#### Scenario: Unsafe token in a block body
- **WHEN** a proof block body contains `sorry`, `admit`, or `axiom`
- **THEN** the emitter rejects it up front at extraction, before any effect references the block
