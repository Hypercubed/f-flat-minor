# Design

## Context

`lean-proof/check-file.sh` is 3 lines: `../shell/ff-preprocess.sh --quiet --pp node "$FILE" | python3 check.py --stdin --prove-file "$FILE"`. It assumes cwd is `lean-proof/` (relative `../shell` path, `check.py` resolves `emitter.py` via its own dir but `lake env lean` runs with cwd = `lean-proof/` via `HERE`). `shell/ff` auto-discovers `shell/ff-*.sh`. See proposal.md Why.

## Goals / Non-Goals

Goals: repo-root `ff prove` with identical verification semantics; `--pp` override; `--quiet`; TAP-only stdout.
Non-goals: changing `check.py`/`emitter.py` output or exit codes; multi-file looping; `--lean`/`--lake` passthrough (deferred).

## Decisions

- **New `shell/ff-prove.sh` sourcing `_ff-common.sh`**, mirroring `ff-compile.sh` arg parsing (`--quiet`, `--pp`, `--help`, `--`, single file). Alternative: symlink to `check-file.sh` — rejected, relative paths and flag parsing don't transfer.
- **Default `--pp node`** (not the helpers' `bun` default). Rationale: preserves today's behavior; `node` works on boxes without mise (lean-proof chomp box). Alternative `bun` default — rejected for this command to avoid behavior change.
- **Path resolution via `REPO_ROOT`**: `LEANPROOF_DIR="$REPO_ROOT/lean-proof"`, `PREPROCESS="$REPO_ROOT/shell/ff-preprocess.sh"`, `CHECK="$LEANPROOF_DIR/check.py"`; validate file exists before piping; pass through the user-given path as `--prove-file` arg unchanged (check.py matches boundary marks by that string) while feeding preprocess by resolved absolute path. Alternative: `cd lean-proof` inside script — rejected, breaks repo-root contract and `prove --exec` cwd expectations.
- **Pipe with `set -o pipefail`** like `check-file.sh` so preprocessor failure fails the command; `exec` the tail or preserve pipe status explicitly.
- **`--quiet` sets `FF_SHELL_TRACE=0`** and passes `--quiet` to `ff-preprocess.sh`, matching other helpers. stdout stays pure TAP either way.
- **Docs**: add `ff prove` section to `shell/README.md` (usage, flags, example, TAP note). Delete `lean-proof/check-file.sh`.
- **Chomp migration**: `check` task body becomes `../shell/ff prove --quiet --pp node "$FILE"` (keeps always/ok-only, `:build` dep for oleans); `test:lean` keeps its file list and order but runs `FF_SHELL_TRACE=0 prove --exec "../shell/ff-prove.sh"` instead of `./check-file.sh` — `prove --exec` takes a single executable path (verified: a string with spaces is exec'd as one path and fails), and `ff-prove.sh` already defaults to `--pp node` with quiet via the env; drop `check-file.sh`, `ff-preprocess.sh`, `_ff-common.sh` deps that only served the inlined pipeline in favor of the `ff prove` entry point.

## Risks / Trade-offs

- [Risk] `--prove-file` string must match the preprocessor's boundary marks for the same file → Mitigation: pass the identical user-given path string to both stages; test with relative and absolute invocations.
- [Risk] `lake`/`lean` missing or oleans not built → Mitigation: let `check.py`'s existing stderr messages surface; document `lake build` prerequisite in README.
- [Risk] `ff` dispatcher collision if a future `prove` helper appears → Mitigation: none needed; dispatcher maps one file per command by construction.

## Open Questions

(none — `chomp check` / `test:lean` delegate to `ff prove` as of this change.)
