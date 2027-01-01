# Spec Delta

## ADDED Requirements

### Requirement: Stack-form quotation slots emit a bound-rest body hypothesis

The system SHALL translate a stack-form quotation slot `[..R v1 .. vk -- ..S]` (bare output rest that is the statement's output rest) into a body hypothesis that binds the slot's named rests and quantifies only over the queue picture: `hbody : ∀ (qq0 : Stack), Spec B_body (fun st qu _ _ acts d => st = vk :: ... :: v1 :: R ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)`. The hypothesis SHALL NOT quantify over the input frame or the output stack, and SHALL be satisfiable by a concrete quotation body transforming the named input rest to the named output rest. Effect syntax SHALL be unchanged by this requirement. Value-form, functional, and list quotation slots SHALL keep their existing frame-polymorphic hypotheses.

#### Scenario: Frame-preserving caller composes through sip sealed

- **WHEN** `sip` (`..R A [..R A -- ..S] == ..S A`) is proved under sealing with its inferred allowance
- **THEN** the proof composes `over` and `slip` through their effect theorems, supplying `slip`'s body hypothesis from `sip`'s own bound-rest hypothesis, and does not unfold `slipProg`

#### Scenario: Value-form caller composes through bi sealed

- **WHEN** `bi` (`..R A [A -- C] [A -- D] == ..R C D`) or `bi2` is proved under sealing with its inferred allowance
- **THEN** the proof composes `sipd`/`dig`/`slip` (respectively `dip` and its literal body) through their effect theorems, instantiating the value-form body hypotheses at the bound rest, and does not unfold a sealed `Prog` definition

#### Scenario: Concrete quotation caller supplies the hypothesis

- **WHEN** a caller applies `dip` or `sip` to a concrete quotation whose body transforms the named input rest to the named output rest
- **THEN** the caller proof can supply the callee's body hypothesis from the concrete body's spec, because the hypothesis is satisfiable

#### Scenario: Second branch arm binds its own output rest

- **WHEN** the second `branch` effect (`..R F [..R -- ..S] [..R -- ..T] == ..T`) is emitted
- **THEN** its body hypothesis binds the output rest `T`, not a universally quantified stack

### Requirement: Branch effects are not auto-applied inside induction skeletons

The system SHALL NOT auto-apply `branch_effect_1` or `branch_effect_2` as callee candidates in `fbm_verify` while an induction hypothesis (`ih` or `ih_call`) is in the local context. Induction skeleton proofs SHALL keep the peeling path through `branch`/`choose`/`cond` with the skeleton-decided flag. Explicit dependency lists and hand-written proofs SHALL remain able to apply the branch effect theorems.

#### Scenario: Factorial induction still proves

- **WHEN** `!` in `ff/lib/math/num.ffp` is proved by its `@by-induction` skeleton after the bound-rest translation lands
- **THEN** the proof passes without committing branch composition inside the skeleton, instead of timing out on the recursive literal body

#### Scenario: Decided-flag branch caller outside induction still composes

- **WHEN** an ordinary (non-induction) caller composes `branch` at a decided flag under sealing
- **THEN** the branch effect theorem for the decided arm remains available as a callee candidate
