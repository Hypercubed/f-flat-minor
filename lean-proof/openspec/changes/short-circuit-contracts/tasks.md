# Tasks: short-circuit-contracts

Probe complete (2026-12-22); implementation not started. See design.md for measured results.

- [x] Probe: characterize current `or_else`/`and_also` translation and why conditionality is inexpressible
- [x] Probe: conditional body hypothesis — statement true, prover strands final `Spec C_body` goal (does not instantiate conditional hypothesis)
- [x] Probe: split decided-arm effects — all four arms seal with matching-branch-arm allowance
- [x] Probe: negative control — evaluate-both rewrite (`bi` + `or`) errors on crashing second body where `or_else` returns `1` (concrete `execQ`, `by decide`)
- [x] Probe: caller with crashing second quotation composes sealed through decided arm
- [x] Probe: emitter check — split arms prove ambiently per word alone; sibling-arm interaction breaks ambient proof when both words split
- [ ] Prover: sibling-arm selection by `requires` discharge (sealed allowance + ambient auto-callee), pin-covered incl. induction-skeleton branch guard regression
- [ ] `core.ff`: split `or_else`/`and_also` effects; move `choose`/`branch` above them; ambient verdicts unchanged file-wide
- [ ] Pins: crashing-second-quotation caller; rewrite refused for decided arm; ambient interaction
- [ ] Re-measure sealing audit; core baseline/mode from measurement (expected debt 4 → 0, graduation to enforced)
- [ ] Docs: EFFECT-GUIDE/HELP short-circuit contract form; free-flag blocker text updated
- [ ] Full gate 21/1613 PASS (explain count changes: +2 effect theorems), pins OK, interp tests pass
