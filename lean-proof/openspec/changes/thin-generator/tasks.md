# Tasks

## 0. Gate (do first)

- [x] 0.1 Verify `lean-effect-macro` is archived (its `fbm_effect` elaborator is consumed by task 1). If not archived, stop — this change waits. (Verified Nov 29, 2026: `2026-11-29-lean-effect-macro` archived; `generate.py` at 8,869 lines.)

## 0b. Inheritance from `lean-effect-macro` (closeout record, Nov 29 2026)

- `lean-effect-macro` closed core-only with `generate.py` at 8,869 lines (up from 7,216 at start). Step vii deleted the 10 globally-dead emission builders, but the per-shape gated macro emitters added during migration outweigh them by line count.
- The deletion that matters was NOT vii's: `lean-effect-macro` proved each shape inside the macro (one shape per box, statement-diff gate, TAP green every landing). This change's job is to delete the machinery that proved them: the `prepare()` dispatch, the `_prepare_*` routing, the Python call-graph dep-list computation, and the surviving shape emitters (`_emit_spec_normal`, `_emit_spec_recursive`, `_emit_spec_cond`) once their tactic equivalents land for lib words.
- Do not re-litigate macro statement shapes here — they are verified. Delete monotonically per the order in 1.2 with the parsed-equal TAP gate after each deletion.

## 1. Uniform emission + clean failures

- [x] 1.1 In `lean-proof/Fbm/Prover.lean`, verify `fbm_verify` fails clean (word-naming `needs @by-proof`-style error) on every currently-parked shape; add missing clean errors where the tactic currently stalls or loops. Gate: parked words fail identically before/after (TAP `not ok` with clean message, no hangs). (Done Nov 29, 2026, read-only audit: every parked shape already fails clean via a word-naming `needs @by-proof`-style error — split depth cap, deferred, no-progress, iteration limit, plus the macro tdiv-countdown Python-path error. Zero parked shapes stall or loop, so no code change was needed and none was made. Baseline at audit: `lake build` clean, `chomp test:lean` 162/162.)
- [ ] 1.2 BLOCKED (Nov 29, 2026) — In `lean-proof/generate.py`, replace the `prepare()` dispatch with the uniform path (parse → `Prog` → `fbm_effect` → `by fbm_verify`, no deps). Delete `_prepare_*` methods in the suggested order (straight-line → cond/direct → recursive → compose/computed-flag/between → where-existential), running the parsed-equal TAP gate after each deletion: all previously-green theorems identical, parked words parked via tactic errors.
  - **Smallest deletion unit for the cond router:** `atan_shared_abs_pair` alone pins `_prepare_runq_cond` — decoupling (`generate-decoupling`, Nov 29 2026) moved every macro-path cond reader off it, but `emit()` still routes that one lib word to `_emit_spec_cond`, which consumes `runq_in_stack`/`runq_out_stack`/`runq_cond_binders`/`runq_prog_app`/`spec_lit_bodies`. Migrating that word (or retiring the Python builder) unblocks the whole cond router; `_prepare_runq`, `_prepare_runq_direct`, `_prepare_runq_between` and `prepare_quot` already have no emission readers and can be deleted first.
  - **Why blocked (census evidence).** An instrumented call census across both inputs (`build/prelude.flat.ff` + primitives) found every router live, so "delete the dead routing first" has nothing to delete: prelude `_prepare_recursive` 18, `_runq` 6, `_cond` 8 / `_multi` 2, `_direct` 2, `_between` 1, `_compose` 2, `_cf` 2; emitters normal 37 / recursive 6 / cond 1 / `fbm_effect` 63; primitives quot 4. Deleting any `_prepare_*` is also blocked by shared state, not just by use: the `EmitCtx` flags each prepare sets are still read by `_fbm_effect_migratable` and the `_emit_fbm_effect_*` tail, so removing a prepare without decoupling breaks the macro path. This is a refactor prerequisite, not a deletion order problem.
