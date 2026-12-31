# Spec Delta

## ADDED Requirements

### Requirement: Output sequence slot elaborates to existential code with lookup/body contract

An output stack element written as a sequence slot `[..EXPR]` SHALL elaborate to an existential quotation code plus a lookup/body contract in the postcondition: there exist a code `Q` and body tokens such that the output element is `Q`, `lookup d' Q = some body` in the final defs `d'`, and the body contract states that evaluating the body pushes exactly the elements of `EXPR`, in order, over any framed rest. The same existential output-code elaboration SHALL apply to output code slots (`[..F -- ..T]`), with the slot's stack contract as the body contract. A caller SHALL be able to compose through the produced quotation using only the lookup fact and body contract, without knowledge of its construction history. Sequence data `[..X]` and code `[X -- Y]` SHALL remain distinguished by `--` as in input position.

#### Scenario: Map output statement elaborates

- **WHEN** `map` carries the effect `[..A] [A -- B] == [..map([A -- B], ..A)]`
- **THEN** the statement elaborates and emits a theorem whose postcondition existentially provides the output quotation code, its lookup in the final defs, and a body contract pushing exactly the mapped elements — where `'[..B]'` previously could not appear in the outputs and no theorem was emitted

#### Scenario: Caller composes through a constructed quotation

- **WHEN** a caller evals, collects with `in`, or composes a quotation produced under an output sequence or code slot
- **THEN** the caller's proof uses only `lookup d' Q = some body` and the body contract, and does not depend on the tokens or cons history that constructed `Q`

### Requirement: Elementwise models mapFn/filterFn over the quotation body

The system SHALL provide `mapFn` and `filterFn` helpers in `Fbm/Prover.lean` mirroring `reduceFn`: each is a `noncomputable def` over the quotation's `List Tok`, the `Defs`, and the input element list, returning the output element list, with an inductive spec (`mapSpec`/`filterSpec`) and an `_eq_of_spec` theorem tying the helper to its spec. The effect spellings `map([A -- B], ..A)` and `filter([A -- B], ..A)` SHALL translate to `mapFn`/`filterFn` applications over the slot quotation's body, following the fold-notation pattern. The `filter` statement SHALL state the output as the subsequence selected where the predicate flag is nonzero, not as `[..B]`.

#### Scenario: Filtering states a subsequence

- **WHEN** `filter` carries the effect `[..A] [A -- B] == [..filter([A -- B], ..A)]`
- **THEN** the emitted statement's output body contract pushes exactly `filterFn` applied to the predicate body and `..A`, the subsequence of `..A` the predicate selects

#### Scenario: Model tied to its spec

- **WHEN** a proof establishes `mapSpec` (resp. `filterSpec`) for a quotation body, defs, input list, and output list
- **THEN** `mapFn_eq_of_spec` (resp. `filterFn_eq_of_spec`) equates the model function application with that output list, as `reduceFn_eq_of_spec` does for `reduceFn`

### Requirement: Grow-flag defs-growth postcondition

An effect SHALL be able to set the grow flag, replacing the postcondition conjunct `d = defs` with `d' extends defs`: the final defs append-extend the initial defs (`∃ suffix, d' = defs ++ suffix`), so every pre-existing lookup is preserved. The grow flag SHALL be visible in the statement and set only where quotation construction actually grows defs; an unflagged effect SHALL keep the `d = defs` postcondition unchanged. A caller composing through a grow-flagged callee SHALL keep its own quotation bodies valid via lookup preservation, and SHALL carry the extension through its own postcondition (its own grow flag) rather than re-establishing `d = defs`.

#### Scenario: Construction word satisfies its postcondition

- **WHEN** `unit` carries `A == [A]` with the grow flag and its body conses a new quotation body onto defs
- **THEN** the postcondition `d' extends defs` holds with the appended body, where `d = defs` was unreachable, and the existential output code looks up in `d'` to a body pushing `A`

#### Scenario: Existing lookups survive growth

- **WHEN** a caller holds `lookup defs Q = some body` and composes through a grow-flagged callee ending in defs `d'`
- **THEN** `lookup d' Q = some body` still holds, so the caller's slot hypotheses remain dischargeable across the callee

#### Scenario: Unflagged effects unchanged

- **WHEN** an effect does not set the grow flag
- **THEN** its postcondition still requires `d = defs` exactly, and existing proofs and caller obligations do not move

### Requirement: Seq construction and wrapper words restated at full statement strength

The eleven public words `unit`, `pair`, `stack`, `compose`, `in`, `map`, `filter`, `reverse`, `tail`, `first`, `last` in `ff/lib/seq/seq.ffp` SHALL be restated at full statement strength under the output-slot elaboration, elementwise models, and grow flag, and SHALL be restated at full statement strength; `compose`, `in`, and `last` remain `@by-shape` as the named follow-up (exact admission regressed downstream `d = defs` composition), the other eight SHALL NOT remain `@by-shape`: `unit: A == [A]`, `pair: A B == [A B]`, `stack: ..R == [..R]` (these three and the wrappers routing through `stack` carry the empty-quotation premise `requires lookup defs 0 = some []`, since cons-onto-code-0 construction is only correct under that invariant), `compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T]`, `in: [..F -- ..F ..O] == [..X -- ..X ..O]`, `map: [..A] [A -- B] == [..map([A -- B], ..A)]`, `filter: [..A] [A -- B] == [..filter([A -- B], ..A)]`, `reverse: [..E] == [..reverse(..E)]`, `tail: [H ..T] == [..T]`, `first: [H ..T] == H`, `last: [..H T] == T`. Each word SHALL be discharged where its proof closes; where it does not close it SHALL be `@by-axiom` with the justification naming the exact remaining blocker (parked callee contract, specific head-composition step, missing projection shape), never generic prover-gap. Private helpers (`__map`, `map!`, `__filter`, `filter!`, `head!`, `tail!`) SHALL be proved only where a public discharge is shown to need their contract, per the private-effect policy. Proven-modulo taint through still-admitted callees SHALL be derived from proof-term axiom closure, and the admissions ledger SHALL be regenerated with the `@by-shape` migration distinguished from new admissions.

#### Scenario: Reverse discharges through proven callee

- **WHEN** `reverse: [..E] == [..reverse(..E)]` is restated with the grow flag and its proof closes through proven `reverse!` plus discharged `compose`/`in`
- **THEN** `reverse` is proven at full statement strength and its `@by-shape` ledger entry leaves as a discharge

#### Scenario: Undischarged word admitted exactly

- **WHEN** a restated word's proof does not close, e.g. `map` routing through parked `map!`/`__map` giving no contract
- **THEN** the word stands `@by-axiom` with the full elaborated statement and a justification naming that exact blocker, and no discharge is claimed
