# Design: proof-macros

## Context

Generated Lean for one ff file is ordered: fixed header (imports of `Fbm.Prover` / `Fbm.Arith` / `Fbm.EffectMacro`), then `@lean` blocks pasted verbatim, then `Prog` definitions, then one `fbm_effect` theorem per effect. A proof body needs names from the last section — effect binders introduced by the `fbm_effect` macro (`N`, `X`, `rest`, `qq`, `defs`, hypothesis names), literal names, the word's own `Prog` name, and callee effect theorems (`_x5f__horner_effect`, …). None of those exist where `@lean` material sits, and Lean macro hygiene keeps definition-site identifiers from resolving to use-site binders (probe-verified 2026-12-13, recorded in the archived named-proof-blocks change; global theorem names resolve even unstripped — it is local binders that hygiene blocks).

Two bridges were considered. Passing every external name as a macro argument works in principle (arguments are use-site syntax), but implementation paused 2026-12-17 on the numbers: 15 `@proof` blocks now exist, and the exp-family bodies reference 41–55 generated names each, so parameter lists would run 45–58 mostly mangled names and break whenever a helper word's literal set changes. The other bridge is to reproduce paste semantics inside Lean: strip the definition-site scopes from the body's identifiers and let them resolve fresh where the proof is used. That was probed 2026-12-17 and is the design below.

## Decisions

### D1. `fbm_unscoped`: one documented hygiene bypass

`Fbm/Prover.lean` gains a tactic elaborator, `fbm_unscoped ( tac:tacticSeq )`, that rewrites the sequence bottom-up replacing each identifier's name with its scope-stripped form and clearing its preresolved-name list, then evaluates the result. Probe-verified form (7 lines):

```lean
open Lean Elab Tactic in
elab "fbm_unscoped" "(" tac:tacticSeq ")" : tactic => do
  let stripped := tac.raw.rewriteBottomUp fun s =>
    match s with
    | .ident info rawVal val _ => .ident info rawVal val.eraseMacroScopes []
    | _ => s
  evalTactic (⟨stripped⟩ : TSyntax `Lean.Parser.Tactic.tacticSeq)
```

Notes that matter: `Lean.Syntax.eraseMacroScopes` does not exist in Lean 4.36 core; `Lean.Name.eraseMacroScopes` does, and `Syntax.rewriteBottomUp` lifts it. Clearing the preresolved list (`[]`) is what forces fresh resolution in the use-site context. Stripping touches only identifier nodes; atoms, string literals, and syntax kinds are untouched, so tactic dispatch (`ring`, `rw`, `simp`, `fbm_peel`, `fbm_verify`) is unaffected. The bypass is scoped to exactly the sequence handed to `fbm_unscoped` and is documented in place as deliberate: proof bodies are written against a context that only exists at the use site, which is what paste provided and what this restores.

Probe evidence (2026-12-17): minimal mechanism compiles and proves where the identical unstripped body fails with `Unknown identifier X✝`; internal names (`have`, `intro`/`by_cases` naming, `obtain ⟨rfl, h2⟩`, `set`, a body-introduced `have h` shadowing a context `h`) all behave as pasted text; all seven exp-family bodies (up to 8,375 chars, flooded with `self_*`/`hlookup*`/callee-literal names, named-argument `refine`, nested `(by …)`, `⟨?_, rfl, …⟩` patterns) moved verbatim into bare macros and the generated exp file recompiled in 48.5s against a 48.4s baseline.

### D2. Syntax

- Definition, inside an `@lean` block: `` macro "NAME" : tactic => `(tactic| fbm_unscoped ( …body… )) ``. No parameters. The body is the proof text exactly as it would read in a `@proof` block today, referring to effect binders, literals, own `Prog`, and callee theorems by plain name.
- Reference, in an effect: bare `@by-proof NAME`, unchanged from today. The generator emits the bare macro invocation as the theorem's proof.
- No argument-mapping form. Ident parameters with `$X` antiquotation were probed and compose with stripping (including renaming at the use site), so explicit mapping remains available as a future addition if renames ever hurt; nothing in the mechanism requires deciding now, and one simple form beats two.

### D3. Resolution semantics authors must know

