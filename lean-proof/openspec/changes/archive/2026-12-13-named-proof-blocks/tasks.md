# Tasks

## 1. Emitter: named proof blocks

- [x] 1.1 Extract `/* @proof NAME … */` blocks in the emitter's comment pass (alongside `@effect` / `@lean` extraction in `lean-proof/emitter.py`), storing bodies by name per file; apply the forbidden-token check (`_check_lean_safe`) to each body at extraction. Duplicate name in one file is an emitter error naming the block and both definition lines.
- [x] 1.2 Resolve `@by-proof NAME`: when the clause's stripped content is a single identifier matching a defined block in the same file, splice the block body through the existing path (single-line collapse, `@by-proof ({tac})` emission) so the generated Lean is identical in form to inline. Non-matching content remains literal tactic text, exactly as today (`@by-proof fbm_verify`, inline sequences, parenthesised bodies unaffected).
- [x] 1.3 Report unused proof blocks as problems (dead proof text does not accumulate silently). Verify with a scratch file: a defined-and-referenced block proves; a duplicate definition errors; an unused block is reported; a `@by-proof` typo with no matching block fails in Lean as an unknown tactic, not as a silent pass.

## 2. First adoption: cbrt.ffp

- [x] 2.1 Move the `__loop` / `__cbrtn` / `icbrt` proof bodies in `ff/lib/math/cbrt.ffp` into named proof blocks; each effect becomes one line ending `@by-proof NAME`. No word-body or effect-statement changes. (Sequencing decided 2026-12-13: after PR #67 merges to `lean` and the emitter change has landed; adoption is its own change, not stacked on `lean-cbrt`.)
- [x] 2.2 Verify adoption is organization-only: generated Lean for `cbrt.ffp` diffed before/after shows the same theorems with the same proof text; single-file check proves all four words with no `# ASSUMED`; parsed-equal TAP.

## 3. Documentation

- [x] 3.1 Document in `lean-proof/HELP.md`: the `@proof NAME` block and `@by-proof NAME` reference, file-local scope and position independence, the shadowing rule (a block name captures same-named tactic references in its file), that block bodies follow inline `@by-proof` rules verbatim (collapse, `(by …)` parenthesization, tactic-`if`), and when to use a named block vs inline `@by-proof` vs `@lean` helper lemmas. Note why Lean tactic macros and `@lean` theorems are not the mechanism (hygiene and emission ordering), so the design is not re-litigated from scratch.

## 4. Regression

- [x] 4.1 Full gate green (21 files, same test count as the base branch — no theorems added or removed), pins OK, `lake build Fbm` green. No `Fbm/EffectMacro.lean` change; if implementation finds one is needed, stop and report it as a finding against the design rather than expanding scope silently.
