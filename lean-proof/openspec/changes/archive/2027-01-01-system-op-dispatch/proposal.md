## Why

Seq effects repeat `requires lookup defs 0 = some []` because the Lean model treats quotation codes as `Defs` indices where code 0 is empty by convention, while every runtime dispatches system/core opcodes by fixed code (`OpCodes.NOP = 0` executes the nop word directly; `44 eval` executes cons). The premise cascades through unit/stack/in/pair/map/first/tail/last/foldr/foldl/sum/product and is re-discharged per caller instead of falling out of the model. Printing a quotation code or eval'ing a raw numeric opcode also diverges (Lean `Defs` indices vs TS negative user codes and anon codes from 256).

## What Changes

- `Fbm/Interp.lean` gains system-op dispatch: `call`/`eval`/`cond` of system opcodes (code 0 and core opcodes generally, 0..255 per the TS `OpCodes`/`systemWords` table) dispatch like the runtimes instead of `lookup defs`.
- `Defs` allocation shifts to the TS user-code space: user quotation codes are >= 256 and `defs[i]` is the body of code `i + 256`; `cons` fresh code is `256 + defs.length` (anon allocation from 256).
- The empty-quotation premise `requires lookup defs 0 = some []` is removed from effects where dispatch makes code 0 definitional; any remaining premise is justified exactly.
- Emitter/prover `Spec` lemmas touching `lookup` migrate to the split dispatch (system step vs user splice); sealing baselines re-measured only with recorded justification.
- **BREAKING**: model opcode semantics change; differential suites and pins re-validated.

## Capabilities

### New Capabilities
- `system-op-dispatch`: fixed system-opcode dispatch in the Lean interpreter matching the TS runtime opcode space.

### Modified Capabilities
- `lean-interpreter`: `execQ` dispatch of `eval`/`call`/`cond` system opcodes; `Defs` user-code space >= 256.
- `lean-effect-prover`: effect contracts drop the empty-quotation premise where dispatch makes it definitional; `Spec` lookup lemmas split system/user.

## Impact

- `lean-proof/Fbm/Interp.lean` dispatch cases; `Fbm/Prover.lean` `Spec`/`SpecExact` eval/call/cond/lookup lemmas; `emitter.py` hypothesis emission for quotation codes; sidecar proofs that pass `hlookup` binders; pins expectations for rejected/legacy clauses; sealing baseline for seq (and any word whose leak changes).
- Validation: `lake build Fbm`, `pins.py` exit 0, gate 21 files at expectations, differential suites 18/18 in the Lean interpreter, counts before/after; proven count must not drop; word bodies unchanged.