- [ ] 1.3 BLOCKED (Nov 29, 2026) — Delete the Python call-graph dep-list computation (topological `Prog`-emission order stays). Verify no emitted file references removed helpers.
  - **Why blocked (measured cut, reverted).** The widest cut was attempted: stop emitting transitive callee deps, shrinking `fbm_verify [Prog, callees]` to `fbm_verify [Prog]`. Regeneration was dep-only (102 differing lines, primitives zero diff, generator reported 0 problems), but the TAP gate failed prelude 127/128: the single failure was test 122 `ilog_effect`, whose `@by-induction` base arm needs the callee lemmas `ge not zero_ branch choose rot bury swapd` that the Python walk supplied. `generate.py` was reverted (`git checkout --`) per the STOP rule; post-revert `lake build` clean and `chomp test:lean` 162/162 re-verified, tree with no diffs. So the dep list is load-bearing behavior, not cosmetic: the countdown skeleton consumes an explicit dep list for its base arm. See HELP.md (`@by-induction`) for the durable note. Refined further Nov 29, 2026 (`tdiv-countdown` probe): the skeleton only needs its own arm lemma, so the recomputation below is now a syntactic rule (unblocker (ii)) rather than the walk.

## 1b. Predecessors for 1.2 / 1.3 (unblockers)

Both are separate pieces of work; 1.2 and 1.3 resume only after them, and this change is gated-but-open rather than abandoned.

- (i) **Decoupling change — `fbm_effect` emission stops reading `_prepare_*` flags.** Move the flag decisions the macro tail needs (`_fbm_effect_migratable`, `_emit_fbm_effect_*`) off the shared `EmitCtx` state that the prepares populate, so a `_prepare_*` can be deleted without changing macro-path emission. Until then every prepare is pinned by the emitter, regardless of its own call count. Gate: byte-identical regenerated output across both inputs, then 1.2's deletion order resumes.
- (ii) **Countdown arm deps — a syntactic rule (measured and landed Nov 29, 2026 by `tdiv-countdown` 1.1).** The division-countdown skeleton does not need the call-graph walk; its arms take fixed lists:

  | case | emitted dep list |
  |---|---|
  | recursive arm (`by_cases` true: `1 < N` for `shr`, `10 ≤ N` for `tdiv`) | `[<word>Prog, branch_effect_1, ih_call, ih]` |
  | base arm (`by_cases` false) | `[<word>Prog, branch_effect_2]` |

  **Precondition (load-bearing):** the word body is written `[rec] [base] branch` with the guard true on recursion. The skeleton does not inspect which quotation recurses; that fixed orientation is what makes the arm index syntactic rather than semantic — a future countdown word must keep it.

  Derived from the skeleton, not per word: `branch_effect_1` is `branch`'s true-arm lemma (`hf : F ≠ 0`, body `B1`), `branch_effect_2` its false-arm lemma (`hf : F = 0`, body `C1`), and the skeleton's `by_cases` always puts recursion in the true case. Measured: that exact emission gives `chomp test:lean` 162/162 PASS. **One remaining Python-path user, `ilog`** — `ilb` already emits via `fbm_effect … @by-induction N >> 1` (no deps). The by-2 skeleton and the generic fallback keep `deps + hbodies` (no by-2 theorem is emitted; `__tail_loop` is parked); they are deliberately unmeasured and get their own box if they ever need the rule.

  For 1.3: both division-countdown arms stop reading `deps`, so a full-suite failure after the walk is deleted can no longer come from countdown induction. They are not the last consumer — 1.2's `_emit_spec_*` emitters and the `fbm_effect` tail still read the walk — so 1.3 still follows 1.2.
  - *Superseded:* the dep-free tactic route and its measured four-variant park are recorded in `openspec/changes/tdiv-countdown/design.md`.

## 2. Regression + docs

- [ ] 2.1 Full regression: `chomp test:lean` green, parsed-equal TAP vs pre-change baseline (green + parked, all suites: core, primitives, math, prelude).
- [ ] 2.2 Update `lean-proof/README.md` + `lean-proof/HELP.md`: uniform pipeline docs; "clean problem" redefined as a Lean error (word-naming, tactic-raised) rather than a generator refusal; deletion-order table for future repertoire additions.
