# Tasks: system-op-dispatch

- [x] 1.1 OpSpec artifacts (proposal/design/spec delta/tasks) written and validated; change synced and archived only after implementation validates.
- [x] 1.2 `sysOp` dispatch table in Fbm/Interp.lean matching TS OpCodes/systemWords; CALL/IF special cases exact incl. callOp boundary.
- [x] 1.3 execQ eval/call/cond system dispatch before lookup; user lookup shifted 256; cons fresh code 256+defs.length.
- [x] 1.4 Defs/lookup shift; Prover Spec/SpecExact lemmas split system/user; lookup_ext/append_length migrated.
- [x] 2.1 Emitter: stop emitting `requires lookup defs 0 = some []`; regenerate sidecars; premise removal cascade across effects.
- [x] 2.2 fbm-interp parser code allocation >= 256; differential suites re-run 18/18.
- [x] 3.1 Validate lake build Fbm, pins exit 0, gate 21 files, counts before/after; sealing baselines with justification.
- [x] 3.2 Sync spec delta to main specs and archive change.
