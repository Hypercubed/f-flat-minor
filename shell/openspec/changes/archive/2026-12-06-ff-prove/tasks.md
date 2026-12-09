# Tasks

## 1. Wrapper script

- [x] 1.1 Create `shell/ff-prove.sh` (executable) with `--quiet`/`--pp`/`--help` parsing, single `.ff`/`.ffp` file validation, and `ff-preprocess.sh | check.py --stdin --prove-file` pipe with `pipefail`; verify `./shell/ff prove --help` prints usage and `ff` lists `prove`.
- [x] 1.2 Verify TAP purity and exit codes: `ff prove` on a passing file exits 0 with `TAP version 13` on stdout and traces on stderr; `--quiet` suppresses traces; verify with a primitives/core file from repo root and from a non-lean-proof cwd.
- [x] 1.3 Verify `--pp` override and error paths: default uses `node`, `--pp bun` works, unknown `--pp` / missing file / wrong extension fail with usage on stderr and non-zero exit.

## 2. Docs

- [x] 2.1 Document `ff prove` in `shell/README.md` (usage, flags, defaults, TAP note, example) and verify the section renders alongside the other commands.

## 3. Chomp migration

- [x] 3.1 Switch `lean-proof/chompfile.toml` `check` task to `../shell/ff prove --quiet --pp node "$FILE"` and `test:lean` to `prove --exec` over `ff prove` (same file list and order), pruning pipeline-only deps.
- [x] 3.2 Delete `lean-proof/check-file.sh` and verify no references remain (`grep -r check-file.sh`) plus `chomp check -- <file>` and `prove --exec` path still pass.
