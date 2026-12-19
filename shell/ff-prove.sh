#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/_ff-common.sh"

DEFAULT_PREPROCESSOR="node"

usage() {
  cat <<'EOF' >&2
Usage:
  ./shell/ff-prove.sh [--quiet] [--pp <preprocessor>] <file.ff|file.ffp>

Verify one .ff/.ffp file via Lean (per-file unit of verification).
Flattens the file with shell/ff-preprocess.sh, then runs
lean-proof/check.py --stdin --prove-file on it. TAP on stdout,
nothing else; traces and diagnostics on stderr.

Examples:
  ./shell/ff-prove.sh ff/__tests__/primitives.test.ffp
  ./shell/ff-prove.sh --quiet --pp node ff/lib/core/core.ff
  ./shell/ff-prove.sh --pp bun ff/lib/math/pred.ffp

Preprocessors:
  go
  deno
  bun
  node (default)

Output:
  TAP version 13 on stdout, one test per emitted theorem.
EOF
}

preprocessor="$DEFAULT_PREPROCESSOR"
file=""

if [ "$#" -lt 1 ]; then
  usage
  exit 1
fi

while [ "$#" -gt 0 ]; do
  case "$1" in
    --quiet)
      export FF_SHELL_TRACE=0
      shift
      ;;
    --pp)
      [ "$#" -ge 2 ] || die "Missing value for --pp"
      preprocessor="$2"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    --)
      shift
      [ "$#" -le 1 ] || die "Expected exactly one input file after --"
      [ "$#" -eq 1 ] || die "Missing input file"
      file="$1"
      shift
      ;;
    -*)
      usage
      die "Unknown option: $1"
      ;;
    *)
      if [ -n "$file" ]; then
        usage
        die "Expected exactly one input file, got: $file and $1"
      fi
      file="$1"
      shift
      ;;
  esac
done

[ -n "$file" ] || die "Missing input file"

case "$file" in
  *.ff|*.ffp) ;;
  *)
    usage
    die "Expected a .ff or .ffp input file, got: $file"
    ;;
esac

if ! is_preprocessor "$preprocessor"; then
  usage
  die "Unknown preprocessor preset: $preprocessor"
fi

# Accept repo-relative paths from any cwd: fall back to REPO_ROOT/<file>.
if [ ! -f "$file" ] && [ -f "$REPO_ROOT/$file" ]; then
  file="$REPO_ROOT/$file"
fi

[ -f "$file" ] || die "Input file not found: $file"

# Absolute path for both stages: the preprocessor emits realpath boundary
# marks and emitter.py resolves --prove-file the same way, so both agree
# from any cwd. Reading via absolute also removes any cwd assumption.
if command -v realpath >/dev/null 2>&1; then
  file_abs="$(realpath "$file")"
else
  file_abs="$(cd "$(dirname "$file")" && pwd)/$(basename "$file")"
fi

PREPROCESS="$REPO_ROOT/shell/ff-preprocess.sh"
CHECK="$REPO_ROOT/lean-proof/check.py"

print_command \
  "$PREPROCESS" \
  --pp \
  "$preprocessor" \
  "$file_abs" \
  "|" \
  python3 \
  "$CHECK" \
  --stdin \
  --prove-file \
  "$file_abs"

set -o pipefail
if [ "${FF_SHELL_TRACE:-1}" = "0" ]; then
  "$PREPROCESS" --quiet --pp "$preprocessor" "$file_abs" | python3 "$CHECK" --stdin --prove-file "$file_abs"
else
  "$PREPROCESS" --pp "$preprocessor" "$file_abs" | python3 "$CHECK" --stdin --prove-file "$file_abs"
fi
