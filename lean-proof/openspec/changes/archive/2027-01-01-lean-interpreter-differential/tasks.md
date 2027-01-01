# Tasks: lean-interpreter-differential

- [x] 1.1 `fbm-interp` parses preprocessed ff token stream (file/stdin), executes via `execQ`, renders IO trace to stdout, outcome to stderr, exit code mapped.
- [x] 1.2 `Tok.stash`/`Tok.fetch` model semantics; prover still builds.
- [x] 2.1 Differential harness over TAP suites via node preprocessor; compare stdout/outcome/stack/exit; classify rand/clock nondeterminism.
- [x] 2.2 Fix model mismatches found, regression cases pinned in harness; document remaining divergences.
- [x] 3.1 Chomp `test:differential` wired into `test:lean`; docs updated.
- [x] 4.1 Validate: lake build, pins exit 0, gate; sync spec delta and archive change.
