# Design

## Context

`Fbm.Interp`: `Tok` (all prims + `push`/`call`/`cond`), `step : Tok → ... → Option ...`, `exec` (fuel-free program recursion), `execQ` (fuelled, defs-aware, queue/oracle/actions), `run`/`runQ` wrappers, `lookup defs`. `Fbm.Main` proves `readme_fact_100` by `rfl` — the model demonstrably executes. Missing: text→`Tok` (everything today is hand-built tables), file→outcome driver, fuel computation from program size.

## Goals / Non-Goals

**Goals:** tokenizer + driver + CLI + reference-output parity on supported programs; `Main` sample kept as regression test.
**Non-Goals:** performance; full prelude (directives beyond skip/reject); TCO; replacing reference runtimes.

## Decisions

- **Dumb tokenizer, on purpose**: `String.split`-level splitting + keyword table, no precedence, no expression grammar. F♭m programs are already near-token-streams (whitespace-separated, spaceless arithmetic is the only subtlety: split `N-1` via the same maximal-munch the Python parser uses — port the rule, don't reinvent). Directives: skip list (comments, `.inline` — semantic no-ops post-flattening) vs reject list (everything else, starting with `.import`) with a clean error. Pre-flattened input (via `ff-preprocess.sh`) is the supported path — the tokenizer need not reimplement the preprocessor.
- **Pre-flattened input as the contract**: `lake exe fbm` takes *flattened* `.ff` (same input `check.py --stdin` consumes). No import resolution, no macros in Lean. This bounds the tokenizer to the language core and matches the verification pipeline's existing seam.
- **Fuel from program size**: `runQ` needs fuel; compute `fuel = k * prog.length + c` with constants from the existing `execQ` append lemmas (the generator already computes per-shape fuel — reuse the formula, don't re-derive). Out-of-fuel is a clean error (increase hint), not silent wrong output.
- **Outcome printing**: `Outcome.ok/err/exit` → stdout lines matching `ff-run`'s format for the supported subset (stack top-first, actions in order). Byte-parity on the acceptance programs is the gate; full format parity is not required.
- **Sequencing with thin-generator**: if thin-generator's Lean-side importer lands first, start from it (same front end, second consumer). If this lands first, thin-generator reuses *it*. Either order, one tokenizer — note the shared ownership in both specs.

## Risks / Trade-offs

- **Risk**: tokenizer quirks diverge from Python's (spaceless edge cases), causing silent mis-execution. → **Mitigation**: differential testing — tokenize the core-lib smoke programs in both, diff the `Tok` streams (via `#eval` repr) before ever running. The README tables are the first differential pair.
- **Risk**: fuel constants wrong → spurious out-of-fuel on valid programs. → **Mitigation**: generous constants + clean error with the actual-vs-needed numbers; tune from the append lemmas, not guesses.
- **Risk**: `.import` rejection makes the tool useless on real library code. → **Mitigation**: document the pre-flatten workflow (`ff-preprocess.sh ... | lake exe fbm --stdin`); imports resolve before Lean ever sees the text. Standard pipeline composition, not a limitation.
