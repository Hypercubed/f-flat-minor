# Proposal

## Why

IO effects are done for primitives (v16, Nov 18, 2026): the interpreter has an action trace (`IOAction`: `putc`/`putn`/`print`) and an `Outcome` return (`ok`/`err`/`exit`); nondeterministic words (`rand`, `clock`) draw from an oracle stream so `exec` stays a function; `putc`, `putn`, `.`, `exit`, `rand`, `clock` have effects in `ff/__tests__/primitives.test.ffp`. But two gaps remain. First, "IO inside a defined word is refused" — the emitter rejects any defined word whose program uses an IO primitive, because the trace is not computed (`emitter.py`, IO refusal). The current workarounds are `@by-shape` ("IO word inside a defined word", e.g. `__nrand`/`__witness_seed` inlining `rand`) and `@by-axiom` ("prints only; IO not modeled", e.g. `__putn0`/`nputn`/`qputn`). Second, `getc` is not supported yet: the token exists and the interpreter already models it (`In := List Int`; `step` pushes the head of the input stream, and EOF pushes 0), but `getc` has no `@effect` anywhere, and the macro already anticipates it (the `io` flag requires `getc`/`clock`/`rand`, and `getc` needs an empty input, a single output, and an `ensures` range). A defined word that reads input or prints output cannot get a provable effect today. This is Task 7.

## What Changes

- Thread the action trace and the oracle through composition (the `execQ_append` path), so a defined word that calls `putc`/`rand`/`getc` gets a provable effect stating its trace and oracle consumption — the same trace/oracle the interpreter already threads through `step`/`exec` (`In`, `Oracle`, `List IOAction`). The IO refusal in `emitter.py` is lifted for words whose trace/oracle is threaded; the `@by-shape`/`@by-axiom` workarounds (`__nrand`, `__witness_seed`, `__putn0`, `nputn`, `qputn`) are revisited as follow-ups, not in-gate.
- Add `getc` with an input-stream model: the effect states that `getc` consumes the head of the input stream (EOF pushes 0, matching `step`), using the macro's existing `getc` requirements (empty input, single output, `ensures` range).
- Acceptance: at least one defined word with IO proves — a word calling an IO primitive whose effect states its trace/oracle consumption.
- Out of scope: changing the `IOAction`/`Outcome` model itself, and any runtime/CLI work (lean-execution, separate change).

## Capabilities

### Modified Capabilities
- `lean-effect-prover`: IO inside defined words (trace/oracle threading through composition) + `getc` with an input-stream model.

## Impact

- `lean-proof/emitter.py` (lift the IO refusal for trace/oracle-threaded words; thread the trace/oracle through the composer path).
- `lean-proof/Fbm/Prover.lean` (composer-side `execQ_append` application carrying trace/oracle, as needed; no `IOAction`/`Outcome` model changes).
- `lean-proof/Fbm/EffectMacro.lean` (the existing `getc` branches — `io` flag, empty input, single output, `ensures` range — already anticipate this; wire them to the threaded trace/oracle as needed).
- `ff/__tests__/primitives.test.ffp` (`getc` effect; the proving-example defined word, or a lib word if one is the right home).
- `lean-proof/HELP.md` (IO-in-defined-words docs, with the trace/oracle threading rule and the `getc` EOF rule).
- Follow-ups (not in this change): revisiting the `@by-shape`/`@by-axiom` IO workarounds (`__nrand`, `__witness_seed`, `__putn0`, `nputn`, `qputn`); runtime/CLI (lean-execution).
