# Design

## Context

`times` is recursive through `loop` (`times: loop drop`, core.ff), and its effect is `A [X -- F X] N == iterates(F,N,A) when 0 <= N`. The helper `_loop` carries an explicit `@by-induction N - 1` clause, so the single-`times` induction skeleton already works. The two-eval composer (general composer, v34) handles two evals on variable quotations via nested `execQ_append` (`Fbm/Prover.lean`), and `composer-ensures` (active, separate change) is adding `ensures` threading to that path. What neither covers is nesting: a word whose body applies `times` to a quotation that itself contains a `times`. In that shape the inner `times` runs once per outer iteration, so the inner effect (`iterates(F,N,A)`) must be applied as a lemma inside the outer induction step, and the fuel bound must account for the inner iterations consuming fuel within each outer step.

## Goals / Non-Goals

**Goals:** a composer path for the nested-`times` shape; inner `times` effect applied as a lemma inside the outer induction; fuel accounting that covers the nested loop; at least one proving example; parsed-equal TAP throughout.
**Non-Goals:** `ensures` threading (composer-ensures); general n-eval composition beyond `times` nesting; statement-shape changes; new clause kinds.

## Decisions

- **Reuse the existing `iterates` statement shape**: the inner `times`'s effect is already `iterates(F,N,A)`; the composer applies that existing statement as a lemma inside the outer induction, rather than inventing a new nested-iteration statement. No new `Spec` shapes.
- **Reuse the `_loop` induction skeleton**: the outer `times` already has a working explicit-measure induction (`@by-induction N - 1` on `_loop`). This change supplies only the missing nested-application step — the inner lemma applied per outer iteration — not new induction machinery.
- **Fuel accounting is the explicit deliverable**: the outer fuel bound must cover the inner iterations. The exact bound (outer count × inner count, or a single fuel parameter threaded through) is decided during implementation, probe-first, and recorded in HELP.md.
- **Acceptance order**: one proving example first (a word applying a quotation twice-nested via `times`), then generalize the composer path if the example needed anything shape-specific.
- **Transplant pattern again**: hand-write the nested composition for the example's shape first (in `/tmp` probes), then generalize to the nested-`times` path. Same playbook as seq-split, countdown, and composer-ensures.

## Risks / Trade-offs

- **Risk**: the nested fuel bound is not expressible as a simple product — the inner iteration count may vary per outer step (if the inner count depends on the outer state). → **Mitigation**: probe-first on the example; if the bound needs a per-step sum rather than a product, the composer takes the fuel bound as a parameter of the nested shape instead of computing it, and the `requires` states the bound.
- **Risk**: the two-eval probe already recognizes the nested shape but the composer mis-applies it (treating the inner `times` as a plain eval rather than as a lemma). → **Mitigation**: probe-first distinguishes recognition from application; if the shape is recognized but mis-applied, the fix is in the application path only, not in detection.
