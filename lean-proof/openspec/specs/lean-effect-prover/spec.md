# lean-effect-prover Specification

## Purpose

Provides compositional `Spec`-based `@effect` verification in Lean 4 (`Fbm.Prover`) using reusable structural lemmas and a Lean verification tactic, eliminating per-word Python proof synthesis.

## Requirements

### Requirement: Fuel-abstracted compositional specification relation
The system SHALL define a compositional specification relation in `Fbm.Prover` over `Fbm.Interp.execQ` that hides explicit fuel arithmetic behind existential quantification and universally quantifies over frame stack, queue, input, oracle, and `defs`.

#### Scenario: Composing two sequential programs
- **WHEN** two subprograms each satisfy their `Spec` obligations
- **THEN** their concatenation satisfies the composed `Spec` via a single reusable sequence lemma without manual fuel arithmetic

### Requirement: Word-level composition instead of whole-word inlining
The system SHALL allow a defined word's `@effect` proof to apply the proven `@effect` theorems of the words it calls rather than inlining every callee down to raw primitive tokens.

#### Scenario: Composing combinators in core.ff
- **WHEN** a combinator such as `branch`, `bi`, `bi2`, `or_else`, or `and_also` calls words that already have proven `@effect` theorems
- **THEN** its proof applies those callee theorems compositionally

### Requirement: Uniform Lean verification tactic for @effect theorems
The system SHALL provide a Lean 4 tactic (`fbm_verify`) in `Fbm.Prover` that discharges non-recursive `@effect` goals—including primitives, defined-word calls, quotation literals, `eval`, and `?` (`cond`) branches—without per-word Python proof scripts.

#### Scenario: Verifying a non-recursive @effect word
- **WHEN** `generate.py` emits an `@effect` theorem for a non-recursive word using `by fbm_verify [...]`
- **THEN** Lean verifies the theorem uniformly across straight-line, conditional, and quotation-composing words

### Requirement: Pure parser and emitter in generate.py
The system SHALL restrict `lean-proof/generate.py` to parsing `@effect` annotations and definitions, discovering quotation-literal / statement-shape parameters, and emitting `Spec` / `SpecErr` / `SpecExit` Lean declarations proved by `fbm_verify`, with no `_sim_runq*` symbolic simulators or legacy `run` proof emitters remaining.

#### Scenario: Regression check on existing @effect suites
- **WHEN** `chomp test:lean` is run across `ff/__tests__/primitives.test.ffp` and `ff/lib/core/core.ff`
- **THEN** all existing `@effect` theorems pass using the compositional prover

#### Scenario: Unified Spec emission across all 79 theorems
- **WHEN** `chomp test:lean` is run across `ff/__tests__/primitives.test.ffp` and `ff/lib/core/core.ff`
- **THEN** all 34 primitive theorems and all 45 core theorems emit through the `Spec` / `SpecErr` / `SpecExit` + `fbm_verify` pipeline and pass

#### Scenario: No legacy simulation or fallback emitters in generate.py
- **WHEN** `lean-proof/generate.py` is inspected after cleanup
- **THEN** `_sim_runq*` and the legacy `run`-based `_emit_exit` / `_emit_rand` / `_emit_clock` / `_emit_getc` / `_emit_error` / `_emit_where` / `_emit_normal` functions are removed

### Requirement: Verbatim Lean blocks via @lean
The system SHALL support `/* @lean ... */` comment blocks in `.ff` / `.ffp` files, pasting them verbatim in file order into the generated Lean module while rejecting `sorry`, `admit`, or `axiom` tokens up front.

#### Scenario: Defining a helper or custom theorem with @lean
- **WHEN** a `.ff` file contains a `/* @lean ... */` block defining a helper function, lemma, or custom theorem without `sorry`, `admit`, or `axiom`
- **THEN** `generate.py` emits the block verbatim in file order and Lean typechecks it alongside generated `@effect` theorems

#### Scenario: Rejecting unsafe axioms in @lean
- **WHEN** a `/* @lean ... */` block contains `sorry`, `admit`, or `axiom`
- **THEN** `generate.py` refuses to emit the theorem file and reports an error naming the source location

### Requirement: Self-contained @by-proof and @by-induction clauses on @effect
The system SHALL support optional `@by-proof <tactic>` and `@by-induction <pattern>` clauses at the tail of an `@effect` annotation (rejecting `sorry`, `admit`, or `axiom` up front) so recursive or complex cases remain position-independent and self-contained.

#### Scenario: Overriding a proof with @by-proof
- **WHEN** an `@effect` annotation ends with `@by-proof <tactic>` (without `sorry`, `admit`, or `axiom`)
- **THEN** `generate.py` emits the `@effect` theorem with that tactic block as its proof body instead of `by fbm_verify [...]`

#### Scenario: Rejecting unsafe axioms in @by-proof
- **WHEN** a `@by-proof` clause contains `sorry`, `admit`, or `axiom`
- **THEN** `generate.py` refuses to emit the theorem file and reports an error naming the source location

#### Scenario: Annotating a recursive case with @by-induction
- **WHEN** a recursive word's `@effect` annotation includes `@by-induction <pattern>`
- **THEN** `generate.py` validates the recursion pattern against the word body, emits the induction skeleton, and discharges base and inductive steps with `fbm_verify`

### Requirement: Recursive word emission via Tok.call and black-box callee reuse
The system SHALL emit recursive word definitions using `Tok.call` with `lookup defs` hypotheses instead of infinite `++` expansion, and SHALL allow non-recursive callers to compose proven recursive `@effect` theorems via `fbm_verify`.

#### Scenario: Non-recursive wrapper over a recursive word
- **WHEN** `loop` calls `_loop` (whose `@effect` is proven)
- **THEN** `loop`'s `@effect` proof composes `_loop_effect` via `fbm_verify` without repeating the induction

### Requirement: Arbitrary-position rest variables and list-valued stack outputs
The system SHALL support `..R` in non-leading stack positions (such as `..R A == A ..R`) and list-valued stack splices in `@effect` outputs (such as variable-length ranges pushed onto `..R`).

#### Scenario: Whole-stack rotation in pushtop
- **WHEN** `pushtop` is annotated with `/* @effect pushtop: ..R A == A ..R ... */`
- **THEN** `generate.py` translates the output stack to `R ++ [A]` in Lean's top-first representation

#### Scenario: Variable-length list output in range and count
- **WHEN** `range` or `count` specifies a list-valued stack output spliced onto `..R`
- **THEN** `generate.py` translates the output stack using list append (`xs ++ R`) and verifies it against `Spec`

### Requirement: Complete @effect verification of ff/lib/core/core.ff
The system SHALL verify `@effect` annotations for all words in `ff/lib/core/core.ff`, including `pushtop`, `_loop`, `loop`, `times`, `seq`, `range`, and `count`, under `chomp test:lean`.

#### Scenario: Running chomp test:lean on fully annotated core.ff
- **WHEN** `chomp test:lean` is run in `lean-proof/`
- **THEN** all theorems in `ff/__tests__/primitives.test.ffp` and `ff/lib/core/core.ff` (including the 7 newly annotated words) compile and pass

### Requirement: Callee-Prog references for annotated callees
The system SHALL emit `Prog` definitions as `++`-compositions
referencing the `Prog`s of annotated callees rather than inlining
their bodies to primitive tokens. Unannotated callees SHALL still
inline; recursive words SHALL keep their existing `Tok.call` path.

#### Scenario: clamp references max/min instead of flattening sort2
- **WHEN** `clamp` (`dig max min`) is emitted and `max`/`min` carry
  proven `@effect` theorems
- **THEN** `clampProg` references `maxProg`/`minProg` via `++` and
  the flattened program contains no `?` at `clamp`'s own level

### Requirement: Conditional-hypothesis splitting in fbm_verify
The system SHALL split the goal per case when an applied callee
lemma's postcondition contains an `if` the goal depends on, up to a
bounded depth, and SHALL emit a clean "needs `@by-proof`" problem
beyond that depth rather than exploring further.

#### Scenario: Composing two conditional lemmas
- **WHEN** `clamp`'s proof applies `max_effect` and `min_effect`,
  each with an `if`-post
