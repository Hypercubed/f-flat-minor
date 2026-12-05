# Handoff to JAIC: tdiv-countdown branch for the `fbm_effect` macro

**To:** JAIC (macro author)
**From:** Tessa (driving the alongside-checker plan)
**Date:** 2026-11-30
**Branch to pull:** `alongside-checker` on `Hypercubed/f-flat-minor`
(pull latest — this document is committed on that branch at
`lean-proof/openspec/changes/fbm-effects-contracts/jaic-handoff-tdiv-countdown.md`).
The kody.exchange thread expired, so the user is the relay for
any questions back.

## The ask

Add a tdiv-countdown branch to the `@by-induction` handler in
`lean-proof/Fbm/EffectMacro.lean`, mirroring the existing
`N >> 1` (shift-countdown) branch. One word needs it: `ilog`.
Everything else is done; Task 3 (delete the old routing layer)
is on hold until this lands.

## State of the system

- Branch `alongside-checker` (from `origin/lean` 6427d5e).
  Tasks 1.1–1.3 (emitter + patch port + prototype gate) and
  Task 2 (migration: waves 1+2 green via the new checker,
  161/162 + `ilog` parked) and Task 4 (pins + docs + validate)
  are done and pushed. Evidence: `evidence.md` §20–§23.
- `check.py` has a `--generator` flag (default still
  `generate.py`). The new path is `check.py --generator
  emitter.py`. Old path re-verified 162/162.
- `test:lean` stays green at 162/162 via the old generator.
  The new checker covers everything except `ilog`.

## The failing case: `ilog`

`ff/lib/math/log.ffp:182`:

```
ilog: dup 10 >= [ 10 / ilog ++ ] [ drop 0 ] branch ;
  /* @effect ilog: N == M requires 0 <= N ensures M = ilog10(N)
     @by-induction N / 10 */
```

Each recursive call divides N by 10 until N < 10. The emitter
parks it by shape rule (`emitter.py:1274`: `by_induction` is
not None and `"/"` in it → problem "tdiv countdown induction
stays on the Python path (ilog parked)").

The macro rejects it at `EffectMacro.lean:1281-1282`:

```
else if isTdiv then
  throwError m!"fbm_effect: tdiv countdown induction stays on the Python path (vii; ilog parked)"
```

`isTdiv` detection already exists (line 1185: `"/ 10"`,
`"/10"`, or the word `tdiv`). The branch is scoped to
divisor 10 — that is the only tdiv-countdown word in the lib.
Generalizing to `N / k` is out of scope.

## The template: the `isShr` branch

`EffectMacro.lean:1254-1280` handles `@by-induction N >> 1`
(`ilb`, `log.ffp:181`, which proves via the macro). It builds a
`Nat.strongRecOn` skeleton where the recursive call is on
`shr N 1`, proving the decrease with file-local `@lean`
helpers spliced as scope-free `mkIdent`s (the comment there
explains why: quasiquote literals carry macro scopes and miss
file-local env entries):

- `shr_toNat` (`log.ffp:47`): `(shr a 1).toNat = a.toNat / 2`
- `shr_nonneg` (`log.ffp:102`): `0 ≤ shr a 1`
- `shr_toNat_lt` (`log.ffp:116`): `(shr a 1).toNat < a.toNat`
  (for `0 ≤ a`, `2 ≤ a`)

The split is `if h : 1 < $tI then <rec arm> else <base arm>`,
with the IH applied as `$ihT (($shrI $tI 1).toNat) h_lt
($shrI $tI 1) $qqI h_nn2 rfl`.

## What to build

A new `else if isTdiv` branch in place of the `throwError`,
mirroring `isShr` with these substitutions:

- Recursive argument: `tdiv $tI 10` (spliced as scope-free
  `mkIdent `tdiv`, like `shr`; the `@lean` helpers already
  use bare `tdiv`, so it resolves in the generated file).
- Split condition: `if h : 10 ≤ $tI then <rec arm> else
  <base arm>` (ilog recurses when N ≥ 10; the base case is
  N < 10 → 0).
- Decrease: `have h_lt : (tdiv $tI 10).toNat < m := (by have
  h1 : (tdiv $tI 10).toNat = ($tI).toNat / 10 :=
  $tdiv10ToNat $tI hnn0; omega)` — or use
  `tdiv10_toNat_lt` directly.
- Nonneg: `have h_nn2 : 0 ≤ tdiv $tI 10 := $tdiv10Nonneg
  $tI hnn0`.
- IH application: `$ihT ((tdiv $tI 10).toNat) h_lt (tdiv
  $tI 10) $qqI h_nn2 rfl`.
- Guards, same as `isShr`: error unless `requires 0 <= N`
  is present, a single Int var, no fun slots.

The helpers already exist as file-local `@lean` theorems in
`ff/lib/math/log.ffp`, mirroring the shr trio exactly:

- `tdiv10_toNat` (:91): `(tdiv a 10).toNat = a.toNat / 10`
  (for `0 ≤ a`)
- `tdiv10_nonneg` (:110): `0 ≤ tdiv a 10` (for `0 ≤ a`)
- `tdiv10_toNat_lt` (:125): `(tdiv a 10).toNat < a.toNat`
  (for `0 ≤ a`, `10 ≤ a`)

The pattern comes from the word's own `@by-induction` clause,
not from macro inference — no new assumptions about lib state.
The old generator's reference implementation for this exact
induction is `_emit_induction_skeleton`
(`generate.py:6327-6662`); it is the Python proof generation
this plan forbids rebuilding — do not port it, use it only to
check what the Lean proof must do.

## Acceptance criteria

Run from `lean-proof/` (Lean via `~/.elan/bin`, `lake build`
first for fresh oleans):

```sh
../shell/ff-preprocess.sh --pp node ../ff/lib/prelude.ffp > build/prelude.flat.ff
prove --exec "python3 check.py --generator emitter.py" ./build/prelude.flat.ff ../ff/__tests__/primitives.test.ffp
```

- `ilog` proves via the new path: prelude 128/128,
  primitives 34/34 — 162/162 total, TAP names parsed-equal
  with the old path (the old `ok 122` ilog line, no problem
  line).
- Old path still green: `prove` (default generator) 162/162.
- Pins still pass: `python3 pins/pins.py` → `PINS OK`.
- No other word changes status.

When this lands, Tessa removes the emitter's park rule
(`emitter.py:1274-1277`), re-verifies, and proceeds with
Task 3 (deletion + switching `check.py`'s default to the
emitter).

## What not to do

- Do not change any `ff`/`ffp` file. The lib is untouched by
  this whole plan; the fix is macro-side only.
- Do not touch `emitter.py`, `check.py`, `pins/`, or the
  chompfile — Tessa owns those.
- Do not rebuild the Python induction skeleton in any form.
- Do not generalize to `N / k` — divisor 10 only, matching
  the existing `isTdiv` detection and helpers.

## Pointers

- Macro induction dispatch: `EffectMacro.lean:1183-1287`
  (`isTdiv` detection :1185, `isShr` branch :1254-1280,
  `isTdiv` throw :1281-1282).
- Migration results: `evidence.md` §20 (TAP files in
  `migration/`); hold decision: §23.
- Emitter park rule to remove afterwards: `emitter.py:1274-1277`.
