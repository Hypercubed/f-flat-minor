# Spec Delta

## ADDED Requirements

### Requirement: Preprocessor preserves `.effect` lines
The system SHALL preserve `.effect` directive lines through preprocessing (a `case ".effect":` in the directive switch that returns the line unchanged), so they survive the way `/* @effect */` comments already do. The generator reads the PREPROCESSED text, so preservation is what makes `.effect` visible to it at all.

#### Scenario: `.effect` line survives preprocessing
- **WHEN** a file contains `.effect A B & == A&B` at column 0
- **THEN** the preprocessed output contains that line (not an empty line)

### Requirement: Generator parses `.effect` lines via the same `parse_effect`
The system SHALL parse `.effect` lines in `emitter.py` by extracting the body after `.effect ` and feeding it to the same `parse_effect` the `/* @effect */` comment syntax uses. There is no second parser and no divergent semantics.

#### Scenario: `.effect` line produces the same theorem as the comment form
- **WHEN** a word carries `.effect A B & == A&B` instead of `/* @effect A B & == A&B */`
- **THEN** the generator emits the same theorem (same statement, same proof attempt) as the comment form

### Requirement: Both syntaxes coexist during a transition
The system SHALL accept both `/* @effect */` comments and `.effect` lines in the same file, parsed the same way, with no flag day. The comment syntax stays valid unless and until the migration decision says otherwise.

#### Scenario: Mixed file
- **WHEN** a file mixes `/* @effect */` comments and `.effect` lines
- **THEN** both are parsed and both produce theorems

### Requirement: Column-0 constraint on `.effect`
The system SHALL treat `.effect` as a directive only at column 0; an indented `.effect` line is not a directive (unchanged preprocessor behavior — the preprocessor only treats a line starting with `.` as a directive).

#### Scenario: Indented `.effect` is not a directive
- **WHEN** a line reads `  .effect A B & == A&B` (indented)
- **THEN** it is not treated as an effect directive
