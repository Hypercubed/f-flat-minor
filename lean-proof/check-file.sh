#!/usr/bin/env bash
# Per-file verification entry point for `prove --exec`.
# Usage: ./check-file.sh <file.ff|file.ffp> (from lean-proof/)
# Flattens the file (the preprocessor inlines its imports and marks
# every file boundary), then checks it with that file as the unit of
# verification: only its words are proven, imported words' effects are
# axioms (see check.py --prove-file). TAP on stdout, nothing else.
set -o pipefail
FILE="$1"
if [ -z "$FILE" ]; then echo "usage: check-file.sh <file.ff|file.ffp>" >&2; exit 1; fi
../shell/ff-preprocess.sh --quiet --pp node "$FILE" | python3 check.py --stdin --prove-file "$FILE"
