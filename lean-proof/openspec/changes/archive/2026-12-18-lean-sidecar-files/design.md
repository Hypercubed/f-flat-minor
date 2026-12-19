# Design: lean-sidecar-files

## Context

After `proof-macros`, everything Lean-shaped in an ff file lives in `@lean` blocks as genuine declarations: model definitions, helper lemmas, bound theorems, proof macros. Generated Lean pastes those blocks verbatim after a fixed header (`import Fbm.Prover`, `import Fbm.Arith`, `import Fbm.EffectMacro`, `open scoped Fbm`, the `Order.lt_two_iff` insulation). The checker (`lean-proof/check.py`) writes generated Lean to a temp file and runs `lake env lean --json` on it from `lean-proof/`, so imports resolve against the `Fbm` library and Mathlib oleans.

Lean imports must appear at the top of a file and name modules, not paths — there is no `import ./exp.lean`, and an `import` line inside an `@lean` block would land after header commands and fail to parse. So sidecar loading is generator work: discover the sidecar, ensure it is compiled and on the search path, and emit a module import in the header.

## Decisions

### D1. Convention pairing

`foo.ff` / `foo.ffp` pairs with `foo.lean` in the same directory. No directive in the ff file. Rationale: the end-state bar is ff files containing only words and `@effect`s; a directive is one more non-ff line, while the pairing is already visible in the directory listing. Sharing beyond 1:1 needs no directive either — sidecars are real Lean files and import each other (or a shared module) directly. Failure modes are loud: rename either file alone and model/proof-macro names stop resolving at generation or in Lean. The one accepted risk is a stray `foo.lean` not meant as a sidecar being imported; under the convention that name beside that ff file means exactly one thing.

An orphan sidecar (a `.lean` file whose ff partner does not exist) is ignored by the generator. Whether the build integration also compiles it (and thus fails loudly on a broken orphan) depends on D3's outcome and is documented either way.

### D2. Names and resolution

Sidecar declarations are top-level, unnamespaced, with the same names they had in `@lean` blocks. Effect text (`nexpCalc(N, X)`), generated references, proof-macro names, and the emitter's model stoplist all resolve exactly as before; migration of a file's `@lean` content to its sidecar is cut-and-paste plus the sidecar's own import lines. The known cost, unchanged from the `@lean` era: two files defining the same top-level helper name collide when both are imported into one generated file. That hazard exists today via verbatim paste; sidecars neither worsen nor fix it. Namespaces are a future change if collisions actually bite.

The sidecar writes its own imports. Typical header mirrors the generated one (`Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`) plus whatever Mathlib modules its declarations need. The generator does not inject imports into the sidecar; it is authored Lean, checked as written.

### D3. Compilation and search path — probe first

Two candidate mechanisms; implementation starts with a probe task and commits to one based on evidence:

- **Lake library target.** Add a `lean_lib` to `lean-proof/lakefile.toml` covering `ff/lib/**/*.lean` (e.g. name `Ff`, `srcDir` pointing at `../ff/lib`), so `lake build` compiles sidecars to oleans and `lake env lean` finds them. Open questions for the probe: whether lake accepts a `srcDir` outside the package root; module naming derived from path (`ff/lib/math/cbrt.lean` → `math.cbrt`? `Ff.Math.Cbrt`? — whatever the target layout yields, documented as the convention); build time added to the gate; orphan sidecars compiled (loud) vs ignored.
- **On-demand compilation by the checker.** `check.py` (or the emitter) compiles each needed sidecar with `lean` into a build directory under `lean-proof/build/`, with an explicit module name derived from path, and adds that directory to the search path for the generated file's run. More moving parts in Python, but no lakefile surgery and sidecars compile only when their ff file is checked.

Decision criteria, in order: works with the existing gate invocation unchanged or minimally changed; incremental (unchanged sidecar not recompiled per check); error attribution names the sidecar file; no new failure mode where a stale sidecar olean silently shadows edited source. The probe result and chosen mechanism are recorded in this file before implementation proceeds past the pilot.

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

- **Build integration unknowns (D3).** The probe exists precisely because lake `srcDir` behavior and module naming are unverified here. If both mechanisms prove awkward, that is a finding to report before scope grows, not a reason to improvise a third.
- **Gate time.** Sidecar compilation adds to every gate run that touches a migrated file. Incremental compilation (D3 criteria) keeps this proportional to what changed; the pilot measures it.
- **Stale oleans.** Any mechanism where edited sidecar source can be shadowed by an old compiled artifact would silently verify against yesterday's model. D3's criteria forbid it; the pilot includes an edit-and-recheck test.
- **Collision hazard persists (D2).** Accepted for this change; documented, with namespaces as the named future remedy.