- **THEN** `fbm_verify` closes all four case combinations without
  human tactics

### Requirement: clamp proves without @by-proof
The system SHALL verify `/* @effect clamp: LO HI X == Y ensures ... */`
(correct nested-if shape from a hand trace) via callee composition,
with `chomp test:lean` green and all pre-existing theorem counts
identical.

#### Scenario: Full-suite regression
- **WHEN** `chomp test:lean` runs after the change
- **THEN** core.ff (52), primitives (34), pred (5), and all other
  annotated suites pass with the same counts, plus `clamp`

### Requirement: Assumed-lemma clause on @effect
The system SHALL support a trailing `@by-axiom <justification>` clause on an `@effect` annotation (as an alternative to `@by-proof` / `@by-induction`, at most one clause per effect), recording the justification text for the audit trail and rejecting `sorry`, `admit`, or `axiom` tokens up front.

#### Scenario: Annotating an unproven word as assumed
- **WHEN** an `@effect` annotation ends with `@by-axiom <justification>` (without `sorry`, `admit`, or `axiom`)
- **THEN** the generator records the word as assumed with that justification instead of attempting proof search

#### Scenario: Rejecting unsafe tokens in @by-axiom
- **WHEN** an `@by-axiom` clause contains `sorry`, `admit`, or `axiom`
- **THEN** the generator refuses to emit the theorem file and reports an error naming the source location

### Requirement: Axiom emission for assumed words
The system SHALL emit an assumed word's `Spec` / `SpecErr` / `SpecExit` statement as a Lean `axiom` (statement-identical to what the prover would produce, with the justification in a comment above it) instead of a `theorem ... := by fbm_verify`, while emitting its `Prog` definition and including the assumed lemma name in callers' dependency lists unchanged.

#### Scenario: Caller composes over an assumed lemma
- **WHEN** `lcm` (`dup2 gcd / *`) is emitted and `gcd` is assumed
- **THEN** `lcm`'s proof applies `gcd_effect` via `fbm_verify` exactly as if it were proven, and `gcd` itself emits an axiom rather than a failed theorem

### Requirement: Assumption-aware TAP reporting
The system SHALL report assumed theorems in TAP output as passing tests annotated with the assumption (`ok N - <effect text>` with an `# ASSUMED: <justification>` diagnostic), keeping the suite green while making every open assumption visible.

#### Scenario: Green suite with a visible assumption
- **WHEN** `chomp test:lean` runs with `gcd` assumed and `lcm` proved over it
- **THEN** all tests pass and the TAP output names the assumed word and its justification

### Requirement: Measure-based induction skeletons
The system SHALL support `@by-induction` patterns beyond `N - 1` and `R.length` that perform strong induction over a decreasing measure inferred from the word's recursive call site — including division countdown (`x>>1`, `x/10` as in `ilb`/`ilog`) and countdown-by-k with accumulator state (as in `__tail_loop`).

#### Scenario: Proving ilb by countdown induction
- **WHEN** `ilb` (`dup 1 > [ 1 >> ilb ++ ] [ drop 0 ] branch`) is annotated with the generalized induction pattern
- **THEN** `fbm_verify` discharges it by strong induction on the decreasing argument, with TAP showing `ok` and no hand `@by-proof`

#### Scenario: Clean failure for unsupported recursion shapes
- **WHEN** a word's recursion matches no available induction pattern (e.g. double recursion as in `ack`)
- **THEN** the tactic fails with a clean word-naming error (existing `needs @by-proof` style), not a loop or fuel-limit stall

### Requirement: Name identity between effect calls and Lean defs
The system SHALL name Lean-side spec helpers exactly as effect spellings invoke them (`Fbm`-scoped where core clashes threaten), so the translator emits calls generically without per-function mapping branches.

#### Scenario: gcd passes through
- **WHEN** an effect writes `gcd(A,B)`
- **THEN** the generator emits `Fbm.gcd ...` with no `gcd`-specific branch in the emitter (arity checked structurally)

#### Scenario: Floor notation
- **WHEN** an effect writes `⌊sqrt(X)⌋₀`
- **THEN** the `Fbm`-scoped `⌊e⌋₀` truncation notation elaborates to the floor application, and generated + hand-written Lean share the spelling (bare `⌊e⌋` without ₀ means floor toward -inf and is reserved/rejected)

### Requirement: Rejection of legacy spellings
The system SHALL reject superseded call spellings (`isqrt(`, bare `floor(`, bare `sqrt(` unwrapped in `⌊⌋₀`, bare `⌊...⌋` without ₀, legacy `igcd(`) with clean problems naming the canonical form.

#### Scenario: Rejecting the old integer-root spelling
- **WHEN** an effect writes `isqrt(X)`
- **THEN** the generator reports a clean problem directing the author to `⌊sqrt(X)⌋₀`

### Requirement: Lean 4 fbm_effect macro for Spec theorem synthesis
The system SHALL provide an `fbm_effect` Lean 4 macro/elaborator in `Fbm` that expands concise F♭m-oriented effect declarations (word program, stack inputs/outputs, optional `requires` / `ensures` / `error` / IO / quotation-slot parameters, proof-clause selection across the `@by-proof` / `@by-induction` / third-clause family) into full `Spec` / `SpecErr` / `SpecExit` theorems proved by `fbm_verify` with no dependency list (tactic resolves callees itself).

#### Scenario: Expanding a straight-line or conditional fbm_effect declaration
- **WHEN** a Lean file declares an `fbm_effect` for a word such as `rot` or `choose`
- **THEN** Lean expands it into the corresponding `Spec` theorem and discharges it with `fbm_verify`

#### Scenario: Thin generate.py emission via fbm_effect
- **WHEN** `generate.py` processes `ff/__tests__/primitives.test.ffp` and `ff/lib/core/core.ff`
- **THEN** it emits `Prog` definitions and `fbm_effect` declarations without constructing `Spec` lambda predicates by Python string interpolation, and `chomp test:lean` passes all theorems

### Requirement: Prepare-independent fbm_effect emission for migrated families
The system SHALL compute `fbm_effect` emission inputs (stacks, binders, `with`-items, literal codes/bodies, dispatch queues) from the parsed program on the uniform emission path for the five migrated families, with no reads of `_prepare_*`-computed flags for them. Shape routing for those families SHALL classify from the program tokens, not from `_prepare_*` state.

#### Scenario: Covered families emit without prepare state
- **WHEN** `quot` (eval/cons/?), `cond` (sort2/choose/abs/min/max/clamp/pick), `branch`, `between?`, or `runq` (slip/dip/dipd/run/sip/sipd) is emitted
- **THEN** its emission inputs come from the parsed program alone

#### Scenario: Deleting a decoupled prepare router
- **WHEN** `_prepare_runq`, `_prepare_runq_direct`, `_prepare_runq_between`, or `prepare_quot` is deleted
- **THEN** all `fbm_effect` emission continues byte-identical (nothing read the deleted state)

#### Scenario: Byte-identical decoupling
- **WHEN** each of the five families is decoupled
- **THEN** regenerated output is byte-identical and the suite stays green (refactoring, not migration)

### Requirement: Decoupling scope exclusions
The compose/computed-flag tails (`bi`, `bi2`, `or_else`, `and_also`), recursive parts (`_rec_prog_parts`, `_rec_fun_slot_items`), and the `_prepare_runq_cond` path consumed by `emit()` for `atan_shared_abs_pair` SHALL keep their `_prepare_*` routers unchanged; they are excluded from prepare-independent emission and owned by follow-ups. `ilog`'s dep chain stays untouched by decoupling; countdown arms are narrowed separately.

#### Scenario: Excluded families keep their prepare state
- **WHEN** the compose/cf tails, recursive parts, or the `atan_shared_abs_pair` path are emitted
- **THEN** they use their existing `_prepare_*` routers; this capability makes no claim about their decoupling

#### Scenario: Exclusions carry named owners
- **WHEN** an excluded family's decoupling is scheduled
- **THEN** it is owned by composer-ensures-adjacent or thin-generator direct work (compose/cf), `thin-generator` 1.3 (recursive parts), or `thin-generator` 1.2 (the `_prepare_runq_cond` router)

