# Spec Delta

## ADDED Requirements

### Requirement: F♭m tokenizer in Lean
The system SHALL provide a Lean tokenizer mapping F♭m source text to `Tok` programs and a `Defs` table, handling comments, spaceless arithmetic, and quotations, rejecting (cleanly) directives it does not execute.

#### Scenario: Tokenizing a factorial program
- **WHEN** the tokenizer reads the README factorial program
- **THEN** it produces the `readmeProg`/`readmeDefs` tables (verified equal by `#eval` comparison or `rfl`)

### Requirement: Executable F♭m driver
The system SHALL provide a CLI (`lake exe fbm -- file.ff`) that tokenizes, executes with computed fuel, and prints the outcome, matching reference-runtime output on supported programs.

#### Scenario: Running factorial
- **WHEN** `lake exe fbm` runs the README factorial program
- **THEN** stdout matches `ff-run`'s output for the same program (stack `[factNat 100]`, print action)

#### Scenario: Clean rejection of unsupported directives
- **WHEN** the input uses preprocessor directives beyond skip-or-reject (imports, macros)
- **THEN** the driver reports a clean error naming the directive and exits nonzero (no silent mis-execution)
