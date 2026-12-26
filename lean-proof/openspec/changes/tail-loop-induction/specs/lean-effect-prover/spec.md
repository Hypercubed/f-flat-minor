# Spec Delta

## ADDED Requirements

### Requirement: Countdown-by-2 induction arm

The system SHALL provide a `@by-induction countdown by 2 on <measure>`
skeleton alongside the existing `R.length` / `N - 1` / `N >> 1`
patterns, with an explicit motive over the measure's `toNat`, no
nonneg premise, and arm-filtered dep lists (recursive arm carries the
branch true arm + `ih_call` + `ih`; base arm carries the branch false
arm).

#### Scenario: Tail loop proves via its by-2 clause

- **WHEN** `__tail_loop` carries `@by-induction countdown by 2 on ODD`
  with an `ensures` on its queued accumulator state
- **THEN** the generator emits the explicit-motive induction skeleton
  and `fbm_verify` closes both arms, so the word is no longer
  `@by-axiom` for the composer doom-loop

### Requirement: `@by-induction` accepts quotation slots where the by-2 arm needs them

The system SHALL lift the "`@by-induction` takes no quotation slots"
refusal for the shapes the by-2 arm crosses (a recursive arm through
`dip`-nested literal evals, as in `__tail_loop`), while keeping the
refusal for every other `@by-induction` pattern.

#### Scenario: By-2 induction through nested literal evals

- **WHEN** a by-2 recursive arm crosses `dip`-nested literal evals
- **THEN** the induction elaborates with the slot bodies available to
  the recursive arm, instead of refusing with "takes no quotation
  slots"

### Requirement: `@by-induction` accepts `ensures` for the by-2 arm

The system SHALL lift the "`@by-induction` takes no ensures" refusal
for the by-2 arm, threading the accumulator `ensures` into the
induction motive with witnesses substituted into the stacks (no
statement-shape change), while keeping the refusal for every other
`@by-induction` pattern.

#### Scenario: Accumulator ensures survive into the motive

- **WHEN** `__tail_loop`'s clause states accumulator updates as
  `ensures` on the queued state
- **THEN** the emitted motive carries the substituted accumulator
  equations and the recursive arm closes over them

### Requirement: Clean failure outside the by-2 shape preserved

The system SHALL still report a clean problem (naming the missing
pattern or the parking lemma) for recursion shapes outside the by-2 arm
and for `@by-induction` with slots/`ensures` on non-by-2 patterns,
rather than silently mis-elaborating.

#### Scenario: Non-by-2 recursion with slots

- **WHEN** a non-by-2 `@by-induction` pattern carries quotation slots
  or `ensures`
- **THEN** the macro still refuses with the existing clean error,
  and only the by-2 path elaborates
