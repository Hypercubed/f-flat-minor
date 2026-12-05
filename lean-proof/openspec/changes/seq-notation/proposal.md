# Proposal

## Why

Fold notation (PR #60, merged) closed the value-level gap for the fold family: `sum`/`product`/`reduce`/`foldr`/`foldl` now state what the number IS (`sum(..R)`, `foldr([A B -- C], ..E, Z)`), not just the stack shape. The rest of the sequence library is still parked on the same shape-only problem. Nine words in `ff/lib/seq/seq.ffp` carry `-effect` comments instead of `@effect` annotations:

- `__map`, `map!`, `head!`, `tail!`, `reverse!`, `__filter`, `filter!`, `__seq=`, `seq=`

They are parked for two reasons. First, the one-bare-rest limit: the notation allows only one bare rest per stack pattern, so a variable-length element list cannot be a second bare rest (`__map: ..F ..E [..F A -- ..F B] == ..F ..M`, `head!: H ..T == H`, `reverse!: ..F ..E == ..F ..V`). Second, `map!`/`filter!` need Lean helpers (`mapFn`/`filterFn`) like `reduceFn`/`foldrFn` before the elementwise statement can elaborate — the macro rejects rests named differently on input and output. The parked `..F ..E == ..F N` patterns state shape only without saying what the output list IS. The quotation-returning wrappers (`map`, `first`, `tail`, `reverse`, `filter`) already carry `@by-shape` effects, but those state only that the output is a newly-created quotation, not its value. This is the Task 6 remainder.

## What Changes

- Add value-level seq notation to the effect expression language for the parked operations, following the fold-notation pattern (one-line translator mappings in `emitter.py`, same as `foldr`/`reduce`/`sum`/`product`): `map([A -- B], ..R)` for elementwise mapping, `filter([A -- B], ..R)` for selective filtering, `reverse(..R)` for list reversal, `head`/`tail` for projection onto the first element / remaining list, and a list-equality spelling for `__seq=`/`seq=`.
- Add `mapFn`/`filterFn` helpers in `Fbm/Prover.lean` (same shape as `reduceFn`/`foldrFn`: a `noncomputable def` over the quotation's `List Tok` + `Defs` + input list, with an `_eq_of_spec` theorem tying it to its `Spec`).
- Rewrite the nine parked words' `-effect` comments as real `@effect` annotations in the new notation, so they emit and elaborate. Proofs stay on the existing machinery (`@by-axiom`/`@by-proof`/`@by-shape` as each word's state warrants); no new proof machinery.
- Out of scope: proving the parked words (that is task 10), and new-quotation words that create quotations (separate change — the `@by-shape` wrappers stay `@by-shape` here).

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: value-level seq notation (`map`/`filter`/`reverse`/`head`/`tail`/`seq=` list operations) + `mapFn`/`filterFn` helpers in `Fbm/Prover.lean`.

## Impact

- `lean-proof/emitter.py` (translator mappings for the new spellings; same one-line pattern as the fold mappings).
- `lean-proof/Fbm/Prover.lean` (`mapFn`/`filterFn` + `_eq_of_spec` theorems; no `Spec` changes expected).
- `ff/lib/seq/seq.ffp` (nine parked `-effect` comments become `@effect` annotations).
- `lean-proof/HELP.md` (seq-notation docs, with the one-bare-rest limit and the `mapFn`/`filterFn` rule).
- Follow-ups (not in this change): proving the nine words (task 10); new-quotation words; the `@by-shape` wrappers (`map`, `first`, `tail`, `reverse`, `filter`) upgrading from shape-only to value statements.
