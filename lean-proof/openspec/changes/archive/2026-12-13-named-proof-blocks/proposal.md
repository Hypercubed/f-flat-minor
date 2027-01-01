# Proposal

## Why

`@by-proof` bodies are spliced inline into `@effect` annotations. For short proofs that is fine, but for long ones the effect becomes unreadable and hard to maintain: in `ff/lib/math/cbrt.ffp`, `__loop`'s effect is a single 2333-character source line (the strong-induction proof), and `__cbrtn` / `icbrt` carry multi-line tactic bodies inside their effect comments. The pure-math helpers already live in the `@lean` block and are referenced by name (`newton_step_lt`, `cbrt_le_div3`, `cube_mono`, …); what cannot move today is the tactic glue tying those helpers to the specific program and stack shape.

The desired form is:

```
/* @effect __loop: X N == X M T requires … ensures … @by-proof loop_proof */
```

with the tactic body defined in a separate named block, written and formatted as its own unit. The two obvious Lean-native routes do not work, both verified 2026-12-13:

- **A named theorem in `@lean`.** The generated file is ordered `@lean` block first, then the `Prog` definitions, then the effect theorems (for `cbrt.ffp`: `@lean` pasted at generated line 6, `def _x5f__loopProg` at line 319, `fbm_effect _x5f__loop_effect` at line 583). A theorem in `@lean` therefore cannot mention the program (`_x5f__loopProg`), its literals (`lit0`), or callee effect theorems (`_x5f__closer_effect`) — all of which the long proofs reference. Even with an emitter reordering, the theorem would have to state the full `Spec` type (program, pre/post conditions, stack/queue/defs shape), which is itself long and fragile against generated names: the length moves, it does not go away.
- **A named tactic macro in `@lean`** (`macro "icbrt_proof" : tactic => …`, invoked as `@by-proof icbrt_proof`). Probed by refactoring `icbrt`'s proof into a macro in a scratch copy of `cbrt.ffp`: it fails on Lean macro hygiene. Identifiers in the macro quotation carry definition-site scopes, so at expansion in the effect theorem they do not resolve to the use-site binder or the later-defined callee theorem — `Unknown identifier X✝`, `Unknown identifier _x5f__cbrtn_effect✝`, `icbrt` `not ok` (the other three words still proved). Passing every use-site/later name as a macro argument would work but defeats the purpose (`__loop` alone references `X`, `N`, `rest`, `qq`, `defs`, `_x5f__loopProg`, `lit0`, `_x5f__closer_effect`).

What does work is the mechanism already in use: the emitter splices tactic text into the effect theorem, after the `Prog` defs exist and after the macro has introduced the binders. This change lets that tactic text live in a named block instead of inline.

## What Changes

- The emitter gains **named proof blocks**: a comment annotation of the form `/* @proof NAME …tactic sequence… */` defines a named tactic sequence, file-local like `@lean` helpers, position-independent within the file.
- `@by-proof NAME`, where `NAME` matches a defined proof block in the same file, splices that block's tactic sequence into the effect theorem **exactly as if it were written inline** — same single-line collapse, same parenthesization rules, same binder context, same forbidden-token checks (`sorry` / `admit` / `axiom` rejected up front). Proof semantics are unchanged; this is a source-organization feature.
- Existing forms are untouched: `@by-proof fbm_verify`, inline tactic sequences, and parenthesised bodies behave exactly as today. A `@by-proof` clause whose stripped content is not a single identifier naming a defined block is treated as literal tactic text, as now.
- First adopter: `ff/lib/math/cbrt.ffp` — the `__loop` / `__cbrtn` / `icbrt` proof bodies move to named blocks and their effects become one line each, with parsed-equal TAP (the same four theorems proved). Sequencing (decided 2026-12-13): the emitter change lands on `lean` as its own PR; `cbrt.ffp` adoption follows after PR #67 (the `icbrt` proof on `lean-cbrt`) merges — single-purpose PRs, no stacking onto a PR under review.

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: named proof blocks defined separately and referenced by name from `@by-proof`, spliced by the emitter with inline-identical semantics; inline `@by-proof` forms unchanged.

## Impact

- `lean-proof/emitter.py` (proof-block extraction alongside `@effect` / `@lean` extraction; name resolution and splicing in the `@by-proof` clause handling; duplicate-definition diagnostic; forbidden-token checks applied to block bodies).
- `ff/lib/math/cbrt.ffp` (first adoption; no statement changes, no word-body changes).
- `lean-proof/HELP.md` (the named-block pattern, its constraints, and when to use it vs inline `@by-proof` vs `@lean` helper lemmas).
- No `Fbm/EffectMacro.lean` change expected: the spliced result is the same `tacticSeq` the macro already accepts. If implementation finds otherwise, that is a finding to report, not a silent scope expansion.
- Out of scope (not in this change): cross-file proof blocks (generated Lean has no cross-file theorem reuse; blocks are file-local like `@lean` helpers); proof blocks referencing other proof blocks (composition — shared sub-proofs remain `@lean` helper lemmas); any change to `@by-induction` / `@by-axiom` / `@assume` / `@by-shape`; relaxing the single-line-collapse or parenthesization constraints on tactic bodies.
