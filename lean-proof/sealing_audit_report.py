#!/usr/bin/env python3
"""Aggregate sealing-audit JSONL records into a markdown report.

    FBM_SEALING_AUDIT_OUT=/tmp/audit.jsonl \
        FF_SHELL_TRACE=0 prove --exec "../shell/ff-prove.sh" <gate files>
    python3 sealing_audit_report.py /tmp/audit.jsonl > report.md

Records come from check.py, which measures contract debt on
every run (see Fbm/Prover.lean `fbm_audit_thm` and emitter.py
`_audit_lines`); this report is the per-theorem detail behind
the per-file `# sealing-debt:` gate line, with each file's mode
and recorded baseline from sealing.toml. A theorem "leaks"
when its proof term traverses a public Prog definition without
applying that word's effect theorem, applies an effect theorem
for a word it does not directly call, references a model
definition/equation lemma beyond its statement, or its proof
body statically unfolds a sealed definition. Simp lemmas consumed
are reported separately: they size the future default ruleset,
they are not by themselves contract leakage.
"""

import collections
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sealing_config


def main():
    raw = [json.loads(l) for l in Path(sys.argv[1]).read_text().splitlines()
           if l.strip()]
    # A retry appends records rather than replacing them; keep the
    # last record per declaration so a rerun corrects the report.
    last = {}
    for r in raw:
        key = (r.get("file"), r.get("theorem"), r.get("word"),
               r.get("kind"))
        last[key] = r
    records = list(last.values())
    rejected = [r for r in records if r.get("tap_verdict") == "failed"]
    proven = [r for r in records
              if r["kind"] == "proven" and r.get("tap_verdict") != "failed"]
    static_only = [r for r in records if r["kind"] == "static-only"]

    def leaks(r):
        return bool(r.get("sealed_prog") or r.get("non_direct_callee")
                    or r.get("model_refs") or r.get("static"))

    leaking = [r for r in proven if leaks(r)]
    # File identity is the resolved path, matching
    # sealing_config.selection(): an ad-hoc /tmp/pi.ffp must not
    # inherit ff/lib/math/pi.ffp's mode/baseline by basename, and
    # same-basename files are separate rows. The basename is a
    # display label only.
    def file_key(r):
        return Path(r["file"]).resolve()

    by_file = collections.defaultdict(list)
    for r in proven:
        by_file[file_key(r)].append(r)
    rejected_files = {file_key(r) for r in rejected}
    clean_files = [f.name for f, rs in sorted(by_file.items())
                   if not any(leaks(r) for r in rs)
                   and f not in rejected_files]
    top_prog = collections.Counter(
        p for r in proven for p in r.get("sealed_prog", []))
    top_callee = collections.Counter(
        p for r in proven for p in r.get("non_direct_callee", []))
    top_simp = collections.Counter(
        p for r in proven for p in r.get("simp_lemmas", []))
    static_hits = [(r["file"], r["word"], h)
                   for r in records for h in r.get("static", [])]

    out = []
    out.append("# Sealing audit baseline")
    out.append("")
    out.append(f"- Theorems audited: {len(proven)} proven "
               f"across {len(by_file)} files")
    out.append(f"- Closure-rejected (checker verdict failed, excluded "
               f"from proven and clean-file counts): {len(rejected)}")
    out.append(f"- Leaking theorems: {len(leaking)} "
               f"({len(proven) - len(leaking)} clean)")
    out.append(f"- Clean files (enforceable with no exceptions): "
               f"{len(clean_files)}/{len(by_file)}"
               + (f" — {', '.join(clean_files)}" if clean_files else ""))
    out.append(f"- Sealed Prog traversals: {sum(top_prog.values())} "
               f"({len(top_prog)} distinct definitions)")
    out.append(f"- Non-direct callee applications: "
               f"{sum(top_callee.values())} ({len(top_callee)} distinct)")
    out.append(f"- Model/equation references beyond statement: "
               f"{sum(len(r.get('model_refs', [])) for r in proven)}")
    out.append(f"- Static unfolding forms in proof bodies: "
               f"{len(static_hits)}")
    out.append(f"- Distinct simp lemmas consumed: {len(top_simp)}")
    out.append("")
    out.append("## Per-file debt")
    out.append("")
    out.append("| file | mode | debt | baseline | theorems | leaking | "
               "sealed Prog | non-direct | model refs | static |")
    out.append("|---|---|---|---|---|---|---|---|---|---|")
    try:
        # load() keys are already resolved absolute paths.
        config = sealing_config.load()
    except sealing_config.SealingConfigError:
        config = {}
    all_by_file = collections.defaultdict(list)
    for r in records:
        all_by_file[file_key(r)].append(r)
    for f in sorted(set(by_file) | set(all_by_file)):
        rs = by_file.get(f, [])
        entry = config.get(f, {})
        debt = sum(
            len(r.get("sealed_prog", []))
            + len(r.get("non_direct_callee", []))
            + len(r.get("model_refs", []))
            + len(r.get("static", []))
            for r in all_by_file.get(f, []))
        out.append(
            f"| {f.name} | {entry.get('mode', '?')} | {debt} | "
            f"{entry.get('debt', '?')} | {len(rs)} | "
            f"{sum(1 for r in rs if leaks(r))} | "
            f"{sum(len(r.get('sealed_prog', [])) for r in rs)} | "
            f"{sum(len(r.get('non_direct_callee', [])) for r in rs)} | "
            f"{sum(len(r.get('model_refs', [])) for r in rs)} | "
            f"{sum(len(r.get('static', [])) for r in all_by_file.get(f, []))} |")
    out.append("")
    out.append("## Most-traversed sealed definitions")
    out.append("")
    for name, n in top_prog.most_common(25):
        out.append(f"- `{name}`: {n}")
    out.append("")
    out.append("## Most-applied non-direct callee theorems")
    out.append("")
    for name, n in top_callee.most_common(25):
        out.append(f"- `{name}`: {n}")
    out.append("")
    out.append("## Leaking theorems")
    out.append("")
    for r in leaking:
        bits = []
        if r.get("sealed_prog"):
            bits.append("unfolds " + ", ".join(r["sealed_prog"]))
        if r.get("non_direct_callee"):
            bits.append("applies " + ", ".join(r["non_direct_callee"]))
        if r.get("model_refs"):
            bits.append("model refs " + ", ".join(r["model_refs"]))
        if r.get("static"):
            bits.append("static " + ", ".join(
                f"{h['form']} {h['name']}" for h in r["static"]))
        out.append(f"- `{Path(r['file']).name}` `{r['word']}`: "
                   + "; ".join(bits))
    if static_only:
        out.append("")
        out.append("## Static findings in proof macros")
        out.append("")
        for r in static_only:
            for h in r["static"]:
                out.append(f"- `{Path(r['file']).name}` macro "
                           f"`{r['word']}`: {h['form']} {h['name']}")
    out.append("")
    out.append("## Simp lemmas consumed (default-ruleset sizing)")
    out.append("")
    for name, n in top_simp.most_common(40):
        out.append(f"- `{name}`: {n}")
    print("\n".join(out))


if __name__ == "__main__":
    main()
