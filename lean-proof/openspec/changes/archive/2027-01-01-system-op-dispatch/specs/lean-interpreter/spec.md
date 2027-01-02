## ADDED Requirements

### Requirement: execQ system dispatch
`execQ` SHALL dispatch eval/call/cond system opcodes per the system-op-dispatch table before lookup; structural MARK/DEF/BRA/KET raw dispatch stays a documented divergence; undefined system opcodes err.

#### Scenario: System dispatch before lookup
- **WHEN** eval reaches a system opcode
- **THEN** the core word executes without a Defs lookup
