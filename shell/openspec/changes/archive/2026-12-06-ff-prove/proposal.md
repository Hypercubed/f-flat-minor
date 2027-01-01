# Proposal

## Why

`lean-proof/check-file.sh` verifies one `.ff`/`.ffp` file via Lean, but it only works when run from `lean-proof/`, hardcodes `../shell/ff-preprocess.sh --pp node` and `python3 check.py`, and is invisible to `ff <command>` discovery. Making it a first-class `ff` command gives a single repo-root entry point for per-file verification.

## What Changes

- Add `shell/ff-prove.sh` (thin wrapper over the existing pipeline: `ff-preprocess.sh | check.py --stdin --prove-file`), exposed as `ff prove`.
- Flags: `[--quiet] [--pp <backend>] <file.ff|file.ffp>`; `--pp` default `node` (today's behavior, works without mise).
- Resolve all paths from repo root (`REPO_ROOT` / `LEANPROOF_DIR`); no cwd assumption.
- Keep TAP purity: stdout is only TAP, traces to stderr.
- Document `ff prove` in `shell/README.md` alongside the other commands.
- Switch `lean-proof/chompfile.toml` `check` and `test:lean` tasks to run through `ff prove` (same `--pp node`, quiet TAP behavior).
- Remove `lean-proof/check-file.sh` once nothing references it.
- Out of scope: changing `check.py`/`emitter.py` semantics, multi-file looping (`prove --exec` keeps that).

## Capabilities

### New Capabilities
- `prove`: per-file Lean verification via `ff prove` — single-file unit of verification, `--pp` backend selection, `--quiet` trace control, TAP-only stdout contract.

### Modified Capabilities

## Impact

- Affected code: new `shell/ff-prove.sh`; `shell/ff` picks it up automatically; `shell/README.md` gains a section.
- Dependencies: `lean-proof/check.py`, `lean-proof/emitter.py`, `shell/ff-preprocess.sh`, `lake`/`lean` with built oleans (unchanged).
- `lean-proof/check-file.sh` is removed; `chomp check` / `test:lean` run through `ff prove`.