### Requirement: Syntactic dep lists for division-countdown arms
The system SHALL emit a fixed dependency list for both arms of the division-countdown induction skeletons (`shr` / `X >> 1` and `tdiv` / `X / 10`), without computing or filtering the callee dependency list. The rule is syntactic: it assumes, without checking, that the body is written `[rec] [base] branch` with the guard true on recursion.

#### Scenario: ilog emits arm lemmas only
- **WHEN** `ilog` (`dup 10 >= [ 10 / ilog ++ ] [ drop 0 ] branch`, `@by-induction N / 10`) is emitted
- **THEN** its arms emit exactly the fixed lists, with no `ge`/`not`/`zero_`/`choose`/`rot`/`bury`/`swapd` entries:

  | case | emitted dep list |
  |---|---|
  | recursive arm (`by_cases` true: `1 < N` for `shr`, `10 ≤ N` for `tdiv`) | `[<word>Prog, branch_effect_1, ih_call, ih]` |
  | base arm (`by_cases` false) | `[<word>Prog, branch_effect_2]` |

#### Scenario: TAP unchanged
- **WHEN** `chomp test:lean` runs after the emission change
- **THEN** all 162 tests pass with TAP output identical to the pre-change run and `lake build` is clean

#### Scenario: Out-of-scope skeletons keep their dep list
- **WHEN** the by-2 countdown skeleton or the generic countdown fallback is emitted
- **THEN** it still receives `deps + hbodies`; this requirement makes no claim about those paths

### Requirement: Uniform emission with tactic-resolved proofs
The system SHALL emit for every annotated word exactly one `def ...Prog`, one `fbm_effect ...` declaration carrying the effect text, and `by fbm_verify` with no dependency list and no proof-path selection, regardless of word shape (recursive, quotation-carrying, conditional, straight-line).

#### Scenario: Straight-line word emits uniformly
- **WHEN** `generate.py` processes a straight-line word such as `divrem`
- **THEN** it emits `divremProg`, one `fbm_effect` declaration, and `by fbm_verify` with no dep list

#### Scenario: Recursive word emits uniformly
- **WHEN** `generate.py` processes a recursive word such as `!`
- **THEN** it emits the same uniform shape (opaque `Tok.call` boundary preserved); the tactic applies the induction hypothesis without generator-provided deps

### Requirement: Clean tactic-raised failures for uncovered shapes
The system SHALL fail with a clean, word-naming Lean error (in the existing `needs @by-proof` style) when `fbm_verify` cannot close a word's proof, rather than refusing emission in Python.

#### Scenario: Multi-eval composer word fails cleanly
- **WHEN** `fbm_verify` runs on a word whose shape needs not-yet-built reasoning (e.g. 6-eval `__series_step`)
- **THEN** Lean reports a clean error naming the word and the missing reasoning, and `check.py` attributes it to the word's TAP test as today

### Requirement: Parsed-equal TAP across the migration
The system SHALL keep `chomp test:lean` TAP output parsed-equal (test number, status, first diagnostic line) for every currently-green theorem throughout the routing deletion.

#### Scenario: Full-suite regression gate
- **WHEN** `chomp test:lean` runs after each routing-deletion step
- **THEN** all previously-green theorems pass with identical TAP, and previously-parked words remain parked (now via tactic errors instead of generator refusals)

### Requirement: Flag-free emission from effect plus definition
The system SHALL provide a minimal emitter (the only generator — `generate.py` was deleted in Task 3) that takes an `@effect` plus word definitions and emits a `Prog` def plus one `fbm_effect` declaration — with no flags, no routing, no shape predicates, no proof search. It SHALL special-case primitives only (fixed `Tok` semantics from `Interp.lean`); it SHALL NOT special-case any lib defined word by name, shape, or family.

#### Scenario: Fresh word with known shape emits without any gate edit
- **WHEN** a word `mychoose` with body `rot [ swap ] ? drop` and effect `F A B == X ensures X = if F != 0 then A else B` is added
- **THEN** it is emitted as an `fbm_effect` declaration with zero framework edits (no name added, no shape predicate consulted) and `check.py` reports `ok`

#### Scenario: Redefined word with new shape emits without any gate edit
- **WHEN** `choose` is redefined with a different implementation meeting the same effect (e.g. via `branch`, a helper word, or direct `eval` — no top-level `?` token)
- **THEN** it is emitted as an `fbm_effect` declaration with zero framework edits and `check.py` reports `ok` — this is the test the withdrawn shape-routing plan fails

### Requirement: Generic token-by-token verification in Lean
The system SHALL verify an emitted declaration by peeling the `Prog` token by token in Lean: primitive `Tok` → that primitive's `Spec` lemma; `Tok.call` → the callee's proven effect theorem; `Tok.eval` / `Tok.cond` / `Tok.cons` → the quotation rules for those primitives (fuel/frame/dispatch handled generically). No pre-classification of the word by name or implementation shape SHALL occur in Python or in the macro.

#### Scenario: Prototype words verify from scratch
- **WHEN** `choose`, redefined-`choose`, `bi2`, and `loop` are passed through the new checker
- **THEN** all four are GREEN via the generic path with zero per-word Python, and the old 162-theorem suite stays green alongside (parsed-equal TAP)

### Requirement: No silent parks — every parsed effect emits or explains
The system SHALL NOT silently decline a word whose `@effect` parses: it either emits an `fbm_effect` declaration or records a word-naming clean problem. No new Python proof emitter SHALL be added to cover a word the generic checker cannot close.

#### Scenario: Unclosable word fails clean, not malformed
- **WHEN** a word outside the generic checker's reach (e.g. needing unbuilt induction/arithmetic reasoning) is processed
- **THEN** a clean problem names the word with terminal `needs @by-proof` where applicable — never a Lean parse error from a malformed theorem, never a new Python emitter

### Requirement: Caught-false contracts fail with the falsehood
The system SHALL reject a well-formed but false contract with the residual false equation as the stuck goal (W3a: `GOAL: B = A`), proving the checker verifies the written contract against the actual body.

#### Scenario: Strengthened-to-false nip
- **WHEN** `nip`'s effect is changed to `A B == C ensures C = A` with body fixed
- **THEN** `check.py` reports `not ok` with the stuck goal `B = A`

### Requirement: Sugar-explicit effect equivalence
The system SHALL prove both the coercion-sugar spelling (`N=0`) and the explicit-ensures spelling (`F ensures F = if N = 0 then 1 else 0`) of the same contract (W3b). Both spellings SHALL stay GREEN as a regression gate.

#### Scenario: zero? restated explicitly
- **WHEN** `zero?`'s effect is restated from `N == N=0` to `N == F ensures F = if N = 0 then 1 else 0` with body `0 =` fixed
- **THEN** `check.py` reports `ok`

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

### Requirement: File boundary marks in the preprocessor output
The system SHALL emit file boundary marks in the TypeScript
preprocessor's flattened output, marking where each source file's
inlined content begins, so downstream tools can tell which words
came from which source file.

#### Scenario: Flattening a file that imports another
- **WHEN** the preprocessor flattens `seq.ffp` (which imports
  `core.ff`)
- **THEN** the flattened output marks the boundary between the
  inlined `core.ff` content and the `seq.ffp` content

### Requirement: Per-file verification in the emitter
The system SHALL provide a prove-file mode in `emitter.py` that,
given an explicit file, uses the boundary marks to determine
which words are local to that file, emits Prog definitions for
all words in the flattened program, emits `fbm_effect` proof
theorems only for the local words, and emits imported words'
effects as Lean `axiom`s with the same name and statement the
theorem would have.

#### Scenario: Proving one file's words against imported contracts
- **WHEN** the emitter runs on `exp.ffp` (which imports `core.ff`)
  in prove-file mode
- **THEN** the generated Lean proves only `exp.ffp`'s words and
  asserts `core.ff`'s effects as axioms, and a word in `exp.ffp`
  that calls a core word proves using the core axiom

### Requirement: Every word classified
The system SHALL fail loudly if a word in the flattened program
is neither local to the explicit file nor imported, or if a word
in the explicit file does not appear in the flattened program.

#### Scenario: Unclassified word
- **WHEN** the emitter encounters a word it cannot classify
- **THEN** it exits non-zero with a message naming the word,
  rather than silently dropping or re-proving it

