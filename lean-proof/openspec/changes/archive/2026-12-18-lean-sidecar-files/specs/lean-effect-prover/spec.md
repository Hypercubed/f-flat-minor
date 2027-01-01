# Spec Delta

## ADDED Requirements

### Requirement: Sidecar Lean files paired by convention
The system SHALL support a sidecar Lean file for an `.ff` / `.ffp` file, discovered by naming convention as the `.lean` file with the same basename in the same directory (`foo.ffp` → `foo.lean`), with no directive in the ff file. When a sidecar exists, the generator SHALL emit an import of the sidecar module in the generated Lean header after the fixed `Fbm.*` imports, and the sidecar's top-level declarations (model definitions, helper lemmas, proof macros) SHALL resolve in effect statements and generated references under the same names they would have in an `@lean` block. The sidecar SHALL write its own imports and be checked as authored. Files where neither the target nor any flattened imported (or loaded) file has a sidecar SHALL generate byte-identical Lean to before this change, and `@lean` blocks SHALL remain supported unchanged, including coexisting with a sidecar in the same file.

#### Scenario: Pilot file with sidecar
- **WHEN** `cbrt.ffp`'s models, helpers, and proof macros live in `ff/lib/math/cbrt.lean` and `cbrt.ffp` contains no `@lean` block
- **THEN** the generated Lean imports the sidecar module, all four words prove with parsed-equal TAP and no `# ASSUMED` change, and no effect statement changes

#### Scenario: No sidecar, no change
- **WHEN** neither an ff file nor any of its flattened imported (or loaded) files has a same-basename `.lean` file beside it
- **THEN** its generated Lean is byte-identical to generation before this change

#### Scenario: Renaming one file of the pair
- **WHEN** an ff file is renamed without renaming its sidecar (or the reverse) and its effects reference sidecar names
- **THEN** generation or Lean checking fails loudly naming the unresolved name, rather than silently verifying against missing or wrong declarations

### Requirement: Sidecars of imported files
The system SHALL import, in dependency order and deduplicated, the sidecars of the target file and of every flattened imported file that has one, so model names referenced by imported words' asserted effect statements resolve in the generated file.

#### Scenario: Imported model name resolves
- **WHEN** `exp.ffp` imports a file whose asserted effects reference a model defined in that file's sidecar
- **THEN** the generated Lean for `exp.ffp` imports that sidecar module and the asserted statements elaborate

### Requirement: Sidecar safety checks and diagnostics
The system SHALL apply the existing forbidden-token check (`sorry` / `admit` / `axiom` rejected up front) to sidecar text before importing it, SHALL attribute sidecar compile errors to the sidecar file while failing that ff file's check, SHALL discover proof macros defined in sidecars for bare `@by-proof NAME` recognition, duplicate/unused diagnostics, and emission identically to `@lean`-defined macros, and SHALL reject a proof macro defined in both the `@lean` block and the sidecar of one file with an error naming both locations.

#### Scenario: Unsafe token in sidecar
- **WHEN** a sidecar file contains `sorry`, `admit`, or `axiom`
- **THEN** the generator rejects it up front naming the sidecar file, before any theorem is emitted

#### Scenario: Broken sidecar
- **WHEN** a sidecar file fails to compile
- **THEN** that ff file's check fails with the error attributed to the sidecar file, and no word from the ff file is reported proven against the broken sidecar

#### Scenario: Proof macro from sidecar
- **WHEN** an effect ends with bare `@by-proof NAME` and `NAME` is defined as a proof macro (`macro "NAME" : tactic => `(tactic| fbm_unscoped ( … ))`) in the file's sidecar
- **THEN** recognition, diagnostics, and emission behave exactly as for an `@lean`-defined proof macro, with body names resolving at the use site in the generated file

#### Scenario: Edited sidecar is rechecked
- **WHEN** a sidecar file is edited after a successful check and the ff file is checked again
- **THEN** the check uses the edited sidecar source, never a stale compiled artifact
