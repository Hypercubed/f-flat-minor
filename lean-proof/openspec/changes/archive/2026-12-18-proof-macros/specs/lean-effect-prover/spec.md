# Spec Delta

## ADDED Requirements

### Requirement: Proof macros referenced from @by-proof
The system SHALL support proof macros — Lean tactic macros defined in `@lean` blocks as `` macro "NAME" : tactic => `(tactic| fbm_unscoped ( …body… )) `` with no parameters, the body being proof text that refers to effect binders, literal names, the word's own `Prog` name, and callee effect theorems by plain name — referenced from an effect as bare `@by-proof NAME`, where the generator emits the bare macro invocation as the effect theorem's proof and `fbm_unscoped` strips macro scopes from the body's identifiers so they resolve in the theorem's context exactly as emitter-pasted text does today, so a long proof lives as a Lean definition and the `@effect` line stays short without any change to proof semantics.

#### Scenario: A long proof as a macro
- **WHEN** `nexp`'s proof body is defined as proof macro `nexp_proof` in an `@lean` block, body verbatim inside `fbm_unscoped`, and its effect ends with `@by-proof nexp_proof`
- **THEN** the generator emits the bare `nexp_proof` invocation, the body's plain names resolve to the theorem's binders and callee theorems, and `nexp` proves with TAP `ok` and no `# ASSUMED`

#### Scenario: Internal names behave as paste
- **WHEN** a proof-macro body introduces its own names (`have h := …`, `obtain ⟨rfl, h2⟩`, a `have h` shadowing a context hypothesis) and refers to them later in the body
- **THEN** the internal names match each other and shadow context names exactly as the same text pasted by the emitter does today

#### Scenario: Inline @by-proof forms unchanged
- **WHEN** an `@effect` ends with `@by-proof fbm_verify`, an inline tactic sequence, or a parenthesised body whose content does not name a defined proof macro
- **THEN** the clause is treated as literal tactic text exactly as before this change, with identical generated Lean

#### Scenario: Unknown name in a proof macro fails loudly
- **WHEN** a proof-macro body references a name that exists in neither the theorem's context nor the generated file's opens
- **THEN** Lean rejects the proof with an unknown-identifier error naming that name, and no theorem is produced for the effect

### Requirement: Proof-macro diagnostics
The system SHALL reject a duplicate proof-macro definition in one file with an emitter error naming the macro and both definition lines, SHALL report a defined-but-unused proof macro as a problem, and SHALL continue to reject `sorry` / `admit` / `axiom` in macro bodies via the existing `@lean` forbidden-token check.

#### Scenario: Duplicate proof macro
- **WHEN** one file defines proof macro `nexp_proof` twice
- **THEN** the emitter errors naming `nexp_proof` and both definition lines

#### Scenario: Unused proof macro
- **WHEN** a file defines a proof macro that no effect in the file references
- **THEN** the emitter reports it as a problem, as unused proof blocks are reported today

## REMOVED Requirements

### Requirement: Named proof blocks referenced from @by-proof
**Reason**: Replaced by proof macros (this change). All 15 existing `@proof` blocks are migrated to proof macros in `@lean` blocks, so ff files carry one fewer Lean-in-comments format and proof bodies become Lean definitions that the sidecar change can later move into `.lean` files unchanged.
**Migration**: Each `/* @proof NAME …body… */` block becomes `` macro "NAME" : tactic => `(tactic| fbm_unscoped ( …body… )) `` in the file's `@lean` block, body text unchanged (whitespace collapse only where a body's layout relied on the emitter's one-line collapse, as with `nexp_proof`); `@by-proof NAME` effect text is unchanged. A surviving `@proof` block is an emitter error pointing at the macro form.

### Requirement: Proof-block diagnostics
**Reason**: Superseded by proof-macro diagnostics (this change), which preserve the same guarantees — duplicate-definition errors, unused-definition reporting, up-front forbidden-token rejection — for the macro mechanism.
**Migration**: None for authors; diagnostics now name proof macros instead of proof blocks.
