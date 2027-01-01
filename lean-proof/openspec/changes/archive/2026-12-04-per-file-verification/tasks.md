# Tasks

## 1. Preprocessor: file boundary marks

- [x] 1.1 Add file boundary marks to the TypeScript preprocessor
  output: when the preprocessor inlines an imported file, it
  marks where that file's content begins (structural delimiters
  in the flattened stream, not the old Lean-side file:line
  markers). The marks must survive flattening and be parseable
  by the emitter.
  - `typescript/core/src/preprocess.ts` wraps the root file and
    every `.import`ed file in `/* @ff-file-begin <path> */` /
    `/* @ff-file-end <path> */` (ordinary block comments, so
    interpreters, compilers and the emitter's comment stripper all
    ignore them). Paths are the realpath the preprocessor resolved.
    Nested imports nest their marks; `.load` is left unmarked (it
    inlines at the same scope and has no own run). A repeat import
    is still deduped, so a file's marks appear once.
- [x] 1.2 Measure the Lean per-invocation cost early: time a
  single `lake env lean` on a small file to get the fixed cost,
  since per-file checks mean one Lean invocation per source file
  instead of ~4. If the fixed cost is high, parallel chomp
  tasks are the answer (the current `serial = true` setup does
  not parallelise).
  - Fixed cost is small and the total goes DOWN: the full gate is
    21 Lean invocations in **1m11s**, against **2m08s** for the old
    four-file `prove` over the flat suites. `verify-core` alone
    (52 theorems, 8.2s) is the largest run; the rest are 1-3s
    each. Serial is kept deliberately (each run is CPU-bound and
    chomp's default parallelism would thrash 21 Lean processes).

## 2. Emitter: prove only the explicit file's words

- [x] 2.1 Add a prove-file mode to `emitter.py` (e.g.
  `--prove-file <path>`): read the boundary marks in the flat
  file to classify words. Words between the explicit file's
  marks are local; all others are imported. Fallback if
  boundaries are not ready: parse the explicit file to collect
  its defined word names.
  - Classification is by the `@effect` annotation's offset: the
    segment from `_file_segments()` that contains it names the
    owning file, so a word is local when its annotation sits in
    the prove-file's region. `--prove-file` is accepted with a
    file argument and with `--stdin`. No markerless fallback is
    needed (the TypeScript backend always emits marks); a
    markerless input fails loudly instead of guessing.
- [x] 2.2 Emit Prog definitions for all words in the flattened
  program. Emit `fbm_effect` proof theorems only for local
  words. Emit imported words' effects as Lean `axiom`s with the
  same name and statement the theorem would have.
  - Imported words keep their declaration verbatim (name, `with`
    binders, requires/ensures, flags) and only their proof clause
    is replaced with `@by-axiom "imported from <path>"`, which
    the macro emits as `axiom <word>_effect ... : <same ty>`. A
    source `@by-shape` word keeps `@by-shape` (already a
    shape-only axiom, same statement). Imported axioms are emitted
    before the local theorems so the prover's same-file callee
    lookup (`FbmVerify.localSpecThms`) sees them.
- [x] 2.3 Classify every word: fail loudly if a word in the flat
  file is neither local nor imported, or if a word in the
  explicit file does not appear in the flat file.
  - An annotated word with no definition in the flattened
    program is a `not ok` problem naming the word, unless it is a
    primitive (Tok vocabulary: `dup`, `+`, `?`, ...), which the
    Lean side knows natively. A `--prove-file` whose region is
    absent from the flattened input is a problem naming the file.
- [x] 2.4 Verify the macro's callee lookup finds axioms: a word
    calling an imported word, with the imported effect as an
    axiom, must prove. If the lookup does not find axioms, fall
    back to `theorem ... := by sorry` or adjust the lookup — do
    not silently re-prove imported words.
  - Verified: the lookup collects same-file `Spec`-family
    constants and does not filter by declaration kind, so an
    axiom is found and `apply`-ed exactly like a theorem.
    `exp.ffp` proves its 4 provable words against 72 imported
    axioms (core, pred, arith, gcd, precision); the whole gate
    proves 140 words against 1463 axioms. The macro's old
    `@by-axiom` restrictions (no `ensures`, no kind flag) were
    lifted: an axiom states the full type, so nothing is
    weakened, and the axiom branch silences the unused-variable
    linter.

## 3. check.py: thread the explicit file, report proven vs. assumed

- [x] 3.1 Accept the explicit file path (arg or env), pass it to
  the emitter, and keep the existing file/stdin input modes.
  - `--prove-file FILE` is forwarded to the generator in both
    modes (file arg and `--stdin`).
- [x] 3.2 Report proven vs. assumed counts per run (e.g. a TAP
  comment `# proven N, assumed M`), so a single-file run's
  conditional nature is visible.
  - Each run prints `# proven N, assumed M` after its plan.
    Counting reads the emitted text, not the generator's summary:
    a declaration is assumed when it carries a `-- ASSUMED:`
    comment or a literal `@by-axiom`, and the count starts after
    the emitter's `-- @ff-effect-declarations` marker so pasted
    `@lean` block theorems are not counted as pipeline theorems.
    Verified against the emitter's own counts on all 21 runs:
    140 proven / 1463 assumed, zero mismatches.

## 4. Chomp: test:lean runs check per source file

- [x] 4.1 Replace the flat-suite `prove` in `test:lean` with
  `check` per source file: enumerate the `.ff`/`.ffp` files to
  verify (core, math, seq, string, time, plus the primitives
  test file), each run flattening its file and invoking the
  emitter with `--prove-file` + `check.py`. The flat tasks
  remain as flattening inputs where useful, but are no longer
  the verification unit.
  - `test:lean` keeps `prove` as the runner: `prove --exec
    ./check-file.sh` over 21 source files with `@effect` (core, seq,
    the 18 `ff/lib/math/*` files, and `primitives.test.ffp`).
    `math.ffp`, `string.ffp`, `time` and `seq`-less string files
    carry no annotations, so they need no run. Each `check-file.sh`
    invocation flattens its file and runs `check.py --stdin
    --prove-file`, so `prove` keeps TAP aggregation (`Files=21`)
    exactly as the old flat-suite gate did. The `*-flat` tasks
    stay as whole-closure debugging inputs, and `check` (single
    file by hand) now passes `--prove-file "$FILE"`.
- [x] 4.2 Order runs by dependency (core before math before
  seq); a dependency failure fails the whole `test:lean`.
  Assert the file set is topologically ordered (no import
  cycles); a cycle is a build error.
  - The `prove` argument order encodes the import DAG (core -> num ->
    ack, core -> pred -> arith -> precision -> atan-shared ->
    atan-core -> pi -> atan, ...). A cycle is refused at flatten
    time by the preprocessor (`Preprocessor: import cycle: a ->
    b -> a`), so it fails the run instead of verifying two sides
    against each other's assumptions. A failing file fails the whole
    `prove` gate; dependents still run (each run is independent),
    and their passes are conditional on the failed file (verified below).
- [x] 4.3 Update HELP.md + README.md pipeline docs to the
  per-source-file shape, including that a single-file check is
  conditional on its dependencies' checks passing.
  - README's chomp section and `check.py` bullet, HELP.md's
    checker section plus a new "Per-file verification (the source
    file is the unit)" section.

