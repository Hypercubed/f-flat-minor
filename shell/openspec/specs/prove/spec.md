# prove Specification

## Purpose
Per-file Lean verification of F♭m effect annotations from any working directory via the unified `ff` entry point.

## Requirements

### Requirement: Prove single file from repo root
The system SHALL provide `ff prove <file.ff|file.ffp>` that verifies exactly that file's words and emits TAP on stdout.

#### Scenario: Prove primitives file
- **WHEN** user runs `ff prove ff/__tests__/primitives.test.ffp` from the repo root
- **THEN** the command exits 0 on success and stdout is pure TAP with one test per emitted theorem.

#### Scenario: Relative path outside lean-proof
- **WHEN** user runs `ff prove` with a repo-relative path while cwd is not `lean-proof/`
- **THEN** the file resolves and verifies without requiring cwd to be `lean-proof/`.

### Requirement: Preprocessor backend selection
The system SHALL support `--pp <backend>` with backends `go`, `deno`, `bun`, `node` and default `node`.

#### Scenario: Default backend
- **WHEN** user runs `ff prove <file>` without `--pp`
- **THEN** the file is flattened with the `node` preprocessor.

#### Scenario: Override backend
- **WHEN** user runs `ff prove --pp bun <file>`
- **THEN** the file is flattened with the `bun` preprocessor.

#### Scenario: Unknown backend
- **WHEN** user passes `--pp` with a value outside the supported set
- **THEN** the command fails with a usage error on stderr and non-zero exit.

### Requirement: TAP-only stdout contract
The system SHALL write only TAP version 13 to stdout; traces and diagnostics go to stderr.

#### Scenario: Tracing enabled
- **WHEN** tracing is enabled (default)
- **THEN** stdout contains only TAP lines and the `+ exec ...` trace lines appear on stderr.

#### Scenario: Quiet flag
- **WHEN** user passes `--quiet`
- **THEN** no trace lines are printed and stdout remains pure TAP.

### Requirement: Input validation
The system SHALL require exactly one existing `.ff` or `.ffp` file argument.

#### Scenario: Missing file
- **WHEN** user runs `ff prove` with no file or a nonexistent path
- **THEN** the command prints usage to stderr and exits non-zero.

#### Scenario: Wrong extension
- **WHEN** user passes a file without `.ff`/`.ffp` extension
- **THEN** the command prints usage to stderr and exits non-zero.
