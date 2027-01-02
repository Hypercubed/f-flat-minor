# lean-effect-prover delta: verified rewrite optimizations

### Requirement: TS optimizer rewrites proven as prelude words

The TS compiler optimizer peephole rules that are sound under the current `Fbm.Interp` semantics SHALL be stated in `ff/lib/rewrites.ff` as synthetic private words with `@effect` annotations (null sequences, algebraic identities, swap-commutativity), loaded implicitly as a prelude like `ff/lib/primitives.ff`: assumed trusted base counted separately as rewrites in other checks, proven against the interpreter semantics when `rewrites.ff` itself is the check target (gate run), never in the admissions ledger or proven-modulo headline. The emitter SHALL register rewrite effect theorems as candidates in every sealed allowance. Rules depending on opcode/defs identity, IO/oracle consumption, push-dup candidate shape, or inlining SHALL be documented as deferred with reasons, not silently omitted.

#### Scenario: Identity sequence word proves through automation

- **WHEN** a word body is an identity rewrite sequence (e.g. `swap swap`, `dup drop`, `q< q>`)
- **THEN** its effect proves through `fbm_verify` composition, with the rewrite candidate available in both ambient and sealed modes

#### Scenario: Algebraic identity word proves

- **WHEN** a word body is `0 +`, `1 *`, `swap +`, or another algebraic rewrite
- **THEN** its stated effect proves without new syntax, and proven counts do not drop

#### Scenario: Rewrite does not bypass a sealed callee contract

- **WHEN** a sealed caller's callee body is a rewrite sequence (e.g. `idpos: 0 +`) but its contract is weaker than the caller's stated effect
- **THEN** ordinary allowed callees compose first, the sealed-head check refuses the sealed definition by name before any rewrite candidate is tried, and the caller fails sealed; a word whose own body is `0 +` still proves
