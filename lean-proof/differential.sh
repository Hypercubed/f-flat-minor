#!/bin/sh
# Differential interpreter fidelity: preprocess each TAP suite once
# (TS preprocessor, trusted/shared), run the identical token stream
# on the TS engine and the Lean interpreter, compare stdout and
# exit code. Test cases live in the TAP suites themselves; this
# runner holds none. Suites using rand/clock may print different
# TS stdout run to run: those are compared on TAP verdict (plan
# present, no non-TODO "not ok") instead of exact stdout.
# Known divergences no suite exercises: quotation code identity
# (Lean Defs indices vs TS codes), TS swap-one-element undefined
# leak (model errors; model is right).
set -u
cd "$(dirname "$0")/.." || exit 1
LEAN=lean-proof/.lake/build/bin/fbm-interp
[ -x "$LEAN" ] || { echo "differential: $LEAN missing; lake build first" >&2; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0; count=0
for suite in ff/__tests__/*.test.ffp ff/lib/__tests__/*.test.ffp ff/lib/*/__tests__/*.test.ffp; do
  [ -e "$suite" ] || continue
  count=$((count+1))
  flat="$tmp/flat.ff"
  if ! node --experimental-strip-types node/bin/ff-preprocess.ts "$suite" > "$flat" 2>"$tmp/err"; then
    echo "FAIL $suite: preprocess"; cat "$tmp/err" >&2; fail=1; continue
  fi
  ts() { node --experimental-transform-types --disable-warning=ExperimentalWarning \
           node/bin/ff-run.ts --no-preprocess "$flat" > "$1" 2>/dev/null </dev/null; echo $?; }
  rc_ts=$(ts "$tmp/ts.out"); rc_ts2=$(ts "$tmp/ts2.out")
  "$LEAN" "$flat" > "$tmp/lean.out" 2>/dev/null </dev/null; rc_lean=$?
  if cmp -s "$tmp/ts.out" "$tmp/ts2.out"; then
    if ! cmp -s "$tmp/ts.out" "$tmp/lean.out"; then
      echo "FAIL $suite: stdout differs"; diff "$tmp/ts.out" "$tmp/lean.out" | head -5 >&2; fail=1; continue
    fi
  else
    verdict() { grep -q '^1\.\.' "$1" && ! grep '^not ok' "$1" | grep -qv '# TODO\|# SKIP'; }
    if ! verdict "$tmp/ts.out" || ! verdict "$tmp/lean.out"; then
      echo "FAIL $suite: nondeterministic stdout, TAP verdict differs"; fail=1; continue
    fi
    echo "ok $suite (nondeterministic stdout; verdict compared)"; continue
  fi
  # Exit classes: 0 ok, 1 error, other = program exit code.
  if [ "$rc_ts" != "$rc_lean" ]; then
    echo "FAIL $suite: exit ts=$rc_ts lean=$rc_lean"; fail=1; continue
  fi
  echo "ok $suite"
done
echo "differential: $count suites, failures=$fail"
exit $fail
