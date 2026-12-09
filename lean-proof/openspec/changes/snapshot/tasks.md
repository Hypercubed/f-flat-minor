# Tasks

## 1. Parse `@snapshot` in definition bodies

- [ ] 1.1 Parse `@snapshot` comments in a definition body and split the body into segments at each snapshot, in order. A snapshot outside a definition body is a clean problem (top-level snapshots belong to the `given-top-level` change).
- [ ] 1.2 Snapshot picture is the existing stack notation, unchanged: bottom-to-top, `...` for rest, `|` for queue state. No `==`, no word name.

## 2. Emit one lemma per snapshot + chaining

- [ ] 2.1 Emit one lemma per snapshot, named by position (`<word>_snapshot_1`, `<word>_snapshot_2`, …), each about the prefix up to that point.
- [ ] 2.2 Chain the snapshot lemmas with `execQ_append` to prove the final `@effect` (rewrite with the snapshot lemmas in order). The final theorem's statement is unchanged.
- [ ] 2.3 Weak form: primed variables (`guess'`) are fresh names (existentials) in the snapshot lemma — the snapshot says the stack is `[x, guess']` for *some* `guess'`.

## 3. Acceptance + docs

- [ ] 3.1 Test file with a two-snapshot word (e.g. `rot` with a snapshot after `bury`): the regenerated `Snapshot.lean` compiles clean.
- [ ] 3.2 A deliberately wrong snapshot fails naming that snapshot's lemma (not the final effect).
- [ ] 3.3 Document `@snapshot` in HELP.md (syntax, weak-form rule, lemma naming by position, failure attribution).

## 4. Regression

- [ ] 4.1 Full suite green (per-file gate + pins), parsed-equal TAP except the new snapshot lemmas. Words without `@snapshot` are unaffected.
