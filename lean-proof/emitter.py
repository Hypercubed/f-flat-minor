#!/usr/bin/env python3
"""The new minimal emitter (alongside-checker plan, Task 1.1).

Parses `@effect` annotations + definitions from flat ff text and emits
Lean `fbm_effect` declarations plus compositional `Prog` definitions --
the same CLI and output contract as the old generator (file arg / --stdin,
Lean on stdout, `N theorem(s) emitted, M problem(s)` on stderr) so
check.py can drive it unchanged.

The difference from the old generator is the division of labour. This file
only parses and translates: it never simulates a program, never routes
by word name, shape, or flag, and never searches for a proof. Every
quotation slot becomes a GENERIC body hypothesis -- `forall` over the
frame and queue, with the slot's declared inputs on top -- and Lean's
unifier derives the dispatch stack at each eval point (the (B) rule,
ported into Fbm/Prover.lean). A word either emits with zero framework
knowledge about it, or it is a clean problem (never a silent park).

Scope: plain/stack effects, single-`?` cond effects with `ensures`,
loop-plain `requires` + verbatim `@by-proof`, branch/between/compose
(two quot slots), and computed-flag (two single-value slots). `where`
+ `eval`, 3+-`eval`, IO, and `requires`-on-`?` expand during migration.
"""

import argparse
import os
import re
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
import sealing_config
_LEAN_IMPORT_RE = re.compile(r"^[ \t]*import[ \t]+([^\s]+)", re.M)

# ---------------------------------------------------------------------------
# Expression translator (effect expressions -> Lean). Pure translation:
# tokenize, Pratt-parse, emit. `%`/`&` are Fbm operators (tmod/land),
# `!=`/`==` become propositions, comparisons coerce to 0/1 in outputs.
# ---------------------------------------------------------------------------

class ExprError(Exception):
    """An effect expression the translator cannot handle."""


_EXPR_TOKEN_RE = re.compile(r"""
    \s*(?:
      (?P<num>\d+)
    | (?P<ident>[A-Za-z_][A-Za-z0-9_']*)
    | (?P<hash>\#[A-Za-z_][A-Za-z0-9_']*)
    | (?P<op>!=|==|<=|>=|&&&|\|\|\||\^\^\^|<<<|>>>|~~~|<<|>>|\+|-|/|\*|%|&|<|=|>|\||∧|∨|¬|~|\^|⊕)
    | (?P<lpar>\()
    | (?P<rpar>\))
    | (?P<comma>,)
    | (?P<rest>\.\.[A-Za-z_][A-Za-z0-9_']*)
    | (?P<dot>\.)
    | (?P<lfloor>⌊)
    | (?P<rfloor0>⌋₀)
    | (?P<rfloor>⌋)
    )""", re.VERBOSE)

_BINPREC = {"^": 80, "*": 70, "/": 70, "%": 70, "&": 70, "&&&": 70,
            "<<": 70, "<<<": 70, ">>": 70, ">>>": 70,
            "+": 65, "-": 65, "⊕": 65, "^^^": 65, "|": 60, "|||": 60,
            "<": 50, "=": 50, ">": 50, "<=": 50, ">=": 50,
            "!=": 50, "==": 50,
            "∧": 35, "∨": 30}

_CMP_OPS = {"=", "==", "!=", "<", "<=", ">", ">="}

_FBM_SPECS = {"gcd": ("Fbm.gcd", 2),
              "lcm": ("Fbm.lcm", 2),
              "sqrt": ("Fbm.sqrt", 1),
              "exp": ("Fbm.exp", 1),
              "cosh": ("Fbm.cosh", 1),
              "sinh": ("Fbm.sinh", 1),
              "atan": ("Fbm.atan", 1),
              "atanh": ("Fbm.atanh", 1),
              "ln": ("Fbm.ln", 1),
              "log10": ("Fbm.log10", 1),
              "log2": ("Fbm.log2", 1),
              "cbrt": ("Fbm.cbrt", 1),
              "pi": ("Fbm.pi", 0),
              "tetration": ("Fbm.tetration", 2),
              "pentation": ("Fbm.pentation", 2),
              "buckF": ("Fbm.buckF", 2),
              "mathlibAck": ("Fbm.mathlibAck", 2),
              "ack": ("Fbm.ack", 2)}


def _tokenize_expr(s):
    toks = []
    i = 0
    while i < len(s):
        while i < len(s) and s[i].isspace():
            i += 1
        if i >= len(s):
            break
        if s[i] == "[":
            depth = 0
            j = i
            while j < len(s):
                if s[j] == "[":
                    depth += 1
                elif s[j] == "]":
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            if depth != 0:
                raise ExprError(f"unclosed '[' in {s!r}")
            toks.append(("quot", s[i:j + 1]))
            i = j + 1
            continue
        m = _EXPR_TOKEN_RE.match(s, i)
        if not m or m.end() == i:
            raise ExprError(f"cannot parse {s!r} at {s[i:]!r}")
        i = m.end()
        toks.append((m.lastgroup, m.group(m.lastgroup)))
    return toks


def _parse_expr(s):
    """Pratt parser: atoms, calls, parens, unary - / ¬ / ~, binary ops,
    if-then-else. AST: ("num"/"var", text), ("call", name, [args]),
    ("neg"/"not"/"lnot", e), ("bin", op, l, r), ("if", c, t, e),
    ("restlen", name), ("tonat", name), ("floorn", e)."""
    toks = _tokenize_expr(s)
    pos = [0]

    def peek():
        return toks[pos[0]] if pos[0] < len(toks) else (None, None)

    def next_tok():
        t = peek()
        pos[0] += 1
        return t

    def parse(min_prec):
        kind, val = next_tok()
        if kind == "num":
            left = ("num", val)
        elif kind == "rest":
            left = ("rest", val[2:])
        elif kind == "quot":
            left = ("quot", val)
        elif kind == "hash":
            left = ("restlen", val[1:])
        elif kind == "ident":
            if val == "if":
                cond = parse(0)
                k2, v2 = next_tok()
                if k2 != "ident" or v2 != "then":
                    raise ExprError(f"expected 'then' in {s!r}")
                t = parse(0)
                k3, v3 = next_tok()
                if k3 != "ident" or v3 != "else":
                    raise ExprError(f"expected 'else' in {s!r}")
                e = parse(0)
                left = ("if", cond, t, e)
            elif peek() == ("lpar", "("):
                next_tok()
                args = []
                if peek() != ("rpar", ")"):
                    args.append(parse(0))
                    while peek() == ("comma", ","):
                        next_tok()
                        args.append(parse(0))
                k2, v2 = next_tok()
                if k2 != "rpar":
                    raise ExprError(f"expected ')' in {s!r}")
                left = ("call", val, args)
            else:
                left = ("var", val)
                if peek() == ("dot", "."):
                    next_tok()
                    k2, v2 = next_tok()
                    if k2 == "ident" and v2 == "toNat":
                        left = ("tonat", val)
                    else:
                        if k2 != "ident" or v2 != "length":
                            raise ExprError(f"unsupported field access in {s!r}")
                        left = ("restlen", val)
        elif kind == "op" and val == "-":
            left = ("neg", parse(80))
        elif kind == "op" and val == "¬":
            left = ("not", parse(80))
        elif kind == "op" and val in ("~", "~~~"):
            left = ("lnot", parse(80))
        elif kind == "op" and val == "|":
            inner = parse(61)
            k2, v2 = next_tok()
            if k2 != "op" or v2 != "|":
                raise ExprError(f"expected closing '|' in {s!r}")
            left = ("abs", inner)
        elif kind == "lfloor":
            inner = parse(0)
            k2, v2 = next_tok()
            if k2 == "rfloor":
                raise ExprError(
                    "bare ⌊...⌋ without the ₀ subscript is not an effect spelling: "
                    "write ⌊...⌋₀ for the toward-zero truncation")
            if k2 != "rfloor0":
                raise ExprError(f"expected '⌋₀' in {s!r}")
            left = ("floorn", inner)
        elif kind == "lpar":
            left = parse(0)
            k2, v2 = next_tok()
            if k2 != "rpar":
                raise ExprError(f"expected ')' in {s!r}")
        else:
            raise ExprError(f"unexpected {val!r} in {s!r}")
        while True:
            kind, val = peek()
            if kind != "op" or val not in _BINPREC:
                break
            prec = _BINPREC[val]
            if prec < min_prec:
                break
            next_tok()
            right = parse(prec + 1)
            left = ("bin", val, left, right)
        return left

    ast = parse(0)
    if pos[0] != len(toks):
        raise ExprError(f"trailing tokens in {s!r}")
    return ast


def _emit_expr(ast, rest_name=None, in_floor=False, slot_lookup=None, rest_names=None):
    kind = ast[0]
    if kind == "num":
        return ast[1]
    if kind == "var":
        if ast[1] in _FBM_SPECS and _FBM_SPECS[ast[1]][1] == 0:
            return f"({_FBM_SPECS[ast[1]][0]})"
        return ast[1]
    if kind == "rest":
        raise ExprError(f"rest ..{ast[1]} can only be passed as a sequence argument")
    if kind == "quot":
        raise ExprError(f"quotation {ast[1]!r} can only be passed as a fold operator argument")
    if kind == "restlen":
        return f"({ast[1]}.length : Int)"
    if kind == "tonat":
        return f"({ast[1]}.toNat)"
    if kind == "floorn":
        return f"⌊{_emit_expr(ast[1], rest_name=rest_name, in_floor=True, slot_lookup=slot_lookup, rest_names=rest_names)}⌋₀"
    if kind == "abs":
        return f"|{_emit_expr(ast[1], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)}|"
    if kind == "call":
        if ast[1] in ("sum", "product"):
            if len(ast[2]) != 1 or ast[2][0][0] != "rest":
                raise ExprError(
                    f"{ast[1]}(...) takes a single rest argument like ..R")
            xs_name = ast[2][0][1]
            if rest_names is not None and xs_name not in rest_names:
                raise ExprError(f"unknown rest ..{xs_name} in {ast[1]}(...)")
            lean_fn = "List.sum" if ast[1] == "sum" else "List.prod"
            return f"({lean_fn} {xs_name})"
        if ast[1] in ("reverse", "headOf", "tailOf"):
            if len(ast[2]) != 1 or ast[2][0][0] != "rest":
                raise ExprError(
                    f"{ast[1]}(...) takes a single rest argument like ..R")
            xs_name = ast[2][0][1]
            if rest_names is not None and xs_name not in rest_names:
                raise ExprError(f"unknown rest ..{xs_name} in {ast[1]}(...)")
            if ast[1] == "reverse":
                return f"((List.reverse {xs_name}) ++ [])"
            if ast[1] == "headOf":
                return f"(Fbm.seqHead {xs_name})"
            return f"((Fbm.seqTail {xs_name}) ++ [])"
        if ast[1] in ("foldr", "foldl", "reduce", "reduceL", "map", "filter"):
            want = 3 if ast[1] in ("foldr", "foldl") else 2
            if len(ast[2]) != want:
                raise ExprError(
                    f"{ast[1]}(...) takes {want} arguments, got {len(ast[2])}")
            q_arg, xs_arg = ast[2][0], ast[2][1]
            if q_arg[0] != "quot":
                raise ExprError(
                    f"{ast[1]}(...) first argument must be a quotation like [A B -- C]")
            q_body = slot_lookup(q_arg[1]) if slot_lookup is not None else None
            if q_body is None:
                raise ExprError(
                    f"fold quotation {q_arg[1]!r} does not match any input quotation slot")
            if xs_arg[0] != "rest":
                raise ExprError(
                    f"{ast[1]}(...) second argument must be a rest like ..R")
            xs_name = xs_arg[1]
            if rest_names is not None and xs_name not in rest_names:
                raise ExprError(f"unknown rest ..{xs_name} in {ast[1]}(...)")
            fold_fn = {
                "foldr": "Fbm.foldrFn",
                "foldl": "Fbm.foldlFn",
                "reduce": "Fbm.reduceFn",
                "reduceL": "Fbm.reduceLFn",
                "map": "Fbm.mapFn",
                "filter": "Fbm.filterFn",
            }[ast[1]]
            if want == 2:
                if ast[1] in ("map", "filter"):
                    # List-valued: splice like reverse(..R) so a bare
                    # output `== map([A -- B],..A)` is the whole stack,
                    # not a singleton containing the list.
                    return f"(({fold_fn} {q_body} defs {xs_name}) ++ [])"
                return f"({fold_fn} {q_body} defs {xs_name})"
            z_lean = _emit_expr(ast[2][2], rest_name=rest_name, in_floor=in_floor,
                                slot_lookup=slot_lookup, rest_names=rest_names)
            return f"({fold_fn} {q_body} defs {xs_name} ({z_lean}))"
        if ast[1] == "iterates":
            if len(ast[2]) != 3:
                raise ExprError(f"iterates(F,N,A) takes exactly 3 arguments, got {len(ast[2])}")
            f_ast, n_ast, a_ast = ast[2]
            f_lean = _emit_expr(f_ast, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)
            if n_ast[0] == "tonat":
                n_lean = f"{n_ast[1]}.toNat"
            else:
                n_raw = _emit_expr(n_ast, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)
                n_lean = f"{n_raw}.toNat"
            a_lean = _emit_expr(a_ast, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)
            rn = rest_name or "rest"
            return f"SpecHist2 {f_lean} {n_lean} {a_lean} {rn}"
        if not ast[2]:
            if ast[1] in _FBM_SPECS and _FBM_SPECS[ast[1]][1] == 0:
                return f"({_FBM_SPECS[ast[1]][0]})"
            return ast[1]
        if ast[1] in _FBM_SPECS:
            target, want = _FBM_SPECS[ast[1]]
            if len(ast[2]) != want:
                raise ExprError(
                    f"{ast[1]} takes exactly {want} argument(s), "
                    f"got {len(ast[2])}")
            if ast[1] == "sqrt" and not in_floor:
                raise ExprError(
                    "bare sqrt(...) without an enclosing ⌊...⌋₀: "
                    "wrap in ⌊...⌋₀ or document exact-root intent")
            return (f"({target} "
                    + " ".join(f"({_emit_expr(a, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)})"
                                 for a in ast[2]) + ")")
        if ast[1] in ("isqrt", "fsqrt"):
            raise ExprError(
                f"{ast[1]}(...) is not an effect spelling: "
                "write ⌊sqrt(...)⌋₀ for the integer root")
        if ast[1] in ("igcd",):
            raise ExprError(
                "igcd(...) is not an effect spelling: "
                "write gcd(...) for the spec helper")
        if ast[1] in ("floor",):
            raise ExprError(
                "floor(...) is not an effect spelling: "
                "write ⌊...⌋₀ for the truncated form")
        return ast[1] + " " + " ".join(f"({_emit_expr(a, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)})" for a in ast[2])
    if kind == "neg":
        return f"(-{_emit_expr(ast[1], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)})"
    if kind == "not":
        return f"(¬ {_emit_expr(ast[1], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)})"
    if kind == "lnot":
        return f"(lnot ({_emit_expr(ast[1], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)}))"
    if kind == "if":
        return (f"(if {_emit_expr(ast[1], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)} then {_emit_expr(ast[2], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)} "
                f"else {_emit_expr(ast[3], rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)})")
    if kind == "bin":
        op, l, r = ast[1], ast[2], ast[3]
        le = _emit_expr(l, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)
        re_ = _emit_expr(r, rest_name=rest_name, in_floor=in_floor, slot_lookup=slot_lookup, rest_names=rest_names)
        if op == "%":
            return f"(tmod ({le}) ({re_}))"
        if op == "/":
            if not in_floor:
                raise ExprError(
                    "unfloored real division: wrap `/` in ⌊...⌋₀ to state truncation")
            return f"((Int.cast ({le})) / (Int.cast ({re_})))"
        if op in ("&", "&&&"):
            return f"(land ({le}) ({re_}))"
        if op == "!=":
            return f"({le} ≠ {re_})"
        if op == "==":
            return f"({le} = {re_})"
        if op in ("|", "|||"):
            return f"(lor ({le}) ({re_}))"
        if op in ("⊕", "^^^"):
            return f"(xor ({le}) ({re_}))"
        if op == "^":
            if r[0] == "num":
                return f"({le} ^ {re_})"
            return f"({le} ^ ({re_}).toNat)"
        if op in ("<<", "<<<"):
            return f"(shl ({le}) ({re_}))"
        if op in (">>", ">>>"):
            return f"(shr ({le}) ({re_}))"
        return f"({le} {op} {re_})"
    raise ExprError(f"bad AST node {ast!r}")


def translate_expr(s, coerce_cmp=False, rest_name=None, in_floor=False,
                   slot_lookup=None, rest_names=None):
    """Translate an effect expression to Lean. When `coerce_cmp` is
    True (whole output elements), a top-level comparison becomes
    `(if <cond> then 1 else 0)`."""
    ast = _parse_expr(s)
    lean = _emit_expr(ast, rest_name=rest_name, in_floor=in_floor,
                      slot_lookup=slot_lookup, rest_names=rest_names)
    if coerce_cmp and ast[0] == "bin" and ast[1] in _CMP_OPS:
        return f"(if {lean} then 1 else 0)"
    return lean


_NEGATE_OP = {"!=": "==", "==": "!=", "<": ">=", "<=": ">",
              ">": "<=", ">=": "<"}


def _negate_ast(ast):
    kind = ast[0]
    if kind == "bin" and ast[1] in _NEGATE_OP:
        new_op = _NEGATE_OP[ast[1]]
        l, r = ast[2], ast[3]
        if new_op == ">":
            return ("bin", "<", r, l)
        if new_op == ">=":
            return ("bin", "<=", r, l)
        return ("bin", new_op, l, r)
    if kind == "not":
        return ast[1]
    return ("not", ast)


def negate_cond(cond):
    """Negate a `when` condition, for the `else ERROR` error case."""
    return _emit_expr(_negate_ast(_parse_expr(cond)))

# ---------------------------------------------------------------------------
# Effect parsing. Pure translation: comments -> effects + @lean blocks,
# `name: body ;` -> token lists, `@effect` text -> (ins, outs, cond,
# where, else_error). No routing, no word knowledge.
# ---------------------------------------------------------------------------

PRIMS = {
    "nop": "Tok.nop", "clr": "Tok.clr",
    "dup": "Tok.dup", "swap": "Tok.swap", "drop": "Tok.drop",
    "q<": "Tok.qpush", "q>": "Tok.qpull",
    "+": "Tok.add", "-": "Tok.sub", "*": "Tok.mul",
    "%": "Tok.mod", "&": "Tok.land", "depth": "Tok.depth",
    "/": "Tok.div",
    "<": "Tok.lt", "=": "Tok.eq", ">": "Tok.gt",
    "|": "Tok.lor", "~": "Tok.lnot", "^": "Tok.pow",
    "putc": "Tok.putc", "putn": "Tok.putn", ".": "Tok.print",
    "exit": "Tok.exit", "rand": "Tok.rand", "clock": "Tok.clock",
    "getc": "Tok.getc",
    "<<": "Tok.shl", ">>": "Tok.shr",
    "eval": "Tok.eval", "?": "Tok.cond", "cons": "Tok.cons",
}

IO_PRIMS = {"putc", "putn", ".", "exit", "rand", "clock", "getc"}

# Prelude effect declarations (primitives-prelude,
# verified-rewrite-optimizations): files loaded implicitly as a
# prelude for every check. Assumed there (trusted base, counted
# separately per file), proven when the file itself is the
# check target. primitives.ff is effect-only (Tok vocabulary);
# rewrites.ff states TS optimizer peephole rules as synthetic
# private words whose effect theorems register as rewrite
# candidates in every sealed allowance.
PRIMITIVES_PATH = (REPO_ROOT / "ff" / "lib" / "primitives.ff").resolve()
REWRITES_PATH = (REPO_ROOT / "ff" / "lib" / "rewrites.ff").resolve()
PRELUDE_PATHS = (PRIMITIVES_PATH, REWRITES_PATH)

# `attribute [-simp] Order.lt_two_iff` insulates every generated file from
# simp-set pollution via the Mathlib import chain in Fbm.Arith: importing
# Trigonometric.Arctan activates Order.lt_two_iff (`x < 2 <-> x <= 1`, needs
# SuccAddOrder, newly provided for Int) in fbm_verify's bare `simp_all`,
# rewriting `< 2` to `<= 1` and breaking log.ffp #97 (ilb). The erasure must
# be same-module (an `attribute` in Fbm.Arith does not take effect in
# importing files, verified); in green it never fires, so this is a no-op
# there. See mathlib-import design.md for the full diagnosis.
LEAN_HEADER = "import Fbm.Prover\nimport Fbm.Arith\nimport Fbm.EffectMacro\nopen scoped Fbm\nattribute [-simp] Order.lt_two_iff"

# Line before the first emitted effect declaration; check.py counts from it.
DECLARATIONS_MARKER = "-- @ff-effect-declarations"

# Calls returning a Stack (list splice) in @effect outputs.
KNOWN_LIST_FUNCS = {"intRange", "SpecIter", "SpecHist2", "iterates"}


def lean_name(word):
    # Name for a word's Lean definitions (Prog def, effect lemma, ...).
    # A primitive (a key of PRIMS, the language's Tok vocabulary) is
    # named after its Tok, because the macro identifies primitives by
    # that name (e.g. `cond` for `?`, `print` for `.`). PRIMS is the
    # language's core vocabulary, which the emitter needs anyway to
    # generate Prog bodies — reusing it here adds no lib knowledge.
    # Every other word (a defined lib word) goes through a generic,
    # injective sanitiser, so no word list is consulted for the lib.
    if word in PRIMS:
        return PRIMS[word][len("Tok."):]
    # Generic, injective sanitisation to a valid Lean identifier:
    #   * ASCII alphanumerics and ' pass through unchanged
    #   * _ is doubled (__) so the encoding stays reversible, EXCEPT a
    #     leading _ is encoded as _x5f: the ff preprocessor mangles any
    #     token starting with `__` (imported private token, prefix
    #     `__<path>_<hash>__`), so a sanitised name must never start
    #     with `__` — otherwise every @by-proof reference to that
    #     word's effect is rewritten to a module-qualified name that
    #     does not exist (range/count broke on exactly this).
    #   * every other character is encoded byte-wise as _xHH per
    #     UTF-8 byte (so _xHH is always exactly two hex digits)
    # The encoding is reversible (scan for __ and _xHH, with a leading
    # _x5f read as _), hence injective: distinct defined words always
    # produce distinct Lean names.
    out = []
    for i, ch in enumerate(word):
        if ch.isascii() and (ch.isalnum() or ch == "'"):
            out.append(ch)
        elif ch == "_":
            out.append("_x5f" if i == 0 else "__")
        else:
            for b in ch.encode("utf-8"):
                out.append("_x%02x" % b)
    name = "".join(out)
    if not name or not (name[0].isalpha() or name[0] == "_"):
        name = "w_" + name
    return name


def _rest(tok):
    return "..." if tok in ("…", "...") else tok


def _strip_brace_note(text):
    out = []
    i = 0
    while True:
        j = text.find("{", i)
        if j < 0:
            out.append(text[i:])
            break
        k = text.find("}", j + 1)
        if k < 0:
            raise ValueError(f"unclosed '{{' in @effect: {text!r}")
        out.append(text[i:j])
        i = k + 1
    cleaned = "".join(out)
    if "}" in cleaned:
        raise ValueError(f"stray '}}' in @effect: {text!r}")
    return cleaned


def _split_bracketed(text):
    """Split on whitespace, keeping `[...]` groups, `(...)` calls,
    and `⌊...⌋₀` floors as single tokens (depth-counted, so nested
    quotations, literals, and spaced expressions stay one token).
    Paren depth is tracked alongside `[`/`]` and `⌊`/`⌋` so fold calls
    like `foldr([A B -- C], ..A, Z)` remain one output element.
    A floor may start a token or sit mid-token (`2*⌊sqrt(N>>2)⌋₀`);
    either way the `⌊...⌋₀` span is kept whole, including spaces
    inside it, and arithmetic following a leading floor (e.g.
    `⌊sqrt(X)⌋₀^2`) stays in the same token — there is no special
    leading-floor branch; the general branch handles it.
    (Floor-awareness added 2026-12-02: opaque spec effects write
    floors with spaced expressions, e.g. `⌊10^N * atan(U/V)⌋₀`
    — without it the split broke them at the spaces.)"""
    def _bracket_end(j):
        depth = 0
        k = j
        while k < n:
            if text[k] == "[":
                depth += 1
            elif text[k] == "]":
                depth -= 1
                if depth == 0:
                    break
            k += 1
        if depth != 0:
            raise ValueError(f"unclosed '[' in: {text!r}")
        return k + 1

    def _floor_end(j):
        depth = 0
        k = j
        while k < n:
            if text[k] == "⌊":
                depth += 1
            elif text[k] == "⌋":
                depth -= 1
                if depth == 0:
                    break
            k += 1
        if depth != 0:
            raise ValueError(f"unclosed '⌊' in: {text!r}")
        end = k + 1
        if end < n and text[end] == "₀":
            end += 1
        return end

    def _quote_end(j):
        k = j + 1
        while k < n:
            if text[k] == "\\" and k + 1 < n:
                k += 2
                continue
            if text[k] == "'":
                return k + 1
            k += 1
        return k

    out = []
    i, n = 0, len(text)
    while i < n:
        while i < n and text[i].isspace():
            i += 1
        if i >= n:
            break
        if text[i] == "[":
            end = _bracket_end(i)
            out.append(text[i:end])
            i = end
        else:
            j = i
            paren_depth = 0
            while j < n:
                ch = text[j]
                if paren_depth == 0 and (ch.isspace() or ch == "["):
                    break
                if ch == "'":
                    # An apostrophe only starts a quoted literal at a
                    # literal boundary: at the start of the token being
                    # scanned, or after a non-identifier character.
                    # After an identifier character (alphanumeric, `_`,
                    # or `'`) it is part of the identifier (e.g. `id'`),
                    # not a quote -- otherwise `id'` would swallow the
                    # rest of the token.
                    if j == i or not (text[j - 1].isalnum()
                                      or text[j - 1] in "_'"):
                        j = _quote_end(j)
                    else:
                        j += 1
                elif ch == "(":
                    paren_depth += 1
                    j += 1
                elif ch == ")":
                    if paren_depth == 0:
                        raise ValueError(f"unmatched ')' in: {text!r}")
                    paren_depth -= 1
                    j += 1
                elif ch == "[":
                    j = _bracket_end(j)
                elif ch == "⌊":
                    j = _floor_end(j)
                else:
                    j += 1
            if paren_depth != 0:
                raise ValueError(f"unclosed '(' in: {text!r}")
            out.append(text[i:j])
            i = j
    return out

def _literal_inner_tokens(tok):
    inner = tok[1:-1].strip()
    out = []
    for t in _split_bracketed(inner):
        if re.fullmatch(r"-?\d+", t):
            out.append(int(t))
        else:
            out.append(t)
    return out


def _parse_quot_slot(elem):
    """Parse a bracketed quotation element. Returns:
    ("ptr", in_side, out_side) for `[..r vals -- ..s]` / `[..r vals -- ..r outs]`;
    ("ptr_val", in_side, value) for `[..r vals -- B]`;
    ("ptr_short", left, right) for `[A -- C]` (shorthand for
    `[..R A -- ..R C]`, expanded by parse_effect using the effect's rest);
    ("var", name) for `[B]`;
    ("cons_out", a, b) for `[a B]`;
    ("fun", x, f) for `[X -- F X]`;
    None when not bracketed; ("bad", inner) when unrecognised."""
    if not (elem.startswith("[") and elem.endswith("]")):
        return None
    inner = elem[1:-1].strip()
    # Sequence-value slot `[..EXPR]` (Design A): a quotation whose
    # evaluation pushes the list EXPR (a rest, or a model expression
    # like `map([A -- B], ..A)` / `reverse(..E)`). Checked before the
    # `--` split, which the nested operator quotation would break.
    if re.match(r"\.\.[A-Za-z_][A-Za-z0-9_']*\s*\(", inner):
        return ("seq", inner[2:].strip())
    if "--" in inner:
        left, right = inner.split("--", 1)
        left, right = left.strip(), right.strip()
        if re.fullmatch(r"[A-Z][A-Za-z0-9_]*", right):
            # A single-value right side with a rest on the left
            # (`[..R A -- B]`) is ptr_val. With no rest on the left
            # (`[A -- C]`) it is the shorthand for `[..R A -- ..R C]`.
            left_first = left.split()[0] if left.split() else ""
            if not re.fullmatch(r"\.\.[A-Za-z_][A-Za-z0-9_']*", left_first):
                return ("ptr_short", left, right)
            return ("ptr_val", left, right)
        mfun = re.fullmatch(r"([A-Za-z_][A-Za-z0-9_']*)\s+([A-Za-z_][A-Za-z0-9_']*)", right)
        if mfun and mfun.group(2) == left.strip() and re.fullmatch(
                r"[A-Za-z_][A-Za-z0-9_']*", left.strip()):
            return ("fun", left.strip(), mfun.group(1))
        return ("ptr", left, right)
    parts = inner.split()
    if len(parts) == 1:
        r = _quot_rest_name(parts[0])
        if r is not None:
            return ("list", r)
        return ("var", parts[0])
    if len(parts) == 2:
        # Sequence patterns: `[H ..T]` (head value + tail sequence)
        # and `[..H T]` (init sequence + last value), input side.
        r1 = _quot_rest_name(parts[1])
        if r1 is not None:
            return ("seq_head", parts[0], r1)
        r0 = _quot_rest_name(parts[0])
        if r0 is not None:
            return ("seq_last", r0, parts[1])
        return ("cons_out", parts[0], parts[1])
    return ("bad", inner)


def _expand_quot_shorthand(elem, rest_name):
    """Expand a quotation shorthand `[A -- C]` to `[..R A -- ..R C]`
    using the effect's rest name. Returns the element unchanged when
    it is not a shorthand."""
    s = _parse_quot_slot(elem)
    if s is None or s[0] != "ptr_short":
        return elem
    return f"[..{rest_name} {s[1]} -- ..{rest_name} {s[2]}]"


def parse_effect(text, word=None):
    """'a b c rot == c b a' -> (['a','b','c'], ['c','b','a'], None, None, False).
    `requires`/`ensures` are aliases for `when`/`where`. A trailing
    ` when <cond>` is the condition; ` where <prop>` follows it; a
    trailing ` else ERROR` on the condition marks the error case."""
    text = _strip_brace_note(text)
    text = re.sub(r"\brequires\b", "when", text)
    text = re.sub(r"\bensures\b", "where", text)
    # Grammar gate (W3): clause order is canonical -- `when` must
    # precede `where`. A `where` before a `when` is a clean problem,
    # not a silent reordering.
    wi = text.find(" where ")
    hi = text.find(" when ")
    if wi >= 0 and hi >= 0 and wi < hi:
        raise ValueError("@effect clause order: `when` must precede `where`")
    if "==" not in text:
        raise ValueError(f"@effect needs '==': {text!r}")
    left, right = text.split("==", 1)
    if " where " in right:
        right, where_text = right.split(" where ", 1)
        where_text = where_text.strip()
    else:
        where_text = None
    if " when " in right:
        right, cond = right.split(" when ", 1)
        cond = cond.strip()
    else:
        cond = None
    else_error = False
    if cond is not None:
        m = re.search(r"\s+else\s+ERROR\s*$", cond)
        if m:
            else_error = True
            cond = cond[:m.start()].strip()
            if not cond:
                raise ValueError("@effect needs a condition before 'else ERROR'")
    ins = [_rest(t) for t in _split_bracketed(left)]
    outs = [_rest(t) for t in _split_bracketed(right)]
    if word is not None and ins and ins[-1] == word:
        ins = ins[:-1]
    elif ins and ins[-1] in ("--", "++"):
        ins = ins[:-1]
    # Quotation shorthand: `[A -- C]` == `[..R A -- ..R C]`. Expand
    # using the effect's rest name (first named rest in the inputs,
    # else in the outputs, else the anonymous `rest`).
    rest_name = None
    for e in ins + outs:
        r = _quot_rest_name(e)
        if r is not None:
            rest_name = r
            break
    if rest_name is None:
        rest_name = "rest"
    ins = [_expand_quot_shorthand(e, rest_name) for e in ins]
    outs = [_expand_quot_shorthand(e, rest_name) for e in outs]
    return ins, outs, cond, where_text, else_error


def _effect_vars(elems):
    seen = []
    for e in elems:
        for m in re.finditer(r"[A-Za-z_][A-Za-z0-9_]*", e):
            v = m.group(0)
            if e[m.end():].lstrip().startswith("("):
                continue
            if m.start() > 0 and e[m.start() - 1] == ".":
                continue
            if v not in ("ERROR", "hw", "rest", "hguard", "if", "then", "else") and v not in seen:
                seen.append(v)
    return seen


def parse_where_clauses(text):
    """'n = rest.length ∧ m = a+b' -> [('n', 'rest.length'), ('m', 'a+b')].
    Only equations `var = expr` are supported. The `∧` separator is
    split at paren depth 0 only: an equation's right-hand side may
    contain `∧` inside an `if` (between_?s `if ((LO < N) ∧ (N < HI))`)."""
    out = []
    parts = []
    depth = 0
    cur = []
    for ch in text:
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        if ch == "∧" and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    parts.append("".join(cur))
    for part in parts:
        part = part.strip()
        if not part:
            raise ValueError("empty conjunct in where clause")
        m = re.split(r"(?<![=!<>])=(?![=])", part, maxsplit=1)
        if len(m) != 2:
            raise ValueError(
                f"where clause must be equations var = expr; {part!r} is not "
                f"an equation (inequalities are not supported yet)")
        lhs, rhs = m[0].strip(), m[1].strip()
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", lhs):
            raise ValueError(
                f"where left-hand side must be a variable; {lhs!r} is not one")
        if not rhs:
            raise ValueError(f"where equation for {lhs!r} has no right-hand side")
        out.append((lhs, rhs))
    return out


_FORBIDDEN_LEAN_RE = re.compile(
    r"\b(sorry|admit|axiom|sorryAx|SorryAx|native_decide|ofReduceBool|"
    r"axiomOfChoice|skipKernelTC)\b")


def _lean_raw_string_end(text, i):
    """End index (exclusive) of the raw string starting at i ('r#"...'),
    or -1 when unterminated. Handles the hash count."""
    j = i + 1
    while j < len(text) and text[j] == "#":
        j += 1
    if j >= len(text) or text[j] != '"':
        return -1
    hashes = j - i - 1
    term = '"' + "#" * hashes
    k = text.find(term, j + 1)
    if k < 0:
        return len(text)
    return k + len(term)


def _lean_strip_comments(text):
    """Blank out Lean comments (nesting block comments and line
    comments), preserving newlines and string/char literals, so a
    forbidden-token scan sees code only. Doc comments are comments."""
    out = []
    i = 0
    n = len(text)
    while i < n:
        c = text[i]
        if c == "r" and i + 1 < n and text[i + 1] == "#":
            end = _lean_raw_string_end(text, i)
            if end > i:
                out.append(text[i:end])
                i = end
                continue
        if c == '"':
            j = i + 1
            while j < n:
                if text[j] == '\\':
                    j += 2
                    continue
                if text[j] == '"':
                    j += 1
                    break
                j += 1
            out.append(text[i:j])
            i = j
            continue
        if text.startswith("/-", i):
            depth = 1
            j = i + 2
            while j < n and depth > 0:
                if text.startswith("/-", j):
                    depth += 1
                    j += 2
                elif text.startswith("-/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            end = j
            for k in range(i, end):
                out.append("\n" if text[k] == "\n" else " ")
            i = end
            continue
        if text.startswith("--", i):
            j = i
            while j < n and text[j] != "\n":
                j += 1
            for k in range(i, j):
                out.append(" ")
            i = j
            continue
        out.append(c)
        i += 1
    return "".join(out)


def _strip_outer_parens(s):
    while len(s) >= 2 and s[0] == "(" and s[-1] == ")":
        s = s[1:-1]
    return s


def _manifestly_unsat_source(text):
    """Cheap manifestly-unsatisfiable requires classes on the effect
    source text. Returns the reason, or None. Internal parentheses are
    preserved so grouped operands compare as written."""
    t = text.strip()
    if _strip_outer_parens(t) in ("False", "false"):
        return "the condition is False"
    flat = t.replace(" ", "")
    if "∧" in flat or "∨" in flat:
        return None
    lit_eq = flat.split("==")
    if len(lit_eq) == 2:
        l0 = _strip_outer_parens(lit_eq[0])
        l1 = _strip_outer_parens(lit_eq[1])
        if l0.isdigit() and l1.isdigit() and l0 != l1:
            return "contradictory literal equality"
    lit_eq2 = flat.split("=")
    if len(lit_eq2) == 2:
        l0 = _strip_outer_parens(lit_eq2[0])
        l1 = _strip_outer_parens(lit_eq2[1])
        if l0.isdigit() and l1.isdigit() and l0 != l1:
            return "contradictory literal equality"
    for sep in ("!=", "≠"):
        parts = flat.split(sep)
        if len(parts) == 2 and parts[0] == parts[1]:
            return "self-disequality"
    for sep in ("<", ">"):
        parts = flat.split(sep)
        if len(parts) == 2 and parts[0] == parts[1]:
            return "strict self comparison"
    return None


# Named RHS hypotheses (Option C1, rhs-hypotheses change):
# `requires hname : <Lean prop>` binds `hname` in the proof context
# (emitted as a trailing `with` binder after the slot contracts, so
# the proposition may reference `hbody*`, slot bodies/codes, rests,
# input variables, and `defs`). Unnamed `requires` keeps the macro
# `hw` hypothesis. Bound objects are nameable in requires/ensures
# Lean text; sequence/constructed-quotation outputs expose the
# allocated code/body as the reserved stable names `out_code` /
# `out_body` (later outputs numbered from 1). Referencing an
# unbound reserved name is a clean problem, never silent universal
# quantification (the model-function trap must not repeat here).
_NAMED_HYP_RE = re.compile(
    r"^(h[A-Za-z0-9][A-Za-z0-9_']*)\s*:\s*(.+)$", re.S)
_RESERVED_BOUND_RE = re.compile(
    r"^(?:hbody\w*|hlookup\w*|hself_\w+|out_body\d*|out_code\d*|"
    r"Qseq\d+|seqBody\d+|lit\d+|self_\w+|[A-Z]_body|body|"
    r"R0|qq0)$")
_INTERNAL_BOUND_RE = re.compile(
    r"^(?:lit\d+|self_\w+|hlookupLit\d+|hlookup\w+Lit\d+|"
    r"hself_\w+)$")
_KNOWN_LEAN_HEADS = {
    "Spec", "SpecExact", "SpecErr", "SpecIO", "SpecExit", "Stack",
    "List", "Tok", "Int", "Nat", "Defs", "True", "False", "IOAction",
    "Fbm", "Oracle", "In", "Exists", "And", "Or", "Not",
}


def _split_requires(cond):
    """Split a requires condition into (unnamed texts, named hyps).

    Several `requires` clauses may appear; each segment is either an
    unnamed condition (today's `hw` form) or `hname : <Lean prop>`.
    The words `requires`/`when`/`ensures`/`where` are reserved in
    clause text, as they already are for clause splitting."""
    unnamed, named = [], []
    for seg in re.split(r"\s+(?:requires|when)\s+", cond.strip()):
        seg = seg.strip()
        if not seg:
            continue
        m = _NAMED_HYP_RE.match(seg)
        if m:
            named.append((m.group(1), m.group(2).strip()))
        else:
            unnamed.append(seg)
    return unnamed, named


def _clause_idents(text):
    """Identifier heads referenced in raw Lean clause text (dotted
    names contribute their head and full form; binder-introduced
    names are not distinguished -- validation only rejects reserved
    or effect-variable-shaped names, which authors do not bind)."""
    out = []
    for m in re.finditer(r"[A-Za-z_][A-Za-z0-9_']*(?:\.[A-Za-z_][A-Za-z0-9_']*)*",
                         text):
        out.append(m.group(0))
        if "." in m.group(0):
            out.append(m.group(0).split(".")[0])
    return out


def _clause_free_idents(text):
    """Free identifier heads in raw Lean clause text, scope-aware:
    names bound by a `∀`/`∃`/`fun` binder are local only inside
    that binder's scope (to the closing paren of the enclosing
    group, or end of text at top level), so a free occurrence of
    the same name outside the scope is still reported. Binder
    types contribute their own free idents (earlier binders in
    the same binder list are in scope there). Consecutive
    separate binders (`∀ (R0 : Stack) (qq0 : Stack), ...`) and
    grouped binders (`∀ (R0 qq0 : Stack), ...`) both bind."""
    refs = []
    # scope stack: (names, paren depth at which scope opened)
    scopes = []
    depth = 0
    i, n = 0, len(text)
    ident_re = re.compile(
        r"[A-Za-z_][A-Za-z0-9_']*(?:\.[A-Za-z_][A-Za-z0-9_']*)*")

    def bound(name):
        return any(name in names for names, _ in scopes)

    def add_ref(name):
        if not bound(name.split(".")[0]):
            refs.append(name)
            if "." in name:
                refs.append(name.split(".")[0])

    while i < n:
        c = text[i]
        if c in "([{":
            depth += 1
            i += 1
            continue
        if c in ")]}":
            depth -= 1
            scopes = [(names, d) for names, d in scopes if d <= depth]
            i += 1
            continue
        m = ident_re.match(text, i)
        if c in "∀∃" or (m and m.group(0) == "fun"
                         and not bound("fun")):
            is_fun = c not in "∀∃"
            j = i + (3 if is_fun else 1)
            # Parse binder list up to top-level `,` (∀/∃) or `=>`.
            names = []
            d = 0
            seg_start = j
            while j < n:
                cj = text[j]
                if cj in "([{":
                    d += 1
                elif cj in ")]}":
                    if d == 0:
                        break
                    d -= 1
                elif d == 0 and (cj == "," and not is_fun):
                    break
                elif d == 0 and is_fun and text.startswith("=>", j):
                    break
                j += 1
            seg = text[seg_start:j]
            # Binder names: idents before `:` in each parenthesized
            # group, or bare idents in an unbracketed list; type
            # idents (after `:`) are free refs modulo earlier names.
            earlier = set()
            for gm in re.finditer(r"\(([^()]*)\)|([^()]+)", seg):
                grp = gm.group(1) if gm.group(1) is not None \
                    else gm.group(2)
                if ":" in grp:
                    lhs, rhs = grp.split(":", 1)
                    for t in ident_re.findall(rhs):
                        if t.split(".")[0] not in earlier:
                            add_ref(t)
                    grp_names = [t for t in ident_re.findall(lhs)
                                 if "." not in t]
                else:
                    grp_names = [t for t in ident_re.findall(grp)
                                 if "." not in t]
                names.extend(grp_names)
                earlier.update(grp_names)
            scopes.append((set(names), depth))
            i = j + (2 if is_fun and text.startswith("=>", j) else 1)
            continue
        if m:
            add_ref(m.group(0))
            i = m.end()
            continue
        i += 1
    return refs


def _check_lean_safe(body, where):
    m = _FORBIDDEN_LEAN_RE.search(_lean_strip_comments(body))
    if m:
        raise ValueError(
            f"{where} contains forbidden token {m.group(1)!r} "
            f"(no sorry / admit / axiom / sorryAx / native_decide in verbatim Lean)")


# Capability flags (effect-capability-flags): `+CONS` / `+IO` /
# `+QUEUE` on the RHS of the `@effect` picture, immediately after
# the output stack and before any `requires`/`ensures` clause:
# `@effect unit: A == [ A ] +CONS requires ...`. The LHS is the
# stack picture; a flag is a property of the transition, so it
# sits with `requires`/`ensures` on the RHS. The earlier LHS
# placement (immediately after the `word:` prefix) is rejected
# with a placement error. `+CONS` is implemented: the
# postcondition states defs extension (`∃ extra, d' = defs ++
# extra`) instead of equality, and callers cascade the flag.
# `+IO` is implemented as declaration + cascade (primitives-
# prelude): the IO primitives declare it in ff/lib/primitives.ff
# and callers cascade it; statement kinds (macro io/exit/exact
# flags) are unchanged, and a proved defined word using an IO
# primitive is still refused while the trace is not modeled.
# `+QUEUE` (net queue growth) is specified with the same
# syntax/cascade shape but not yet implemented, so it is
# rejected here rather than ignored.
_CAPABILITY_FLAGS = ("CONS", "IO", "QUEUE")
_CAPABILITY_FLAG_RE = re.compile(r"^\+([A-Z]+)(?:\s+|$)")
_CAPABILITY_TOKEN_RE = re.compile(r"(?<!\S)\+([A-Z]+)(?=\s|$)")


def _validate_capability_flag(flag, word, caps):
    if flag not in _CAPABILITY_FLAGS:
        raise ValueError(
            f"unknown capability flag +{flag} on @effect {word} "
            f"(known: +CONS, +IO, +QUEUE)")
    if flag in caps:
        raise ValueError(
            f"duplicate capability flag +{flag} on @effect {word}")
    if flag == "QUEUE":
        raise ValueError(
            f"+{flag} on @effect {word} is specified "
            f"(effect-capability-flags) but not yet implemented; "
            f"only +CONS and +IO are implemented")


def _parse_capability_flags(core, word):
    """Split RHS `+FLAG` capability flags off an `@effect` core
    (picture + optional requires/ensures, proof and @ruleset
    clauses already removed). Flags sit immediately after the
    output picture: `inputs == outputs +CONS requires ...`.
    Returns `(caps, core_without_flags)`. A flag on the LHS of
    `==`, inside the output picture, or after a
    requires/ensures clause is a placement ValueError; unknown,
    duplicated, or not-yet-implemented flags are ValueErrors."""
    if "==" not in core:
        # parse_effect reports the missing ==; still reject a
        # leading flag here so the placement error wins.
        m = _CAPABILITY_TOKEN_RE.search(core)
        if m:
            raise ValueError(
                f"capability flag +{m.group(1)} on @effect {word} "
                f"sits on the RHS, after the output picture: "
                f"`@effect {word}: inputs == outputs "
                f"+{m.group(1)} requires ...`")
        return (), core
    left, right = core.split("==", 1)
    m = _CAPABILITY_TOKEN_RE.search(left)
    if m:
        raise ValueError(
            f"capability flag +{m.group(1)} on @effect {word} "
            f"sits on the RHS, after the output picture, not on "
            f"the LHS: `@effect {word}: inputs == outputs "
            f"+{m.group(1)} requires ...`")
    # The output picture ends at the first top-level
    # requires/ensures keyword.
    kw_at = None
    depth = 0
    for km in re.finditer(r"\[|\]|\{|\b(?:requires|ensures)\b", right):
        tok = km.group(0)
        if tok == "[":
            depth += 1
        elif tok == "]":
            depth -= 1
        elif depth == 0:
            kw_at = km.start()
            break
    if kw_at is None:
        picture, tail = right, ""
    else:
        picture, tail = right[:kw_at], right[kw_at:]
    caps = []
    picture = picture.rstrip()
    while True:
        m = re.search(r"(?:^|\s)\+([A-Z]+)$", picture)
        if not m:
            break
        caps.append(m.group(1))
        picture = picture[:m.start()].rstrip()
    caps.reverse()
    seen = []
    for flag in caps:
        _validate_capability_flag(flag, word, seen)
        seen.append(flag)
    m = _CAPABILITY_TOKEN_RE.search(picture)
    if m:
        raise ValueError(
            f"capability flag +{m.group(1)} on @effect {word} "
            f"sits immediately after the output picture, before "
            f"any requires/ensures clause: `@effect {word}: "
            f"inputs == outputs +{m.group(1)} requires ...`")
    m = _CAPABILITY_TOKEN_RE.search(tail)
    if m and m.group(1) in _CAPABILITY_FLAGS:
        raise ValueError(
            f"capability flag +{m.group(1)} on @effect {word} "
            f"sits immediately after the output picture, before "
            f"any requires/ensures clause: `@effect {word}: "
            f"inputs == outputs +{m.group(1)} requires ...`")
    if not caps:
        return (), core
    cleaned = left.rstrip() + " == " + picture.strip()
    if tail:
        cleaned += " " + tail.strip()
    return tuple(caps), cleaned


def _split_proof_clauses(body):
    """Split trailing `@by-proof` / `@by-induction` / `@by-axiom` /
    `@by-shape` off an `@effect` body. Returns
    `(core, by_proof, by_induction, assume, by_shape)`. At most one clause.
    `@by-shape` is a shape-only axiom: it is NOT folded into `assume`
    (the emitter generates a bare declaration for it). The `@assume`
    spelling is eliminated (private-effect policy): every `@assume`
    clause is rejected here naming `@by-axiom` as the only
    full-statement admission spelling."""
    marks = [(m.start(), m.end(), m.group(1))
             for m in re.finditer(r"\s@(by-proof|by-induction|assume|by-axiom|by-shape)\b", body)]
    if not marks:
        return body, None, None, None, None
    for _s, _e, kind in marks:
        if kind == "assume":
            raise ValueError(
                "@assume is eliminated: @by-axiom \"<justification>\" is "
                "the only full-statement admission spelling")
    marks.sort()
    core = body[:marks[0][0]].strip()
    clauses = {}
    for i, (s, e, kind) in enumerate(marks):
        nxt = marks[i + 1][0] if i + 1 < len(marks) else len(body)
        text = body[e:nxt].strip()
        if not text:
            raise ValueError(f"@{kind} clause has no body")
        if kind in clauses:
            raise ValueError(f"duplicate @{kind} clause")
        clauses[kind] = text
    if len(clauses) > 1:
        raise ValueError("at most one of @by-proof / @by-induction / @by-axiom / @by-shape per @effect")
    by_proof = clauses.get("by-proof")
    by_ind = clauses.get("by-induction")
    by_axiom = clauses.get("by-axiom")
    by_shape = clauses.get("by-shape")
    assume = by_axiom
    if by_proof is not None:
        by_proof = re.sub(r"\s*\n\s*", " ", by_proof)
    if by_ind is not None:
        by_ind = re.sub(r"\s*\n\s*", " ", by_ind)
    if assume is not None:
        assume = re.sub(r"\s*\n\s*", " ", assume)
    if by_shape is not None:
        by_shape = re.sub(r"\s*\n\s*", " ", by_shape)
    if by_proof is not None:
        _check_lean_safe(by_proof, "@by-proof clause")
    if by_ind is not None:
        _check_lean_safe(by_ind, "@by-induction clause")
    if assume is not None:
        _check_lean_safe(assume, "@by-axiom clause")
    if by_shape is not None:
        _check_lean_safe(by_shape, "@by-shape clause")
    if not core:
        raise ValueError("@effect has no effect before @by-proof / @by-induction / @by-axiom / @by-shape")
    return core, by_proof, by_ind, assume, by_shape


# `@ruleset NAME` clauses (sealed-definitions design D2/D4, stage
# 2): trailing clauses of an `@effect`/`@snapshot` core, after the
# picture/requires/ensures and before the proof clause, any number
# per annotation. A ruleset name is a Lean identifier (the
# declaration beside its lemmas is `fbm_ruleset NAME [...]` in a
# sidecar or `@lean` block); resolution to lemmas happens in
# `generate`, where the declaration registry is known. There is no
# `@unfolding` clause (design D8): it is rejected wherever it
# appears in an annotation, never parsed as an exception.
_RULESET_NAME = r"[A-Za-z_][A-Za-z0-9_'.]*"
_UNFOLDING_RE = re.compile(r"(?<![A-Za-z0-9_'])@unfolding\b")
_RULESET_CLAUSE_RE = re.compile(r"(?<![A-Za-z0-9_'])@ruleset\b")


def _parse_ruleset_tail(text, where):
    """Split trailing `@ruleset NAME ...` clauses off an annotation
    core. Returns `(core, [names])`; malformed placement (anything
    but `@ruleset NAME` clauses in the tail, a missing name, a
    duplicate) is a ValueError naming the annotation."""
    m = _RULESET_CLAUSE_RE.search(text)
    if not m:
        return text, []
    core = text[:m.start()].strip()
    tail = text[m.start():].strip()
    names = []
    pos = 0
    while pos < len(tail):
        mm = re.match(rf"@ruleset\s+({_RULESET_NAME})\s*", tail[pos:])
        if not mm:
            raise ValueError(
                f"{where}: malformed @ruleset placement near "
                f"{tail[pos:pos + 24]!r}; @ruleset NAME clauses are "
                f"trailing, after the picture/requires/ensures and "
                f"before the proof clause")
        if mm.group(1) in names:
            raise ValueError(
                f"{where}: duplicate @ruleset {mm.group(1)} clause")
        names.append(mm.group(1))
        pos += mm.end()
    return core, names


# One identifier rule for proof-macro names, shared by definition
# scanning (in @lean blocks) and @by-proof reference resolution, so
# every definable name is referenceable and vice versa. Apostrophes
# are included -- Lean identifiers allow primes (proof'), as the
# expression tokenizer's ident rule already does; dots allow
# namespaced names.
_PROOF_NAME_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_'.]*")

# A proof macro is a parameterless tactic macro in an @lean block
# whose body wraps the verbatim proof text in fbm_unscoped:
#   macro "NAME" : tactic => `(tactic| fbm_unscoped ( ...body... ))
# Recognized at line start (allowing leading whitespace) so ordinary
# macro definitions pass through as ordinary @lean content. Discovery
# scans a masked copy of the block (comments and strings blanked, see
# _mask_lean_noncode) so a commented-out or quoted example definition
# is not registered -- it must not trigger unused/duplicate errors or
# poison a live macro of the same name.
_PROOF_MACRO_RE = re.compile(
    r"^[ \t]*macro\s+\"([A-Za-z_][A-Za-z0-9_'.]*)\"\s*:\s*tactic\s*=>\s*"
    r"`\(tactic\|\s*fbm_unscoped\s*\(",
    re.M)

_RAW_STRING_RE = re.compile(r'r(#+)"')
_CHAR_LITERAL_RE = re.compile(r"'(?:\\.|[^'\\])'")


def _mask_lean_noncode(text):
    """Blank out Lean comments and raw strings in `text`, preserving
    length and newlines so offsets and line numbers are unchanged.
    Handles `--` line comments, nested `/- -/` block comments (doc
    comments included), and raw strings `r#"..."#`. Ordinary strings
    and char literals are tracked (so comment markers inside them
    don't start a comment) but left intact: a definition inside an
    ordinary string would need escaped quotes, which the discovery
    regex does not match, while blanking strings would erase the
    quoted name of a live macro definition. Only used to keep
    proof-macro discovery from registering commented/quoted example
    definitions; the pasted @lean text itself is untouched."""
    out = list(text)
    i, n = 0, len(text)

    def blank(start, end):
        for j in range(start, min(end, n)):
            if out[j] != "\n":
                out[j] = " "

    while i < n:
        if text.startswith("--", i):
            end = text.find("\n", i)
            end = n if end < 0 else end
            blank(i, end)
            i = end
        elif text.startswith("/-", i):
            depth, j = 1, i + 2
            while j < n and depth:
                if text.startswith("/-", j):
                    depth += 1
                    j += 2
                elif text.startswith("-/", j):
                    depth -= 1
                    j += 2
                else:
                    j += 1
            blank(i, j)
            i = j
        elif text[i] == '"':
            j = i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                elif text[j] == '"':
                    j += 1
                    break
                else:
                    j += 1
            i = j
        elif (m := _RAW_STRING_RE.match(text, i)) and (
                i == 0 or not (text[i - 1].isalnum() or text[i - 1] in "_'")):
            closer = '"' + m.group(1)
            end = text.find(closer, m.end())
            end = n if end < 0 else end + len(closer)
            blank(i, end)
            i = end
        elif text[i] == "'" and (
                i == 0 or not (text[i - 1].isalnum() or text[i - 1] in "_'")) \
                and (m := _CHAR_LITERAL_RE.match(text, i)):
            i = m.end()
        else:
            i += 1
    return "".join(out)


def _proof_macro_defs(lean_body):
    """Yield `(name, offset)` for each live proof-macro definition in
    an @lean block body, ignoring matches inside comments/strings."""
    masked = _mask_lean_noncode(lean_body)
    for mm in _PROOF_MACRO_RE.finditer(masked):
        yield mm.group(1), mm.start()


def extract_effects(text):
    """Strip ordinary /* */ comments, keeping @effect bodies.
    Returns (effects_list, lean_blocks, removed_proof_blocks,
    rejected_lean_macros, text_without_comments); each effects_list
    entry is `(line, body, offset)` and each lean_blocks entry is
    `(line, body, offset)`, so the caller can attribute annotations
    and @lean blocks to a source file via the boundary marks. Each
    removed_proof_blocks entry is `(line, name, offset)` for a
    surviving `/* @proof NAME ... */` block: @proof blocks are
    removed in favour of proof macros, and the caller reports each
    one as an error. Each rejected_lean_macros entry is
    `(line, name, offset)` for a proof macro defined in an @lean
    block rejected for a forbidden token: the block's text is
    discarded, so the caller poisons the name to keep references
    from falling through to literal tactic text."""
    effects_list = []
    lean_blocks = []
    removed_proof_blocks = []
    rejected_lean_macros = []
    snapshots = []
    snapshot_problems = []
    for m in re.finditer(r"/\*(.*?)\*/", text, flags=re.S):
        body = m.group(1).strip()
        if body.startswith("@effect"):
            line = text.count("\n", 0, m.start()) + 1
            effects_list.append((line, body[len("@effect"):].strip(),
                                 m.start()))
        elif body.startswith("@lean"):
            line = text.count("\n", 0, m.start()) + 1
            lean_body = body[len("@lean"):].strip()
            try:
                _check_lean_safe(lean_body, f"@lean block (line {line})")
            except ValueError as ex:
                lean_blocks.append((line, f"-- ERROR: {ex}", m.start()))
                for macro_name, _off in _proof_macro_defs(lean_body):
                    rejected_lean_macros.append(
                        (line, macro_name, m.start()))
                continue
            lean_blocks.append((line, lean_body, m.start()))
        elif body.startswith("@snapshot"):
            # Mid-body assertions keep their offset so they can be
            # attributed to a definition body position before the
            # comment is stripped like any other.
            line = text.count("\n", 0, m.start()) + 1
            try:
                snapshots.append(parse_snapshot(
                    body[len("@snapshot"):].strip(), line, m.start()))
            except ValueError as ex:
                snapshot_problems.append((m.start(), line, str(ex)))
        elif body.startswith("@proof"):
            line = text.count("\n", 0, m.start()) + 1
            pm = re.match(r"@proof(?:\s+(\S+))?(?:\s+.*)?$", body, re.S)
            pname = pm.group(1) if pm else None
            if pname and not _PROOF_NAME_RE.fullmatch(pname):
                pname = None
            removed_proof_blocks.append((line, pname, m.start()))
    text2 = re.sub(r"/\*(.*?)\*/", " ", text, flags=re.S)
    return (effects_list, lean_blocks, removed_proof_blocks,
            rejected_lean_macros, snapshots, snapshot_problems, text2)



# ---------------------------------------------------------------------------
# Snapshots (snapshot change, tasks 2.1-2.3): `@snapshot` comments inside
# a definition body are mid-body assertions / proof cut points. Extraction
# happens with the other annotations, before ordinary comment stripping,
# and each snapshot keeps its offset in the flattened text so it can be
# attributed to a definition and a position in that definition's token
# tree. The grammar (design D2) is
#   @snapshot picture [| queue-picture] [ensures proposition]
#             [decreases expression] [@ruleset NAME ...] [proof-clause]
# in fixed clause order, with `where` accepted as the `ensures` alias
# (the emitter's existing normalization, confirmed in task 1.2) and no
# `@unfolding` clause. `@ruleset NAME` clauses (sealed-definitions
# stage 2) cover the segment ending at the snapshot; unknown names
# are clean problems in `generate`, where the declaration registry
# is known.
# ---------------------------------------------------------------------------

_SNAPSHOT_NAME_RE = re.compile(r"([A-Za-z_][A-Za-z0-9_-]*):(?=\s|$)")
_SNAPSHOT_CLAUSE_RE = re.compile(
    r"(?<![A-Za-z0-9_'])(ensures|where|decreases)(?![A-Za-z0-9_'])")
_SNAPSHOT_RESERVED = {"defs", "qq", "hw", "rest", "tail", "o"}


class Snapshot:
    """One parsed `@snapshot` assertion, attributed to a definition
    body position. `placement` is ("top", token_index) for a
    straight-line snapshot between top-level body tokens, or
    ("arm", quot_token_index, inner_index, unit) for a snapshot inside
    a quotation literal immediately executed by `?`/`eval` (unit is
    "cond"/"eval"). Unsupported placements never reach this class:
    they are clean problems during attribution."""

    def __init__(self, line, offset, body):
        self.line = line
        self.offset = offset
        self.body = body
        self.word = None
        self.label = None          # position "1", "2", ...
        self.picture = []          # stack picture elements, bottom-to-top
        self.queue = None          # queue picture elements, or None
        self.ensures = None        # proposition text, or None
        self.decreases = None      # measure expression text, or None
        self.rulesets = []         # @ruleset NAME clauses, in order
        self.clause_kind = None    # by-proof/by-induction/by-axiom/by-shape
        self.clause = None         # clause payload text
        self.clause_macro = False  # by-proof payload is a proof macro
        self.placement = None
        self.owner = None          # defining file segment path
        self.witnesses = []        # primed names introduced here

    def describe(self):
        return f"@snapshot {self.label}"


def _snapshot_clause_split(body):
    """Split a snapshot body into (core, clause_kind, clause_payload).
    Reuses the `@effect` proof-clause rules (at most one clause,
    payload required, forbidden Lean tokens rejected)."""
    core, by_proof, by_ind, assume, by_shape = _split_proof_clauses(body)
    if by_proof is not None:
        return core, "by-proof", by_proof
    if by_ind is not None:
        return core, "by-induction", by_ind
    if assume is not None:
        return core, "by-axiom", assume
    if by_shape is not None:
        return core, "by-shape", by_shape
    return core, None, None


def parse_snapshot(body, line, offset):
    """Parse one `@snapshot` body (the text after `@snapshot`).
    Raises ValueError with a clean-problem message on malformed or
    out-of-order clauses. Name/bound/placement validation happens
    later, once the snapshot is attributed to a definition."""
    snap = Snapshot(line, offset, body)
    text = body.strip()
    if not text:
        raise ValueError("@snapshot has no assertion")
    if _UNFOLDING_RE.search(text):
        raise ValueError(
            "@snapshot has no @unfolding clause (sealed-definitions "
            "design D8); contract debt is measured by the audit, "
            "and @ruleset NAME widens simplification only")
    # Snapshot names were removed 2026-12-20 (benefit too thin);
    # a `name:` prefix is a clean problem, not silently accepted.
    # A picture element cannot contain a colon, so this is
    # unambiguous.
    m = _SNAPSHOT_NAME_RE.match(text)
    if m:
        raise ValueError(
            f"@snapshot name {m.group(1)!r}: snapshot names were "
            "removed; drop the `name:` prefix (segments are "
            "attributed by position)")
    # Proof clause last; @ruleset clauses sit before it.
    core, snap.clause_kind, snap.clause = _snapshot_clause_split(text)
    if snap.clause is not None and _RULESET_CLAUSE_RE.search(snap.clause):
        raise ValueError(
            "@snapshot @ruleset clauses sit before the proof clause: "
            "picture, ensures, decreases, @ruleset, proof clause")
    # @ruleset clauses: grammar position is after decreases, before
    # the proof clause; an ensures/decreases keyword in the tail is
    # out of order, anything else malformed is named by the shared
    # tail parser.
    rm = _RULESET_CLAUSE_RE.search(core)
    if rm and _SNAPSHOT_CLAUSE_RE.search(core[rm.start():]):
        raise ValueError(
            "@snapshot clause order: picture, ensures, decreases, "
            "@ruleset, proof clause")
    core, snap.rulesets = _parse_ruleset_tail(core, "@snapshot")
    # ensures / decreases in fixed order. The first ensures/where
    # keyword opens the ensures proposition; a decreases keyword
    # after it opens the measure. A decreases before any ensures is
    # the measure with no ensures. A second ensures/where after the
    # measure, or a second decreases, is out of order.
    ensures_text = None
    decreases_text = None
    picture_text = core
    marks = [(mm.start(), mm.end(), mm.group(1))
             for mm in _SNAPSHOT_CLAUSE_RE.finditer(core)]
    # Keywords inside [...] quotation elements or (...) groups are
    # not clause keywords.
    depth_marks = []
    for start, end, kw in marks:
        prefix = core[:start]
        if prefix.count("[") - prefix.count("]") > 0:
            continue
        if prefix.count("(") - prefix.count(")") > 0:
            continue
        depth_marks.append((start, end, kw))
    marks = depth_marks
    if marks:
        first_start, first_end, first_kw = marks[0]
        picture_text = core[:first_start].strip()
        rest = core[first_end:]
        rest_marks = [(s - first_end, e - first_end, kw)
                      for s, e, kw in marks[1:]]
        if first_kw in ("ensures", "where"):
            dec = [mk for mk in rest_marks if mk[2] == "decreases"]
            ens2 = [mk for mk in rest_marks if mk[2] in ("ensures", "where")]
            if ens2:
                raise ValueError(
                    "@snapshot has more than one ensures clause")
            if len(dec) > 1:
                raise ValueError(
                    "@snapshot has more than one decreases clause")
            if dec:
                ensures_text = rest[:dec[0][0]].strip()
                decreases_text = rest[dec[0][1]:].strip()
            else:
                ensures_text = rest.strip()
        else:  # decreases first: no ensures may follow
            if any(kw in ("ensures", "where") for _s, _e, kw in rest_marks):
                raise ValueError(
                    "@snapshot clause order: ensures must precede "
                    "decreases")
            if len(rest_marks) > 0:
                raise ValueError(
                    "@snapshot has more than one decreases clause")
            decreases_text = rest.strip()
    if ensures_text is not None:
        if not ensures_text:
            raise ValueError("@snapshot ensures clause has no proposition")
        snap.ensures = ensures_text
    if decreases_text is not None:
        if not decreases_text:
            raise ValueError("@snapshot decreases clause has no measure")
        snap.decreases = decreases_text
    # Picture and optional queue picture, split at a standalone `|`
    # outside brackets/parens. `|` inside an expression (A|B, or a
    # spaced lor in a parenthesised element) is not the separator.
    queue_text = None
    depth = 0
    for i, ch in enumerate(picture_text):
        if ch in "[(":
            depth += 1
        elif ch in "])":
            depth -= 1
        elif ch == "|" and depth == 0:
            before = picture_text[:i]
            after = picture_text[i + 1:]
            if (not before or before[-1].isspace()) and \
                    (not after or after[0].isspace()):
                queue_text = after.strip()
                picture_text = before.strip()
                break
    try:
        snap.picture = [_rest(t) for t in _split_bracketed(picture_text)] \
            if picture_text else []
        snap.queue = [_rest(t) for t in _split_bracketed(queue_text)] \
            if queue_text else ([] if queue_text is not None else None)
    except ValueError as ex:
        raise ValueError(f"@snapshot picture: {ex}")
    if queue_text is not None and not snap.queue:
        raise ValueError("@snapshot queue picture after `|` is empty")
    if not snap.picture and snap.queue is None and snap.ensures is None:
        raise ValueError(
            "@snapshot needs a stack picture (write `...` for the "
            "framed rest alone)")
    for elem in snap.picture + (snap.queue or []):
        if elem == "==":
            raise ValueError(
                "@snapshot picture carries no `==` and no word name; "
                "it is a claim about the stack at that point")
        if elem == "ERROR":
            raise ValueError(
                "@snapshot picture cannot assert ERROR; the error "
                "case belongs to the @effect")
    return snap


def _mask_comments(text):
    """Blank every /* */ comment to spaces, preserving length and
    newlines, so offsets in the masked text are offsets in the
    original. Definition/token positions are read from the masked
    text; snapshot offsets (from the original) land in the blanks."""
    out = list(text)
    for m in re.finditer(r"/\*(.*?)\*/", text, flags=re.S):
        for i in range(m.start(), m.end()):
            if out[i] != "\n":
                out[i] = " "
    return "".join(out)


def _split_bracketed_offsets(text):
    """`_split_bracketed` with (token, start, end) offsets. The token
    texts are identical to `_split_bracketed`'s; this only tracks
    where each token sits, for snapshot attribution."""
    toks = _split_bracketed(text)
    out = []
    pos = 0
    for tok in toks:
        start = text.index(tok, pos)
        out.append((tok, start, start + len(tok)))
        pos = start + len(tok)
    return out


def _definition_spans(masked):
    """[(word, body_start, body_end)] for every `name: body ;` in
    masked text, in order. The body span starts immediately after
    the colon: a snapshot comment there is masked to spaces, so
    skipping whitespace after the colon would consume a leading
    snapshot and misattribute it as outside the body (and an empty
    body carrying only a snapshot would have no span content)."""
    spans = []
    for m in re.finditer(r"([^\s:;]+)\s*:([^;]*);", masked):
        spans.append((m.group(1), m.start(2), m.end(2)))
    return spans


def _loc_str(file, line):
    """`file:line` for a snapshot diagnostic: the defining file
    segment when boundary marks supply it, else the input path."""
    if file is None:
        return f"<unmarked>:{line}"
    if str(file) == "<stdin>":
        return f"<stdin>:{line}"
    return f"{_short_path(file, REPO_ROOT)}:{line}"


def _snap_loc(snap, fallback=None):
    return _loc_str(snap.owner or fallback, snap.line)


def _attribute_snapshots(text, snapshots, defs, src_path=None):
    """Attribute each snapshot to a definition body and a position in
    its token tree. Returns ({word: [Snapshot, ...]}, problems).
    Snapshots outside a definition body, in a shadowed redefinition,
    inside a data-only or unmodelled quotation, or inside a literal
    are clean problems naming the placement."""
    masked = _mask_comments(text)
    spans = _definition_spans(masked)
    winning = {}
    for word, start, end in spans:
        winning[word] = (start, end)
    by_word = {}
    problems = []
    bad_words = set()
    for snap in snapshots:
        loc = _snap_loc(snap, src_path)
        span = None
        for word, start, end in spans:
            if start <= snap.offset < end:
                span = (word, start, end)
                break
        if span is None:
            problems.append(
                f"@snapshot ({loc}): outside a definition "
                f"body; top-level snapshots belong to the "
                f"given-top-level change")
            continue
        word, start, end = span
        snap.word = word
        if winning.get(word) != (start, end):
            bad_words.add(word)
            problems.append(
                f"{word}: @snapshot ({loc}) is in a "
                f"shadowed redefinition of {word}; only the last "
                f"definition is in effect")
            continue
        body_masked = masked[start:end]
        rel = snap.offset - start
        try:
            toks = _split_bracketed_offsets(body_masked)
        except ValueError:
            bad_words.add(word)
            problems.append(
                f"{word}: @snapshot ({loc}): cannot "
                f"segment the definition body")
            continue
        placement = None
        problem = None
        for i, (tok, ts, te) in enumerate(toks):
            if ts <= rel < te:
                if tok.startswith("[") and tok.endswith("]"):
                    inner = tok[1:-1]
                    inner_rel = rel - ts - 1
                    try:
                        inner_toks = _split_bracketed_offsets(inner)
                    except ValueError:
                        inner_toks = []
                    nested = any(
                        its <= inner_rel < ite and itok.startswith("[")
                        for itok, its, ite in inner_toks)
                    if nested:
                        problem = (
                            f"{word}: @snapshot ({loc}) is "
                            f"inside a nested quotation whose "
                            f"execution is not modelled")
                        break
                    inner_index = sum(
                        1 for _t, _s, ite in inner_toks if ite <= inner_rel)
                    nxt = toks[i + 1][0] if i + 1 < len(toks) else None
                    if nxt == "?":
                        placement = ("arm", i, inner_index, "cond")
                    elif nxt == "eval":
                        placement = ("arm", i, inner_index, "eval")
                    elif nxt is None or nxt in (
                            "drop", "swap", "dup", "q<", "q>", "nop"):
                        problem = (
                            f"{word}: @snapshot ({loc}) is "
                            f"inside a data-only quotation (the "
                            f"quotation is only constructed as data); "
                            f"data-quotation assertions are not "
                            f"supported")
                    else:
                        problem = (
                            f"{word}: @snapshot ({loc}) is "
                            f"inside a quotation executed by {nxt!r}, "
                            f"which is not modelled; only a quotation "
                            f"immediately executed by `?` or `eval` "
                            f"carries arm snapshots")
                else:
                    problem = (
                        f"{word}: @snapshot ({loc}) is "
                        f"inside the literal {tok!r}, not between "
                        f"body tokens")
                break
            if rel < ts:
                placement = ("top", i)
                break
        if placement is None and problem is None:
            placement = ("top", len(toks))
        if problem is not None:
            bad_words.add(word)
            problems.append(problem)
            continue
        snap.placement = placement
        by_word.setdefault(word, []).append(snap)
    # Body order and labels: snapshots are labelled by position
    # in body order.
    for word, snaps in by_word.items():
        def order_key(s):
            if s.placement[0] == "top":
                return (s.placement[1], 0, 0)
            return (s.placement[1], 1, s.placement[2])
        snaps.sort(key=order_key)
        for idx, snap in enumerate(snaps):
            snap.label = str(idx + 1)
    return by_word, problems, bad_words


def _snapshot_sort_key(snap):
    if snap.placement[0] == "top":
        return (snap.placement[1], 0, 0)
    return (snap.placement[1], 1, snap.placement[2])


def _expr_idents(text):
    """Identifiers referenced by an effect expression / proposition,
    excluding function names (followed by `(`), keywords, and the
    spec-function vocabulary the macro stoplists."""
    out = []
    if not text:
        return out
    for m in re.finditer(r"[A-Za-z_][A-Za-z0-9_']*", text):
        v = m.group(0)
        if text[m.end():].lstrip().startswith("("):
            continue
        if m.start() > 0 and text[m.start() - 1] == ".":
            continue
        if v in ("if", "then", "else", "True", "False", "ERROR"):
            continue
        if v not in out:
            out.append(v)
    return out


def _picture_idents(elem):
    """Identifiers in one picture element. Bracketed slot elements
    contribute no scalar idents (they are matched against the
    effect's slots as a whole); rest markers contribute none."""
    if elem.startswith("[") or _quot_rest_name(elem) is not None \
            or elem in ("...", "∅"):
        return []
    return _expr_idents(elem)


def _validate_snapshot_bounds(word, snaps, effect_cases, src_path=None):
    """Bound-name validation (design D2) against every effect case
    for the word: picture names already bound by the effect inputs
    or an earlier snapshot refer to the same values; a primed name
    introduces a fresh witness; a new unprimed unbound name, a
    named rest matching no effect rest, a witness colliding with
    an effect binder, and unbound names in `ensures`/`decreases`
    are clean problems naming the word, file, and line. Returns
    problems. Witness introduction is recorded on each snapshot
    (from the first case; cases share the body, so witnesses
    agree)."""
    problems = []
    for case_idx, (in_elems, _out, _cond, _where) in enumerate(effect_cases):
        bound = {"qq"}
        slot_elems = set()
        for e in in_elems:
            if _parse_quot_slot(e) is not None:
                slot_elems.add(re.sub(r"\s+", " ", e.strip()))
            elif _quot_rest_name(e) is not None:
                bound.add(_quot_rest_name(e))
            elif e not in ("...", "∅"):
                for v in _expr_idents(e):
                    bound.add(v)
        # Rests a quotation shorthand `[A -- C]` may expand with,
        # in input order: every named rest in the inputs (including
        # slot sides, where parse_effect put the expanded
        # spelling), plus the anonymous `rest` parse_effect uses
        # when none is named.
        slot_rests = []
        for e in in_elems:
            for r in re.findall(r"\.\.([A-Za-z_][A-Za-z0-9_']*)", e):
                if r not in slot_rests:
                    slot_rests.append(r)
        if "rest" not in slot_rests:
            slot_rests.append("rest")
        effect_binders = set(bound)
        introduced = set()
        arm_witnesses = set()
        arm_key = None
        for snap in snaps:
            key = snap.placement[1] \
                if snap.placement[0] == "arm" else None
            if arm_key is not None and key != arm_key:
                # Leaving the arm (to the merge, or into a different
                # quotation): witnesses introduced inside it are
                # not bound on paths that skip it.
                bound -= arm_witnesses
                arm_witnesses = set()
            arm_key = key
            where = (f"{word}: {snap.describe()} "
                     f"({_snap_loc(snap, src_path)})")
            witnesses = []

            def introduce(v):
                if v in effect_binders:
                    problems.append(
                        f"{where}: witness {v!r} collides "
                        f"with an effect binder")
                elif v in _SNAPSHOT_RESERVED:
                    problems.append(
                        f"{where}: witness {v!r} collides "
                        f"with a generated binder")
                elif v not in witnesses:
                    witnesses.append(v)

            picture_elems = [(snap.picture, i)
                             for i in range(len(snap.picture))]
            if snap.queue:
                picture_elems += [(snap.queue, i)
                                  for i in range(len(snap.queue))]
            for elems, elem_idx in picture_elems:
                elem = elems[elem_idx]
                rest_name = _quot_rest_name(elem)
                if rest_name is not None:
                    if rest_name not in bound:
                        problems.append(
                            f"{where}: unbound name {elem!r} in "
                            f"the picture; a named rest must match "
                            f"an effect rest (write `...` for the "
                            f"anonymous rest)")
                    continue
                if elem.startswith("["):
                    norm = re.sub(r"\s+", " ", elem.strip())
                    if norm in slot_elems:
                        continue
                    # The shorthand `[A -- C]` matches the expanded
                    # slot `[..R A -- ..R C]`; normalize the picture
                    # to the expanded spelling so segment emission
                    # sees the same element either way.
                    expanded = None
                    for r in slot_rests:
                        cand = _expand_quot_shorthand(elem, r)
                        if cand != elem and re.sub(
                                r"\s+", " ", cand) in slot_elems:
                            expanded = cand
                            break
                    if expanded is not None:
                        elems[elem_idx] = expanded
                        continue
                    s = _parse_quot_slot(elem)
                    if s is not None and s[0] == "cons_out":
                        for v in (s[1], s[2]):
                            if v in bound:
                                continue
                            if v.endswith("'"):
                                introduce(v)
                            else:
                                problems.append(
                                    f"{where}: unbound name {v!r} "
                                    f"in the picture")
                        continue
                    problems.append(
                        f"{where}: quotation element {elem!r} in the "
                        f"picture does not match an effect input slot")
                    continue
                for v in _picture_idents(elem):
                    if v in bound:
                        continue
                    if v.endswith("'"):
                        introduce(v)
                    else:
                        problems.append(
                            f"{where}: new unprimed unbound name "
                            f"{v!r} in the picture; primed names "
                            f"introduce witnesses, unprimed names "
                            f"must already be bound")
            if case_idx == 0:
                snap.witnesses = witnesses
            for v in witnesses:
                if v in introduced:
                    problems.append(
                        f"{where}: witness {v!r} is introduced "
                        f"twice")
                introduced.add(v)
                bound.add(v)
                if snap.placement[0] == "arm":
                    arm_witnesses.add(v)
            for clause_name, clause_text in (
                    ("ensures", snap.ensures),
                    ("decreases", snap.decreases)):
                for v in _expr_idents(clause_text):
                    if v not in bound:
                        problems.append(
                            f"{where}: unbound name {v!r} in the "
                            f"{clause_name} clause")
    # The same problem can fire once per effect case; report each
    # distinct problem once.
    seen = []
    for p in problems:
        if p not in seen:
            seen.append(p)
    return seen


# ---------------------------------------------------------------------------
# File boundary marks (per-file verification). The TypeScript
# preprocessor delimits every source file's inlined content with
# `/* @ff-file-begin <path> */` ... `/* @ff-file-end <path> */`. Marks are
# ordinary block comments, so they cost nothing downstream; here they
# let the emitter say which file defines each word and owns each
# `@effect` annotation.
# ---------------------------------------------------------------------------

FILE_MARK_RE = re.compile(r"^/\*\s*@ff-file-(begin|end) (.*?)\s*\*/$", re.M)
LOAD_MARK_RE = re.compile(r"^/\*\s*@ff-load-(begin|end) (.*?)\s*\*/$", re.M)


def _load_regions(text):
    """Return `[(path, start, end)]` for `.load` regions emitted by the
    preprocessor as `/* @ff-load-begin <path> */` ... `/* @ff-load-end <path> */`.
    Unlike `@ff-file-*`, these do not change effect ownership."""
    regions = []
    stack = []
    for m in LOAD_MARK_RE.finditer(text):
        kind, path = m.group(1), m.group(2).strip()
        if kind == "begin":
            stack.append((path, m.end()))
        else:
            if not stack:
                raise ValueError(
                    f"load boundary end without a begin: {path}")
            opened, start = stack.pop()
            if opened != path:
                raise ValueError(
                    f"load boundary mismatch: begin {opened}, end {path}")
            regions.append((opened, start, m.start()))
    if stack:
        opened, _start = stack[-1]
        raise ValueError(f"unterminated load boundary: {opened}")
    return regions


def _file_segments(text):
    """Split flattened text into `[(path, start, end)]` by file boundary
    marks, outer file first at each nesting level: each file's own content
    is the runs between its children's regions. `path` is the file's path
    as the preprocessor saw it (realpath for files on disk). Raises
    ValueError on unbalanced or mismatched marks."""
    segments = []
    stack = []
    pos = 0
    for m in FILE_MARK_RE.finditer(text):
        if m.start() > pos and stack:
            segments.append((stack[-1], pos, m.start()))
        kind, path = m.group(1), m.group(2).strip()
        if kind == "begin":
            stack.append(path)
        else:
            if not stack:
                raise ValueError(
                    f"file boundary end without a begin: {path}")
            opened = stack.pop()
            if opened != path:
                raise ValueError(
                    f"file boundary mismatch: begin {opened}, end {path}")
        pos = m.end()
    if stack:
        raise ValueError(f"unterminated file boundary: {stack[-1]}")
    if pos < len(text) and text[pos:].strip() and stack:
        segments.append((stack[-1], pos, len(text)))
    return segments


def _strip_comments(text):
    return re.sub(r"/\*(.*?)\*/", " ", text, flags=re.S)


def _segment_at(segments, offset):
    """The path owning `offset`, or None when the offset is outside any
    marked region (markerless input)."""
    for path, start, end in segments:
        if start <= offset <= end:
            return path
    return None


def _def_files(text, segments):
    """{word: defining path} for every definition in the flattened text,
    using the boundary marks. `None` for markerless input."""
    if not segments:
        return {}
    owners = {}
    for path, start, end in segments:
        for name in parse_definitions(_strip_comments(text[start:end])):
            owners[name] = path
    return owners


def _short_path(path, root=None):
    """A readable path for messages: relative to the prove file's
    directory when possible, else the raw path."""
    if path is None:
        return "<unmarked>"
    if root is not None:
        try:
            return str(Path(path).resolve().relative_to(root))
        except ValueError:
            pass
    return path


def _sidecar_for(file_path):
    """The sidecar `.lean` beside an `.ff` / `.ffp` file, if it exists."""
    p = Path(file_path)
    if p.suffix not in (".ff", ".ffp"):
        return None
    candidate = p.with_suffix(".lean")
    return candidate if candidate.is_file() else None


def _lean_component(part):
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", part):
        return part
    return f"«{part}»"


def _sidecar_module(path):
    """Module name for a sidecar: repo-relative path, dots for slashes.
    For example `ff/lib/math/cbrt.lean` -> `ff.lib.math.cbrt`."""
    p = Path(path).resolve()
    try:
        rel = p.relative_to(REPO_ROOT)
    except ValueError as ex:
        raise ValueError(
            f"sidecar {path} is outside ff/lib; sidecars are supported "
            f"only under ff/lib") from ex
    if rel.parts[:2] != ("ff", "lib"):
        raise ValueError(
            f"sidecar {path} is outside ff/lib; sidecars are supported "
            f"only under ff/lib")
    return ".".join(_lean_component(part)
                    for part in rel.with_suffix("").parts)


def _split_lean_module(module):
    """Split a Lean module name into unescaped path components."""
    parts = []
    i = 0
    n = len(module)
    while i < n:
        if module[i] == "«":
            end = module.find("»", i + 1)
            if end < 0:
                return None
            parts.append(module[i + 1:end])
            i = end + 1
        else:
            end = module.find(".", i)
            if end < 0:
                end = n
            part = module[i:end]
            if not part:
                return None
            parts.append(part)
            i = end
        if i < n:
            if module[i] != ".":
                return None
            i += 1
            if i == n:
                return None
    return tuple(parts) if parts else None


def _module_to_sidecar_path(module):
    """Resolve an `ff.lib.*` Lean module name to its `.lean` file, if present."""
    parts = _split_lean_module(module)
    if not parts or parts[:2] != ("ff", "lib") or len(parts) < 3:
        return None
    candidate = REPO_ROOT.joinpath(*parts).with_suffix(".lean")
    return candidate if candidate.is_file() else None


def _screen_sidecar_tree(path, text, problems, memo, visiting):
    """Screen a sidecar and all transitively imported `ff.lib.*` Lean files
    for forbidden tokens. Returns True iff the whole reachable closure is safe."""
    rp = path.resolve()
    if rp in memo:
        return memo[rp]
    if rp in visiting:
        return True
    visiting.add(rp)
    ok = True
    display = _short_path(path, REPO_ROOT)
    if text is None:
        try:
            text = path.read_text()
        except OSError as ex:
            problems.append(f"sidecar {display}: cannot read: {ex}")
            visiting.discard(rp)
            memo[rp] = False
            return False
    try:
        _check_lean_safe(text, f"sidecar file {display}")
    except ValueError as ex:
        problems.append(str(ex))
        ok = False
    for module in _lean_import_modules(text):
        dep = _module_to_sidecar_path(module)
        if dep is not None:
            if not _screen_sidecar_tree(dep, None, problems, memo, visiting):
                ok = False
    visiting.discard(rp)
    memo[rp] = ok
    return ok


def _lean_import_modules(text):
    return _LEAN_IMPORT_RE.findall(_mask_lean_noncode(text))


def _order_sidecars(entries):
    """Dependency order: imported files' sidecars before the target's,
    and any sidecar a sidecar imports before that sidecar."""
    if len(entries) <= 1:
        return list(entries)
    by_module = {e["module"]: e for e in entries}
    deps = {id(e): [] for e in entries}
    for e in entries:
        for module in _lean_import_modules(e["text"]):
            dep = by_module.get(module)
            if dep is not None and dep is not e:
                deps[id(e)].append(dep)
        if e["is_target"]:
            for other in entries:
                if other is not e:
                    deps[id(e)].append(other)
    ordered = []
    visited = set()
    visiting = set()

    def visit(e):
        key = id(e)
        if key in visited or key in visiting:
            return
        visiting.add(key)
        for dep in deps[key]:
            visit(dep)
        visiting.discard(key)
        visited.add(key)
        ordered.append(e)

    for e in reversed(entries):
        visit(e)
    return ordered


def _discover_sidecars(segments, load_regions, target_file, problems):
    file_order = []
    if segments:
        seen = set()
        for path, _start, _end in segments:
            rp = Path(path).resolve()
            if rp not in seen:
                seen.add(rp)
                file_order.append((path, rp, False))
    if target_file is not None and Path(target_file).resolve() not in \
            {rp for _p, rp, _l in file_order}:
        # Markerless input (or only the primitives prelude segment):
        # the target file's own sidecar still discovers.
        file_order.append((None, Path(target_file).resolve(), False))
    for load_path, load_start, _load_end in load_regions:
        owner = _segment_at(segments, load_start)
        file_order.append((owner, Path(load_path).resolve(), True))
    target_res = (Path(target_file).resolve()
                  if target_file is not None else None)
    entries = []
    sidecar_seen = set()
    for owner, file_path, is_loaded in file_order:
        sc = _sidecar_for(file_path)
        if sc is None:
            continue
        sc_res = sc.resolve()
        if sc_res in sidecar_seen:
            continue
        sidecar_seen.add(sc_res)
        try:
            module = _sidecar_module(sc)
        except ValueError as ex:
            problems.append(str(ex))
            continue
        try:
            sc_text = sc.read_text()
        except OSError as ex:
            problems.append(
                f"sidecar {_short_path(sc, REPO_ROOT)}: cannot read: {ex}")
            continue
        entries.append({
            "owner": owner,
            "path": sc,
            "module": module,
            "text": sc_text,
            "display": _short_path(sc, REPO_ROOT),
            "is_target": (not is_loaded
                          and target_res is not None
                          and file_path == target_res),
        })
    return _order_sidecars(entries)


def _macro_location(loc):
    if loc[0] == "lean":
        return f"line {loc[1]}"
    return f"sidecar {loc[1]}:{loc[2]}"


def _duplicate_macro_message(name, first, cur):
    if first[0] == "lean" and cur[0] == "lean":
        return (f"proof macro {name!r} defined twice in the "
                f"same file (lines {first[1]} and {cur[1]})")
    return (f"proof macro {name!r} defined twice in the "
            f"same file ({_macro_location(first)} and "
            f"{_macro_location(cur)})")


def _char_literal_ints(tok):
    """A single-quoted ff token ('.' / '\\t' / 'Hello') -> list of int
    code points, mirroring the compiler (typescript/core/src/strings.ts
    `unescapeString` + one push per character after unescaping).
    Returns None when tok is not a complete single-quoted literal."""
    if len(tok) < 2 or tok[0] != "'" or tok[-1] != "'":
        return None
    inner = tok[1:-1]
    if not inner:
        return None
    out = []
    i = 0
    while i < len(inner):
        c = inner[i]
        if c == "\\" and i + 1 < len(inner):
            nxt = inner[i + 1]
            esc = {"0": 0, "b": 8, "t": 9, "n": 10, "v": 11, "f": 12,
                   "r": 13, "'": 39, '"': 34, "s": 32, "\\": 92}
            if nxt in esc:
                out.append(esc[nxt])
                i += 2
                continue
            if nxt == "u" and i + 6 <= len(inner):
                try:
                    out.append(int(inner[i + 2:i + 6], 16))
                    i += 6
                    continue
                except ValueError:
                    pass
            if nxt == "U" and i + 10 <= len(inner):
                try:
                    out.append(int(inner[i + 2:i + 10], 16))
                    i += 10
                    continue
                except ValueError:
                    pass
            out.append(ord(nxt))
            i += 2
            continue
        out.append(ord(c))
        i += 1
    return out


def parse_definitions(text):
    """Parse `name: body ;` definitions. Returns {name: [tokens]}
    where integers are int and everything else is a str. Single-quoted
    char/string literals decode to their integer code points (one int
    per character, as the compiler pushes them)."""
    defs = {}
    for m in re.finditer(r"([^\s:;]+)\s*:\s*([^;]*);", text):
        name, body = m.group(1), m.group(2)
        toks = []
        for tok in _split_bracketed(body):
            if re.fullmatch(r"-?\d+", tok):
                toks.append(int(tok))
            else:
                ints = _char_literal_ints(tok)
                if ints is not None:
                    toks.extend(ints)
                else:
                    toks.append(tok)
        defs[name] = toks
    return defs


def _is_list_model_splice(elem):
    """Bare list-model output (`reverse(..E)`, `tailOf(..E)`,
    `map(...)`, `filter(...)`), raw or translated to its Lean
    `((model) ++ [])` splice form."""
    e = elem.strip()
    if re.match(r"^(reverse|tailOf|map|filter)\s*\(", e):
        return True
    return bool(re.match(
        r"^\(\((List\.reverse|Fbm\.seqTail|Fbm\.mapFn|Fbm\.filterFn)\b"
        r".*\+\+ \[\]\)$", e, re.S))


def _is_list_splice_elem(elem):
    e = elem.strip()
    if _is_list_model_splice(e):
        return True
    if re.fullmatch(r"out_code\d*", e):
        # Reserved allocated-code name (C1): a scalar stack element,
        # not a lowercase list splice.
        return False
    if re.fullmatch(r"[a-z][A-Za-z0-9_]*", e):
        # A primed lowercase name is a scalar witness (snapshot
        # pictures), not a list splice.
        return True
    m = re.match(r"^([A-Za-z_][A-Za-z0-9_']*)\s*\(", e)
    if m and m.group(1) in KNOWN_LIST_FUNCS:
        return True
    m = re.match(r"^([A-Za-z_][A-Za-z0-9_']*)\s+\S", e)
    if m and m.group(1) in KNOWN_LIST_FUNCS:
        return True
    return False


def _splice_consumes_rest(elem, rest_name):
    if not rest_name:
        return False
    e = elem.strip().lstrip("(").rstrip(")")
    m = re.match(r"^([A-Za-z_][A-Za-z0-9_']*)\b", e)
    if m and m.group(1) in ("SpecHist2", "iterates"):
        return True
    return False


def _cons_chain(exprs, tail):
    if not exprs:
        return tail
    return " :: ".join(exprs) + " :: " + tail


def lean_list_bottom_to_top(elems, rest_var):
    exprs = list(reversed(elems))
    if rest_var is None:
        if not exprs:
            return "[]"
        return _cons_chain(exprs, "[]")
    return _cons_chain(exprs, rest_var)


def _is_compound_out_elem(e):
    """A bare identifier, a cons-out bracket, or a list splice is a
    single element the macro's termElems splits cleanly; anything else
    (an application, a parenthesised expression, an if) is compound
    and glues onto its neighbours in the plain form."""
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", e):
        return False
    if e.startswith("[") and e.endswith("]"):
        return False
    if _is_list_splice_elem(e):
        return False
    return True


def lean_output_stack(out_elems, rest_name):
    """Output stack (bottom-to-top, possibly with `..R` and list
    splices) -> Lean top-first list expression (`++`-chain)."""
    rest_tok = f"..{rest_name}" if rest_name else None
    if rest_tok and rest_tok in out_elems:
        idx = out_elems.index(rest_tok)
        bottom = out_elems[:idx]
        top = out_elems[idx + 1:]
    else:
        bottom, top = [], list(out_elems)
    for b in bottom:
        if _is_list_splice_elem(b):
            raise ValueError(
                f"list splice {b!r} below the rest is not supported "
                f"(put list outputs above `..{rest_name}`)")
    segs = []
    for e in reversed(top):
        if _is_list_splice_elem(e):
            segs.append(f"({e})")
        else:
            segs.append(f"[({e})]")
    rest_consumed = bool(top) and _splice_consumes_rest(top[0], rest_name)
    if rest_name and not rest_consumed:
        segs.append(f"({rest_name})")
    for e in reversed(bottom):
        segs.append(f"[({e})]")
    if not segs:
        return "[]"
    if len(segs) == 1:
        return segs[0]
    return " ++ ".join(segs)


def _cons_elem(e):
    """One stack value as a Lean term for a cons-chain: always
    parenthesised, matching the old generator's cons rendering
    (`((tdiv ...))` for an already-parenthesised term). Quotation
    values (`[A B]`) have no cons-chain form -- the caller must
    problem, not guess."""
    if e.startswith("["):
        raise ValueError(f"quotation value {e!r} has no cons-chain form")
    return f"({e})"


def _stack_lean(elems, rest):
    return lean_list_bottom_to_top(elems, rest)

# ---------------------------------------------------------------------------
# Program machinery. Translation only: inline a definition into its flat
# token list (literals -> ("lit", k) markers, recursive calls -> ("call",
# word) markers) and render the compositional Prog expression (`++` over
# callee Prog defs). The recursion frontier is structural -- a call to a
# word that can reach itself stays opaque (`Tok.call self_*`) so the
# callee's own induction is composed, never re-peeled -- not a
# per-word decision.
# ---------------------------------------------------------------------------

def _self_var(word):
    return f"self_{lean_name(word)}"


def _tok_lean(tok):
    if isinstance(tok, int):
        if tok < 0:
            return f"Tok.push ({tok})"
        return f"Tok.push {tok}"
    if isinstance(tok, tuple) and tok[0] == "lit":
        return f"Tok.push lit{tok[1]}"
    if isinstance(tok, tuple) and tok[0] == "call":
        return f"Tok.call {_self_var(tok[1])}"
    return PRIMS[tok]


def _tok_lean_renamed(tok, lit_prefix):
    if isinstance(tok, tuple) and tok[0] == "lit":
        return f"Tok.push {lit_prefix}{tok[1]}"
    return _tok_lean(tok)


def _direct_callees_of_tokens(tokens, defs):
    out = set()
    for tok in tokens:
        if isinstance(tok, str) and tok.startswith("["):
            try:
                inner = _literal_inner_tokens(tok)
            except ValueError:
                continue
            for t in inner:
                if isinstance(t, str) and t in defs:
                    out.add(t)
                if isinstance(t, str) and t.startswith("["):
                    out |= _direct_callees_of_tokens([t], defs)
        elif isinstance(tok, str) and tok in defs:
            out.add(tok)
    return out


def _succ_map(defs):
    succ = {}
    for w, toks in defs.items():
        succ[w] = _direct_callees_of_tokens(toks, defs)
    return succ


def _compute_rec_words(defs, succ=None):
    """Words that can reach themselves through the raw call graph."""
    if succ is None:
        succ = _succ_map(defs)
    rec = set()
    for w in defs:
        stack = list(succ.get(w, ()))
        seen_dfs = set()
        while stack:
            v = stack.pop()
            if v == w:
                rec.add(w)
                break
            if v in seen_dfs:
                continue
            seen_dfs.add(v)
            stack.extend(succ.get(v, ()))
    return rec


def _rec_deps_of(word, defs, rec_words=None, succ=None):
    """Recursive words reachable from `word` (including itself)."""
    if rec_words is None or succ is None:
        if succ is None:
            succ = _succ_map(defs)
        if rec_words is None:
            rec_words = _compute_rec_words(defs, succ)
    out = set()
    stack = [word]
    seen_dfs = set()
    while stack:
        v = stack.pop()
        if v in seen_dfs:
            continue
        seen_dfs.add(v)
        if v in rec_words:
            out.add(v)
        stack.extend(succ.get(v, ()))
    return out


def _compute_rec_frontier(defs, rec_words=None, succ=None):
    """Words that can reach a recursive word (including recursive
    words themselves). Calls to these stay opaque in Prog emission."""
    if rec_words is None or succ is None:
        if succ is None:
            succ = _succ_map(defs)
        if rec_words is None:
            rec_words = _compute_rec_words(defs, succ)
    return {w for w in defs if _rec_deps_of(w, defs, rec_words, succ)}


def _rebase_lit_block(block, base):
    """Shift every ("lit", k) ref inside a hoisted literal-body block
    by base. Each _inline_tokens recursion works in a fresh local
    `lits` namespace, so every ref in the hoisted block indexes the
    block itself and lands at base+k in the outer namespace.
    (Without this, refs buried inside a hoisted body keep their
    inner index and silently point at the wrong outer literal
    whenever the hoist base is nonzero.)"""
    return [[("lit", base + t[1])
             if isinstance(t, tuple) and t[0] == "lit" else t
             for t in body]
            for body in block]


def _inline_tokens(tokens, defs, seen, frontier=None):
    """Inline a token list. Returns (prog, lits, raw_lits): the flat
    token list, the literal-body programs (innermost-first), and the
    raw inner-token lists parallel to them."""
    if frontier is None:
        frontier = _compute_rec_frontier(defs)
    out = []
    lits = []
    raw_lits = []
    for tok in tokens:
        if isinstance(tok, str) and tok.startswith("["):
            inner = _literal_inner_tokens(tok)
            body_prog, body_lits, body_raws = _inline_tokens(inner, defs, seen, frontier)
            base = len(lits)
            lits.extend(_rebase_lit_block(body_lits, base))
            raw_lits.extend(body_raws)
            remapped = []
            for t in body_prog:
                if isinstance(t, tuple) and t[0] == "lit":
                    remapped.append(("lit", base + t[1]))
                else:
                    remapped.append(t)
            lits.append(remapped)
            raw_lits.append(inner)
            out.append(("lit", len(lits) - 1))
        elif isinstance(tok, int) or tok in PRIMS:
            out.append(tok)
        elif isinstance(tok, str) and tok in defs:
            if tok in seen or tok in frontier:
                out.append(("call", tok))
            else:
                sub_prog, sub_lits, sub_raws = inline_word(tok, defs, seen, frontier)
                base = len(lits)
                lits.extend(_rebase_lit_block(sub_lits, base))
                raw_lits.extend(sub_raws)
                for t in sub_prog:
                    if isinstance(t, tuple) and t[0] == "lit":
                        out.append(("lit", base + t[1]))
                    else:
                        out.append(t)
        else:
            raise ValueError(f"unsupported token {tok!r}")
    return out, lits, raw_lits


def inline_word(name, defs, seen=(), frontier=None):
    if frontier is None:
        frontier = _compute_rec_frontier(defs)
    if name in seen:
        return [("call", name)], [], []
    if name not in defs:
        raise ValueError(f"unknown word {name!r}")
    return _inline_tokens(defs[name], defs, seen + (name,), frontier)


def _is_rec_single_word(raw, body_prog, defs, frontier=None):
    """True when a single-word literal `[W]` is a bare recursive call
    (W on the frontier): its body renders as the inlined token list
    (with `Tok.call self_W`), not a `WProg` reference."""
    if len(raw) != 1 or not isinstance(raw[0], str):
        return False
    w = raw[0]
    if w not in defs or w in PRIMS:
        return False
    if frontier is None:
        frontier = _compute_rec_frontier(defs)
    return w in frontier


def _word_prog_app(w, gen, outer_raw_lits):
    """A literal naming a defined word W renders as W's Prog def,
    applied to the outer lit vars whose bodies match W's own lit
    bodies (a literal naming W shares W's literals with the caller:
    between_'s [sort2] rides `sort2Prog lit0`). Parenthesised when
    applied, bare otherwise (`some sort2Prog lit0` misparses without
    the parens). Returns the body string."""
    _prog_w, lits_w, raw_lits_w = gen.compute_prog(w)
    self_args = " ".join(gen.prog_self_vars.get(w, []))
    if not lits_w and not self_args:
        return f"{lean_name(w)}Prog"
    args = []
    if self_args:
        args.append(self_args)
    used = set()
    for k, raw_w in enumerate(raw_lits_w):
        j = None
        for oj, oraw in enumerate(outer_raw_lits):
            if oj in used:
                continue
            if oraw == raw_w:
                j = oj
                break
        if j is None:
            raise ValueError(
                f"a literal naming {w!r}, whose literal {k} has no "
                f"matching outer literal, is not supported yet")
        used.add(j)
        args.append(f"lit{j}")
    return f"({lean_name(w)}Prog {' '.join(args)})"


def _lit_body_lean(raw, body_prog, defs, frontier, compute_prog, outer_raw_lits=None, gen=None):
    """A literal's Lean list body: a single defined word W is W's Prog def
    (applied to the matching outer lit vars when W takes lit params);
    a single primitive is a one-element list; anything else is the
    inlined body as a literal list. Returns (body_lean, prog_def_or_None)."""
    if (len(raw) == 1 and isinstance(raw[0], str)
            and raw[0] in defs and raw[0] not in PRIMS):
        w = raw[0]
        if _is_rec_single_word(raw, body_prog, defs, frontier):
            compute_prog(w)
            return "[" + ", ".join(_tok_lean(t) for t in body_prog) + "]", None
        if gen is not None and outer_raw_lits is not None:
            body = _word_prog_app(w, gen, outer_raw_lits)
            compute_prog(w)
            return body, body
        if any(isinstance(t, tuple) and t[0] == "lit" for t in body_prog):
            raise ValueError(
                f"a literal naming {w!r}, which itself contains a literal, "
                f"is not supported yet")
        compute_prog(w)
        return f"{lean_name(w)}Prog", f"{lean_name(w)}Prog"
    if len(raw) == 1 and isinstance(raw[0], str) and raw[0] in PRIMS:
        return f"[{PRIMS[raw[0]]}]", None
    return "[" + ", ".join(_tok_lean(t) for t in body_prog) + "]", None

# ---------------------------------------------------------------------------
# The new Effect: one @effect entry -> one `fbm_effect` declaration.
# Generic by construction: quotation slots become `forall` body
# hypotheses over the frame (R0) and queue (qq0); the statement is a
# direct translation of the effect text. No simulation, no per-word
# knowledge, no silent parks -- anything unhandled is a clean problem.
# ---------------------------------------------------------------------------

_SLOT_LETTERS = "BCDEFGHIJKLMNOPQRSTUVWXYZ"


def _quot_rest_name(tok):
    """`..R` -> "R"; `...`/`∅` -> None (anonymous rest)."""
    if tok in ("...", "∅"):
        return None
    m = re.fullmatch(r"\.\.([A-Za-z_][A-Za-z0-9_']*)", tok)
    return m.group(1) if m else None


def _parse_slot_side(side):
    """A slot side (`..r`, `..r a`, `..r a b`) -> (rest, [values]).
    The first element must be a named rest."""
    parts = side.split()
    if not parts:
        return None, None
    r = _quot_rest_name(parts[0])
    if r is None:
        return None, None
    return r, parts[1:]


_BARE_TEST_RE = re.compile(
    r"\(if \(([A-Za-z_][A-Za-z0-9_']*) (≠|=) 0\) "
    r"then (.*) else (.*)\)", re.DOTALL)


def _is_bare_test_if(ite):
    """A bare-variable-test `if` (`if (V ≠ 0) then X else Y` with
    `if`-free branches) stays inline: the `cond` flag is the free
    variable itself. Any other `if` lifts to a fresh C-var."""
    m = _BARE_TEST_RE.fullmatch(ite)
    if m is None:
        return False
    return "(if " not in m.group(3) and "(if " not in m.group(4)


class Gen:
    """Shared per-run state: definitions, the recursion frontier, and
    the cached Prog computations."""

    def __init__(self, defs):
        self.defs = defs
        self.succ = _succ_map(defs)
        self.rec_words = _compute_rec_words(defs, self.succ)
        self.frontier = _compute_rec_frontier(defs, self.rec_words, self.succ)
        self.progs = {}
        self.prog_tokens = {}
        self.prog_lits = {}
        self.prog_raw_lits = {}
        self.prog_lit_params = {}
        self.prog_self_vars = {}
        self.failed = set()

    def compute_prog(self, name):
        """(prog, lits, raw_lits) for a word, cached. Raises
        ValueError when the program cannot be built."""
        if name in self.prog_tokens:
            return (self.prog_tokens[name], self.prog_lits[name],
                    self.prog_raw_lits[name])
        if name in self.defs:
            prog, lits, raw_lits = inline_word(name, self.defs, frontier=self.frontier)
        elif name in PRIMS:
            prog, lits, raw_lits = [name], [], []
        else:
            raise ValueError(
                "unknown word -- no definition in this file and not a primitive")
        self.prog_tokens[name] = prog
        self.prog_lits[name] = lits
        self.prog_raw_lits[name] = raw_lits
        comp = self.comp_prog_lean(name)
        self.progs[name] = comp
        self_vars = sorted(set(re.findall(r"self_[A-Za-z0-9_']+", comp)))
        self_part = "".join(f" ({v} : Int)" for v in self_vars)
        self.prog_self_vars[name] = self_vars
        self.prog_lit_params[name] = self_part + (
            f" ({' '.join(f'lit{i}' for i in range(len(lits)))} : Int)"
            if lits else "")
        return prog, lits, raw_lits

    def comp_prog_lean(self, name):
        """Compositional Prog expression: `++` over callee Prog defs.
        Each raw definition token becomes one segment; a call to a
        frontier word stays opaque (`Tok.call self_*`)."""
        if name in PRIMS:
            return f"[{PRIMS[name]}]"
        parts = []
        next_lit = 0
        for tok in self.defs[name]:
            if isinstance(tok, str) and tok.startswith("["):
                inner = _literal_inner_tokens(tok)
                _, inner_lits, _ = _inline_tokens(inner, self.defs, (name,), self.frontier)
                m = len(inner_lits)
                parts.append(f"[Tok.push lit{next_lit + m}]")
                next_lit += m + 1
            elif isinstance(tok, int) or tok in PRIMS:
                parts.append(f"[{_tok_lean(tok)}]")
            elif isinstance(tok, str) and tok in self.defs:
                if tok == name or tok in self.frontier:
                    parts.append(f"[Tok.call {_self_var(tok)}]")
                    continue
                got_w = self.compute_prog(tok)
                _, wlits, _ = got_w
                m = len(wlits)
                wln = lean_name(tok)
                wself = " ".join(self.prog_self_vars.get(tok, []))
                if m:
                    args = " ".join(f"lit{next_lit + k}" for k in range(m))
                    parts.append(f"{wln}Prog" + (f" {wself}" if wself else "") + f" {args}")
                else:
                    parts.append(f"{wln}Prog" + (f" {wself}" if wself else ""))
                next_lit += m
            else:
                raise ValueError(f"unsupported token {tok!r}")
        if next_lit != len(self.prog_lits[name]):
            raise ValueError(
                f"literal count mismatch for {name!r}: "
                f"{next_lit} walked vs {len(self.prog_lits[name])} inlined")
        return " ++ ".join(parts)

    def frontier_deps(self, name):
        """Frontier words reachable from `name` (including itself),
        sorted by self-var name -- the `self_*` params its Prog
        needs, each pinned by an `hself` hypothesis."""
        deps = set()
        stack = [name]
        seen = set()
        while stack:
            v = stack.pop()
            if v in seen:
                continue
            seen.add(v)
            if v in self.frontier:
                deps.add(v)
            stack.extend(self.succ.get(v, ()))
        return sorted(deps, key=lambda w: _self_var(w))


class Slot:
    """One quotation slot from an input element, with its generic
    contract. `kind` is "ptr" / "ptr_val" / "fun" / "list" / "var"."""

    def __init__(self, parsed):
        self.parsed = parsed
        self.kind = parsed[0]
        self.code = None
        self.body = None
        self.letter = None
        self.form = "value"
        self.pos = None
        self.in_rest = None
        self.in_vals = []
        self.out_rest = None
        self.out_vals = []
        self.out_val = None
        self.x = None
        self.f = None
        self.name = None
        self.list_name = None
        self.pat_val = None
        self.pat_kind = None


class Effect:
    def __init__(self, gen, name, idx, n_effects, in_elems, out_elems,
                 cond, where_text, else_error, by_proof, by_ind, by_assume,
                 effect_body, src_line, out_lines, problems, by_shape=None,
                 by_proof_macro=False):
        self.gen = gen
        self.name = name
        self.ln = lean_name(name)
        self.idx = idx
        self.n_effects = n_effects
        self.suffix = "" if n_effects == 1 else f"_{idx + 1}"
        self.in_elems = in_elems
        self.out_elems = out_elems
        self.cond = cond
        self.where_text = where_text
        self.is_error = (len(out_elems) == 1 and out_elems[0] == "ERROR")
        self.by_proof = by_proof
        self.by_proof_macro = by_proof_macro
        self.by_induction = by_ind
        self.by_assume = by_assume
        self.by_shape = by_shape
        self.effect_body = effect_body
        self.src_line = src_line
        self.out_lines = out_lines
        self.problems = problems
        self.slots = []
        self.where_eqs = []
        self.ensures_lean = None
        self.ensures_lean_raw = None
        self.cond_lean = None
        self.named_hyps = []  # [(hname, lean prop)] Option C1
        self.head = "Spec"
        # Snapshot segment overrides: a synthetic segment Effect
        # reuses the general statement machinery with its own theorem
        # name, segment Prog application, and provenance doc comment.
        self.theorem_name = None
        self.prog_app_override = None
        self.doc_override = None
        self.force_general = False
        self.force_flag = ...  # ... = decide as today; else flag/None
        self.by_proof_generated = False
        self.snapshot_assumed = False
        self.snapshot_assumed_labels = []
        self.snapshot_segment_thms = []
        self.snap_with_items = []
        self.snap_ins = []
        self.snap_outs = []
        self.has_snapshots = False
        self.snapshots = None
        # Sealed-definitions stage 2: `@ruleset NAME` clauses from
        # the annotation, the annotation's owning file, and the
        # inferred allowance. `allowance_names` is the flat list
        # emitted as trailing `allow [...]` (which switches the
        # proof to `fbm_verify_sealed`); it stays None unless
        # enforcement emission is on for this run and this theorem
        # is default-proved, so ambient output is unchanged.
        # `allowance_info` carries the shared computation context
        # (segment allowances, audit direct callees) either way.
        self.rulesets = []
        self.caps = ()  # capability flags (+CONS) from the @effect line
        self.owner = None
        self.allowance_names = None
        self.allowance_info = None
        self.allowance_direct_words = None

    def problem(self, msg):
        self.problems.append(f"{self.name}: {msg}")
        self.out_lines.append(
            f"-- {self.ln}: no theorem emitted (src line {self.src_line}): {msg}")
        self.out_lines.append("")
        return False

    # -- prepare -----------------------------------------------------------

    def prepare(self):
        gen = self.gen
        try:
            prog, lits, raw_lits = gen.compute_prog(self.name)
        except ValueError as ex:
            return self.problem(str(ex))
        self.prog, self.lits, self.raw_lits = prog, lits, raw_lits
        # Named RHS hypotheses (Option C1): parse first so unsupported
        # combinations are clean problems even on paths that skip
        # slot processing (@by-shape drops requires/ensures).
        self._unnamed_conds = []
        if self.cond is not None:
            self._unnamed_conds, self.named_hyps = _split_requires(
                self.cond)
        if self.named_hyps:
            hname0 = self.named_hyps[0][0]
            if self.by_shape is not None:
                return self.problem(
                    f"named hypothesis {hname0} cannot ride @by-shape: "
                    f"the shape-only statement drops requires/ensures; "
                    f"admit the full statement with @by-axiom instead")
            if self.name in ("eval", "cons", "?"):
                return self.problem(
                    f"named hypothesis {hname0} cannot ride the "
                    f"{self.name} quotation-primitive statement form; "
                    f"state it on the constructing/evaluating caller")
            if "IO" in self.caps or self.name in IO_PRIMS:
                return self.problem(
                    f"named hypothesis {hname0} on a +IO effect is "
                    f"rejected while the IO trace is unmodeled: a "
                    f"hypothesis over draws/oracle values is exactly "
                    f"what the statement kinds cannot support; admit "
                    f"with the blocker named instead")
            if self.has_snapshots:
                return self.problem(
                    f"named hypothesis {hname0} cannot ride a "
                    f"snapshotted word yet: segment obligations do "
                    f"not carry named hypotheses; state it on a "
                    f"helper word or drop the snapshots")
            if "else ERROR" in (self.effect_body or ""):
                return self.problem(
                    f"named hypothesis {hname0} cannot combine with "
                    f"`else ERROR`: the error arm negates the "
                    f"condition; split the two effects")
            seen_h = set()
            for hname, prop in self.named_hyps:
                if hname == "hw" or hname in seen_h:
                    return self.problem(
                        f"named hypothesis {hname} is reserved or "
                        f"duplicated; `hw` is the unnamed requires "
                        f"hypothesis")
                seen_h.add(hname)
                if not prop:
                    return self.problem(
                        f"named hypothesis {hname} has no proposition")
                try:
                    _check_lean_safe(
                        prop, f"named hypothesis {hname}")
                except ValueError as ex:
                    return self.problem(str(ex))
                unsat = _manifestly_unsat_source(prop)
                if unsat:
                    return self.problem(
                        f"named hypothesis {hname} : {prop!r} is "
                        f"manifestly unsatisfiable ({unsat}); a "
                        f"vacuous hypothesis can never count as proven")
        # Reserved output names are never effect variables: the
        # stable out_code/out_body naming must not be captured.
        for v in _effect_vars(self.in_elems + self.out_elems):
            if re.fullmatch(r"out_(?:code|body)\d*|Qseq\d+|seqBody\d+",
                            v):
                return self.problem(
                    f"effect variable {v!r} is reserved for the "
                    f"allocated output quotation (out_code/out_body); "
                    f"rename the variable")
        if self.by_shape is not None and not self.has_snapshots:
            # Shape-only axiom: only the Prog is needed. Skip the
            # head/IO/literal-body computation and the slot processing
            # (no body processing, no callee hypotheses, no requires).
            # The Prog must still typecheck (compute_prog already
            # built it); if it failed, the word is a problem above.
            return True
        flat = [t for t in prog if isinstance(t, str)]
        self.head = ("SpecExact" if any(
            t in ("clr", "depth", ".", "getc", "rand", "clock", "exit")
            for t in flat) else "Spec")
        def _flatt(x):
            out=[]
            for y in x:
                if isinstance(y,(list,tuple)): out.extend(_flatt(y))
                else: out.append(y)
            return out
        self._quote_clr = ("clr" in _flatt(raw_lits))
        self._flat = flat
        # Whole-stack words (HELP: the input explicitly wrote the rest
        # `..R`/`...` without the output doing so -- the rest goes in and
        # does not come back out, clr/sum! shape): the stack is observed
        # or wiped to exactly the picture, so the statement is exact
        # (SpecExact + exact flag) whatever the own flat tokens say (an
        # opaque exact callee like reduce! hides the depth that makes
        # the word whole-stack).
        in_rest0 = self.in_elems[0] if self.in_elems else None
        in_explicit = (in_rest0 is not None
                       and (_quot_rest_name(in_rest0) is not None
                            or in_rest0 == "..."))
        out_explicit = any(_quot_rest_name(e) is not None or e == "..."
                           for e in self.out_elems)
        self.whole_stack = (in_explicit and not out_explicit)
        if self.whole_stack:
            self.head = "SpecExact"
        # (2.1c-B3) Stack-observing words (flat program observes the
        # stack via `depth`, no proof clause, no cond/where/slots):
        # they keep comparison outputs inline (no C-lift) and take
        # the `exact` flag, exactly as `_emit_spec_exact` leaves them
        # (`empty?` proves with the `(if ...)` in the post). `depth`
        # is deliberately NOT in the exclusion set; `clr` is (it takes
        # `exact` by name).
        self._stackobs = (
            self.head == "SpecExact" and not self.is_error
            and self.cond is None and self.where_text is None
            and not any(sl.kind in ("ptr", "ptr_val", "fun")
                        for sl in self.slots)
            and not any(t in ("clr", ".", "getc", "rand", "clock",
                              "exit", "putc", "putn", "?", "eval", "cons")
                        for t in flat))
        # IO inside a defined word is refused (the trace is not computed)
        # -- but only for words that are actually proved. An assumed
        # word (@by-axiom) emits an axiom, so no trace is
        # ever computed for it; the IO rule would only block the
        # shape the callers need.
        io_used = [t for t in prog if isinstance(t, str) and t in IO_PRIMS]
        if io_used and self.name not in IO_PRIMS and self.by_assume is None:
            return self.problem(
                f"IO word {io_used[0]!r} cannot be used inside a defined "
                f"word yet (only a bare @effect on the IO primitive itself)")
        # Literal lookup bodies.
        self.spec_lit_bodies = []
        for k, raw in enumerate(raw_lits):
            try:
                body, _ = _lit_body_lean(raw, lits[k], gen.defs, gen.frontier,
                                         gen.compute_prog,
                                         outer_raw_lits=raw_lits, gen=gen)
            except ValueError as ex:
                return self.problem(str(ex))
            self.spec_lit_bodies.append(body)
        # Quotation slots in the inputs, in order. Naming: a functional
        # slot is Q/body; other slots are QB/B_body, QC/C_body, ... by
        # index. The names are collision-free against effect variables.
        # Quotation primitives (eval/cons/?) skip this: `_emit_quot`
        # parses the effect itself, and cons's `[B]` is a quot value,
        # not a slot needing a contract.
        used = set(_effect_vars(self.in_elems + self.out_elems))
        top_vars = {
            e for e in self.in_elems + self.out_elems
            if _parse_quot_slot(e) is None and _quot_rest_name(e) is None
            and e not in ("...", "∅", "ERROR")
            and re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", e)
        }
        top_vars.update(
            r for r in (_quot_rest_name(e) for e in self.in_elems + self.out_elems)
            if r is not None
        )
        slot_i = 0
        for i, e in enumerate(self.in_elems):
            if self.name in ("eval", "cons", "?"):
                break
            s = _parse_quot_slot(e)
            if s is None:
                continue
            if s[0] == "bad":
                return self.problem(f"unrecognised quotation element {e!r}")
            if s[0] == "cons_out":
                return self.problem(
                    f"a cons output {e!r} cannot appear in the inputs")
            if s[0] == "seq":
                return self.problem(
                    f"a sequence model {e!r} cannot appear in the inputs; "
                    f"name the sequence `[..A]` and state the model on "
                    f"the output side")
            slot = Slot(s)
            slot.pos = i
            if s[0] == "fun":
                slot.code, slot.body = "Q", "body"
                slot.x, slot.f = s[1], s[2]
            elif s[0] == "var":
                slot.name = s[1]
                return self.problem(
                    f"quotation variable [{slot.name}] carries no effect; "
                    f"the slot needs a declared `[..r -- ..s]` contract")
            else:
                if slot_i >= len(_SLOT_LETTERS):
                    return self.problem("too many quotation slots")
                letter = _SLOT_LETTERS[slot_i]
                slot.letter = letter
                slot.code, slot.body = f"Q{letter}", f"{letter}_body"
                slot_i += 1
                for v in (slot.code, slot.body):
                    if v in used:
                        return self.problem(
                            f"slot variable {v!r} collides with an effect variable")
                    used.add(v)
                if s[0] in ("list", "seq_head", "seq_last"):
                    slot.kind = "list"
                    slot.list_name = s[2] if s[0] == "seq_head" else s[1]
                    slot.pat_val = (s[1] if s[0] == "seq_head"
                                    else s[2] if s[0] == "seq_last" else None)
                    slot.pat_kind = s[0]
                    slot.form = "list"
                    if slot.list_name in top_vars:
                        return self.problem(
                            f"list variable {slot.list_name!r} collides with an effect variable")
                    top_vars.add(slot.list_name)
                    used.add(slot.list_name)
                elif s[0] == "ptr":
                    slot.in_rest, slot.in_vals = _parse_slot_side(s[1])
                    slot.out_rest, slot.out_vals = _parse_slot_side(s[2])
                    for v in slot.out_vals:
                        if not (re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", v)
                                or _quot_rest_name(v) is not None):
                            raise ValueError(
                                f"{self.name}: quotation output {v!r} in "
                                f"{e!r} is not a plain identifier")
                    if slot.in_rest is None:
                        return self.problem(
                            f"the quotation slot {e!r} must start its input "
                            f"side with a named rest")
                    if slot.out_rest is None:
                        return self.problem(
                            f"the quotation slot {e!r} must have a bare rest "
                            f"`..x` or `..x <values>` as its output side")
                else:  # ptr_val
                    slot.in_rest, slot.in_vals = _parse_slot_side(s[1])
                    slot.out_val = s[2]
                    if slot.in_rest is None:
                        return self.problem(
                            f"the quotation slot {e!r} must start its input "
                            f"side with a named rest")
            self.slots.append(slot)
        fun_slots = [sl for sl in self.slots if sl.kind == "fun"]
        if len(fun_slots) > 1:
            return self.problem("an effect takes at most one functional slot yet")
        # Slot output forms. A bare-rest slot output `..S` is a VALUE
        # (S1) exactly when the output elements are the slot output
        # rests, one per slot, in order, with at least two slots
        # (the compose shape: bi/bi2). Otherwise it is a STACK: the
        # rest is the statement's output rest and the body produces a
        # whole stack (slip/dip/sip/run/branch). Rest+values and
        # single-value outputs are always values.
        ptr_slots = [sl for sl in self.slots if sl.kind == "ptr"]
        out_rest_names = [e[2:] for e in self.out_elems
                          if _quot_rest_name(e) is not None]
        value_form = (len(ptr_slots) >= 2
                      and out_rest_names == [sl.out_rest for sl in ptr_slots]
                      and len(self.out_elems) == len(ptr_slots))
        for sl in self.slots:
            if sl.kind == "list":
                sl.form = "list"
            elif sl.kind == "ptr" and not sl.out_vals:
                sl.form = "value" if value_form else "stack"
            else:
                sl.form = "value"
        self.value_form = value_form
        self.scalar_in_vars = {
            e for e in self.in_elems
            if _parse_quot_slot(e) is None and _quot_rest_name(e) is None
            and e not in ("...", "∅")
        }
        # -- Named RHS hypotheses + nameable bound objects (C1). --
        # Bound-object sets mirror emission: slot hbody/hlookup
        # names as `_slot_with_items` generates them (active stack
        # slot is `hbody`, an untaken same-input arm is untyped),
        # constructed outputs expose out_code/out_body (numbered).
        def _elem_idents(elems):
            out = set()
            for e in elems:
                if _parse_quot_slot(e) is None:
                    out.update(_clause_idents(e))
                r = _quot_rest_name(e)
                if r is not None:
                    out.add(r)
            return out
        in_idents = _elem_idents(self.in_elems)
        out_idents = _elem_idents(self.out_elems)
        in_rest0 = (_quot_rest_name(self.in_elems[0])
                    if self.in_elems else None)
        if self.value_form:
            out_rest0 = in_rest0
        elif self.out_elems and _quot_rest_name(self.out_elems[0]):
            out_rest0 = _quot_rest_name(self.out_elems[0])
        else:
            out_rest0 = next(
                (r for r in (_quot_rest_name(e) for e in self.out_elems)
                 if r is not None), None)
        active_slot = next(
            (sl for sl in self.slots
             if sl.form == "stack" and sl.out_rest == out_rest0), None)
        hbody_names, hlookup_names = set(), set()
        slot_names = set()
        for sl in self.slots:
            if sl.kind == "fun":
                hbody_names.add("hbodyQ")
                hlookup_names.add("hlookupQ")
                slot_names.update({sl.code, sl.body})
                continue
            slot_names.update({sl.code, sl.body})
            for rn in (getattr(sl, "in_rest", None),
                       getattr(sl, "out_rest", None),
                       getattr(sl, "list_name", None)):
                if rn:
                    slot_names.add(rn)
            slot_names.update(
                v[2:] if v.startswith("..") else v
                for v in self._slot_out_value(sl))
            hlookup_names.add(f"hlookup{sl.code}")
            if sl.form == "stack":
                if sl is active_slot:
                    hbody_names.add("hbody")
                elif (active_slot is None
                        or sl.in_rest != active_slot.in_rest):
                    hbody_names.add(f"hbody{sl.letter}")
            else:
                hbody_names.add(f"hbody{sl.letter}")
        n_constructed = 0
        for e in self.out_elems:
            sform = _parse_quot_slot(e)
            if sform is None or sform[0] == "fun":
                continue
            if sform[0] in ("ptr", "ptr_val"):
                in_toks = sform[1].split()
                p_in = _quot_rest_name(in_toks[0])
                if sform[0] == "ptr":
                    out_toks = sform[2].split()
                    p_out = _quot_rest_name(out_toks[0])
                    matched = any(
                        sl.kind == "ptr" and sl.in_rest == p_in
                        and sl.in_vals == in_toks[1:]
                        and sl.out_rest == p_out
                        and sl.out_vals == out_toks[1:]
                        for sl in self.slots)
                else:
                    matched = any(
                        sl.kind == "ptr_val" and sl.in_rest == p_in
                        and sl.in_vals == in_toks[1:]
                        and sl.out_val == sform[2]
                        for sl in self.slots)
                if not matched:
                    n_constructed += 1
            elif sform[0] in ("seq", "list", "cons_out", "var",
                              "seq_head", "seq_last"):
                n_constructed += 1
        out_names = set()
        for k in range(n_constructed):
            suf = "" if k == 0 else str(k)
            out_names.update({f"out_code{suf}", f"out_body{suf}"})
        self._constructed_outputs = n_constructed
        input_bound = ({"defs", "qq"} | in_idents | slot_names
                       | hbody_names | hlookup_names)
        if self._unnamed_conds:
            input_bound.add("hw")
        output_bound = (out_names | (out_idents - in_idents)) - input_bound
        bound_all = (input_bound | output_bound | out_idents
                     | {"rest"} | {h for h, _ in self.named_hyps})
        self._bound_objects = (hbody_names | hlookup_names | slot_names
                               | out_names
                               | {h for h, _ in self.named_hyps})
        # Strict bound objects: naming one in a clause makes it raw
        # Lean / named-hypothesis territory. Rests, list names, and
        # slot output values are ordinary effect variables (branch
        # flag `B`, `#E`) and stay in unnamed requires/ensures.
        self._strict_bound_objects = (
            hbody_names | hlookup_names | out_names
            | {sl.code for sl in self.slots}
            | {sl.body for sl in self.slots}
            | {h for h, _ in self.named_hyps})

        def validate_clause(text, where, strict_upper=True):
            """Reserved/unbound-name validation for raw clause text.
            Returns the referenced idents, or None after recording
            a problem. `strict_upper` (named hypotheses and
            bound-object ensures) also rejects effect-variable-shaped
            unbound names; ordinary equational ensures / unnamed
            requires keep the pre-C1 behavior there (snapshot
            segment effects legitimately reference outer-effect
            variables their segment picture does not bind), while
            reserved bound-object names are always checked."""
            # Scope-aware: binder-local names (∀/∃/fun, e.g.
            # restating an hbody contract with its R0/qq0) are
            # not unbound references inside their scope, but a
            # free occurrence outside it still is.
            refs = _clause_free_idents(text)
            for r in refs:
                if _RESERVED_BOUND_RE.match(r) and r not in bound_all:
                    self.problem(
                        f"{where} references {r!r}, which this effect "
                        f"does not bind (bound objects here: "
                        f"{', '.join(sorted(self._bound_objects)) or 'none'}"
                        f"); an unbound bound-object name is never "
                        f"silently quantified")
                    return None
                if (strict_upper
                        and re.fullmatch(r"[A-Z][A-Z0-9_']*", r)
                        and r not in bound_all
                        and r not in _KNOWN_LEAN_HEADS):
                    self.problem(
                        f"{where} references {r!r}, which is not an "
                        f"input, output, rest, or bound object of "
                        f"this effect; an unbound name would be "
                        f"silently quantified")
                    return None
            return refs

        public = not self.name.startswith("_")
        # Existing input/generated binder names, before named
        # hypotheses join: a hypothesis named e.g. `hbody` must
        # collide with the generated body-contract binder, not
        # be subtracted away as a named hypothesis itself.
        existing_binders = (input_bound | output_bound | out_idents
                            | {"rest"})
        for hname, prop in self.named_hyps:
            if hname in existing_binders:
                return self.problem(
                    f"named hypothesis {hname} collides with a bound "
                    f"name of this effect; rename the hypothesis")
            refs = validate_clause(
                prop, f"named hypothesis {hname}")
            if refs is None:
                return False
            refset = set(refs)
            if refset & {n for n in out_names
                         if n.startswith("out_body")}:
                return self.problem(
                    f"named hypothesis {hname} references the output "
                    f"body, which is existential in the postcondition "
                    f"and not in scope in requires; state the "
                    f"relation ensures-side over out_body instead")
            if public:
                bad_out = sorted(refset & output_bound)
                bad_internal = sorted(
                    r for r in refset if _INTERNAL_BOUND_RE.match(r))
                if bad_out or bad_internal:
                    return self.problem(
                        f"named hypothesis {hname} is hypothesis "
                        f"laundering: it references "
                        f"{', '.join(bad_out + bad_internal)}, which "
                        f"is output/internal construction, not an "
                        f"input of {self.name}; a public requires "
                        f"hypothesis must be over its own inputs "
                        f"(state output relations in ensures)")
                if not (refset & input_bound):
                    return self.problem(
                        f"named hypothesis {hname} references no "
                        f"input of {self.name} (input variables, "
                        f"rests, slot bodies/hbody, or defs); a "
                        f"public requires hypothesis over nothing "
                        f"the caller supplies is laundering -- state "
                        f"it ensures-side or admit with @by-axiom")
        self._validate_clause = validate_clause
        # `where` / `ensures`: equational clauses only. Grammar gate
        # (W3): an ensures LHS must not be an input variable.
        # `rand`/`getc` keep their `where` range as an `ensures`
        # condition (an inequality, not equations): it rides the
        # macro statement verbatim, translated.
        if self.where_text is not None and self.name in ("rand", "getc"):
            try:
                self.ensures_lean = translate_expr(self.where_text)
            except ExprError as ex:
                return self.problem(str(ex))
            self.where_eqs = []
        elif self.where_text is not None and (
                set(_clause_idents(self.where_text))
                & (self._strict_bound_objects | {"defs"})
                or any(_RESERVED_BOUND_RE.match(r)
                       for r in _clause_idents(self.where_text))):
            # Bound-object ensures (C1): raw Lean over hbody*/slot
            # bodies/out_code/out_body/defs/named hypotheses, never
            # FF-translated and never output-substituted.
            if self._validate_clause(self.where_text, "ensures") is None:
                return False
            try:
                _check_lean_safe(self.where_text, "ensures clause")
            except ValueError as ex:
                return self.problem(str(ex))
            self.ensures_lean_raw = self.where_text.strip()
            self.where_eqs = []
        elif self.where_text is not None:
            if self._validate_clause(self.where_text, "ensures",
                                     strict_upper=False) is None:
                return False
            try:
                self.where_eqs = parse_where_clauses(self.where_text)
            except ValueError as ex:
                # Raw-inequality `ensures` (e.g. an error bound): the
                # where text is not equational clauses, so it cannot
                # be output-substituted; it rides the macro statement
                # verbatim as a Lean term instead (the macro's
                # `ensures` accepts any term). Only the
                # "not an equation" failure falls back here; other
                # parse errors (empty conjunct, non-variable LHS)
                # still fail loudly.
                if "is not an equation" in str(ex):
                    try:
                        self.ensures_lean = translate_expr(self.where_text)
                    except ExprError as ex:
                        if "unfloored real division" in str(ex):
                            return self.problem(str(ex))
                        self.ensures_lean_raw = self.where_text.strip()
                    self.where_eqs = []
                else:
                    return self.problem(str(ex))
            in_vars = set()
            for e in self.in_elems:
                if _parse_quot_slot(e) is None and _quot_rest_name(e) is None:
                    in_vars.add(e)
            for lhs, _rhs in self.where_eqs:
                if lhs in in_vars:
                    return self.problem(
                        f"where cannot constrain {lhs!r}, which is an input")
        # `when` / `requires` condition (unnamed segments only;
        # named hypotheses ride as `with` binders at emission).
        if self._unnamed_conds:
            cond_parts = []
            for seg in self._unnamed_conds:
                refs = self._validate_clause(seg, "requires",
                                             strict_upper=False)
                if refs is None:
                    return False
                bad = sorted(set(refs) & self._strict_bound_objects)
                if bad:
                    return self.problem(
                        f"unnamed requires references bound object "
                        f"{bad[0]!r}; state it as a named hypothesis "
                        f"`requires hname : <prop over {bad[0]}>`")
                unsat = _manifestly_unsat_source(seg)
                if unsat:
                    return self.problem(
                        f"requires condition {seg!r} is manifestly "
                        f"unsatisfiable ({unsat}); a vacuous hypothesis "
                        f"can never count as proven")
                try:
                    cond_parts.append(translate_expr(seg))
                except ExprError as ex:
                    return self.problem(str(ex))
            self.cond_lean = " ∧ ".join(
                f"({c})" if len(cond_parts) > 1 else c
                for c in cond_parts)
        # Recursive frontier deps (self code vars + hself hyps).
        self.deps = gen.frontier_deps(self.name)
        return True

    # -- statement building ------------------------------------------------

    def _slot_out_value(self, slot):
        """The slot's output value name(s) at the statement level, for
        a value-form slot. A bare-rest output `..S` is a single value,
        named by uppercasing the rest + "1" (S1, T1 -- the macro's
        termElems splits juxtaposed elements only for uppercase-led
        chains). A rest+values output `..R C` names its values
        directly. A single-value output names it directly (a single
        letter uppercases + "1": B -> B1)."""
        if slot.kind == "ptr":
            if slot.out_vals:
                return list(slot.out_vals)
            return [slot.out_rest.upper() + "1"]
        if slot.kind == "ptr_val":
            v = slot.out_val
            if re.fullmatch(r"[A-Za-z]", v):
                return [v.upper() + "1"]
            return [v]
        return []

    def _value_rename_map(self):
        """Slot output names as written in the effect -> their
        statement-level value names. Applied (whole-word) when
        translating `where` right-hand sides and output elements, so
        a where-eq over a slot output (or_else's `B`, `C`) names the
        renamed values (B1, C1)."""
        ren = {}
        for sl in self.slots:
            if sl.kind == "ptr" and not sl.out_vals:
                ren[sl.out_rest] = sl.out_rest.upper() + "1"
                ren[sl.out_rest.lower()] = sl.out_rest.upper() + "1"
            elif sl.kind == "ptr_val":
                v = sl.out_val
                if re.fullmatch(r"[A-Za-z]", v):
                    ren[v] = v.upper() + "1"
                    ren[v.lower()] = v.upper() + "1"
        return ren

    def _rest_names_in_scope(self):
        """Named rests available on input (`..R`, `..E`) plus `[..A]` list slots."""
        names = set()
        for e in self.in_elems:
            r = _quot_rest_name(e)
            if r is not None:
                names.add(r)
        for sl in self.slots:
            if sl.kind == "list" and sl.list_name:
                names.add(sl.list_name)
        return names

    def _find_slot(self, q_text):
        """Find the input quotation slot matching `q_text` (handling shorthand
        `[A B -- C]` against expanded `[..R A B -- ..R C]`)."""
        s = _parse_quot_slot(q_text)
        if s is None:
            return None
        if s[0] == "ptr":
            in_r, in_vs = _parse_slot_side(s[1])
            out_r, out_vs = _parse_slot_side(s[2])
            for sl in self.slots:
                if (sl.kind == "ptr"
                        and sl.in_rest == in_r
                        and sl.in_vals == in_vs
                        and sl.out_rest == out_r
                        and sl.out_vals == out_vs):
                    return sl
        elif s[0] == "ptr_val":
            in_r, in_vs = _parse_slot_side(s[1])
            for sl in self.slots:
                if (sl.kind == "ptr_val"
                        and sl.in_rest == in_r
                        and sl.in_vals == in_vs
                        and sl.out_val == s[2]):
                    return sl
        elif s[0] == "ptr_short":
            in_vs = s[1].split()
            out_v = s[2]
            for sl in self.slots:
                if (sl.kind == "ptr"
                        and sl.in_rest == sl.out_rest
                        and sl.in_vals == in_vs
                        and sl.out_vals == [out_v]):
                    return sl
                if (sl.kind == "ptr_val"
                        and sl.in_vals == in_vs
                        and sl.out_val == out_v):
                    return sl
        return None

    def _resolve_fold_quot(self, q_text):
        """Resolve a fold operator quotation `[A B -- C]` to its input slot's
        body variable and mark the slot as a fold operator."""
        sl = self._find_slot(q_text)
        if sl is None:
            return None
        sl.is_fold_op = True
        return sl.body

    def _generic_body_hyp(self, slot):
        """The generic body contract for a value-form quot slot:
        `forall` over the frame R0 and queue qq0, the slot's declared
        inputs on top of the frame, the slot's outputs on top of the
        frame. No dispatch stack is computed -- the unifier derives it.
        When the slot's input vars are local pattern variables (e.g.,
        `[A B -- C]` in a fold), bind them locally (`∀` inputs, `∃` output)
        instead of referencing outer stack variables."""
        in_vals = [f"({translate_expr(v)})" for v in reversed(slot.in_vals)]
        in_stack = " :: ".join(in_vals + ["R0"]) if in_vals else "R0"
        out_val_names = self._slot_out_value(slot)
        out_stack = "R0"
        for v in out_val_names:
            r = _quot_rest_name(v)
            out_stack = (f"({r} ++ {out_stack})" if r is not None
                         else f"({v}) :: {out_stack}")
        local_vars = [v for v in slot.in_vals
                      if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", v)
                      and (getattr(slot, "is_fold_op", False)
                           or v not in getattr(self, "scalar_in_vars", set()))]
        if local_vars:
            local_in = f"({' '.join(local_vars)} : Int) "
            # Only genuinely fresh outputs are existentially bound:
            # an output that coincides with a quotation input (bound
            # by the ∀ above) or a captured outer variable is
            # referenced directly in out_stack, not shadowed by a
            # fresh ∃.
            fresh_outs = [v for v in out_val_names
                          if v not in local_vars
                          and _quot_rest_name(v) is None
                          and v not in getattr(self, "scalar_in_vars", set())]
            out_ex = (f"∃ ({' '.join(fresh_outs)} : Int), "
                      if fresh_outs else "")
        else:
            local_in = ""
            out_ex = ""
        return (f"(hbody{slot.letter} : ∀ {local_in}(R0 qq0 : Stack), {out_ex}Spec {slot.body} "
                f"(fun st qu _ _ acts d => st = {in_stack} ∧ qu = qq0 ∧ "
                f"acts = [] ∧ d = defs) "
                f"(fun s' q' acts' d' => s' = {out_stack} ∧ q' = qq0 ∧ "
                f"acts' = [] ∧ d' = defs))")

    def _generic_list_hyp(self, slot):
        """The generic body contract for a `[..A]` list-quotation slot:
        evaluating the quotation pushes `A : Stack` onto the frame.
        Sequence patterns: `[H ..T]` pushes `T ++ [H]` (top-first),
        `[..H T]` pushes `T :: H`."""
        if getattr(slot, "pat_kind", None) == "seq_head":
            pushed = f"({slot.list_name} ++ [{slot.pat_val}])"
        elif getattr(slot, "pat_kind", None) == "seq_last":
            pushed = f"({slot.pat_val} :: {slot.list_name})"
        else:
            pushed = slot.list_name
        return (f"(hbody{slot.letter} : ∀ (R0 qq0 : Stack), Spec {slot.body} "
                f"(fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ "
                f"acts = [] ∧ d = defs) "
                f"(fun s' q' acts' d' => s' = {pushed} ++ R0 ∧ q' = qq0 ∧ "
                f"acts' = [] ∧ d' = defs))")

    def _slot_with_items(self, active_stack_slot, stack_rests):
        """Return (slot_binders, slot_hyps) for ptr/ptr_val/list slots."""
        binders = []
        hyps = []
        list_names = [sl.list_name for sl in self.slots if sl.kind == "list"]
        # Rest-valued slot outputs (`[..F -- ..F ..O]`) bind their
        # sequence rest as a Stack.
        for sl in self.slots:
            for v in getattr(sl, "out_vals", []):
                r = _quot_rest_name(v)
                if r is not None and r not in list_names:
                    list_names.append(r)
        if list_names:
            binders.append(f"({' '.join(list_names)} : Stack)")
        body_binders = [sl.body for sl in self.slots
                        if sl.kind in ("ptr", "ptr_val", "list")]
        if body_binders:
            binders.append(f"({' '.join(body_binders)} : List Tok)")
        # Slot rests not bound by the statement picture (compose's
        # F/S/T) bind as Stacks here.
        stmt_rests = {_quot_rest_name(e)
                      for e in self.in_elems + self.out_elems}
        extra_rests = []
        for sl in self.slots:
            for rn in (getattr(sl, "in_rest", None),
                       getattr(sl, "out_rest", None)):
                if (rn and rn != "rest" and rn not in stmt_rests
                        and rn not in stack_rests
                        and rn not in list_names
                        and rn not in extra_rests):
                    extra_rests.append(rn)
        if stack_rests or extra_rests:
            binders.append(
                f"({' '.join(stack_rests + extra_rests)} : Stack)")
        for sl in self.slots:
            if sl.kind in ("ptr", "ptr_val", "list"):
                hyps.append(
                    f"(hlookup{sl.code} : dispatchBody defs {sl.code} = some {sl.body})")
        for sl in self.slots:
            if sl.kind not in ("ptr", "ptr_val", "list"):
                continue
            if sl.kind == "list":
                hyps.append(self._generic_list_hyp(sl))
            elif sl.form == "stack":
                # The active slot carries its body contract under
                # the legacy `hbody` name. A non-active slot is
                # omitted only when it is an established untaken
                # arm: it shares the active slot's input rest, as
                # in branch's split effects, where exactly one of
                # the two same-input quotations runs. The untaken
                # arm must stay untyped: requiring its contract
                # strands recursive literal bodies in induction
                # proofs (cdw/!/ilb) and defeats short-circuit
                # composition (or_else/and_also sealing debt).
                # Every other non-active slot keeps its contract:
                # compose/in construct their output from two input
                # quotations and neither slot is active, and a
                # sequential combinator
                # (`..R [..R -- ..S] [..S -- ..T] == ..T`) runs the
                # first slot before the active second one, whose
                # input rest differs.
                if sl is active_stack_slot:
                    hyps.append(self._generic_stack_hyp(sl, "hbody"))
                elif (active_stack_slot is None
                        or sl.in_rest != active_stack_slot.in_rest):
                    hyps.append(self._generic_stack_hyp(
                        sl, f"hbody{sl.letter}"))
            else:
                hyps.append(self._generic_body_hyp(sl))
        return binders, hyps

    def _generic_stack_hyp(self, slot, hyp_name="hbody"):
        """The generic body contract for a stack-form quot slot (its
        output rest is the statement's output rest): the slot's
        named rests are bound, and only the queue qq0 is quantified
        over. The body transforms the declared input stack (its
        input values on the named input rest) into the named output
        stack, preserving whatever queue it runs under -- the queue
        quantifier is load-bearing because a combinator like `slip`
        runs the body with the preserved element riding the queue
        (`qu = B :: qq`), a picture a `qu = qq` hypothesis does
        not cover. Quantifying over fresh input/output stacks
        instead (the pre-2026-12-22 form) made the hypothesis
        unsatisfiable for every body: it demanded one body produce
        every output stack from the same input."""
        in_vals = [f"({translate_expr(v)})" for v in reversed(slot.in_vals)]
        in_stack = " :: ".join(in_vals + [slot.in_rest]) if in_vals else slot.in_rest
        # Generated binders must be fresh against the names the
        # inserted rests/values reference: a rest named e.g. `s'`
        # or `qq0` would otherwise be captured by the lambda/queue
        # binder and silently drop the declared rest constraint
        # (`s' = s'`).
        referenced = {slot.in_rest, slot.out_rest, slot.body, "defs"}
        for v in slot.in_vals:
            referenced.update(re.findall(r"[A-Za-z_][A-Za-z0-9_']*", v))

        def fresh(base):
            name = base
            while name in referenced:
                name += "_"
            referenced.add(name)
            return name

        qq0, st, qu, acts, d = (fresh(n) for n in
                                ("qq0", "st", "qu", "acts", "d"))
        s2, q2, acts2, d2 = (fresh(n) for n in ("s'", "q'", "acts'", "d'"))
        return (f"({hyp_name} : ∀ ({qq0} : Stack), Spec {slot.body} "
                f"(fun {st} {qu} _ _ {acts} {d} => {st} = {in_stack} ∧ "
                f"{qu} = {qq0} ∧ {acts} = [] ∧ {d} = defs) "
                f"(fun {s2} {q2} {acts2} {d2} => {s2} = {slot.out_rest} ∧ "
                f"{q2} = {qq0} ∧ {acts2} = [] ∧ {d2} = defs))")

    def _fun_slot_items(self):
        """Per-fun-slot `(binder, hbody, hlookup)` strings: the body
        contract is already generic (forall over X, frame, queue)."""
        items = []
        for slot in self.slots:
            if slot.kind != "fun":
                continue
            items.append((
                f"({slot.f} : Int → Int) ({slot.body} : List Tok)",
                f"(hbody{slot.code} : ∀ (X : Int) (R qr : Stack), {self.head} {slot.body} "
                f"(fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ "
                f"acts = [] ∧ d = defs) "
                f"(fun s' q' acts' d' => s' = ({slot.f} X) :: X :: R ∧ q' = qr ∧ "
                f"acts' = [] ∧ d' = defs))",
                f"(hlookup{slot.code} : dispatchBody defs {slot.code} = some {slot.body})"))
        return items

    def _rec_prog_parts(self):
        """Recursive Prog assembly: self code binders, lit code
        binders, `hself`/`hlookup` hypotheses, and the Prog
        application. Returns (binder_items, hself_hyps, hlit_hyps,
        prog_app), or None after recording a problem."""
        gen = self.gen
        binder_items = [f"({v} : Int)" for v in
                        [f"self_{lean_name(r)}" for r in self.deps]]
        prog_app = self._prog_app()
        hself_hyps = []
        hlit_hyps = []
        for k, b in enumerate(self._rec_lit_bodies()):
            hlit_hyps.append(f"(hlookupLit{k} : dispatchBody defs lit{k} = some {b})")
        n_lits = len(self._rec_lit_bodies())
        if n_lits:
            binder_items.append(
                f"({' '.join(f'lit{k}' for k in range(n_lits))} : Int)")
        for r in self.deps:
            rln = lean_name(r)
            try:
                got_r = gen.compute_prog(r)
            except ValueError as ex:
                return self.problem(str(ex))
            _r_prog, r_lits, r_raw_lits = got_r
            r_self_args = "".join(f" {s}" for s in gen.prog_self_vars.get(r, []))
            if r == self.name:
                lit_args = "".join(f" lit{k}" for k in range(n_lits))
                hself_hyps.append(
                    f"(hself_{rln} : dispatchBody defs {_self_var(r)} = some ({rln}Prog{r_self_args}{lit_args}))")
                continue
            r_prefix = f"{rln}_lit"
            r_bodies = []
            for k, raw in enumerate(r_raw_lits):
                body_prog = r_lits[k]
                if (len(raw) == 1 and isinstance(raw[0], str)
                        and raw[0] in gen.defs and raw[0] not in PRIMS):
                    w = raw[0]
                    if _is_rec_single_word(raw, body_prog, gen.defs, gen.frontier):
                        r_bodies.append(
                            "[" + ", ".join(_tok_lean(t) for t in body_prog) + "]")
                        try:
                            gen.compute_prog(w)
                        except ValueError as ex:
                            return self.problem(str(ex))
                        continue
                    try:
                        r_bodies.append(_word_prog_app(w, gen, r_raw_lits))
                    except ValueError as ex:
                        return self.problem(str(ex))
                    try:
                        gen.compute_prog(w)
                    except ValueError as ex:
                        return self.problem(str(ex))
                    continue
                elif len(raw) == 1 and isinstance(raw[0], str) and raw[0] in PRIMS:
                    r_bodies.append(f"[{PRIMS[raw[0]]}]")
                else:
                    r_bodies.append(
                        "[" + ", ".join(_tok_lean_renamed(t, r_prefix)
                                        for t in body_prog) + "]")
            r_args = "".join(f" {r_prefix}{k}" for k in range(len(r_bodies)))
            hself_hyps.append(
                f"(hself_{rln} : dispatchBody defs {_self_var(r)} = some ({rln}Prog{r_self_args}{r_args}))")
            for k, b in enumerate(r_bodies):
                hlit_hyps.append(
                    f"(hlookup{rln}Lit{k} : dispatchBody defs {r_prefix}{k} = some {b})")
            if r_bodies:
                binder_items.append(
                    f"({' '.join(f'{r_prefix}{k}' for k in range(len(r_bodies)))} : Int)")
        return (binder_items, hself_hyps, hlit_hyps, prog_app)

    def _rec_lit_bodies(self):
        """The word's own literal bodies, as rendered for the rec
        path (same bodies as the plain path)."""
        return self.spec_lit_bodies

    def _prog_app(self):
        if self.prog_app_override is not None:
            return self.prog_app_override
        lits = self.gen.prog_lits.get(self.name, [])
        self_args = "".join(f" {v}" for v in self.gen.prog_self_vars.get(self.name, []))
        lit_args = "".join(f" lit{i}" for i in range(len(lits)))
        return f"{self.ln}Prog{self_args}{lit_args}"

    def _needs_peel_guide(self, out_vals_btt):
        """A where-eq substituted a compound (non-if) term into the
        output (closer): the macro's bare `fbm_verify` thrashes, so
        the word's own Prog rides as the dep list. If-exprs are
        C-lifted (or stay inline for bare tests), so they never
        trigger this. Never for a recursive word: unfolding a self
        Prog loops in whnf."""
        if not self.where_eqs:
            return False
        if self.deps:
            return False
        return any(_is_compound_out_elem(e) and not e.startswith("(if ")
                   for e in out_vals_btt)

    def _spec_lit_hyps(self):
        return [f"(hlookupLit{k} : dispatchBody defs lit{k} = some {b})"
                for k, b in enumerate(self.spec_lit_bodies)]

    # -- emission ----------------------------------------------------------

    def _allow_suffix(self):
        """Trailing `allow [...]` allowance (probe encoding), or ""
        in ambient mode. Only default-proved theorems carry it: the
        macro rejects `allow` beside a proof clause, because
        `@by-proof` is statically scanned (task 3.4) and
        `@by-induction` skeletons/axioms are not
        allowance-restricted (recorded limit, design D3)."""
        if self.allowance_names is None:
            return ""
        return f" allow [{', '.join(self.allowance_names)}]"

    def emit(self):
        """Write the doc comment and the `fbm_effect` declaration.
        Returns True when a declaration was emitted."""
        # Capability-combination validation runs before emission-path
        # selection, so shape/quot admissions cannot bypass it.
        if "CONS" in self.caps and self.is_error:
            return self.problem(
                "+CONS cannot combine with an ERROR effect "
                "(statement kinds are mutually exclusive)")
        if "CONS" in self.caps and "IO" in self.caps:
            return self.problem(
                "+CONS cannot combine with +IO yet (statement kinds "
                "are mutually exclusive); split the word or admit "
                "the constructing/printing halves separately")
        if "IO" in self.caps and self.is_error:
            return self.problem(
                "+IO cannot combine with an ERROR effect "
                "(statement kinds are mutually exclusive)")
        if "CONS" in self.caps and self.name in (
                "eval", "?", "rand", "clock", "getc", "exit"):
            return self.problem(
                f"+CONS cannot combine with the {self.name} "
                "quotation/io/exit statement kind; declare +CONS "
                "on the constructing caller")
        if self.by_shape is not None and not self.force_general:
            return self._emit_shape()
        if self.name in ("eval", "cons", "?") and not self.force_general:
            return self._emit_quot()
        return self._emit_general()

    def _emit_shape(self):
        """Bare `fbm_effect` for a @by-shape word: a shape-only axiom.
        Emits the Prog (with a minimal `with` clause binding only the
        Prog's own args) and the stack shape, with every quotation
        rendered as an opaque variable (so the macro sees no slots and
        takes the straight-line path). No requires, no ensures, and no
        callee/`hself` hypotheses -- the statement is just the shape."""
        name = self.name
        prog = self._prog_app()
        suffix = self.suffix
        # Minimal `with` clause: only the Prog's own args (self/lit
        # vars), already rendered as `(name : Int)` binders.
        with_items = self.gen.prog_lit_params.get(name, "").strip()
        # Render the shape: rests as `.. R`, quotations as opaque
        # variables (the same quotation text reuses the same variable,
        # preserving a pass-through), anything else via translate_expr.
        used = set(_effect_vars(self.in_elems + self.out_elems))
        opaque = {}
        counter = [0]

        def render(e):
            if e.startswith(".."):
                return f".. {e[2:]}"
            if e.startswith("[") and e.endswith("]"):
                if e not in opaque:
                    while True:
                        v = f"Qshape{counter[0]}"
                        counter[0] += 1
                        if v not in used:
                            break
                    opaque[e] = v
                    used.add(v)
                return opaque[e]
            if e in ("...", "∅"):
                return e
            return translate_expr(e)

        try:
            ins = " ".join(render(e) for e in self.in_elems)
            outs = " ".join(render(e) for e in self.out_elems)
        except (ExprError, ValueError) as ex:
            return self.problem(str(ex))
        constructed = [e for e in self.out_elems
                       if e.startswith("[") and e not in self.in_elems]
        if constructed and "CONS" not in self.caps:
            return self.problem(
                "constructed quotation output "
                f"{constructed[0]} allocates quotations: declare "
                "+CONS on the @effect line")
        just = self.by_shape.replace("\\", "\\\\").replace('"', '\\"')
        parts = [f"fbm_effect {self.theorem_name or f'{self.ln}_effect{suffix}'}", prog]
        if with_items:
            parts.append("with " + with_items)
        if "CONS" in self.caps:
            # Shape admission still carries the extension post.
            parts.append("grow")
        parts.append(f'@by-shape "{just}"')
        self.out_lines.append(f"-- ASSUMED: {self.by_shape}")
        self.out_lines.append(self.doc_override or
                              f"/- {name}: @effect {self.effect_body} -/")
        self.out_lines.append(" ".join(parts)
                               + " : " + ins
                               + " == " + outs)
        return True

    def _emit_quot(self):
        if self.name == "cons" and "CONS" not in self.caps:
            return self.problem(
                "cons allocates a quotation body: declare +CONS on "
                "the @effect line")
        if self.name in ("eval", "?") and "CONS" in self.caps:
            return self.problem(
                f"+CONS on {self.name}: the quotation body contract "
                "pins d' = defs, so defs growth is not expressible "
                "here; declare +CONS on the constructing caller")
        """`fbm_effect` for a quotation primitive: `eval`, `cons`, `?`.
        The statement fields come straight from the parsed effect."""
        name = self.name
        # Input rest: the first input element.
        in_rest = _quot_rest_name(self.in_elems[0]) if self.in_elems else None
        if in_rest is None:
            return self.problem(f"{name!r} needs a named input rest")
        prog = self._prog_app()
        suffix = self.suffix
        # The proof clause rides before the colon (macro grammar order),
        # exactly as in `_emit_general`.
        just = self.by_assume if self.by_assume is not None else self.by_shape
        clause = ""
        if just is not None:
            self.out_lines.append(f"-- ASSUMED: {just}")
            esc = just.replace("\\", "\\\\").replace('"', '\\"')
            clause = f' @by-axiom "{esc}"'
        if name == "eval":
            if len(self.in_elems) != 2 or len(self.out_elems) != 1:
                return self.problem("eval needs `..R [..R -- ..S] == ..S`")
            slot = _parse_quot_slot(self.in_elems[1])
            if slot is None or slot[0] != "ptr":
                return self.problem("eval needs a `[..R -- ..S]` slot")
            _in_rest, _in_vals = _parse_slot_side(slot[1])
            out_rest, _out_vals = _parse_slot_side(slot[2])
            if out_rest is None:
                return self.problem("eval needs a bare-rest slot output")
            stmt = (f"fbm_effect {self.ln}_effect{suffix} {prog}{clause} : "
                    f".. {in_rest} [.. {in_rest} => .. {out_rest}] == .. {out_rest}")
        elif name == "cons":
            if len(self.in_elems) != 3 or len(self.out_elems) != 2:
                return self.problem("cons needs `..R A [B] == ..R [A B]`")
            a = self.in_elems[1]
            slot = _parse_quot_slot(self.in_elems[2])
            if slot is None or slot[0] != "var":
                return self.problem("cons needs a `[B]` quotation variable")
            b = slot[1]
            stmt = (f"fbm_effect {self.ln}_effect{suffix} {prog}{clause} : "
                    f".. {in_rest} {a} [{b}] == .. {in_rest} [{a} {b}]")
        else:  # "?"
            if len(self.in_elems) != 3 or len(self.out_elems) != 1:
                return self.problem("? needs `..R F [..R -- ..S] == ..S`")
            flag = self.in_elems[1]
            slot = _parse_quot_slot(self.in_elems[2])
            if slot is None or slot[0] != "ptr":
                return self.problem("? needs a `[..R -- ..S]` slot")
            _in_rest, _in_vals = _parse_slot_side(slot[1])
            out_rest, _out_vals = _parse_slot_side(slot[2])
            if out_rest is None:
                return self.problem("? needs a bare-rest slot output")
            if self.cond_lean is None:
                return self.problem("? needs a `requires` condition on the flag")
            # The output rest is the STATEMENT's output rest (mirror
            # the old generator's `_prepare_quot_cond`): in the discard case
            # the quotation never runs, so the stack is the input
            # rest -- the slot's output rest is not the statement
            # output. (The old code used the slot rest for both
            # cases, emitting `.. S` for the `== ..R` discard arm,
            # which Lean rightly refuses with `GOAL: R = S`.)
            stmt_out = (_quot_rest_name(self.out_elems[0])
                        if self.out_elems else None)
            if "≠" in self.cond_lean:
                if stmt_out is None:
                    stmt_out = out_rest
                if stmt_out != out_rest:
                    return self.problem(
                        "? run case needs the statement output to be "
                        "the slot output rest")
            else:
                if "= 0" not in self.cond_lean:
                    return self.problem(
                        "? needs `requires F != 0` (run) or "
                        "`requires F == 0` (discard)")
                if stmt_out is None:
                    stmt_out = in_rest
            stmt = (f"fbm_effect {self.ln}_effect{suffix} {prog} "
                    f"requires {self.cond_lean}{clause} : "
                    f".. {in_rest} {flag} [.. {in_rest} => .. {stmt_out}] "
                    f"== .. {stmt_out}")
        # An imported quotation primitive is trusted (proved in its own
        # file's run), so it emits the same statement as an axiom. The
        # local path still emits a bare theorem (proved below).
        self.out_lines.append(f"/- {self.name}: @effect {self.effect_body} -/")
        self.out_lines.append(stmt + self._allow_suffix())
        return True

    def _emit_general(self):
        gen = self.gen
        # --- input stack: `.. R` (and optional second rest `.. E`) + elements, slots -> code vars. ---
        in_rest = None
        in_rest2 = None
        if self.in_elems:
            in_rest = _quot_rest_name(self.in_elems[0])
        if in_rest is not None and len(self.in_elems) > 1:
            r2 = _quot_rest_name(self.in_elems[1])
            if r2 is not None:
                if r2 == in_rest:
                    return self.problem(f"duplicate input rest ..{r2}")
                in_rest2 = r2
        ins = []
        if in_rest is not None:
            ins.append(f".. {in_rest}")
        if in_rest2 is not None:
            ins.append(f".. {in_rest2}")
        slot_by_pos = {}
        for i, e in enumerate(self.in_elems):
            if _parse_quot_slot(e) is not None:
                slot_by_pos[i] = e
        for i, e in enumerate(self.in_elems):
            if i == 0 and in_rest is not None:
                continue
            if i == 1 and in_rest2 is not None:
                continue
            s = _parse_quot_slot(e)
            if s is not None:
                slot = next(sl for sl in self.slots if sl.pos == i)
                ins.append(slot.code)
                continue
            if e in ("...", "∅"):
                # Stack markers, not expressions: the anonymous rest
                # (`...`) and the empty stack (`∅`) ride as-is.
                ins.append(e)
                continue
            try:
                ins.append(translate_expr(e))
            except ExprError as ex:
                return self.problem(str(ex))
        # --- output stack: where-substitution + C-lift, in head-top
        # order (top first) so C-vars number C0, C1, ... from the top. ---
        # The output rest: in value form it is the input rest (the
        # slot rests ride as values); in stack form it is the first
        # output element's rest (the active slot's output rest).
        ren = self._value_rename_map()

        def _rename(s):
            # Rename scalar references only outside `[...]` spans: a
            # fold quotation's pattern variables (e.g. `[A B -- C]`
            # in `foldr([A B -- C], ..E, Z)`) must keep their names,
            # or the slot lookup in translate_expr fails to match the
            # stored slot. Renaming outside brackets (or_else's B/C
            # -> B1/C1) is unaffected.
            def _plain(seg):
                for k, v in ren.items():
                    seg = re.sub(rf"\b{re.escape(k)}\b", v, seg)
                return seg
            out = []
            depth = 0
            seg_start = 0
            for idx, ch in enumerate(s):
                if ch == "[":
                    if depth == 0:
                        out.append(_plain(s[seg_start:idx]))
                        seg_start = idx
                    depth += 1
                elif ch == "]" and depth > 0:
                    depth -= 1
                    if depth == 0:
                        out.append(s[seg_start:idx + 1])
                        seg_start = idx + 1
            if depth == 0:
                out.append(_plain(s[seg_start:]))
            else:
                # Unbalanced `[`: leave the remainder unrenamed
                # rather than rewriting inside a bracket.
                out.append(s[seg_start:])
            return "".join(out)

        rest_names = self._rest_names_in_scope()
        wit = {}
        for lhs, rhs in self.where_eqs:
            try:
                wit[lhs] = translate_expr(
                    _rename(rhs),
                    slot_lookup=self._resolve_fold_quot,
                    rest_names=rest_names)
            except ExprError as ex:
                return self.problem(str(ex))
        out_rest = None
        if self.out_elems and not self.is_error:
            first_rest = _quot_rest_name(self.out_elems[0])
            if self.value_form:
                out_rest = in_rest
            elif first_rest is not None:
                out_rest = first_rest
            else:
                # A non-leading rest (pushtop's `A ..R`): the rest
                # element anywhere in the outputs.
                for e in self.out_elems:
                    r = _quot_rest_name(e)
                    if r is not None:
                        out_rest = r
                        break
        stack_rests = [sl.out_rest for sl in self.slots if sl.form == "stack"]
        active_stack_slot = None
        if out_rest is not None:
            for sl in self.slots:
                if sl.form == "stack" and sl.out_rest == out_rest:
                    active_stack_slot = sl
                    break
        # Translate output values (bottom-to-top), then C-lift ifs.
        # Sequence-slot outputs (Design A) collect ensures conjuncts:
        # an existential quotation code whose lookup in the post defs
        # carries the body contract (evaluating it pushes the list).
        # Structured: [(out_body name, lookup+contract text)] so
        # author ensures can nest inside the existential (C1).
        self._seq_ensures = []
        # Fresh generated names for contract-internal binders: never
        # capture an effect variable (a user `R0`/`qq0`). The
        # allocated code/body themselves carry the reserved stable
        # names out_code/out_body (numbered from 1), validated
        # against effect variables in prepare.
        _taken = set(re.findall(r"[A-Za-z_][A-Za-z0-9_']*",
                                " ".join(self.in_elems + self.out_elems
                                         + ([self.cond] if self.cond else [])
                                         + ([self.where_text]
                                            if self.where_text else []))))
        _taken.update(re.findall(r"[A-Za-z_][A-Za-z0-9_']*",
                                 " ".join(wit.values())))

        def _fresh(base):
            name, k = base, 0
            while name in _taken:
                k += 1
                name = f"{base}_{k}"
            _taken.add(name)
            return name

        out_vals_btt = []
        for e in self.out_elems:
            if self.is_error:
                continue
            r = _quot_rest_name(e)
            if r is not None:
                if r == out_rest:
                    continue
                # A slot output rest riding as a value (value form).
                for sl in self.slots:
                    if sl.form == "value" and sl.out_rest == r:
                        out_vals_btt.extend(self._slot_out_value(sl))
                        break
                else:
                    return self.problem(
                        f"output rest `..{r}` is neither the output rest "
                        f"nor a slot output value")
                continue
            s = _parse_quot_slot(e)
            if s is not None:
                if s[0] == "fun":
                    slot = next(sl for sl in self.slots if sl.kind == "fun")
                    out_vals_btt.append(slot.code)
                    continue
                if s[0] in ("ptr", "ptr_val"):
                    # A quotation slot passed through to the output
                    # (run's `..S [..R -- ..S]`): the quot value rides.
                    # Match by the slot's own in/out shape. An unmatched
                    # output slot is a newly-created quotation
                    # (compose/in): existential code + body contract,
                    # rests not bound by an input slot quantified.
                    in_toks = s[1].split()
                    out_toks = s[2].split()
                    p_in_rest = _quot_rest_name(in_toks[0])
                    p_in_vals = in_toks[1:]
                    if s[0] == "ptr":
                        p_out_rest = _quot_rest_name(out_toks[0])
                        p_out_vals = out_toks[1:]
                        slot = next((sl for sl in self.slots
                                     if sl.kind == "ptr"
                                     and sl.in_rest == p_in_rest
                                     and sl.in_vals == p_in_vals
                                     and sl.out_rest == p_out_rest
                                     and sl.out_vals == p_out_vals), None)
                    else:
                        p_out_rest = None
                        p_out_vals = [s[2]]
                        slot = next((sl for sl in self.slots
                                     if sl.kind == "ptr_val"
                                     and sl.in_rest == p_in_rest
                                     and sl.in_vals == p_in_vals
                                     and sl.out_val == s[2]), None)
                    if slot is not None:
                        out_vals_btt.append(slot.code)
                        continue
                    if p_in_rest is None or (s[0] == "ptr"
                                             and p_out_rest is None):
                        return self.problem(
                            f"output quotation slot {e!r} needs named "
                            f"rests on both sides")
                    bound_rests = set()
                    for sl in self.slots:
                        for rn in (sl.in_rest, sl.out_rest):
                            if rn:
                                bound_rests.add(rn)
                        for v in (getattr(sl, "in_vals", [])
                                  + getattr(sl, "out_vals", [])):
                            rn = _quot_rest_name(v)
                            if rn:
                                bound_rests.add(rn)
                    fresh = [rn for rn in dict.fromkeys(
                        [p_in_rest, p_out_rest]
                        + [_quot_rest_name(v)
                           for v in p_in_vals + p_out_vals])
                        if rn and rn not in bound_rests
                        and rn not in rest_names]
                    def _scalar(v):
                        if v in wit:
                            return wit[v]
                        return translate_expr(
                            _rename(v), coerce_cmp=True,
                            slot_lookup=self._resolve_fold_quot,
                            rest_names=rest_names)

                    def _slot_stack(vals, rest):
                        acc = rest if rest else "[]"
                        for v in vals:
                            r = _quot_rest_name(v)
                            acc = (f"({r} ++ {acc})" if r is not None
                                   else f"({_scalar(v)}) :: {acc}")
                        return acc
                    try:
                        in_stack = _slot_stack(p_in_vals, p_in_rest)
                        out_stack = _slot_stack(p_out_vals, p_out_rest)
                    except ExprError as ex:
                        return self.problem(str(ex))
                    quant = "".join(f"({rn} : Stack) " for rn in fresh)
                    k = len(self._seq_ensures)
                    suf = "" if k == 0 else str(k)
                    code, body = f"out_code{suf}", f"out_body{suf}"
                    qq0 = _fresh("qq0")
                    self._seq_ensures.append((body,
                        f"dispatchBody d' {code} = some {body} ∧ "
                        f"(∀ {quant}({qq0} : Stack), Spec {body} "
                        f"(fun st qu _ _ acts d => st = {in_stack} ∧ "
                        f"qu = {qq0} ∧ acts = [] ∧ d = d') "
                        f"(fun s' q' acts' d'' => s' = {out_stack} ∧ "
                        f"q' = {qq0} ∧ acts' = [] ∧ d'' = d'))"))
                    out_vals_btt.append(code)
                    continue
                if s[0] in ("seq", "list", "cons_out", "var",
                            "seq_head", "seq_last"):
                    # Newly-created sequence quotation. The pushed
                    # list (top-first) per form; the code itself is a
                    # fresh existential output variable pinned by an
                    # ensures lookup + body contract, and defs growth
                    # rides the macro `grow` flag (see parts below).
                    try:
                        if s[0] == "seq":
                            pushed = translate_expr(
                                _rename(s[1]),
                                slot_lookup=self._resolve_fold_quot,
                                rest_names=rest_names)
                        elif s[0] == "list":
                            if s[1] not in rest_names:
                                return self.problem(
                                    f"output sequence `[..{s[1]}]` names "
                                    f"an unbound list; state the model "
                                    f"`[..EXPR]` or bind `..{s[1]}` on "
                                    f"the input side")
                            pushed = s[1]
                        elif s[0] in ("cons_out", "var", "seq_head",
                                      "seq_last"):
                            def _scalar(v):
                                if v in wit:
                                    return wit[v]
                                return translate_expr(
                                    _rename(v), coerce_cmp=True,
                                    slot_lookup=self._resolve_fold_quot,
                                    rest_names=rest_names)
                            if s[0] == "cons_out":
                                pushed = (f"[{_scalar(s[2])}, "
                                          f"{_scalar(s[1])}]")
                            elif s[0] == "var":
                                pushed = f"[{_scalar(s[1])}]"
                            elif s[0] == "seq_head":
                                pushed = f"({s[2]} ++ [{_scalar(s[1])}])"
                            else:
                                pushed = f"({_scalar(s[2])} :: {s[1]})"
                    except ExprError as ex:
                        return self.problem(str(ex))
                    k = len(self._seq_ensures)
                    suf = "" if k == 0 else str(k)
                    code, body = f"out_code{suf}", f"out_body{suf}"
                    r0 = _fresh("R0")
                    qq0 = _fresh("qq0")
                    self._seq_ensures.append((body,
                        f"dispatchBody d' {code} = some {body} ∧ "
                        f"(∀ ({r0} {qq0} : Stack), Spec {body} "
                        f"(fun st qu _ _ acts d => st = {r0} ∧ "
                        f"qu = {qq0} ∧ acts = [] ∧ d = d') "
                        f"(fun s' q' acts' d'' => s' = ({pushed}) ++ {r0} ∧ "
                        f"q' = {qq0} ∧ acts' = [] ∧ d'' = d'))"))
                    out_vals_btt.append(code)
                    continue
                return self.problem(
                    f"quotation element {e!r} cannot appear in the outputs")
            if e in ("...", "∅"):
                # Stack markers, not expressions: the anonymous rest
                # (`...`) and the empty stack (`∅`) ride as-is.
                out_vals_btt.append(e)
                continue
            if e in wit:
                out_vals_btt.append(wit[e])
            else:
                try:
                    out_vals_btt.append(translate_expr(
                        _rename(e), coerce_cmp=True,
                        slot_lookup=self._resolve_fold_quot,
                        rest_names=rest_names))
                except ExprError as ex:
                    return self.problem(str(ex))
        # C-lift: an `(if ...)` output that is not a bare-variable test
        # becomes a fresh C-var + equality hyp. Walk head-top (top first).
        # Stack-observing words keep the `(if ...)` inline (2.1c-B3).
        c_binders = []
        c_hyps = []
        taken = " ".join(self.in_elems + self.out_elems
                         + ([self.cond] if self.cond else [])
                         + ([self.where_text] if self.where_text else []))

        def fresh_c():
            k = 0
            while re.search(rf"\bC{k}\b", taken):
                k += 1
            return k

        lifted = {}  # index in out_vals_btt -> C-var
        for idx in range(len(out_vals_btt) - 1, -1, -1):
            o = out_vals_btt[idx]
            if "(if " not in o:
                continue
            if self._stackobs:
                continue
            start = o.find("(if ")
            depth = 0
            end = None
            for i in range(start, len(o)):
                if o[i] == "(":
                    depth += 1
                elif o[i] == ")":
                    depth -= 1
                    if depth == 0:
                        end = i + 1
                        break
            if end is None:
                return self.problem(f"unbalanced parens in output {o!r}")
            ite = o[start:end]
            if _is_bare_test_if(ite):
                continue
            k = fresh_c()
            var, hyp = f"C{k}", f"hC{k}"
            taken += f" {var} {hyp}"
            out_vals_btt[idx] = o[:start] + var + o[end:]
            c_binders.append(f"({var} : Int)")
            c_hyps.append(f"({hyp} : {var} = {ite})")
        # The output stack: a `++`-chain when it has a list splice or
        # a non-leading rest, else `.. R` + space-joined elements.
        has_splice = any(_is_list_splice_elem(e) for e in out_vals_btt)
        rest_at = None
        if out_rest is not None:
            for j, e in enumerate(self.out_elems):
                if _quot_rest_name(e) is not None:
                    rest_at = j
                    break
        # A compound output element (an application, a parenthesised
        # expression, an if) glues onto its neighbours in the plain
        # `.. R a b` form -- the macro's termElems cannot split the
        # application -- so the whole output rides the `++` chain
        # instead (probed: `[(N - 1)] ++ [N] ++ rest` parses, the
        # plain form does not).
        needs_plusplus = (len(out_vals_btt) >= 2
                          and any(_is_compound_out_elem(e)
                                  for e in out_vals_btt))
        needs_new = (has_splice or (rest_at is not None and rest_at != 0)
                     or needs_plusplus)
        if self.is_error:
            outs = ["ERROR"]
        elif needs_new:
            # out_vals_btt is already bottom-to-top, rest excluded,
            # fun-slot codes and cons-out brackets included. Insert
            # the rest token at its position (counting the non-rest
            # elements before it).
            full = list(out_vals_btt)
            rest_name = out_rest
            if out_rest is not None:
                n_before = 0
                for e in self.out_elems:
                    if _quot_rest_name(e) is not None:
                        break
                    n_before += 1
                full.insert(n_before, f"..{out_rest}")
            elif self.in_elems and not getattr(self, "whole_stack",
                                               False):
                # No named output rest: the output rides on the
                # anonymous rest (the macro auto-binds it when the
                # input is non-empty) -- splices and the `++` form
                # alike. With an empty input there is no rest tail.
                # A whole-stack input (`..E == tailOf(..E) 1`) has
                # no preserved frame: the input rest is consumed, so
                # no synthetic `rest` rides beneath the output.
                rest_name = "rest"
                full = [f"..{rest_name}"] + full
            try:
                # A lone splice is the whole output stack: bare, like
                # the old macro statements (`SpecHist2 F N.toNat A
                # rest`) -- but only when there is no preserved
                # frame beneath it (whole-stack input, or the splice
                # itself mentions the rest); otherwise the output
                # still rides `++ rest` (range/count:
                # `(intRange A (B + 1)) ++ (rest)`; a bare list
                # model over a quotation input, `[..E] ==
                # tailOf(..E)`, keeps the implicit frame:
                # `((Fbm.seqTail E) ++ []) ++ (rest)`).
                if (len(full) == 1
                        and _is_list_splice_elem(full[0])):
                    outs = [full[0]]
                elif (len(full) == 2 and full[0] == "..rest"
                        and _is_list_splice_elem(full[1])
                        and re.search(rf"\b{rest_name}\b", full[1])):
                    outs = [full[1]]
                else:
                    outs = [lean_output_stack(full, rest_name)]
            except ValueError as ex:
                return self.problem(str(ex))
        else:
            outs = []
            if out_rest is not None:
                outs.append(f".. {out_rest}")
            outs.extend(out_vals_btt)
        # --- `with` items, in order: rec parts, lit binders, C-var
        # binders, slot body binders, lit lookups, slot lookups,
        # body hyps, C-var hyps. ---
        slot_binders, slot_hyps = self._slot_with_items(active_stack_slot, stack_rests)
        with_items = []
        if self.deps:
            parts = self._rec_prog_parts()
            if parts is None:
                return False
            binder_items, hself_hyps, hlit_hyps, _prog_app = parts
            fun_binders, fun_hyps = [], []
            for fb, hb, hl in self._fun_slot_items():
                fun_binders.append(fb)
                fun_hyps.append(hb)
                fun_hyps.append(hl)
            with_items = (binder_items + fun_binders + slot_binders
                          + hself_hyps + hlit_hyps + fun_hyps + slot_hyps)
        else:
            with_items.extend(f"(lit{k} : Int)" for k in range(len(self.spec_lit_bodies)))
            with_items.extend(c_binders)
            with_items.extend(slot_binders)
            with_items.extend(self._spec_lit_hyps())
            with_items.extend(slot_hyps)
            with_items.extend(c_hyps)
            for fb, hb, hl in self._fun_slot_items():
                with_items.append(fb)
                with_items.append(hb)
                with_items.append(hl)
        # C-var items ride in the rec path too (after the fun hyps).
        if self.deps and (c_binders or c_hyps):
            with_items.extend(c_binders)
            with_items.extend(c_hyps)
        # Named RHS hypotheses (C1) ride last: their propositions
        # may reference hbody*/hlookup*/slot bodies and rests bound
        # above. A caller composing through this theorem must
        # discharge each one; there is no silent-assume path.
        for hname, prop in self.named_hyps:
            with_items.append(f"({hname} : FbmNamedHyp ({prop}))")
        # --- statement parts. ---
        self.snap_ins = list(ins)
        self.snap_outs = list(outs)
        self.snap_with_items = list(with_items)
        parts = [f"fbm_effect {self.theorem_name or f'{self.ln}_effect{self.suffix}'}",
                 self._prog_app()]
        if self.cond_lean is not None:
            parts.append(f"requires {self.cond_lean}")
        seq_ens = getattr(self, "_seq_ensures", [])
        base_ens = self.ensures_lean or self.ensures_lean_raw
        if base_ens is not None or seq_ens:
            # Author ensures nests inside the output-body
            # existential(s) (C1) so it can name out_body/out_code
            # relationally; without author ensures this is the
            # previous statement up to alpha-renaming.
            ens = f"({base_ens})" if base_ens is not None else None
            for body, contract in reversed(seq_ens):
                ens = (f"(∃ ({body} : List Tok), {contract}"
                       + (f" ∧ {ens}" if ens is not None else "")
                       + ")")
            parts.append(f"ensures {ens}")
        if seq_ens and "CONS" not in self.caps:
            # Sequence-slot output allocates quotations: growth is
            # declared, never inferred (effect-capability-flags).
            return self.problem(
                "sequence-slot output allocates quotations: declare "
                "+CONS on the RHS of the @effect picture "
                "(defs-extension postcondition), e.g. `@effect "
                f"{self.name}: inputs == outputs +CONS`")
        if "CONS" in self.caps and self.force_flag is ...:
            # +CONS: defs grows by extension instead of staying equal.
            parts.append("exactgrow" if self.head == "SpecExact" else "grow")
        elif "CONS" in self.caps and self.force_flag is None:
            # Segment statement (forced flag None): the extension
            # post rides the segment.
            parts.append("exactgrow" if self.head == "SpecExact" else "grow")
        elif "CONS" in self.caps and self.force_flag == "exact" \
                and self.head == "SpecExact":
            parts.append("exactgrow")
        elif "CONS" in self.caps and self.force_flag == "exact":
            return self.problem(
                "+CONS segment forced to exact with non-SpecExact "
                "head: defs extension cannot ride the exact "
                "postcondition; snapshot composition under +CONS "
                "is not supported here")
        elif self.force_flag is not ...:
            if self.force_flag is not None:
                parts.append(self.force_flag)
        elif self.is_error:
            parts.append("error")
        elif self.by_induction is not None and self.head == "SpecExact":
            parts.append("exact")
        elif (self._stackobs or any(getattr(sl, "is_fold_op", False) for sl in self.slots)) and self.head == "SpecExact":
            # (2.1c-B3) `empty?` observes the stack via `depth`:
            # select `SpecExact` exactly as `_emit_spec_exact` does.
            parts.append("exact")
        elif getattr(self, "whole_stack", False) and self.head == "SpecExact":
            # Whole-stack word (input rest eaten, clr/sum! shape): the
            # stack is exactly the picture, exact flag with SpecExact.
            parts.append("exact")
        elif self.name in ("clr", "depth", "."):
            # Mirror the old generator's `_FBM_EFFECT_EXACT_PRIMS`: `.`
            # (print) is exact, not io.
            parts.append("exact")
        elif self.name in ("rand", "clock", "getc"):
            # Mirror the old generator's `_FBM_EFFECT_IO_PRIMS`: the macro
            # rejects `io` on any other program ("io flag needs a
            # getc/clock/rand program"), so putc/putn carry no flag.
            parts.append("io")
        elif self.name == "exit":
            parts.append("exit")
        if with_items:
            parts.append("with " + " ".join(with_items))
        if self.by_proof is not None:
            tac = self.by_proof.strip()
            if tac.startswith("by\n") or tac.startswith("by "):
                tac = tac[2:].strip()
            elif tac == "by":
                tac = ""
            # The verbatim block was written for the word it was
            # copied from: its `XProg` token is that word's Prog, so
            # substitute this word's own Prog name. A bare proof-macro
            # reference is exempt: the name is the macro's, even when
            # it happens to end in `Prog`.
            if not self.by_proof_macro and not self.by_proof_generated:
                tac = re.sub(r"[A-Za-z_][A-Za-z0-9_']*Prog",
                             f"{self.ln}Prog", tac)
            if tac and "\n" in tac and self.by_proof_generated:
                # A generated multi-line tactic (snapshot composition)
                # cannot ride the parenthesised one-line form: the
                # tacticSeq inside parens ends at the first newline.
                # Emit it unparenthesised and indented; the stack
                # colon goes on its own line below.
                indented = "\n".join(
                    "  " + line if line.strip() else line
                    for line in tac.splitlines())
                parts.append("@by-proof\n" + indented)
            else:
                parts.append(f"@by-proof ({tac})" if tac else "@by-proof (skip)")
        elif self.by_assume is not None:
            just = self.by_assume.replace("\\", "\\\\").replace('"', '\\"')
            parts.append(f'@by-axiom "{just}"')
        elif self.by_induction is not None:
            parts.append(f"@by-induction {self.by_induction}")
        elif self.allowance_names is None \
                and self._needs_peel_guide(out_vals_btt):
            # A where-eq substituted a compound (non-if) term into the
            # output (closer): the macro's bare `fbm_verify` thrashes
            # on the `++` goal, so ride the peel guide the old Spec
            # proof uses -- the word's own Prog as the dep list.
            # Last resort only: never overrides a source clause
            # (@by-proof/@by-axiom/@by-induction), and never for a
            # recursive word (unfolding a self Prog loops in whnf).
            # Under enforcement emission the allowance replaces the
            # guide: candidate restriction is the thrash bound the
            # guide was approximating, and the sealed proof either
            # closes under its allowance or fails naming why.
            parts.append(f"@by-proof (fbm_verify [{self.ln}Prog])")
        if self.by_assume is not None:
            self.out_lines.append(f"-- ASSUMED: {self.by_assume}")
        elif self.snapshot_assumed:
            self.out_lines.append(
                "-- ASSUMED: segment "
                + "; segment ".join(self.snapshot_assumed_labels))
        self.out_lines.append(self.doc_override or
                              f"/- {self.name}: @effect {self.effect_body} -/")
        joined = " ".join(parts)
        if "\n" in joined:
            self.out_lines.append(
                joined + "\n  : " + " ".join(ins)
                + " == " + " ".join(outs) + self._allow_suffix())
        else:
            self.out_lines.append(joined
                                   + " : " + " ".join(ins)
                                   + " == " + " ".join(outs)
                                   + self._allow_suffix())
        return True


# ---------------------------------------------------------------------------
# Snapshot segment emission (snapshot change, tasks 3.1-3.5).
#
# A snapshotted body is proved as segment obligations composed to the
# unchanged final @effect statement. Each segment obligation is a
# synthetic Effect reusing the general statement machinery (task 1.3:
# `fbm_effect` where the picture shape allows, a raw `Spec` statement
# where it does not -- queue assertions, lowercase/compound/literal
# picture elements that the macro's element splitter would glue into
# applications, and @by-shape segments). Segment programs are named
# Prog definitions (a parenthesised prog applied to a literal argument
# silently elaborates a sorry program, per the probe). Composition is
# `Spec.seqMid` (predicate midpoint: existential witnesses plus
# ensures facts) with the final segment rebuilding the effect post.
# Cumulative ensures facts ride every segment post so they survive
# composition bullets; the final segment post is the effect post.
#
# A snapshot inside a quotation immediately executed by `?`/`eval`
# splits the arm; the conditional/eval unit must be isolated as its
# own top-level segment by snapshots (or the effect boundaries), and
# its proof plugs the arm segment chain into `Spec.cond_nonzero_post`
# / `Spec.eval_post` concrete hbody (not branch effect theorems).
# A proof clause on the merge snapshot (or the @effect, when the unit
# is the final segment) covers the final arm segment, mirroring the
# final-segment rule one level in.
#
# Recursive words: a `decreases` snapshot (or an @by-induction clause
# on the recursive segment) generates a strong-induction composition
# over the whole word, with the recursive-call segment (isolated as
# exactly the self call) discharged from the induction hypothesis
# through `Spec.call`, and a separate strict-decrease obligation.
# ---------------------------------------------------------------------------

class _SnapProblem(ValueError):
    """A clean problem with a snapshotted word's segment emission."""


_MACRO_STOPLIST = {
    "length", "toNat", "tmod", "tdiv", "land", "lor", "xor", "lnot",
    "shl", "shr", "min", "max", "gcd", "sqrt", "Fbm", "SpecHist2",
    "SpecIter", "intRange", "iterates", "fact", "ilog2", "ilog10",
    "hornerP", "hornerQ", "nexpCalc", "nexpM", "nexpK", "Tok",
    "exp", "cosh", "sinh", "atan", "atanh",
    "ln", "log10", "log2", "pi", "cbrt", "floor",
    "tetration", "pentation", "buckF", "mathlibAck", "ack",
    "IOAction", "List", "Int", "Nat", "Stack", "Oracle", "In", "Defs",
    "Spec", "True", "False", "hw", "qq", "defs", "rest", "tail", "o",
    "cast",
    # Lean keywords appearing in translated expressions; the macro's
    # syntax-level ident collection never sees these as idents.
    "if", "then", "else", "fun", "let", "match", "with", "by",
    "have", "show", "exact", "intro", "obtain", "refine", "rw",
}


class _Seg:
    def __init__(self, **kw):
        self.kind = "top"          # top / arm / cond / eval
        self.tokens = []
        self.lit_offset = 0
        self.in_elems = []
        self.in_queue = None
        self.out_elems = []
        self.out_queue = None
        self.ending = None         # ending Snapshot, or None (final)
        self.clause_kind = None
        self.clause = None
        self.clause_macro = False
        self.rulesets = []         # @ruleset names covering this segment
        self.facts_before = []     # [(fact_name, lean_term)]
        self.ensures_entries = []  # post ensures [(fact_name, lean)]
        self.where_text = None
        self.arm_group = None
        self.generated_proof = None
        self.inline_induction = False
        self.admitted = None       # justification label, or None
        self.synth = None
        self.binder_info = None
        self.raw = False
        for k, v in kw.items():
            setattr(self, k, v)


def _snap_label_ident(snap):
    return snap.label.replace("-", "_")


def _raw_token_expansion(tok):
    ints = _char_literal_ints(tok)
    return len(ints) if ints is not None else 1


def _raw_index_to_defs(raw_toks, raw_index):
    return sum(_raw_token_expansion(t) for t in raw_toks[:raw_index])


def _body_raw_tokens(text, word):
    masked = _mask_comments(text)
    span = None
    for w, start, end in _definition_spans(masked):
        if w == word:
            span = (start, end)
    if span is None:
        raise _SnapProblem(f"{word}: no definition body for @snapshot")
    return _split_bracketed(masked[span[0]:span[1]])


def _lit_consumption(gen, word, tok):
    if isinstance(tok, str) and tok.startswith("["):
        inner = _literal_inner_tokens(tok)
        _p, inner_lits, _r = _inline_tokens(
            inner, gen.defs, (word,), gen.frontier)
        return len(inner_lits) + 1
    if isinstance(tok, str) and tok in gen.defs and tok not in PRIMS \
            and tok != word and tok not in gen.frontier:
        _p, lits, _r = gen.compute_prog(tok)
        return len(lits)
    return 0


def _segment_prog(gen, word, tokens, lit_offset):
    """(parts, self_vars, lit_vars) for a token slice, mirroring
    `Gen.comp_prog_lean` token by token with global lit indices."""
    parts = []
    self_vars = set()
    lit_vars = set()
    next_lit = lit_offset
    for tok in tokens:
        if isinstance(tok, str) and tok.startswith("["):
            inner = _literal_inner_tokens(tok)
            _p, inner_lits, _r = _inline_tokens(
                inner, gen.defs, (word,), gen.frontier)
            m = len(inner_lits)
            parts.append(f"[Tok.push lit{next_lit + m}]")
            lit_vars.add(next_lit + m)
            next_lit += m + 1
        elif isinstance(tok, int) or tok in PRIMS:
            parts.append(f"[{_tok_lean(tok)}]")
        elif isinstance(tok, str) and tok in gen.defs:
            if tok == word or tok in gen.frontier:
                parts.append(f"[Tok.call {_self_var(tok)}]")
                self_vars.add(_self_var(tok))
                continue
            _p, wlits, _r = gen.compute_prog(tok)
            m = len(wlits)
            wln = lean_name(tok)
            wself = gen.prog_self_vars.get(tok, [])
            self_vars.update(wself)
            args = list(wself) + [f"lit{next_lit + k}" for k in range(m)]
            lit_vars.update(next_lit + k for k in range(m))
            parts.append(wln + "Prog" + (" " + " ".join(args) if args else ""))
            next_lit += m
        else:
            raise _SnapProblem(f"{word}: unsupported token {tok!r} "
                               f"in a snapshot segment")
    return parts, sorted(self_vars), sorted(lit_vars)


def _prog_def_line(name, parts, self_vars, lit_vars):
    binders = "".join(f" ({v} : Int)" for v in self_vars)
    if lit_vars:
        binders += f" ({' '.join(f'lit{k}' for k in lit_vars)} : Int)"
    body = " ++ ".join(parts) if parts else "[]"
    return f"def {name}{binders} : List Tok := {body}"


def _prog_app(name, self_vars, lit_vars):
    args = list(self_vars) + [f"lit{k}" for k in lit_vars]
    return name + (" " + " ".join(args) if args else "")


def _ensures_entries(snap):
    """[(fact_name, lean_term)] for a snapshot's ensures clause plus
    weak-witness equalities for witnesses the ensures does not
    reference (so the witness is existential in the segment post)."""
    entries = []
    label = _snap_label_ident(snap)
    referenced = set(_expr_idents(snap.ensures))
    if snap.ensures is not None:
        try:
            lean = translate_expr(snap.ensures)
        except ExprError as ex:
            raise _SnapProblem(
                f"{snap.word}: {snap.describe()} (line {snap.line}): "
                f"ensures: {ex}")
        entries.append((f"hfact_{label}_ensures", f"({lean})"))
    for w in snap.witnesses:
        if w not in referenced:
            entries.append((f"hfact_{label}_{w.rstrip(chr(39))}",
                            f"({w} = {w})"))
    return entries


def _join_props(terms):
    return " ∧ ".join(terms) if terms else None


def _picture_rest_name(elems):
    for e in elems:
        r = _quot_rest_name(e)
        if r is not None:
            return r
    return None


def _queue_preserved(queue):
    return queue is None or queue == ["..."] or queue == ["..qq"]


def _picture_raw_trigger(elems, queue):
    """True when the macro element splitter cannot state this
    picture: a non-preserved queue assertion, or a picture element
    that is not a bare uppercase-initial identifier / rest marker /
    slot element (lowercase, compound, and literal elements glue
    into applications in `fbm_effect`)."""
    if not _queue_preserved(queue):
        return True
    for e in elems:
        if e in ("...", "∅") or _quot_rest_name(e) is not None:
            continue
        if e.startswith("["):
            continue
        if re.fullmatch(r"[A-Z][A-Za-z0-9_']*", e):
            continue
        return True
    return False


def _tokens_contain_word(tokens, word):
    for tok in tokens:
        if tok == word:
            return True
        if isinstance(tok, str) and tok.startswith("["):
            try:
                inner = _literal_inner_tokens(tok)
            except ValueError:
                continue
            if _tokens_contain_word(inner, word):
                return True
    return False




def _snapshot_plan(ctx, snaps, text):
    """Segment a snapshotted word for one effect case. Returns a
    plan dict with top segments (arm groups attached to cond/eval
    segments), induction info, and decrease info. Raises
    _SnapProblem for unsupported shapes."""
    gen = ctx.gen
    word = ctx.name
    if ctx.is_error:
        raise _SnapProblem(
            f"{word}: @snapshot in an ERROR effect case is not "
            f"supported yet (no SpecErr segment composition lemma)")
    flat = [t for t in ctx.prog if isinstance(t, str)]
    io_used = [t for t in flat if t in IO_PRIMS]
    if io_used:
        raise _SnapProblem(
            f"{word}: @snapshot in a word using IO primitive "
            f"{io_used[0]!r} is not supported (SpecIO has no "
            f"composition lemma; snapshots are restricted to "
            f"non-IO words in this change)")
    all_witnesses = {w for snap in snaps for w in snap.witnesses}
    for snap in snaps:
        for elem in snap.picture + (snap.queue or []):
            s = _parse_quot_slot(elem)
            if s is not None and s[0] == "cons_out":
                raise _SnapProblem(
                    f"{word}: {snap.describe()} (line {snap.line}): "
                    f"cons-output picture element {elem!r} is not "
                    f"supported in a snapshot picture")
            if _is_list_splice_elem(elem) and not elem.startswith("[") \
                    and not elem.endswith("'") \
                    and elem not in all_witnesses:
                raise _SnapProblem(
                    f"{word}: {snap.describe()} (line {snap.line}): "
                    f"list-splice picture element {elem!r} is not "
                    f"supported in a snapshot picture")
    body_tokens = gen.defs[word]
    raw_toks = _body_raw_tokens(text, word)
    top_snaps = [s for s in snaps if s.placement[0] == "top"]
    arm_snaps = {}
    for s in snaps:
        if s.placement[0] == "arm":
            arm_snaps.setdefault(s.placement[1], []).append(s)
    # Lit offset at each top-level token index.
    lit_offsets = []
    acc = 0
    for tok in body_tokens:
        lit_offsets.append(acc)
        acc += _lit_consumption(gen, word, tok)
    lit_offsets.append(acc)
    # Top-level segments.
    bounds = []
    prev_index = 0
    prev_snap = None
    for snap in top_snaps:
        idx = _raw_index_to_defs(raw_toks, snap.placement[1])
        bounds.append((prev_index, idx, snap))
        prev_index = idx
        prev_snap = snap
    bounds.append((prev_index, len(body_tokens), None))
    top_segs = []
    facts = []
    for seg_i, (start, end, ending) in enumerate(bounds):
        is_final = ending is None
        if seg_i == 0:
            in_elems, in_queue = list(ctx.in_elems), None
        else:
            prev = bounds[seg_i - 1][2]
            in_elems, in_queue = list(prev.picture), prev.queue
        if is_final:
            out_elems, out_queue = list(ctx.out_elems), None
            clause_kind, clause, clause_macro = (
                _clause_of_effect(ctx))
            # Final-segment rule, rulesets included: the @effect
            # @ruleset clauses cover the final segment.
            seg_rulesets = list(ctx.rulesets)
            ensures_entries = []
            where_text = ctx.where_text
        else:
            out_elems, out_queue = list(ending.picture), ending.queue
            clause_kind, clause, clause_macro = (
                ending.clause_kind, ending.clause, ending.clause_macro)
            seg_rulesets = list(ending.rulesets)
            ensures_entries = facts + _ensures_entries(ending)
            where_text = None
        seg = _Seg(
            kind="top", tokens=body_tokens[start:end],
            lit_offset=lit_offsets[start],
            in_elems=in_elems, in_queue=in_queue,
            out_elems=out_elems, out_queue=out_queue,
            ending=ending, clause_kind=clause_kind, clause=clause,
            clause_macro=clause_macro, rulesets=seg_rulesets,
            facts_before=list(facts),
            ensures_entries=ensures_entries, where_text=where_text,
            is_final=is_final, seg_index=seg_i,
            token_start=start, token_end=end)
        top_segs.append(seg)
        if ending is not None:
            facts = facts + _ensures_entries(ending)
    # Arm groups: the cond/eval unit must be its own top segment.
    for quot_raw_index, group_snaps in arm_snaps.items():
        quot_index = _raw_index_to_defs(raw_toks, quot_raw_index)
        unit = group_snaps[0].placement[3]
        host = None
        for seg in top_segs:
            if seg.token_start <= quot_index < seg.token_end:
                host = seg
                break
        if host is None or host.tokens != [
                body_tokens[quot_index],
                "?" if unit == "cond" else "eval"]:
            raise _SnapProblem(
                f"{word}: @snapshot inside a conditional arm "
                f"(line {group_snaps[0].line}) needs the "
                f"{'`?`' if unit == 'cond' else '`eval`'} unit "
                f"isolated as its own segment; add snapshots "
                f"before and after it (or place it at the effect "
                f"boundaries)")
        host.kind = unit
        quot_tok = body_tokens[quot_index]
        inner_tokens = _literal_inner_tokens(quot_tok)
        inner_raw = _split_bracketed(quot_tok[1:-1])
        # Arm lit offsets start at the quotation's inner lit base.
        arm_lit_offsets = []
        acc = lit_offsets[quot_index]
        for tok in inner_tokens:
            arm_lit_offsets.append(acc)
            acc += _lit_consumption(gen, word, tok)
        arm_lit_offsets.append(acc)
        if unit == "cond":
            if not host.in_elems or _quot_rest_name(
                    host.in_elems[-1]) is not None \
                    or host.in_elems[-1].startswith("[") \
                    or host.in_elems[-1] in ("...", "∅"):
                raise _SnapProblem(
                    f"{word}: @snapshot inside a conditional arm "
                    f"(line {group_snaps[0].line}) needs the "
                    f"segment input picture to name the flag as "
                    f"its top element")
            flag_elem = host.in_elems[-1]
            arm_in_elems = host.in_elems[:-1]
        else:
            flag_elem = None
            arm_in_elems = list(host.in_elems)
        arm_bounds = []
        prev_index = 0
        for snap in group_snaps:
            idx = _raw_index_to_defs(inner_raw, snap.placement[2])
            arm_bounds.append((prev_index, idx, snap))
            prev_index = idx
        arm_bounds.append((prev_index, len(inner_tokens), None))
        arm_segs = []
        arm_facts = []
        for seg_i, (start, end, ending) in enumerate(arm_bounds):
            is_arm_final = ending is None
            if seg_i == 0:
                in_elems, in_queue = list(arm_in_elems), host.in_queue
            else:
                prev = arm_bounds[seg_i - 1][2]
                in_elems, in_queue = list(prev.picture), prev.queue
            if is_arm_final:
                out_elems, out_queue = list(host.out_elems), host.out_queue
                clause_kind, clause, clause_macro = (
                    host.clause_kind, host.clause, host.clause_macro)
                seg_rulesets = list(host.rulesets)
                # Final arm post is the host segment post: merge
                # ensures entries, or the effect ensures when the
                # host is the final segment. Arm facts are carried
                # in requires, not re-asserted in the post.
                if host.ending is not None:
                    ensures_entries = _ensures_entries(host.ending)
                elif ctx.ensures_lean is not None:
                    ensures_entries = [(
                        "hfact_effect_ensures",
                        f"({ctx.ensures_lean})")]
                elif ctx.ensures_lean_raw is not None:
                    ensures_entries = [(
                        "hfact_effect_ensures",
                        f"({ctx.ensures_lean_raw})")]
                else:
                    ensures_entries = []
                where_text = host.where_text
            else:
                out_elems, out_queue = list(ending.picture), ending.queue
                clause_kind, clause, clause_macro = (
                    ending.clause_kind, ending.clause,
                    ending.clause_macro)
                seg_rulesets = list(ending.rulesets)
                ensures_entries = arm_facts + _ensures_entries(ending)
                where_text = None
            seg = _Seg(
                kind="arm", tokens=inner_tokens[start:end],
                lit_offset=arm_lit_offsets[start],
                in_elems=in_elems, in_queue=in_queue,
                out_elems=out_elems, out_queue=out_queue,
                ending=ending, clause_kind=clause_kind, clause=clause,
                clause_macro=clause_macro, rulesets=seg_rulesets,
                facts_before=list(arm_facts),
                ensures_entries=ensures_entries,
                where_text=where_text, is_final=is_arm_final,
                seg_index=seg_i, host=host)
            arm_segs.append(seg)
            if ending is not None:
                arm_facts = arm_facts + _ensures_entries(ending)
        host.arm_group = {
            "unit": unit, "flag_elem": flag_elem,
            "quot_index": quot_index, "arm_segs": arm_segs,
            "arm_in_elems": arm_in_elems,
        }
        # The host segment proof is generated composition; its
        # clause covered the final arm segment.
        host.clause_kind = None
        host.clause = None
        host.clause_macro = False
        host.rulesets = []
    plan = {"top_segs": top_segs, "snaps": snaps}
    _snapshot_induction_info(ctx, plan)
    return plan


def _clause_of_effect(ctx):
    if ctx.by_proof is not None:
        return "by-proof", ctx.by_proof, ctx.by_proof_macro
    if ctx.by_induction is not None:
        return "by-induction", ctx.by_induction, False
    if ctx.by_assume is not None:
        return "by-axiom", ctx.by_assume, False
    if ctx.by_shape is not None:
        return "by-shape", ctx.by_shape, False
    return None, None, False


def _all_segs(plan):
    out = []
    for seg in plan["top_segs"]:
        out.append(seg)
        if seg.arm_group:
            out.extend(seg.arm_group["arm_segs"])
    return out


def _snapshot_induction_info(ctx, plan):
    """Decreases validation (task 3.5) and induction-mode detection.
    Sets plan["induction"] / plan["decrease"] or raises."""
    gen = ctx.gen
    word = ctx.name
    snaps = plan["snaps"]
    decreases_snaps = [s for s in snaps if s.decreases is not None]
    # Following segment for each snapshot, for decreases validation.
    following = {}
    for seg in plan["top_segs"]:
        if seg.ending is not None:
            nxt = plan["top_segs"][seg.seg_index + 1]
            following[id(seg.ending)] = nxt
        if seg.arm_group:
            arm_segs = seg.arm_group["arm_segs"]
            for aseg in arm_segs:
                if aseg.ending is not None:
                    following[id(aseg.ending)] = \
                        arm_segs[aseg.seg_index + 1]
    for snap in decreases_snaps:
        where = f"{word}: {snap.describe()} (line {snap.line})"
        if word not in gen.rec_words:
            raise _SnapProblem(
                f"{where}: decreases is only allowed in a recursive "
                f"word, and {word} is not recursive")
        nxt = following.get(id(snap))
        if nxt is None or not _tokens_contain_word(nxt.tokens, word):
            raise _SnapProblem(
                f"{where}: decreases is only allowed on a snapshot "
                f"whose following segment contains a recursive call "
                f"to {word}")
        try:
            translate_expr(snap.decreases)
        except ExprError as ex:
            raise _SnapProblem(
                f"{where}: decreases measure is not consumable: {ex}")
    # Recursive segments.
    rec_segs = []
    rec_other = []
    for seg in _all_segs(plan):
        if seg.tokens == [word]:
            rec_segs.append(seg)
        elif _tokens_contain_word(seg.tokens, word) \
                and seg.kind in ("top", "arm"):
            rec_other.append(seg)
    induction_clause = None
    for seg in _all_segs(plan):
        if seg.clause_kind == "by-induction":
            induction_clause = (seg, seg.clause)
    induction_mode = bool(decreases_snaps) or (
        induction_clause is not None and (
            induction_clause[0] in rec_segs
            or (induction_clause[0].arm_group and any(
                a in rec_segs
                for a in induction_clause[0].arm_group["arm_segs"]))
            or _tokens_contain_word(induction_clause[0].tokens, word)))
    plan["induction"] = None
    plan["decrease"] = None
    if not induction_mode:
        return
    if len(rec_segs) != 1:
        raise _SnapProblem(
            f"{word}: snapshot induction needs the recursive call "
            f"isolated as its own segment (exactly the self call, "
            f"with snapshots before and after it); found "
            f"{len(rec_segs)} such segments")
    rec_seg = rec_segs[0]
    rec_seg.inline_induction = True
    if rec_seg.kind == "arm":
        rec_seg.host.inline_induction = True
    pattern = induction_clause[1] if induction_clause else None
    # Entry measure: induction pattern target, else effect input top.
    # A `R.length` pattern names the entry measure in full: mapping
    # it to the rest `R` alone would emit `(R).toNat` on a list.
    entry_text = None
    if pattern:
        m = re.fullmatch(r"([A-Za-z_][A-Za-z0-9_']*)\.length",
                         pattern.strip())
        if m and (m.group(1) in _effect_vars(ctx.in_elems) or
                  m.group(1) == _picture_rest_name(ctx.in_elems)):
            entry_text = pattern.strip()
        else:
            for v in _expr_idents(pattern):
                if v in _effect_vars(ctx.in_elems) or \
                        v == _picture_rest_name(ctx.in_elems):
                    entry_text = v
                    break
    if entry_text is None and ctx.in_elems and re.fullmatch(
            r"[A-Za-z_][A-Za-z0-9_']*", ctx.in_elems[-1]):
        entry_text = ctx.in_elems[-1]
    if entry_text is None:
        raise _SnapProblem(
            f"{word}: cannot derive the entry measure for snapshot "
            f"induction; name it with an @by-induction pattern")
    if decreases_snaps:
        decrease_text = decreases_snaps[0].decreases
        decrease_snap = decreases_snaps[0]
    else:
        if not rec_seg.in_elems:
            raise _SnapProblem(
                f"{word}: snapshot induction needs a decreases "
                f"clause naming the measure at the recursive call")
        decrease_text = rec_seg.in_elems[-1]
        decrease_snap = rec_seg.ending
    try:
        entry_lean = translate_expr(entry_text)
        decrease_lean = translate_expr(decrease_text)
    except ExprError as ex:
        raise _SnapProblem(f"{word}: induction measure: {ex}")
    def nat_term(lean):
        lean = lean.strip()
        # `R.length` translates to `(R.length : Int)`; the Nat
        # measure is the length itself, not its Int coercion.
        m = re.fullmatch(
            r"\(?([A-Za-z_][A-Za-z0-9_']*)\.length"
            r"(?:\s*:\s*Int)?\)?", lean)
        if m:
            return f"({m.group(1)}.length)"
        if lean.endswith(".length"):
            return f"({lean})"
        return f"({lean}).toNat"
    plan["induction"] = {
        "rec_seg": rec_seg, "pattern": pattern,
        "entry_text": entry_text, "entry_lean": entry_lean,
        "entry_nat": nat_term(entry_lean),
    }
    plan["decrease"] = {
        "snap": decrease_snap, "text": decrease_text,
        "lean": decrease_lean, "nat": nat_term(decrease_lean),
        "entry_nat": nat_term(entry_lean),
    }




def _seg_names(ctx, seg):
    ln = ctx.ln
    suffix = ctx.suffix
    if seg.kind == "arm" and seg.is_final:
        host = seg.host
        label = _snap_label_ident(host.ending) if host.ending \
            else "final"
        base = f"{ln}_snapshot_{label}_arm_final"
    elif seg.ending is not None:
        base = f"{ln}_snapshot_{_snap_label_ident(seg.ending)}"
    else:
        base = f"{ln}_snapshot_final"
    return base + suffix, base + "_prog"


def _snap_location(snap):
    """File and line for a snapshot doc comment: the defining file
    segment path when boundary marks supply it, else line only."""
    if snap is None:
        return ""
    if snap.owner:
        return f" ({snap.owner}:{snap.line})"
    return f" (line {snap.line})"


def _seg_doc(ctx, seg):
    word = ctx.name
    case = f" case {ctx.idx + 1}" if ctx.n_effects > 1 else ""
    if seg.kind == "arm":
        unit = "conditional" if seg.host.kind == "cond" else "eval"
        if seg.ending is not None:
            return (f"/- {word}: @snapshot "
                    f"{seg.ending.label}{case} in {unit} arm"
                    f"{_snap_location(seg.ending)} -/")
        return (f"/- {word}: @snapshot final {unit} arm "
                f"segment{case} -/")
    if seg.ending is not None:
        return (f"/- {word}: @snapshot {seg.ending.label}{case}"
                f"{_snap_location(seg.ending)} -/")
    return f"/- {word}: @snapshot final segment{case} -/"


def _seg_flag(ctx, seg):
    """Kind flag for a segment statement, mirroring the final
    effect's flag determination. Error effects are restricted
    before planning, so no segment carries the error flag."""
    if ctx._stackobs and ctx.head == "SpecExact":
        return "exact"
    if ctx.name in ("clr", "depth", "."):
        return "exact"
    if ctx.by_induction is not None and ctx.head == "SpecExact":
        return "exact"
    return None


def _make_segment_synth(ctx, seg, plan):
    """Synthetic Effect for one segment obligation, prepared and
    dry-emitted into a temp buffer to capture statement parts.
    Returns (synth, dry_lines). Raises _SnapProblem."""
    gen = ctx.gen
    word = ctx.name
    theorem_name, prog_name = _seg_names(ctx, seg)
    seg.theorem_name = theorem_name
    seg.prog_name = prog_name
    parts, self_vars, lit_vars = _segment_prog(
        gen, word, seg.tokens, seg.lit_offset)
    seg.prog_parts = parts
    seg.prog_self_vars = self_vars
    seg.prog_lit_vars = lit_vars
    seg.prog_app = _prog_app(prog_name, self_vars, lit_vars)
    # Requires: effect condition plus cumulative facts before the
    # segment (arm segments add the branch fact in the cond proof
    # context; see _seg_cond_parts).
    cond_parts = _seg_cond_parts(ctx, seg)
    seg.cond_parts = cond_parts
    cond_lean = _join_props([term for _name, term in cond_parts])
    ensures_lean = _join_props(
        [term for _name, term in seg.ensures_entries])
    by_proof = seg.clause if seg.clause_kind == "by-proof" else None
    by_ind = seg.clause if seg.clause_kind == "by-induction" else None
    by_assume = seg.clause if seg.clause_kind == "by-axiom" else None
    by_shape = seg.clause if seg.clause_kind == "by-shape" else None
    if seg.generated_proof is not None:
        by_proof = seg.generated_proof
    temp_lines = []
    temp_problems = []
    synth = Effect(
        gen, word, ctx.idx, ctx.n_effects, list(seg.in_elems),
        list(seg.out_elems), cond=None, where_text=seg.where_text,
        else_error=False, by_proof=by_proof, by_ind=by_ind,
        by_assume=by_assume, effect_body=ctx.effect_body,
        src_line=seg.ending.line if seg.ending else ctx.src_line,
        out_lines=temp_lines, problems=temp_problems,
        by_shape=by_shape, by_proof_macro=seg.clause_macro)
    synth.theorem_name = theorem_name
    synth.prog_app_override = seg.prog_app
    synth.doc_override = _seg_doc(ctx, seg)
    synth.force_general = True
    synth.force_flag = _seg_flag(ctx, seg)
    synth.caps = ctx.caps
    synth.by_proof_generated = seg.generated_proof is not None
    synth.rulesets = list(seg.rulesets)
    synth.owner = ctx.owner
    # Per-segment allowance (design D7): inferred from this
    # segment's tokens alone, so the suffix may not unfold the
    # prefix segment or definitions only the prefix used. Emitted
    # only under enforcement emission and only for a default-proved
    # segment (a clause segment is audited/admitted as today; the
    # generated cond-host composition and inline-induction segments
    # have no standalone default proof to restrict).
    if ctx.allowance_info is not None \
            and ctx.allowance_info["enforce"] \
            and seg.clause_kind is None \
            and seg.generated_proof is None \
            and not seg.inline_induction:
        info = ctx.allowance_info
        synth.allowance_names = _compute_allowance(
            gen, gen.defs, info["def_files"], info["owner"],
            word, seg.prog_name, seg.tokens, info["effect_thms"],
            info["declared_before"],
            info["ruleset_lemmas"](seg.rulesets),
            info.get("admitted_private") or frozenset(),
            info.get("rewrite_thms") or ())
    # Full prepare even for @by-shape segments: statement parts
    # (slots, cond, ensures) are needed for composition.
    synth.has_snapshots = True
    if not synth.prepare():
        raise _SnapProblem(
            temp_problems[-1] if temp_problems else
            f"{word}: snapshot segment cannot be stated")
    # Rename synthetic slots to the whole effect's slot names so
    # composition arguments are identity in the final context.
    for slot in synth.slots:
        elem = seg.in_elems[slot.pos] if slot.pos is not None \
            and slot.pos < len(seg.in_elems) else None
        if elem is None:
            continue
        norm = re.sub(r"\s+", " ", elem.strip())
        for whole in ctx.slots:
            whole_elem = ctx.in_elems[whole.pos] \
                if whole.pos is not None else None
            if whole_elem is not None and re.sub(
                    r"\s+", " ", whole_elem.strip()) == norm:
                slot.code, slot.body, slot.letter = \
                    whole.code, whole.body, whole.letter
                break
    synth.cond_lean = cond_lean
    if ensures_lean is not None:
        synth.ensures_lean = ensures_lean
        synth.ensures_lean_raw = None
    seg.synth = synth
    seg.raw = _picture_raw_trigger(seg.in_elems, seg.in_queue) or \
        _picture_raw_trigger(seg.out_elems, seg.out_queue) \
        if seg.ending is not None or seg.kind == "arm" else \
        _picture_raw_trigger(seg.in_elems, seg.in_queue)
    if seg.clause_kind == "by-shape":
        seg.raw = True
    if seg.raw and seg.clause_kind == "by-induction":
        raise _SnapProblem(
            f"{word}: @by-induction on a snapshot segment whose "
            f"picture needs a raw Spec statement is not supported; "
            f"use uppercase picture variables or @by-proof")
    if not synth.emit():
        raise _SnapProblem(
            temp_problems[-1] if temp_problems else
            f"{word}: snapshot segment cannot be emitted")
    seg.binder_info = _binder_info(synth, seg)
    return synth, temp_lines


def _seg_cond_parts(ctx, seg):
    """[(proof_name, lean_term)] for the segment requires clause:
    effect condition, cumulative facts before the segment, and (for
    arm segments) the branch fact. Proof names are resolved in the
    enclosing composition context by _seg_hw_proof."""
    parts = []
    if ctx.cond_lean is not None:
        parts.append(("hw_effect", f"({ctx.cond_lean})"))
    if seg.kind == "arm":
        parts.extend(seg.host.facts_before)
        if seg.host.kind == "cond":
            flag_lean = translate_expr(seg.host.arm_group["flag_elem"])
            parts.append(("hbranch", f"({flag_lean} ≠ 0)"))
    parts.extend(seg.facts_before)
    return parts


def _with_item_names(item):
    m = re.match(r"^\(([^:()]+):", item)
    if not m:
        return []
    return m.group(1).split()


def _binder_info(synth, seg=None):
    """Replicate the macro's binder list for a general-path
    statement: defs, Int vars (first-seen over ins/outs/requires/
    ensures, minus stoplist/rest/with/fresh-ensures vars), rest,
    second rest, hw, qq, with binders. Also fresh existential
    output vars and C-var binders. A segment's queue pictures take
    part too: a witness introduced in the outgoing queue picture
    is existential in the segment post, not a universal binder."""
    ins, outs = synth.snap_ins, synth.snap_outs
    in_queue = list(seg.in_queue) if seg is not None \
        and seg.in_queue else []
    out_queue = list(seg.out_queue) if seg is not None \
        and seg.out_queue else []

    def queue_elems(queue):
        # Scalar queue elements only: rest markers and quotation
        # slots contribute no Int binders.
        return [e for e in queue
                if e not in ("...", "∅", "..qq")
                and not e.startswith("[")
                and _quot_rest_name(e) is None]
    cond = synth.cond_lean
    ensures = synth.ensures_lean or synth.ensures_lean_raw
    with_items = synth.snap_with_items
    with_names = []
    for item in with_items:
        with_names.extend(_with_item_names(item))
    rest_name = None
    rest2_name = None
    for e in ins + outs:
        m = re.fullmatch(r"\.\. ([A-Za-z_][A-Za-z0-9_']*)", e)
        if m:
            if rest_name is None:
                rest_name = m.group(1)
            elif m.group(1) != rest_name and rest2_name is None \
                    and e in ins:
                rest2_name = m.group(1)
    if rest_name is None:
        rest_name = "rest"
    def idents_of(text):
        if not text:
            return []
        out = []
        for m in re.finditer(r"[A-Za-z_][A-Za-z0-9_']*", text):
            v = m.group(0)
            if v not in out:
                out.append(v)
        return out
    in_cands = []
    for e in ins + queue_elems(in_queue):
        for v in idents_of(e):
            if v not in in_cands:
                in_cands.append(v)
    for v in idents_of(cond):
        if v not in in_cands:
            in_cands.append(v)
    for item in with_items:
        for v in idents_of(item.split(":", 1)[1] if ":" in item else ""):
            if v not in in_cands:
                in_cands.append(v)
    ens_cands = idents_of(ensures)
    fresh = []
    if ensures is not None:
        for e in outs + queue_elems(out_queue):
            # Bare output elements, plus primed witnesses inside a
            # rendered stack term (prepare() collapses a picture
            # with a literal element, e.g. `0 K'`, into one
            # `[(K')] ++ [(0)] ++ (rest)` element; the primed
            # witness is still existential in the segment post).
            cands = [e] if re.fullmatch(
                r"[A-Za-z_][A-Za-z0-9_']*", e) else [
                v for v in idents_of(e) if v.endswith("'")]
            for v in cands:
                if v not in in_cands and v in ens_cands \
                        and v not in with_names \
                        and v not in _MACRO_STOPLIST \
                        and v != rest_name and v not in fresh:
                    fresh.append(v)
    vars_ = []
    for text in ins + outs + queue_elems(in_queue) + \
            queue_elems(out_queue) + ([cond] if cond else []) + \
            ([ensures] if ensures else []):
        for v in idents_of(text):
            if v in _MACRO_STOPLIST or v == rest_name \
                    or v == rest2_name or v in with_names \
                    or v in fresh or v in vars_:
                continue
            vars_.append(v)
    in_elems = [e for e in ins
                if not e.startswith(".. ") and e not in ("...", "∅")]
    out_elems = [e for e in outs
                 if not e.startswith(".. ") and e not in ("...", "∅")]
    in_empty = "∅" in ins
    out_empty = "∅" in outs
    in_explicit = any(e.startswith(".. ") or e == "..." for e in ins)
    out_explicit = any(e.startswith(".. ") or e == "..." for e in outs)
    in_rest = not in_empty
    out_rest = out_explicit or (bool(out_elems) and bool(in_elems)
                                and not in_explicit)
    binders = ["defs"] + vars_
    if in_rest or out_rest:
        binders.append(rest_name)
    if rest2_name is not None:
        binders.append(rest2_name)
    if cond is not None:
        binders.append("hw")
    binders.append("qq")
    binders.extend(with_names)
    c_vars = {}
    for item in with_items:
        m = re.fullmatch(
            r"\(h(C\d+) : (C\d+) = (.*)\)", item)
        if m:
            c_vars[m.group(2)] = (f"h{m.group(2)}", m.group(3))
    return {
        "binders": binders, "vars": vars_, "fresh": fresh,
        "rest_name": rest_name, "rest2_name": rest2_name,
        "with_names": with_names, "with_items": with_items,
        "c_vars": c_vars,
    }


def _stack_term(rendered, is_out, in_rendered):
    if len(rendered) == 1 and "++" in rendered[0]:
        return rendered[0]
    elems = []
    tail = None
    for e in rendered:
        if e.startswith(".. "):
            tail = e[3:]
        elif e == "...":
            tail = "rest"
        elif e == "∅":
            tail = "[]"
        else:
            elems.append(e)
    if tail is None:
        in_elems = [e for e in in_rendered
                    if not e.startswith(".. ")
                    and e not in ("...", "∅")]
        if not elems:
            tail = "[]"
        elif is_out and not in_elems and "∅" in in_rendered:
            tail = "[]"
        else:
            tail = "rest"
    if not elems:
        return tail
    return " :: ".join(f"({e})" for e in reversed(elems)) + f" :: {tail}"


def _queue_term(ctx, queue):
    if _queue_preserved(queue):
        return "qq"
    elems = []
    tail = "qq"
    for e in queue:
        if e == "∅":
            tail = "[]"
        elif e == "..." or e == "..qq":
            tail = "qq"
        elif _quot_rest_name(e) is not None:
            raise _SnapProblem(
                f"{ctx.name}: queue picture rest {e!r} is not "
                f"supported; write the queue elements over the "
                f"preserved queue, or ∅ for the exact queue")
        elif e.startswith("["):
            norm = re.sub(r"\s+", " ", e.strip())
            code = None
            for whole in ctx.slots:
                whole_elem = ctx.in_elems[whole.pos] \
                    if whole.pos is not None else None
                if whole_elem is not None and re.sub(
                        r"\s+", " ", whole_elem.strip()) == norm:
                    code = whole.code
                    break
            if code is None:
                raise _SnapProblem(
                    f"{ctx.name}: queue picture element {e!r} does "
                    f"not match an effect input slot")
            elems.append(code)
        else:
            elems.append(translate_expr(e))
    if not elems:
        return tail
    return " :: ".join(f"({e})" for e in reversed(elems)) + f" :: {tail}"


def _raw_segment_lines(ctx, seg):
    """Raw Spec statement for a segment whose picture shape the
    macro cannot state, with the same binders and proof ladder."""
    synth = seg.synth
    info = seg.binder_info
    in_stack = _stack_term(synth.snap_ins, False, synth.snap_ins)
    out_stack = _stack_term(synth.snap_outs, True, synth.snap_ins)
    in_queue = _queue_term(ctx, seg.in_queue)
    out_queue = _queue_term(ctx, seg.out_queue)
    head = "SpecExact" if _seg_flag(ctx, seg) == "exact" else "Spec"
    binders = ["(defs : Defs)"]
    binders += [f"({v} : Int)" for v in info["vars"]]
    if info["rest_name"] in info["binders"]:
        binders.append(f"({info['rest_name']} : Stack)")
    if info["rest2_name"] is not None:
        binders.append(f"({info['rest2_name']} : Stack)")
    if synth.cond_lean is not None:
        binders.append(f"(hw : {synth.cond_lean})")
    binders.append("(qq : Stack)")
    binders.extend(info["with_items"])
    pre = (f"(fun st qu _ _ acts d => st = {in_stack} ∧ "
           f"qu = {in_queue} ∧ acts = [] ∧ d = defs)")
    post_body = (f"s' = {out_stack} ∧ q' = {out_queue} ∧ "
                 f"acts' = [] ∧ d' = defs")
    ensures = synth.ensures_lean or synth.ensures_lean_raw
    if seg.clause_kind == "by-shape":
        # Shape-only admission: stack/queue shape plus facts already
        # known before the segment and weak-witness equalities. A
        # real ensures fact at the ending snapshot would be admitted
        # by the axiom, which @by-shape must not do.
        real = [(n, t) for n, t in seg.ensures_entries
                 if not re.fullmatch(r"\(([A-Za-z_][\w']*) = \1\)", t)]
        known = {t for _n, t in seg.facts_before}
        if seg.kind == "arm":
            known |= {t for _n, t in seg.host.facts_before}
        if any(t not in known for _n, t in real):
            raise _SnapProblem(
                f"{ctx.name}: @by-shape segment cannot admit the "
                f"ensures fact at its ending snapshot; use "
                f"@by-axiom for the whole segment contract")
        shape_entries = [(n, t) for n, t in seg.ensures_entries]
        if shape_entries:
            post_body += " ∧ " + " ∧ ".join(
                t for _n, t in shape_entries)
    elif ensures is not None:
        post_body += f" ∧ ({ensures})"
    for v in reversed(info["fresh"]):
        post_body = f"∃ ({v} : Int), {post_body}"
    post = f"(fun s' q' acts' d' => {post_body})"
    ty = f"{head} ({seg.prog_app}) {pre} {post}"
    lines = []
    if seg.clause_kind in ("by-axiom", "by-shape"):
        lines.append(f"-- ASSUMED: {seg.clause}")
        lines.append(_seg_doc(ctx, seg))
        lines.append(
            f"set_option linter.unusedVariables false in "
            f"axiom {seg.theorem_name} {' '.join(binders)} : {ty}")
        return lines
    if seg.generated_proof is not None:
        proof = seg.generated_proof
    elif seg.clause_kind == "by-proof":
        proof = seg.clause.strip()
        if proof.startswith("by\n") or proof.startswith("by "):
            proof = proof[2:].strip()
        if not seg.clause_macro:
            proof = re.sub(r"[A-Za-z_][A-Za-z0-9_']*Prog",
                           f"{ctx.ln}Prog", proof)
    elif synth.allowance_names is not None:
        # Raw segment under enforcement emission: same allowance,
        # carried by the tactic instead of `fbm_effect ... allow`.
        proof = (f"fbm_verify_sealed "
                 f"[{', '.join(synth.allowance_names)}]")
    else:
        proof = "fbm_verify"
    lines.append(_seg_doc(ctx, seg))
    proof_lines = proof.splitlines()
    lines.append(
        f"theorem {seg.theorem_name} {' '.join(binders)} : {ty} "
        f":= by {proof_lines[0]}")
    for extra in proof_lines[1:]:
        lines.append("  " + extra if extra.strip() else extra)
    return lines




def _seg_hw_proof(ctx, seg, enclosing):
    """Proof term for the segment requires conjunction in the
    enclosing context. `enclosing` is "top" (final theorem context:
    hw is the effect condition, facts are obtained midpoint names)
    or "cond" (host segment context: hw is the host requires
    conjunction, branch fact is hbranch, arm facts obtained)."""
    proofs = []
    host = seg.host if seg.kind == "arm" else None
    host_parts = host.cond_parts if host is not None else []
    for name, _term in seg.cond_parts:
        if enclosing == "top":
            proofs.append("hw" if name == "hw_effect" else name)
        else:
            if name == "hbranch":
                proofs.append("hbranch")
            elif name in [n for n, _t in seg.facts_before]:
                proofs.append(name)
            else:
                # Extract from the host hw conjunction by position.
                idx = [n for n, _t in host_parts].index(name)
                proofs.append(_conj_projection("hw", idx,
                                               len(host_parts)))
    if len(proofs) == 1:
        return proofs[0]
    return "⟨" + ", ".join(proofs) + "⟩"


def _conj_projection(base, idx, total):
    if total == 1:
        return base
    term = base
    for _ in range(idx):
        term += ".2"
    if idx < total - 1:
        term += ".1"
    return term


def _seg_args(ctx, seg, enclosing, enclosing_with_items,
              enclosing_binders):
    """Application arguments for a segment theorem in the enclosing
    context, in binder order."""
    info = seg.binder_info
    args = []
    for name in info["binders"]:
        if name == "defs":
            args.append("defs")
        elif name == "hw":
            args.append(_seg_hw_proof(ctx, seg, enclosing))
        elif name == "qq":
            args.append("qq")
        elif name in info["with_names"]:
            item = next(it for it in info["with_items"]
                        if name in _with_item_names(it))
            if item in enclosing_with_items:
                args.append(name)
            elif name in info["c_vars"]:
                _hyp, expr = info["c_vars"][name]
                args.append(f"({expr})")
            elif name.startswith("hC") and name[1:] in info["c_vars"]:
                args.append("rfl")
            else:
                raise _SnapProblem(
                    f"{ctx.name}: snapshot segment "
                    f"{seg.theorem_name} needs hypothesis {name} "
                    f"({item}), which the effect statement does "
                    f"not supply")
        elif name == info["rest_name"] or name == info["rest2_name"]:
            args.append(_rest_arg(ctx, seg, name, enclosing_binders))
        else:
            args.append(name)
    return args


def _rest_arg(ctx, seg, name, enclosing_binders):
    if name in enclosing_binders:
        return name
    # Anonymous-rest alias: the picture named the framed rest; the
    # enclosing context calls it `rest`.
    if "rest" in enclosing_binders:
        return "rest"
    raise _SnapProblem(
        f"{ctx.name}: snapshot picture rest ..{name} does not match "
        f"the effect rest or a slot output rest")


def _frame_intro(head, depth):
    if head == "SpecExact":
        names = [f"qq{depth}", f"inp{depth}", f"orc{depth}",
                 f"acts{depth}", f"defs{depth}", f"s{depth}",
                 f"q{depth}", f"hpre{depth}"]
    else:
        names = [f"R{depth}", f"qq{depth}", f"inp{depth}",
                 f"orc{depth}", f"acts{depth}", f"defs{depth}",
                 f"s{depth}", f"q{depth}", f"hpre{depth}"]
    return names


def _midpoint_obtain(seg_prev_entries, seg_prev_fresh, depth):
    names = list(seg_prev_fresh) + [
        f"hs{depth}", f"hq{depth}", f"ha{depth}", f"hd{depth}"]
    names += [n for n, _t in seg_prev_entries]
    return names


def _seg_proof_lines(ctx, seg, depth, indent, enclosing,
                     enclosing_with_items, enclosing_binders,
                     prev_entries, prev_fresh, is_final,
                     final_info, plan, post_fresh=None):
    """Tactic lines proving `Spec segProg midPrev post` by
    intro/obtain/apply. The final segment rebuilds the effect post
    (C-var stack expressions may differ syntactically)."""
    head = "SpecExact" if _seg_flag(ctx, seg) == "exact" else "Spec"
    frame = _frame_intro(head, depth)
    lines = [f"{indent}intro {' '.join(frame)}"]
    obtain_names = _midpoint_obtain(prev_entries, prev_fresh, depth)
    lines.append(
        f"{indent}obtain ⟨{', '.join(obtain_names)}⟩ := hpre{depth}")
    pre_proof = (f"⟨hs{depth}, hq{depth}, ha{depth}, hd{depth}⟩")
    frame_args = " ".join(frame[:-1])
    if seg.inline_induction and seg.kind in ("top", "arm"):
        applied = _rec_seg_applied(
            ctx, seg, plan, depth, frame_args, pre_proof, indent,
            lines)
    elif seg.inline_induction and seg.kind in ("cond", "eval"):
        # Host segment containing the recursive arm segment: no
        # standalone theorem; generate its proof here, where ih is
        # in context, under a shadowed host hw.
        if seg.cond_parts:
            hw_proof = _seg_hw_proof(ctx, seg, enclosing)
            cond_term = _join_props(
                [term for _n, term in seg.cond_parts])
            lines.append(
                f"{indent}have hw : {cond_term} := {hw_proof}")
        in_stack = _stack_term(seg.synth.snap_ins, False,
                               seg.synth.snap_ins)
        out_stack = _stack_term(seg.synth.snap_outs, True,
                                seg.synth.snap_ins)
        in_queue = _queue_term(ctx, seg.in_queue)
        out_queue = _queue_term(ctx, seg.out_queue)
        ensures = _join_props([t for _n, t in seg.ensures_entries])
        post_body = (f"s' = {out_stack} ∧ q' = {out_queue} ∧ "
                     f"acts' = [] ∧ d' = defs")
        if ensures is not None:
            post_body += f" ∧ ({ensures})"
        for v in reversed(seg.binder_info["fresh"]):
            post_body = f"∃ ({v} : Int), {post_body}"
        lines.append(
            f"{indent}have hhost{depth} : Spec ({seg.prog_app}) "
            f"(fun st qu _ _ acts d => st = {in_stack} ∧ "
            f"qu = {in_queue} ∧ acts = [] ∧ d = defs) "
            f"(fun s' q' acts' d' => {post_body}) := by")
        for proof_line in seg.generated_proof.splitlines():
            lines.append(f"{indent}  {proof_line}")
        applied = f"hhost{depth} {frame_args} {pre_proof}"
    else:
        args = _seg_args(ctx, seg, enclosing, enclosing_with_items,
                         enclosing_binders)
        applied = (f"{seg.theorem_name} {' '.join(args)} "
                   f"{frame_args} {pre_proof}")
    if not is_final:
        seg_fresh = seg.binder_info["fresh"] if seg.binder_info \
            else []
        carried = [v for v in (post_fresh or [])
                   if v not in seg_fresh]
        if not carried:
            lines.append(f"{indent}exact {applied}")
            return lines
        # The midpoint re-quantifies witnesses carried in from the
        # previous midpoint (they are not in scope where the
        # seqMid refine names the midpoint, only after this
        # bullet's obtain). Rebuild the applied result with the
        # carried witnesses supplied from context.
        lines.append(f"{indent}have hmid{depth} := {applied}")
        lines.append(
            f"{indent}obtain ⟨fuel{depth}, s1_{depth}, "
            f"q1_{depth}, a1_{depth}, d1_{depth}, "
            f"hpost{depth}, hexec{depth}⟩ := hmid{depth}")
        post_names = list(seg_fresh) + [
            f"hsm{depth}", f"hqm{depth}", f"ham{depth}",
            f"hdm{depth}"] + [n for n, _t in seg.ensures_entries]
        lines.append(
            f"{indent}obtain ⟨{', '.join(post_names)}⟩ "
            f":= hpost{depth}")
        post_tuple = carried + list(seg_fresh) + [
            f"hsm{depth}", f"hqm{depth}", f"ham{depth}",
            f"hdm{depth}"] + [n for n, _t in seg.ensures_entries]
        lines.append(
            f"{indent}exact ⟨fuel{depth}, s1_{depth}, "
            f"q1_{depth}, a1_{depth}, d1_{depth}, "
            f"⟨{', '.join(post_tuple)}⟩, hexec{depth}⟩")
        return lines
    # Final segment: rebuild the post.
    lines.append(f"{indent}have hfin{depth} := {applied}")
    lines.append(
        f"{indent}obtain ⟨fuel{depth}, s1_{depth}, q1_{depth}, "
        f"a1_{depth}, d1_{depth}, hpost{depth}, hexec{depth}⟩ "
        f":= hfin{depth}")
    post_names = list(final_info["fresh"]) + [
        f"hs1_{depth}", f"hq1_{depth}", f"ha1_{depth}",
        f"hd1_{depth}"]
    if ctx.ensures_lean is not None or ctx.ensures_lean_raw is not None:
        post_names.append(f"hens{depth}")
    lines.append(
        f"{indent}obtain ⟨{', '.join(post_names)}⟩ := hpost{depth}")
    c_hyps = [hyp for hyp, _e in final_info["c_vars"].values()]
    stack_proof = f"(by rw [hs1_{depth}]"
    if c_hyps:
        stack_proof += f"; all_goals simp only [{', '.join(c_hyps)}]"
    stack_proof += ")"
    post_tuple = list(final_info["fresh"]) + [
        stack_proof, f"hq1_{depth}", f"ha1_{depth}", f"hd1_{depth}"]
    if ctx.ensures_lean is not None or ctx.ensures_lean_raw is not None:
        post_tuple.append(f"hens{depth}")
    lines.append(
        f"{indent}exact ⟨fuel{depth}, s1_{depth}, q1_{depth}, "
        f"a1_{depth}, d1_{depth}, ⟨{', '.join(post_tuple)}⟩, "
        f"hexec{depth}⟩")
    return lines


def _mid_lambda(ctx, seg, carried=()):
    """Explicit midpoint predicate for seqMid: the segment post
    (existential witnesses, stack/queue equalities, cumulative
    ensures facts). Refine cannot infer it from the bullets.
    Witnesses carried in from the previous midpoint are
    re-quantified here: they only enter scope at the bullet's
    obtain, after the refine has named this predicate, so the
    predicate must not reference them free."""
    out_stack = _stack_term(seg.synth.snap_outs, True,
                            seg.synth.snap_ins)
    out_queue = _queue_term(ctx, seg.out_queue)
    ensures = _join_props([t for _n, t in seg.ensures_entries])
    body = (f"s' = {out_stack} ∧ q' = {out_queue} ∧ "
            f"acts' = [] ∧ d' = defs")
    if ensures is not None:
        body += f" ∧ ({ensures})"
    for v in reversed(list(carried) + seg.binder_info["fresh"]):
        body = f"∃ ({v} : Int), {body}"
    return f"(fun s' q' acts' d' => {body})"


def _chain_lines(ctx, segs, depth, indent, enclosing,
                 enclosing_with_items, enclosing_binders,
                 prev_entries, prev_fresh, final_info, plan):
    """Composition tactic for a segment chain: seqMid bullets, each
    segment proved from the previous midpoint."""
    if len(segs) == 1:
        return _seg_proof_lines(
            ctx, segs[0], depth, indent, enclosing,
            enclosing_with_items, enclosing_binders, prev_entries,
            prev_fresh, True, final_info, plan)
    head = "SpecExact" if _seg_flag(ctx, segs[0]) == "exact" else "Spec"
    seg = segs[0]
    seg_fresh = seg.binder_info["fresh"] if seg.binder_info else []
    carried = [v for v in prev_fresh if v not in seg_fresh]
    mid_fresh = carried + seg_fresh
    # p1/p2 explicit: with three or more segments, unification
    # against the append goal can split at the wrong boundary.
    rest_prog = " ++ ".join(s.prog_app for s in segs[1:])
    lines = [f"{indent}refine {head}.seqMid "
             f"(p1 := {seg.prog_app}) (p2 := {rest_prog}) "
             f"(mid := {_mid_lambda(ctx, seg, carried)}) ?_ ?_"]
    first = _seg_proof_lines(
        ctx, seg, depth, indent + "  ", enclosing,
        enclosing_with_items, enclosing_binders, prev_entries,
        prev_fresh, False, final_info, plan, post_fresh=mid_fresh)
    lines.append(f"{indent}· " + first[0].strip())
    lines.extend(first[1:])
    next_entries = seg.ensures_entries
    next_fresh = mid_fresh
    rest = _chain_lines(
        ctx, segs[1:], depth + 1, indent + "  ", enclosing,
        enclosing_with_items, enclosing_binders, next_entries,
        next_fresh, final_info, plan)
    lines.append(f"{indent}· " + rest[0].strip())
    lines.extend(rest[1:])
    return lines


def _top_conjuncts(term):
    """Top-level conjuncts of a Lean proposition term, outer
    parentheses stripped. A fact under `∨`/`¬`/`→` is not a
    conjunct and does not decide anything on its own."""
    term = term.strip()
    while term.startswith("(") and term.endswith(")"):
        depth = 0
        wraps = True
        for i, ch in enumerate(term):
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                depth -= 1
                if depth == 0 and i < len(term) - 1:
                    wraps = False
                    break
        if not wraps:
            break
        term = term[1:-1].strip()
    parts = []
    depth = 0
    start = 0
    for i, ch in enumerate(term):
        if ch in "([{":
            depth += 1
        elif ch in ")]}":
            depth -= 1
        elif ch == "∧" and depth == 0:
            parts.append(term[start:i].strip())
            start = i + 1
    parts.append(term[start:].strip())
    if len(parts) > 1:
        out = []
        for part in parts:
            out.extend(_top_conjuncts(part))
        return out
    return parts


def _cond_segment_proof(ctx, seg, plan, final_info):
    """Generated proof tactic for a cond/eval host segment: push,
    then cond/eval with the arm segment chain as concrete hbody."""
    group = seg.arm_group
    unit = group["unit"]
    quot_index = group["quot_index"]
    lit_index = None
    acc = 0
    for i, tok in enumerate(ctx.gen.defs[ctx.name]):
        if i == quot_index:
            lit_index = acc + _lit_consumption(
                ctx.gen, ctx.name, tok) - 1
            break
        acc += _lit_consumption(ctx.gen, ctx.name, tok)
    arm_segs = group["arm_segs"]
    # Arm chain final info: fresh vars of the final arm segment,
    # ensures entries are the host post entries.
    arm_final_info = {
        "fresh": arm_segs[-1].binder_info["fresh"],
        "c_vars": arm_segs[-1].binder_info["c_vars"],
    }
    # The chain rebuild in _seg_proof_lines reads ctx ensures for
    # the hens component; for the arm chain the post ensures are
    # the final arm segment entries. Temporarily align by passing
    # a final_info marker the rebuild checks.
    arm_chain = _arm_chain_lines(ctx, seg, plan, arm_final_info)
    harm = "\n".join(arm_chain)
    lines = []
    lines.append(
        f"rw [show {seg.prog_app} = [Tok.push lit{lit_index}] ++ "
        f"[Tok.{'cond' if unit == 'cond' else 'eval'}] "
        f"by simp [{seg.prog_name}]]")
    if unit == "eval":
        lines.append("refine Spec.seq Spec.push ?_")
        lines.append(
            f"exact Spec.eval_post hlookupLit{lit_index} (by\n"
            f"{harm}\n)")
        return "\n".join(lines)
    flag_lean = translate_expr(group["flag_elem"])
    cond_terms = [term for _n, term in seg.cond_parts]
    # The flag is decided only when a top-level conjunct of the
    # requires/facts states it outright; `F ≠ 0` appearing under a
    # disjunction (e.g. `F ≠ 0 ∨ F = 0`) decides nothing, and the
    # by_cases route below must handle it.
    conjuncts = [c for t in cond_terms for c in _top_conjuncts(t)]
    decided_nonzero = f"{flag_lean} ≠ 0" in conjuncts
    decided_zero = f"{flag_lean} = 0" in conjuncts
    post_facts = []
    for name, _term in seg.ensures_entries:
        # Host post facts are the cumulative entries; in the host
        # context they are hw components (before facts) plus the
        # merge ensures, which the zero path must also establish.
        post_facts.append(name)
    if decided_nonzero:
        lines.append(f"have hbranch : {flag_lean} ≠ 0 := by omega")
        lines.append("refine Spec.seq Spec.push ?_")
        lines.append(
            f"exact Spec.cond_nonzero_post hbranch "
            f"hlookupLit{lit_index} (by\n{harm}\n)")
    elif decided_zero and seg.out_elems == group["arm_in_elems"]:
        fact_proofs = _host_post_fact_proofs(ctx, seg)
        tuple_parts = ["rfl", "rfl", "rfl", "rfl"] + fact_proofs
        lines.append("refine Spec.seq Spec.push ?_")
        lines.append(
            f"exact Spec.cond_zero_post (by omega : {flag_lean} = 0) "
            f"⟨{', '.join(tuple_parts)}⟩")
    else:
        # Undecided syntactically: split on the flag. The zero
        # branch proves the merge post from the untouched stack
        # when the merge picture is the arm input picture; when it
        # differs, omega must derive a contradiction from the
        # requires/facts (the flag is in fact nonzero), otherwise
        # the segment proof fails naming this segment -- the merge
        # assertion does not hold on the zero path.
        fact_proofs = _host_post_fact_proofs(ctx, seg)
        # Stack equality on the zero path: rewriting the flag to 0
        # closes it when the merge picture is the arm picture with
        # the flag evaluated; otherwise omega must find the
        # requires/facts contradict the zero flag.
        stack_proof = ("(by first | rfl "
                       "| (rw [hbranch]; all_goals omega) "
                       "| omega | (simp [hbranch] at hw ⊢; omega) "
                       "| simp [hbranch] at hw ⊢)")
        tuple_parts = [stack_proof, "rfl", "rfl", "rfl"] + fact_proofs
        zero_post = f"⟨{', '.join(tuple_parts)}⟩"
        lines.append(f"by_cases hbranch : {flag_lean} = 0")
        lines.append("· refine Spec.seq Spec.push ?_")
        lines.append(
            f"  exact Spec.cond_zero_post hbranch {zero_post}")
        lines.append("· have hbranch' : " + flag_lean + " ≠ 0 := hbranch")
        # Arm chain references hbranch; rename in the harm tactic.
        harm_nz = harm.replace("hbranch", "hbranch'")
        lines.append("  refine Spec.seq Spec.push ?_")
        lines.append(
            f"  exact Spec.cond_nonzero_post hbranch' "
            f"hlookupLit{lit_index} (by\n{harm_nz}\n  )")
    return "\n".join(lines)


def _host_post_fact_proofs(ctx, seg):
    """Proof terms for host post ensures entries in the host
    context (zero path): before-facts are hw components; a merge
    ensures fact must follow by omega/assumption."""
    proofs = []
    host_part_names = [n for n, _t in seg.cond_parts]
    for name, _term in seg.ensures_entries:
        if name in host_part_names:
            idx = host_part_names.index(name)
            proofs.append(_conj_projection(
                "hw", idx, len(host_part_names)))
        else:
            proofs.append("(by first | assumption | omega)")
    return proofs


def _arm_chain_lines(ctx, host, plan, arm_final_info):
    """Arm segment chain tactic proving Spec body armPre hostPost.
    The goal prog is the quotation body; `show` changes it to the
    arm segment prog append (defeq by Prog unfolding)."""
    arm_segs = host.arm_group["arm_segs"]
    chain_prog = " ++ ".join(seg.prog_app for seg in arm_segs)
    lines = [f"  show Spec ({chain_prog}) _ _"]
    enclosing_with = host.binder_info["with_items"]
    enclosing_binders = host.binder_info["binders"]
    # Final arm rebuild: post ensures are the final arm entries.
    saved = (ctx.ensures_lean, ctx.ensures_lean_raw)
    if arm_segs[-1].ensures_entries:
        ctx.ensures_lean = " ∧ ".join(
            t for _n, t in arm_segs[-1].ensures_entries)
        ctx.ensures_lean_raw = None
    else:
        ctx.ensures_lean = None
        ctx.ensures_lean_raw = None
    try:
        lines.extend(_chain_lines(
            ctx, arm_segs, 10, "  ", "cond", enclosing_with,
            enclosing_binders, [], [], arm_final_info, plan))
    finally:
        ctx.ensures_lean, ctx.ensures_lean_raw = saved
    return lines




def _decrease_theorem(ctx, plan, final_info):
    """Strict-decrease obligation theorem for snapshot induction:
    the decreases measure at the recursive call is below the entry
    measure, under the effect condition, cumulative snapshot facts,
    and the branch fact when the call is in a conditional arm.
    Returns (lines, theorem_name, binder_names)."""
    dec = plan["decrease"]
    ind = plan["induction"]
    rec_seg = ind["rec_seg"]
    label = _snap_label_ident(dec["snap"]) if dec["snap"] else "final"
    name = f"{ctx.ln}_snapshot_{label}_decreases{ctx.suffix}"
    # Binders: every bound variable the obligation mentions.
    mentioned = []
    texts = [dec["lean"], ind["entry_lean"]]
    if ctx.cond_lean:
        texts.append(ctx.cond_lean)
    fact_entries = []
    if rec_seg.kind == "arm":
        fact_entries.extend(rec_seg.host.facts_before)
    fact_entries.extend(rec_seg.facts_before)
    texts.extend(t for _n, t in fact_entries)
    for text in texts:
        for v in _expr_idents(text):
            if v not in mentioned and v not in _MACRO_STOPLIST:
                mentioned.append(v)
    rest_name = final_info["rest_name"]
    binders = []
    binder_names = []
    for v in mentioned:
        if v == rest_name or v == "qq":
            binders.append(f"({v} : Stack)")
        else:
            binders.append(f"({v} : Int)")
        binder_names.append(v)
    if ctx.cond_lean is not None:
        binders.append(f"(hw : {ctx.cond_lean})")
        binder_names.append("hw")
    for fact_name, term in fact_entries:
        binders.append(f"({fact_name} : {term})")
        binder_names.append(fact_name)
    if rec_seg.kind == "arm" and rec_seg.host.kind == "cond":
        flag_lean = translate_expr(
            rec_seg.host.arm_group["flag_elem"])
        binders.append(f"(hbranch : {flag_lean} ≠ 0)")
        binder_names.append("hbranch")
    case = f" case {ctx.idx + 1}" if ctx.n_effects > 1 else ""
    doc = (f"/- {ctx.name}: @snapshot {label} decreases{case}"
           f"{_snap_location(dec['snap'])} -/")
    lines = [doc,
             f"theorem {name} {' '.join(binders)} : "
             f"{dec['nat']} < {dec['entry_nat']} := by "
             f"intros; omega"]
    return lines, name, binder_names


def _rec_seg_applied(ctx, seg, plan, depth, frame_args, pre_proof,
                     indent, lines):
    """Applied proof term for the recursive-call segment inside the
    induction key: Spec.call over the induction hypothesis, with a
    consequence step when the segment post is a snapshot picture
    rather than the effect post. Appends `have` lines to `lines`."""
    ind = plan["induction"]
    dec = plan["decrease"]
    final_info = plan["final_info"]
    # Call input values for the effect variables, positionally from
    # the segment input picture.
    in_vars = [e for e in ctx.in_elems
               if _parse_quot_slot(e) is None
               and _quot_rest_name(e) is None and e not in ("...", "∅")]
    picture_elems = [e for e in seg.in_elems
                     if _quot_rest_name(e) is None
                     and e not in ("...", "∅")]
    subst = {}
    for var, elem in zip(in_vars, picture_elems):
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_']*", var):
            subst[var] = f"({translate_expr(elem)})" \
                if not elem.startswith("[") else elem
    key_vars = plan["key_vars"]
    call_args = []
    for v in key_vars:
        call_args.append(subst.get(v, v))
    # C-var values at the call, with input vars substituted.
    for cname, (_hyp, expr) in final_info["c_vars"].items():
        call_expr = expr
        for var, val in subst.items():
            call_expr = re.sub(rf"\b{re.escape(var)}\b", val, call_expr)
        call_args.append(f"({call_expr})")
        call_args.append("rfl")
    dec_name, dec_binders = plan["decrease_theorem"]
    dec_args = []
    for name in dec_binders:
        if seg.kind == "arm" and name == "hw":
            host_parts = [n for n, _t in seg.host.cond_parts]
            dec_args.append(_conj_projection(
                "hw", host_parts.index("hw_effect"), len(host_parts))
                if "hw_effect" in host_parts else "hw")
        elif seg.kind == "arm" and name in [
                n for n, _t in seg.host.facts_before]:
            host_parts = [n for n, _t in seg.host.cond_parts]
            dec_args.append(_conj_projection(
                "hw", host_parts.index(name), len(host_parts)))
        else:
            dec_args.append(name)
    hw_arg = []
    if ctx.cond_lean is not None:
        hw_arg = ["(by first | assumption | omega)"]
    var_args = call_args[:len(key_vars)]
    c_args = call_args[len(key_vars):]
    dec_proof = (f"(by have hdec := {dec_name} "
                 f"{' '.join(dec_args)}; omega)")
    # Entry measure at the call equals the decreases measure: rfl
    # for countdown shapes, but when the decrease is stated over
    # entry variables and the call picture over a witness (or vice
    # versa) the snapshot facts must bridge them, so omega.
    ih_app = (f"ih {dec['nat']} {dec_proof} "
              f"{' '.join(var_args)} {final_info['rest_name']} qq "
              + (" ".join(c_args) + " " if c_args else "")
              + (" ".join(hw_arg) + " " if hw_arg else "")
              + "(by omega)")
    hself = f"hself_{ctx.ln}"
    lines.append(
        f"{indent}have hrec{depth} := Spec.call {hself} ({ih_app})")
    if seg.is_final and seg.kind == "top":
        return f"hrec{depth} {frame_args} {pre_proof}"
    # Snapshot post after the call: consequence from the effect post.
    in_stack = _stack_term(seg.synth.snap_ins, False, seg.synth.snap_ins)
    out_stack = _stack_term(seg.synth.snap_outs, True, seg.synth.snap_ins)
    in_queue = _queue_term(ctx, seg.in_queue)
    out_queue = _queue_term(ctx, seg.out_queue)
    ensures = _join_props([t for _n, t in seg.ensures_entries])
    post_body = (f"s' = {out_stack} ∧ q' = {out_queue} ∧ "
                 f"acts' = [] ∧ d' = defs")
    if ensures is not None:
        post_body += f" ∧ ({ensures})"
    fresh = seg.binder_info["fresh"]
    for v in reversed(fresh):
        post_body = f"∃ ({v} : Int), {post_body}"
    lines.append(
        f"{indent}have hrecSpec{depth} : Spec ({seg.prog_app}) "
        f"(fun st qu _ _ acts d => st = {in_stack} ∧ "
        f"qu = {in_queue} ∧ acts = [] ∧ d = defs) "
        f"(fun s' q' acts' d' => {post_body}) := by")
    lines.append(f"{indent}  refine Spec.conseq hrec{depth} ?_ ?_")
    lines.append(
        f"{indent}  · intro s q inp orc acts defs h; exact h")
    post_names = ["hsx", "hqx", "hax", "hdx"]
    if ctx.ensures_lean is not None or ctx.ensures_lean_raw is not None:
        post_names.append("hensx")
    # Fresh witness values from the corresponding output elements.
    fresh_values = []
    out_elems = [e for e in seg.out_elems
                 if _quot_rest_name(e) is None and e not in ("...", "∅")]
    effect_out = [e for e in ctx.out_elems
                  if _quot_rest_name(e) is None and e not in ("...", "∅")]
    for v in fresh:
        value = v
        if v in out_elems:
            pos = out_elems.index(v)
            if pos < len(effect_out):
                value = f"({translate_expr(effect_out[pos])})"
        fresh_values.append(value)
    fact_proofs = ["(by first | assumption | omega)"
                   for _n, _t in seg.ensures_entries]
    tuple_parts = fresh_values + ["hsx", "hqx", "hax", "hdx"] + fact_proofs
    lines.append(
        f"{indent}  · intro s' q' acts' d' h; "
        f"obtain ⟨{', '.join(post_names)}⟩ := h; "
        f"exact ⟨{', '.join(tuple_parts)}⟩")
    return f"hrecSpec{depth} {frame_args} {pre_proof}"


def _induction_key_tactic(ctx, plan, chain_lines):
    """Strong-induction composition tactic for a recursive
    snapshotted word. `chain_lines` proves the segment chain given
    the key binders and `ih` in context."""
    final_info = plan["final_info"]
    ind = plan["induction"]
    synth_ins = ctx.snap_ins
    synth_outs = ctx.snap_outs
    in_stack = _stack_term(synth_ins, False, synth_ins)
    out_stack = _stack_term(synth_outs, True, synth_ins)
    post_body = (f"s' = {out_stack} ∧ q' = qq ∧ acts' = [] ∧ "
                 f"d' = defs")
    ensures = ctx.ensures_lean or ctx.ensures_lean_raw
    if ensures is not None:
        post_body += f" ∧ ({ensures})"
    for v in reversed(final_info["fresh"]):
        post_body = f"∃ ({v} : Int), {post_body}"
    key_vars = plan["key_vars"]
    binders = ["(m : Nat)"]
    binders += [f"({v} : Int)" for v in key_vars]
    binders.append(f"({final_info['rest_name']} qq : Stack)")
    for cname, (hyp, expr) in final_info["c_vars"].items():
        binders.append(f"({cname} : Int)")
        binders.append(f"({hyp} : {cname} = {expr})")
    if ctx.cond_lean is not None:
        binders.append(f"(hw : {ctx.cond_lean})")
    intro_names = ["m"] + key_vars + [final_info["rest_name"], "qq"]
    for cname, (hyp, _e) in final_info["c_vars"].items():
        intro_names += [cname, hyp]
    if ctx.cond_lean is not None:
        intro_names.append("hw")
    intro_names.append("e")
    lines = []
    lines.append(
        f"have key : ∀ {' '.join(binders)}, "
        f"{ind['entry_nat']} = m → Spec ({ctx._prog_app()}) "
        f"(fun st qu _ _ acts d => st = {in_stack} ∧ qu = qq ∧ "
        f"acts = [] ∧ d = defs) "
        f"(fun s' q' acts' d' => {post_body}) := by")
    lines.append("  intro m")
    lines.append("  induction m using Nat.strong_induction_on with")
    lines.append("  | _ m ih =>")
    lines.append(f"    intro {' '.join(intro_names[1:])}")
    for line in chain_lines:
        lines.append("    " + line if line.strip() else line)
    exact_args = ["_"] + key_vars + [final_info["rest_name"], "qq"]
    for cname, (hyp, _e) in final_info["c_vars"].items():
        exact_args += [cname, hyp]
    if ctx.cond_lean is not None:
        exact_args.append("hw")
    exact_args.append("rfl")
    lines.append(f"exact key {' '.join(exact_args)}")
    return "\n".join(lines)


def _emit_snapshot_segments(ctx, snaps, text, prog_emitted):
    """Emit segment obligations for one local effect case and
    return (lines, composition_tactic, assumed_labels). The caller
    mutates ctx to carry the composition tactic as its proof.
    Raises _SnapProblem."""
    plan = _snapshot_plan(ctx, snaps, text)
    top_segs = plan["top_segs"]
    # Segment theorem names for the sealing audit: the composed
    # final theorem delegates to these proofs, so a callee
    # effect applied in a segment is composition, not leakage,
    # even when the composition equation names the callee Prog.
    # The audit checks each segment separately: a segment that
    # names the Prog without applying its effect is a traversal
    # item even if another segment composes the same callee.
    ctx.snapshot_segment_thms = [
        _seg_names(ctx, seg)[0]
        for seg in top_segs
        for seg in [seg] + list(seg.arm_group["arm_segs"]
                                if seg.arm_group else [])]
    # Dry-emit the final effect statement to capture its binders and
    # with-items (the composition context), without emitting it.
    saved = (ctx.by_proof, ctx.by_induction, ctx.by_assume,
             ctx.by_shape, ctx.out_lines, ctx.problems,
             ctx.by_proof_macro, ctx.by_proof_generated)
    ctx.by_proof = "fbm_verify"
    ctx.by_induction = None
    ctx.by_assume = None
    ctx.by_shape = None
    ctx.out_lines = []
    ctx.problems = []
    ctx.by_proof_generated = True
    try:
        if not ctx.emit():
            raise _SnapProblem(
                ctx.problems[-1] if ctx.problems else
                f"{ctx.name}: effect statement cannot be emitted")
    finally:
        (ctx.by_proof, ctx.by_induction, ctx.by_assume,
         ctx.by_shape, ctx.out_lines, ctx.problems,
         ctx.by_proof_macro, ctx.by_proof_generated) = saved
    final_info = _binder_info(ctx)
    plan["final_info"] = final_info
    # Key vars: final Int vars not fixed by with-hypotheses.
    with_hyp_idents = set()
    for item in final_info["with_items"]:
        names = _with_item_names(item)
        if len(names) == 1 and names[0].startswith("h"):
            with_hyp_idents.update(_expr_idents(item))
    plan["key_vars"] = [v for v in final_info["vars"]
                        if v not in with_hyp_idents]
    # Create synthetic segment statements. Host cond/eval segments
    # first (binder info for the arm chain context), then arm
    # segments, then the generated host proof, then host again.
    seg_lines = {}
    for seg in top_segs:
        synth, dry = _make_segment_synth(ctx, seg, plan)
        seg_lines[id(seg)] = dry
        if seg.arm_group:
            for aseg in seg.arm_group["arm_segs"]:
                _asynth, adry = _make_segment_synth(ctx, aseg, plan)
                seg_lines[id(aseg)] = adry
            if not seg.inline_induction:
                seg.generated_proof = _cond_segment_proof(
                    ctx, seg, plan, final_info)
                synth, dry = _make_segment_synth(ctx, seg, plan)
                seg_lines[id(seg)] = dry
    # Admitted segments and taint labels.
    assumed_labels = []
    for seg in _all_segs(plan):
        if seg.clause_kind in ("by-axiom", "by-shape"):
            seg.admitted = seg.clause
            if seg.ending is not None:
                label = seg.ending.label
            elif seg.kind == "arm":
                label = "final arm segment"
            else:
                label = "final segment"
            assumed_labels.append(f"{label}: {seg.clause}")
    # Decrease obligation.
    lines = []
    if plan["decrease"] is not None:
        dec_lines, dec_name, dec_binders = _decrease_theorem(
            ctx, plan, final_info)
        plan["decrease_theorem"] = (dec_name, dec_binders)
        lines.extend(dec_lines)
        lines.append("")
    # Segment Prog definitions (once per word across effect cases).
    for seg in _all_segs(plan):
        if seg.prog_name in prog_emitted:
            continue
        prog_emitted.add(seg.prog_name)
        lines.append(_prog_def_line(
            seg.prog_name, seg.prog_parts, seg.prog_self_vars,
            seg.prog_lit_vars))
    if lines and lines[-1] != "":
        lines.append("")
    # Segment theorems in body order; inline induction segments
    # (recursive call, or a cond host containing it) have no
    # standalone theorem.
    for seg in top_segs:
        if seg.arm_group:
            for aseg in seg.arm_group["arm_segs"]:
                if aseg.inline_induction:
                    continue
                lines.extend(_segment_decl_lines(ctx, aseg,
                                                 seg_lines[id(aseg)]))
                lines.append("")
        if seg.inline_induction:
            continue
        lines.extend(_segment_decl_lines(ctx, seg, seg_lines[id(seg)]))
        lines.append("")
    # Composition tactic.
    chain_prog = " ++ ".join(seg.prog_app for seg in top_segs)
    prog_names = ", ".join(
        [f"{ctx.ln}Prog"] + [seg.prog_name for seg in top_segs])
    chain = [f"rw [show {ctx._prog_app()} = {chain_prog} "
             f"by simp [{prog_names}, List.append_assoc]]"]
    if plan["induction"] is not None and \
            plan["induction"]["rec_seg"].kind == "arm":
        # The host cond segment proof is generated inside the key,
        # where ih is in context.
        host = plan["induction"]["rec_seg"].host
        host.generated_proof = _cond_segment_proof(
            ctx, host, plan, final_info)
        _make_segment_synth(ctx, host, plan)
    chain.extend(_chain_lines(
        ctx, top_segs, 0, "", "top", final_info["with_items"],
        final_info["binders"], [], [], final_info, plan))
    if plan["induction"] is not None:
        tactic = _induction_key_tactic(ctx, plan, chain)
    else:
        tactic = "\n".join(chain)
    return lines, tactic, assumed_labels


def _segment_decl_lines(ctx, seg, dry_lines):
    if seg.raw:
        return _raw_segment_lines(ctx, seg)
    return dry_lines



# ---------------------------------------------------------------------------
# Sealed-definitions stage 2: inferred allowances + named rulesets
# (design D2/D4, tasks 2.1-2.4). The allowance for one theorem (or
# one snapshot segment) is computed here, once, and consumed by both
# the prover (trailing `allow [...]` on `fbm_effect`, partitioned by
# environment kind in `fbm_verify_sealed`) and the audit (direct
# callees below). Emission is gated: `allow [...]` switches a proof
# to sealed mode, so it is emitted only when the run's target file
# is selected enforced (sealing.toml, stage 3; FBM_SEALING_ENFORCE
# overrides for diagnostics) and only on default-proved theorems.
# An audit-mode file's output carries no allowance.
# ---------------------------------------------------------------------------

def _ordered_callees(tokens, defs):
    """Direct callees of a token list in first-appearance order:
    defined words and primitives, including words inside quotation
    literals (their `Prog` rides a lookup hypothesis and their
    effect is the composition interface at eval)."""
    out = []
    seen = set()

    def visit(toks):
        for tok in toks:
            if isinstance(tok, str) and tok.startswith("["):
                try:
                    visit(_literal_inner_tokens(tok))
                except ValueError:
                    continue
            elif isinstance(tok, str) and (tok in defs or tok in PRIMS):
                if tok not in seen:
                    seen.add(tok)
                    out.append(tok)

    visit(tokens)
    return out


def _compute_allowance(gen, defs, def_files, owner, own_word, own_prog,
                       tokens, effect_thms, declared_before,
                       ruleset_lemmas, admitted_private=frozenset(),
                       rewrite_thms=()):
    """The inferred allowance (design D2) as the flat name list the
    probe encoding carries: own `Prog` (or segment `Prog`),
    reachable same-file private helpers' `Prog` definitions
    (transitively; a helper on the recursion frontier is composed
    through its effect instead of unfolded, the D1 recursive-call
    exception), direct callees' effect theorems (including callees
    reached inside unfolded private helpers and quotation
    literals, and imported axioms in per-file mode), then the
    declared rulesets' lemmas. An admitted (`@by-axiom`/`@by-shape`)
    private word's theorem is never included, for any
    caller: `admitted_private` names those words (private-effect-
    policy task 3.1), so the caller unfolds the private body under
    the same-file allowance or fails. The default ruleset is not listed:
    `fbm_verify_sealed` always adds `FbmVerify.defaultRuleset`.

    `owner` is the file defining the word/segment body (boundary
    marks; None for markerless input, which acts as one pseudo-file
    so private helpers are same-file there). Public/private is the
    `_` prefix rule. A callee effect theorem declared after this
    theorem in the generated file is omitted: the prover cannot
    apply a constant that does not exist yet, and naming it would
    be an unknown-name error, so that shape stays audit debt until
    the annotation order or the contract changes. The word's own
    effect is never a candidate (recursive calls compose through
    `ih`)."""
    unfold = [own_prog]
    callees = []
    visited_helpers = set()

    def add_callee_effects(word):
        if word.startswith("_") and word in admitted_private:
            # private-effect-policy task 3.1: an admitted
            # (@by-axiom/@by-shape) private word's theorem
            # is never offered to any caller. The caller unfolds
            # the private body under the same-file allowance or
            # fails, surfacing the dependence for disposition.
            return
        for thm in effect_thms.get(word, []):
            if thm in declared_before and thm not in callees:
                callees.append(thm)

    def visit(toks):
        for callee in _ordered_callees(toks, defs):
            if callee == own_word:
                continue
            if callee in PRIMS and callee not in defs:
                add_callee_effects(callee)
                continue
            private_same_file = (
                callee.startswith("_")
                and def_files.get(callee) == owner)
            if private_same_file and callee not in gen.frontier:
                prog = lean_name(callee) + "Prog"
                if prog not in unfold:
                    unfold.append(prog)
                add_callee_effects(callee)
                if callee not in visited_helpers:
                    visited_helpers.add(callee)
                    visit(defs.get(callee, []))
            else:
                # Public callee, cross-file private helper, or
                # recursive-frontier helper: sealed, composed
                # through its effect theorem if it has one.
                add_callee_effects(callee)

    visit(tokens)
    names = unfold + callees
    # Verified-rewrite candidates (rewrites.ff prelude): in every
    # allowance, but the prover tries them only after ordinary
    # callees and the sealed-head check, so they never compose
    # through a sealed callee body in place of its contract.
    for thm in rewrite_thms:
        if thm in declared_before and thm not in names:
            names.append(thm)
    for lemma in ruleset_lemmas:
        if lemma not in names:
            names.append(lemma)
    return names


def _allowance_direct_words(gen, defs, def_files, owner, own_word,
                            tokens, admitted_private=frozenset()):
    """Direct callees for audit classification, matching the
    allowance computation: top-level callees plus callees reached
    inside unfolded same-file private helpers (transitively,
    recursive-frontier helpers not unfolded). A callee composed
    through its effect from inside a private helper is direct,
    not leakage; the audit and the allowance must agree or an
    enforced proof would measure as debt. An admitted private
    callee drops out with its effect theorem (private-effect-policy
    task 3.1), so composing through it measures as debt exactly
    where the allowance forbids it."""
    out = []
    visited = set()

    def visit(toks):
        for callee in _ordered_callees(toks, defs):
            if callee == own_word:
                continue
            admitted_priv = (callee.startswith("_")
                             and callee in admitted_private)
            if not admitted_priv and callee not in out:
                out.append(callee)
            if callee.startswith("_") \
                    and def_files.get(callee) == owner \
                    and callee not in gen.frontier \
                    and callee not in visited:
                visited.add(callee)
                visit(defs.get(callee, []))

    visit(tokens)
    return out


_RULESET_DECL_RE = re.compile(
    rf"^[ \t]*fbm_ruleset[ \t]+({_RULESET_NAME})[ \t]*\[([^\]]*)\]",
    re.M)
_RULESET_DECL_START_RE = re.compile(r"^[ \t]*fbm_ruleset\b", re.M)


def _ruleset_decls(body, where, line_base=0):
    """`fbm_ruleset NAME [lemma, ...]` declarations in one Lean text
    (sidecar or `@lean` block), comments/strings masked so examples
    do not register. Returns `(decls, problems)` with decls as
    `(name, [lemmas], line)`; a malformed declaration is a clean
    problem naming the file and line (the Lean command rejects it
    too, but the emitter must not silently drop a ruleset an
    annotation may reference)."""
    masked = _mask_lean_noncode(body)
    decls = []
    problems = []
    for m in _RULESET_DECL_START_RE.finditer(masked):
        line = body.count("\n", 0, m.start()) + 1 + line_base
        dm = _RULESET_DECL_RE.match(masked, m.start())
        if dm is None:
            problems.append(
                f"{where}:{line}: malformed fbm_ruleset declaration "
                f"(expected `fbm_ruleset NAME [lemma, ...]`)")
            continue
        lemmas = [t for t in re.split(r"[\s,]+", dm.group(2).strip())
                  if t]
        bad = [t for t in lemmas
               if not re.fullmatch(_RULESET_NAME, t)]
        if bad:
            problems.append(
                f"{where}:{line}: fbm_ruleset {dm.group(1)}: "
                f"malformed lemma name {bad[0]!r}")
            continue
        if not lemmas:
            problems.append(
                f"{where}:{line}: fbm_ruleset {dm.group(1)} has no "
                f"lemmas")
            continue
        decls.append((dm.group(1), lemmas, line - line_base))
    return decls, problems



# ---------------------------------------------------------------------------
# Driver: same CLI and output contract as the old generator. `else ERROR`
# expands into two entries (success + error with the negated condition);
# @lean blocks paste verbatim after the header; Prog defs emit up front
# in dependency order; declarations follow in file order.
# ---------------------------------------------------------------------------

def _parse_args(argv):
    args = list(argv)
    from_stdin = False
    prove_file = None
    if "--stdin" in args[1:]:
        from_stdin = True
        args = [args[0]] + [a for a in args[1:] if a != "--stdin"]
    if "--prove-file" in args[1:]:
        i = args.index("--prove-file")
        if i + 1 >= len(args):
            print("emitter: --prove-file needs a path", file=sys.stderr)
            sys.exit(2)
        prove_file = args[i + 1]
        args = args[:i] + args[i + 2:]
    elif any(a.startswith("--prove-file=") for a in args[1:]):
        arg = next(a for a in args[1:] if a.startswith("--prove-file="))
        prove_file = arg.split("=", 1)[1]
        args = [a for a in args if a != arg]
    if len(args) == 2 and args[1] in ("-h", "--help"):
        print("usage: emitter.py [--prove-file PATH] in.ff [out.lean|-]")
        print("       emitter.py [--prove-file PATH] --stdin [out.lean|-] < flattened.ff")
        print("  --prove-file  prove only that source file's words; emit every "
              "other annotated word's effect as an axiom")
        sys.exit(0)
    if from_stdin:
        if len(args) > 2:
            print("usage: emitter.py [--prove-file PATH] --stdin [out.lean|-] "
                  "< flattened.ff", file=sys.stderr)
            sys.exit(2)
        src_path = Path("<stdin>")
        out_arg = args[1] if len(args) == 2 else None
    else:
        if len(args) < 2 or len(args) > 3:
            print("usage: emitter.py [--prove-file PATH] in.ff [out.lean|-]",
                  file=sys.stderr)
            sys.exit(2)
        src_path = Path(args[1])
        out_arg = args[2] if len(args) == 3 else None
    out_path = None if out_arg in (None, "-") else Path(out_arg)
    return src_path, out_path, from_stdin, prove_file



# ---------------------------------------------------------------------------
# Sealing audit + static enforcement (sealed-definitions tasks
# 1.1/3.4). With FBM_SEALING_AUDIT=1 the emitter appends one
# `fbm_audit_thm` command per proven theorem (proof-term
# classification in Fbm/Prover.lean) plus static-scan findings as
# comments, and check.py collects both and reports the measured
# contract debt. The same static scan is enforcement for a file
# selected enforced in sealing.toml (or forced with
# FBM_SEALING_ENFORCE=1): a direct unfolding form naming a sealed
# definition in the file's own `@by-proof` bodies, snapshot
# `@by-proof` clauses, or proof macros is a clean problem naming
# the definition. Own-body unfolding is exempt (design D1): the
# defining proof may inspect its own `Prog`, and an inline
# `@by-proof` body has every `*Prog` token rewritten to the
# word's own `Prog` at emission, so the scan applies that same
# rewriting before judging. Model definitions are not exempt in
# proof bodies: their helper lemmas are the interface (the exp
# macros unfolding `nexpM`/`nexpK` are the measured case).
# ---------------------------------------------------------------------------

_AUDIT_UNFOLD_RE = re.compile(
    r"\b(unfold|delta)[ \t]+"
    r"([A-Za-z_][\w'.]*(?:[ \t]+[A-Za-z_][\w'.]*)*)")
_AUDIT_SIMP_RE = re.compile(r"\bsimp(?:\s+only)?\s*\[([^\]]*)\]")
_AUDIT_SHOW_RE = re.compile(
    r"\b(show|change)\b[^\n;]*?\b([A-Za-z_]\w*Prog)\b")
_AUDIT_IDENT_RE = re.compile(r"[A-Za-z_][\w'.]*")
_AUDIT_DEF_RE = re.compile(
    r"^(?:noncomputable\s+|private\s+|protected\s+)*def\s+"
    r"([A-Za-z_][\w'.]*)", re.M)


def _audit_static_scan(owner, body, sealed_names):
    """Direct unfolding forms naming a sealed definition in one
    proof body. Returns [(owner, form, name)]. Comments and raw
    strings are masked first, so examples in comments do not
    count. This is a lint over the realistic forms, not a proof
    of absence (design D3)."""
    masked = _mask_lean_noncode(body)
    out = []
    for m in _AUDIT_UNFOLD_RE.finditer(masked):
        # `unfold A B` names several definitions at once.
        for name in m.group(2).split():
            if name in sealed_names:
                out.append((owner, m.group(1), name))
    for m in _AUDIT_SIMP_RE.finditer(masked):
        for name in _AUDIT_IDENT_RE.findall(m.group(1)):
            if name in sealed_names:
                out.append((owner, "simp", name))
    for m in _AUDIT_SHOW_RE.finditer(masked):
        if m.group(2) in sealed_names:
            out.append((owner, m.group(1), m.group(2)))
    return out


def _sealed_static_names(defs, lean_blocks, sidecar_entries):
    """Names the static scan treats as sealed: public words'
    `Prog` definitions plus model definitions from sidecars /
    `@lean` blocks."""
    sealed = {lean_name(w) + "Prog" for w in defs
              if not w.startswith("_")}
    for _line, body, _off in lean_blocks:
        if not body.startswith("-- ERROR:"):
            sealed.update(_AUDIT_DEF_RE.findall(body))
    for entry in sidecar_entries:
        if entry["safe"]:
            sealed.update(_AUDIT_DEF_RE.findall(entry["text"]))
    return sealed


def _macro_bodies(lean_blocks, sidecar_entries, segments, prove_path):
    """Lean texts that may define proof macros, restricted to
    the target file's own in prove-file mode: a macro is its
    owning file's debt (and its owning file's enforcement
    problem), not every importer's."""
    bodies = []
    for _line, body, off in lean_blocks:
        if not body.startswith("-- ERROR:"):
            bodies.append((_segment_at(segments, off), body))
    for entry in sidecar_entries:
        if entry["safe"]:
            bodies.append((entry["owner"], entry["text"]))
    if prove_path is not None:
        bodies = [body for owner, body in bodies
                  if owner is not None
                  and Path(owner).resolve() == prove_path]
    else:
        bodies = [body for _owner, body in bodies]
    return bodies


_TOP_LEVEL_DECL_RE = re.compile(
    r"^[ \t]*(?:@\[[^\]]*\][ \t]*\n[ \t]*)?"
    r"(?:private[ \t]+|protected[ \t]+|noncomputable[ \t]+|"
    r"partial[ \t]+|unsafe[ \t]+)*"
    r"(?:theorem|lemma|def|instance|structure|inductive|class|"
    r"abbrev|opaque|axiom|example|macro|fbm_ruleset|namespace|"
    r"section|end|open|variable|attribute|syntax|elab|"
    r"declare_syntax_cat|infixl?|infixr?|prefix|postfix|"
    r"notation)\b",
    re.M)


def _proof_macro_body_end(body, off):
    """End offset (exclusive) of the proof-macro definition at
    `off`: the close paren matching its `fbm_unscoped (`, so a
    standalone declaration after the macro is not scanned as part
    of the macro body. Comments/raw strings are masked first and
    ordinary string/char literals are skipped, so parens inside
    them do not unbalance the scan. Falls back to the next
    top-level declaration (or end of block) when no matching
    paren is found."""
    masked = _mask_lean_noncode(body)
    m = re.search(r"\bfbm_unscoped\s*\(", masked[off:])
    if m is not None:
        i = off + m.end() - 1
        depth = 0
        while i < len(masked):
            ch = masked[i]
            if ch == '"':
                i += 1
                while i < len(masked):
                    if masked[i] == "\\":
                        i += 2
                    elif masked[i] == '"':
                        i += 1
                        break
                    else:
                        i += 1
                continue
            if ch == "'" and (i == 0 or not (
                    masked[i - 1].isalnum()
                    or masked[i - 1] in "_'")):
                cm = _CHAR_LITERAL_RE.match(masked, i)
                if cm is not None:
                    i = cm.end()
                    continue
            if ch == "(":
                depth += 1
            elif ch == ")":
                depth -= 1
                if depth == 0:
                    return i + 1
            i += 1
    decl = _TOP_LEVEL_DECL_RE.search(masked, off + 1)
    return decl.start() if decl is not None else len(body)


def _static_findings(ctxs, snap_by_word, macro_bodies, sealed):
    """Static unfolding findings as (owner, form, name, where):
    inline `@by-proof` bodies and snapshot `@by-proof` clauses of
    the given theorems, plus proof-macro bodies. Own-`Prog`
    unfolding is exempt; inline bodies are scanned after the
    emitter's `*Prog` -> own-`Prog` rewriting, exactly as
    emitted."""
    findings = []

    def scan_inline(owner_word, own_prog, body, where):
        rewritten = re.sub(r"[A-Za-z_][A-Za-z0-9_']*Prog",
                           own_prog, body)
        for owner, form, name in _audit_static_scan(
                owner_word, rewritten, sealed):
            if name != own_prog:
                findings.append((owner, form, name, where))

    scanned_snapshots = set()
    for ctx in ctxs:
        if ctx.by_proof and not ctx.by_proof_macro \
                and not ctx.by_proof_generated:
            scan_inline(ctx.name, f"{ctx.ln}Prog", ctx.by_proof,
                        "@by-proof body")
        for snap in (snap_by_word or {}).get(ctx.name, []):
            # One snapshot annotation is shared by every effect
            # case of its word: scan it once, or a word with two
            # cases is charged the same static finding twice.
            # Identity, not text: distinct annotations with the
            # same clause are distinct findings.
            if id(snap) in scanned_snapshots:
                continue
            scanned_snapshots.add(id(snap))
            if snap.clause_kind == "by-proof" and snap.clause \
                    and not snap.clause_macro:
                scan_inline(ctx.name, f"{ctx.ln}Prog", snap.clause,
                            "snapshot @by-proof clause")
    for body in macro_bodies:
        for macro_name, off in _proof_macro_defs(body):
            end = _proof_macro_body_end(body, off)
            for owner, form, name in _audit_static_scan(
                    macro_name, body[off:end], sealed):
                # Own-body unfolding is exempt (design D1): a
                # macro named <word>_proof unfolding <word>Prog.
                if macro_name.endswith("_proof") and name == \
                        lean_name(macro_name[:-6]) + "Prog":
                    continue
                findings.append((owner, form, name,
                                 "proof macro body"))
    return findings


def _audit_lines(ctxs, defs, lean_blocks, sidecar_entries,
                 segments, prove_path, snap_by_word,
                 admitted_private=frozenset()):
    """Audit commands + static findings for the proven theorems."""
    sealed = _sealed_static_names(defs, lean_blocks, sidecar_entries)
    lines = []
    for ctx in ctxs:
        # Direct callees from the same allowance computation the
        # prover consumes, including callees reached inside
        # unfolded same-file private helpers.
        direct_words = ctx.allowance_direct_words
        if direct_words is None:
            direct_words = _direct_callees_of_tokens(
                defs.get(ctx.name, []), defs)
        direct_words = [
            c for c in direct_words
            if not (c.startswith("_") and c in admitted_private)]
        direct = sorted(
            lean_name(c) + "_effect" for c in direct_words)
        args = " ".join(f'"{d}"' for d in direct)
        seg_thms = getattr(ctx, "snapshot_segment_thms", [])
        seg_args = " segments [" + ", ".join(seg_thms) + "]"
        lines.append(
            f'fbm_audit_thm {ctx.ln}_effect{ctx.suffix} '
            f'"{ctx.name}" "{ctx.ln}Prog"'
            + (f" {args}" if args else "") + seg_args)
    for owner, form, name, _where in _static_findings(
            ctxs, snap_by_word,
            _macro_bodies(lean_blocks, sidecar_entries, segments,
                          prove_path),
            sealed):
        lines.append(f"-- FBM_AUDIT_STATIC\t{owner}\t{form}\t{name}")
    return lines

def generate(text, src_path=Path("<stdin>"), prove_file=None):
    """Generate Lean from flat ff text.

    Without `prove_file` every annotated word is proven, as before. With
    it, that source file is the unit of verification: only its words get
    `fbm_effect` proof theorems, and every other annotated word's effect
    is emitted as an axiom with the same name and statement -- trusted
    because that word is proven in its own file's run.

    Returns (lean_text, problems,
    (proven, assumed, primitives, rewrites)).

    Preludes: unless the target is a prelude file itself (then
    its effects prove) or the input already contains that
    segment, each prelude file (ff/lib/primitives.ff,
    ff/lib/rewrites.ff) is prepended as a marked segment and
    its effects are assumed axioms -- the trusted base, counted
    separately per file, never proven/assumed library words.
    """
    _target = (Path(prove_file).resolve() if prove_file
               else Path(src_path).resolve()
               if str(src_path) != "<stdin>" else None)
    _prim_problems = []
    _prim_prefix = ""
    _segments_present = {
        Path(pth).resolve()
        for pth, _s, _e in _file_segments(text)} \
        if "@ff-file-begin" in text else set()
    for _prelude in PRELUDE_PATHS:
        if _target == _prelude or _prelude in _segments_present:
            continue
        try:
            _prelude_text = _prelude.read_text()
        except OSError as ex:
            _prim_problems.append(
                f"prelude {_prelude}: cannot read: {ex}")
        else:
            _prim_prefix += (
                f"/* @ff-file-begin {_prelude} */\n"
                + _prelude_text
                + f"\n/* @ff-file-end {_prelude} */\n")
    text = _prim_prefix + text
    (effects_list, lean_blocks, removed_proof_blocks,
     rejected_lean_macros, snapshots, snapshot_problems,
     text2) = extract_effects(text)
    if _prim_prefix:
        # Report target-file line numbers, not prelude-shifted ones.
        _off_lines = _prim_prefix.count("\n")
        _off_chars = len(_prim_prefix)
        effects_list = [
            (ln - _off_lines if off >= _off_chars else ln, e, off)
            for ln, e, off in effects_list]
        lean_blocks = [
            (ln - _off_lines, b.replace(
                f"@lean block (line {ln})",
                f"@lean block (line {ln - _off_lines})", 1), off)
            if off >= _off_chars else (ln, b, off)
            for ln, b, off in lean_blocks]
        removed_proof_blocks = [
            (ln - _off_lines if off >= _off_chars else ln, n, off)
            for ln, n, off in removed_proof_blocks]
        rejected_lean_macros = [
            (ln - _off_lines if off >= _off_chars else ln, n, off)
            for ln, n, off in rejected_lean_macros]
        for _snap in snapshots:
            if _snap.offset >= _off_chars:
                _snap.line -= _off_lines
        snapshot_problems = [
            (off, ln - _off_lines if off >= _off_chars else ln, msg)
            for off, ln, msg in snapshot_problems]
    defs = parse_definitions(text2)
    gen = Gen(defs)
    segments = _file_segments(text)
    load_regions = _load_regions(text)
    def_files = _def_files(text, segments)
    prove_path = Path(prove_file).resolve() if prove_file else None
    if prove_path is not None:
        target_file = prove_path
    elif str(src_path) != "<stdin>":
        target_file = Path(src_path).resolve()
    else:
        target_file = None

    problems = []
    problems.extend(_prim_problems)
    sidecar_entries = _discover_sidecars(
        segments, load_regions, target_file, problems)
    sidecar_modules = []
    screen_memo = {}
    for entry in sidecar_entries:
        entry["safe"] = _screen_sidecar_tree(
            entry["path"], entry["text"], problems, screen_memo, set())
        if not entry["safe"]:
            continue
        sidecar_modules.append(entry["module"])
    if sidecar_modules:
        header_lines = LEAN_HEADER.split("\n")
        header_lines[3:3] = [f"import {m}" for m in sidecar_modules]
        header = "\n".join(header_lines)
    else:
        header = LEAN_HEADER
    out_lines = [header]
    # Proof macros: (owner, NAME) -> definition line, scanned from
    # @lean blocks. Owner is the file segment containing the @lean
    # block (None for markerless input, which acts as one
    # pseudo-file). Same-file duplicate definitions are an error
    # naming the macro and both lines; the name is poisoned so no
    # theorem uses an ambiguous macro. A surviving @proof block is
    # an error pointing at the macro form, and its name is likewise
    # poisoned so a reference to it emits no theorem. A proof macro
    # defined in an @lean block rejected for a forbidden token is
    # poisoned too: the block is discarded, so without this a
    # reference would fall through to literal tactic text and emit
    # a theorem wrapping an undefined tactic.
    proof_macro_lines = {}
    proof_macro_poisoned = set()
    for lean_line, lean_body, lean_off in lean_blocks:
        if lean_body.startswith("-- ERROR:"):
            continue
        owner = _segment_at(segments, lean_off)
        for macro_name, macro_off in _proof_macro_defs(lean_body):
            macro_line = lean_line + lean_body.count("\n", 0, macro_off) + 1
            key = (owner, macro_name)
            loc = ("lean", macro_line)
            if key in proof_macro_lines:
                first_loc = proof_macro_lines[key]
                problems.append(_duplicate_macro_message(
                    macro_name, first_loc, loc))
                proof_macro_poisoned.add(key)
                continue
            proof_macro_lines[key] = loc
    for entry in sidecar_entries:
        owner = entry["owner"]
        if not entry["safe"]:
            for macro_name, _macro_off in _proof_macro_defs(entry["text"]):
                proof_macro_poisoned.add((owner, macro_name))
            continue
        for macro_name, macro_off in _proof_macro_defs(entry["text"]):
            macro_line = entry["text"].count("\n", 0, macro_off) + 1
            key = (owner, macro_name)
            loc = ("sidecar", entry["display"], macro_line)
            if key in proof_macro_lines:
                first_loc = proof_macro_lines[key]
                problems.append(_duplicate_macro_message(
                    macro_name, first_loc, loc))
                proof_macro_poisoned.add(key)
                continue
            proof_macro_lines[key] = loc
    for blk_line, blk_name, blk_off in removed_proof_blocks:
        if blk_name:
            problems.append(
                f"@proof {blk_name} block (line {blk_line}): @proof "
                f"blocks are removed; define a proof macro in an @lean "
                f"block instead: macro \"{blk_name}\" : tactic => "
                f"`(tactic| fbm_unscoped ( ...body... ))")
            proof_macro_poisoned.add((_segment_at(segments, blk_off),
                                      blk_name))
        else:
            problems.append(
                f"@proof block (line {blk_line}): @proof blocks are "
                f"removed; define a proof macro in an @lean block "
                f"instead: macro \"NAME\" : tactic => "
                f"`(tactic| fbm_unscoped ( ...body... ))")
    for _blk_line, blk_name, blk_off in rejected_lean_macros:
        proof_macro_poisoned.add((_segment_at(segments, blk_off),
                                  blk_name))
    # Named rulesets (design D4): declarations beside their lemmas
    # in sidecars (including sidecars imported transitively by a
    # sidecar) and `@lean` blocks. A name resolves in exactly one
    # owning file: a second declaration is a clean problem naming
    # both, and the first wins so references stay deterministic.
    # The Lean `fbm_ruleset` command validates the lemma names
    # themselves; this registry is what `@ruleset NAME` clauses
    # resolve against, in ambient mode too.
    ruleset_registry = {}

    def register_rulesets(body, owner, where, line_base=0):
        decls, decl_problems = _ruleset_decls(body, where, line_base)
        problems.extend(decl_problems)
        for rs_name, lemmas, decl_line in decls:
            line = decl_line + line_base
            if rs_name in ruleset_registry:
                first = ruleset_registry[rs_name]
                problems.append(
                    f"fbm_ruleset {rs_name} declared twice "
                    f"({first['where']}:{first['line']} and "
                    f"{where}:{line}); a ruleset name resolves in "
                    f"exactly one owning file")
                continue
            ruleset_registry[rs_name] = {
                "lemmas": lemmas, "owner": owner,
                "where": where, "line": line}

    sidecar_seen_paths = set()
    sidecar_queue = []
    for entry in sidecar_entries:
        if entry["safe"]:
            sidecar_seen_paths.add(entry["path"].resolve())
            sidecar_queue.append(
                (entry["text"], entry["owner"], entry["display"]))
    # Transitive ff.lib sidecar imports: screened with the entry
    # that imports them, and their rulesets are in scope in the
    # generated file, so they register too.
    queue_idx = 0
    while queue_idx < len(sidecar_queue):
        body, _owner, _where = sidecar_queue[queue_idx]
        queue_idx += 1
        for module in _lean_import_modules(body):
            dep = _module_to_sidecar_path(module)
            if dep is None or dep.resolve() in sidecar_seen_paths:
                continue
            sidecar_seen_paths.add(dep.resolve())
            try:
                dep_text = dep.read_text()
            except OSError:
                continue
            dep_owner = None
            for suffix in (".ffp", ".ff"):
                cand = dep.with_suffix(suffix)
                if cand.is_file():
                    dep_owner = str(cand.resolve())
                    break
            sidecar_queue.append(
                (dep_text, dep_owner, _short_path(dep, REPO_ROOT)))
    for body, owner, where in sidecar_queue:
        register_rulesets(body, owner, where)
    for lean_line, lean_body, lean_off in lean_blocks:
        if lean_body.startswith("-- ERROR:"):
            continue
        register_rulesets(
            lean_body, _segment_at(segments, lean_off),
            str(src_path), line_base=lean_line)

    # Helper lemmas declared in @lean blocks / sidecars (C1
    # allowance inference): a lemma named in an effect's
    # requires/ensures text joins that theorem's allowance, so a
    # sealed proof is not refused for citing the lemma its own
    # contract names. Spec-family/Mathlib names are trusted
    # vocabulary and need no entry.
    _lemma_names = set()
    _lemma_re = re.compile(
        r"^(?:private\s+|protected\s+)*(?:theorem|lemma)\s+"
        r"([A-Za-z_][A-Za-z0-9_'.]*)", re.M)
    for _ln, _body, _off in lean_blocks:
        if not _body.startswith("-- ERROR:"):
            _lemma_names.update(
                _lemma_re.findall(_mask_lean_noncode(_body)))
    for _entry in sidecar_entries:
        if _entry.get("safe"):
            _lemma_names.update(
                _lemma_re.findall(
                    _mask_lean_noncode(_entry["text"])))

    def contract_lemmas(ctx):
        texts = [ctx.cond or "", ctx.where_text or ""]
        refs = set()
        for t in texts:
            refs.update(_clause_idents(t))
        return sorted(refs & _lemma_names)

    def ruleset_lemmas(names):
        """Lemma names for declared rulesets, in clause order.
        Unknown names were already reported where the clause was
        parsed; they contribute nothing here."""
        out = []
        for rs_name in names:
            entry = ruleset_registry.get(rs_name)
            if entry is not None:
                out.extend(entry["lemmas"])
        return out

    proof_macro_used = set()
    marked_files = {Path(p).resolve() for p, _s, _e in segments}
    if prove_path is not None:
        if not segments:
            problems.append(
                f"--prove-file {prove_file}: no file boundary marks in the "
                "flattened input (flatten it with the TypeScript "
                "preprocessor: ff-preprocess.sh --pp node)")
        elif prove_path not in marked_files:
            problems.append(
                f"--prove-file {prove_file}: that file has no boundary "
                "marks in the flattened input (is it the file that was "
                "flattened?)")
    # Which file owns each annotation. A word is local to the explicit
    # file when its `@effect` sits inside that file's region; everything
    # else is imported (and must then be defined somewhere here).
    # Ownership is per annotation, not per word: one file may annotate
    # a word defined in another (e.g. the root re-annotating an imported
    # word), and each annotation is classified by its own position.
    effect_owner = {}
    for lean_line, lean_body, _lean_off in lean_blocks:
        if lean_body.startswith("-- ERROR:"):
            problems.append(
                f"@lean block (line {lean_line}): {lean_body[len('-- ERROR: '):]}")
            out_lines.append(
                f"-- @lean from {src_path}:{lean_line} REJECTED: {lean_body}")
            out_lines.append("")
            continue
        out_lines.append(f"-- @lean from {src_path}:{lean_line}, pasted verbatim")
        out_lines.append(lean_body)
        out_lines.append("")

    effects = {}
    effect_text = {}
    effect_line = {}
    effect_full = {}
    effect_rulesets = {}
    effect_caps = {}
    for src_line, e, eff_off in effects_list:
        m = re.match(r"^([^\s:]+):\s+(.*)$", e, re.DOTALL)
        if m:
            word, body = m.group(1), m.group(2)
        else:
            body = e
            left = body.split("==", 1)[0].split()
            if not left:
                raise ValueError(f"@effect has no inputs and no word: {e!r}")
            word = left[-1]
        caps = ()
        try:
            if _UNFOLDING_RE.search(body):
                raise ValueError(
                    "@effect has no @unfolding clause "
                    "(sealed-definitions design D8); contract debt "
                    "is measured by the audit, and @ruleset NAME "
                    "widens simplification only")
            core_body, by_proof, by_ind, by_assume, by_shape = _split_proof_clauses(body)
            for payload in (by_proof, by_ind, by_assume, by_shape):
                if payload is not None \
                        and _RULESET_CLAUSE_RE.search(payload):
                    raise ValueError(
                        "@ruleset clauses sit before the proof "
                        "clause: picture, requires/ensures, "
                        "@ruleset, proof clause")
            # Provenance text keeps the @ruleset clauses; the
            # parsed core drops them.
            core_with_rulesets = core_body
            core_body, effect_ruleset_names = _parse_ruleset_tail(
                core_body, f"@effect {word}")
            caps, core_body = _parse_capability_flags(core_body, word)
            if caps and not m:
                raise ValueError(
                    "capability flags (+CONS) need the `word:` "
                    "prefix form: `@effect word: inputs == "
                    "outputs +CONS ...`")
            for rs_name in effect_ruleset_names:
                if rs_name not in ruleset_registry:
                    raise ValueError(
                        f"@ruleset {rs_name}: unknown ruleset "
                        f"(declare it beside its lemmas with "
                        f"`fbm_ruleset {rs_name} [lemma, ...]` in "
                        f"the owning file's sidecar or an @lean "
                        f"block)")
        except ValueError as ex:
            problems.append(f"{word} (line {src_line}): {ex}")
            out_lines.append(
                f"-- {lean_name(word)}: no theorem emitted (src {src_path}:{src_line}): {ex}")
            out_lines.append("")
            continue
        if by_proof is not None:
            ref = by_proof.strip()
            if _PROOF_NAME_RE.fullmatch(ref):
                ref_owner = _segment_at(segments, eff_off)
                ref_key = (ref_owner, ref)
                if ref_key in proof_macro_poisoned:
                    msg = (f"@by-proof {ref} refers to an ambiguously "
                           f"defined proof macro, a removed @proof block, "
                           f"or a proof macro in a rejected @lean block")
                    problems.append(f"{word} (line {src_line}): {msg}")
                    out_lines.append(
                        f"-- {lean_name(word)}: no theorem emitted (src {src_path}:{src_line}): {msg}")
                    out_lines.append("")
                    continue
                if ref_key in proof_macro_lines:
                    # Bare proof-macro invocation: by_proof stays the
                    # macro name and is emitted as-is.
                    proof_macro_used.add(ref_key)
        if by_proof is not None:
            try:
                _check_lean_safe(by_proof, "@by-proof clause")
            except ValueError as ex:
                problems.append(f"{word} (line {src_line}): {ex}")
                out_lines.append(
                    f"-- {lean_name(word)}: no theorem emitted (src {src_path}:{src_line}): {ex}")
                out_lines.append("")
                continue
        try:
            parsed = parse_effect(core_body, word=word)
        except ValueError as ex:
            problems.append(f"{word}: {ex}")
            out_lines.append(
                f"-- {lean_name(word)}: no theorem emitted (src {src_path}:{src_line}): {ex}")
            out_lines.append("")
            continue
        in_elems, out_elems, cond, where_text, else_error = parsed
        if else_error and (by_proof is not None or by_ind is not None
                           or by_assume is not None or by_shape is not None):
            msg = "@by-proof / @by-induction / @by-axiom / @by-shape cannot be combined with `else ERROR`"
            problems.append(f"{word} (line {src_line}): {msg}")
            out_lines.append(
                f"-- {lean_name(word)}: no theorem emitted (src {src_path}:{src_line}): {msg}")
            out_lines.append("")
            continue
        effects.setdefault(word, []).append(
            (in_elems, out_elems, cond, where_text, else_error,
             by_proof, by_ind, by_assume, by_shape))
        effect_owner.setdefault(word, []).append(
            _segment_at(segments, eff_off))
        effect_text.setdefault(word, []).append(core_with_rulesets)
        effect_line.setdefault(word, []).append(src_line)
        effect_full.setdefault(word, []).append(re.sub(r"\s*\n\s*", " ", e))
        effect_rulesets.setdefault(word, []).append(
            effect_ruleset_names)
        effect_caps.setdefault(word, []).append(caps)

    snap_parse_bad_words = set()
    # Snapshots: attribute to definition bodies, validate bound
    # names against every effect case, and mark proof-macro
    # references from snapshot clauses as used. A word with a
    # problem snapshot loses its theorem so no assertion is
    # silently ignored; a valid snapshotted word emits segment
    # obligations composed to its effect statement.
    for snap in snapshots:
        snap.owner = _segment_at(segments, snap.offset)
    for snap_off, snap_line, snap_msg in snapshot_problems:
        snap_file = _segment_at(segments, snap_off) or src_path
        problems.append(
            f"@snapshot ({_loc_str(snap_file, snap_line)}): "
            f"{snap_msg}")
        # A malformed snapshot still suppresses its word's theorem:
        # the assertion must not be silently ignored.
        for span_word, span_start, span_end in _definition_spans(
                _mask_comments(text)):
            if span_start <= snap_off < span_end:
                snap_parse_bad_words.add(span_word)
                break
    snap_by_word, snap_attr_problems, snap_bad_words = \
        _attribute_snapshots(text, snapshots, defs, src_path)
    problems.extend(snap_attr_problems)
    for bad_word in snap_bad_words | snap_parse_bad_words:
        if bad_word in effects and bad_word not in snap_by_word:
            out_lines.append(
                f"-- {lean_name(bad_word)}: no theorem emitted "
                f"(unsupported @snapshot placement)")
            out_lines.append("")
            del effects[bad_word]
    for snap_word, snaps in snap_by_word.items():
        for snap in snaps:
            snap.owner = _segment_at(segments, snap.offset)
            if snap.clause_kind == "by-proof" and snap.clause is not None:
                ref = snap.clause.strip()
                if _PROOF_NAME_RE.fullmatch(ref):
                    ref_key = (snap.owner, ref)
                    if ref_key in proof_macro_poisoned:
                        problems.append(
                            f"{snap_word}: {snap.describe()} "
                            f"({_snap_loc(snap, src_path)}): "
                            f"@by-proof {ref} "
                            f"refers to an ambiguously defined proof "
                            f"macro, a removed @proof block, or a "
                            f"proof macro in a rejected @lean block")
                    elif ref_key in proof_macro_lines:
                        proof_macro_used.add(ref_key)
                        snap.clause_macro = True
        if snap_word not in effects:
            problems.append(
                f"{snap_word}: @snapshot "
                f"({_snap_loc(snaps[0], src_path)}) in "
                f"the body of {snap_word}, which has no @effect to "
                f"compose into")
            continue
        cases = [(entry[0], entry[1], entry[2], entry[3])
                 for entry in effects[snap_word]]
        bound_problems = _validate_snapshot_bounds(
            snap_word, snaps, cases, src_path)
        for snap in snaps:
            for rs_name in snap.rulesets:
                if rs_name not in ruleset_registry:
                    bound_problems.append(
                        f"{snap_word}: {snap.describe()} "
                        f"({_snap_loc(snap, src_path)}): @ruleset "
                        f"{rs_name}: unknown ruleset (declare it "
                        f"beside its lemmas with `fbm_ruleset "
                        f"{rs_name} [lemma, ...]` in the owning "
                        f"file's sidecar or an @lean block)")
        problems.extend(bound_problems)
        if bound_problems or snap_word in snap_bad_words \
                or snap_word in snap_parse_bad_words:
            out_lines.append(
                f"-- {lean_name(snap_word)}: no theorem emitted "
                f"(invalid @snapshot assertion)")
            out_lines.append("")
            del effects[snap_word]

    for (macro_owner, macro_name), macro_loc in proof_macro_lines.items():
        if (macro_owner, macro_name) in proof_macro_poisoned:
            continue
        if (macro_owner, macro_name) not in proof_macro_used:
            problems.append(
                f"proof macro {macro_name!r} ({_macro_location(macro_loc)}): "
                f"defined but never used")

    for name in list(effects):
        has_admitted = any(t[7] is not None or t[8] is not None for t in effects[name])
        has_proven = any(t[7] is None and t[8] is None for t in effects[name])
        if has_admitted and has_proven and len(effects[name]) > 1:
            msg = f"{name}: cannot mix @by-axiom / @by-shape and proven clauses on one word"
            problems.append(msg)
            out_lines.append(f"-- {lean_name(name)}: no theorem emitted: {msg}")
            out_lines.append("")
            del effects[name]

    if prove_path is not None:
        # Every word must be classified: an annotated word with no
        # definition cannot be local or imported, so say so loudly.
        for name in list(effects):
            # Primitives (Tok vocabulary) have no ff definition: the Lean
            # side knows their programs and Spec lemmas natively.
            if name in def_files or name in PRIMS:
                continue
            problems.append(
                f"{name}: @effect has no definition in the flattened program")
            out_lines.append(
                f"-- {lean_name(name)}: no theorem emitted: annotation without a definition")
            out_lines.append("")
            del effects[name]
        # The other half: every word the explicit file defines must
        # appear in the flattened program. Matching marks alone are not
        # sufficient -- a stale or wrong flattening would otherwise
        # prove a silent subset.
        try:
            src_text = Path(prove_file).read_text()
        except OSError as ex:
            problems.append(
                f"--prove-file {prove_file}: cannot read explicit file: {ex}")
            src_text = None
        if src_text is not None:
            for w in parse_definitions(_strip_comments(src_text)):
                if w not in defs:
                    problems.append(
                        f"{w}: defined in {prove_file} but missing from "
                        f"the flattened program")

    # Cascade rule (effect-capability-flags, primitives-prelude):
    # a caller of a +CONS/+IO word -- primitives included, their
    # flags read from the loaded primitives prelude, not hardcoded
    # seed lists -- transitively through uneffected intermediates,
    # declares the flag on each effect. Token-graph check:
    # quotation-literal mentions count (conservative).
    def _body_token_closure(word):
        seen_words = set()
        toks = set()
        stack = [word]
        while stack:
            w = stack.pop()
            if w in seen_words:
                continue
            seen_words.add(w)
            for t in defs.get(w, []):
                if not isinstance(t, str):
                    continue
                if t.startswith("["):
                    try:
                        inner = _literal_inner_tokens(t)
                    except ValueError:
                        continue
                    pending = list(inner)
                    while pending:
                        it = pending.pop()
                        if not isinstance(it, str):
                            continue
                        if it.startswith("["):
                            try:
                                pending.extend(_literal_inner_tokens(it))
                            except ValueError:
                                continue
                            continue
                        toks.add(it)
                        if it in defs:
                            stack.append(it)
                else:
                    toks.add(t)
                    if t in defs:
                        stack.append(t)
        return toks

    for _flag in ("CONS", "IO"):
        _flagged = {w for w, cs in effect_caps.items()
                    if any(_flag in c for c in cs)}
        for name in list(effects):
            if name in PRIMS:
                continue
            toks = _body_token_closure(name)
            culprits = sorted((toks & _flagged) - {name})
            if not culprits:
                continue
            bad = [i for i, c in enumerate(effect_caps.get(name, []))
                   if _flag not in c]
            if bad:
                msg = (f"{name}: cascade violation: body uses "
                       f"{', '.join(culprits)} (+{_flag}) but the "
                       f"@effect does not declare +{_flag}; add "
                       f"+{_flag} on the RHS of the @effect picture "
                       f"(`{name}: inputs == outputs +{_flag}`)")
                problems.append(msg)
                out_lines.append(
                    f"-- {lean_name(name)}: no theorem emitted: {msg}")
                out_lines.append("")
                del effects[name]

    entries = []
    for name in effects:
        expanded = []
        for idx, (in_elems, out_elems, cond, where_text, else_error,
                  by_proof, by_ind, by_assume, by_shape) in enumerate(effects[name]):
            body = effect_text[name][idx]
            src_line = effect_line[name][idx]
            full = effect_full[name][idx]
            owner = effect_owner[name][idx]
            rs_names = effect_rulesets[name][idx]
            caps = effect_caps[name][idx]
            if else_error:
                expanded.append((owner, in_elems, out_elems, cond, where_text,
                                 body, src_line, full, by_proof, by_ind, by_assume, by_shape,
                                 rs_names, caps))
                try:
                    neg = negate_cond(cond)
                except ExprError:
                    neg = f"¬ ({cond})"
                expanded.append((owner, in_elems, ["ERROR"], neg, None,
                                 body + " [else ERROR]", src_line,
                                 full + " [else ERROR]", None, None, None, None,
                                 rs_names, caps))
            else:
                expanded.append((owner, in_elems, out_elems, cond, where_text,
                                 body, src_line, full, by_proof, by_ind, by_assume, by_shape,
                                 rs_names, caps))
        for idx, (owner, in_elems, out_elems, cond, where_text, body, src_line,
                  full, by_proof, by_ind, by_assume, by_shape,
                  rs_names, caps) in enumerate(expanded):
            entries.append((name, idx, len(expanded), owner, in_elems, out_elems,
                            cond, where_text, body, src_line, full,
                            by_proof, by_ind, by_assume, by_shape, rs_names,
                            caps))

    prog_emitted = set()
    ctxs = []
    # private-effect-policy task 3.1: words whose emitted theorem is
    # an admission -- an effect clause @by-axiom/@by-shape, or
    # an admitted (@by-axiom/@by-shape) snapshot segment tainting it.
    # Their theorems are never offered to callers when private.
    admitted_words = {}
    for (_name, _idx, _n_eff, _owner, _in, _out, _cond, _where,
         _body, _src_line, _full, _by_proof, _by_ind, by_assume, by_shape,
         _rs, _caps) in entries:
        if (by_assume is not None or by_shape is not None):
            admitted_words[_name] = True
    for (name, idx, n_effects, owner, in_elems, out_elems, cond, where_text,
         effect_body, src_line, _full, by_proof, by_ind, by_assume, by_shape,
         rs_names, caps) in entries:
        if prove_path is not None and owner is None:
            # Not local, and not importable either: the annotation sits
            # outside every file boundary mark, so no marked region owns
            # it. Say so loudly instead of axiomatizing it as imported.
            msg = (f"{name}: @effect is outside any file boundary mark "
                   f"(unclassified word: neither local nor imported)")
            problems.append(msg)
            out_lines.append(
                f"-- {lean_name(name)}: no theorem emitted: {msg}")
            out_lines.append("")
            continue
        owner_path = Path(owner).resolve() if owner else None
        is_primitive = owner_path == PRIMITIVES_PATH
        is_rewrite = owner_path == REWRITES_PATH
        is_prelude = owner_path in PRELUDE_PATHS
        if prove_path is not None:
            local = owner_path == prove_path
        else:
            # Markerless/direct input: target words prove, the
            # prelude segments are assumed (trusted base).
            local = not is_prelude
        assumed_here = False
        if not local:
            if by_shape is not None:
                # Already a shape-only axiom; same statement as its own run.
                assumed_here = True
            else:
                # Imported word: same declaration name, binders and
                # statement, no proof. The prover's same-file callee
                # lookup finds the axiom exactly as it finds a theorem.
                # `by_ind` is kept: it selects the `exact` statement
                # family for stack-exact programs (only the proof clause
                # is replaced -- `by_assume` wins the clause branch -- so
                # the axiom keeps the locally proved statement shape).
                # Quotation primitives (eval/cons/?) axiomatize through
                # the same path; `_emit_quot` appends the `@by-axiom`
                # clause for them.
                by_proof = None
                src = def_files.get(name)
                by_assume = ("primitive (trusted base; proven in "
                             "ff/lib/primitives.ff's own run)"
                             if is_primitive else
                             "rewrite (trusted base; proven in "
                             "ff/lib/rewrites.ff's own run)"
                             if is_rewrite else
                             "imported from " +
                             _short_path(src, prove_path.parent)
                             if src is not None and prove_path is not None
                             else "imported primitive (proven in its "
                             "own file's run)")
                assumed_here = True
        by_proof_macro = (
            by_proof is not None
            and _PROOF_NAME_RE.fullmatch(by_proof.strip()) is not None
            and (owner, by_proof.strip()) in proof_macro_lines
            and (owner, by_proof.strip()) not in proof_macro_poisoned)
        ctx = Effect(gen, name, idx, n_effects, in_elems, out_elems, cond,
                     where_text, else_error=False, by_proof=by_proof,
                     by_ind=by_ind, by_assume=by_assume,
                     effect_body=effect_body, src_line=src_line,
                     out_lines=out_lines, problems=problems,
                     by_shape=by_shape, by_proof_macro=by_proof_macro)
        ctx.has_snapshots = local and name in snap_by_word
        if ctx.has_snapshots:
            ctx.snapshots = snap_by_word[name]
        ctx.owner = owner
        ctx.rulesets = list(rs_names)
        ctx.caps = caps
        if not ctx.prepare():
            continue
        ctx.is_assumed = assumed_here
        ctx.is_primitive_assumed = assumed_here and is_primitive
        ctx.is_rewrite_assumed = assumed_here and is_rewrite
        ctx.is_prelude_assumed = assumed_here and is_prelude
        ctx.is_rewrite = is_rewrite
        ctxs.append(ctx)
        seg_admit = any(
            seg.clause_kind in ("by-axiom", "by-shape")
            for seg in snap_by_word.get(name) or [])
        if seg_admit:
            admitted_words[name] = True

    # Prog defs up front, in dependency order (callee before caller).
    order = []
    visit_state = {}

    def visit(w):
        st = visit_state.get(w)
        if st == "done" or st == "doing":
            return
        if w in PRIMS:
            visit_state[w] = "done"
            order.append(w)
            return
        visit_state[w] = "doing"
        for t in defs.get(w, []):
            if isinstance(t, str) and t.startswith("["):
                try:
                    inner = _literal_inner_tokens(t)
                except ValueError:
                    continue
                if (len(inner) == 1 and isinstance(inner[0], str)
                        and inner[0] in defs and inner[0] not in PRIMS):
                    visit(inner[0])
            elif isinstance(t, str) and t in defs and t not in PRIMS:
                visit(t)
        visit_state[w] = "done"
        order.append(w)

    for _ctx in ctxs:
        visit(_ctx.name)
    # Reachable set: words the annotated theorems actually need.
    # Problems are only reported for these; a failure to compute a
    # Prog for any other word is silent (it simply gets no def).
    reachable = set(order)
    if ctxs:
        for w in order:
            if w in gen.failed or w in gen.progs:
                continue
            try:
                ctxs[0].gen.compute_prog(w)
            except ValueError as ex:
                problems.append(f"{w}: {ex}")
    # Emit Prog defs for every defined word, not just those reachable
    # from an annotated word. An assumed-effect theorem may reference
    # a callee's Prog (e.g. a recursive -effect callee) that the
    # reachability walk misses -- it only follows direct tokens and
    # single-word quotations, not multi-token quotations. `visit`
    # keeps dependency order (callee before caller) across the whole
    # set. Failures outside the reachable set are silent: such a word
    # simply gets no Prog def, as before.
    for w in defs:
        visit(w)
    if ctxs:
        for w in order:
            if w in gen.progs or w in gen.failed:
                continue
            try:
                gen.compute_prog(w)
            except ValueError:
                gen.failed.add(w)
    for w in order:
        if w not in gen.progs or w in prog_emitted:
            continue
        out_lines.append(
            f"def {lean_name(w)}Prog{gen.prog_lit_params.get(w, '')} : "
            f"List Tok := {gen.progs[w]}")
        prog_emitted.add(w)

    # Assumed axioms first (prelude trusted base before imported
    # library axioms): the prover's same-file callee lookup only
    # sees constants declared above the theorem that uses them.
    ctxs.sort(key=lambda c: 0 if getattr(c, "is_prelude_assumed", False)
              else 1 if c.is_assumed else 2)
    # Rewrite candidate theorems (rewrites.ff effects, assumed or
    # proven in its own run), registered in every allowance.
    rewrite_thms = [f"{c.ln}_effect{c.suffix}" for c in ctxs
                    if getattr(c, "is_rewrite", False)]
    # Inferred allowances (stage 2), computed for every theorem in
    # emission order so callee candidates are exactly the effect
    # theorems declared above it. Emission of `allow [...]` is
    # gated on per-file enforcement selection (stage 3,
    # sealing.toml via sealing_config.py: the target file's mode,
    # with FBM_SEALING_ENFORCE=1/0 as a diagnostic override) and
    # on the theorem being default-proved: clause theorems
    # (@by-proof statically scanned below, @by-induction
    # skeletons, axioms/@by-shape) and the composed final theorem
    # of a snapshotted word carry no allowance -- their segments
    # do. An audit-mode file's output is unchanged; the audit
    # consumes the same allowance computation either way. A
    # malformed config is a clean problem, never a silent
    # fall-back to ambient proving.
    try:
        sealing_mode, _sealing_baseline, _sealing_entry = \
            sealing_config.selection(target_file)
    except sealing_config.SealingConfigError as ex:
        problems.append(str(ex))
        sealing_mode = "audit"
    enforce_emission = sealing_mode == "enforced"
    if enforce_emission:
        # Task 3.4: the `@by-proof` static audit promoted to
        # enforcement for this file. Clause theorems carry no
        # allowance, so this scan (plus the measured-debt check
        # in check.py over the finished proof terms) is their
        # enforcement; `@by-induction` skeletons have no body
        # text to scan and remain a recorded limit (design D3).
        local_ctxs = [
            ctx for ctx in ctxs
            if prove_path is None or (
                ctx.owner is not None
                and Path(ctx.owner).resolve() == prove_path)]
        sealed_names = _sealed_static_names(
            defs, lean_blocks, sidecar_entries)
        for owner, form, name, where in _static_findings(
                local_ctxs, snap_by_word,
                _macro_bodies(lean_blocks, sidecar_entries,
                              segments, prove_path),
                sealed_names):
            problems.append(
                f"{owner}: sealed definition {name} unfolded by "
                f"`{form}` in {where} of an enforced file "
                f"(sealed-definitions task 3.4); compose it "
                f"through its effect theorem or helper lemmas — "
                f"there is no @unfolding exception (design D8)")
    effect_thms = {}
    for ctx in ctxs:
        effect_thms.setdefault(ctx.name, []).append(
            (ctx.idx, f"{ctx.ln}_effect{ctx.suffix}"))
    effect_thms = {
        word: [thm for _idx, thm in sorted(cases)]
        for word, cases in effect_thms.items()
        # Primitive tokens peel via Spec lemmas; their trusted-base
        # effect axioms are not allowance candidates.
        if word not in PRIMS}
    declared_before = set()
    for ctx in ctxs:
        # Same-file is the body-defining file; a re-annotation in
        # another file still unfolds that body's private helpers.
        body_owner = def_files.get(ctx.name, ctx.owner)
        ctx.allowance_info = {
            "enforce": enforce_emission,
            "def_files": def_files,
            "owner": body_owner,
            "effect_thms": effect_thms,
            "declared_before": set(declared_before),
            "ruleset_lemmas": ruleset_lemmas,
            "admitted_private": admitted_words,
            "rewrite_thms": rewrite_thms,
        }
        ctx.allowance_direct_words = _allowance_direct_words(
            gen, defs, def_files, body_owner, ctx.name,
            defs.get(ctx.name, []), admitted_words)
        if enforce_emission and not ctx.snapshots \
                and ctx.by_proof is None \
                and ctx.by_induction is None \
                and ctx.by_assume is None \
                and ctx.by_shape is None:
            ctx.allowance_names = _compute_allowance(
                gen, defs, def_files, body_owner, ctx.name,
                f"{ctx.ln}Prog", defs.get(ctx.name, []),
                effect_thms, declared_before,
                ruleset_lemmas(ctx.rulesets) + contract_lemmas(ctx),
                admitted_words, rewrite_thms)
        declared_before.add(f"{ctx.ln}_effect{ctx.suffix}")
    # Everything after this line is a declaration this pipeline emits
    # (one per annotated effect); everything before it -- header, pasted
    # `@lean` blocks, Prog defs -- is not a theorem to report. check.py
    # counts from here, so a verbatim `@lean` block's own theorems do
    # not inflate the proven/assumed counts. The marker is unconditional:
    # an input with only an `@lean` helper (no annotated effects) must
    # still report zero declarations rather than counting the helper.
    proven = assumed = primitives = rewrites = 0
    proven_ctxs = []
    seg_prog_emitted = set()
    marker_emitted = False
    for ctx in ctxs:
        if not marker_emitted and not getattr(
                ctx, "is_prelude_assumed", False):
            # Trusted-base prelude axioms sit before the marker:
            # check.py reports/counts only declarations after it.
            out_lines.append(DECLARATIONS_MARKER)
            marker_emitted = True
        if ctx.snapshots:
            try:
                seg_lines, tactic, assumed_labels = \
                    _emit_snapshot_segments(
                        ctx, ctx.snapshots, text, seg_prog_emitted)
            except _SnapProblem as ex:
                ctx.problem(str(ex))
                continue
            out_lines.extend(seg_lines)
            # Final-segment rule: the effect clause covered the
            # final segment (already emitted above); the composed
            # final theorem carries the composition proof.
            ctx.by_proof = tactic
            ctx.by_proof_macro = False
            ctx.by_proof_generated = True
            ctx.by_induction = None
            ctx.by_assume = None
            ctx.by_shape = None
            ctx.force_general = True
            ctx.snapshot_assumed = bool(assumed_labels)
            ctx.snapshot_assumed_labels = assumed_labels
        if not ctx.emit():
            continue
        out_lines.append("")
        # An axiom is anything without a proof: a source `@by-axiom` /
        # `@by-shape` clause, or a word imported from another
        # file in prove-file mode. A snapshotted word with an admitted
        # segment counts assumed once, however many segments admitted.
        if getattr(ctx, "is_primitive_assumed", False):
            primitives += 1
        elif getattr(ctx, "is_rewrite_assumed", False):
            rewrites += 1
        elif ctx.by_assume is not None or ctx.by_shape is not None \
                or ctx.snapshot_assumed:
            assumed += 1
        else:
            proven += 1
            proven_ctxs.append(ctx)
    if not marker_emitted:
        out_lines.append(DECLARATIONS_MARKER)
    if os.environ.get("FBM_SEALING_AUDIT") == "1":
        out_lines.extend(_audit_lines(
            proven_ctxs, defs, lean_blocks, sidecar_entries,
            segments, prove_path, snap_by_word, admitted_words))

    output = "\n".join(out_lines)
    return output, problems, (proven, assumed, primitives, rewrites)


def emit(text):
    """Unit-test entry point: `lean, problems = emitter.emit(src)`."""
    output, problems, _emitted = generate(text)
    return output, problems


def main():
    src_path, out_path, from_stdin, prove_file = _parse_args(sys.argv)
    text = sys.stdin.read() if from_stdin else src_path.read_text()
    output, problems, (proven, assumed, primitives, rewrites) = generate(
        text, src_path=src_path, prove_file=prove_file)
    if problems:
        print("generator: problems (no theorem emitted for these):", file=sys.stderr)
        for p in problems:
            print(f"  - {p}", file=sys.stderr)
    if out_path is None:
        sys.stdout.write(output)
    else:
        out_path.write_text(output)
    where = "stdout" if out_path is None else str(out_path)
    print(f"generator: wrote {where} ({proven} theorem(s), {assumed} axiom(s), "
          f"{primitives} primitive(s), {rewrites} rewrite(s), "
          f"{len(problems)} problem(s))",
          file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
