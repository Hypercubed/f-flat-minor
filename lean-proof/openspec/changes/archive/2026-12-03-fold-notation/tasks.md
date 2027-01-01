## 1. Runtime Probe and Branch Setup

- [x] 1.1 Branch from `opaque-spec-functions` (HEAD `42326b5` or current tip) for the `fold-notation` implementation.
- [x] 1.2 Probe `reduce!`, `reduce_r!`, `reduce_l!`, `foldr!`, `foldl!`, `foldr`, `foldl`, and `product!` on a working F♭m runtime (e.g. Deno/Node/Go) using `[10, 3, 2]` with `[-]` (and `product!` with `[2, 3, 4]`) to confirm right- vs left-fold direction, `foldl` argument order (`[x, acc]` vs `[acc, x]`), and `product!` behavior before finalizing `seq.ffp` contracts.

## 2. Concrete Sum and Product Support (Emitter and EffectMacro)

- [x] 2.1 Update `_split_bracketed` in `lean-proof/emitter.py` to track `(` / `)` depth alongside `[` / `]` and `⌊` / `⌋` (with unmatched-paren error checking), keeping calls with nested quotations and spaces (e.g. `foldr([A B -- C], ..A, Z)`) as single stack tokens.
- [x] 2.2 Extend `_parse_expr` / `_emit_expr` in `lean-proof/emitter.py` to accept a rest (`..R`, `..A`, `..E`) as a function argument and translate `sum(xs)` / `product(xs)` to `(List.sum xs)` / `(List.prod xs)`.
- [x] 2.3 Add `[..A]` list-quotation slot parsing and emission in `lean-proof/emitter.py` (distinct from bare `[B]` quotation variables), binding `(A : Stack)` in `with` plus quotation code/body binders, `hlookup`, and `hbody` (`Spec` pushing `A` onto the frame).
- [x] 2.4 Update `FbmEff.verbatimOut` (and `FbmEff.stoplist` if needed) in `lean-proof/Fbm/EffectMacro.lean` so single-element scalar fold outputs mentioning a bare rest (such as `List.sum R` or `Fbm.foldrFn ...`) are not misclassified as `Stack`-valued splices, then run `lake build Fbm` and verify `sum!`, `sum`, `product!`, and `product`.

## 3. Relational Fold Machinery in Fbm/Prover.lean

- [x] 3.1 Define `Fbm.foldrSpec`, `Fbm.foldlSpec`, `Fbm.reduceSpec`, and `Fbm.reduceLSpec` in `lean-proof/Fbm/Prover.lean` relationally over `Spec` (fuel-free, parameterized by `qb : List Tok` and `defs : Defs`, without Mathlib or `Arith.lean` imports of `Prover`).
- [x] 3.2 Prove interpreter determinism / uniqueness lemmas over `execQ_ok_mono` for the relational fold specs and define the `Classical.choice`-backed noncomputable wrappers `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, and `Fbm.reduceLFn`.
- [x] 3.3 Run `lake build Fbm` from `lean-proof/` and verify clean compilation with zero new warnings or `sorry`.

## 4. General Fold Notation and Multi-Rest Inputs

- [x] 4.1 Extend `_parse_expr` / `_emit_expr` and `Effect` expression translation in `lean-proof/emitter.py` to accept `[...]` quotation arguments inside `foldr(Q, xs, z)`, `foldl(Q, xs, z)`, `reduce(Q, xs)`, and `reduceL(Q, xs)`, resolving `Q` (including shorthand `[A B -- C]`) to the matching input slot's body `Prog` and ambient `defs`, and emitting `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, and `Fbm.reduceLFn` (reporting a clean problem if no input slot matches `Q`).
- [x] 4.2 Support two-rest inputs (`..F ..E`) in `lean-proof/emitter.py` and `lean-proof/Fbm/EffectMacro.lean` so `foldr!` and `foldl!` bind both `F : Stack` and `E : Stack` cleanly without duplicate-rest errors, then run `lake build Fbm`.
- [x] 4.3 Add unit checks (or emitter/Lean fixtures) covering `sum(..R)`, `[..A]`, `foldr([A B -- C], ..A, Z)`, `reduce`, `reduceL`, `..F ..E`, and unmatched-quotation errors (`lean-proof/test_fold_notation.py`, 8/8 green; includes `emitter.emit` unit-test entry point).

## 5. Sequence Library Fold Annotations and Full Verification

- [x] 5.1 Unpark the 9 working `-effect` fold words (`reduce!`, `__reduce_r`, `reduce_r!`, `foldr!`, `__reduce_l`, `reduce_l!`, `foldl!`, `sum!`, `product!`) and strengthen `foldr`, `foldl`, `sum`, and `product` in `ff/lib/seq/seq.ffp` with value-level fold `@effect` annotations (non-fold `-effect` words and `@by-shape` words untouched). `product!`'s definition was fixed from `[*] 1 reduce!` (runtime crash: seed `1` sits where `reduce!` expects the quotation) to `[*] 1 foldr!` (probed: `2 3 4 product!` → `24`, empty → `1`), unparked with `..E == product(..E)`, and pinned by golden test `ff/seq_bang.ffp` + `ff/seq_bang.out`.
- [x] 5.2 Run the checker across `ff/lib/seq/seq.ffp` to confirm each fold word's mode (`@by-axiom` where recursive internal callees are unproven) and write dependency-naming reason strings free of `@`-tokens and the word `"axiom"`.
- [ ] 5.3 Run `lake build Fbm` from `lean-proof/`, regenerate the prelude, run the emitter, verify 0 prelude Lean errors, run the prove suite (all existing 263/263 plus updated fold declarations passing), and run the pin checks. (Status: `lake build Fbm` clean with zero warnings/sorry; all 12 fold declarations pass in `seq.ffp` and the prelude; pins green. NOT fully green: 6 pre-existing non-fold failures remain — `__seq=`, `first`, `last`, `length`, `emptyq?`, `seq=` — from the `[..F -- ..F H ..T]` multi-value slot limitation, untouched by this change. Supporting fix: allow `exact` + `@by-axiom` in `FbmEff.elabGeneric` for stack-observing `reduce!`, covered by a new `unit_axiom_exact_test`.)
