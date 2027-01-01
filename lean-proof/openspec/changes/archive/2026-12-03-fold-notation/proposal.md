## Why

The parked `-effect` annotations for fold words in `ff/lib/seq/seq.ffp`—and the current `@by-axiom` annotations on `sum`, `product`, `foldr`, and `foldl`—state only stack shape (e.g., `..F ..E == ..F N`), omitting the value contract that the output is actually the sum, product, or fold of the input elements. The effect language, `lean-proof/emitter.py`, `lean-proof/Fbm/EffectMacro.lean`, and `lean-proof/Fbm/Prover.lean` lack the notation and Lean-side denotation needed to express folds over stack rests and `[..A]` quotation lists.

## What Changes

- **Relational fold machinery in `Fbm.Prover`**: Define fuel-free relational fold specifications (`Fbm.foldrSpec`, `Fbm.foldlSpec`, `Fbm.reduceSpec`, `Fbm.reduceLSpec`) over `Spec`, supporting determinism/uniqueness lemmas using `execQ_ok_mono`, and `Classical.choice`-backed term wrappers (`Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, `Fbm.reduceLFn`) with no Mathlib dependency.
- **Fold expression notation**: Support concrete `sum(xs)` / `product(xs)` (elaborating to `List.sum` / `List.prod` over `List Int`) and general `foldr(Q, xs, z)`, `foldl(Q, xs, z)`, `reduce(Q, xs)`, and `reduceL(Q, xs)` (elaborating to `Fbm.*Fn` applied to the matching slot's body `Prog` and ambient `defs`).
- **Emitter and macro support**:
  - Update `_split_bracketed` in `lean-proof/emitter.py` to track `(` / `)` depth so calls containing quotations and spaces (e.g., `foldr([A B -- C], ..A, Z)`) remain single stack elements.
  - Extend `translate_expr` to accept rest variables (`..R`, `..A`, `..E`) and `[A B -- C]` quotation arguments inside fold calls, resolving the quotation to the matching input slot's body `Prog` and ambient `defs`.
  - Support `[..A]` list-quotation input slots binding `A : Stack` (`List Int`) with their `hbody` contract, and support a second input rest (`..F ..E`) for `foldr!` / `foldl!`.
  - Ensure `Fbm.EffectMacro` distinguishes scalar fold outputs mentioning a rest (e.g., `List.sum R`) from `Stack`-valued list splices in `verbatimOut` and accepts the two-rest input shape.
- **Sequence library fold effects**: Unpark the 9 fold words (`reduce!`, `__reduce_r`, `reduce_r!`, `foldr!`, `__reduce_l`, `reduce_l!`, `foldl!`, `sum!`, `product!`) and strengthen `foldr`, `foldl`, `sum`, and `product` in `ff/lib/seq/seq.ffp` with value-level fold effects (expected `@by-axiom`, exact mode/reason settled by the checker run).
- **Out of scope**: Non-fold sequence words (`__map`, `head!`, `tail!`, `last!`, `reverse!`, `__filter`), `@by-shape` quotation-producing words (`map`, `filter`, `unit`, etc.), and proving the assumed fold contracts (Task 10).

## Capabilities

### New Capabilities

<!-- None: fold notation extends the existing lean-effect-prover specification. -->

### Modified Capabilities

- `lean-effect-prover`: Add relational fold specs and term wrappers in `Fbm.Prover`, fold call syntax (`sum`, `product`, `foldr`, `foldl`, `reduce`, `reduceL`), rest arguments in effect expressions, `[..A]` list-quotation input slots, and two-rest fold inputs in the emitter and `fbm_effect` macro.

## Impact

- `lean-proof/Fbm/Prover.lean` — relational fold specs, uniqueness/determinism lemmas, and noncomputable `Fbm.*Fn` wrappers.
- `lean-proof/Fbm/EffectMacro.lean` — scalar fold vs stack-splice discrimination in `verbatimOut`, two-rest input support, and stoplist/binder handling.
- `lean-proof/emitter.py` — `_split_bracketed` paren tracking, `translate_expr` rest/quotation arguments, `[..A]` slot parsing and `hbody`, two-rest input emission, and fold function mapping (no ff-lib word-list coupling).
- `ff/lib/seq/seq.ffp` — updated `@effect` lines for the 13 fold words (`sum!`, `sum`, `product!`, `product`, `reduce!`, `reduce_r!`, `__reduce_r`, `reduce_l!`, `__reduce_l`, `foldr!`, `foldl!`, `foldr`, `foldl`).
- Verification gates: `lake build Fbm`, prelude regeneration, emitter checks, prelude Lean check, prove suite, and pins.
