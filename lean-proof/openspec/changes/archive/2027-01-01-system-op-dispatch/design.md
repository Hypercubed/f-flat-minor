# Design: system-op-dispatch

## Opcode space (matches TS runtime)

Fixed system opcodes 0..255, exactly the TS `OpCodes` values (`OpCodes.NOP=0` ... `OpCodes.NOT=126`), with gaps undefined. Dispatch boundary replicates the TS main loop: a call/eval token with value `v` executes the system word when `-1 < v <= 255`; the `CALL` closure itself dispatches through `callOp`, whose system test is `-1 < v < 255` (code 255 via CALL falls to the user path and throws undefined user op). Structural opcodes `MARK` 58, `DEF` 59, `BRA` 91, `KET` 93 are parser/compiler structure, not core words: raw numeric dispatch of them is out of scope and remains a documented divergence (the token-stream parser already handles them structurally; no suite evals them raw).

Core dispatch table code -> core word (Tok constructor / special):
0 nop, 1 eval(CALL special), 2 putc, 3 getc, 5 putn, 6 clock, 8 drop, 14 qpush(PUSHR), 15 qpull(PULLR), 16 shl, 17 shr, 24 clr, 26 rand, 27 exit, 33 dup, 35 depth, 36 swap, 37 mod, 38 land, 40 stash, 41 fetch, 42 mul, 43 add, 44 cons, 45 sub, 46 print, 47 div, 60 lt, 61 eq, 62 gt, 63 cond(IF special), 94 pow, 124 lor, 126 lnot.

Special dispatch:
- CALL 1: pops the next stack top `x` and dispatches `x` (recursively; system step in place, user splice), not `lookup defs 1`.
- IF 63: pops quotation `t` then flag `f`; `f != 0` unqueues `call t` before the rest (model: continue as `Tok.call t ++ ts`), else drops `t`.
All other system codes step the mapped core word in place (no defs splice), including cons 44 (allocates fresh anon code and appends body, defs grows).

Undefined system code in 0..255: TS throws undefined system op (process crash); model outcome is `err` with the trace so far, exit nonzero; documented divergence (crash vs err) because fbm-interp maps both to failure.

## User code space and Defs allocation

User quotation codes are >= 256. `Defs` stays `List (List Tok)` but `defs[i]` is the body of code `i + 256` (TS `userDefs` index `code - 256`). `lookup defs code` returns none for `code < 256` (system dispatch owns those codes) and `defs[(code-256).toNat]?` for `256 <= code`, none past end or negative. `cons` fresh code is `256 + defs.length`; `lookup_append_length` shifts accordingly. Named user words in the ff parser allocate `256 + size` codes; TS compiler negative user codes remain a documented divergence (Lean model uses nonnegative user codes; no suite prints named-word codes raw).

## Dispatch changes in execQ

`eval`/`call`/`cond` first test system dispatch before `lookup`:
- system code: dispatch as above, defs unchanged except cons growth; fuel counts the dispatch token once (system step in place).
- otherwise user: existing `lookup defs code` splice path, index shifted by 256.

## Effect premise removal

With code 0 dispatching nop definitionally, `requires lookup defs 0 = some []` is removed from every effect that carried it (unit, stack, pair, in, map, first, tail, last, foldr, foldl, sum, product, and pins). Quotation-code binders in generated theorems keep their `lookup` hypotheses for user codes; if any effect needs a user-code premise (e.g. `256 <= lit`), it is justified exactly in the PR.

## Migration of Spec lemmas touching lookup

`Spec.eval/call/cond`, `SpecExact.eval_head/call_head/cond_head`, `execQ_ok_mono`, `execQ_extends`, `lookup_ext`, `lookup_append_length*` split system dispatch cases; emitter hypothesis names unchanged where the code is user; sidecar proofs passing `hlookup` binders re-run.

## Validation

lake build Fbm; pins.py exit 0; gate 21 files at expectations; differential suites 18/18 in Lean interpreter; counts before/after public admitted/modulo/clean/trusted-base; proven count not drop; word bodies unchanged; sealing baselines re-measured only with recorded justification.
