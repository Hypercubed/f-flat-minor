# Tasks: short-circuit-contracts

Probe complete (2026-12-22); implementation complete (2026-12-23). See design.md for probe and implementation results.

- [x] Probe: characterize current `or_else`/`and_also` translation and why conditionality is inexpressible
- [x] Probe: conditional body hypothesis — statement true, prover strands final `Spec C_body` goal (does not instantiate conditional hypothesis)
- [x] Probe: split decided-arm effects — all four arms seal with matching-branch-arm allowance
- [x] Probe: negative control — evaluate-both rewrite (`bi` + `or`) errors on crashing second body where `or_else` returns `1` (concrete `execQ`, `by decide`)
- [x] Probe: caller with crashing second quotation composes sealed through decided arm
- [x] Probe: emitter check — split arms prove ambiently per word alone; sibling-arm interaction breaks ambient proof when both words split
- [x] Prover: sibling-arm selection by `requires` discharge (sealed allowance + ambient auto-callee), pin-covered incl. induction-skeleton branch guard regression — `dischargeSideGoals` in `tryAutoCallee` (both strict and okBody commit paths): ground the flag binder from the body contract (name-guided assumption, then lookup discharge, then nested verify for concrete bodies, skipped under `ih`), then every determined pure side goal (`requires`, `lookup`) and every `False` goal must discharge or the arm rolls back
- [x] `core.ff`: split `or_else`/`and_also` effects; move `choose`/`branch` above them; ambient verdicts unchanged file-wide (54 proven, all ok)
- [x] Pins: crashing-second-quotation caller; rewrite refused for decided arm; ambient interaction — `pins/short-circuit-contracts.ff`, ambient and sealed, only `undw`/`rewritew`/`badcallw` fail
- [x] Re-measure sealing audit; core baseline/mode from measurement — core debt 4 → 0, total 45 → 41, leaking 14/153 → 12/155, no file debt rises; core stays `audit` at debt 0 (sealed run still fails on pre-existing `empty?`/`count`, also failing pre-split), so no graduation to enforced yet
- [x] Docs: EFFECT-GUIDE/HELP short-circuit contract form; free-flag blocker text updated
- [x] Full gate Files=21 Tests=1655 PASS (+42 over 1613: the +2 split-arm theorems counted in every gate file importing core, core itself included), pins OK, `lake build Fbm` green, interp via bun: core suite passes, or_else/and_also spot checks return 1/5/0/5 with crashing second quotations unevaluated; primes suite still hangs/spams on the pre-existing lean regression PR #94 fixes (not merged, undisturbed)
