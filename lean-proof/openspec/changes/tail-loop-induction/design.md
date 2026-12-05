# Design: tail-loop-induction

## Context

`__tail_loop` (`ff/lib/math/atan-core.ffp:53-69`):

```fsharp
__tail_loop:
  over positive?
  [
    over
    2 -
    [atan_shared_newq_stack] dip
    swapd
    [__u2_newp] dipd
    dig
    __tail_loop
  ]
  [
    drop2
    [nip] dip
  ]
  branch
```

The recursion is on `ODD - 2` with accumulator updates (`P`, `Q` via
`tailP`/`tailQ`, defined in the file's `@lean` block, lines 19–26, with
`tailP_base`/`tailP_step`/`tailQ_base`/`tailQ_step` bridge lemmas and a
`sub2_toNat`/`sub2_toNat_lt` measure kit, all elaborating). The base arm
closes in isolation. The recursive arm crosses `dip`-nested literal
evals plus the `Tok.call self__tail_loop` boundary, inside a `branch`
(true arm recurses, false arm is the base).

Reference — do not duplicate:

- `composer-ensures` probe result (`archive/2026-12-05-composer-ensures/design.md`
  "Probe result"): two-eval compose + `ensures` already proves with
  zero code changes. The composer path is live; this change assumes it
  and does not touch it.
- Induction-generalization park (`archive/2026-11-28-induction-generalization/`):
  the explicit-measure motive + `ih_call` + base-arm shape this change
  reuses; its doom-loop diagnosis (`iteration limit`, 13 goals,
  unassigned `S`/`defs'` midpoint metas through the nested appends) is
  the failure to beat.
- Existing induction arms (`Fbm/EffectMacro.lean`, `elabInduction`):
  `R.length` (List induction on the rest), `N - 1` (strong induction on
  `N.toNat`, needs `requires 0 <= N`), `N >> 1` (single-var division
  countdown). The by-2 arm follows the countdown family's explicit-motive
  discipline (`have key` + `Nat.strongRecOn` over the measure's `toNat`,
  per-arm dep lists, recursive arm carrying `ih_call`).

## Goals / Non-Goals

**Goals:** by-2 induction arm landed; `@by-induction` accepts quotation
slots and `ensures` where the by-2 arm needs them; recursive arm closes
(no doom-loop); `__tail_loop` proves via its clause (no longer
`@by-axiom` for the composer doom-loop); parsed-equal TAP except the new
`__tail_loop` theorem.
**Non-Goals:** re-proving or re-documenting compose-with-`ensures`
(already live); `__parts`/wrappers/atanh (follow-ups); 3+-eval
composer; statement-shape changes; new clause kinds.

## Decisions

### 1. Transplant pattern again (task 1)

Hand-write the recursive-arm proof for `__tail_loop`'s exact shape
first, in `/tmp` probes against the built oleans — the same playbook as
seq-split and countdown. Generalize into the macro/prover only what the
hand-proof shows is needed. If the hand-proof needs more than the three
listed features (by-2 motive + slots + `ensures` in the motive), park
with the precise missing lemma named rather than widening the change.

### 2. By-2 motive shape (task 2)

Explicit motive over `ODD.toNat` (`∀ (m : Nat) (ODD …accumulators…)
(qq), ODD.toNat = m → Spec …`), no nonneg premise (a by-2 step goes
negative: `ODD = 1` recurses at `-1`), `ih_call := ih ((ODD -
2).toNat) h_lt (ODD - 2)` with the measure ground so it cannot misfire
at the top-level goal. The in-file `sub2_toNat`/`sub2_toNat_lt` kit
already proves the measure facts. Per-arm dep lists follow the
countdown family (recursive arm: branch true arm + `ih_call` + `ih`;
base arm: branch false arm).

### 3. Refusal lifts are scoped to the by-2 arm's needs (tasks 3–4)

The `:1130` (slots) and `:1132` (`ensures`) refusals stay for every
other `@by-induction` pattern; each lifts only where the by-2 arm (or
its crossing through `branch` + literal evals) requires. A lift that
turns out to be needed generally (rather than by this word's shape) is
recorded in `design.md` before it is widened — no silent generalization.

### 4. Doom-loop debug is evidence-led (task 5)

The recorded failure is unassigned midpoint metas through nested
appends. The current statement architecture substitutes `ensures`
witnesses into the stacks (no existentials), so the first probe
re-runs the recursive arm against the substituted motive before
assuming the old diagnosis still holds. If the loop reproduces, the
hand-proof pins each midpoint at its own eval boundary (the mitigation
the `composer-ensures` design named) and only that pinning generalizes.

## Risks / Trade-offs

- **Risk**: the doom-loop reproduces and resists pinning (genuine new
  proof machinery, not composition). → **Mitigation**: park with the
  precise missing lemma named, `__tail_loop` keeps a narrowed
  `@by-axiom` reason pointing at it; everything else in this change
  (by-2 arm, lifts) still lands if it proves for simpler shapes.
- **Risk**: the by-2 arm interacts with `branch` arm-filtering (the
  dead arm's conclusion unifies and walks a doomed path). → **Mitigation**:
  probe-first per arm with the countdown family's arm-filtered dep
  discipline; never list the dead arm.
- **Risk**: scope creep into `__parts`/wrappers once `__tail_loop`
  goes green. → **Mitigation**: hard gate — this change ends at the
  `__tail_loop` TAP `ok` + suite green; `__parts` is a follow-up
  change, not a stretch task.
