# Design: sequence-slot

## Context

Code slots `[..R -- ..S]` already work as parameter contracts: core combinators compose sealed through them, `times: A [X -- F X] N == iterates(F,N,A)` binds its model function from the slot, and `reduce!`/`foldr!` are proven with `[A B -- C]` slots plus model spellings (`reduce([A B -- C], ..E)`) translating to `reduceFn (qb : List Tok) (defs : Defs) (xs : List Int)` with `reduceSpec` and `reduceFn_eq_of_spec`. The gap is quotation-as-sequence data on the output side, the elementwise relation, and quotation construction under defs growth (research, 2026-12-30).

Current state in `ff/lib/seq/seq.ffp`: eleven public words `@by-shape` — `unit`, `stack`, `in`, `pair`, `compose`, `map`, `first`, `tail`, `reverse`, `filter`, `last`. `map`/`filter`/`reverse` justifications record that the output quotation element cannot appear at statement elaboration and no theorem is emitted; `unit` records that the macro rejects the `cons_out` form; `pair`/`compose` that `cons_out` does not nest; `first`/`last` that no value-projection shape is automated. `reverse!` and `last!` callees are proven; `map!`/`__map`, `filter!`/`__filter`, `head!`, `tail!` are parked `-effect` comments (one-bare-rest limit, missing `mapFn`/`filterFn`). `reduce_l!`'s `@by-axiom` justification names the defs-growth falsehood exactly: inlined `cons cons` appends two defs entries, so post `d = defs` is unreachable (`Spec.cons` post is `defs ++ bodies`), and `compose`'s `@by-shape` statement cannot pin the composed quotation.

Prior art (research): every typed concatenative language (Cat, Kitten, Factor) separates sequence-of-values from quotation-as-function and types the function parameter by its stack effect with a row variable. Fbm already has the second; it lacks the first. Design A extends the existing notation minimally; Design B (named `Q:` parameters) discharges no additional words at higher churn; Design C (requires-clause hypotheses) makes caller obligation manual. Design A is adopted.

## Goals / Non-Goals

Goals: output sequence slot `[..EXPR]` elaborates for every restated word; elementwise statements for `map`/`filter` via `mapFn`/`filterFn` over the quotation body; a defs-growth postcondition under which construction words can actually prove; the eleven words restated at full statement strength, discharged where the proof closes, `@by-axiom` with the exact blocker where it does not; no `@by-shape` remaining on a word whose full statement now elaborates.

Non-goals: Design B/C notation; nested-times literal-body composition (`^^`/`^^^`); `foldr`/`foldl`/`reduce_l!` discharge (follow-up once the grow flag exists); `__seq=`/`seq=`; lifting the one-bare-rest limit; proving private helpers beyond downstream need (private-effect policy).

## Decisions

### D1. Output sequence slot elaborates to existential code + lookup/body contract

An output element `[..EXPR]` does not elaborate to a literal cons-built value (the `cons_out` form the macro rejects and that does not nest). It elaborates existentially in the postcondition: `∃ Q body, output = Q ∧ lookup d' Q = some body ∧ bodyContract body EXPR`, where `d'` is the final defs and `bodyContract` states that evaluating `body` pushes exactly the elements of `EXPR`, in order, over any framed rest. The existential is what a caller can compose through: to eval, `in`, or `compose` the produced quotation, the caller needs only `lookup d' Q = some body` plus the body contract, never the construction history. The same existential output-code elaboration applies to output code slots (`compose`/`in` outputs `[..F -- ..T]`), with the slot's stack contract as the body contract; the sequence slot is the new case of one mechanism, not a second mechanism.

`[..X]` data vs `[X -- Y]` code remains distinguished by `--`, as in input position today. The list/quotation pun stays in the surface notation; elaboration distinguishes, which is the accepted Design A risk.

### D2. `mapFn`/`filterFn` mirror `reduceFn`, over the quotation body

