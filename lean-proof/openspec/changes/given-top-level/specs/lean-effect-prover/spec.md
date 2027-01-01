# Spec Delta

## ADDED Requirements

### Requirement: Concrete top-level snapshots
The system SHALL accept a snapshot on top-level code (outside any definition) when it is concrete (literals only), emitting a theorem with no binders, proved by `rfl`. A symbolic variable in a top-level snapshot with no binder in scope is a clean problem.

#### Scenario: Concrete snapshot in the middle of top-level code
- **WHEN** top-level code `1 2 3 rot /* @snapshot 3 2 1 */` is processed
- **THEN** the generator emits a binder-free theorem stating the stack is `3 2 1` at that point, proved by `rfl`

### Requirement: `@given` directive parsing and binder emission
The system SHALL parse `/* @given a b c : Int */` and `/* @given rest : Stack */` and emit them as the binder line for the snapshots and effects that follow, in the same form `@effect` produces its binders. `@given` produces no theorem of its own.

#### Scenario: Symbolic top-level snapshot under `@given`
- **WHEN** a file has `/* @given a b c : Int */` followed by top-level `a b c rot /* @snapshot c b a */`
- **THEN** the generator emits the snapshot theorem with binders `(a b c : Int)`

### Requirement: `@given` scope — whole-file from that point on
The system SHALL apply a `@given` to the snapshots and effects that follow it in the file, until a new `@given` replaces it (the Lean `variable` rule). A new `@given` mid-file re-binds the variables for what follows.

#### Scenario: `@given` changed mid-file
- **WHEN** a file declares `@given a b : Int`, then later declares `@given x y z : Int`
- **THEN** snapshots and effects after the second `@given` are bound by `(x y z : Int)`, not by `(a b : Int)`

### Requirement: Clean failure for unbound symbolic variables
The system SHALL report a clean problem (not a Lean error) when a top-level snapshot or effect uses a symbolic variable with no `@given` in scope.

#### Scenario: Symbolic snapshot with no `@given`
- **WHEN** top-level code carries `/* @snapshot c b a */` with no preceding `@given`
- **THEN** the generator reports a clean problem naming the unbound variables, rather than emitting a theorem Lean rejects
