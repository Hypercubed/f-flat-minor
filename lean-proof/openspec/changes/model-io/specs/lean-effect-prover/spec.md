# Spec Delta

## ADDED Requirements

### Requirement: getc with an input-stream model
The system SHALL provide a `getc` `@effect` with an input-stream model: `getc` consumes the head of the input stream (`In := List Int`) and pushes it, and on empty input (EOF) pushes 0, matching `step` in `Fbm/Interp.lean`. The effect SHALL follow the macro's existing `getc` requirements (`io` flag, empty input, single output, `ensures` range).

#### Scenario: Reading a character
- **WHEN** `getc` runs with a non-empty input stream `c :: inp`
- **THEN** the effect states it pushes `c` and consumes the head of the stream

#### Scenario: Reading at EOF
- **WHEN** `getc` runs with an empty input stream
- **THEN** the effect states it pushes 0

### Requirement: Trace/oracle threading through composition
The system SHALL thread the action trace (`List IOAction`) and the oracle (`Oracle := List Int`) through the `execQ_append` composition path, so a defined word that calls an IO primitive gets a provable effect stating its trace (actions appended) and oracle consumption (draws taken, in order). The emitter's IO refusal SHALL be lifted only for words whose trace/oracle is threaded; an unthreaded IO word SHALL still be refused as a clean problem.

#### Scenario: A defined word that prints
- **WHEN** a defined word calls `putc` and its trace/oracle is threaded through composition
- **THEN** the generator emits the word's effect stating its action trace, and `fbm_verify` closes it

#### Scenario: Unthreaded IO still refused
- **WHEN** a defined word uses an IO primitive but its trace/oracle is not threaded
- **THEN** the generator still reports a clean problem (the IO refusal is lifted per-word, not globally)

### Requirement: No change to the IOAction / Outcome model
The system SHALL NOT change the `IOAction` (`putc`/`putn`/`print`) or `Outcome` (`ok`/`err`/`exit`) model in this change; the trace/oracle threading SHALL use the same `In`, `Oracle`, and `List IOAction` the interpreter already threads through `step`/`exec`.

#### Scenario: Primitive IO effects unchanged
- **WHEN** the threaded composition runs over the existing primitive IO effects (`putc`, `putn`, `clock`, `rand`, `exit`)
- **THEN** their statements are unchanged, and the suite stays parsed-equal except the new `getc` theorem and the proving-example theorem
