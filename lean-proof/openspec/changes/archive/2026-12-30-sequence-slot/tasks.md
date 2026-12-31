# Tasks: sequence-slot

## 1. Output-slot elaboration and defs growth

- [x] 1.1 Elaborate an output sequence slot `[..EXPR]` to an existential quotation code plus lookup/body contract in the postcondition (`∃ Q body`, output is `Q`, `lookup d' Q = some body`, body pushes exactly `EXPR` in order over any framed rest). Apply the same existential output-code elaboration to output code slots (`[..F -- ..T]`), with the slot stack contract as the body contract. Pin: a `[..EXPR]` output statement elaborates and emits a theorem where `'[..B]'` previously could not appear in the outputs.
- [ ] 1.2 Add the grow flag: a flagged effect's postcondition replaces `d = defs` with `d' extends defs` (append-extension, `∃ suffix, d' = defs ++ suffix`), with lookup-preservation lemmas (`lookup defs Q = some body → lookup d' Q = some body`). Default unflagged postcondition unchanged. Pin: grow-flagged post accepts appended defs, rejects a final defs that drops or alters an existing lookup, and an unflagged effect still requires `d = defs`.
- [x] 1.3 Add `mapFn`/`filterFn` to `Fbm/Prover.lean` beside `reduceFn`, same signature shape (quotation body `List Tok`, `Defs`, input `List Int` → output `List Int`), with `mapSpec`/`filterSpec` inductive specs and `_eq_of_spec` theorems. Add `map([A -- B], ..A)` / `filter([A -- B], ..A)` translator mappings following the fold-notation pattern. Verify `lake build Fbm` and that both spellings emit and elaborate.

## 2. Construction words (unit / pair / stack / compose / in)

- [x] 2.1 Restate `unit: A == [A]`, `pair: A B == [A B]`, and `stack: ..R == [..R]` with the grow flag, replacing their `@by-shape` clauses. Discharge each where the proof closes through cons/repeated cons under the existential output elaboration; otherwise `@by-axiom` naming the exact remaining blocker.
- [ ] 2.2 Restate `compose: [..F -- ..S] [..S -- ..T] == [..F -- ..T]` and `in: [..F -- ..F ..O] == [..X -- ..X ..O]` with the grow flag, replacing their `@by-shape` clauses. Discharge each where nested cons pins the existential body contract; otherwise `@by-axiom` naming the exact remaining blocker. These two gate the wrapper discharges and the proven-modulo taint downstream, so their disposition is reported explicitly either way.

## 3. Sequence wrappers (map / filter / reverse / tail / first / last)

- [x] 3.1 Restate `reverse: [..E] == [..reverse(..E)]` and `tail: [H ..T] == [..T]` with the grow flag, replacing their `@by-shape` clauses. Discharge `reverse` through proven `reverse!` + `compose`/`in` where it closes; `tail` through `tail!`, proving the private helper only if the public discharge is shown to need its contract. Otherwise `@by-axiom` naming the exact blocker.
- [ ] 3.2 Restate `first: [H ..T] == H` and `last: [..H T] == T`, replacing their `@by-shape` clauses; non-emptiness carried by the input pattern, or stated explicitly if elaboration shows the pattern does not constrain the empty case. Discharge `last` through proven `last!` + `compose`/`in`/`eval` where it closes; `first` through `head!` on the same downstream-evidence rule as 3.1. Otherwise `@by-axiom` naming the exact blocker (e.g. missing value-projection automation), not generic prover-gap.
- [x] 3.3 Restate `map: [..A] [A -- B] == [..map([A -- B], ..A)]` and `filter: [..A] [A -- B] == [..filter([A -- B], ..A)]` with the grow flag, replacing their `@by-shape` clauses; `filter`'s output is the selected subsequence, correcting the wrong-shaped `[..B]`. Discharge through `map!`/`__map` and `filter!`/`__filter`, proving private helpers only where the public discharge is shown to need them; otherwise `@by-axiom` naming the parked callee and why it gives no contract.

## 4. Guide, ledger, regression

- [x] 4.1 Document in EFFECT-GUIDE: the output sequence slot and its existential lookup/body elaboration, `mapFn`/`filterFn` elementwise models, and the grow flag (`d' extends defs`, lookup preservation, when to set it, propagation up construction call chains). Remove or update the seq justifications' "no seq notation changes allowed" / "cannot appear in the outputs" language wherever it remains.
- [x] 4.2 Regen the admissions ledger. Report counts before/after with the `@by-shape` → discharge/`@by-axiom` migration on the eleven words distinguished from new admissions; proven-modulo entries re-derived from proof-term axiom closure, showing whether `compose`/`in` taint cleared downstream.
- [ ] 4.3 `lake build Fbm` green, then full gate green, pins OK, no verdict regressions beyond the labeled restatements. Confirm no `@by-shape` remains on the eleven restated words and every remaining admission among them names its exact blocker. Nested-times (`^^`/`^^^`), `foldr`/`foldl`/`reduce_l!` discharge, and `__seq=`/`seq=` remain follow-ups, untouched by this change.

## Outcome (implementation PR)

Elaboration, models, grow flag, guide, pin, and ledger landed; `unit`/`pair`/`stack`/`map`/`filter`/`reverse`/`tail`/`first` restated exact `@by-axiom` (none discharged: default proof does not close through compose/in, and `unit`/`stack`/`pair` and the stack-routing wrappers now state the defs[0] empty-quotation premise (`requires lookup defs 0 = some []`) in their contracts). `compose`/`in`/`last` remain `@by-shape`: their exact statements elaborate, but exact admission regressed downstream `length`/`emptyq?`/`sum`/`product` because the prover cannot compose through the existential grow post while downstream effects claim `d = defs`. That composition support is the named follow-up blocker; tasks 1.2 (lookup-preservation lemmas), 2.2, 3.2 (last), and discharge remain open.

Archived with tasks 1.2, 2.2, 3.2 (last), and 4.3 open as the named construction-discharge follow-up, per archive precedent for changes landing with recorded open items; spec delta synced into `openspec/specs/lean-effect-prover/spec.md`.
