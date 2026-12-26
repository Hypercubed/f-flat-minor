# Spec Delta

## ADDED Requirements

### Requirement: Syntactic dep lists for division-countdown arms
The system SHALL emit a fixed dependency list for both arms of the division-countdown induction skeletons (`shr` / `X >> 1` and `tdiv` / `X / 10`), without computing or filtering the callee dependency list. The rule is syntactic: it assumes, without checking, that the body is written `[rec] [base] branch` with the guard true on recursion.

#### Scenario: ilog emits arm lemmas only
- **WHEN** `ilog` (`dup 10 >= [ 10 / ilog ++ ] [ drop 0 ] branch`, `@by-induction N / 10`) is emitted
- **THEN** its arms emit exactly the fixed lists, with no `ge`/`not`/`zero_`/`choose`/`rot`/`bury`/`swapd` entries:

  | case | emitted dep list |
  |---|---|
  | recursive arm (`by_cases` true: `1 < N` for `shr`, `10 ≤ N` for `tdiv`) | `[<word>Prog, branch_effect_1, ih_call, ih]` |
  | base arm (`by_cases` false) | `[<word>Prog, branch_effect_2]` |

#### Scenario: TAP unchanged
- **WHEN** `chomp test:lean` runs after the emission change
- **THEN** all 162 tests pass with TAP output identical to the pre-change run and `lake build` is clean

#### Scenario: Out-of-scope skeletons keep their dep list
- **WHEN** the by-2 countdown skeleton or the generic countdown fallback is emitted
- **THEN** it still receives `deps + hbodies`; this requirement makes no claim about those paths

## MODIFIED Requirements

### Requirement: Decoupling scope exclusions
The compose/computed-flag tails (`bi`, `bi2`, `or_else`, `and_also`), recursive parts (`_rec_prog_parts`, `_rec_fun_slot_items`), and the `_prepare_runq_cond` path consumed by `emit()` for `atan_shared_abs_pair` SHALL keep their `_prepare_*` routers unchanged; they are excluded from prepare-independent emission and owned by follow-ups. `ilog`'s dep chain stays untouched by decoupling; countdown arms are narrowed separately.

#### Scenario: Excluded families keep their prepare state
- **WHEN** the compose/cf tails, recursive parts, or the `atan_shared_abs_pair` path are emitted
- **THEN** they use their existing `_prepare_*` routers; this capability makes no claim about their decoupling

#### Scenario: Exclusions carry named owners
- **WHEN** an excluded family's decoupling is scheduled
- **THEN** it is owned by composer-ensures-adjacent or thin-generator direct work (compose/cf), `thin-generator` 1.3 (recursive parts), or `thin-generator` 1.2 (the `_prepare_runq_cond` router)
