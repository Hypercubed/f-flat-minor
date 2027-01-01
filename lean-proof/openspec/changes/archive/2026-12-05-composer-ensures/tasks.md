# Tasks

> **Disposition (2026-12-05): SUPERSEDED, change closed and archived
> as `archive/2026-12-05-composer-ensures/`.** No box below was worked
> as specified, for cause: 1.1's probe showed the composer half
> already works end-to-end with zero code changes (see design.md
> "Probe result"); the "where refusal" 1.2 says to replace no longer
> exists (`generate.py` deleted Nov 29 2026). The `__tail_loop`
> acceptance in 1.2/2.1 needs a by-2 induction skeleton that does not
> exist — induction-machinery work, moved to the `tail-loop-induction`
> change. Boxes left unchecked deliberately (specified behavior was
> not implemented here; the composer behavior was already live).

## 1. Witness threading (acceptance: __tail_loop)

- [ ] 1.1 Probe-first ~~hand-write for `__tail_loop`'s shape~~ → SUPERSEDED by the design.md probe result: a two-eval compose word with `ensures` proves end-to-end with zero code changes, so the composer half needs no implementation. (`__tail_loop`-shape hand-proof moves to `tail-loop-induction`.)
- [ ] 1.2 Generalize … + annotate `__tail_loop` → SUPERSEDED: there is no `where` refusal left to replace on the two-eval path (targets `generate.py`/`_prepare_runq_compose`/`_emit_spec_compose`, all deleted Nov 29 2026), and the `__tail_loop` annotation needs a nonexistent by-2 induction skeleton. Split: composer half already live (no work); induction half moves to `tail-loop-induction`.
- [ ] 1.3 Document compose-path `ensures` in HELP.md → SUPERSEDED (nothing new to document: the working rule is the standing one — equational `where` substitutes into the output stack, quotation bodies ride as `with` hyps, bare `fbm_verify` closes; already covered by the migration-era HELP.md). If `tail-loop-induction` lands new machinery, it documents its own rule.

## 2. Regression

- [ ] 2.1 Full suite green … except the new `__tail_loop` theorem → SUPERSEDED: no implementation landed here, so no regression to run. Suite-green acceptance moves to `tail-loop-induction` 4.1.
