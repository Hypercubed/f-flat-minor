# Design

## Context

The IO model (v16, Nov 18, 2026) is in place at the interpreter level. `Fbm/Interp.lean` defines `IOAction` (`putc`/`putn`/`print`), `Outcome` (`ok`/`err`/`exit`), `In := List Int` and `Oracle := List Int`, and `step`/`exec` thread all three (input stream, oracle, action trace) through execution. The primitive effects live in `ff/__tests__/primitives.test.ffp` (`putc`, `putn`, `clock`, `rand`, `exit`). The macro already anticipates `getc`: the `io` flag requires a `getc`/`clock`/`rand` program, and `getc` needs an empty input, a single output, and an `ensures` range (`Fbm/EffectMacro.lean`). The interpreter already models `getc` (`step`: head of the input stream is pushed; empty input pushes 0 — EOF → 0). What is missing is the composition layer: the emitter refuses IO inside a defined word ("the trace is not computed"), so a defined word calling an IO primitive is a problem unless it is itself an IO primitive or `@by-assume`. The workarounds in the library (`__nrand`/`__witness_seed` as `@by-shape` inlining `rand`; `__putn0`/`nputn`/`qputn` as `@by-axiom` "prints only; IO not modeled") exist precisely because the trace/oracle is not threaded through composition.

## Goals / Non-Goals

**Goals:** trace/oracle threaded through the `execQ_append` composition path; the IO refusal lifted for threaded words; `getc` with an input-stream model (EOF → 0) and a real `@effect`; at least one defined word with IO proving; parsed-equal TAP throughout.
**Non-Goals:** changing the `IOAction`/`Outcome` model; runtime/CLI work (lean-execution); revisiting the existing `@by-shape`/`@by-axiom` IO workarounds (follow-ups).

## Decisions

- **Thread the interpreter's existing trace/oracle, don't invent a new model**: `step`/`exec` already thread `In`, `Oracle`, and `List IOAction`. The composer carries those same three through `execQ_append`, so a defined word's effect states its trace (actions appended) and oracle consumption (draws taken) in the same terms the interpreter uses. No `IOAction`/`Outcome` changes.
- **Reuse the macro's existing `getc` requirements**: the `io` flag, empty input, single output, and `ensures` range are already in the macro. `getc`'s effect is written to those requirements, with EOF → 0 matching `step` exactly.
- **Lift the refusal only where the trace is threaded**: the emitter's IO refusal stays for any word whose trace/oracle is not threaded (still a clean problem). Lifting is per-word, based on the composer threading, not a global removal of the check.
- **Acceptance order**: `getc` effect first (it needs no composition — it is a primitive with a stream model), then the trace/oracle threading with one proving defined word, then the refusal lift.
- **Transplant pattern again**: hand-write the threaded composition for the example word's shape first (in `/tmp` probes), then generalize to the composer path. Same playbook as seq-split, countdown, and composer-ensures.

## Risks / Trade-offs

- **Risk**: the trace is a list appended to, so composing two IO words concatenates traces — the composer must state the concatenation (`acts1 ++ acts2`), and the effect language must express it. → **Mitigation**: probe-first on the example; if the effect language cannot express trace concatenation, the `ensures` states the trace as a whole (the final list) rather than per-part.
- **Risk**: the oracle is consumed nondeterministically — a word calling `rand` twice draws two values, and the effect must bind both. → **Mitigation**: the oracle is a stream (`Oracle := List Int`), so consumption is positional (first draw, second draw); the effect binds the drawn values in order, same as the interpreter's threading.
- **Risk**: lifting the refusal too broadly lets an unthreaded IO word through silently. → **Mitigation**: the lift is per-word and conditional on the composer threading the trace/oracle; unthreaded IO words still hit the refusal as a clean problem.
