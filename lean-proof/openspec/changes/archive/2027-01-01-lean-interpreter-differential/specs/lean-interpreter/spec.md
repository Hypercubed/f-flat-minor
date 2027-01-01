## ADDED Requirements

### Requirement: Executable runs ff token streams

The `fbm-interp` executable SHALL accept a preprocessed ff token stream from a file argument or stdin, parse it (definitions, quotations, symbol pushes, string literals, comments, directives) into the interpreter model, and execute it with `execQ`. It SHALL render the IO trace to stdout as the reference engine does (`putc` character, `putn` decimal, `.` bracketed stack line), report the outcome machine-readably on stderr (ok with final stack and queue, err, or exit with code), and exit with the program's exit code (0 on ok, nonzero on err or parse failure). Preprocessing `.ffp` source is out of scope: the existing TS preprocessor produces the token stream and is trusted and shared.

#### Scenario: Running a preprocessed suite

- **WHEN** a `.ffp` TAP suite is preprocessed by the node preprocessor and the output is piped to `fbm-interp`
- **THEN** the TAP output appears on stdout and the outcome line on stderr, with no prover involvement

#### Scenario: Exit and error outcomes

- **WHEN** the program executes `exit` with code n, or fails (stack underflow, division by zero, undefined word)
- **THEN** the outcome reports exit n or err respectively and the process exit code reflects it

### Requirement: TAP suites pass in the Lean interpreter

The gate SHALL pipe each TAP suite through the existing preprocessor shell script (`shell/ff-preprocess.sh`) into `fbm-interp` and require TAP pass (plan present, no non-TODO `not ok`, exit 0). The suites already pass on the reference TS engine; passing in the Lean interpreter is the model-fidelity verification. No output comparison and no embedded test corpus. Semantic mismatches SHALL be fixed in the model with regression cases in the TAP suites; divergences that remain (such as raw opcode identity) SHALL be documented exactly in the gate task.

#### Scenario: Model divergence caught

- **WHEN** the Lean model's semantics diverge from the TS engine on a suite in the corpus
- **THEN** the suite fails TAP in `fbm-interp` and the differential task fails naming the suite

#### Scenario: Gate covers fidelity

- **WHEN** `chomp test:lean` runs
- **THEN** the differential task runs as part of the gate with its suite count reported
