#!/usr/bin/env python3
"""Per-file sealing selection and contract-debt baselines.

The in-repo config is `sealing.toml` beside this module
(sealed-definitions design D6, task 4.2): one `[[file]]` entry per
gate file, with its mode (`enforced` or `audit`) and its measured
contract-debt baseline. A file in `enforced` mode proves its
default-proved theorems sealed (inferred allowances, design D2/D3)
and its `@by-proof` bodies / proof macros are statically scanned
for sealed unfolding as a clean problem (task 3.4). A file in
`audit` mode proves ambiently and its measured violations are
reported as debt; it enforces only when its audit empties
(task 5.3). There is no declared-exception shortcut (design D8):
moving a file to `enforced` is a config edit reviewed against a
clean audit, and lowering a debt baseline is the visible record
that debt fell.

Debt is the measured audit-violation count for the file's own
run: sealed `Prog` traversals + non-direct callee applications +
model references beyond the statement + static unfolding forms in
the file's own proof bodies/macros, as classified by
`fbm_audit_thm` and the emitter's static scan. `check.py` prints
the count on every run and fails the run when the measured debt
exceeds the recorded baseline, so a debt increase is never
silent. Enforced files record `debt = 0`.

Overrides, for diagnostics and pins only: `FBM_SEALING_ENFORCE=1`
forces enforcement emission for the run's target file whatever
the config says (the stage-2 probe mode; a leaking file then
fails naming the sealed definition it would have peeled), and
`FBM_SEALING_ENFORCE=0` forces audit mode (ambient proving, debt
still measured and still checked against the baseline).
`FBM_SEALING_CONFIG` names an alternate config file; the pins use
it to exercise selection and the debt-increase failure without
touching the real baselines.

A target file with no config entry (a pin, an ad-hoc check) is
audit mode with no baseline: debt is reported, nothing fails on
it. A malformed config is an error naming the entry, never a
silent fall-back to ambient proving.
"""

import os
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO_ROOT = HERE.parent
DEFAULT_CONFIG = HERE / "sealing.toml"

MODES = ("enforced", "audit")


class SealingConfigError(ValueError):
    """Malformed sealing config; the message names the entry."""


def config_path():
    override = os.environ.get("FBM_SEALING_CONFIG")
    return Path(override) if override else DEFAULT_CONFIG


def load(path=None):
    """Parse the config into {resolved_path: {path, mode, debt}}.

    `path` in each entry is repo-relative as written; keys are the
    resolved absolute paths so callers can look up a target file
    however it was spelled on the command line."""
    path = Path(path) if path else config_path()
    try:
        raw = tomllib.loads(path.read_text())
    except OSError as ex:
        raise SealingConfigError(f"sealing config {path}: {ex}")
    except tomllib.TOMLDecodeError as ex:
        raise SealingConfigError(f"sealing config {path}: {ex}")
    # Top-level schema: only `[[file]]` entries. An unrecognized
    # table (`[[files]]`, a stray key) is a config error, never a
    # silent empty config selecting audit mode and dropping the
    # configured enforcement/baselines. An explicitly empty
    # config (no tables, or `file = []`) stays supported.
    unknown = sorted(set(raw) - {"file"})
    if unknown:
        raise SealingConfigError(
            f"sealing config {path}: unrecognized top-level "
            f"table(s) {', '.join(repr(u) for u in unknown)} "
            f"(expected [[file]] entries only)")
    file_entries = raw.get("file", [])
    if not isinstance(file_entries, list):
        raise SealingConfigError(
            f"sealing config {path}: `file` must be a list of "
            f"[[file]] tables, got {type(file_entries).__name__}")
    entries = {}
    for i, entry in enumerate(file_entries):
        where = f"sealing config {path} [[file]] #{i + 1}"
        if not isinstance(entry, dict):
            raise SealingConfigError(f"{where}: not a table")
        rel = entry.get("path")
        mode = entry.get("mode")
        debt = entry.get("debt")
        if not isinstance(rel, str) or not rel:
            raise SealingConfigError(f"{where}: missing `path`")
        where = f"sealing config {path} entry {rel!r}"
        if mode not in MODES:
            raise SealingConfigError(
                f"{where}: mode must be one of {MODES}, got {mode!r}")
        if not isinstance(debt, int) or isinstance(debt, bool) \
                or debt < 0:
            raise SealingConfigError(
                f"{where}: debt must be a non-negative integer, "
                f"got {debt!r}")
        if mode == "enforced" and debt != 0:
            raise SealingConfigError(
                f"{where}: an enforced file records debt = 0 "
                f"(got {debt}); a file with measured debt stays "
                f"in audit mode until its audit empties")
        resolved = (REPO_ROOT / rel).resolve()
        if resolved in entries:
            raise SealingConfigError(
                f"{where}: duplicate entry for {rel!r}")
        entries[resolved] = {"path": rel, "mode": mode, "debt": debt}
    return entries


def selection(target_path, entries=None):
    """(mode, baseline, entry) for one run's target file.

    `target_path` is the prove-file (per-file mode) or the input
    file (whole-program mode), or None for markerless stdin with
    no target. The environment override wins over the config;
    the baseline always comes from the config entry, so forcing
    audit mode on an enforced file still checks its debt."""
    if entries is None:
        entries = load()
    entry = None
    if target_path is not None:
        entry = entries.get(Path(target_path).resolve())
    baseline = entry["debt"] if entry else None
    override = os.environ.get("FBM_SEALING_ENFORCE")
    if override == "1":
        return "enforced", baseline, entry
    if override == "0":
        return "audit", baseline, entry
    if entry is not None:
        return entry["mode"], baseline, entry
    return "audit", None, None
