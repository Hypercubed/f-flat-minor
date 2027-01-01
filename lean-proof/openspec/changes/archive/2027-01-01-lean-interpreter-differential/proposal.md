# Proposal: lean-interpreter-differential

## Why

The Lean interpreter model (`Fbm.Interp`) is trusted by every effect proof, but nothing tests that it matches the reference TypeScript engine: `interp_tests.py` executes the TAP suites only on Node. A semantic divergence in the model (queue order, error cases, IO rendering) would make proven effects statements about a different language. The standalone `fbm-interp` executable also cannot run ff code at all; it prints a hardcoded factorial demo.

## What Changes

- **`fbm-interp` runs ff code.** The executable parses a preprocessed ff token stream (file argument or stdin) into `Tok`/`Defs` and executes it with `execQ`, rendering the IO trace (`putc`/`putn`/`.`) to stdout exactly as the TS engine does and reporting the machine-readable outcome (ok stack/queue, err, exit code) on stderr. Running `.ffp` is not a goal: preprocessing stays with the existing TS preprocessor, which is trusted and shared by both engines.
- **Stash/fetch tokens.** `Tok.stash`/`Tok.fetch` (`(` / `)`) join the model so the full primitive vocabulary runs; step semantics mirror the TS queue behavior under the model's queue discipline.
- **Differential harness.** `lean-proof/differential_tests.py` preprocesses each TAP suite once with the node preprocessor, runs the identical token stream on the TS engine and on `fbm-interp`, and compares stdout, outcome class (ok/err/exit), final stack, and exit code. Mismatches report the suite and first differing output. `rand`/`clock` are oracle-fed deterministically on the Lean side; suites whose stdout is nondeterministic on the TS side are classified and compared on outcome/TAP verdict instead of exact stdout.
- **Gate.** A `test:differential` chomp task runs the harness; `test:lean` depends on it. Corpus and runtime are documented in the harness output.
- **Model fixes.** Semantic mismatches found by the harness are fixed in `Fbm.Interp` with regression cases in the harness corpus; remaining divergences (raw opcode identity, unbalanced queue borrows) are documented exactly rather than papered over.

## Capabilities

### Modified Capabilities

- `lean-interpreter`: ff token-stream executable, stash/fetch semantics, differential testing against the TS engine in the gate.

## Impact

`Fbm.Main` (parser + CLI), `Fbm.Interp` (stash/fetch, any fidelity fixes), new harness script, chomp gate, interpreter spec/docs. Proven counts must not drop; word bodies do not change.
