# Tasks

## 1. Tokenizer

- [ ] 1.1 Implement `Fbm/Tokenize.lean` (dumb splitter + keyword table + spaceless-arithmetic maximal-munch ported from the Python rule; skip-list vs reject-list directives). Differential gate: `Tok` streams for the README programs equal the hand-built tables (verified by `rfl` or `#eval` diff).
- [ ] 1.2 Wire into `lake build`; core-lib smoke programs tokenize identically to Python's parse (diff `Tok` streams, not behavior — behavior comes next).

## 2. Driver + CLI

- [ ] 2.1 Driver: flattened-file/stdin → tokenize → build `Defs` → fuel from program size → `runQ` → print `Outcome` in `ff-run`-compatible format. Clean errors for out-of-fuel (with numbers) and rejected directives (naming the directive).
- [ ] 2.2 Acceptance: README factorial + core-lib smoke programs produce byte-identical stdout vs `ff-run`. Keep the `readme_fact_100` `rfl` proof as a regression test.
- [ ] 2.3 Document the pre-flatten workflow (`ff-preprocess.sh ... | lake exe fbm`) in `lean-proof/README.md`; note performance expectations (correctness first) and the shared-tokenizer ownership with thin-generator.

## 3. Regression

- [ ] 3.1 Full `chomp test:lean` green (no model changes expected, but the new modules build in the same package — verify zero impact on verification).
