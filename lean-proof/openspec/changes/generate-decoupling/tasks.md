# Tasks

## 1. Decouple emitters (one per box, gated each)

- [ ] 1.1 For each `_emit_fbm_effect_*` path (use the census inventory: runq/cond/branch/between/compose/cf tails, quot fields, rec parts, cond_lean/witness bridges): compute inputs locally on the uniform path; verify regenerated output byte-identical + suite green; leave the `_prepare_*` router intact. Park with reason if decoupling needs state restructuring.
- [ ] 1.2 `ilog` dep chain untouched throughout (tdiv-countdown change owns it). Verify `ilog` TAP identical after every box.

## 2. Regression + closeout

- [ ] 2.1 Full suite green, byte-identical regen across all inputs. Record the decoupled inventory (which emitters no longer read prepare state) for thin-generator's deletion pass.
- [ ] 2.2 Update HELP.md if any emitter behavior documentation changed (should be none — refactoring only).
