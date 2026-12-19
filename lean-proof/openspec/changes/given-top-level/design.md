# Design

## Context

PLAN.md §3.6 (proposed, not built) specifies `@given`: inside a definition the `@effect` binds the variables, but outside a definition there is nothing doing that binding, so a snapshot/effect on top-level code needs a binder. Two cases: concrete (literals only, no binder needed, proved by `rfl` — this is also what the TAP tests already are, for the final stack; this lets you put one in the middle) and symbolic (a binder directive mirroring Lean's `variable` command, becoming the binder line exactly as `@effect` produces it).

## Goals / Non-Goals

**Goals:** concrete top-level snapshots (no binder, `rfl`); `@given` parsing + binder emission per the decided scope; a mid-file `@given` change correctly re-binds what follows.
**Non-Goals:** `@snapshot` inside definitions; any change to the `@effect` comment syntax; the `.effect` command syntax.

## Decisions

- **Scope of `@given`: whole-file from that point on, reset by a new `@given`.** This is the PLAN.md §7 item 1 proposal and matches Lean's `variable` rule. The alternative — applying only to the next snapshot/effect — is more explicit but forces a `@given` before every symbolic snapshot, which is noise in a file full of top-level checks. The whole-file rule is simpler and matches the Lean command it mirrors. This decision is recorded here and confirmed as task 1.1 before any implementation; if the reviewer prefers the alternative, the implementation tasks change accordingly.
- **Concrete first, symbolic second.** Concrete top-level snapshots need no binder and no scope decision, so they land first and prove the top-level machinery (parsing a snapshot outside a definition, emitting a binder-free theorem, `rfl` proof). `@given` follows on the same machinery.
- **`@given` is a binder line, not a theorem.** It emits exactly the binders it declares (`a b c : Int`, `rest : Stack`), in the same form `@effect` produces, and applies to the snapshots and effects that follow it under the scope rule. It produces no theorem of its own.
- **Mid-file re-binding.** A new `@given` replaces the active binders for what follows (the Lean `variable` rule). The test file exercises this: a `@given` changed mid-file, with the snapshots after it using the new variables.

## Risks / Trade-offs

- **Risk**: the whole-file scope silently binds variables a later snapshot did not intend (a stale `@given` from earlier in the file). → **Mitigation**: the scope rule is documented in HELP.md, and a `@given` is visible in the file at the point it takes effect; the alternative (next-snapshot-only) stays available if the whole-file rule proves confusing in practice.
- **Risk**: top-level code with no definition to attach to complicates the emitter's word-oriented emission (no `<word>_effect` name to hang the theorem on). → **Mitigation**: top-level snapshots get position-based names in the test file first (same naming rule as `@snapshot` lemmas); if the emitter needs a naming scheme for top-level theorems, that is named here as part of task 2.1, not invented during implementation.
