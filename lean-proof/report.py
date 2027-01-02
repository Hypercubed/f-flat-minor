#!/usr/bin/env python3
"""Plain-language admissions + sealing report.

Generated, never hand-maintained: headline counts and the
proven-modulo list come from the machine-derived axiom-closure
rows the `prove` chomp task writes to build/ledger-closure.jsonl
(check.py FBM_PROVEN_MODULO_OUT), admitted words and justifications
from admissions.json, sealing debt from sealing.toml, trusted-base
sizes counted from ff/lib/primitives.ff and ff/lib/rewrites.ff.

Run via `chomp report` (depends on :prove, so the closure rows are
fresh). Standalone use needs a prior prove run; without closure
rows the headline counts cannot be derived and this exits nonzero
rather than guessing.
"""

import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
CLOSURE = HERE / "build" / "ledger-closure.jsonl"


def trusted_base():
    prim = (REPO / "ff/lib/primitives.ff").read_text()
    prim_n = len(re.findall(r"/\*\s*@effect", prim)) + \
        len(re.findall(r"else ERROR", prim))
    rw = (REPO / "ff/lib/rewrites.ff").read_text()
    rw_n = len(re.findall(r"/\*\s*@effect", rw))
    return prim_n, rw_n


def sealing_rows():
    text = (HERE / "sealing.toml").read_text()
    rows = []
    for m in re.finditer(
            r'\[\[file\]\]\s*\npath = "([^"]+)"\s*\n'
            r'mode = "([^"]+)"\s*\ndebt = (\d+)', text):
        rows.append((m.group(1), m.group(2), int(m.group(3))))
    return rows


def main():
    if not CLOSURE.exists():
        print("report: no closure rows at build/ledger-closure.jsonl; "
              "run `chomp prove` (or `chomp report`) first",
              file=sys.stderr)
        return 1
    by_word = {}
    for line in CLOSURE.read_text().splitlines():
        if line.strip():
            row = json.loads(line)
            by_word[row["word"]] = row
    if not by_word:
        print("report: closure rows empty; run `chomp prove` first",
              file=sys.stderr)
        return 1

    ledger = json.loads((HERE / "admissions.json").read_text())
    public_adm = [e for e in ledger
                  if not e["word"].startswith("_")]
    private_adm = [e for e in ledger if e["word"].startswith("_")]
    modulo = sorted((r for r in by_word.values()
                     if r["category"] == "public-proven-modulo"),
                    key=lambda r: r["word"])
    counts = {}
    for r in by_word.values():
        counts[r["category"]] = counts.get(r["category"], 0) + 1
    prim_n, rw_n = trusted_base()
    sealing = sealing_rows()
    total_debt = sum(d for _, _, d in sealing)
    enforced = sum(1 for _, mode, _ in sealing if mode == "enforced")

    print("f-flat-minor Lean verification report")
    print("=====================================")
    print()
    print("Public words (headline):")
    print(f"  proven clean:    {counts.get('public-proven-clean', 0)}"
          "  (proof reaches no admitted word)")
    print(f"  proven modulo:   {counts.get('public-proven-modulo', 0)}"
          "  (proven, but proof uses an admitted callee)")
    print(f"  admitted:        {counts.get('public-admitted', 0)}"
          "  (effect trusted without proof, @by-axiom/@by-shape)")
    print(f"  private admitted: {len(private_adm)}"
          "  (scaffolding; documentation, uncapped)")
    print(f"  trusted base:    {prim_n} primitives + {rw_n} rewrites"
          "  (proven in their own files, counted separately)")
    print()
    print(f"Admitted public words ({len(public_adm)}):")
    by_file = {}
    for e in public_adm:
        by_file.setdefault(e["file"], []).append(e)
    for f in sorted(by_file):
        print(f"  {f}")
        for e in by_file[f]:
            print(f"    {e['word']}  [{e['id']}, {e['category']}]")
    print()
    if modulo:
        print(f"Proven modulo admitted callees ({len(modulo)}):")
        for r in modulo:
            ids = ", ".join(r.get("ledger_ids") or []) or "?"
            print(f"  {r['word']}  ({r['file']}; depends on {ids})")
        print()
    print(f"Sealing (composition debt): total {total_debt} across "
          f"{len(sealing)} files, {enforced} enforced")
    print("  Debt counts proof steps that unfold a callee body"
          " instead of")
    print("  composing through its contract. Enforced files prove"
          " sealed, debt 0.")
    for path, mode, debt in sealing:
        if debt or mode == "enforced":
            print(f"  {path}: {mode}, debt {debt}")
    clean_audit = [p for p, mode, debt in sealing
                   if mode == "audit" and debt == 0]
    if clean_audit:
        print(f"  audit, debt 0 (not yet enforced): "
              f"{len(clean_audit)} files")
    return 0


if __name__ == "__main__":
    sys.exit(main())