### Requirement: Proven-vs-assumed reporting
The system SHALL report, per `check.py` run, how many theorems
were proven and how many were assumed (imported effects asserted
as axioms).

#### Scenario: Single-file run
- **WHEN** `check.py` runs on one file that imports other files
- **THEN** its output states the proven and assumed counts, so
  the run's conditional nature is visible

### Requirement: Acyclic import graph
The system SHALL require the verified file set to be
topologically ordered (no import cycles), and SHALL treat a cycle
as a build error rather than a silent pass.

#### Scenario: Mutual import
- **WHEN** two files import each other
- **THEN** the pipeline fails with a cycle error instead of
  verifying either file against the other's assumed effects

### Requirement: Real foundation decision gates all definitions
The system SHALL record the Real foundation decision (options (a) Mathlib import, (b) in-project Cauchy Real, (c) axiomatized Real, (d) rational error bounds with no Real, (e) status quo opaque + property axioms, with tradeoffs and decision criteria) before any of the 9 transcendental functions is defined, and no function definition SHALL start until the decision is recorded.

#### Scenario: Function work attempted before the decision
- **WHEN** no Real foundation decision is recorded
- **THEN** no `opaque` in `Fbm/Arith.lean` lines 110–118 is replaced

### Requirement: Real definitions replace opaque spec functions
The system SHALL provide a real (non-opaque) definition in Lean for each transcendental spec function currently declared `opaque` in `Fbm/Arith.lean` (`exp`, `cosh`, `sinh`, `atan`, `atanh`, `ln`, `log10`) plus the new sibling `log2` (`Real.log x / Real.log 2`, same change-of-base pattern as `log10`), where each definition comes from known-good mathematics independent of the ff code and the effect that names it, and the effects naming the function keep their stated form. (`Fbm.cbrt` is already a real definition and is out of scope.)

#### Scenario: A word stated against a real definition
- **WHEN** `icosh`'s effect states `X == ⌊cosh(X)⌋₀` and `Fbm.cosh` is a real definition rather than an `opaque` declaration
- **THEN** the generated Lean names the real definition, and the effect statement is unchanged in form

#### Scenario: Anti-circularity gate
- **WHEN** a proposed definition is derived from the ff word's behaviour or from the effect that names it
- **THEN** the definition is rejected — it must come from known-good mathematics independent of both, or the proof proves nothing and cannot catch a bad ff definition

#### Scenario: A log2 word stated against the real definition
- **WHEN** `ilb`'s effect states `N == ⌊log2(N)⌋₀` and `Fbm.log2` is a real definition in `Fbm/Arith.lean`
- **THEN** the generated Lean names the real definition, and the countdown helpers (`ilbNat`/`ilog2`) remain as the proof engine behind the bridge lemma

### Requirement: Integer-log effects state the real floor
The system SHALL state the `ilb` and `iln` effects against the real floor spelling (`ilb: N == ⌊log2(N)⌋₀ requires 0 <= N`; `iln: X == ⌊ln(X)⌋₀ requires 0 <= X`, with `0 iln == 0`).

#### Scenario: ilb names the real floor
- **WHEN** `ilb` is emitted with the rewritten effect
- **THEN** the statement names `Fbm.log2` under `⌊·⌋₀` and the proof goes through the `ilog2 = ⌊log2⌋₀` bridge plus the existing `N >> 1` induction

#### Scenario: iln names the real floor
- **WHEN** `iln` is emitted with the rewritten effect
- **THEN** the statement names `⌊ln(X)⌋₀`, with the adaptive-precision range-reduced atanh composition and its admitted callees recorded in its `@by-axiom` justification

### Requirement: Constant literal pins the real floor value
The system SHALL state the `__ln2` effect as `__ln2 == ⌊10^20 * ln(2)⌋₀` while keeping the literal body `69314718055994530941`, with the literal-equals-floor claim recorded as an assumption and the runtime pin `20 nln2` equals the literal.

#### Scenario: Literal restated without body change
- **WHEN** `__ln2` is emitted with the floor effect
- **THEN** the body still pushes the literal in one step, the suite stays green via the recorded assumption, and `log.test.ffp` still pins `20 nln2` to the literal

### Requirement: π representation and the 5 π words' effects
The system SHALL provide a representation for π as a real constant in Lean, and the 5 π words (`npi`, `tau`, `half_pi`, `__den_zero`, `__quarter_pi`) SHALL state their effects against that representation instead of carrying `@by-axiom` reasons saying "π has no Lean spec".

#### Scenario: A π word stated against the π representation
- **WHEN** `npi`'s effect states `N == M` with value `⌊10ⁿ*π⌋`
- **THEN** the generated Lean names the π representation, and the "π has no Lean spec" reason is gone

### Requirement: Property axioms proved from real definitions
The system SHALL prove, from each real definition, every property axiom that was accumulated lazily against the opaque function it replaces, so no assumed property survives the replacement.

#### Scenario: A property axiom discharged by its definition
- **WHEN** a property axiom was added against opaque `Fbm.exp` because a proof needed it, and `Fbm.exp` is replaced by a real definition
- **THEN** the real definition proves that property axiom, and the axiom is removed rather than carried forward

### Requirement: test:lean pipeline shape
`test:lean` SHALL run `check` per source file (each `.ff`/`.ffp`
to verify), in dependency order, instead of one `prove` over the
flat suites. A dependency failure SHALL fail the whole
`test:lean`. The set of runs is the unit of trust: a single
file's check is conditional on its dependencies' checks passing.

#### Scenario: A dependency fails
- **WHEN** a file's own check fails
- **THEN** `test:lean` fails, and the files that import it do not
  run (they would only be assuming its effects)