## 5. Validation gate

- [x] 5.1 Full suite green via the new pipeline: emitter 0
  problems, prelude Lean check 0 errors, prove passes with the
  same theorem count as the flat-suite baseline (373 tests
  across the four flat roots at the time of writing, up from the
  stale 269 this task was written against), pins OK.
  - `chomp test:lean` green in 1m11s: 21/21 prove files plus
    `:pins`, emitter 0 problems on every file, TAP `not ok`
    count 0. The old four-root gate (`core.flat`,
    `math.flat`, `seq.flat`, `primitives.test.ffp`) reported
    `Files=4, Tests=373`; the per-file gate reports the same
    words split 140 proven + 1463 assumed across 21 runs
    (assumed counts every imported axiom in every importing run,
    which is the price of separate compilation; proven counts
    the words actually proved, once each).
- [x] 5.2 No-duplication check: across the full run, the number
  of proven theorems equals the total annotated-word count (each
  word proven exactly once); assumed counts match the imported
  words per file.
  - Measured: 140 proven declarations, 139 distinct Lean names,
    with exactly one name collision — `__n`, a *private* word
    that `exp.ffp` and `log.ffp` each define (private names are
    per-file; the import-scope mangling prefix only appears when
    imported). No word is proven in two runs. Annotations that
    are source axioms (`@by-shape`, `@by-axiom`) are not counted
    as proven, here or in TAP.
- [x] 5.3 Failing-case check: break one word's effect in a
  dependency file (e.g. core) and confirm exactly that file's
  check fails, `test:lean` fails as a whole, and the dependent
  files' assumed counts are as expected.
  - Broke `succ`'s effect in `core.ff` (`N == N N+1` -> `N == N`):
    the core run fails with `not ok 6 - succ: N == N` (red
    against the wrong statement, not a crash), `test:lean` fails as
    a whole, and `gcd.ffp` still passes with `# proven 1, assumed 54`
    — the documented conditional pass (it assumes the broken effect).
    `core.ff` was restored from a backup and the tree is clean.
