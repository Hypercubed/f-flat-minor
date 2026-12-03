# Tasks

## 1. Preprocessor: file boundary marks

- [ ] 1.1 Add file boundary marks to the TypeScript preprocessor
  output: when the preprocessor inlines an imported file, it
  marks where that file's content begins (structural delimiters
  in the flattened stream, not the old Lean-side file:line
  markers). The marks must survive flattening and be parseable
  by the emitter.
- [ ] 1.2 Measure the Lean per-invocation cost early: time a
  single `lake env lean` on a small file to get the fixed cost,
  since per-file checks mean one Lean invocation per source file
  instead of ~4. If the fixed cost is high, parallel chomp
  tasks are the answer (the current `serial = true` setup does
  not parallelise).

## 2. Emitter: prove only the explicit file's words

- [ ] 2.1 Add a prove-file mode to `emitter.py` (e.g.
  `--prove-file <path>`): read the boundary marks in the flat
  file to classify words. Words between the explicit file's
  marks are local; all others are imported. Fallback if
  boundaries are not ready: parse the explicit file to collect
  its defined word names.
- [ ] 2.2 Emit Prog definitions for all words in the flattened
  program. Emit `fbm_effect` proof theorems only for local
  words. Emit imported words' effects as Lean `axiom`s with the
  same name and statement the theorem would have.
- [ ] 2.3 Classify every word: fail loudly if a word in the flat
  file is neither local nor imported, or if a word in the
  explicit file does not appear in the flat file.
- [ ] 2.4 Verify the macro's callee lookup finds axioms: a word
  calling an imported word, with the imported effect as an axiom,
  must prove. If the lookup does not find axioms, fall back to
  `theorem ... := by sorry` or adjust the lookup — do not
  silently re-prove imported words.

## 3. check.py: thread the explicit file, report proven vs. assumed

- [ ] 3.1 Accept the explicit file path (arg or env), pass it to
  the emitter, and keep the existing file/stdin input modes.
- [ ] 3.2 Report proven vs. assumed counts per run (e.g. a TAP
  comment `# proven N, assumed M`), so a single-file run's
  conditional nature is visible.

## 4. Chomp: test:lean runs check per source file

- [ ] 4.1 Replace the flat-suite `prove` in `test:lean` with
  `check` per source file: enumerate the `.ff`/`.ffp` files to
  verify (core, math, seq, string, time, plus the primitives
  test file), each run flattening its file and invoking the
  emitter with `--prove-file` + `check.py`. The flat tasks
  remain as flattening inputs where useful, but are no longer
  the verification unit.
- [ ] 4.2 Order runs by dependency (core before math before
  seq); a dependency failure fails the whole `test:lean`.
  Assert the file set is topologically ordered (no import
  cycles); a cycle is a build error.
- [ ] 4.3 Update HELP.md + README.md pipeline docs to the
  per-source-file shape, including that a single-file check is
  conditional on its dependencies' checks passing.

## 5. Validation gate

- [ ] 5.1 Full suite green via the new pipeline: emitter 0
  problems, prelude Lean check 0 errors, prove passes with the
  same theorem count as the flat-suite baseline (269 at the time
  of writing), pins OK.
- [ ] 5.2 No-duplication check: across the full run, the number
  of proven theorems equals the total annotated-word count (each
  word proven exactly once); assumed counts match the imported
  words per file.
- [ ] 5.3 Failing-case check: break one word's effect in a
  dependency file (e.g. core) and confirm exactly that file's
  check fails, `test:lean` fails as a whole, and the dependent
  files' assumed counts are as expected.
