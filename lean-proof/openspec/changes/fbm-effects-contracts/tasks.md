# Tasks

## 0. Gate (do first)

- [ ] 0.1 Confirm branch `lean` @ 3518ec4 (or later): `git status` clean, `chomp test:lean` 162/162 PASS before any edit. If red, stop — this change waits.
- [ ] 0.2 Re-verify evidence on disk: W1–W4 reports (`/home/jmh/.hermes/cache/scratch/fbm-probes/W{1,2,3,4}-REPORT.md`) + macro-path probe outputs (`probe_mchoose/mysort2/myloop/mrangecount .macro.lean.out`, all `fbm_effect ... : done`, zero errors; method: `ff-preprocess.sh --pp node INPUT.ff`, scratch generator with named gate lines widened, `lake env lean` direct). These are regression data for the new checker, not gates for box deletion (withdrawn path). If missing, re-run per the report headers before proceeding.

## 1. Prototype — minimal emitter + generic checker (the core deliverable)

- [ ] 1.1 New minimal emitter (new file alongside `generate.py`, ~200 lines for the prototype families): parse `@effect` + defs → emit `Prog` def + one `fbm_effect` declaration. Scope at prototype time: plain/stack effects, single-`?` cond effects with `ensures`, loop-plain `requires` + verbatim `@by-proof` (the `choose`/`loop`/`range`/`count` shapes); `where`+`eval` combos, 3+-`eval`, computed-flag, IO, and `requires`-on-`?` expand during migration (boxes 2.2–2.3), not at prototype. No flags, no routing, no shape predicates, no proof search. Primitives-only special-casing.
- [ ] 1.2 Generic eval-point rule in Lean: quotation-body hypothesis applied at the eval dispatch stack with leftover fuel/queue/frame. Candidate (A) macro-emitted dispatch terms (explicitly temporary) converging to candidate (B) Lean-side prefix simulation. Convergence test: `myorelse`/`mydip` GREEN via the macro path under (B), not (A).
- [ ] 1.3 Prototype gate UNDER (B): `choose`, redefined-`choose` (different implementation, same effect — the test the withdrawn plan fails), `bi2`, `loop` GREEN from scratch through the new checker with the Lean-side rule in place. If (A) is used to unblock the prototype, the prototype is NOT closed until (B) lands and `myorelse`/`mydip` go green under (B); old 162-theorem suite parsed-equal alongside (untouched `generate.py`).

## 2. Migrate core word by word

- [ ] 2.1 Migrate families in probe-backed order (cond, plain, loop-plain, assume-list first — macro-path probes already GREEN there): each word proves via the new checker, parsed-equal TAP at each step.
- [ ] 2.2 Branch/between/compose next: `mybranch`/`mybetween`/`mybi`/`mybi2` via the new checker; RED families report the per-family blocker (no Python fallback built — global rule).
- [ ] 2.3 Runq/computed-flag via the eval-point rule once (B) lands (convergence test from 1.2).

## 3. Delete the old routing layer at the coverage criterion

- [ ] 3.1 Criterion: new checker covers core (all core.ff + primitives words GREEN via the new path, parsed-equal TAP). Then delete: per-word gates, `_fbm_effect_*` lib-word flags, `_prepare_*` machinery, `_sim_runq*` simulators, per-word macro tails, L7847 catch-all (becomes word-naming clean problem).
- [ ] 3.2 Residual-emitter deletion (`_emit_spec_normal/_recursive/_cond` functions) owned here when their last users migrate — not a follow-up.
- [ ] 3.3 Measure at deletion: two numbers (name-gated lines deleted — gate scope + file net; proof logic moved to Lean). No number pinned without a measured scratch-copy cut.

## 4. Pins + docs + closeout

- [ ] 4.1 Pin sugar↔explicit equivalence (`zero?` both spellings GREEN, W3b) and caught-false (`nip` → `GOAL: B = A`, W3a) as permanent regression probes.
- [ ] 4.2 Name tdiv orientation assumption out of scope at whatever gate it touches (fix owned by the countdown thread).
- [ ] 4.3 Update `HELP.md` (contract-system docs: gradual opt-in, escape hatches, tool boundary, primitives-only-flags rule), `README.md` (pipeline: parse → emit → generic Lean check → clean problem / terminal `needs @by-proof`).
- [ ] 4.4 `openspec validate` clean; attach probe reports + prototype outputs as evidence; archive per repo playbook.