### Requirement: Mathlib v4.36.0 is a lake dependency
The system SHALL declare Mathlib v4.36.0 as a lake dependency (lean-proof/lakefile.toml require block, git https://github.com/leanprover-community/mathlib4.git, rev v4.36.0), fetched via lake exe cache get (prebuilt oleans), never built from source.

#### Scenario: Mathlib available via cache
- **WHEN** lake update and lake exe cache get run
- **THEN** lean-proof/.lake/packages/mathlib is present with prebuilt oleans and lean-proof/lake-manifest.json records mathlib v4.36.0

### Requirement: Real modules imported in the spec layer
The system SHALL import the Mathlib Real modules in lean-proof/Fbm/Arith.lean (Mathlib.Basic.Real.Basic, Mathlib.Analysis.Complex.Exponential, Mathlib.Analysis.SpecialFunctions.Log.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Basic, Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan) so Real plus Real.exp / Real.log / Real.pi / Real.arctan are available to the spec layer. The Arctan import carries insulation (attribute [-simp] Order.lt_two_iff in LEAN_HEADER, emitter.py): without it the import activates that simp lemma for Int and breaks `log.ffp` #97 (`ilb`).

#### Scenario: Real available to spec definitions
- **WHEN** Fbm/Arith.lean is elaborated
- **THEN** Real, Real.exp, Real.log, Real.pi, and Real.arctan resolve, with no definition or effect changed by this import

### Requirement: Fetched packages are not committed
The system SHALL list .lake/ in lean-proof/.gitignore so the fetched Mathlib packages and oleans are not committed.

#### Scenario: Clean tree without .lake
- **WHEN** git status runs after the import
- **THEN** .lake/ does not appear as an untracked or modified path

### Requirement: Dependency-only change
The system SHALL change no definitions and no effect annotations in this change; the 9 opaque transcendental functions stay opaque and all effects keep their form.

#### Scenario: No effect or definition drift
- **WHEN** the full 21-file gate runs
- **THEN** Tests=1603 with the same proven/assumed counts as before the import (140 proven, 1463 assumed), and pins pass

### Requirement: Proof macros referenced from @by-proof
The system SHALL support proof macros — Lean tactic macros defined in `@lean` blocks as `` macro "NAME" : tactic => `(tactic| fbm_unscoped ( …body… )) `` with no parameters, the body being proof text that refers to effect binders, literal names, the word's own `Prog` name, and callee effect theorems by plain name — referenced from an effect as bare `@by-proof NAME`, where the generator emits the bare macro invocation as the effect theorem's proof and `fbm_unscoped` strips macro scopes from the body's identifiers so they resolve in the theorem's context exactly as emitter-pasted text does today, so a long proof lives as a Lean definition and the `@effect` line stays short without any change to proof semantics.

#### Scenario: A long proof as a macro
- **WHEN** `nexp`'s proof body is defined as proof macro `nexp_proof` in an `@lean` block, body verbatim inside `fbm_unscoped`, and its effect ends with `@by-proof nexp_proof`
- **THEN** the generator emits the bare `nexp_proof` invocation, the body's plain names resolve to the theorem's binders and callee theorems, and `nexp` proves with TAP `ok` and no `# ASSUMED`

#### Scenario: Internal names behave as paste
- **WHEN** a proof-macro body introduces its own names (`have h := …`, `obtain ⟨rfl, h2⟩`, a `have h` shadowing a context hypothesis) and refers to them later in the body
- **THEN** the internal names match each other and shadow context names exactly as the same text pasted by the emitter does today

#### Scenario: Inline @by-proof forms unchanged
- **WHEN** an `@effect` ends with `@by-proof fbm_verify`, an inline tactic sequence, or a parenthesised body whose content does not name a defined proof macro
- **THEN** the clause is treated as literal tactic text exactly as before this change, with identical generated Lean

#### Scenario: Unknown name in a proof macro fails loudly
- **WHEN** a proof-macro body references a name that exists in neither the theorem's context nor the generated file's opens
- **THEN** Lean rejects the proof with an unknown-identifier error naming that name, and no theorem is produced for the effect

### Requirement: Proof-macro diagnostics
The system SHALL reject a duplicate proof-macro definition in one file with an emitter error naming the macro and both definition lines, SHALL report a defined-but-unused proof macro as a problem, and SHALL continue to reject `sorry` / `admit` / `axiom` in macro bodies via the existing `@lean` forbidden-token check.

#### Scenario: Duplicate proof macro
- **WHEN** one file defines proof macro `nexp_proof` twice
- **THEN** the emitter errors naming `nexp_proof` and both definition lines

#### Scenario: Unused proof macro
- **WHEN** a file defines a proof macro that no effect in the file references
- **THEN** the emitter reports it as a problem, as unused proof blocks are reported today

### Requirement: Sidecar Lean files paired by convention
The system SHALL support a sidecar Lean file for an `.ff` / `.ffp` file, discovered by naming convention as the `.lean` file with the same basename in the same directory (`foo.ffp` → `foo.lean`), with no directive in the ff file. When a sidecar exists, the generator SHALL emit an import of the sidecar module in the generated Lean header after the fixed `Fbm.*` imports, and the sidecar's top-level declarations (model definitions, helper lemmas, proof macros) SHALL resolve in effect statements and generated references under the same names they would have in an `@lean` block. The sidecar SHALL write its own imports and be checked as authored. Files where neither the target nor any flattened imported (or loaded) file has a sidecar SHALL generate byte-identical Lean to before this change, and `@lean` blocks SHALL remain supported unchanged, including coexisting with a sidecar in the same file.

#### Scenario: Pilot file with sidecar
- **WHEN** `cbrt.ffp`'s models, helpers, and proof macros live in `ff/lib/math/cbrt.lean` and `cbrt.ffp` contains no `@lean` block
- **THEN** the generated Lean imports the sidecar module, all four words prove with parsed-equal TAP and no `# ASSUMED` change, and no effect statement changes

#### Scenario: No sidecar, no change
- **WHEN** neither an ff file nor any of its flattened imported (or loaded) files has a same-basename `.lean` file beside it
- **THEN** its generated Lean is byte-identical to generation before this change

#### Scenario: Renaming one file of the pair
- **WHEN** an ff file is renamed without renaming its sidecar (or the reverse) and its effects reference sidecar names
- **THEN** generation or Lean checking fails loudly naming the unresolved name, rather than silently verifying against missing or wrong declarations

### Requirement: Sidecars of imported files
The system SHALL import, in dependency order and deduplicated, the sidecars of the target file and of every flattened imported file that has one, so model names referenced by imported words' asserted effect statements resolve in the generated file.

#### Scenario: Imported model name resolves
- **WHEN** `exp.ffp` imports a file whose asserted effects reference a model defined in that file's sidecar
- **THEN** the generated Lean for `exp.ffp` imports that sidecar module and the asserted statements elaborate

### Requirement: Sidecar safety checks and diagnostics
The system SHALL apply the existing forbidden-token check (`sorry` / `admit` / `axiom` rejected up front) to sidecar text before importing it, SHALL attribute sidecar compile errors to the sidecar file while failing that ff file's check, SHALL discover proof macros defined in sidecars for bare `@by-proof NAME` recognition, duplicate/unused diagnostics, and emission identically to `@lean`-defined macros, and SHALL reject a proof macro defined in both the `@lean` block and the sidecar of one file with an error naming both locations.

#### Scenario: Unsafe token in sidecar
- **WHEN** a sidecar file contains `sorry`, `admit`, or `axiom`
- **THEN** the generator rejects it up front naming the sidecar file, before any theorem is emitted

#### Scenario: Broken sidecar
- **WHEN** a sidecar file fails to compile
- **THEN** that ff file's check fails with the error attributed to the sidecar file, and no word from the ff file is reported proven against the broken sidecar

#### Scenario: Proof macro from sidecar
- **WHEN** an effect ends with bare `@by-proof NAME` and `NAME` is defined as a proof macro (`macro "NAME" : tactic => `(tactic| fbm_unscoped ( … ))`) in the file's sidecar
- **THEN** recognition, diagnostics, and emission behave exactly as for an `@lean`-defined proof macro, with body names resolving at the use site in the generated file

#### Scenario: Edited sidecar is rechecked
- **WHEN** a sidecar file is edited after a successful check and the ff file is checked again
- **THEN** the check uses the edited sidecar source, never a stale compiled artifact

### Requirement: `@snapshot` assertions parse as local contracts in definition bodies

The system SHALL parse `@snapshot` comments inside a definition body as mid-body assertions with the grammar: optional name, stack picture in existing notation (bottom-to-top, framed rest markers), optional queue picture after `|`, optional `ensures` proposition, optional `decreases` expression, optional `@ruleset` clauses when the `sealed-definitions` change has landed (no `@unfolding` clause in the initial introduction), and optional single proof clause, in that fixed order. The picture SHALL carry no `==` and no word name. A snapshot outside a definition body, a malformed or out-of-order clause, a duplicate snapshot name, a witness name colliding with an effect binder, or an unbound name in the picture or `ensures` SHALL be a clean problem naming the word, file, and line.

#### Scenario: Named strong-form snapshot

- **WHEN** a body contains `/* @snapshot refined: x guess' ensures guess' = (x / guess + guess) / 2 */`
- **THEN** the generator records a snapshot named `refined` whose stack picture is `x guess'` and whose `ensures` fact relates the witness `guess'` to the already-bound `x` and `guess`

#### Scenario: Snapshot outside a definition

- **WHEN** top-level code carries a `@snapshot` comment
- **THEN** the generator reports a clean problem and emits no theorem for it

### Requirement: Snapshots are cut points with segment obligations

The system SHALL split a snapshotted body into segments at each snapshot and emit one obligation per segment per effect case: the first segment from the effect inputs and `requires` to the first snapshot, each middle segment from one snapshot to the next, and the final segment from the last snapshot to the effect outputs and `ensures`. Segment results SHALL compose through `Spec.seq` / `execQ_append` to prove the final `@effect` with its statement unchanged. The suffix segment proof SHALL start from the snapshot state without unfolding the prefix segment.

#### Scenario: `rot` proved through its snapshot

- **WHEN** `rot: bury /* @snapshot c a b */ swap ;` is processed under its `@effect`
- **THEN** the generator emits a `bury` segment obligation ending at stack `c a b`, a `swap` segment obligation starting from `c a b`, and composes them into the unchanged final `rot` effect theorem

#### Scenario: Two snapshots, three segments

- **WHEN** a word body carries two `@snapshot` comments
- **THEN** the generator emits three segment obligations in body order and composes all three into the final effect

### Requirement: Weak and strong assertion forms

The system SHALL treat primed variables (`guess'`) in a snapshot picture as fresh existential witnesses that become stable named values for the `ensures` clause and all later segments. Names already bound by the effect inputs or an earlier snapshot SHALL refer to the same values. A new unprimed unbound name SHALL be a clean problem. The weak form (picture only) SHALL assert stack and queue shape and order; the strong form SHALL additionally assert the `ensures` proposition, which later segments may use as a hypothesis.

#### Scenario: Shape error caught by a snapshot

- **WHEN** a snapshot claims a stack shape the preceding segment does not produce
- **THEN** that segment obligation fails, while a snapshot with the correct shape proves

#### Scenario: Strong-form fact carries the suffix

- **WHEN** a snapshot asserts `ensures 0 < guess'` and the following segment divides by `guess'`
- **THEN** the suffix segment proof may use the positivity fact without re-deriving it from the prefix

### Requirement: Per-segment proof ladder and default automation

The system SHALL prove a segment with no proof clause by default automation at plain-`@effect` strength (`fbm_verify` over direct-callee effect theorems with arithmetic and rewriting closers and snapshot facts as hypotheses). A snapshot SHALL accept `@by-proof`, `@by-induction`, `@by-axiom`, or `@by-shape` covering its segment with the same payload and justification rules as on `@effect`. When snapshots are present, a proof clause on the `@effect` SHALL cover only the final segment (final-segment rule, decided 2026-12-19), with no whole-word bypass; words without snapshots SHALL keep whole-word clause meaning. An admitted segment SHALL taint the composed final effect as assumed, with the segment named in the report.

#### Scenario: Segment hand proof stays local

- **WHEN** one segment of a snapshotted word carries `@by-proof` and the other segments carry no clause
- **THEN** the hand proof discharges only its segment and the remaining segments are proved by default automation

#### Scenario: Effect clause covers only the final segment

- **WHEN** a snapshotted word carries an `@effect` proof clause and earlier segments carry no clause
- **THEN** the clause discharges only the final segment, earlier segments are proved by their own routes, and an admitted `@effect` clause taints only the final segment

#### Scenario: Admitted segment taints the effect

- **WHEN** a snapshot carries `@by-axiom` with a justification and every other segment proves
- **THEN** the final effect is reported as assumed, naming the admitted segment, and the assumption is charged once in the proven/assumed counts

### Requirement: Placement semantics for branches, quotations, and recursion

The system SHALL give a snapshot the meaning that the assertion holds every time execution reaches that point, specialised by placement. A snapshot inside a conditional arm SHALL apply only on that path and its segment may use the branch fact; a snapshot after a merge SHALL be discharged on all paths. A snapshot inside a quotation executed by the enclosing segment SHALL apply on every evaluation of that quotation, including recursive entries. A snapshot inside a quotation constructed only as data, or inside a nested quotation whose execution the segment proof does not model, SHALL be a clean problem naming the placement.

#### Scenario: Branch-arm snapshot uses the branch fact

- **WHEN** a snapshot sits inside the nonzero arm of a conditional and asserts a fact that only holds when the flag is nonzero
- **THEN** the segment obligation for that arm may use the nonzero branch fact and the other arm is unaffected

#### Scenario: Data-quotation snapshot rejected

- **WHEN** a snapshot sits inside a quotation literal that the word only pushes as data
- **THEN** the generator reports a clean problem naming the unsupported placement and emits no segment obligation for it

### Requirement: `decreases` measures feed induction only

The system SHALL accept a `decreases` clause only in a recursive word, on a snapshot whose following segment contains a recursive call to the same word, with the measure expressed over values bound at that snapshot. The generated obligation SHALL require the measure to strictly decrease at the recursive call under the snapshot facts, for consumption by the existing `@by-induction` skeletons. A `decreases` clause in any other placement, or a measure the skeleton cannot consume, SHALL be a clean problem.

#### Scenario: Loop invariant with measure

- **WHEN** a recursive word carries a snapshot asserting its loop invariant with `decreases N` before the recursive call segment
- **THEN** the induction obligation includes showing the recursive call's measure is strictly below `N` under the invariant facts

#### Scenario: Misplaced decreases rejected

- **WHEN** a non-recursive word carries a snapshot with a `decreases` clause
- **THEN** the generator reports a clean problem naming the snapshot

### Requirement: Per-segment failure attribution and counting

The system SHALL report a failing segment against its ending snapshot (name or position), or against the final effect for the last segment, naming word, effect case where applicable, file, and line, with the residual goal stated in snapshot terms where names can be mapped back. Proven/assumed counting SHALL charge each admitted segment once, count the final effect as assumed when any segment is admitted, and SHALL NOT count segment obligations as separate proven words. Words without `@snapshot` comments SHALL emit and report exactly as before.

#### Scenario: Deliberately wrong snapshot

- **WHEN** a snapshot's claimed stack does not match the preceding segment's actual stack
- **THEN** the check reports `not ok` on that segment naming the snapshot, locating the bug in the segment before it rather than in the whole word

#### Scenario: Correct snapshot, failing suffix

- **WHEN** every snapshot holds but the final segment cannot reach the effect outputs
- **THEN** the failure is attributed to the final segment, locating the bug after the last snapshot

### Requirement: Stack-form quotation slots emit a bound-rest body hypothesis

The system SHALL translate a stack-form quotation slot `[..R v1 .. vk -- ..S]` (bare output rest that is the statement's output rest) into a body hypothesis that binds the slot's named rests and quantifies only over the queue picture: `hbody : ∀ (qq0 : Stack), Spec B_body (fun st qu _ _ acts d => st = vk :: ... :: v1 :: R ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)`. The hypothesis SHALL NOT quantify over the input frame or the output stack, and SHALL be satisfiable by a concrete quotation body transforming the named input rest to the named output rest. Effect syntax SHALL be unchanged by this requirement. Value-form, functional, and list quotation slots SHALL keep their existing frame-polymorphic hypotheses.

#### Scenario: Frame-preserving caller composes through sip sealed

- **WHEN** `sip` (`..R A [..R A -- ..S] == ..S A`) is proved under sealing with its inferred allowance
- **THEN** the proof composes `over` and `slip` through their effect theorems, supplying `slip`'s body hypothesis from `sip`'s own bound-rest hypothesis, and does not unfold `slipProg`

#### Scenario: Value-form caller composes through bi sealed

- **WHEN** `bi` (`..R A [A -- C] [A -- D] == ..R C D`) or `bi2` is proved under sealing with its inferred allowance
- **THEN** the proof composes `sipd`/`dig`/`slip` (respectively `dip` and its literal body) through their effect theorems, instantiating the value-form body hypotheses at the bound rest, and does not unfold a sealed `Prog` definition

#### Scenario: Concrete quotation caller supplies the hypothesis

- **WHEN** a caller applies `dip` or `sip` to a concrete quotation whose body transforms the named input rest to the named output rest
- **THEN** the caller proof can supply the callee's body hypothesis from the concrete body's spec, because the hypothesis is satisfiable

#### Scenario: Second branch arm binds its own output rest

- **WHEN** the second `branch` effect (`..R F [..R -- ..S] [..R -- ..T] == ..T`) is emitted
- **THEN** its body hypothesis binds the output rest `T`, not a universally quantified stack

### Requirement: Branch effects are not auto-applied inside induction skeletons

The system SHALL NOT auto-apply `branch_effect_1` or `branch_effect_2` as callee candidates in `fbm_verify` while an induction hypothesis (`ih` or `ih_call`) is in the local context. Induction skeleton proofs SHALL keep the peeling path through `branch`/`choose`/`cond` with the skeleton-decided flag. Explicit dependency lists and hand-written proofs SHALL remain able to apply the branch effect theorems.

#### Scenario: Factorial induction still proves

- **WHEN** `!` in `ff/lib/math/num.ffp` is proved by its `@by-induction` skeleton after the bound-rest translation lands
- **THEN** the proof passes without committing branch composition inside the skeleton, instead of timing out on the recursive literal body

#### Scenario: Decided-flag branch caller outside induction still composes

- **WHEN** an ordinary (non-induction) caller composes `branch` at a decided flag under sealing
- **THEN** the branch effect theorem for the decided arm remains available as a callee candidate

### Requirement: Short-circuit combinators state conditional evaluation via decided-arm effects

The system SHALL allow a short-circuit combinator to state conditional evaluation as split decided-arm effects: the decided arm (first flag determines the result) SHALL leave the unevaluated quotation untyped so that no body hypothesis is generated for it, imposing no contract on a body that never runs; the undecided arm SHALL carry the second quotation's body contract. For `or_else` the arms are `A [A -- B] Q == 1 requires B != 0` and `A [A -- B] [A -- C] == C requires B == 0`; for `and_also`, `A [A -- B] Q == 0 requires B == 0` and `A [A -- B] [A -- C] == C requires B != 0`. No new effect syntax is introduced.

#### Scenario: Caller with crashing second quotation composes

- **WHEN** a caller applies `or_else` with a first quotation whose flag is decided nonzero and a second quotation that crashes on the input
- **THEN** the caller proof composes through the decided arm without supplying any contract for the second body

#### Scenario: Evaluate-both rewrite cannot prove the decided arm

- **WHEN** a definition evaluates both quotations and combines the flags (e.g. `bi` then `or`)
- **THEN** it does not prove the decided-arm effect, because its execution errors on a crashing second body where the short-circuit definition returns the decided result

#### Scenario: Decided arms seal

- **WHEN** each `or_else`/`and_also` arm is proved under sealing with its inferred allowance
- **THEN** the proof composes `dip` and the matching `branch` arm through their effect theorems and does not unfold a sealed `Prog` definition

### Requirement: Sibling effect arms are selected by requires discharge

When several effect theorems for one definition are proof candidates (sibling arms), the prover SHALL commit only an arm whose `requires` is dischargeable from the local context, in both sealed allowance application and ambient auto-callee selection, rather than committing the first shape match and stranding side goals.

#### Scenario: Both branch arms in allowance

- **WHEN** a decided-arm proof's allowance lists both `branch_effect_1` and `branch_effect_2` and the context decides the flag
- **THEN** the prover applies the matching arm and does not strand a contradictory flag side goal

#### Scenario: Sibling arms ambiently

- **WHEN** `or_else` and `and_also` both carry split arms and `and_also` is proved ambiently with `or_else`'s arms in the environment
- **THEN** the ambient proof succeeds with verdicts unchanged


### Requirement: Output sequence slot elaborates to existential code with dispatchBody/body contract

An output stack element written as a sequence slot `[..EXPR]` SHALL elaborate to an existential quotation code plus a dispatchBody/body contract in the postcondition: there exist a code `Q` and body tokens such that the output element is `Q`, `dispatchBody d' Q = some body` in the final defs `d'` (user-code lookup, code 0 = empty body), and the body contract states that evaluating the body pushes exactly the elements of `EXPR`, in order, over any framed rest. The same existential output-code elaboration SHALL apply to output code slots (`[..F -- ..T]`), with the slot's stack contract as the body contract. A caller SHALL be able to compose through the produced quotation using only the dispatchBody fact and body contract, without knowledge of its construction history. Sequence data `[..X]` and code `[X -- Y]` SHALL remain distinguished by `--` as in input position.

#### Scenario: Map output statement elaborates

- **WHEN** `map` carries the effect `[..A] [A -- B] == [..map([A -- B], ..A)]`
- **THEN** the statement elaborates and emits a theorem whose postcondition existentially provides the output quotation code, its dispatchBody in the final defs, and a body contract pushing exactly the mapped elements — where `'[..B]'` previously could not appear in the outputs and no theorem was emitted

#### Scenario: Caller composes through a constructed quotation

- **WHEN** a caller evals, collects with `in`, or composes a quotation produced under an output sequence or code slot
- **THEN** the caller's proof uses only `dispatchBody d' Q = some body` and the body contract, and does not depend on the tokens or cons history that constructed `Q`

### Requirement: Elementwise models mapFn/filterFn over the quotation body

The system SHALL provide `mapFn` and `filterFn` helpers in `Fbm/Prover.lean` mirroring `reduceFn`: each is a `noncomputable def` over the quotation's `List Tok`, the `Defs`, and the input element list, returning the output element list, with an inductive spec (`mapSpec`/`filterSpec`) and an `_eq_of_spec` theorem tying the helper to its spec. The effect spellings `map([A -- B], ..A)` and `filter([A -- B], ..A)` SHALL translate to `mapFn`/`filterFn` applications over the slot quotation's body, following the fold-notation pattern; as a bare (non-slot) output the model list SHALL splice onto the stack (like `reverse(..E)`): the whole stack when the input rest is consumed (the private helper contracts), above the preserved implicit frame when the input is a quotation, and above a named output rest when one is written; a whole-stack input SHALL NOT gain a synthetic rest beneath additional outputs. The spellings `headOf(..E)` and `tailOf(..E)` SHALL translate to `Fbm.seqHead`/`Fbm.seqTail` over the rest stack (top-first list: `seqHead` returns the bottom (last) element, `seqTail` returns the remaining prefix with that element removed), `tailOf` splicing as a bare output. The `filter` statement SHALL state the output as the subsequence selected where the predicate flag is nonzero, not as `[..B]`.

#### Scenario: Filtering states a subsequence

- **WHEN** `filter` carries the effect `[..A] [A -- B] == [..filter([A -- B], ..A)]`
- **THEN** the emitted statement's output body contract pushes exactly `filterFn` applied to the predicate body and `..A`, the subsequence of `..A` the predicate selects

#### Scenario: Model tied to its spec

- **WHEN** a proof establishes `mapSpec` (resp. `filterSpec`) for a quotation body, defs, input list, and output list
- **THEN** `mapFn_eq_of_spec` (resp. `filterFn_eq_of_spec`) equates the model function application with that output list, as `reduceFn_eq_of_spec` does for `reduceFn`

### Requirement: Grow-flag defs-growth postcondition

An effect SHALL declare defs growth explicitly with the `+CONS` capability flag on the RHS of the `@effect` picture, immediately after the output stack and before any `requires`/`ensures` clause (e.g. `@effect compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T] +CONS`); LHS placement SHALL be rejected with a placement error. A `+CONS` effect's postcondition SHALL state defs extension (`∃ extra : Defs, d' = defs ++ extra`, existing lookups stable via `lookup_ext`) instead of defs equality. An unflagged effect SHALL keep the `d' = defs` postcondition unchanged. Growth SHALL NOT be inferred: a sequence/code-slot output without `+CONS` SHALL be an emitter error naming the missing flag. A caller of a `+CONS` word or of the `cons` primitive, transitively through uneffected intermediates, SHALL declare `+CONS` on each of its effects (cascade rule); the emitter SHALL check this over the definition token graph (quotation-literal mentions count) and report violations as problems with no theorem emitted. The `cons` primitive SHALL declare `+CONS` and keep its exact appended-body statement. `+CONS` SHALL NOT combine with `ERROR`/`io`/`exit` statement kinds, and `eval`/`?` SHALL reject it. The capability-flag syntax SHALL also specify `+IO` (the word may perform IO — print/put/read/write/open/close/exit/rand/clock — so acts/input/oracle postconditions may change) and `+QUEUE` (net queue growth: the queue postcondition is extension rather than `q' = qq`), with the same cascade shape; `+IO` SHALL be implemented as declaration plus cascade (see primitives-prelude requirement); until its postcondition mechanism lands, the emitter SHALL reject `+QUEUE` as specified but not yet implemented, and SHALL reject unknown or duplicated capability flags.

#### Scenario: Construction word declares +CONS

- **WHEN** `unit` carries `@effect unit: A == [A] +CONS` and its body conses a new quotation body onto defs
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

#### Scenario: +QUEUE specified, not implemented

- **WHEN** an effect declares `+QUEUE`
- **THEN** the emitter reports that the flag is specified but not yet implemented (only `+CONS` and `+IO` are implemented) and emits no theorem for that effect

### Requirement: Seq construction and wrapper words restated at full statement strength

The eleven public words `unit`, `pair`, `stack`, `compose`, `in`, `map`, `filter`, `reverse`, `tail`, `first`, `last` in `ff/lib/seq/seq.ffp` SHALL be restated at full statement strength under the output-slot elaboration, elementwise models, and the `+CONS` capability flag, with the `+CONS` cascade annotated through their callers (`reduce_l!`, `foldl!`, `foldr`, `foldl`, `sum`, `product`, `length`, `emptyq?`); none of the eleven SHALL remain `@by-shape`: `unit: A == [A] +CONS`, `pair: A B == [A B] +CONS`, `stack: ..R == [..R] +CONS` (these three and the wrappers routing through `stack` no longer carry the empty-quotation premise; system-op dispatch makes code 0 nop definitional), `compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T] +CONS`, `in: [..F -- ..F ..O] == [..X -- ..X ..O] +CONS`, `map: [..A] [A -- B] == [..map([A -- B], ..A)] +CONS`, `filter: [..A] [A -- B] == [..filter([A -- B], ..A)] +CONS`, `reverse: [..E] == [..reverse(..E)] +CONS`, `tail: [H ..T] == [..T] +CONS`, `first: [H ..T] == H +CONS`, `last: [..H T] == T +CONS`. Each word SHALL be discharged where its proof closes; where it does not close it SHALL be `@by-axiom` with the justification naming the exact remaining blocker (parked callee contract, specific head-composition step, missing projection shape), never generic prover-gap. Private helpers (`__map`, `map!`, `__filter`, `filter!`, `head!`, `tail!`) SHALL be proved only where a public discharge is shown to need their contract, per the private-effect policy. Proven-modulo taint through still-admitted callees SHALL be derived from proof-term axiom closure, and the admissions ledger SHALL be regenerated with the `@by-shape` migration distinguished from new admissions. Proven count SHALL NOT drop.

#### Scenario: Compose exact under +CONS cascade

- **WHEN** `compose` carries an exact `+CONS` statement (discharged), `in`/`last` carry exact `+CONS` statements admitted `@by-axiom`, and downstream `length`/`emptyq?`/`sum`/`product` declare `+CONS`
- **THEN** `sum`/`product`/`foldl!` composition closes through the extension postcondition without any caller claiming `d' = defs`, `length`/`emptyq?` stand exact `@by-axiom` with the stack-capture blocker named, empty-quotation premise removed with system-op dispatch (their previous conditional status rested on the vacuous `@by-shape` `last` statement), and no proven word regresses

#### Scenario: Undischarged word admitted exactly

- **WHEN** a restated word's proof does not close, e.g. `map` routing through parked `map!`/`__map` giving no contract
- **THEN** the word stands `@by-axiom` with the full elaborated statement and a justification naming that exact blocker, and no discharge is claimed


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

### Requirement: Named RHS hypotheses and nameable bound objects

An `@effect` SHALL accept named hypotheses on the RHS: `requires hname : <Lean prop>` binds `hname` in the proof context for `@by-proof` bodies (`ensures` names the bound objects themselves; a hypothesis is a proof, not a proposition), while unnamed `requires` keeps the `hw` hypothesis; several `requires` clauses MAY appear. `requires`/`ensures` Lean text MAY reference the objects the theorem already binds — input slot body hypotheses (`hbody`, `hbodyB`, … as generated), slot codes/bodies and their lookup facts, `defs`, and named rests — and, for sequence or constructed-quotation outputs, the allocated code and body under the stable reserved names `out_code`/`out_body` (later outputs numbered), with author `ensures` elaborated inside the output-body existential so input/output body relations are statable. Bound-object clauses SHALL pass verbatim as Lean, never FF-translated. Referencing an unbound or reserved bound-object name SHALL be a clean emitter problem, never silent universal quantification. A named hypothesis SHALL be a caller obligation: composing through the callee either discharges it from context or fails naming the undischarged hypothesis, never silently assuming it. Helper lemmas named in `requires`/`ensures` text SHALL join the theorem's inferred sealing allowance.

#### Scenario: Ensures-side naming composes downstream

- **WHEN** a sequence-output word states an `ensures` over `out_body`/`out_code` and a caller composes through it
- **THEN** the word proves with the author ensures inside the output-body existential and the caller proves through the strengthened contract

#### Scenario: Requires-side hypothesis discharged by witness caller

- **WHEN** a word carries `requires hname : <prop over its inputs>` and a caller in context can prove the proposition
- **THEN** the caller composes through the callee discharging `hname`; a caller that cannot discharge it fails with the undischarged hypothesis named, and no proof silently assumes it

#### Scenario: Unbound bound-object name rejected

- **WHEN** `requires`/`ensures` references `hbodyC` on an effect with one slot, or `out_body` on an effect with no constructed output
- **THEN** the emitter reports a clean problem naming the unbound name and emits no theorem

### Requirement: Named-hypothesis vacuity guards

Ensures-side naming SHALL be the preferred direction, creating no caller obligation. A requires-side named hypothesis on a public word SHALL be gated by a satisfiability witness: the pins gate SHALL list every public named hypothesis beside the ledger headline and SHALL fail when one has no registered discharging witness caller, so a vacuous hypothesis cannot count as proven. A public named hypothesis SHALL reference at least one input-bound object and SHALL NOT reference output-only variables, `out_code`/`out_body`, or internal construction binders; such laundering forms SHALL be rejected with a clean problem. Named hypotheses on `+IO` effects SHALL be rejected while the IO trace is unmodeled. Private words MAY carry requires-side hypotheses as documentation under the force-unfold policy. Named hypotheses combined with `@by-shape`, the quotation primitives, `else ERROR`, or snapshots SHALL be clean emitter problems, never silently dropped.

#### Scenario: Vacuous public hypothesis without witness rejected

- **WHEN** a public word carries a requires-side named hypothesis no witness caller discharges
- **THEN** the pins gate fails naming the word and hypothesis, however satisfiable the proposition looks

#### Scenario: Laundering and draw hypotheses rejected

- **WHEN** a public named hypothesis mentions only outputs or internal construction, or a `+IO` word states a hypothesis over its draw
- **THEN** the emitter reports a clean problem naming the form and emits no theorem; the word stands admitted with its blocker named instead

### Requirement: TS optimizer rewrites proven as prelude words

The TS compiler optimizer peephole rules that are sound under the current `Fbm.Interp` semantics SHALL be stated in `ff/lib/rewrites.ff` as synthetic private words with `@effect` annotations (null sequences, algebraic identities, swap-commutativity), loaded implicitly as a prelude like `ff/lib/primitives.ff`: assumed trusted base counted separately as rewrites in other checks, proven against the interpreter semantics when `rewrites.ff` itself is the check target (gate run), never in the admissions ledger or proven-modulo headline. The emitter SHALL register rewrite effect theorems as candidates in every sealed allowance. Rules depending on IO/oracle consumption, push-dup candidate shape, or inlining SHALL be documented as deferred with reasons, not silently omitted. With system-op dispatch (#128), code 0 dispatches the empty body definitionally, so quotation rewrite rules that ride that identity SHALL be stated and proven: `0 eval` as an identity, and single-word quotation `eval` cancellation for fixed representative core words (`[dup] eval`, `[drop] eval`, `[swap] eval`) whose wrapped body is the core word itself. The general `n eval` variable rule, unevaluated empty/single-word quotation pointer replacement, conditional quotation rules, and cons/eval cancellation SHALL remain unstated unless a fixed synthetic candidate avoids wrong-instantiation or quotation-contract gaps.

#### Scenario: Identity sequence word proves through automation

- **WHEN** a word body is an identity rewrite sequence (e.g. `swap swap`, `dup drop`, `q< q>`)
- **THEN** its effect proves through `fbm_verify` composition, with the rewrite candidate available in both ambient and sealed modes

#### Scenario: Algebraic identity word proves

- **WHEN** a word body is `0 +`, `1 *`, `swap +`, or another algebraic rewrite
- **THEN** its stated effect proves without new syntax, and proven counts do not drop

#### Scenario: Rewrite does not bypass a sealed callee contract

- **WHEN** a sealed caller's callee body is a rewrite sequence (e.g. `idpos: 0 +`) but its contract is weaker than the caller's stated effect
- **THEN** ordinary allowed callees compose first, the sealed-head check refuses the sealed definition by name before any rewrite candidate is tried, and the caller fails sealed; a word whose own body is `0 +` still proves
