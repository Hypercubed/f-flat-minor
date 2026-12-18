# Tasks

## 1. `fbm_unscoped` and emitter proof-macro support

- [ ] 1.1 Add the `fbm_unscoped` elaborator to `lean-proof/Fbm/Prover.lean` per design D1, documented in place as the single deliberate hygiene bypass for proof-macro bodies. `lake build Fbm` green.
- [ ] 1.2 Scan `@lean` blocks in `lean-proof/emitter.py` for proof-macro definitions (design D2 shape at line start), recording names per file segment. Non-matching `macro` definitions pass through as ordinary `@lean` content. Duplicate proof-macro name in one file is an emitter error naming the macro and both definition lines.
- [ ] 1.3 Bare `@by-proof NAME` matching a defined proof macro emits the bare macro invocation as the theorem's proof; bare `NAME` matching none remains literal tactic text with byte-identical emission (`@by-proof fbm_verify`, inline sequences, parenthesised bodies unaffected).
- [ ] 1.4 Report defined-but-unused proof macros as problems, mirroring unused proof-block reporting.
- [ ] 1.5 Scratch-file tests: a proof macro referencing use-site binders and a callee effect theorem by plain name proves; internal names and shadowing behave as paste; an unknown name in a body fails loudly; a non-proof `macro` definition in `@lean` passes through untouched; `@by-proof fbm_verify` emission unchanged; duplicate and unused proof macros are reported.

## 2. Migration: convert all @proof blocks

- [ ] 2.1 Convert `core.ff` (`range_proof`, `count_proof`), `precision.ffp` (`ntrunc_proof`), and `prn.ffp` (`needs_zero_proof`) to proof macros in `@lean` blocks by mechanical wrapping, body text unchanged; per-file check proves with no `# ASSUMED` change.
- [ ] 2.2 Convert `sqrt.ffp` (`nsqrt_proof`) and `cbrt.ffp` (`cbrt_loop_proof`, `cbrt_cbrtn_proof`, `cbrt_icbrt_proof`); same verification.
- [ ] 2.3 Convert `exp.ffp` (`iexp_proof`, `nexp_proof`, `cosh_pair_proof`, `ncosh_proof`, `nsinh_proof`, `icosh_proof`, `isinh_proof`); same verification. (`nexp_proof`'s body is collapsed to one line: its layout relied on emitter collapse and does not parse multi-line inside a macro — see design D6.) No word-body, effect-statement, or effect-text changes anywhere in this section.

## 3. Removal of @proof blocks

- [ ] 3.1 Remove `@proof` extraction and splicing from the emitter; a `/* @proof … */` block is an emitter error pointing at the proof-macro form. Confirm no `@proof` blocks remain in `ff/lib` (`grep` clean).
- [ ] 3.2 Update `lean-proof/HELP.md` and `lean-proof/EFFECT-GUIDE.md`: proof-macro definition and reference forms, `fbm_unscoped` and why it exists, use-site resolution (qualify names; definition-site `open` does not carry), the error-position wart, diagnostics, when to use a proof macro vs inline `@by-proof` vs `@lean` helper lemmas. Replace named-proof-block guidance, keeping the hygiene explanation (bare macros fail, scope-stripping restores paste semantics) so the design is not re-litigated.

## 4. Regression

- [ ] 4.1 Full gate green (21 files, same test count as the base branch — no theorems added or removed), pins OK, `lake build Fbm` green. Base on green `lean` at or after `14cb39c`. No `Fbm/EffectMacro.lean` change; if implementation finds one is needed, stop and report it as a finding against the design rather than expanding scope silently.
