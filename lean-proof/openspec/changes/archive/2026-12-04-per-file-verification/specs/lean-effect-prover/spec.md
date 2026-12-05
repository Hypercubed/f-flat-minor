# Spec Delta

## Purpose

Make the source file the unit of verification: the emitter proves
only the explicit file's words and asserts imported effects as
axioms, and `test:lean` runs `check` per source file, so each word
is proven exactly once per full run and imported words are not
re-verified.

## ADDED Requirements

### Requirement: File boundary marks in the preprocessor output
The system SHALL emit file boundary marks in the TypeScript
preprocessor's flattened output, marking where each source file's
inlined content begins, so downstream tools can tell which words
came from which source file.

#### Scenario: Flattening a file that imports another
- **WHEN** the preprocessor flattens `seq.ffp` (which imports
  `core.ff`)
- **THEN** the flattened output marks the boundary between the
  inlined `core.ff` content and the `seq.ffp` content

### Requirement: Per-file verification in the emitter
The system SHALL provide a prove-file mode in `emitter.py` that,
given an explicit file, uses the boundary marks to determine
which words are local to that file, emits Prog definitions for
all words in the flattened program, emits `fbm_effect` proof
theorems only for the local words, and emits imported words'
effects as Lean `axiom`s with the same name and statement the
theorem would have.

#### Scenario: Proving one file's words against imported contracts
- **WHEN** the emitter runs on `exp.ffp` (which imports `core.ff`)
  in prove-file mode
- **THEN** the generated Lean proves only `exp.ffp`'s words and
  asserts `core.ff`'s effects as axioms, and a word in `exp.ffp`
  that calls a core word proves using the core axiom

### Requirement: Every word classified
The system SHALL fail loudly if a word in the flattened program
is neither local to the explicit file nor imported, or if a word
in the explicit file does not appear in the flattened program.

#### Scenario: Unclassified word
- **WHEN** the emitter encounters a word it cannot classify
- **THEN** it exits non-zero with a message naming the word,
  rather than silently dropping or re-proving it

### Requirement: Proven-vs-assumed reporting
The system SHALL report, per `check.py` run, how many theorems
were proven and how many were assumed (imported effects asserted
as axioms).

#### Scenario: Single-file run
- **WHEN** `check.py` runs on one file that imports other files
- **THEN** its output states the proven and assumed counts, so
  the run's conditional nature is visible

### Requirement: Acyclic import graph
The system SHALL require the verified file set to be
topologically ordered (no import cycles), and SHALL treat a cycle
as a build error rather than a silent pass.

#### Scenario: Mutual import
- **WHEN** two files import each other
- **THEN** the pipeline fails with a cycle error instead of
  verifying either file against the other's assumed effects

### Requirement: test:lean pipeline shape
`test:lean` SHALL run `check` per source file (each `.ff`/`.ffp`
to verify), in dependency order, instead of one `prove` over the
flat suites. A dependency failure SHALL fail the whole
`test:lean`. The set of runs is the unit of trust: a single
file's check is conditional on its dependencies' checks passing.

#### Scenario: A dependency fails
- **WHEN** a file's own check fails
- **THEN** `test:lean` fails, and the files that import it do not
  run (they would only be assuming its effects)
