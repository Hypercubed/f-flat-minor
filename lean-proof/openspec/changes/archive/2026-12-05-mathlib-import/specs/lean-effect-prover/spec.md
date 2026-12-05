# Spec Delta

## ADDED Requirements

### Requirement: Mathlib v4.36.0 is a lake dependency

The system SHALL declare Mathlib v4.36.0 as a lake dependency (lean-proof/lakefile.toml require block, git https://github.com/leanprover-community/mathlib4.git, rev v4.36.0), fetched via lake exe cache get (prebuilt oleans), never built from source.

#### Scenario: Mathlib available via cache

- **WHEN** lake update and lake exe cache get run
- **THEN** lean-proof/.lake/packages/mathlib is present with prebuilt oleans and lean-proof/lake-manifest.json records mathlib v4.36.0

### Requirement: Real modules imported in the spec layer

The system SHALL import the Mathlib Real modules in lean-proof/Fbm/Arith.lean (Mathlib.Data.Real.Basic, Mathlib.Analysis.Complex.Exponential, Mathlib.Analysis.SpecialFunctions.Log.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan, Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic) so Real plus Real.exp / Real.log / Real.arctan / Real.pi are available to the spec layer.

#### Scenario: Real available to spec definitions

- **WHEN** Fbm/Arith.lean is elaborated
- **THEN** Real, Real.exp, Real.log, Real.arctan, and Real.pi resolve, with no definition or effect changed by this import

### Requirement: Fetched packages are not committed

The system SHALL list .lake/ in lean-proof/.gitignore so the fetched Mathlib packages and oleans are not committed.

#### Scenario: Clean tree without .lake

- **WHEN** git status runs after the import
- **THEN** .lake/ does not appear as an untracked or modified path

### Requirement: Dependency-only change

The system SHALL change no definitions and no effect annotations in this change; the 9 opaque transcendental functions stay opaque and all effects keep their form.

#### Scenario: No effect or definition drift

- **WHEN** the full 21-file gate runs
- **THEN** Tests=1603 with the same proven/assumed counts as before the import (140 proven, 1463 assumed), and pins pass
