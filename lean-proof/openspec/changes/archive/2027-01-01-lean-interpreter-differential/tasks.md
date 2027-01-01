# Tasks: lean-interpreter-differential

- [x] 1.1 `fbm-interp` parses preprocessed ff token stream (file/stdin), executes via `execQ`, renders IO trace to stdout, outcome to stderr, exit code mapped.
- [x] 1.2 `Tok.stash`/`Tok.fetch` model semantics; prover still builds.
- [x] 2.1 TAP suites piped via shell/ff-preprocess.sh into fbm-interp; TAP pass is verification, no comparison harness.
- [x] 2.2 Fix model mismatches found, regression cases in TAP suites; document remaining divergences.
- [x] 3.1 Chomp `test:differential` wired into `test:lean`; docs updated.
- [x] 4.1 Validate: lake build, pins exit 0, gate; sync spec delta and archive change.
