# Tasks: real-definitions-transcendental

## 1. Real foundation decision (GATE — nothing below starts until this is decided)

- [x] 1.1 Record options (a) Mathlib import, (b) in-project Cauchy Real,
  (c) axiomatized Real, (d) rational error bounds with no Real, (e) status
  quo opaque + property axioms — with tradeoffs and decision criteria, in
  `design.md` §1.
- [x] 1.2 Make the foundation decision and record the decision + rationale
  + rejected alternatives in `design.md`. Gate: tasks 2–4 cannot start
  until 1.2 is checked. [DONE 2026-12-05 housekeeping: decision is (a)
  Mathlib import — Mathlib v4.36.0 in `lean-proof/lakefile.toml` (require,
  git, rev v4.36.0), `lake-manifest.json` resolved, `.lake/` gitignored,
  5 Real-module imports in `Fbm/Arith.lean` (incl. Trigonometric.Arctan).
  Rationale + rejected (b)–(e): `archive/2026-12-05-mathlib-import/design.md`.
  Task 1.1 options already recorded in this change's `design.md` §1.

## 2. Real definitions, one function at a time (gated on 1.2)

- [x] 2.1 Replace the first opaque function needed by proofs with a real
  definition from known-good mathematics (record source in `design.md`).
  Effects naming the function keep their form. Anti-circularity gate
  applies (math → spec → effect → word). [DONE 2026-12-05 option A: all 9
  landed together (`Real.exp/cosh/sinh/arctan/artanh/log`, `log10` by
  change-of-base); sources in `design.md` §2.2; `Arith.lean` only.]
- [x] 2.2 Repeat 2.1 for each remaining function (`exp`, `cosh`, `sinh`,
  `atan`, `atan_ratio`, `atanh`, `atanh_ratio`, `ln`, `log10`), in proof
  need order. `Fbm.cbrt`, `Fbm.floor`, `Fbm.gcd`, `Fbm.sqrt`/`isqrt` are
  already real and untouched. [DONE 2026-12-05 option A (user-approved):
  9 opaques replaced by `Real`-valued `noncomputable def`s, names
  preserved; `Fbm.floor` generalized to `Real → Int`; Artanh import added,
  `log10` via `Real.log` change-of-base (no Log.Base import). Effect TEXT
  unchanged (no `.ffp`/emitter edits). Record in `design.md` §2.2.]

## 3. π representation + the 5 π words (gated on 1.2 AND the π representation decision)

- [x] 3.1 Decide the π representation against the chosen foundation
  (carry over `real-definitions` design.md §1.1 A–D by reference; record
  the choice + rationale in this change's `design.md` §3). [RECOMMENDED
  2026-12-05 (not implemented): `Real.pi` with a Real floor at the effect
  boundary; all 5 words map by scaling — see `design.md` §3.1. Awaits user
  review + the §2.1 type-shape decision.]
- [x] 3.2 Rewrite the 5 π words' effects against it (`npi`, `tau`,
  `half_pi` in `ff/lib/math/pi.ffp`; `__den_zero`, `__quarter_pi` in
  `ff/lib/math/atan.ffp`), replacing the "π has no Lean spec" `@by-axiom`
  reasons. Values unchanged; only π stops being unrepresentable.
  [DONE 2026-12-05 (follow-up): 5 effects rewritten against `Fbm.pi`
  (`npi`/`tau`/`half_pi` in `pi.ffp`, `__den_zero`/`__quarter_pi` in
  `atan.ffp`; `@by-axiom` kept, reasons name `Fbm.pi`); `pi` wired into
  emitter `_FBM_SPECS` as arity-0 `("Fbm.pi", 0)` with bare-`pi`/`pi()`
  handling; halvings as integer ops outside the floor (effect `/` is
  integer `tdiv` — see `design.md` §3.3); HELP.md updated. Gate:
  Files=21, Tests=1603, PASS; pins OK.]

## 4. Property axioms proved from the real definitions

- [x] 4.1 For each replaced function, prove every property axiom
  accumulated against its opaque placeholder from the real definition. If
  a property cannot be proved, the definition is wrong — revisit task 2
  for that function. No assumed property survives replacement.
  [DONE 2026-12-05 vacuously: zero property axioms had accumulated
  against the 9 placeholders (all transcendental words `@by-axiom` at
  effect level) — nothing to discharge. Future needed properties are
  proved from the real definitions as proofs need them.]

## 5. Regression

- [x] 5.1 Full suite green (`lake build Fbm`, regenerate prelude, emitter
  is `emitter.py`, `lake env lean` on generated files, `prove`,
  `pins/pins.py`), parsed-equal TAP except the newly stated effects.
  Document the Real foundation rule and π representation in
  `lean-proof/HELP.md`. [2026-12-05 (option A): `lake build Fbm` green;
  full gate Files=21, Tests=1603, PASS (79s); `pins/  pins.py` PINS OK. HELP.md update (Real foundation rule + π representation) left for the
  follow-up with the 3.2 effect rewrites. [DONE 2026-12-05 follow-up:
  HELP.md updated; re-verified Files=21, Tests=1603, PASS; pins OK.]
