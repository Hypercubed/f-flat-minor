# Tasks

## 1. Settle the `@given` scope decision

- [ ] 1.1 Confirm the scope decision recorded in the design (whole-file from that point on, reset by a new `@given` — the Lean `variable` rule) before any implementation. If the reviewer prefers the alternative (only the next snapshot/effect), record it here and adjust the tasks below.

## 2. Concrete top-level snapshots

- [ ] 2.1 Parse a snapshot on top-level code (outside any definition) and emit a theorem with no binders, proved by `rfl`. Literals only — a symbolic variable with no binder is a clean problem.
- [ ] 2.2 Test case: a top-level program fragment in a `.ff` file with a concrete snapshot (e.g. `1 2 3 rot /* @snapshot 3 2 1 */`); compiles clean.

## 3. `@given` parsing + binder emission

- [ ] 3.1 Parse `/* @given a b c : Int */` and `/* @given rest : Stack */` and emit them as the binder line for the snapshots and effects that follow, per the decided scope.
- [ ] 3.2 A new `@given` mid-file replaces the active binders for what follows; snapshots after it use the new variables.
- [ ] 3.3 Test case: the same test file with a symbolic top-level snapshot under a `@given` (e.g. `@given a b c : Int`, then `a b c rot /* @snapshot c b a */`); compiles clean.

## 4. Acceptance + docs

- [ ] 4.1 Both test cases compile clean, and a `@given` changed mid-file correctly re-binds the variables for what follows.
- [ ] 4.2 Document `@given` in HELP.md (syntax, scope rule, concrete vs symbolic top-level snapshots).

## 5. Regression

- [ ] 5.1 Full suite green (per-file gate + pins), parsed-equal TAP except the new top-level theorems. Words with `@effect` are unaffected.
