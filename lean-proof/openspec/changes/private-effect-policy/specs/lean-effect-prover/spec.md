# Spec Delta

## ADDED Requirements

### Requirement: Every definition states an effect; private proof is downstream-driven

Every definition SHALL state an `@effect`, always written and always elaborated; the contract is documentation and the composition interface. Proving a private (`_`/`__`) word's effect SHALL be optional and downstream-driven: it is discharged only when shown to help a downstream public definition, and otherwise admitted honestly. A private admission with no public consumer SHALL NOT be treated as debt requiring proof effort.

#### Scenario: Private helper admitted as documentation

- **WHEN** a private helper states an `@effect` admitted `@by-axiom` and no public proof needs its contract
- **THEN** the admission stands as documentation, is ledger-accounted, and no proof effort is required for it

#### Scenario: Private proof discharged on downstream evidence

- **WHEN** a public proof fails without a private helper's contract, showing the private proof helps downstream
- **THEN** discharging that private word is the preferred disposition

### Requirement: Admitted private theorems are never offered to callers

Emitter allowance inference SHALL NOT include an admitted (`@by-axiom`/`@by-shape`) private word's theorem in any caller's allowance. A caller SHALL unfold the private body under the same-file allowance or fail; no public word's proof term SHALL depend on a private admission. Surfaced dependence SHALL be dispositioned by discharging the private word, downgrading the public word to `@by-axiom` naming the private blocker, or restructuring; a downgrade is a newly explicit public admission with its own ledger entry while the private admission remains documented, so the ledger count may increase; that increase SHALL be accepted and distinguished from the pre-existing private dependence.

#### Scenario: Public word proves by unfolding

- **WHEN** a public word calls an admitted private helper in the same file and its proof closes by unfolding the helper body
- **THEN** the public proof passes with no dependence on the private admission

#### Scenario: Real dependence surfaced and labeled

- **WHEN** a public proof cannot close without an admitted private helper's contract, as with a recursive helper that cannot unfold as a proof strategy
- **THEN** the failure is reported and dispositioned by discharge, public downgrade naming the blocker, or restructure — never by silently composing through the admission

### Requirement: `@by-axiom` is the only full-statement admission spelling; `@by-shape` preserved

The system SHALL accept `@by-axiom` as the only full-statement admission spelling. `@assume` SHALL be rejected with a clear error naming `@by-axiom`, and SHALL NOT appear in ff/lib or EFFECT-GUIDE. `@by-shape` SHALL be preserved as a distinct admission, not an alias for `@by-axiom`: its statement keeps only stack shape, drops `requires`/`ensures` constraints, and keeps quotations opaque, for cases where the full statement cannot be expressed or elaborated. This change SHALL NOT remove or migrate `@by-shape`.

#### Scenario: `@assume` rejected

- **WHEN** an effect uses `@assume`
- **THEN** emission fails with a clean problem naming `@by-axiom` as the full-statement admission spelling

#### Scenario: `@by-shape` preserved distinctly

- **WHEN** an effect is admitted `@by-shape` because its full statement cannot be expressed or elaborated
- **THEN** the shape-only admission stands with constraints dropped and quotations opaque, unchanged by this policy

### Requirement: Public-word axiom taint is reported

The system SHALL provide a `#print axioms` taint report per public word, listing clean vs modulo-admissions with admission sets named. Acceptance of this change SHALL be verified by rerunning the report: no public word's proof term depends on a private admission. Clause counts SHALL NOT be accepted as evidence of proven-ness.

#### Scenario: Taint report verifies acceptance

- **WHEN** the taint report is rerun after the force-unfold rule and dispositions land
- **THEN** every public word is either clean or admitted on its own clause, with no dependence on a private admission

### Requirement: Admission ledger accounting covers public admissions

The headline admission ledger count and cap SHALL cover public admissions only. Private-word entries SHALL remain in `lean-proof/admissions.json` as documentation — justification and category SHALL stay machine-checked — but SHALL be excluded from the headline count, cap, and gate summary debt number; the private ledger count SHALL be reported separately, uncapped. Public words whose proof composes through still-admitted callees (public or private) SHALL be listed as proven-modulo entries with their admission set; the set SHALL be derived from proof-term axiom dependence (`#print axioms` closure or emitter equivalent), never hand-maintained. The public headline SHALL report three numbers: public admitted, public proven-modulo, public proven-clean.

#### Scenario: Proven-modulo entry derived from the proof term

- **WHEN** a public word proves but its axiom closure still reaches an admitted callee's effect axiom
- **THEN** the word is reported as public proven-modulo with that callee named in its admission set, counted assumed/conditional rather than clean proven

#### Scenario: Private documentation excluded from headline debt

- **WHEN** a private-word admission has no public consumer
- **THEN** its ledger entry stays machine-checked documentation, excluded from headline count, cap, and gate debt; the private count is reported separately and uncapped
