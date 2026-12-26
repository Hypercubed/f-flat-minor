# Tasks

## 1. Probe: compilation mechanism

- [x] 1.1 Probe the lake-library route: add a scratch `lean_lib` covering `ff/lib/**/*.lean` (srcDir outside package root), build one dummy sidecar, confirm `lake env lean` on a generated-style temp file can import it, and record the module name the layout yields. Remove scratch configuration after the probe.
- [x] 1.2 Probe the on-demand route: compile a dummy sidecar with `lean` into `lean-proof/build/` under an explicit module name, confirm the generated file imports it via search path, and confirm edit-and-recheck picks up source changes (no stale-olean shadowing).
- [x] 1.3 Choose the mechanism against design D3's criteria, record the decision and evidence in `design.md`, and settle the module-naming convention. If neither route is acceptable, stop and report before implementing further.

## 2. Generator: sidecar discovery and import

- [x] 2.1 In `lean-proof/emitter.py`, discover sidecars by convention (`foo.ff` / `foo.ffp` → `foo.lean` beside it) for the target file and every flattened imported file; emit header imports after the fixed `Fbm.*` imports, dependency-ordered and deduplicated. Files without sidecars generate byte-identical Lean to today.
- [x] 2.2 Apply the forbidden-token check to sidecar text before import; a sidecar containing `sorry` / `admit` / `axiom` is rejected up front naming the sidecar file.
- [x] 2.3 Extend proof-macro discovery to sidecar text (same recognition rule as `@lean`); duplicate macro across `@lean` and sidecar of one file errors naming both locations; unused-macro reporting covers sidecar definitions.
- [x] 2.4 Wire the chosen compilation mechanism into `lean-proof/check.py` and/or `lean-proof/lakefile.toml` (and `chompfile.toml` only if the gate needs a build step), with compile errors attributed to the sidecar file and that ff file's check failing.
- [x] 2.5 Scratch tests: ff file with sidecar proves using a model and proof macro from the sidecar; imported file's sidecar names resolve in the target's generated file; forbidden token in sidecar rejected; broken sidecar fails with sidecar-attributed error; orphan sidecar behavior matches the documented D3 outcome; no-sidecar generation unchanged.

## 3. Pilot adoption: cbrt

- [x] 3.1 Create `ff/lib/math/cbrt.lean` with its own imports; move `cbrt.ffp`'s `@lean` content (models, helpers, proof macros) verbatim; delete the `@lean` block from `cbrt.ffp`. No word-body or effect-statement changes.
- [x] 3.2 Verify: single-file check for `cbrt.ffp` proves all four words, parsed-equal TAP, no `# ASSUMED` change; generated-Lean diff shows header import replacing the pasted block, statements unchanged; edit a sidecar helper and confirm recheck sees the edit.

## 4. Documentation

- [x] 4.1 Document in `lean-proof/HELP.md` and `lean-proof/EFFECT-GUIDE.md`: the pairing convention, module naming, sidecar import header, what belongs in a sidecar vs `@lean` vs `Fbm/Arith.lean`, top-level-name collision rule, forbidden-token check, proof-macro use-site name resolution (sidecar-local `open`s do not carry into `fbm_unscoped` bodies; qualify names; body errors report at the invocation), the sidecar's `Fbm.Prover` import for `fbm_unscoped`, and the per-file migration recipe. State plainly that `@lean` remains supported and full migration / `@lean` removal are future decisions.

## 5. Regression

- [x] 5.1 Full gate green (21 files, same test count as the base branch), pins OK, `lake build Fbm` green, gate time with pilot sidecar recorded. Base on green `lean` with `proof-macros` landed. No `Fbm/EffectMacro.lean` change expected; if implementation finds one is needed, stop and report it as a finding against the design.
