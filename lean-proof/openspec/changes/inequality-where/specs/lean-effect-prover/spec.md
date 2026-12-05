# Spec Delta

## ADDED Requirements

### Requirement: Inequality `where` clauses parsed and emitted
The system SHALL parse inequality `where` clauses (conjunctions of `<=` / `<` over output variables) in `emitter.py` and emit them as existential + property statements (`∃ vars, (where-prop) ∧ exec ... = some (...)`), the same statement shape as the equational case but with no witness to supply. Misuse (a `where` on an input variable or a non-output variable, an unconstrained output variable, a `where` with `ERROR`, `when` after `where`) SHALL remain a clean problem.

#### Scenario: `isqrt` stated as an inequality specification
- **WHEN** `isqrt`'s effect carries `where r^2 <= n ∧ n < (r+1)^2`
- **THEN** the generator emits `∃ r, (r^2 <= n ∧ n < (r+1)^2) ∧ exec ... = some (...)`, with no witness

#### Scenario: Inequality `where` misuse stays a clean problem
- **WHEN** a `where` clause names an input variable, or an output variable is left unconstrained
- **THEN** the generator reports a clean problem naming the misuse, rather than emitting a theorem

### Requirement: Statement-generation + human-proof-template flow
The system SHALL, when the tactic ladder cannot close an inequality-`where` proof, emit the statement in a clearly-marked template file (not as a checked theorem — never `sorry` as if it were a proof) and report "statement generated, proof needs a human".

#### Scenario: A proof the ladder cannot close
- **WHEN** the `gcd` inequality statement is generated and the ladder fails to close it
- **THEN** the statement lands in the clearly-marked template file, separated from checked theorems, and the run reports "statement generated, proof needs a human"

### Requirement: Concrete check for existential statements
The system SHALL concrete-check an inequality-`where` statement by running the program on concrete inputs, taking the actual output value as the existential witness, and checking the property holds for it.

#### Scenario: `isqrt` concrete-checked on TAP values
- **WHEN** the `isqrt` inequality statement is generated
- **THEN** its concrete check passes on the TAP test values (0, 1, 2, 3, 4, 25, 125348), with the actual program output as `r`
