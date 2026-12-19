# Design: lean-sidecar-files

## Context

After `proof-macros`, everything Lean-shaped in an ff file lives in `@lean` blocks as genuine declarations: model definitions, helper lemmas, bound theorems, proof macros. Generated Lean pastes those blocks verbatim after a fixed header (`import Fbm.Prover`, `import Fbm.Arith`, `import Fbm.EffectMacro`, `open scoped Fbm`, the `Order.lt_two_iff` insulation). The checker (`lean-proof/check.py`) writes generated Lean to a temp file and runs `lake env lean --json` on it from `lean-proof/`, so imports resolve against the `Fbm` library and Mathlib oleans.

Lean imports must appear at the top of a file and name modules, not paths — there is no `import ./exp.lean`, and an `import` line inside an `@lean` block would land after header commands and fail to parse. So sidecar loading is generator work: discover the sidecar, ensure it is compiled and on the search path, and emit a module import in the header.

## Decisions

### D1. Convention pairing

`foo.ff` / `foo.ffp` pairs with `foo.lean` in the same directory. No directive in the ff file. Rationale: the end-state bar is ff files containing only words and `@effect`s; a directive is one more non-ff line, while the pairing is already visible in the directory listing. Sharing beyond 1:1 needs no directive either — sidecars are real Lean files and import each other (or a shared module) directly. Failure modes are loud: rename either file alone and model/proof-macro names stop resolving at generation or in Lean. The one accepted risk is a stray `foo.lean` not meant as a sidecar being imported; under the convention that name beside that ff file means exactly one thing.

An orphan sidecar (a `.lean` file whose ff partner does not exist) is ignored by the generator and, under the D3 mechanism chosen by probe, is never compiled: only sidecars paired with a checked ff file (or its flattened imports) are built.

### D2. Names and resolution

Sidecar declarations are top-level, unnamespaced, with the same names they had in `@lean` blocks. Effect text (`nexpCalc(N, X)`), generated references, proof-macro names, and the emitter's model stoplist all resolve exactly as before; migration of a file's `@lean` content to its sidecar is cut-and-paste plus the sidecar's own import lines. The known cost, unchanged from the `@lean` era: two files defining the same top-level helper name collide when both are imported into one generated file. That hazard exists today via verbatim paste; sidecars neither worsen nor fix it. Namespaces are a future change if collisions actually bite.

The sidecar writes its own imports. Typical header mirrors the generated one (`Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`) plus whatever Mathlib modules its declarations need. The generator does not inject imports into the sidecar; it is authored Lean, checked as written.

### D3. Compilation and search path — on-demand by the checker (probed 2026-12-18)

Decision: **on-demand compilation by the checker**. `check.py` compiles each needed sidecar (target file plus flattened imports, dependency order per D4) with `lean --root=../ff/lib -o lean-proof/build/sidecars/<path>.olean` and prepends `lean-proof/build/sidecars` to `LEAN_PATH` for the generated file's run. No lakefile change, no gate-invocation change.

Module naming convention, settled by probe: the module name is the sidecar's path relative to `ff/lib/`, verbatim — `ff/lib/math/cbrt.lean` is module `math.cbrt`, `ff/lib/core/core.lean` is `core.core`, and a hyphenated basename is quoted, `ff/lib/math/atan-core.lean` is `math.«atan-core»`. The generator emits the import in exactly that form. Both mechanisms yield this same naming; there is no capitalized `Ff.Math.Cbrt` form without copying sources into a mirrored tree, which neither route needs.

Probe evidence (dummy sidecars importing `Fbm.Prover`, generated-style temp files, all scratch removed afterwards; base `lean` at `16b7366`, `lake build Fbm` green, 4162 jobs):

