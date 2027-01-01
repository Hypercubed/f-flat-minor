# Tasks

## 1. Nested-times composer (acceptance: one proving example)

- [ ] 1.1 Probe-first: hand-write the nested composition for a twice-nested `times` shape in `/tmp` probes (inner `times` effect applied as a lemma inside the outer `times` induction, nested `execQ_append`), confirming the inner lemma applies and the fuel bound closes.
- [ ] 1.2 Generalize into the composer path (`fbm_effect` tail + `fbm_verify` composer-side application support) for the nested-`times` shape. Decide and record the fuel-accounting rule (outer bound covering inner iterations) in the implementation. Define the proving-example word (in `ff/lib/core/core.ff`, or a test file if a core word is the wrong home) that applies a quotation twice-nested via `times`; TAP `ok`, suite green.
- [ ] 1.3 Document the nested-`times` composer in HELP.md (the nested shape, the fuel-accounting rule, the clean-problem boundary).

## 2. Regression

- [ ] 2.1 Full suite green (math + primitives + prelude), parsed-equal TAP except the new proving-example theorem. `ensures` on nested `times` and general n-eval composition are explicitly out of scope (follow-ups).
