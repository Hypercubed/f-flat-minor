## Context

See [proposal.md](file:///home/jmh/workspace/projects/f-flat-minor/lean-proof/openspec/changes/fold-notation/proposal.md) for the problem and scope.

Current codebase constraints verified against `lean-proof/emitter.py`, `lean-proof/Fbm/Prover.lean`, `lean-proof/Fbm/EffectMacro.lean`, and `ff/lib/seq/seq.ffp`:

1. `Spec prog pre post` in `Fbm/Prover.lean` quantifies existentially over `fuel` and `defs1`, and `execQ_ok_mono` establishes fuel monotonicity. `Fbm/Arith.lean` imports only `Fbm.Interp`, never `Fbm.Prover` and never Mathlib.
2. In `emitter.py`:
   - `_split_bracketed` tracks `[` / `]` and `⌊` / `⌋` depth, but not `(` / `)`.
   - `_parse_expr` rejects `.` outside `<ident>.length` / `<ident>.toNat`, so `sum(..R)` fails with `unexpected '.'`, and has no syntax for `[...]` quotation arguments inside calls.
   - `_parse_quot_slot` treats `[..A]` (no `--`) as `("var", "..A")`, which `Effect.prepare` rejects as a bare quotation variable.
   - `_emit_general` only recognizes `self.in_elems[0]` as an input rest (`in_rest`); a second rest (`..E` in `..F ..E [A B -- C] Z`) falls through to `translate_expr` and fails.
3. In `Fbm/EffectMacro.lean`:
   - `FbmEff.elabGeneric` already binds `(defs : Defs)` in scope (`defsI := mkIdent \`defs`), so `defs` is available when output expressions elaborate.
   - `FbmEff.verbatimOut` (lines 714-737) treats any single-element output containing `hasBareRest inner restName` as a `Stack`-valued splice (`SpecHist2 ... rest`). A scalar fold output like `(List.sum R)` or `(Fbm.reduceFn ... R defs)` has `elems.size == 1` and mentions bare `R`, so `verbatimOut` would misclassify an `Int` expression as a `Stack` unless distinguished.
   - `FbmEff.parseSide` rejects a second named rest (`..F ..E`) with `duplicate rest` / `a named rest is only allowed at the far left`.
4. `emitter.py` must remain `ff/lib`-independent (no hardcoded lib word lists), and `@by-axiom` reason strings must not contain `@`-tokens or the word `"axiom"`.

## Goals / Non-Goals

**Goals:**
- Define fuel-free relational fold specs (`foldrSpec`, `foldlSpec`, `reduceSpec`, `reduceLSpec`) via `Spec` in `Fbm/Prover.lean` and extract total term wrappers (`foldrFn`, `foldlFn`, `reduceFn`, `reduceLFn`) via `Classical.choice` with supporting uniqueness lemmas.
- Support concrete `sum(xs)` / `product(xs)` first (validating rest arguments, `[..A]` list-quotation inputs, and scalar-vs-splice elaboration in `EffectMacro.lean`), then general `foldr` / `foldl` / `reduce` / `reduceL` on the same machinery.
- Support two-rest inputs (`..F ..E`) cleanly for `foldr!` and `foldl!`.
- Probe fold direction and argument order on a live F♭m runtime before trusting the `ff/lib/seq/seq.ffp` annotations.

**Non-Goals:**
- Proving the assumed fold contracts (`@by-axiom` stays until Task 10).
- Map/filter/reverse/head/tail/last notation or `@by-shape` quotation-producing words (`map`, `filter`, `unit`, etc.).
- Adding Mathlib as a dependency.

## Decisions

1. **Relational `Spec`-based folds in `Fbm/Prover.lean` + `Classical.choice` wrappers**
   - *Choice*: Define `reduceSpec`, `reduceLSpec`, `foldlSpec`, and `foldrSpec` in `Fbm/Prover.lean` using `Spec qb` (top-first `Stack`), matching the runtime-probed `seq.ffp` semantics:
     - `reduceSpec`: `[x] → c = x`; `(x :: y :: rest)` steps `[x, y] ↦ [xy]` then `reduceSpec ... (xy :: rest) c` (top-two-first right-associative fold).
     - `reduceLSpec`: `[x] → c = x`; `(x :: y :: rest)` steps `reduceLSpec ... (y :: rest) acc` then `[x, acc] ↦ [c]`.
     - `foldlSpec`: `[] → c = z`; `(x :: xs)` steps `foldlSpec ... xs z acc` then `[x, acc] ↦ [c]`.
     - `foldrSpec`: `[] → c = z`; non-empty `xs → reduceSpec qb defs (xs ++ [z]) c` (because `foldr!` runs `pushtop reduce_r!`, placing `Z` at the bottom/left; probed `10 3 2 [10 * +] 1 foldr!` = `2401`).
     Wrap them into `noncomputable def` functions (`foldrFn`, `foldlFn`, `reduceFn`, `reduceLFn`) via `Classical.choice` (`Classical.choose` when `∃ c, ...`, else `0`).
   - *Rationale*: A quotation body `qb : List Tok` is an opaque program, not a Lean `Int → Int → Int` function, so folds over quotations cannot be plain `List.foldr`. Defining the step with `Spec` avoids threading explicit fuel through `@effect` statements and reuses `execQ_ok_mono` + interpreter determinism for uniqueness lemmas (`foldrSpec_unique`, etc.). Keeping this in `Fbm/Prover.lean` avoids pulling `Spec` or `Prover` into `Fbm/Arith.lean` and avoids Mathlib.
   - *Alternative rejected*: Parameterizing effects by raw `execQ fuel` — leaks fuel arithmetic into every caller statement. Also rejected defining `foldrSpec` with `z` on the right (`2032` for `[10 * +]` vs `2401` at runtime), which would produce a false axiom for `seq.ffp`'s `foldr!` and `foldr`.

2. **Concrete `sum` / `product` mapped to `List.sum` / `List.prod`**
   - *Choice*: Translate `sum(xs)` and `product(xs)` in `_emit_expr` directly to `(List.sum <xs>)` and `(List.prod <xs>)` over `List Int`.
   - *Rationale*: No quotation or `Classical.choice` is needed for concrete arithmetic folds; `List.sum` and `List.prod` are standard Lean `List Int` operations (`List` is already in `FbmEff.stoplist`).

3. **Distinguish scalar fold outputs from `Stack` splices in `EffectMacro.lean`**
   - *Choice*: Restrict `FbmEff.verbatimOut` so `hasBareRest` only triggers for known `Stack`-valued splice heads (e.g., `SpecHist2`, `SpecIter`, `intRange`, or `++`-joined outputs), NOT for scalar `Int`-valued functions like `List.sum`, `List.prod`, `Fbm.foldrFn`, `Fbm.foldlFn`, `Fbm.reduceFn`, `Fbm.reduceLFn`. Add those fold function names to `FbmEff.stoplist` as needed (`List` and `Fbm` are already in `stoplist`, and `sum` / `prod` / `foldrFn` etc. only appear qualified).
   - *Rationale*: `sum!: ..R == sum(..R)` has a single-element output `(List.sum R)` mentioning bare `R`. Without narrowing `verbatimOut`, `EffectMacro` would treat `(List.sum R)` as `Stack` instead of `Int`, failing elaboration on `s' = ...`.

4. **Paren-depth tracking in `_split_bracketed` and quotation-argument resolution in `emitter.py`**
   - *Choice*: Track `(` / `)` depth inside `_split_bracketed` alongside `[` / `]` and `⌊` / `⌋` (guarding against unmatched `)`), extend `_parse_expr` to accept `..ident` rest arguments and `[...]` quotation arguments (parsed via `_parse_quot_slot` / slot matching), and resolve `[A B -- C]` inside `foldr`/`foldl`/`reduce`/`reduceL` to `(slot.body, defs)` where `slot` is the matching input quotation slot in `self.slots`.
   - *Rationale*: Keeps `foldr([A B -- C], ..A, Z)` as a single output stack token and reuses the input slot's existing `body : List Tok` and `hbody` contract (note: check whether `[A B -- C]` shorthand expansion in `parse_effect` expands `[A B -- C]` inside `foldr([A B -- C], ...)` uniformly — wait: `_expand_quot_shorthand` only checks top-level elements of `ins`/`outs`, so quotation lookup inside `foldr(...)` must match the expanded `[..R A B -- ..R C]` or compare `(in_vals, out_val)` after shorthand expansion!).

5. **`[..A]` list-quotation slots and `..F ..E` multi-rest inputs**
   - *Choice*:
     - Extend `_parse_quot_slot` with a `"list"` (or `"ptr_list"`) kind for `[..A]` (a single named rest inside `[...]`), distinct from bare `[B]`. In `Effect.prepare` / `_generic_body_hyp`, bind `(A : Stack)` (in `with`, so `EffectMacro` excludes `A` from `Int` binders) plus `(QA : Int)` / `(A_body : List Tok)` / `hlookupQA` / `hbodyA : ∀ R0 qq0, Spec A_body (... st = R0 ...) (... s' = A ++ R0 ...)`.
     - For two-rest inputs (`..F ..E` in `foldr!` / `foldl!`), either extend `FbmEff.parseSide` + `elabGeneric` to accept a trailing rest `..E` on `inSide` (binding `E : Stack` and building `inStack` over `E ++ F`), or emit `with (E : Stack)` and a `verbatimIn`-style input stack. Extending `parseSide` / `elabGeneric` cleanly for `(frameRest, elemRest)` keeps the `fbm_effect` source syntax readable (`.. F .. E QB Z == .. F ...`).
   - *Rationale*: Both `sum` / `product` / `foldr` / `foldl` (via `[..A]`) and `foldr!` / `foldl!` (via `..F ..E`) require `Stack`-typed binders that `EffectMacro` currently forbids or types as `Int`.

6. **Stack direction and `seq.ffp` rollout order**
   - *Choice*: Implement and validate `sum` / `product` (`sum!`, `sum`, `product!`, `product`) first, then `foldr` / `foldl` / `reduce` / `reduceL`. Probe fold direction, left-fold argument order, and `product!`'s `[*] 1 reduce!` definition on a working F♭m interpreter (note: `bun/bin/ff-run.ts` fails `eval` on imported prelude quotations with `Call: undefined user op`, so use Deno/Node/Go or inline test via `./shell/` or `mise exec -- deno ...`) before finalizing the `seq.ffp` annotations.

## Risks / Trade-offs

- **Shorthand expansion mismatch between input slot and fold call argument**: `parse_effect` runs `_expand_quot_shorthand` on top-level elements of `ins`, turning `[A B -- C]` into `[..R A B -- ..R C]`, while inside `foldr([A B -- C], ..A, Z)` the `[A B -- C]` substring is nested inside a call. → Mitigation: Compare normalized `(in_vals, out_val)` (or expand shorthand inside fold-call quotation AST nodes using the same `rest_name`) when matching a fold call's quotation argument against `self.slots`.
- **Fold direction / `product!` definition discrepancy**: `product!` in `ff/lib/seq/seq.ffp` is currently defined as `[*] 1 reduce!`, which pushes `1` above `[*]` before calling `reduce!`, and `foldl` argument order (`[x, acc]` vs `[acc, x]`) was derived statically from `__reduce_l`. → Mitigation: Add an explicit interpreter-probe task before finalizing the `ff/lib/seq/seq.ffp` effect lines; if `product!` has a bug or unexpected behavior, record it cleanly as `@by-axiom` or surface it before changing `seq.ffp` code.
- **Two-rest input binder ordering in `EffectMacro`**: `EffectMacro` constructs `inStack` via `mkStackList`; if `..F ..E` is supported in `EffectMacro`, `E` is pushed on top of `F` (`E ++ F`, with `Z` and `QB` above `E`). → Mitigation: Keep two-rest support isolated to `parseSide` / `mkStackList` tail construction (`E ++ F`) and verify on `foldr!` / `foldl!` declarations before running the full prelude.
- **`lake env lean` staleness after `Fbm/Prover.lean` / `Fbm/EffectMacro.lean` edits**: `lake env lean` reads compiled `.olean` files. → Mitigation: Always run `lake build Fbm` in `lean-proof/` after any `Fbm/*.lean` edit before testing emitter/prelude output.

## Open Questions

- Which exact runtime works cleanly to probe `seq.ffp` quotation folds (`[10, 3, 2]` with `[-]` via `reduce!`, `reduce_r!`, `reduce_l!`, `foldr!`, `foldl!`, `foldr`, `foldl`, and `product!`) given the `bun/bin/ff-run.ts` `Call: undefined user op` issue.
- Exact checker mode and reason strings for `foldr` / `foldl` / `sum` / `product` (expected `@by-axiom` naming the unproven internal recursive callee, settled by running the checker).
