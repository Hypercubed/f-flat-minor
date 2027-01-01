# Proposal: sequence-slot

## Why

Parameter quotation contracts already exist and work: `[..R -- ..S]` code slots compose sealed through slip/dip/run/sip/bi/branch, `times`, `loop`, and the seq discharge (`reduce!`/`reduce_r!`/`foldr!`/`foldl!` proven with `[A B -- C]` slots and model functions `reduce([A B -- C], ..E)`). What is missing is narrower (quotation-contract research, 2026-12-30, base `lean` at #118):

1. **Quotation-as-sequence data on the output side.** `[..A]` as an input partially works (`length`/`emptyq?` proven, `foldr`/`foldl` stated), but an output sequence element cannot appear at statement elaboration: `map`/`filter`/`reverse` justifications say output quotation element `'[..B]'`/`'[..V]'` cannot appear in the outputs, no theorem emitted. Their `@by-shape` clauses state only that a newly-created quotation comes out, not what its elements are.
2. **No elementwise model relation.** Even with output elaboration, `[..A] [A -- B] == [..B]` does not state that the B-elements are the quotation applied to the A-elements. `filter`'s current statement is also wrong-shaped: the predicate is `[A -- B]` where B is a flag, and the output is a subsequence of A, not `[..B]`.
3. **Quotation construction and defs growth.** `unit`/`pair`/`stack`/`compose`/`in`/`tail` output newly-created quotations; the macro rejects the `cons_out` form, nested cons does not nest, and cons appends bodies to `defs`, so the standard postcondition `d = defs` is unreachable for any word whose body conses (the exact `reduce_l!`/`foldl` blocker: "cons cons append two defs entries so effect post d=defs unreachable"). Value projection (`first`/`last`) is likewise unautomated.

Eleven public words in `ff/lib/seq/seq.ffp` sit `@by-shape` on exactly these three gaps: `unit`, `stack`, `in`, `pair`, `compose`, `map`, `first`, `tail`, `reverse`, `filter`, `last`. Because `compose`/`in` are callees of most of the others, their admissions also taint downstream proofs as proven-modulo.

This change implements Design A from the research: extend the existing notation with an output sequence slot and elementwise model functions, rather than naming quotation parameters (Design B, Factor-style `Q:[A -- F(A)]` — cleaner for multi-quotation statements, but parser churn everywhere slots appear and no additional words discharged) or a requires-style hypothesis clause (Design C — most expressive, least legible, caller obligation becomes manual hypothesis discharge; rejected except as an escape hatch).

## What Changes

- **Output sequence slot `[..EXPR]`.** An output stack element written `[..EXPR]` elaborates to an existential quotation code plus a lookup/body contract in the postcondition: there exist a code `Q` and body tokens such that the output element is `Q`, `lookup d' Q = some body` in the final defs `d'`, and the body contract states that evaluating the body pushes exactly the elements of `EXPR`, in order. The same existential output-code elaboration applies to output code slots (`[..F -- ..T]`), where the body contract is the slot's stack contract; the sequence slot is the new case. `[..X]` data vs `[X -- Y]` code stays distinguished by `--`, as now.
- **Elementwise models `mapFn`/`filterFn`.** Model functions over the quotation body, mirroring `reduceFn (qb : List Tok) (defs : Defs) (xs : List Int)`: `mapFn`/`filterFn` take the predicate/function quotation's `List Tok`, the `Defs`, and the input element list, and return the output element list, each with an inductive spec (`mapSpec`/`filterSpec`) and an `_eq_of_spec` theorem tying the helper to its spec. Effect spellings follow the fold-notation pattern: `map([A -- B], ..A)`, `filter([A -- B], ..A)`.
- **Defs-growth postcondition (grow flag).** An effect whose statement or body constructs quotations may set the grow flag: the postcondition's `d = defs` is replaced by `d' extends defs` — the final defs append-extend the initial defs, so every pre-existing lookup is preserved. The default postcondition is unchanged (`d = defs`); only flagged effects weaken, and lookup preservation is the composition interface callers use.
- **Restate the eleven words** at full statement strength, no longer `@by-shape`:
  - `map: [..A] [A -- B] == [..map([A -- B], ..A)]`
  - `filter: [..A] [A -- B] == [..filter([A -- B], ..A)]` (output a subsequence of `..A`, correcting the wrong-shaped `[..B]`)
  - `reverse: [..E] == [..reverse(..E)]`
  - `tail: [H ..T] == [..T]`
  - `first: [H ..T] == H`, `last: [..H T] == T`
  - `unit: A == [A]`, `pair: A B == [A B]`, `stack: ..R == [..R]`
  - `compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T]`
  - `in: [..F -- ..F ..O] == [..X -- ..X ..O]`
  Construction words carry the grow flag; statements elaborate as existential output code + lookup/body contract.
- **Discharge what closes; admit the rest exactly.** Each restated word is discharged if its proof closes through the new elaboration and proven callees. What does not close becomes `@by-axiom` — the full statement now elaborates, so `@by-shape` is no longer justified for these words — with the justification naming the exact remaining blocker (e.g. a parked `map!`/`filter!`/`head!`/`tail!` callee contract, head-composition automation), never a generic "prover-gap". Private helpers (`__map`, `map!`, `__filter`, `filter!`, `head!`, `tail!`) are proved only where a public discharge is shown to need them, per the private-effect policy.
- **Guide and ledger.** EFFECT-GUIDE documents the output sequence slot, `mapFn`/`filterFn`, and the grow flag; the admissions ledger is regenerated, and proven-modulo taint through `compose`/`in` is re-measured from proof terms.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: output sequence slot `[..EXPR]` elaborating to existential quotation code with lookup/body contract in the postcondition; `mapFn`/`filterFn` elementwise models over the quotation body; grow-flag defs-growth postcondition (`d' extends defs`); the eleven seq words restated at full statement strength.

## Impact

- `lean-proof/EffectMacro.lean` / `lean-proof/emitter.py`: output-slot elaboration (sequence and code), grow-flag postcondition, `map`/`filter` translator mappings following the fold-notation pattern.
- `lean-proof/Fbm/Prover.lean`: `mapFn`/`filterFn` with `mapSpec`/`filterSpec` and `_eq_of_spec` theorems beside `reduceFn`; defs-extension lookup-preservation lemmas.
- `ff/lib/seq/seq.ffp`: eleven `@by-shape` clauses restated; discharges or `@by-axiom` with exact blockers; private helpers touched only where downstream discharge requires it.
- `lean-proof/EFFECT-GUIDE.md`: sequence-slot, model-function, and grow-flag documentation.
- `lean-proof/admissions.json`: regen; `@by-shape` entries for the eleven words leave the ledger as discharges or `@by-axiom` entries; proven-modulo sets re-derived.
- Non-goals: named quotation parameters (Design B) and requires-clause hypotheses (Design C); nested-times literal-body contract composition (`^^`/`^^^` — a separate prover item, not bundled); `foldr`/`foldl` head-composition prover-gap and `reduce_l!` discharge (the grow flag removes their defs falsehood, but restating/discharging them is a follow-up, not this change); `__seq=`/`seq=` list equality; changing the one-bare-rest limit.
