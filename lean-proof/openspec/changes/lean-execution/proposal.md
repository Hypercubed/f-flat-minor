# Proposal

## Why

`Fbm.Interp` already *is* a fuelled F♭m execution semantics (`step`, `exec`, `execQ`, `Tok.call`/`lookup defs`) — built as the verification target, but directly executable. `Fbm.Main` already runs a sample program (`lake exe fbm-interp`). What's missing between "model that runs samples" and "real F♭m in Lean": a tokenizer front end (F♭m text → `Tok` programs + `Defs`), and runtime def-execution (user words executing via the existing tables, not just proving). The thin-generator endgame needs the same tokenizer; the macro project is building the elaborator that shares its input. One front end serves both verification and execution — and execution in Lean buys a verified-executable loop (run the program, prove the run) no external runtime can offer.

## What Changes

- `Fbm/Tokenize.lean`: dumb string-splitter front end — F♭m source text → `List Tok` + `Defs` table. No Lean-lexer involvement (operates on `String`/`Substring`; handles `--`/comments, `N-1` spacelessness, quotations, directives minimally to skip-or-reject). Shared with thin-generator's endgame, not duplicated.
- `Fbm/Exec.lean` (or extend `Main`): driver loop — tokenize file/stdin, build `Defs`, `runQ` with computed fuel, print `Outcome` (stack/queue/actions). Runtime `Tok.call` resolution through the existing `lookup defs` tables.
- `Fbm.Main`: graduate from sample program to real CLI (`lake exe fbm -- file.ff`): parse args, read file, run, report. Keep the `readmeDefs` sample as a regression test.
- Acceptance: a non-trivial `.ff` program (factorial via the README example, plus a core-lib smoke test) runs under `lake exe fbm` with output identical to the reference runtimes (`ff-run`).
- Explicitly out: performance parity (Lean-executed F♭m will be slower; correctness first), full prelude execution (directives/macros beyond skip-or-reject), TCO/stack-depth engineering.

## Capabilities

### New Capabilities
- `lean-execution`: real F♭m program execution in Lean (tokenizer + driver + CLI over the existing `Interp` semantics).

## Impact

- New: `lean-proof/Fbm/Tokenize.lean`, `lean-proof/Fbm/Exec.lean` (or `Main` extension); `lakefile.toml` exe target already exists.
- Reused, not modified: `Fbm.Interp` (`step`/`exec`/`execQ`/`lookup`), `Fbm.Main` sample as test.
- No generator/prover/tactic changes. No thin-generator gate — but sequencing *after* it avoids building the tokenizer twice (thin-generator's Lean-side importer, if it lands first, becomes this tokenizer's starting point).
