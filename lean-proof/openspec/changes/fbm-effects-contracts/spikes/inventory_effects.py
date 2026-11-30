#!/usr/bin/env python3
"""Classify every @effect in ff/lib + primitives tests by syntactic shape.

Usage: python3 inventory_effects.py [repo-root]
Prints a per-effect table and a summary. Multi-line /* @effect ... */
comments are handled (range/count carry multi-line @by-proof blocks).
"""
import re, sys
from pathlib import Path

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / "workspace/repos/f-flat-minor"
FILES = sorted(ROOT.glob("ff/lib/**/*.ff")) + sorted(ROOT.glob("ff/lib/**/*.ffp"))
FILES += [ROOT / "ff/__tests__/primitives.test.ffp"]

COMMENT = re.compile(r"/\*(.*?)\*/", re.S)
WORD_DEF = re.compile(r"^([A-Za-z_][\w'!?+-]*)\s*:", re.M)

def strip_notes(text):
    # remove {...} notes inside an @effect body (generate.py does the same)
    out, depth = [], 0
    for ch in text:
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        elif depth == 0:
            out.append(ch)
    return "".join(out)

rows = []
for f in FILES:
    text = f.read_text()
    # word name: the definition whose line the comment follows/precedes.
    # Effects sit on the same line as the def (after `;`) or directly above it.
    for m in COMMENT.finditer(text):
        body = m.group(1).strip()
        if not body.startswith("@effect"):
            continue
        eff = body[len("@effect"):].strip()
        # word: first token of the effect body before ':'
        wm = re.match(r"([A-Za-z_][\w'!?+\-^*/<>=]*)\s*:", eff)
        word = wm.group(1) if wm else "?"
        multiline = "\n" in body
        eff_n = strip_notes(eff)
        # slots only from the contract part, before any @by- escape hatch
        # (the @by-proof Lean code contains [...] lists that are not slots)
        contract = re.split(r"@by-proof|@by-induction|@by-axiom|@assume", eff_n)[0]
        slots = re.findall(r"\[(.*?)\]", contract, re.S)
        slot_outs = []
        for s in slots:
            if "--" in s:
                out = s.split("--", 1)[1].strip()
                if re.fullmatch(r"\.\.\w+", out):
                    slot_outs.append("bare-rest")
                elif out.startswith("..") and len(out.split()) > 1:
                    slot_outs.append("rest+values")
                elif re.fullmatch(r"[A-Za-z_][\w'!?]*", out):
                    slot_outs.append("bare-value")
                elif re.fullmatch(r"[A-Za-z_][\w'!?]* [A-Za-z_][\w'!?]*", out):
                    slot_outs.append("value-app")
                else:
                    slot_outs.append(f"other:{out!r}")
            else:
                slot_outs.append("no-arrow")
        rows.append({
            "file": str(f.relative_to(ROOT)), "word": word,
            "multiline": multiline,
            "requires": "requires" in eff_n, "ensures": "ensures" in eff_n,
            "when": " when " in eff_n or eff_n.startswith("when"),
            "where": "where" in eff_n, "ERROR": "ERROR" in eff_n,
            "by_proof": "@by-proof" in eff_n,
            "by_induction": "@by-induction" in eff_n,
            "by_axiom": "@by-axiom" in eff_n or "@assume" in eff_n,
            "slots": len(slots), "slot_outs": slot_outs,
            "effect": " ".join(eff_n.split()),
        })

print(f"total effects: {len(rows)}")
for k in ["multiline", "requires", "ensures", "when", "where", "ERROR",
          "by_proof", "by_induction", "by_axiom"]:
    print(f"  {k}: {sum(1 for r in rows if r[k])}")
from collections import Counter
print("  slot counts:", dict(Counter(r['slots'] for r in rows)))
print("  slot output forms:", dict(Counter(o for r in rows for o in r['slot_outs'])))
print()
print(f"{'file':38} {'word':14} {'ml':2} req ens whn whr ERR bp bi ba slots outs")
for r in rows:
    print(f"{r['file'][:38]:38} {r['word'][:14]:14} {'M' if r['multiline'] else '.':2} "
          f"{'R' if r['requires'] else '.'} {'E' if r['ensures'] else '.'} "
          f"{'W' if r['when'] else '.'} {'w' if r['where'] else '.'} "
          f"{'!' if r['ERROR'] else '.'} {'P' if r['by_proof'] else '.'} "
          f"{'I' if r['by_induction'] else '.'} {'A' if r['by_axiom'] else '.'} "
          f"{r['slots']:>2}  {','.join(r['slot_outs'])}")
print()
print("=== multi-line effects (full text) ===")
for r in rows:
    if r['multiline']:
        print(f"-- {r['file']} {r['word']}:\n{r['effect']}\n")
print("=== effects with where / ERROR / rest+values output ===")
for r in rows:
    if r['where'] or r['ERROR'] or 'rest+values' in r['slot_outs']:
        print(f"-- {r['file']} {r['word']}: {r['effect']}")
print("=== effects with 3+ slots ===")
for r in rows:
    if r['slots'] >= 3:
        print(f"-- {r['file']} {r['word']}: {r['effect']}")
