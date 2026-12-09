# Tasks

## 1. Decouple emitters (one per box, gated each)

- [x] 1.1 For each `_emit_fbm_effect_*` path (use the census inventory: runq/cond/branch/between/compose/cf tails, quot fields, rec parts, cond_lean/witness bridges): compute inputs locally on the uniform path; verify regenerated output byte-identical + suite green; leave the `_prepare_*` router intact. Park with reason if decoupling needs state restructuring.
  - **Done Nov 29, 2026.** Five families decoupled (emitter computes its own inputs; routers left intact), three parked with reasons below. Gate for every box: regenerated prelude + primitives byte-identical to the pre-change baseline (795/135 lines, 107 + 34 theorems, 0 problems) and `chomp test:lean` 162/162 PASS at the end.
  - Decoupled (what the emitter now computes locally instead of reading):
    | Emitter | Local inputs | Was read from |
    |---|---|---|
    | `_emit_fbm_effect_quot` (eval/cons/?) | `kind`, rests, cons values, flag + translated condition via `_quot_emit_inputs`; suffix from `n_effects`/`idx` | `prepare_quot`'s `is_quot`/`quot_*` |
    | `_emit_fbm_effect_cond` (sort2/choose/abs/min/max/clamp/pick) | `lit{k}` codes + literal bodies via `_cond_emit_lits`; rest/where via the existing pure `_cond_rest_vars`/`_cond_where_rhs` | `_prepare_runq_cond`'s `runq_lit_vars`/`spec_lit_bodies` |
    | `_emit_fbm_effect_branch` (branch) | the 10-field spec via `_direct_emit_inputs`; literal codes/bodies via `_cond_emit_lits` | `_prepare_runq_direct`'s `runq_direct_spec`/`spec_lit_bodies` |
    | `_emit_fbm_effect_between` (between?) | lit codes + both lookup hypotheses via `_between_emit_lits`/`_between_lit_scan` | `_prepare_runq_between`'s `runq_lit_vars`/`runq_between_hyps` |
    | `_emit_fbm_effect_runq` (slip/dip/dipd/run/sip/sipd) | code/body names, lit codes+bodies, body in/out stacks, dispatch queue via `_runq_emit_inputs` (slot sides + one prefix simulation) | `_prepare_runq`'s `runq_*` |
  - Routing is decoupled too: `_fbm_effect_migratable` classifies each shape from the program (`_shape_quot_tokens`, `_is_cond_shape`, `_is_direct_shape`, `_between_lit_scan`, `_is_runq_shape`) and the quotation words by name, instead of reading `is_runq*`/`is_quot`; `_cond_rest_vars` no longer reads `runq_lit_vars` for its rest-name collision check.
  - **Wipe test (the deletion scenario, measured)**: a throwaway copy of `generate.py` calls `_fbm_effect_migratable()`, then deletes every `_prepare_*` field these five families used to read (`is_quot`, `is_runq*`, `quot_*`, `runq_lit_vars`, `runq_q`/`runq_body`/body stacks/queue, `runq_direct_spec`, `runq_between_hyps`, `spec_lit_bodies`), then emits. Prelude + primitives stayed byte-identical (107 + 34 theorems, 0 problems). The un-wiped parks below are the only reason a full-input wipe still fails.
  - Parked with reason (design's park clause — the fix is not local computation):
    - `_emit_fbm_effect_compose` (`bi`/`bi2`) and `_emit_fbm_effect_cf` (`or_else`/`and_also`): their statement fields are *symbolic-simulation outputs* — the body in/out stacks with prefixes and the dispatch queues come from one/two `_shape_runq_expanded` runs, and the cf path additionally simulates the concrete arm and derives fuels from the run (`_shape_runq_cond`, arm selection). Recomputing them locally means copying 100–150 lines of the verifier's simulation into each emitter; the design's duplication allowance covers stacks/binders from the parsed effect, not a second copy of the simulation. They stay pinned to `_prepare_runq_compose` / `_prepare_runq_computed_flag`.
    - Rec parts (`_rec_prog_parts` / `_rec_fun_slot_items`, used by the `fbm_effect` tail for `@by-axiom`/`@by-induction`/loop-plain `with` items): the inputs are the recursive call-graph results (`rec_self_vars`, `rec_frontier_sorted`, `rec_lit_bodies`, `rec_deps_sorted`). That is the same dep computation `thin-generator` 1.3 and the `ilog`/tdiv-countdown work own — decoupling it here would duplicate the graph walk and collide with those changes. Stays on `_prepare_recursive`.
  - **Carry-forward for `thin-generator` (important):** decoupled emission does not by itself make every router deletable. `_prepare_runq`, `_prepare_runq_direct`, `_prepare_runq_between` and `prepare_quot` have no remaining emission readers (their Python emitters were deleted in `lean-effect-macro` vii). `_prepare_runq_cond` is still read by the Python path: `emit()` routes `atan_shared_abs_pair` (lib, not name-gated for migration) to `_emit_spec_cond`, which consumes `runq_in_stack`/`runq_out_stack`/`runq_cond_binders`/`runq_prog_app`/`spec_lit_bodies`. That word must migrate (or the Python builder be retired) before the cond prepare can go. `_prepare_runq_compose`, `_prepare_runq_computed_flag` and `_prepare_recursive` remain pinned per the parks above.
- [x] 1.2 `ilog` dep chain untouched throughout (tdiv-countdown change owns it). Verify `ilog` TAP identical after every box.
  - Done Nov 29, 2026: no dep-emission code was touched (`fbm_verify [<deps>]` / `_rec_prog_parts` unchanged), the prelude regeneration is byte-identical (so `ilog_effect`'s statement and dep list are unchanged), and `ilog_effect` passes in the final `chomp test:lean` (162/162).

## 2. Regression + closeout

- [x] 2.1 Full suite green, byte-identical regen across all inputs. Record the decoupled inventory (which emitters no longer read prepare state) for thin-generator's deletion pass.
  - `chomp test:lean`: Files=2, Tests=162, Result PASS (241s). Regen byte-identical for `build/prelude.flat.ff` (107 theorems) and `ff/__tests__/primitives.test.ffp` (34 theorems), 0 problems. Inventory + carry-forward recorded in 1.1.
- [x] 2.2 Update HELP.md if any emitter behavior documentation changed (should be none — refactoring only).
  - No edit: emission behavior, statements, and the `fbm_effect` boundary are unchanged; the work is internal to `generate.py`. HELP.md's `fbm_effect` documentation still describes the emitted output correctly.

## 3. Scope closeout

- [x] 3.1 Narrow the delta requirement to the delivered scope, with the parks as explicit exclusions (user ruling, Nov 29, 2026: option (a) over a part-2 change).
  - `specs/lean-effect-prover/spec.md` now names the five covered families (quot / cond / branch / between / runq), requires program-derived routing for them, and lists the three exclusions with their owners: compose/cf tails (composer-ensures-adjacent or thin-generator direct), recursive parts (thin-generator 1.3), and the `_prepare_runq_cond` path pinned by `atan_shared_abs_pair` (tdiv-countdown / lib-word migration). `ilog`'s dep chain stays out of scope.
  - Rationale for not splitting a part-2 change: 1.1's park clause anticipated these three, and each already has a named owner above; a separate change for three leftovers would add process without changing the work.
