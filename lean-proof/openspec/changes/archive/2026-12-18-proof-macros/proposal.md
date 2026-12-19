# Proposal: proof-macros

## Why

Named proof blocks (`/* @proof NAME … */`, archived change `2026-12-13-named-proof-blocks`) moved long tactic bodies out of `@effect` lines, but the bodies are still Lean text living in comment blocks inside `.ff` / `.ffp` files, pasted by the emitter into effect theorems. The longer-term direction (decided 2026-12-17) is that ff files contain words and `@effect`s only, with all Lean-shaped material in `.lean` files beside them. `@lean` blocks were meant as a break-glass fallback and have become required for every hard word; `@proof` blocks are the same problem in a second format.

The 2026-12-13 probe showed a tactic macro defined in `@lean` and invoked bare (`@by-proof icbrt_proof`) fails on Lean macro hygiene: identifiers in the macro body carry definition-site scopes and do not resolve to use-site binders (`X`, `rest`, `qq`, `defs`) or later-defined callee effect theorems. The first design for this change passed every external name as a macro argument, with the generator filling the list (`@by-proof nexp_proof(N, X, ...)`). Implementation paused on 2026-12-17 when that design met the current tree: PRs #73/#74 grew the inventory to 15 `@proof` blocks, and the exp-family bodies each reference 41–55 generated names (`self_*`/`hself_*`/`hlookup*` hypotheses, callee literal names, mangled theorem names), so the parameter lists would be 45–58 names no human should type, and brittle — adding a literal to a helper word would break five macro definitions until their lists were updated by hand.

The replacement mechanism was probed the same evening and is clean: a small tactic, `fbm_unscoped`, defined once in `Fbm/Prover.lean`, takes a tactic sequence, strips macro scopes from its identifiers, and evaluates it in the use-site context — paste semantics inside Lean. All seven exp-family proof bodies were moved verbatim into macros wrapped in `fbm_unscoped`, invoked bare from their theorems, and the whole generated exp file compiled (48.5s vs 48.4s baseline, no measurable overhead). Internal names, shadowing, tactic names, string literals, named-argument `refine`, and nested `(by …)` blocks all behaved exactly as pasted text does today. The one wart: an unknown name inside a proof macro reports cleanly but points at the macro invocation in the theorem, not at the line inside the definition — comparable to today's paste, documented rather than blocking.

This change is step 1 of two. Step 2 (separate change `lean-sidecar-files`) loads sidecar `.lean` files by naming convention. Converting proof bodies to macros first, while they still live in `@lean` blocks, proves the mechanism with today's layout and gate; after it, `@lean` blocks contain only genuine Lean declarations, so moving them to sidecars is mechanical. Removing `@lean` blocks entirely is not in scope for either change.

## What Changes

- **`fbm_unscoped` tactic in `Fbm/Prover.lean`.** One documented hygiene bypass, scoped to exactly the tactic sequence handed to it: strip macro scopes from identifiers (`Lean.Name.eraseMacroScopes` lifted over syntax; `Lean.Syntax.eraseMacroScopes` does not exist in Lean 4.36 core), clear the preresolved-name list to force fresh resolution in the use-site context, and evaluate. This is the price of paste semantics inside Lean, paid in one auditable place instead of in every proof's parameter list.

