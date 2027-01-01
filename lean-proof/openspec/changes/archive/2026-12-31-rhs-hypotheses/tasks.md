# Tasks: rhs-hypotheses (Option C1)

- [x] 1.1 Emitter: parse `requires hname : <Lean prop>` (multiple `requires` clauses; unnamed keeps `hw`), emit named hypotheses as trailing `with` binders after slot contracts; forbidden-token and manifestly-unsatisfiable checks on the proposition.
- [x] 1.2 Emitter: stable `out_code`/`out_body` names for sequence/constructed-quotation outputs (reserved against effect variables), author `ensures` nested inside the output-body existential; bound-object references in `requires`/`ensures` are raw Lean, unbound/reserved references are clean problems.
- [x] 1.3 Guards: public laundering lint (input-reference required, output/internal references rejected), `+IO` named-hypothesis rejection, clean rejection with `@by-shape` / quotation primitives / `else ERROR` / snapshots; allowance inference includes contract-named helper lemmas.
- [x] 2.1 Pins (a)–(e): ensures-side naming proves + composes downstream; requires-side witness caller discharges and undischarged caller fails naming the hypothesis; vacuous public hypothesis without witness rejected by the gate scan; laundering rejected; `+IO` draw hypothesis rejected. Pins gate lists public named hypotheses beside the ledger headline.
- [x] 3.1 `in` `@by-proof` attempt naming input/output body contracts; discharge or sharpen blocker to a named missing lemma. Re-check `last`, then `map`/`filter`/`reverse`/`tail`/`first` cascade; discharge what closes.
- [x] 3.2 EFFECT-GUIDE section: C1 syntax, ensures-preference, witness rule, `maybe_prime?` negative example.
- [x] 4.1 Validate: lake build Fbm, pins exit 0, full gate counts; ledger regenerated, proven count does not drop; sync spec delta and archive change.
