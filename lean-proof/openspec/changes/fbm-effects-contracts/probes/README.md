# Probe evidence (Nov 29 2026, branch `lean` @ 5e2ef56, zero framework edits)

All probes: pristine `core.pristine.ff` + ONE added word (fresh name,
body+effect byte-identical to a proven word unless noted), flattened via
`shell/ff-preprocess.sh --pp node INPUT.ff`, checked via
`lean-proof/check.py --stdin` (TAP). Baseline pristine: 52/52.

- `W1-REPORT.md` — loop/plain generality (myloop, myzero? GREEN via fallback)
- `W2-REPORT.md` — tactic boundary (~40 same-contract reorderings GREEN;
  both REDs wrong-contract, rightly refused; probe-B premise refuted by execution)
- `W3-REPORT.md` — strengthen/weaken (W3a caught-false `GOAL: B = A`;
  W3b sugar-explicit free; W3c requires-on-? generator refusal L3183)
- `W4-REPORT.md` — runq/cond matrix (mychoose/mysort2 GREEN; myorelse RED malformed)
- `probe_*.ff` / `*.flat.ff` — probe inputs and flattened programs
- `*.gen.lean` — generator outputs showing the mutated tokens in the reasoned-about program
- `gen_macroprobe.py` — `generate.py` with the named gate lines widened (scratch copy;
  repo untouched). Re-run: `python3 gen_macroprobe.py --stdin < INPUT.flat.ff`
- `probe_m{choose,sort2,loop,rangecount}.macro.gen.lean` — macro-path emission outputs
- `macrotest_*.lean` — files as checked with `lake env lean` direct
  (mychoose/mysort2/myloop/myrange/mycount all `fbm_effect ... : done`, zero errors)
