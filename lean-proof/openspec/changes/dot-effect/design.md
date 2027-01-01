# Design

## Context

PLAN.md §7 item 8 (user proposal, Nov 18, 2026, NOT decided yet — DEFERRED): effects as `.effect A B & == A&B` (a `.` directive line at column 0) instead of `/* @effect */` comments. Why: more idiomatic (a first-class command, like a Lean declaration, not a comment hack). The `/-- -/` doc-comment form was considered and rejected (looked bad).

Verified Nov 18, 2026: the F♭m preprocessor silently drops unknown `.` directives, so `.effect` lines work TODAY with zero F♭m changes for the parser. The blocker is the other direction: `.effect` lines do NOT survive the preprocessor (dropped, `return ""`), while `/* @effect */` comments DO survive byte-identical. The generator reads the PREPROCESSED text, so it would never see the `.effect` lines. Using `.effect` requires changing the F♭m preprocessor to preserve them — a language change, not a generator change.

The current preprocessor (`typescript/core/src/preprocess.ts`, `preprocessLinesUnmarked`) confirms the mechanism: a line whose first character is `.` is a directive; known commands (`.exit`, `.load`, `.import`, `.m`, `.ff`, `.ffp`) are handled in the switch, and any other `.` command falls through to `return ""`. Non-directive lines — including `/* @effect */` comments — pass through unchanged.

## Goals / Non-Goals

**Goals:** `.effect` lines preserved by the preprocessor; the generator parses them via the same `parse_effect`; both syntaxes coexist during a transition; the migration decision recorded.
**Non-Goals:** any change to the `@effect` comment syntax itself; the `@given` scope decision; migrating existing effects (that is a separate decision and a separate change, if it happens at all).

## Decisions

- **Preprocessor preserves `.effect` lines.** A `case ".effect":` in the directive switch returns the line unchanged (the same pass-through the comment syntax already enjoys). This is a language change — it changes what the preprocessor emits — so it is the part of this change that needs the most care, and it lands first.
- **Generator feeds `.effect` bodies to the same `parse_effect`.** The generator change is small: extract the body after `.effect ` and feed it to the same `parse_effect` the comment syntax uses. No second parser, no divergent semantics.
- **Both syntaxes coexist during a transition.** A file may mix `/* @effect */` comments and `.effect` lines; both are parsed the same way. No flag day.
- **Migration decision recorded, not assumed.** Whether — and when — to move existing effects from comments to `.effect` lines is a decision this change records, not a foregone conclusion. The comment syntax stays valid unless and until that decision says otherwise.
- **Column-0 constraint.** `.effect` must be at column 0 (an indented line is not a directive — the preprocessor only treats a line starting with `.` as a directive). This is a property of the preprocessor's directive handling, not a new rule this change invents.

## Risks / Trade-offs

- **Risk**: preserving `.effect` lines changes preprocessor output for every file that (unknowingly) contains a `.effect` line today — today those lines are silently dropped, so preserving them changes what the compiler sees. → **Mitigation**: `.effect` is not a word or directive anyone uses today (it has no meaning in F♭m); the change is additive (a new preserved line form), and the regression gate covers the library files. If a file is found to contain a stray `.effect` line, that is a bug in the file, not in the change.
- **Risk**: two syntaxes for the same thing diverge over time (one gains a feature the other lacks). → **Mitigation**: both feed the same `parse_effect`, so they cannot diverge in semantics; the migration decision (recorded in this change) is what resolves the duplication, one way or the other.
- **Risk**: the DEFERRED status means this proposal goes stale (the preprocessor or the generator moves on and the design no longer fits). → **Mitigation**: the proposal names the exact hook (`case ".effect":` in the directive switch; the body after `.effect ` into `parse_effect`) so a future reader can re-verify it in minutes; if the hook has moved, the proposal is updated, not implemented blind.