- Resolution context is the use site, identical to paste: body text resolves with the generated file's opens (`open scoped Fbm`), not with opens at the definition site. A body using an unqualified name that only resolves via an `open` where the macro is defined fails at a use site without that `open`. Authors qualify names (`Fbm.log2`, as real bodies already do) rather than relying on definition-site opens. This matters most once sidecars arrive, where a sidecar-local `open` will not carry into generated files.
- Internal names match each other and shadow context names exactly as pasted text does, because definition and uses are stripped consistently.
- Error position: an unknown name reports cleanly (`Unknown identifier no_such_name_xyz`, no `✝` noise) but the position points at the macro invocation in the theorem, not at the line inside the macro definition. Comparable to paste (which points into the generated theorem), worse than ideal for sidecar editing. Documented in HELP.md/EFFECT-GUIDE.md; not a blocker.
- Failure mode is always loud and safe: a wrong name makes the proof fail to check. It cannot produce a wrong theorem, because Lean verifies the final claim against the effect statement regardless of how the proof was assembled.

### D4. How the generator recognizes proof macros

The emitter scans `@lean` block text for the D2 definition shape (`macro "NAME" : tactic =>` with an `fbm_unscoped` wrap) to learn proof-macro names per file segment. The scan exists for reference recognition and diagnostics (duplicate/unused); it does not typecheck anything, and a macro body is checked at each use, exactly as spliced text is today. A `macro` definition not matching the shape is ordinary `@lean` content, pasted as today.

Ownership follows `@lean` rules: a proof macro is file-local to the file whose `@lean` block defines it (segment ownership under import flattening, same as proof blocks today). Cross-file proof macros are out of scope here; the sidecar change revisits sharing through ordinary Lean imports.

### D5. What stays literal

A `@by-proof` clause whose bare `NAME` matches no defined proof macro remains literal tactic text, byte-identical emission to today. This preserves `@by-proof fbm_verify`, `@by-proof fbm_verify [dep]`, inline tactic sequences, and parenthesised bodies. Shadowing rule, mirroring proof blocks: a defined proof macro captures bare references to its name in its file.

### D6. Migration and removal

All 15 existing `@proof` blocks convert in this change (listed in proposal.md). Conversion is purely mechanical wrapping: the body text moves unchanged into the macro's `fbm_unscoped ( … )`, with one whitespace exception — a body whose multi-line layout relied on the emitter's one-line collapse (`nexp_proof`: a `(by fbm_peel;` line with its continuation at outer indent, which does not parse inside a macro quotation) is collapsed to the exact one-line text the emitter used to splice. Proof-macro bodies are ordinary Lean tactic sequences; newline layout must parse as Lean, with no collapse step to rescue it. No `$param` rewriting, no parameter lists, no effect-text changes. After migration, `@proof` extraction and splicing are removed from the emitter; a surviving `/* @proof … */` block is an emitter error pointing at this change's macro form, so the old mechanism cannot quietly regrow.

Migration order within the change: `fbm_unscoped` in Prover.lean plus emitter support first (proof macros and proof blocks coexisting), then file-by-file conversion with per-file checks, then `@proof` removal. Each step keeps the gate green; the coexistence window exists only inside this change's branch, not as a supported end state.

### D7. Diagnostics parity

Duplicate proof-macro definition in one file: emitter error naming the macro and both definition lines. Defined-but-unused proof macro: reported as a problem, as unused proof blocks are today. Forbidden tokens: the existing `@lean` check covers macro bodies; no new check needed.

## Risks

- **Deliberate hygiene bypass.** `fbm_unscoped` intentionally defeats a Lean safety mechanism. Contained: one elaborator, one documented purpose, applied only to proof-macro bodies whose whole point is use-site resolution. The alternative (parameter lists) was measured and rejected on brittleness, not taste.
- **Body checked only at use.** Same as spliced text today; no regression, no improvement. The sidecar change improves editing (real file, LSP for declarations) but macro bodies remain use-checked, and errors point at the invocation (D3).
- **Emitter parsing of macro definitions.** The scan must not misread ordinary `@lean` content (e.g. the word `macro` in a comment or string). Mitigation: recognize only the D2 shape at line start (allowing leading whitespace), and cover with scratch-file tests including a non-proof-macro `macro` definition that must pass through untouched.
- **Name collisions with tactic names.** A proof macro named like an existing tactic would capture bare references in its file (D5 shadowing). Same hazard as proof blocks today; diagnostics and naming convention (`*_proof`) cover it.
