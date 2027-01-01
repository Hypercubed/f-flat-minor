# Design

## Context

Fold notation (PR #60) established the pattern: a value-level spelling in the effect expression language, a one-line translator mapping in `emitter.py`, and a `noncomputable def` helper in `Fbm/Prover.lean` (`reduceFn`, `foldrFn`) with an `_eq_of_spec` theorem tying the helper to its `Spec`. The seq library's remaining parked words need the same treatment, but for list-valued operations rather than folds. The nine parked words in `ff/lib/seq/seq.ffp`:

- `__map` / `map!`: elementwise mapping over a stack segment. Parked on the one-bare-rest limit (`__map`) and on the missing `mapFn` helper (`map!`: "macro rejects rests named differently on input and output").
- `head!` / `tail!`: projection onto the first element / remaining elements. Parked on the one-bare-rest limit.
- `reverse!`: list reversal. Parked on the one-bare-rest limit.
- `__filter` / `filter!`: selective filtering. Parked on the one-bare-rest limit (`__filter`) and on the missing `filterFn` helper (`filter!`).
- `__seq=` / `seq=`: element-wise equality of two quotations. Parked because the emitter cannot generate quotation inputs with bare-rest element lists.

The quotation-returning wrappers (`map`, `first`, `tail`, `reverse`, `filter`) already carry `@by-shape` effects stating the output is a newly-created quotation; they are not parked, but they state shape only, not value. The one-bare-rest limit itself is not changed by this proposal — the notation routes around it by naming the list as a value (`..R`, `[..A]`) instead of as a bare rest.

## Goals / Non-Goals

**Goals:** value-level spellings for `map`/`filter`/`reverse`/`head`/`tail`/`seq=`; `mapFn`/`filterFn` helpers mirroring `reduceFn`/`foldrFn`; the nine parked words emit and elaborate as real `@effect` annotations; parsed-equal TAP throughout.
**Non-Goals:** proving the nine words (task 10); changing the one-bare-rest limit; new-quotation words; upgrading the `@by-shape` wrappers to value statements.

## Decisions

- **Follow the fold-notation pattern exactly**: one-line translator mappings in `emitter.py` (spelling → helper application), a `noncomputable def` helper in `Fbm/Prover.lean` per operation, and an `_eq_of_spec` theorem per helper. No new `Spec` shapes; no prover changes.
- **Name the list as a value, not a rest**: the spellings take the element list as a value argument (`..R`, `[..A]`), so the one-bare-rest limit is never hit. This is the same move fold notation made (`foldr([A B -- C], ..E, Z)` names `..E` as the list).
- **`mapFn`/`filterFn` mirror `reduceFn`**: both take the quotation's `List Tok`, the `Defs`, and the input list, and return the output list; both get an `_eq_of_spec` theorem from their `Spec`. `reverse`/`head`/`tail`/`seq=` need no new helper — they map to existing list operations (`List.reverse`, `List.head?`/`List.tail`, list equality).
- **Acceptance order**: `map!`/`filter!` first (they need the helpers, so they prove the pattern), then `head!`/`tail!`/`reverse!` (notation-only), then `__seq=`/`seq=` (list-equality spelling), then `__map`/`__filter` (the recursive helpers).

## Risks / Trade-offs

- **Risk**: `head!`/`tail!` on an empty list have no first element — the spelling must say what happens (empty-list case) or the effect needs a `requires` on non-emptiness. → **Mitigation**: decide during implementation (probe the runtime behavior on empty input first); a `requires` on the list being non-empty is the conservative default.
- **Risk**: `__seq=`/`seq=` compare quotations of possibly different lengths — the "assumes same length" comment on `__seq=` must become an explicit `requires` or the spelling must handle the mismatch. → **Mitigation**: state the length condition in the effect (`requires` on equal lengths) rather than leaving it as a comment.
