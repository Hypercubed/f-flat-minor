# Tasks

> **DEFERRED.** These tasks are for future work, once the preprocessor question is settled and the migration decision is made. Do not start them until then.

## 1. Preprocessor: preserve `.effect` lines

- [ ] 1.1 Add a `case ".effect":` to the directive switch in `typescript/core/src/preprocess.ts` that returns the line unchanged, so `.effect` lines survive preprocessing the way `/* @effect */` comments already do.
- [ ] 1.2 Verify the column-0 constraint: a `.effect` line at column 0 is preserved; an indented `.effect` line is not a directive (unchanged behavior).

## 2. Generator: parse `.effect` lines

- [ ] 2.1 In `emitter.py`, extract the body after `.effect ` and feed it to the same `parse_effect` the `/* @effect */` comment syntax uses. No second parser.
- [ ] 2.2 Both syntaxes coexist: a file may mix `/* @effect */` comments and `.effect` lines, and both are parsed the same way.

## 3. Migration decision + docs

- [ ] 3.1 Record the migration decision: whether — and when — to move existing effects from `/* @effect */` comments to `.effect` lines. The comment syntax stays valid unless and until that decision says otherwise.
- [ ] 3.2 Document `.effect` in HELP.md (syntax, column-0 rule, coexistence / transition note).

## 4. Regression

- [ ] 4.1 Full suite green (per-file gate + pins), parsed-equal TAP except the new `.effect` test cases. The preprocessor change does not alter output for files without `.effect` lines.
- [ ] 4.2 Test file with `.effect` lines proves (same theorems as the equivalent `/* @effect */` comments).
