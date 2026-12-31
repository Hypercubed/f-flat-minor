## ADDED Requirements

### Requirement: Primitives prelude, target proves

Primitive `@effect` declarations SHALL live in one effect-only file, `ff/lib/primitives.ff`, and nowhere else. The emitter SHALL load it implicitly as a prelude for every check whose target is not the primitives file itself, without any lib file including it explicitly: its effects SHALL be emitted as assumed axioms (the trusted base) with the same names and statements, counted separately as primitives and never in proven or assumed totals, and SHALL NOT enter the admissions ledger, the public admission cap, or proven-modulo closure. When `ff/lib/primitives.ff` is itself the check target, no prelude SHALL be prepended and its effects SHALL be proven against the Lean interpreter semantics, so the primitive contracts are validated rather than assumed in their own run; the gate SHALL check the primitives file directly in prove mode. An input already containing the primitives segment SHALL NOT load it twice.

#### Scenario: Library check assumes primitives

- **WHEN** a library file is checked and its words use primitive tokens
- **THEN** the primitive effect axioms are present in the generated Lean as the trusted base, the count line reports them separately as primitives, and proven/assumed counts cover only the target and imported library words

#### Scenario: Primitives check proves primitives

- **WHEN** `ff/lib/primitives.ff` is the check target
- **THEN** every primitive effect is proven against interpreter semantics and none is assumed, so a false primitive contract fails its own run

#### Scenario: Trusted base is not an admission

- **WHEN** the admissions ledger and proven-modulo headline are derived
- **THEN** primitive assumptions appear in neither, and the trusted-base size is reported beside the headline derived from `primitives.ff`

### Requirement: +IO capability flag

An effect SHALL declare IO capability with the `+IO` flag on the RHS of the picture, immediately after the output stack and before any `requires`/`ensures` clause, with the same placement, unknown-flag, and duplicate-flag rejection as `+CONS`. The IO primitives `putc`, `getc`, `putn`, `.`, `clock`, `rand`, and `exit` SHALL declare `+IO` in `primitives.ff`, and `cons` SHALL declare `+CONS` there. A caller of a `+IO` word or IO primitive, transitively through uneffected intermediates with quotation-literal mentions counted, SHALL declare `+IO` on each of its effects; the emitter SHALL check this over the definition token graph, with flagged-word seeds read from the loaded effects including the primitives prelude rather than hardcoded lists, and SHALL report violations as problems with no theorem emitted. `+IO` SHALL NOT by itself make a proved defined word using an IO primitive provable: while the IO trace is not modeled, such a word is refused unless admitted, with the blocker named. `+QUEUE` SHALL remain rejected as specified but not yet implemented.

#### Scenario: IO cascade violation rejected

- **WHEN** a word's body calls `putc` (or a `+IO` word) and its effect does not declare `+IO`
- **THEN** the emitter reports a cascade violation problem and emits no theorem for that effect; adding `+IO` clears the cascade violation; an admitted caller then emits its axiom, while an unadmitted caller remains blocked by the unmodeled IO trace

#### Scenario: Rand chain declares +IO

- **WHEN** the primes rand-oracle chain and its exact caller `prime?` carry effects
- **THEN** each declares `+IO`, since execution draws `rand`, while their admitted/exact contract status is unchanged