- **Lake library target works mechanically.** A scratch `[[lean_lib]] name = "Ff"`, `srcDir = "../ff/lib"`, `globs = ["math.+"]`, `allowNonModules = true` builds dummy `math.cbrt` (first build 21s including dependency checks, no-op rebuild 4.4s) and `math.«atan-core»`; `lake env lean` on a generated-style file importing them succeeds. Lake accepts a `srcDir` outside the package root. A broken orphan sidecar under `math/` is compiled and fails the build loudly, error naming `../ff/lib/math/orphanprobe.lean`.
- **Lake route fails the stale-olean criterion.** After editing the dummy sidecar's value 42 → 43, running the generated-style check *without* rebuilding still proved the old statement against the stale olean, silently. That path is real: `shell/ff-prove.sh` runs `check.py` directly with no `lake build` first, and the chomp `build` stamp's explicit dep list would need sidecar globs added or the stamp itself goes stale. Fixing this within the lake route means making every check path build first, which changes the gate/check invocation the criteria say to keep.
- **On-demand route works end to end.** `lean --root=../ff/lib -o build/sidecars/math/cbrt.olean` compiles the dummy in ~3s; a generated-style file with `build/sidecars` prepended to `LEAN_PATH` imports `math.cbrt`, `math.«atan-core»`, `core.core`, and `string.string` with no collisions. A sidecar importing another sidecar (`math.cbrt` importing `math.«atan-core»`) compiles when built in dependency order with the same `LEAN_PATH`. A broken sidecar fails compilation with the error naming `../ff/lib/math/cbrt.lean`, so the checker can fail that ff file's check with sidecar attribution.
- **On-demand freshness is checkable.** With source-newer-than-olean recompilation (the checker's rule), editing 42 → 43 and rechecking recompiled the sidecar and the old statement then failed — no stale shadowing. Unchanged sidecars cost a stat, not a compile.

Against the criteria, in order: gate invocation unchanged (on-demand) vs lakefile `defaultTargets` plus chomp dep changes (lake); incremental both ways, with on-demand skipping unchanged sidecars entirely; error attribution names the sidecar file both ways, with on-demand attributing inside the failing ff file's own check; stale-olean safety only on-demand, as probed. Orphan sidecars are ignored under on-demand, matching D1, instead of breaking the whole build under lake.

Implementation requirements that follow from the probe: compile sidecars in D4 dependency order; a sidecar recompiles when its source is newer than its olean **or** any earlier sidecar in the same run recompiled (dependents must not keep oleans built against a stale dependency); write oleans via temp file plus atomic rename so parallel single-file checks cannot observe a half-written olean; freshness comparison must not rely on mtime alone if that proves racy in practice (size or content hash are the fallbacks, pilot decides).

**Probe result (2026-12-18): Lake library target chosen.**

- Lake accepts `srcDir = ".."` (outside the `lean-proof` package root) with `globs = ["ff.lib.+"]`. This covers every `.lean` file under `ff/lib` recursively, including files directly under `ff/lib`, with no module-name gaps. `lake build Ff` built scratch sidecars as modules `ff.lib.math.zzprobe`, `ff.lib.core.zzcore`, and `ff.lib.zzroot`, and `lake env lean` on a generated-style temp file imported and checked all three.
- **Module naming convention:** the module name is the sidecar path relative to the repo root, with `/` changed to `.` and `.lean` removed. Thus `ff/lib/math/cbrt.lean` is `ff.lib.math.cbrt`; the generated Lean header emits `import ff.lib.math.cbrt`.
- **Incremental and no stale shadowing:** `:build` needs only the existing `lake build` invocation plus `Ff` in `defaultTargets` (or equivalent); lake recompiles changed sidecar source and reports errors against the sidecar path. Editing a scratch sidecar from 42 to 43 made the next `lake build Ff` recompile it and fail on the now-false theorem (no stale olean), and restoring it recompiled again. Unchanged sidecars are not recompiled.
- **Orphan sidecars:** the glob compiles orphan `.lean` files under `ff/lib` too, so a broken orphan fails the build loudly; this is documented in HELP.md. The generator ignores orphans because there is no paired ff file.
- The on-demand route was also probed: `lake env lean -R ../ff/lib -o build/sidecars/math/zzprobe.olean ../ff/lib/math/zzprobe.lean` produced an explicit-name olean, and `LEAN_PATH="$PWD/build/sidecars:$(lake env printenv LEAN_PATH)" lean` imported `math.zzprobe` and detected a recompiled source edit. It was rejected because it needs Python-side timestamp invalidation to avoid stale-olean shadowing and does not cover all paths as cleanly. The lake-library route meets the D3 criteria with minimal integration and built-in incremental compilation.

### D4. Which sidecars a generated file imports

The target file's sidecar, plus the sidecar of every flattened imported file that has one, in dependency (topological) order, deduplicated. Imported words' effects are asserted rather than re-proved, but their statements can reference model names defined in the imported file's sidecar, so those names must resolve in the generated file. This mirrors today's flattening, where imported files' `@lean` blocks paste into the generated file.

### D5. Proof-macro discovery and safety checks

The proof-macro scan from `proof-macros` reads sidecar text with the same recognition rule as implemented there (`macro "NAME" : tactic => `(tactic| fbm_unscoped (` at line start — no parameters, no argument list in the effect), attributing macros to the sidecar's file segment for ownership, duplicate, and unused diagnostics. A proof macro defined in both `@lean` and the sidecar of the same file is a duplicate-definition error naming both locations.

Proof-macro bodies keep `fbm_unscoped` semantics in a sidecar: names in the body resolve at the use site in the generated file, not in the sidecar, so sidecar-local `open`s do not carry into a body (qualify names, as existing bodies already do), and an unknown name in a body reports at the macro invocation in the generated theorem rather than at the line in the sidecar. The sidecar must import `Fbm.Prover` for `fbm_unscoped` itself. Documentation (task 4.1) states both points plainly, since they are the two ways a sidecar proof macro differs from ordinary sidecar declarations.

Sidecar text passes the existing forbidden-token check (`sorry` / `admit` / `axiom`) before the generated file imports it. This preserves the up-front rejection `@lean` blocks have today; without it, moving content to a sidecar would quietly weaken the guarantee. `#print axioms` backstops remain as they are.

### D6. Pilot and migration recipe

Pilot: `cbrt.ffp` → `ff/lib/math/cbrt.lean`. Self-contained, four proven words, proof macros already converted by step 1. Verification is parsed-equal TAP for `cbrt.ffp`, full gate green with unchanged test count, pins OK, and a generated-Lean diff showing the header import replacing the pasted block with no statement changes.

The documented migration recipe for future files (HELP.md / EFFECT-GUIDE.md): create `foo.lean` with its own imports, move `@lean` content verbatim, delete the `@lean` block, run the single-file check, run the gate. Each file migrates independently; `@lean` and sidecar may coexist in one file during transition, though the recipe prefers moving everything at once.

Pilot measurement (2026-12-18): full `mise exec -- chomp test:lean` gate with the `cbrt` sidecar ran 21 files and 1599 tests, all successful, in 119.6 s wall (the `:test:lean` task itself 113.7 s); pins OK and `lake build Fbm` green. `cbrt.ffp`'s TAP is identical to the pre-migration run (4 proven, 64 assumed), and its generated declarations after `-- @ff-effect-declarations` are identical; only the header gained `import ff.lib.math.cbrt` in place of the pasted `@lean` block. After the first build, lake replayed the unchanged sidecar olean incrementally on gate runs.

## Risks

- **Gate time.** Sidecar compilation adds to every gate run that touches a migrated file. The D3 freshness rule keeps this proportional to what changed; the pilot measures it with a real sidecar importing `Fbm.Arith`/Mathlib, heavier than the probe dummy.
- **Stale oleans.** The lake route demonstrated silent stale-olean verification and was rejected for it (D3). The on-demand freshness rule (source newer than olean, recompilation propagates to dependents, atomic olean writes) is the guard; the pilot includes an edit-and-recheck test.
- **Collision hazard persists (D2).** Accepted for this change; documented, with namespaces as the named future remedy.
