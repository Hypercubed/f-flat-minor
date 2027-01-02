# system-op-dispatch Specification

## Purpose
TBD - created by archiving change system-op-dispatch. Update Purpose after archive.
## Requirements
### Requirement: System-op dispatch in the Lean interpreter
The system SHALL dispatch `call`/`eval`/`cond` of system opcodes 0..255 to the fixed core-word table matching the TS runtime (`OpCodes`/`systemWords`), before any `Defs` lookup; code 0 SHALL dispatch nop definitionally.

#### Scenario: Raw opcode eval dispatches core word
- **WHEN** a program evals raw opcode 44 with operands on the stack
- **THEN** cons executes and allocates an anon quotation exactly as the TS engine (`1 2 44 eval .` prints the anon code)
- **WHEN** a program evals raw opcode 0
- **THEN** nop executes; no defs lookup occurs

### Requirement: User code space >= 256
Quotation/user codes SHALL be >= 256; `defs[i]` SHALL be the body of code `i + 256`; `cons` fresh code SHALL be `256 + defs.length`. `lookup defs code` SHALL return none below 256.

#### Scenario: Anon allocation identity
- **WHEN** cons allocates the first anon quotation
- **THEN** its code prints 256 as the TS engine does

### Requirement: Constructed-quotation body contract
Sequence-slot output ensures SHALL state `dispatchBody d' out_code = some out_body` (user-code lookup, code 0 = empty body), not `lookup`, so a constructed empty sequence (`stack` on an empty stack, code 0, nothing allocated) satisfies its contract.

#### Scenario: Empty stack capture
- **WHEN** `stack` runs on an empty stack
- **THEN** the output code is 0 and `dispatchBody` gives the empty body contract
