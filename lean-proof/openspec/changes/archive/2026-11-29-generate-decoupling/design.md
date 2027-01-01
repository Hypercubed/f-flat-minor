# Design

## Context

Thin-generator cut attempt evidence (Nov 29): cut-(a) dep-list removal broke `ilog`'s base arm (documented vii exception, now a tdiv-countdown predecessor); call census proved every remaining `_prepare_*` flag is read by `_fbm_effect_migratable` / `_emit_fbm_effect_*` (runq/cond/branch/between/compose/cf tails, quot fields, `_rec_prog_parts`, `_rec_fun_slot_items`, `cond_lean`/witness bridges). Forcing deletion through shared state was explicitly out of scope — hence this change.

## Goals / Non-Goals

**Goals:** per-emitter decoupling with byte-identical gates; prepare routers left intact (thin-generator deletes them); `ilog` dep chain untouched.
**Non-Goals:** tactic work (tdiv-countdown is separate); statement changes; new shapes; lib migration.

## Decisions

- **Compute locally, don't borrow**: each `_emit_fbm_effect_*` computes its stacks/binders/`with`-items from the parsed effect + program directly, duplicating the prepare computation transiently if needed. Duplication is acceptable *inside* this change (it's deleted when the router goes); cross-path sharing can wait for thin-generator's cleanup.
- **Emitter-by-emitter, gated each**: same discipline as the macro migration (one path per box, regen-diff + suite gate). The agent's flag→emitter inventory from the census is the work list.
- **Explicitly not shared-state refactoring**: if decoupling an emitter requires restructuring `EmitCtx` state (not just local computation), park that emitter with reason and continue with the next — do not redesign state management here.

## Risks / Trade-offs

- **Risk**: local recomputation diverges subtly from prepare computation (same inputs, different code path). → **Mitigation**: byte-identical regen gate per emitter catches any divergence immediately; the gate is the correctness proof.
- **Risk**: some flag is genuinely prepare-only (computed from analysis emission can't reproduce cheaply). → **Mitigation**: park with reason; thin-generator inherits a shorter list, not a failure.
