# Tasks

## 1. getc with an input-stream model

- [ ] 1.1 Add the `getc` `@effect` in `ff/__tests__/primitives.test.ffp` (or the lib file that owns it), following the macro's existing `getc` requirements (`io` flag, empty input, single output, `ensures` range) with EOF → 0 matching `step`. Verify it emits and elaborates.
- [ ] 1.2 Document the `getc` input-stream model in HELP.md (EOF → 0, the `ensures` range rule).

## 2. Trace/oracle threading through composition (acceptance: one defined word with IO)

- [ ] 2.1 Probe-first: hand-write the trace/oracle-threaded composition for a defined word calling an IO primitive in `/tmp` probes (trace concatenation, oracle draws in order, nested `execQ_append`), confirming the effect states the trace and oracle consumption.
- [ ] 2.2 Generalize into the composer path (`fbm_effect` tail + `fbm_verify` composer-side application support): carry `In`, `Oracle`, and `List IOAction` through `execQ_append`. Lift the emitter's IO refusal for words whose trace/oracle is threaded (unthreaded IO words still refuse as a clean problem). Define the proving-example word (a defined word calling an IO primitive, in the primitives test file or a lib word if one is the right home) whose effect states its trace/oracle consumption; TAP `ok`, suite green.
- [ ] 2.3 Document IO inside defined words in HELP.md (the trace/oracle threading rule, the `getc` EOF rule, the refusal's remaining scope).

## 3. Regression

- [ ] 3.1 Full suite green (math + primitives + prelude), parsed-equal TAP except the new `getc` theorem and the proving-example theorem. Revisiting the `@by-shape`/`@by-axiom` IO workarounds (`__nrand`, `__witness_seed`, `__putn0`, `nputn`, `qputn`) and runtime/CLI work are explicitly out of scope (follow-ups).
