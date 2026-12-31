# Spec Delta

## MODIFIED Requirements

### Requirement: Grow-flag defs-growth postcondition

An effect SHALL declare defs growth explicitly with the `+CONS` capability flag immediately after the `word:` prefix on the `@effect` line (e.g. `@effect compose: +CONS [..F -- ..S] [..S -- ..T] == [..F -- ..T]`). A `+CONS` effect's postcondition SHALL state defs extension (`∃ extra : Defs, d' = defs ++ extra`, existing lookups stable via `lookup_ext`) instead of defs equality. An unflagged effect SHALL keep the `d' = defs` postcondition unchanged. Growth SHALL NOT be inferred: a sequence/code-slot output without `+CONS` SHALL be an emitter error naming the missing flag. A caller of a `+CONS` word or of the `cons` primitive, transitively through uneffected intermediates, SHALL declare `+CONS` on each of its effects (cascade rule); the emitter SHALL check this over the definition token graph (quotation-literal mentions count) and report violations as problems with no theorem emitted. The `cons` primitive SHALL declare `+CONS` and keep its exact appended-body statement. `+CONS` SHALL NOT combine with `ERROR`/`io`/`exit` statement kinds, and `eval`/`?` SHALL reject it. The capability-flag syntax SHALL also specify `+IO` (the word may perform IO — print/put/read/write/open/close/exit/rand/clock — so acts/input/oracle postconditions may change) and `+QUEUE` (net queue growth: the queue postcondition is extension rather than `q' = qq`), with the same cascade shape; until their postcondition mechanisms land, the emitter SHALL reject `+IO`/`+QUEUE` as specified but not yet implemented, and SHALL reject unknown or duplicated capability flags.

#### Scenario: Construction word declares +CONS

- **WHEN** `unit` carries `@effect unit: +CONS A == [A]` and its body conses a new quotation body onto defs
- **THEN** the postcondition `∃ extra, d' = defs ++ extra` holds with the appended body, where `d' = defs` was unreachable, and the existential output code looks up in `d'` to a body pushing `A`

#### Scenario: Missing flag on sequence output rejected

- **WHEN** an effect states a sequence-slot output `[..EXPR]` without `+CONS`
- **THEN** the emitter reports a problem naming the missing `+CONS` flag and emits no theorem for that effect

#### Scenario: Cascade violation rejected

- **WHEN** a word's body calls a `+CONS` word (or `cons`) and its effect does not declare `+CONS`
- **THEN** the emitter reports a cascade violation problem and emits no theorem for that effect; adding `+CONS` to the caller restores emission with the extension postcondition

#### Scenario: Existing lookups survive growth

- **WHEN** a caller holds `lookup defs Q = some body` and composes through a `+CONS` callee ending in defs `d'`
- **THEN** `lookup d' Q = some body` still holds (`lookup_ext`), so the caller's slot hypotheses remain dischargeable across the callee

#### Scenario: Unflagged effects unchanged

- **WHEN** an effect does not declare `+CONS`
- **THEN** its postcondition still requires `d' = defs` exactly, and existing proofs and caller obligations do not move

#### Scenario: +IO and +QUEUE specified, not implemented

- **WHEN** an effect declares `+IO` or `+QUEUE`
- **THEN** the emitter reports that the flag is specified but not yet implemented (only `+CONS` is implemented) and emits no theorem for that effect

### Requirement: Seq construction and wrapper words restated at full statement strength

The eleven public words `unit`, `pair`, `stack`, `compose`, `in`, `map`, `filter`, `reverse`, `tail`, `first`, `last` in `ff/lib/seq/seq.ffp` SHALL be restated at full statement strength under the output-slot elaboration, elementwise models, and the `+CONS` capability flag, with the `+CONS` cascade annotated through their callers (`reduce_l!`, `foldl!`, `foldr`, `foldl`, `sum`, `product`, `length`, `emptyq?`); none of the eleven SHALL remain `@by-shape`: `unit: +CONS A == [A]`, `pair: +CONS A B == [A B]`, `stack: +CONS ..R == [..R]` (these three and the wrappers routing through `stack` carry the empty-quotation premise `requires lookup defs 0 = some []`, since cons-onto-code-0 construction is only correct under that invariant), `compose: +CONS [..F -- ..S] [..S -- ..T] == [..F -- ..T]`, `in: +CONS [..F -- ..F ..O] == [..X -- ..X ..O]`, `map: +CONS [..A] [A -- B] == [..map([A -- B], ..A)]`, `filter: +CONS [..A] [A -- B] == [..filter([A -- B], ..A)]`, `reverse: +CONS [..E] == [..reverse(..E)]`, `tail: +CONS [H ..T] == [..T]`, `first: +CONS [H ..T] == H`, `last: +CONS [..H T] == T`. Each word SHALL be discharged where its proof closes; where it does not close it SHALL be `@by-axiom` with the justification naming the exact remaining blocker (parked callee contract, specific head-composition step, missing projection shape), never generic prover-gap. Private helpers (`__map`, `map!`, `__filter`, `filter!`, `head!`, `tail!`) SHALL be proved only where a public discharge is shown to need their contract, per the private-effect policy. Proven-modulo taint through still-admitted callees SHALL be derived from proof-term axiom closure, and the admissions ledger SHALL be regenerated with the `@by-shape` migration distinguished from new admissions. Proven count SHALL NOT drop.

#### Scenario: Compose exact under +CONS cascade

- **WHEN** `compose` carries an exact `+CONS` statement (discharged), `in`/`last` carry exact `+CONS` statements admitted `@by-axiom`, and downstream `length`/`emptyq?`/`sum`/`product` declare `+CONS`
- **THEN** `sum`/`product`/`foldl!` composition closes through the extension postcondition without any caller claiming `d' = defs`, `length`/`emptyq?` stand exact `@by-axiom` with the empty-quotation premise and the stack-capture blocker named (their previous conditional status rested on the vacuous `@by-shape` `last` statement), and no proven word regresses

#### Scenario: Undischarged word admitted exactly

- **WHEN** a restated word's proof does not close, e.g. `map` routing through parked `map!`/`__map` giving no contract
- **THEN** the word stands `@by-axiom` with the full elaborated statement and a justification naming that exact blocker, and no discharge is claimed
