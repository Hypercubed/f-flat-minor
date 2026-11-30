# Tasks

## 0. Gate (do first)

- [ ] 0.1 Confirm branch `lean` @ 3518ec4 (or later): `git status` clean, `chomp test:lean` 162/162 PASS before any edit. If red, stop — this change waits. Verified 2026-11-29 on the review VM at `626af6a` (chomp replicated by hand: `lake build` 80s + `prove` 113s, 162/162 PASS) — see `evidence.md` §1. Baseline inventory (141 `@effect` lines, per-file counts, syntax counts) is in `evidence.md` §2–§5.
- [ ] 0.2 Re-verify evidence on disk: W1–W4 reports (`/home/jmh/.hermes/cache/scratch/fbm-probes/W{1,2,3,4}-REPORT.md`) + macro-path probe outputs (`probe_mchoose/mysort2/myloop/mrangecount .macro.lean.out`, all `fbm_effect ... : done`, zero errors; method: `ff-preprocess.sh --pp node INPUT.ff`, scratch generator with named gate lines widened, `lake env lean` direct). These are regression data for the new checker, not gates for box deletion (withdrawn path). If missing, re-run per the report headers before proceeding.

## 1. Prototype — minimal emitter + generic checker (the core deliverable)

- [ ] 1.1 New minimal emitter (new file alongside `generate.py`, ~200 lines for the prototype families): parse `@effect` + defs → emit `Prog` def + one `fbm_effect` declaration. Scope at prototype time: plain/stack effects, single-`?` cond effects with `ensures`, loop-plain `requires` + verbatim `@by-proof` (the `choose`/`loop`/`range`/`count` shapes); `where`+`eval` combos, 3+-`eval`, computed-flag, IO, and `requires`-on-`?` expand during migration (boxes 2.2–2.3), not at prototype. No flags, no routing, no shape predicates, no proof search. Primitives-only special-casing. Agreed scope additions 2026-11-30 (JAIC, evidence.md §19): `@by-proof` verbatim splice substitutes the word's own Prog name; `@lean` blocks carried verbatim; `else ERROR` emits SpecErr (or the `fbm_effect … error` macro form); quot-slot outputs accept `..R C`; the W3 grammar gates (ensures-LHS-not-input, requires-before-ensures) stay as fenced front-end parser rules.
- [ ] 1.2 Generic eval-point rule in Lean: quotation-body hypothesis applied at the eval dispatch stack with leftover fuel/queue/frame. **Mechanism proven in spike 2026-11-29 — see `evidence.md` §6; not yet ported.** Generic ∀ body hypotheses (`∀ (R0 qq0 : Stack), Spec body …`) + 31-line `atomicAssumption` extension (∀-instantiate + retry `isDefEq`, guarded to data binders and `Spec`/`SpecExact` bodies). No prefix simulation is needed — the unifier derives the dispatch stack — and candidate (A) macro-emitted dispatch terms is not needed and must not land. Remaining work: port the patch into the real `Fbm/Prover.lean` (regression gate 162/162) and the emitter change (generic ∀ body hyps). Convergence test: `myorelse`/`mydip` GREEN via the new checker under (B), not (A) — **GREEN in spike 2026-11-29, see `evidence.md` §12** (both patched-GREEN, both unpatched-FAIL, so they need the patch). Remaining work: port the patch into the real `Fbm/Prover.lean` (regression gate 162/162) and the emitter change (generic ∀ body hyps).
- [ ] 1.3 Prototype gate UNDER (B): `choose`, redefined-`choose` (different implementation, same effect — the test the withdrawn plan fails), `bi2`, `loop` GREEN from scratch through the new checker with the Lean-side rule in place. **Spike status 2026-11-29: GATE GREEN in spike — all four words. `bi2` GREEN under the patched tactic (generic hyps); `choose` GREEN; redefined-`choose` GREEN in three verified forms (via `branch`, via helper, arithmetic — all interpreter-verified); `loop` + `_loop` GREEN. Key finding: redefined-`choose` does NOT need the (B) patch — it proves under the unpatched tactic; the blocker was `generate.py` refusing to emit them (parked: runQ needs a `when` clause / takes no `where` clause yet). See `evidence.md` §9. `myorelse`/`mydip` fresh-name probes under (B) are now GREEN in spike — see `evidence.md` §12.** If (A) is used to unblock the prototype, the prototype is NOT closed until (B) lands and `myorelse`/`mydip` go green under (B); per the spike, (A) is not needed — do not use it. Old 162-theorem suite parsed-equal alongside (untouched `generate.py`).

## 2. Migrate core word by word

- [ ] 2.1 Migrate families in probe-backed order (cond, plain, loop-plain, assume-list first — macro-path probes already GREEN there): each word proves via the new checker, parsed-equal TAP at each step. Parked 15 migrate per evidence.md §19 order (recursion-family first, hyperops last; `__series_step` stays parked until eval handling is proven on effected words; `__nrand`/`__witness_trivial?` with the IO rule).
- [ ] 2.2 Branch/between/compose next: `mybranch`/`mybetween`/`mybi`/`mybi2` via the new checker; RED families report the per-family blocker (no Python fallback built — global rule).
- [ ] 2.3 Runq/computed-flag via the eval-point rule once (B) lands (convergence test from 1.2).

## 3. Delete the old routing layer at the coverage criterion

**ON HOLD (user decision, 2026-11-30 09:21 MST):** do not delete
yet. The coverage criterion is met (§20: core + primitives
GREEN via the new path, parsed-equal TAP modulo ilog), and the
deletion is measured (old routing 4,671 lines + macro tails 936;
wholesale delete nets −6,783), but deletion strands `ilog` and
turns `test:lean` red until the macro handles tdiv countdowns.
Hold until that macro extension lands (JAIC's territory), then
revisit. Boxes left unchecked per the standing rule.

- [ ] 3.1 Criterion: new checker covers core (all core.ff + primitives words GREEN via the new path, parsed-equal TAP). Then delete: per-word gates, `_fbm_effect_*` lib-word flags, `_prepare_*` machinery, `_sim_runq*` simulators, per-word macro tails, L7847 catch-all (becomes word-naming clean problem).
- [ ] 3.2 Residual-emitter deletion (`_emit_spec_normal/_recursive/_cond` functions) owned here when their last users migrate — not a follow-up.
- [ ] 3.3 Measure at deletion: two numbers (name-gated lines deleted — gate scope + file net; proof logic moved to Lean). No number pinned without a measured scratch-copy cut.

## 4. Pins + docs + closeout

- [ ] 4.1 Pin sugar↔explicit equivalence (`zero?` both spellings GREEN, W3b) and caught-false (`nip` → `GOAL: B = A`, W3a) as permanent regression probes.
- [ ] 4.2 Name tdiv orientation assumption out of scope at whatever gate it touches (fix owned by the countdown thread).
- [ ] 4.3 Update `HELP.md` (contract-system docs: gradual opt-in, escape hatches, tool boundary, primitives-only-flags rule), `README.md` (pipeline: parse → emit → generic Lean check → clean problem / terminal `needs @by-proof`).
- [ ] 4.4 `openspec validate` clean; attach probe reports + prototype outputs as evidence; archive per repo playbook.
