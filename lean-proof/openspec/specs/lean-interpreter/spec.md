# lean-interpreter Specification

## Purpose

Provides a standalone Lean 4 F♭m semantic interpreter module (`Fbm.Interp`) and Lake package so the F♭m execution model can be imported, built, and run independently of the effect prover.

## Requirements

### Requirement: Standalone interpreter module without prover dependencies
The system SHALL expose the pure F♭m interpreter (`Tok`, `Stack`, `In`, `Oracle`, `IOAction`, `Outcome`, integer/bitwise helpers, `step`, `exec`, `run`, `Defs`, `lookup`, `execQ`, and `runQ`) in `Fbm.Interp` with no dependency on prover lemmas or tactics.

#### Scenario: Importing Fbm.Interp alone
- **WHEN** a Lean 4 file imports `Fbm.Interp`
- **THEN** it compiles and can evaluate `run` and `runQ` without importing `Fbm.Prover` or any proof lemmas

### Requirement: Lake package build for interpreter and prover
The system SHALL provide a `lakefile.toml` (core Lean 4 only, no Mathlib) in `lean-proof/` that builds `Fbm.Interp` and `Fbm.Prover` as cached `.olean` modules.

#### Scenario: Building the Lake package
- **WHEN** `lake build` is run in `lean-proof/`
- **THEN** both `Fbm.Interp` and `Fbm.Prover` compile cleanly with zero errors and no Mathlib dependency

### Requirement: Standalone interpreter executable entrypoint
The system SHALL provide an executable target in `lean-proof/` that depends only on `Fbm.Interp` so the Lean F♭m interpreter can be invoked separately from the prover.

#### Scenario: Running the standalone interpreter target
- **WHEN** the standalone interpreter executable is built and run on a sample F♭m token sequence
- **THEN** it executes the program using `Fbm.Interp` and reports the resulting `Outcome` without invoking `Fbm.Prover`

### Requirement: Prover module imports interpreter and preserves existing checks
The system SHALL place proof infrastructure in `Fbm.Prover` (importing `Fbm.Interp`), and `generate.py` / `check.py` SHALL emit `import Fbm.Prover` and invoke Lean via the Lake environment rather than concatenating `preamble.lean`.

#### Scenario: Existing @effect suites pass after module split
- **WHEN** `chomp test:lean` is run in `lean-proof/` after the split
- **THEN** all existing `@effect` theorems in `ff/__tests__/primitives.test.ffp` and `ff/lib/core/core.ff` pass


### Requirement: Executable runs ff token streams

The `fbm-interp` executable SHALL accept a preprocessed ff token stream from a file argument or stdin, parse it (definitions, quotations, symbol pushes, string literals, comments, directives) into the interpreter model, and execute it with `execQ`. It SHALL render the IO trace to stdout as the reference engine does (`putc` character, `putn` decimal, `.` bracketed stack line), report the outcome machine-readably on stderr (ok with final stack and queue, err, or exit with code), and exit with the program's exit code (0 on ok, nonzero on err or parse failure). Preprocessing `.ffp` source is out of scope: the existing TS preprocessor produces the token stream and is trusted and shared.

#### Scenario: Running a preprocessed suite

- **WHEN** a `.ffp` TAP suite is preprocessed by the node preprocessor and the output is piped to `fbm-interp`
- **THEN** the TAP output appears on stdout and the outcome line on stderr, with no prover involvement

#### Scenario: Exit and error outcomes

- **WHEN** the program executes `exit` with code n, or fails (stack underflow, division by zero, undefined word)
- **THEN** the outcome reports exit n or err respectively and the process exit code reflects it

### Requirement: TAP suites pass in the Lean interpreter

The gate SHALL run each TAP suite in the Lean interpreter through the existing ff engine dispatch (`shell/ff-run.sh --run lean`, `prove --exec` like other engines' `test:tap`) and require TAP pass. The suites already pass on the reference TS engine; passing in the Lean interpreter is the model-fidelity verification. No output comparison and no embedded test corpus. Semantic mismatches SHALL be fixed in the model with regression cases in the TAP suites; divergences that remain (such as raw opcode identity) SHALL be documented exactly in the gate task.

#### Scenario: Model divergence caught

- **WHEN** the Lean model's semantics diverge from the TS engine on a suite in the corpus
- **THEN** the suite fails TAP in `fbm-interp` and the differential task fails naming the suite

#### Scenario: Gate covers fidelity

- **WHEN** `chomp test:lean` runs
- **THEN** the differential task runs as part of the gate with its suites reported

### Requirement: execQ system dispatch
`execQ` SHALL dispatch eval/call/cond system opcodes per the system-op-dispatch table before lookup; structural MARK/DEF/BRA/KET raw dispatch stays a documented divergence; undefined system opcodes err.

#### Scenario: System dispatch before lookup
- **WHEN** eval reaches a system opcode
- **THEN** the core word executes without a Defs lookup

