# Tasks: primitives-prelude

- [x] 1.1 Move primitive `@effect` declarations to `ff/lib/primitives.ff` with `+CONS`/`+IO` RHS flags; test file keeps TAP subtests only.
- [x] 1.2 Emitter: implicit prelude prepend (marked segment), assumed unless target is primitives file; no double-load when already present.
- [x] 1.3 Trusted-base accounting: primitive axioms before declarations marker, `primitives K` in generator summary and check count line; proven/assumed unchanged.
- [x] 2.1 `+IO` parsing implemented; `+QUEUE` still rejected; cascade generalized to `+CONS`/`+IO` with seeds from loaded effects.
- [x] 2.2 Library `+IO` cascade annotations (print, primes rand chain); ledger effect text regenerated.
- [x] 3.1 Gate: chomp `test:lean`, sealing.toml, gate-count expectations swap test file → primitives.ff prove mode.
- [x] 3.2 Pins: +IO cascade violation/acceptance, primitives prelude assumed-vs-proven, trusted-base headline; capability-rejected pin updated.
- [x] 3.3 EFFECT-GUIDE: primitives prelude + `+IO` sections.
- [x] 4.1 Validate: lake build Fbm, pins exit 0, gate counts all files; sync spec delta and archive change.
