# Spec Delta

## ADDED Requirements

### Requirement: Dep-free countdown base arms
The system SHALL discharge tdiv-countdown guard goals (`N/10` decrease, nonneg preservation) in `fbm_verify` from `requires` plus caller-supplied `@lean` countdown lemmas, so countdown-recursive words prove without explicit dep lists.

#### Scenario: Proving ilog without deps
- **WHEN** `ilog` (`dup 10 >= [ 10 / ilog ++ ] [ drop 0 ] branch`) is proved with a dep-free `fbm_verify`
- **THEN** the base arm closes (guard discharged via the countdown hook) and TAP is byte-identical to the dep-list proof

#### Scenario: No regression on ilb
- **WHEN** the countdown hook lands
- **THEN** `ilb` (shr-countdown, already green) proves identically — the hook generalizes, not replaces
