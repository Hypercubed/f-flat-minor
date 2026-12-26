# Proposal

## Why

The thin-generator cut attempt (Nov 29 2026, documented in `thin-generator/tasks.md`) proved with evidence that every `_prepare_*` router is live: `fbm_effect` emission reads prepare-computed flags (stacks/binders/`with`-items, `cond_lean`/witness bridges), so deleting any router breaks live emission. The STOP rule correctly halted all cuts. The unblocker is a decoupling change: teach the uniform emission path to compute what it needs directly instead of borrowing prepare state — after which thin-generator's deletions proceed against dead code rather than load-bearing wiring.

## What Changes

- For each `_emit_fbm_effect_*` path, replace reads of `_prepare_*`-computed flags with direct computation on the uniform path (parse → stacks/binders/`with`-items computed locally, same values, no prepare dependency).
- The `ilog` base-arm dep chain is out of scope (tdiv-countdown tactic extension covers it separately); this change only decouples emission inputs, and `ilog` keeps its deps throughout.
- Gate per emitter: regenerated output byte-identical + suite green, same as thin-generator's gate. Decoupling is behavior-preserving refactoring, not migration.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: decoupled `fbm_effect` emission (uniform path computes its own inputs; prepare flags unread by emission).

## Impact

- `lean-proof/generate.py` only (emitter internals; no statement changes, no tactic changes, no effect-text changes).
- Predecessor to `thin-generator` cuts (which then delete the unread routers). Successor-independent: composer-ensures, tower, lean-execution unaffected.