`mapFn` and `filterFn` are `noncomputable def`s beside `reduceFn` in `Fbm/Prover.lean`, same signature shape: quotation body `qb : List Tok`, `defs : Defs`, input list `xs : List Int`, returning the output `List Int`. Each gets an inductive spec (`mapSpec`/`filterSpec`: elementwise application of the body's `Spec` / selective retention where the predicate flag is nonzero) and an `_eq_of_spec` theorem, exactly as `reduceSpec`/`reduceFn_eq_of_spec`. Effect spellings follow fold notation: `map([A -- B], ..A)` and `filter([A -- B], ..A)` translate to `mapFn`/`filterFn` applications over the slot quotation's body. This states the elementwise relation the current `[..A] [A -- B] == [..B]` cannot, and fixes `filter`'s wrong shape: B is a flag, the output is the subsequence `filterFn` selects from `..A`, not `[..B]`.

### D3. Grow flag: `d' extends defs` replaces `d = defs`, opt-in per effect

Cons appends bodies to defs (`Spec.cons` post `defs ++ bodies`), so any word whose body conses — `unit`, `pair`, `stack`, `compose`, `in`, and everything routing through them — cannot satisfy the standard postcondition `d = defs`; the statement is false, not merely unproven. An effect may set the grow flag, replacing that conjunct with `d' extends defs`: the final defs append-extend the initial defs (`∃ suffix, d' = defs ++ suffix`), hence every pre-existing lookup is preserved (`lookup defs Q = some body → lookup d' Q = some body`). Lookup preservation is the composition interface: a caller composing through a grow-flagged callee keeps its own quotation bodies valid, and the existential output code from D1 is looked up in `d'`, where its body was appended.

The default is unchanged: unflagged effects keep `d = defs`, so existing proofs and caller obligations do not move. The flag is set only where construction actually grows defs; it is a weakening of the postcondition and is therefore visible in the statement, never inferred silently for a word that could state `d = defs`.

### D4. Restatements

All eleven words restate at full statement strength (construction words with the grow flag):

```
unit:    A == [A]
pair:    A B == [A B]
stack:   ..R == [..R]
compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T]
in:      [..F -- ..F ..O] == [..X -- ..X ..O]
map:     [..A] [A -- B] == [..map([A -- B], ..A)]
filter:  [..A] [A -- B] == [..filter([A -- B], ..A)]
reverse: [..E] == [..reverse(..E)]
tail:    [H ..T] == [..T]
first:   [H ..T] == H
last:    [..H T] == T
```

`first`/`last`/`tail` non-emptiness is carried by the `[H ..T]`/`[..H T]` input pattern itself; no separate `requires` is added unless elaboration shows the pattern does not constrain the empty case, in which case the domain is stated explicitly rather than left in a comment.

### D5. Discharge what closes; `@by-axiom` with the exact blocker otherwise

Expected routes, in dependency order: construction first (`unit`/`pair` via cons under D1+D3; `stack` via repeated cons; `compose`/`in` via nested cons pinning the existential body contract), then the wrappers routing through them (`reverse` through proven `reverse!` + `compose`/`in`; `last` through proven `last!` + `compose`/`in`/`eval`; `tail`/`first` through `tail!`/`head!`; `map`/`filter` through `map!`/`filter!` and their recursive helpers).

Private helpers are proved only where a public discharge is shown to need the contract (private-effect policy: downstream-driven, force-unfold admitted private words). Where a proof does not close, the word is `@by-axiom` — full statement elaborated, so `@by-shape` is no longer available as the honest spelling for these eleven — and the justification names the exact remaining blocker: the parked callee and why it gives no contract, the specific head-composition step automation cannot close, or the missing projection shape. "Prover-gap" alone is not an acceptable justification. Proven-modulo taint through still-admitted callees (public or private) is reported from proof terms (`#print axioms` closure), never hand-maintained; if `compose`/`in` discharge, their downstream taint clears and the ledger must show it.

### D6. Sequence

1. Elaboration: output sequence/code slot existential (D1), grow-flag postcondition and lookup-preservation lemmas (D3), `mapFn`/`filterFn` + specs (D2), translator mappings. Pin each with macro/emitter tests: a `[..EXPR]` output elaborates, a grow-flagged post accepts appended defs and rejects a defs that drops an existing lookup, an unflagged effect still requires `d = defs`.
2. Construction words: restate and discharge `unit`, `pair`, `stack`, `compose`, `in` (or `@by-axiom` per D5).
3. Wrappers: restate `map`, `filter`, `reverse`, `tail`, `first`, `last`; discharge through step 2 and proven/parked callees, proving private helpers only on downstream evidence.
4. Guide, ledger regen, taint re-measurement, full gate.

## Risks / Trade-offs

- **Existential output is weaker than a literal value.** A caller cannot compute with the produced quotation's tokens, only eval/compose it through the body contract. That is the correct interface — construction history is not part of the contract — but a downstream proof that was (implicitly) relying on token identity will fail and must be dispositioned, not accommodated by strengthening D1.
- **Grow flag weakens composition.** A caller of a grow-flagged word must carry `d' extends defs` through its own postcondition (setting its own grow flag) or re-establish `d = defs`, which it cannot if the callee actually appended. Expect the flag to propagate up construction call chains (`map`/`filter`/`reverse`/`tail` through `compose`/`in`); that propagation is honest statement, and lookup preservation is what keeps slot hypotheses dischargeable across it.
- **`map!`/`filter!` discharge may be the long pole.** Their parked notation (two rests) is not fixed by D1/D2 alone; public `map`/`filter` may land `@by-axiom` naming the parked callee while the statement becomes exact. That is still progress over `@by-shape`: the contract is stated, elaborated, and composable, and the blocker is named. Hand induction over sequence length composing `in`/`compose` is the follow-up route if the callee contracts do not close.
- **Statement honesty vs discharge.** Restating eleven words changes ledger categories even where nothing discharges (`@by-shape` → `@by-axiom`). Counts before/after are reported with that migration distinguished from new admissions, per the private-effect-policy accounting.

## Acceptance

- Every restated statement elaborates and emits a theorem; no "cannot appear in the outputs" justification remains on the eleven words.
- `mapFn`/`filterFn` elaborate with `_eq_of_spec` theorems; `filter`'s statement is the subsequence form.
- Grow-flagged postconditions accept append-extended defs with lookup preservation; unflagged effects still require `d = defs` (pinned).
- Each of the eleven words is discharged or `@by-axiom` with the exact blocker named; no `@by-shape` remains on them; private helpers proved only on downstream evidence.
- `lake build Fbm` green before the gate; full gate green, pins OK, no verdict regressions beyond the labeled restatements.
- Admissions ledger regenerated; counts before/after reported with `@by-shape` → discharge/`@by-axiom` migration distinguished; proven-modulo sets re-derived from proof terms.
