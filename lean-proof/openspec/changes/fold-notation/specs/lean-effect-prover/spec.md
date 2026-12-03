## ADDED Requirements

### Requirement: Relational fold specifications in Fbm.Prover
The system SHALL define fuel-free relational fold specifications `Fbm.foldrSpec`, `Fbm.foldlSpec`, `Fbm.reduceSpec`, and `Fbm.reduceLSpec` in `Fbm.Prover` over `Spec` (parameterized by quotation body `qb : List Tok` and ambient definitions `defs : Defs`, without Mathlib), together with determinism/uniqueness lemmas over `execQ_ok_mono` and total `Classical.choice`-backed term wrappers `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, and `Fbm.reduceLFn`.

#### Scenario: Right-fold relational step contract
- **WHEN** `Fbm.foldrSpec qb defs xs z c` is evaluated on an empty list `[]` or a non-empty list
- **THEN** the base case holds iff `c = z`, and for a non-empty list `xs` it holds iff `Fbm.reduceSpec qb defs (xs ++ [z]) c` (combining top elements right-associatively and combining `z` at the bottom/left, matching `seq.ffp`'s `pushtop reduce_r!`)

#### Scenario: Left-fold relational step contract
- **WHEN** `Fbm.foldlSpec qb defs xs z c` is evaluated on an empty list `[]` or a non-empty list
- **THEN** the base case holds iff `c = z`, and each step `(x :: xs)` composes `Fbm.foldlSpec qb defs xs z acc` with `Spec qb` taking top-first input stack `[x, acc]` to output `[c]` (with empty queue, empty `acts`, and `defs` preserved)

#### Scenario: Unseeded reduce empty-stack rejection
- **WHEN** `Fbm.reduceSpec qb defs [] c` or `Fbm.reduceLSpec qb defs [] c` is formed on an empty list
- **THEN** the relation reduces to `False` (empty stack is invalid), while a singleton `[x]` holds iff `c = x`

#### Scenario: Fuel-independent uniqueness without Mathlib
- **WHEN** `Fbm.Prover` compiles `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, and `Fbm.reduceLFn`
- **THEN** uniqueness of the fold output follows from interpreter determinism and `execQ_ok_mono`, and `Fbm.Arith` remains independent of `Fbm.Prover` and Mathlib

### Requirement: Concrete sum and product fold expressions
The system SHALL accept `sum(xs)` and `product(xs)` in `@effect` expressions where `xs` is a rest variable (`..R`, `..A`, `..E`), translating them directly to `List.sum` and `List.prod` over the `List Int` bound to `xs`, and SHALL classify scalar fold outputs as single `Int` stack elements rather than `Stack`-valued splices.

#### Scenario: Whole-stack sum and product
- **WHEN** an `@effect` annotation uses `..R == sum(..R)` or `..R == product(..R)`
- **THEN** the emitter and `fbm_effect` macro bind `R : Stack` and elaborate the output stack as `[List.sum R]` or `[List.prod R]` without misinterpreting the bare `R` reference as a `Stack` splice

#### Scenario: List-quotation sum and product
- **WHEN** an `@effect` annotation uses `..R [..A] == ..R sum(..A)` or `..R [..A] == ..R product(..A)`
- **THEN** the emitter and `fbm_effect` macro elaborate the output stack with `List.sum A` or `List.prod A` pushed onto `R`

### Requirement: General quotation fold expressions
The system SHALL accept `foldr(Q, xs, z)`, `foldl(Q, xs, z)`, `reduce(Q, xs)`, and `reduceL(Q, xs)` in `@effect` expressions, keeping parenthesized call arguments containing quotations and spaces as single stack elements, resolving `Q` (a `[A B -- C]` quotation pattern) to the matching input slot's body `List Tok` and ambient `defs`, and translating them to `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, and `Fbm.reduceLFn`.

#### Scenario: Parsing a fold call with spaces and nested quotation
- **WHEN** an `@effect` output contains `foldr([A B -- C], ..A, Z)`
- **THEN** `_split_bracketed` keeps the entire `foldr(...)` call as one stack token instead of splitting on internal spaces or commas

#### Scenario: Translating reduce and reduceL
- **WHEN** `reduce!` is annotated with `..R [A B -- C] == reduce([A B -- C], ..R)` and `reduce_l!` with `..R [A B -- C] == reduceL([A B -- C], ..R)`
- **THEN** the `[A B -- C]` argument resolves to the input slot's body program and ambient `defs`, emitting `Fbm.reduceFn` and `Fbm.reduceLFn` respectively

#### Scenario: Missing matching input slot for fold quotation
- **WHEN** a fold expression references a quotation pattern `Q` that does not match any input quotation slot in the effect
- **THEN** the emitter reports a clean word-naming problem rather than emitting malformed Lean

### Requirement: List-quotation input slots
The system SHALL accept `[..A]` in `@effect` input stack patterns as a list-quotation slot whose body pushes the elements `A : Stack` (`List Int`) onto the frame, emitting the slot binder `(A : Stack)`, quotation code/body binders, `hlookup`, and `hbody` contract (`Spec` producing `A` on the frame) instead of rejecting `[..A]` as a bare quotation variable.

#### Scenario: List-quotation input on sum
- **WHEN** `sum` is annotated with `..R [..A] == ..R sum(..A)`
- **THEN** the emitter binds `A : Stack` via the slot's `hbody` contract and does not emit an `A : Int` binder or a bare-quotation-variable error

#### Scenario: Bare scalar quotation variable still rejected outside cons
- **WHEN** a general word input uses `[B]` without `..`
- **THEN** existing bare-quotation-variable rejection behavior is preserved unchanged

### Requirement: Multi-rest inputs for stack-consuming folds
The system SHALL accept a frame rest followed by an element rest (`..F ..E`) on the input side of `@effect` annotations for stack-consuming fold words (`foldr!`, `foldl!`), binding both rests as `Stack` values in the emitted theorem statement.

#### Scenario: Two-rest input on foldr! and foldl!
- **WHEN** `foldr!` is annotated with `..F ..E [A B -- C] Z == ..F foldr([A B -- C], ..E, Z)` (and similarly `foldl!`)
- **THEN** the emitter and `fbm_effect` macro bind both `F : Stack` and `E : Stack` cleanly without duplicate-rest or non-leading-rest errors

### Requirement: Value-level fold contracts in ff/lib/seq/seq.ffp
The system SHALL unpark the 9 working `-effect` fold words (`reduce!`, `__reduce_r`, `reduce_r!`, `foldr!`, `__reduce_l`, `reduce_l!`, `foldl!`, `sum!`, `product!`) and strengthen `foldr`, `foldl`, `sum`, and `product` in `ff/lib/seq/seq.ffp` to use value-level fold `@effect` annotations, leaving non-fold `-effect` words and `@by-shape` words untouched, and keeping the emitter, prelude Lean check, prove, and pin suites green. (`product!`'s definition was fixed from `[*] 1 reduce!` to `[*] 1 foldr!`; its runtime behavior is pinned by `ff/seq_bang.ffp` + `ff/seq_bang.out`.)

#### Scenario: Fold suite passes prelude and regression checks
- **WHEN** `lake build Fbm`, prelude regeneration, emitter, prelude Lean check, prove, and pin checks run after updating the 12 fold annotations in `ff/lib/seq/seq.ffp`
- **THEN** the prelude compiles with 0 errors and all prove and pin checks pass, with fold modes (`@by-axiom` with dependency-naming reasons free of `@`-tokens and the word `"axiom"`) confirmed by the checker run
