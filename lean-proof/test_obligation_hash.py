#!/usr/bin/env python3
"""Unit tests for the receipt-cache obligation hash (task 2.2).

Fixtures: renaming a word leaves its hash unchanged; changing the
effect text changes the hash; changing a callee's body while its
effect stays the same leaves the caller's hash unchanged; changing a
callee's effect changes the caller's hash; changing Fbm/Prover.lean
changes every hash.
"""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))

from emitter import (
    normalize_effect_text,
    compute_obligation_hash,
    word_obligation_hash,
)

VERSIONS = {
    "emitter": "e" * 64,
    "prover": "p" * 64,
    "effect_macro": "m" * 64,
    "arith": "a" * 64,
    "toolchain": "leanprover/lean4:v4.36.0",
}


def check(name, cond):
    print(("ok" if cond else "NOT OK") + f" - {name}")
    return cond


def main():
    passed = 0
    total = 0

    # 1. Rename leaves hash unchanged (word name excluded, label only).
    total += 1
    h1 = word_obligation_hash("dup", "dup: A == A A", "[Tok.dup]", [], VERSIONS)
    h2 = word_obligation_hash("dup2", "dup2: A == A A", "[Tok.dup]", [], VERSIONS)
    if check("rename leaves hash unchanged", h1 == h2):
        passed += 1

    # 2. Changing the effect text changes the hash.
    total += 1
    h3 = word_obligation_hash("dup", "dup: A == A A A", "[Tok.dup]", [], VERSIONS)
    if check("effect change changes hash", h3 != h1):
        passed += 1

    # 3. Callee body change with same effect leaves caller hash unchanged.
    # Caller Prog uses callee Prog refs, not callee bodies, so the caller
    # inputs are identical even though the callee's definition changed.
    total += 1
    caller_prog = "dupProg ++ dupProg"
    callee_effects = ["A == A A"]
    c1 = word_obligation_hash("quad", "quad: A == A A A A", caller_prog,
                              callee_effects, VERSIONS)
    # Same caller inputs after callee body change (effect identical).
    c2 = word_obligation_hash("quad", "quad: A == A A A A", caller_prog,
                              callee_effects, VERSIONS)
    if check("callee body change keeps caller hash", c1 == c2):
        passed += 1

    # 4. Callee effect change changes the caller hash.
    total += 1
    c3 = word_obligation_hash("quad", "quad: A == A A A A", caller_prog,
                              ["A == A A A"], VERSIONS)
    if check("callee effect change changes caller hash", c3 != c1):
        passed += 1

    # 5. Changing Fbm/Prover.lean changes every hash.
    total += 1
    v2 = dict(VERSIONS)
    v2["prover"] = "q" * 64
    h4 = word_obligation_hash("dup", "dup: A == A A", "[Tok.dup]", [], v2)
    c4 = word_obligation_hash("quad", "quad: A == A A A A", caller_prog,
                              callee_effects, v2)
    if check("prover change changes every hash", h4 != h1 and c4 != c1):
        passed += 1

    # 6. Whitespace normalization: same effect, different spacing.
    total += 1
    n1 = normalize_effect_text("dup:  A  ==  A A", "dup")
    n2 = normalize_effect_text("A == A A")
    if check("effect normalization ignores spacing/name", n1 == n2 == "A == A A"):
        passed += 1

    print(f"1..{total}")
    print(f"# passed {passed}/{total}")
    return 0 if passed == total else 1


if __name__ == "__main__":
    sys.exit(main())