- **Proof macros replace `@proof` blocks.** A long proof is defined as a Lean tactic macro in an `@lean` block, body verbatim inside `fbm_unscoped`, no parameters:

  ```lean
  macro "nexp_proof" : tactic =>
    `(tactic| fbm_unscoped (
      fbm_peel
      -- … proof body exactly as it reads in today's @proof block,
      -- referring to N, X, rest, callee effect theorems by plain name
      ))
  ```

- **Reference form unchanged.** Effects keep bare `@by-proof nexp_proof` exactly as today; the generator emits the bare macro invocation as the effect theorem's proof. No argument lists, no `...` filling, no callee-alias rule, no own-`Prog` convention, no generator knowledge of generated-context names. Explicit variable mapping (`@by-proof NAME(N, Y, ...)`) was probed and works if ever wanted for renames, but nothing requires it; it is dropped from this change to keep one simple form. Renaming an effect variable therefore breaks the proof body that mentions it, exactly as with today's pasted blocks — no regression.

- **Generator knows the macros.** The emitter scans `@lean` blocks for `macro "NAME" : tactic` definitions whose body is an `fbm_unscoped` wrap, to recognize proof-macro references and for diagnostics. A bare `@by-proof NAME` matching a defined proof macro is emitted as the macro invocation; a bare `@by-proof NAME` matching none remains literal tactic text, exactly as today (`@by-proof fbm_verify`, inline tactic sequences, and parenthesised bodies are unchanged).

- **Validation with loud failures.** Duplicate proof-macro definitions and defined-but-unused proof macros are reported, mirroring today's proof-block diagnostics. Forbidden-token checks (`sorry` / `admit` / `axiom`) continue to apply via the existing `@lean` check.

- **Migration of all existing proof blocks.** The 15 current `@proof` blocks (`core.ff`: `range_proof`, `count_proof`; `precision.ffp`: `ntrunc_proof`; `prn.ffp`: `needs_zero_proof`; `sqrt.ffp`: `nsqrt_proof`; `cbrt.ffp`: `cbrt_loop_proof`, `cbrt_cbrtn_proof`, `cbrt_icbrt_proof`; `exp.ffp`: `iexp_proof`, `nexp_proof`, `cosh_pair_proof`, `ncosh_proof`, `nsinh_proof`, `icosh_proof`, `isinh_proof`) become proof macros in their files' `@lean` blocks. Migration is purely mechanical wrapping — body text unchanged, which the probe proved on the hardest cases. One whitespace exception, found during implementation: `nexp_proof`'s multi-line layout relied on the emitter's one-line collapse (a `(by fbm_peel;` line whose continuation sat at outer indent does not parse as a macro body), so that body is collapsed to the exact one-line text the emitter used to splice. No word-body or effect-statement changes.

- **`@proof` blocks removed.** After migration the emitter no longer extracts or splices `@proof` blocks; encountering one is an emitter error pointing at the macro form. One mechanism, not two.

## Capabilities

### Modified Capabilities

- `lean-effect-prover`: proof bodies defined as tactic macros in `@lean` blocks wrapping the verbatim body in `fbm_unscoped`, invoked bare from `@by-proof`, replacing emitter-spliced named proof blocks; inline `@by-proof` forms unchanged.

## Impact

- `lean-proof/Fbm/Prover.lean` (the `fbm_unscoped` elaborator, ~7 lines, documented as the single deliberate hygiene bypass).
- `lean-proof/emitter.py` (proof-macro scan of `@lean` blocks; bare `@by-proof NAME` recognition; removal of `@proof` extraction/splicing). The argument-parsing/filling/validation machinery of the earlier design does not exist.
- `ff/lib/core/core.ff`, `ff/lib/math/{precision,prn,sqrt,cbrt,exp}.ffp` (proof-block migration by mechanical wrapping; effects unchanged).
- `lean-proof/HELP.md` and `lean-proof/EFFECT-GUIDE.md` (proof-macro pattern, `fbm_unscoped` and why it exists, use-site resolution — qualify names, a definition-site `open` does not carry — error-position wart, when to use a proof macro vs inline `@by-proof` vs `@lean` helper lemmas; supersedes the named-proof-block guidance, keeping the hygiene explanation so the design is not re-litigated).
- No `Fbm/EffectMacro.lean` change expected: the emitted proof is an ordinary tactic invocation in the same position the spliced text occupied. If implementation finds otherwise, that is a finding to report, not a silent scope expansion.
- Sequencing: implement on green `lean` at or after `14cb39c` (PRs #72/#73/#74 merged; `lake build Fbm` green, 4162 jobs). This change lands before `lean-sidecar-files`, which depends on proof macros existing.
- Out of scope (not in this change): sidecar `.lean` files (separate change); removing or restricting `@lean` blocks; explicit argument mapping for renames; any change to `@by-induction` / `@by-axiom` / `@assume` / `@by-shape`; cross-file proof macros (macros are file-local like `@lean` helpers today; sidecars revisit this); relaxing forbidden-token checks.
