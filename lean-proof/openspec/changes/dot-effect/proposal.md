# Proposal

> **Status: DEFERRED — not dead, not for immediate implementation.** This is a proposal for future work, blocked on the preprocessor question being settled (see below). Do not implement until the blocker is resolved and the migration decision is made.

## Why

Effects are currently `/* @effect */` comments. The `.effect` form (`.effect A B & == A&B`, a `.` directive line at column 0) would make them a first-class command — like a Lean declaration, not a comment hack. The `/-- -/` doc-comment form was considered and rejected (it looked bad). The `.effect` form is more idiomatic, and the parser hook is natural: the preprocessor's directive switch is where a typechecker would read it.

Verified Nov 18, 2026 (PLAN.md §7 item 8): the F♭m preprocessor silently drops unknown `.` directives (an unmatched `case` falls through to `return ""`), so `.effect` lines work TODAY with zero F♭m changes for the parser — a live test showed `.effect` lines becoming empty lines while `foo: 1 2 + ;` passed through, exit 0.

**The blocker (user catch, Nov 18, 2026):** `.effect` lines do NOT survive the preprocessor — they are dropped (`return ""`), while `/* @effect */` comments DO survive (verified live: the comment came through byte-identical, the `.effect` line became empty). The generator reads the PREPROCESSED text, so it would never see the `.effect` lines. Using `.effect` therefore requires changing the F♭m preprocessor to preserve them (a `case ".effect":` that returns the line) — a language change, not a generator change. That is what this proposal is for.

## What Changes

- Preprocessor change: preserve `.effect` lines (a `case ".effect":` in the directive switch that returns the line), in `typescript/core/src/preprocess.ts`.
- Generator change: extract the body after `.effect ` and feed it to the same `parse_effect` in `emitter.py`. Both syntaxes coexist during a transition.
- Migration decision: whether/when to move from `/* @effect */` comments to `.effect` lines (recorded as part of this change, not assumed).
- Constraint: `.effect` must be at column 0 (an indented line is not a directive).
- Out of scope: any change to the `@effect` comment syntax itself, and the `@given` scope decision (`given-top-level` change).

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: `.effect` directive lines as an alternative effect syntax, coexisting with `/* @effect */` comments during a transition.

## Impact

- `typescript/core/src/preprocess.ts` (preserve `.effect` lines — a `case ".effect":` returning the line; a language change, not a generator change).
- `lean-proof/emitter.py` (extract the body after `.effect ` and feed it to the same `parse_effect`; both syntaxes coexist during the transition).
- `lean-proof/HELP.md` (`.effect` syntax, column-0 rule, transition / coexistence note).
- Migration decision (whether/when to move) recorded as part of this change.
- Follow-ups (not in this change): the migration itself, if the decision is to move.
