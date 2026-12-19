# Proposal: lean-sidecar-files

## Why

ff files are getting big because Lean material accumulates inside them: `exp.ffp` gained 462 lines for `nexp` alone, `cbrt.ffp` 302 for `icbrt`, and `Fbm/Arith.lean` absorbs the overflow (+449 in PR #71), straining its shared-material-only rule. `@lean` blocks were meant as a break-glass fallback and have become required for every hard word. The direction decided 2026-12-17: ff files contain words and `@effect`s only, with models, helper lemmas, and proof macros in a real `.lean` file beside the ff file — editor support, ordinary Lean imports, no verbatim paste, no duplication collisions from flattening.

This change is step 2 of two. Step 1 (`proof-macros`) converts `@proof` blocks to tactic macros in `@lean` blocks, after which `@lean` content is only genuine Lean declarations and can move to a sidecar file unchanged. This change adds sidecar loading support and proves it on one pilot file. Removing `@lean` block support, and migrating every file's `@lean` content, are explicitly not in scope yet: `@lean` blocks keep working exactly as today, and files may adopt sidecars one at a time.

## What Changes

- **Convention pairing, no directive.** For `foo.ff` / `foo.ffp`, a sidecar is `foo.lean` in the same directory, if it exists. Nothing is written in the ff file to declare it — the pairing is visible from the directory listing, and the ff file keeps containing only words and `@effect`s. Renaming one file without the other fails loudly (proof macros and model names stop resolving), never silently.
- **Generator imports the sidecar.** When a sidecar exists, the generated Lean header gains an import of the sidecar module after the fixed `Fbm.*` imports. The sidecar is a real Lean file: it writes its own imports (`Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`, Mathlib, other sidecars) and declares models, helper lemmas, and proof macros at top level with the same names they had in `@lean` blocks, so effect text and generated references resolve unchanged.
- **Imported files' sidecars come too.** Under import flattening, asserted effects of imported words can reference model names from the imported file's sidecar, so the generated file imports the sidecars of the target file and of every flattened imported file that has one, in dependency order.
- **Proof-macro discovery reads sidecars.** The emitter's proof-macro scan (from `proof-macros`) reads the sidecar file's text in addition to `@lean` blocks, so bare `@by-proof NAME` recognition, duplicate/unused diagnostics, and emission work identically whether the macro lives in `@lean` or in the sidecar.
- **Same safety checks.** Sidecar text gets the existing forbidden-token check (`sorry` / `admit` / `axiom` rejected up front) before the generated file imports it, preserving the guarantee `@lean` blocks have today. A sidecar that fails to compile fails that ff file's check with the error attributed to the sidecar file.
- **Build integration.** Sidecars must be compiled and findable by the generated file's `lake env lean` run. The mechanism (a lake library target covering `ff/lib/**/*.lean`, or on-demand compilation by the checker into a build directory on the search path) is settled by a probe task before implementation commits to it; see design.md. Module names derive from the sidecar's path by convention, documented in HELP.md.
- **Pilot adoption: one file.** `cbrt.ffp` (self-contained, four proven words, proof macros from step 1) moves its `@lean` content into `ff/lib/math/cbrt.lean` and deletes the `@lean` block, proving the mechanism end to end with parsed-equal TAP. Every other file is untouched.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: sidecar `.lean` files paired by naming convention, imported by generated Lean, holding models, helper lemmas, and proof macros as real Lean declarations; `@lean` blocks unchanged and still supported.

## Impact

- `lean-proof/emitter.py` (sidecar discovery by convention; header import emission for target and flattened imported files; proof-macro scan extended to sidecar text; forbidden-token check on sidecar text).
- `lean-proof/check.py` and/or `lean-proof/lakefile.toml` (sidecar compilation and search-path integration, per the probe outcome); `lean-proof/chompfile.toml` only if the gate needs a sidecar build step.
- `ff/lib/math/cbrt.ffp` + new `ff/lib/math/cbrt.lean` (pilot adoption; no word-body or effect-statement changes).
- `lean-proof/HELP.md` and `lean-proof/EFFECT-GUIDE.md` (sidecar convention, module naming, what belongs in a sidecar vs `@lean` vs `Fbm/Arith.lean`, collision rules, migration recipe for future files).
- Sequencing: after `proof-macros` lands, on green `lean`. Single-purpose change; full `@lean` migration and eventual `@lean` removal are future changes decided separately.
- Out of scope (not in this change): removing or restricting `@lean` blocks; migrating any file other than the pilot; an import directive in ff files (convention only; a directive override can be added later if convention chafes); namespaces for sidecar declarations (top-level names, identical resolution to `@lean` era); sidecars for files outside `ff/lib`.
