#!/usr/bin/env python3
"""Map check.py TAP output to covers-core.md wave lists.

Usage: check_waves.py <tap-file>... [--words w1 w2 ...]
Reads TAP (one test per line: `ok N - <word>: <effect>` or
`not ok N - ...`), groups by the word before the first ": ",
and reports ok/not-ok/missing per word. With --words, checks
exactly those words; otherwise reports every word in the TAP.

A word with several effects (branch: 2, error words: 2) needs
ALL of its tests ok to count as GREEN.
"""
import re
import sys

TAP_RE = re.compile(r"^(ok|not ok) \d+ - (.*)$")


def load_tap(path):
    results = {}
    with open(path) as f:
        for line in f:
            m = TAP_RE.match(line.rstrip("\n"))
            if not m:
                continue
            status, name = m.group(1), m.group(2)
            word = name.split(":", 1)[0].strip()
            results.setdefault(word, []).append(status == "ok")
    return results


def main():
    args = sys.argv[1:]
    words = None
    if "--words" in args:
        i = args.index("--words")
        words = args[i + 1:]
        args = args[:i]
    if not args:
        print("usage: check_waves.py <tap-file>... [--words w1 w2 ...]",
              file=sys.stderr)
        return 2
    merged = {}
    for path in args:
        for word, oks in load_tap(path).items():
            merged.setdefault(word, []).extend(oks)
    if words is None:
        words = sorted(merged)
    green, red, missing = [], [], []
    for w in words:
        if w not in merged:
            missing.append(w)
        elif all(merged[w]):
            green.append(w)
        else:
            red.append(w)
    print(f"GREEN ({len(green)}): {' '.join(green)}")
    if red:
        print(f"RED ({len(red)}): {' '.join(red)}")
    if missing:
        print(f"MISSING ({len(missing)}): {' '.join(missing)}")
    return 0 if not red and not missing else 1


if __name__ == "__main__":
    sys.exit(main())
