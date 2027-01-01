# lean-effect-prover delta: verified rewrite optimizations

### Requirement: TS optimizer rewrites proven as Spec lemmas

The prover SHALL carry machine-checked `Spec` lemmas for the TS compiler optimizer peephole rules that are sound under the current `Fbm.Interp` semantics: null sequences, algebraic identities, swap-commutativity, and push-dup constant propagation. Rules depending on opcode/defs identity, IO/oracle consumption, or inlining SHALL be documented as deferred with reasons, not silently omitted.

#### Scenario: Identity sequence word proves through automation

- **WHEN** a word body is an identity rewrite sequence (e.g. `swap swap`, `dup drop`, `q< q>`)
- **THEN** its effect proves through `fbm_verify` composition, with the rewrite lemma available as a prover-internal candidate in both ambient and sealed modes

#### Scenario: Algebraic identity word proves

- **WHEN** a word body is `0 +`, `1 *`, `swap +`, or another algebraic rewrite
- **THEN** its stated effect proves without new syntax, and proven counts do not drop
