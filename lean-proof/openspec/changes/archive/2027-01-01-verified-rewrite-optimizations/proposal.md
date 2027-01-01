# Proposal: verified rewrite optimizations

## Why

The TS compiler optimizer (`typescript/core/src/optimizer.ts`) applies ~40 peephole rules. Those rules are trusted compiler behavior today. The same rewrites, proven once as Lean `Spec` lemmas over the `Fbm.Interp` semantics, become verification assets: automation can compose through an identity/algebraic sequence in one step instead of peeling it token by token, and each optimizer rule gains a machine-checked soundness statement under the model.

## What

- Inventory every TS optimizer rule; classify implement / already-covered / deferred with reason.
- Prove `Spec` rewrite lemmas for the sound-under-current-model rules: null sequences (swap swap, dup drop, qpush qpull, depth drop, not not, push drop), algebraic identities (0 add, 0 sub, 1 mul, 0 or, 0 shl, 0 shr, 1 pow, 1 div), swap-commutativity (add, mul, land, lor, eq), constant propagation (push dup).
- Wire lemmas into `fbm_verify` candidate composition (prover-internal, bypass sealed allowance like primitive head lemmas) and algebraic identities into the sealed default ruleset where they are pure equation lemmas.
- Pin file proving each rewrite word through automation; measure gate counts, sealing debt, and prove time before/after.

## Deferred (named, not silent)

- `0 eval` / `n eval` indirect-call and empty/single-word quotation rules: opcode/defs identity, parallel opcode-dispatch work; only if definitional under current model.
- clock/rand drop: IO/oracle words cannot appear in defined words yet (trace unmodeled); oracle consumption is observable in the model.
- Constant folding: arithmetic postconditions already compute; no program rewrite needed.
- `0 &b if` / nonzero-if: quotation-code dispatch, same opcode boundary.
- Strength reduction mul-by-power-of-2 to shift: sound, but postcondition algebra already closes; no verification gain.
- Inlining: callee composition through effect theorems is the sealed design; inlining would reintroduce unfolding debt.
