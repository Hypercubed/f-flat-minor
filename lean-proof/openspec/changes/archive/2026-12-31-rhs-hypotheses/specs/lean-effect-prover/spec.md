## ADDED Requirements

### Requirement: Named RHS hypotheses and nameable bound objects

An `@effect` SHALL accept named hypotheses on the RHS: `requires hname : <Lean prop>` binds `hname` in the proof context for `@by-proof` bodies (`ensures` names the bound objects themselves; a hypothesis is a proof, not a proposition), while unnamed `requires` keeps the `hw` hypothesis; several `requires` clauses MAY appear. `requires`/`ensures` Lean text MAY reference the objects the theorem already binds — input slot body hypotheses (`hbody`, `hbodyB`, … as generated), slot codes/bodies and their lookup facts, `defs`, and named rests — and, for sequence or constructed-quotation outputs, the allocated code and body under the stable reserved names `out_code`/`out_body` (later outputs numbered), with author `ensures` elaborated inside the output-body existential so input/output body relations are statable. Bound-object clauses SHALL pass verbatim as Lean, never FF-translated. Referencing an unbound or reserved bound-object name SHALL be a clean emitter problem, never silent universal quantification. A named hypothesis SHALL be a caller obligation: composing through the callee either discharges it from context or fails naming the undischarged hypothesis, never silently assuming it. Helper lemmas named in `requires`/`ensures` text SHALL join the theorem's inferred sealing allowance.

#### Scenario: Ensures-side naming composes downstream

- **WHEN** a sequence-output word states an `ensures` over `out_body`/`out_code` and a caller composes through it
- **THEN** the word proves with the author ensures inside the output-body existential and the caller proves through the strengthened contract

#### Scenario: Requires-side hypothesis discharged by witness caller

- **WHEN** a word carries `requires hname : <prop over its inputs>` and a caller in context can prove the proposition
- **THEN** the caller composes through the callee discharging `hname`; a caller that cannot discharge it fails with the undischarged hypothesis named, and no proof silently assumes it

#### Scenario: Unbound bound-object name rejected

- **WHEN** `requires`/`ensures` references `hbodyC` on an effect with one slot, or `out_body` on an effect with no constructed output
- **THEN** the emitter reports a clean problem naming the unbound name and emits no theorem

### Requirement: Named-hypothesis vacuity guards

Ensures-side naming SHALL be the preferred direction, creating no caller obligation. A requires-side named hypothesis on a public word SHALL be gated by a satisfiability witness: the pins gate SHALL list every public named hypothesis beside the ledger headline and SHALL fail when one has no registered discharging witness caller, so a vacuous hypothesis cannot count as proven. A public named hypothesis SHALL reference at least one input-bound object and SHALL NOT reference output-only variables, `out_code`/`out_body`, or internal construction binders; such laundering forms SHALL be rejected with a clean problem. Named hypotheses on `+IO` effects SHALL be rejected while the IO trace is unmodeled. Private words MAY carry requires-side hypotheses as documentation under the force-unfold policy. Named hypotheses combined with `@by-shape`, the quotation primitives, `else ERROR`, or snapshots SHALL be clean emitter problems, never silently dropped.

#### Scenario: Vacuous public hypothesis without witness rejected

- **WHEN** a public word carries a requires-side named hypothesis no witness caller discharges
- **THEN** the pins gate fails naming the word and hypothesis, however satisfiable the proposition looks

#### Scenario: Laundering and draw hypotheses rejected

- **WHEN** a public named hypothesis mentions only outputs or internal construction, or a `+IO` word states a hypothesis over its draw
- **THEN** the emitter reports a clean problem naming the form and emits no theorem; the word stands admitted with its blocker named instead
