# Prototype-gate spike (B), part 2 — 2026-11-29

Spike files for finishing the Task 1.3 prototype gate (choose, redefined
choose, bi2, loop) under candidate (B). Copied here from /tmp because /tmp
was wiped mid-spike and the files had to be rebuilt from scratch.

Repo state: f-flat-minor, branch lean, HEAD 626af6a. Nothing in the repo
was modified by this spike.

## What each file is

- `spike_b1.lean` — bi2 with generic forall body hyps (from the (B) spike).
- `spike_d1.lean` — original choose, declaration verbatim from generated prelude.
- `spike_d2.lean` — choose2 = `rot [ nip ] [ drop ] branch` (redefined choose, branch route).
- `spike_d3.lean` — choose3 = `presel sel`, presel = `rot`, sel = `[ nip ] [ drop ] branch` (helper route).
- `spike_d4.lean` — choose4 = `rot dup truthy? swap drop dup 1 swap - rot * swap rot swap [ * ] dip +` (arithmetic route, no quotations/branch/cond in source).
- `spike_d5.lean` — _loop + loop, declarations verbatim from generated prelude.
- `spike_e1.lean` — myorelse (fresh-name or_else), generic ∀ hyps, patched tactic.
- `spike_e2.lean` — mydip (fresh-name dip), generic ∀ hyps, patched tactic.
- `spike_f1.lean` — bi with generic ∀ hyps (explicit `..R C` form in the Lean statement).
- `myorelse-tap.ffp` — interpreter verification: mydip 4/4, myorelse 4/4. TAP trap: each check line must leave nothing below the boolean except the two TAP counters (use `nip`/`drop`); a quot must consume its inputs per its slot contract (`[dup 0 >]` leaves `A` behind and breaks or_else's stack discipline).
- `macroprobe.ffp`, `macroprobe-gen.py`, `macroprobe.lean` — independent re-run of JAIC's macro-path probes (mychoose/mysort2/myloop/myrange/mycount): all five GREEN, 112 theorems / 0 problems. Caveat: myrange/mycount @by-proof blocks splice verbatim and still name rangeProg/countProg.
- `inventory_effects.py` — @effect grammar inventory script. Corrected counts: 138 real effects (107 lib + 31 primitives), not 141; ensures 51, @by-proof 6, @by-induction 5 (incl. `!`); max 2 quot slots per effect; `where` 0; `..R C` slot-output form exists only in bi/bi2 NOTE comments.
- `spike_g1.lean` — false-contract probe: `mynip` (nip's def, false contract `A B == A`) FAILS under both tactics with `GOAL: B = A` (W3a replicated verbatim); control `mynip2` (true contract) GREEN under both. The new checker refuses false contracts.
- `spike_g2.lean` — ERROR-word probe: fresh-name `mydiv`/`mypow` with `else ERROR` effects. The generator emits both decls, but the error-case theorems contain literal `(ERROR)` in a `Spec` postcondition and do not parse (2 errors, identical patched/unpatched) — a real generator gap: only the `fbm_effect` macro path translates ERROR into `SpecErr`. Success cases prove (see `spike_g2a.lean`, _2 theorems stripped, exit 0). New emitter must emit error cases as `SpecErr`.
- `ctrl_d2/d3/d4.lean` — same as d2/d3/d4 but WITHOUT the bi2 declaration, for the unpatched control.
- `choose-tap2.ffp` — interpreter verification (bun TAP): choose2 4/4, choose3 4/4, choose4 8/8, sel 2/2.
- `atomicAssumption-forall.patch` — the 31-line (B) patch to Fbm/Prover.lean (diff vs 626af6a).

## How to re-run

Rebuild the patched scratch project (do NOT apply the patch to the repo):

```sh
rm -rf /tmp/spike_proj && mkdir -p /tmp/spike_proj
cd ~/workspace/repos/f-flat-minor/lean-proof
cp -r Fbm Fbm.lean lakefile.toml lean-toolchain lake-manifest.json /tmp/spike_proj/
cd /tmp/spike_proj && patch -p1 < ~/workspace/fbm-spike-prototype-gate/atomicAssumption-forall.patch
# patch paths are a/Fbm/Prover.lean style; if patch rejects, apply by hand:
# insert the 31 lines after `if ok then return true` in atomicAssumption (~line 1734)
~/.elan/bin/lake build
cd /tmp/spike_proj && ~/.elan/bin/lake env lean /tmp/spike_d2.lean  # expect exit 0, no errors
```

Full suite in the scratch project: copy check.py + generate.py into
/tmp/spike_proj, flatten the prelude into ./build/, then
`prove --exec "python3 check.py" ./build/prelude.flat.ff <primitives.test.ffp>`
— expect Files=2, Tests=162, PASS.

Unpatched control: run ctrl_d2/d3/d4.lean from the real lean-proof dir
(`~/.elan/bin/lake env lean`); all three pass with exit 0 — the
redefined-choose words do not need the (B) patch.
