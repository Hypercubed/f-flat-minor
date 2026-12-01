#!/usr/bin/env python3
"""Census: which effected words dispatch branch/? on a flag computed
by a LIB-WORD call (composed-cond), vs an input flag or a flag
computed by a primitive?

Shape under test (JAIC's tdiv finding): a word whose branch/? flag
is computed in its own body by calling another lib word (e.g. ilog:
`dup 10 >= [...] [...] branch` — `>=` is lib word ge), combined
with branch + quot slots + recursion. The new checker (generic-
forall hbody form) does not cover that shape yet.

Method (static, top-level dispatch only):
- Parse the flattened prelude with the emitter's own parser.
- For each effected word with a top-level `branch` or `?`, take the
  token run before the dispatch quot(s) (1 quot for `?`, 2 for
  `branch`), strip pure stack shuffles and literals, and look at
  the last remaining token:
    empty            -> flag is an input (input-flag)
    a primitive      -> flag computed by primitive(s) (primitive-cond)
    a defined word   -> COMPOSED (flag computed by that lib word)
    anything else    -> REVIEW (unexpected shape)
- Recursion is approximate (name appears in body tokens or inside
  a quot string). Nested dispatch inside a quot is NOT covered.

Usage: python3 composed-cond-census.py [prelude.flat.ff]
"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]  # spikes/ -> ... -> lean-proof/
sys.path.insert(0, str(ROOT))
import emitter

SHUFFLES = {
    "dup", "drop", "swap", "rot", "over", "tuck", "nip",
    "sip", "dip", "dig", "bury", "slip", "dup2", "swapd",
    "dupd", "dipd", "sipd", "drop2",
}


def effect_name(body):
    m = re.match(r"\s*(\S+?)\s*:", body)
    return m.group(1) if m else None


def is_quot(tok):
    return isinstance(tok, str) and tok.startswith("[")


def classify(name, body, defs):
    """Return (verdict, detail) for one effected word's dispatch."""
    # Find first top-level dispatch token.
    idx = None
    kind = None
    for i, t in enumerate(body):
        if t == "branch":
            idx, kind = i, "branch"
            break
        if t == "?":
            idx, kind = i, "?"
            break
    if idx is None:
        return None
    nquots = 2 if kind == "branch" else 1
    # The dispatch quot(s) must sit immediately before the dispatch.
    if idx < nquots or not all(is_quot(t) for t in body[idx - nquots:idx]):
        return ("REVIEW", f"{kind} without adjacent quot(s): "
                f"{body[max(0, idx-3):idx+1]!r}")
    run = body[:idx - nquots]
    if any(is_quot(t) for t in run):
        return ("REVIEW", f"quot inside condition run: {run!r}")
    rest = [t for t in run
            if t not in SHUFFLES and not isinstance(t, int)]
    if not rest:
        return ("input-flag", f"run={run!r}")
    last = rest[-1]
    if isinstance(last, str) and last in emitter.PRIMS:
        return ("primitive-cond", f"run={run!r} last-prim={last}")
    if isinstance(last, str) and last in defs:
        return ("COMPOSED", f"run={run!r} cond-word={last}")
    return ("REVIEW", f"run={run!r} last={last!r} not prim/def")


def self_recursive(name, body):
    if name in body:
        return True
    return any(isinstance(t, str) and t.startswith("[")
               and re.search(rf"(?<![A-Za-z0-9_']){re.escape(name)}(?![A-Za-z0-9_'])", t)
               for t in body)


def main():
    flat = Path(sys.argv[1] if len(sys.argv) > 1
                else ROOT / "build" / "prelude.flat.ff")
    text = flat.read_text()
    effects, _, text2 = emitter.extract_effects(text)
    defs = emitter.parse_definitions(text2)
    rows = []
    for _line, body in effects:
        name = effect_name(body)
        if name is None:
            continue
        b = defs.get(name)
        if b is None:
            rows.append((name, "no-def", "", False, False, body[:60]))
            continue
        c = classify(name, b, defs)
        if c is None:
            continue
        verdict, detail = c
        rows.append((name, verdict, detail,
                     self_recursive(name, b),
                     any(is_quot(t) for t in b), body[:60]))
    print(f"# composed-cond census ({flat}, {len(rows)} dispatch words)")
    print("# name | verdict | recursive | has-quots | detail")
    for name, verdict, detail, rec, quots, _ in sorted(rows):
        print(f"{name} | {verdict} | rec={rec} | quots={quots} | {detail}")
    print()
    from collections import Counter
    print(Counter(v for _, v, _, _, _, _ in rows))
    composed = [r for r in rows if r[1] == "COMPOSED"]
    print(f"\nCOMPOSED words ({len(composed)}):")
    for name, _v, detail, rec, quots, _ in composed:
        print(f"  {name} rec={rec} quots={quots} {detail}")
    review = [r for r in rows if r[1] == "REVIEW"]
    print(f"\nREVIEW words ({len(review)}):")
    for name, _v, detail, rec, quots, _ in review:
        print(f"  {name} rec={rec} quots={quots} {detail}")


if __name__ == "__main__":
    main()
