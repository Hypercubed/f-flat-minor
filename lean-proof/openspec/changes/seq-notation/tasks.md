# Tasks

## 1. Notation + helpers (acceptance: map! / filter!)

- [ ] 1.1 Probe the runtime behavior of the nine parked words on edge inputs (empty list for `head!`/`tail!`, mismatched lengths for `__seq=`/`seq=`) and record what each actually computes; this fixes the `requires` domains and the empty/mismatch semantics.
- [ ] 1.2 Add the `map`/`filter` spellings to the effect expression language with translator mappings in `emitter.py` (same one-line pattern as `foldr`/`reduce`); add `mapFn`/`filterFn` to `Fbm/Prover.lean` with `_eq_of_spec` theorems, mirroring `reduceFn`/`foldrFn`. Verify the mappings emit and the helpers elaborate (`lake build Fbm`).
- [ ] 1.3 Rewrite `map!` and `filter!` as real `@effect` annotations in the new notation. Verify they emit and elaborate (proof via existing `@by-axiom`/`@by-proof` machinery as each word warrants).

## 2. Notation-only words (head! / tail! / reverse!)

- [ ] 2.1 Add the `reverse`/`head`/`tail` spellings to the effect expression language with translator mappings in `emitter.py` (to existing list operations; no new helper). Decide the empty-list semantics from the 1.1 probes (`requires` on non-emptiness, or an explicit empty case).
- [ ] 2.2 Rewrite `head!`, `tail!`, and `reverse!` as real `@effect` annotations in the new notation. Verify they emit and elaborate.

## 3. List equality (__seq= / seq=)

- [ ] 3.1 Add the list-equality spelling for `__seq=`/`seq=` to the effect expression language with a translator mapping in `emitter.py`. State the length condition explicitly in the effect (`requires` on equal lengths) rather than leaving it as a comment.
- [ ] 3.2 Rewrite `__seq=` and `seq=` as real `@effect` annotations in the new notation. Verify they emit and elaborate.

## 4. Recursive helpers (__map / __filter)

- [ ] 4.1 Rewrite `__map` and `__filter` as real `@effect` annotations in the new notation. Verify they emit and elaborate.

## 5. Docs + regression

- [ ] 5.1 Document the seq notation in HELP.md (spellings, the one-bare-rest limit and how the notation routes around it, the `mapFn`/`filterFn` rule).
- [ ] 5.2 Full suite green (math + primitives + prelude), parsed-equal TAP except the nine newly-annotated theorems. The `@by-shape` wrappers (`map`, `first`, `tail`, `reverse`, `filter`) and proving the nine words are explicitly out of scope (follow-ups).
