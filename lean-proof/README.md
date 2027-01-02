# F♭m → Lean generator (prototype)

Feed it a `.ff` file containing definitions with `@effect` stack
comments, and it spits out Lean that proves the effects.

This README is the generator overview and usage. To write
effects, see `EFFECT-GUIDE.md` (the authoring how-to); for
the exhaustive manual, see `HELP.md`.

The generator is a pure translator: it parses, inlines, and emits
Lean. It runs no tests and has no interpreter of its own —
testing belongs to the interpreters and the unit tests, which
can run anywhere. (Nov 18, 2026 decision; the Nov 17 prototype
concrete-checked each effect in Python first and refused to emit
a theorem on failure. That mirror is gone: a wrong effect now
produces a theorem that Lean fails to prove, and the failure is
ambiguous — wrong effect, or true effect with a proof too hard
for the ladder. See `PLAN.md` §4.)

## Usage

```sh
python3 emitter.py examples/shuffles.ff out.lean
lake env lean out.lean
```

Or pipe straight to Lean (the generated Lean goes to stdout when
no output file is given; the generator summary goes to stderr —
Lean reads stdin with `--stdin`):

```sh
python3 emitter.py examples/shuffles.ff | lake env lean --stdin
```

What that pipe's exit status actually means: `lean` exiting 0 means
every declaration the emitter emitted elaborated without error or
warning on stdout. It does NOT mean every emitted theorem is
proved:

- An admitted effect (`@by-axiom` / `@by-shape`) is
  emitted as an axiom and passes silently — exit 0, no error, and
  the same unconditional `fbm_effect <word>: done` info line a
  proved theorem prints (EffectMacro.lean), so proved and admitted
  are indistinguishable here.
- A `sorryAx` hidden in a declaration's axiom closure (not the
  declaration's own sorry) emits no warning in this raw pipe:
  the `#print axioms` closure scan and the sorry-warnings-as-errors
  promotion live in check.py, not here.
- A word the generator parks as a clean problem never reaches Lean
  at all: the problem line goes to the generator's stderr and the
  pipe's exit status is Lean's (the pipeline has no pipefail), so
  a parked word can leave the pipe green while its theorem was
  never emitted.

For a proof verdict use check.py's TAP (below): PASS there means
every emitted theorem proved **or admitted with its assumption
named**, no generator problems, complete axiom closures, sealing
debt at or below baseline. `# proven N, assumed M` counts exactly
that: N declarations proved, M admitted (`@by-axiom`
words and imported words in a per-file run are assumed; a
`@by-shape` shape-only axiom counts as assumed too; snapshot
segment obligations are listed in TAP but excluded from both
totals; paste-in `@lean` blocks are not theorems and are not
counted). Each assumed declaration prints `ok` plus a
`# ASSUMED: <justification>` diagnostic naming why, and assumed > 0
does not fail the gate today — a run full of admissions can exit 0
while green means "every open assumption is named", not
"everything is proved" (single-file runs are conditional: their
imported words are axioms, proven in their own files' runs).

The same works on the repo's primitive test file, which carries
the same `@effect` comments plus the TAP tests (the generator
reads the effects and ignores the rest — the `.import`, the
`TAP-VERSION`, the subtests). From the repo root on the PC
(Lean 4.36.0 via elan, verified Nov 20, 2026):

```sh
cd lean-proof && lake build
python3 lean-proof/emitter.py ff/__tests__/primitives.test.ffp | (cd lean-proof && lake env lean --stdin)
```

Expected: exit 0, 34 theorems, no error or warning on stdout —
note the macro still prints one `fbm_effect <word>: done` info
line per declaration, so stdout is not literally empty on
success; read "no output" as no error/warning. Note `lake`/`lean` are not
on `PATH` in a non-login shell — use the full `~/.elan/bin/lake`
/`~/.elan/bin/lean` paths (or add `~/.elan/bin` to `PATH`). Generated
files start with `import Fbm.Prover`, so they must be checked via
`lake env lean` from `lean-proof/` (which sets `LEAN_PATH` to the
cached `.olean`s); run `lake build` first so the oleans are fresh.
And do not merge the generator's stderr into the pipe (`2>&1`):
the summary line ("generator: wrote stdout …") is not Lean and
breaks parsing.

Or run it via chomp from this directory — `lean-proof/` has
its own `chompfile.toml` with a `test:lean` task (also the
default task, so bare `chomp` works there). The shell flattens
(`shell/ff-preprocess.sh --pp node`; backend switchable with
--pp go|deno|bun|node), the pipe carries the flat text
(`... | python3 check.py --stdin --prove-file <file>`), and
check.py verifies — TAP names the effect text, nothing names a
file. The source file is the unit of verification: `test:lean`
runs `prove --exec ../shell/ff-prove.sh` over the 21 annotated source
files, in import-dependency order, and each run proves only that
file's own words while every imported word's effect becomes a Lean
axiom with the same name and statement. Each word is therefore
proven exactly once per full run — in its own file's run —
instead of once per flat suite that inlines it. Every run prints
`# proven N, assumed M`; a single-file check is conditional on
its dependencies' own runs (which is why `test:lean` runs them
all — a failing file fails the whole gate). `check.py`/`emitter.py` never spawn a preprocessor:

```sh
cd lean-proof && chomp test:lean
```

Chomp tasks: `prove` runs only the per-file `prove --exec` gate
(no pins/interp/differential) and writes axiom-closure rows to
`build/ledger-closure.jsonl`; `report` depends on `prove` and
prints a plain-language admissions + sealing report generated
from `admissions.json`, `sealing.toml`, and those rows;
`test:lean` (default) is the full gate: prove + pins + interp +
differential.

For readable failures, use the pipe instead of the raw generator
— check.py reports each failure against the effect text it came
from, not a line in generated Lean:

```sh
../shell/ff-preprocess.sh --pp node ff/lib/core/core.ff | python3 check.py --stdin --prove-file ff/lib/core/core.ff
```

## Files

- `check.py` — the checker (v21, per-file verification).
  `--prove-file <file>` makes that source file the unit of
  verification: only its words are proven, imported words' effects
  become axioms, and the run reports `# proven N, assumed M`. Runs
  the generator, passes the
  output to `lake env lean --json` (from `lean-proof/`), and reports
each result as a TAP
  version 13 test, one per emitted theorem, named by effect text
  (`<word>: <effect>`, no file:line), with the Lean message as `#`
  diagnostics. Exit 0 when every emitted theorem proves **or is
  admitted with its assumption named** (assumed > 0 passes; see
  the pipe note above for the counting), 1 otherwise — a failing
  theorem or admission, generator problem, unmapped error, sorryAx
  in any closure, missing closure record, debt above baseline, or
  tooling failure. The generator stays a pure translator — all Lean
  invocation and error mapping lives here.   TAP is the only
  output (no flag, no friendly report) — that is what the
  `test:lean` chomp task consumes. Single input path: the
  already-flattened program on stdin (`check.py --stdin`,
  forwarded via `emitter.py --stdin`), with `--prove-file <file>`
  selecting the local file (see HELP.md, "Per-file verification");
  no `--pp` flag
  and no preprocessor invocation — flattening lives in the chomp
  layer.
- `Fbm/Interp.lean` — the Lean interpreter (`Tok`, `step`, `exec`,
  `run`, `Outcome`, helpers, `Defs`, `lookup`, `execQ`, `runQ`) with
  zero prover dependencies; import it alone to run the model.
- `Fbm/Prover.lean` — proof infrastructure: the `Spec` / `SpecErr`
  predicate layer over `execQ` (frame-polymorphic pre/post
  conditions quantifying over stack, queue, input, oracle,
  actions, and `defs`), the `Spec.*_head` continuation lemmas,
  and the `fbm_verify` tactic that discharges `Spec` goals by
  head-peeling. Generated files start with `import Fbm.Prover`.
- `Fbm/EffectMacro.lean` — the `fbm_effect` elaborator
  (lean-effect-macro): expands one concise declaration per
  `@effect` (`fbm_effect <word>_effect <word>Prog ...
  : <ins> == <outs>`, with optional `requires` / `ensures`, an
  `error` / `exact` / `io` / `exit` kind flag, `with` binders, and
  an `@by-proof` / `@by-induction` / `@by-axiom` clause) into a
  full `Spec`-family theorem proved by bare `fbm_verify`.
  `emitter.py` emits the declarations; statement assembly lives
  here, not in Python string interpolation. Syntax reference in
  `HELP.md`.
- `emitter.py` — the generator (2026-11-30,
  `fbm-effects-contracts` Task 1.1; the only generator since
  Task 3 deleted `generate.py`). A pure translator: it parses
  the effect text and the word's definition, emits one
  `fbm_effect` declaration per effected word with generic ∀
  body hypotheses for its quot slots, proved by bare
  `fbm_verify`; no word-to-theorem routing and no baked library
  programs — but not shape-blind: notation spellings (three per
  bitwise/shift/power op, v23 below), IO-prim words (`putc`,
  `getc`, ... keep their bare-effect-only rule), `@by-shape`
  shape-only axioms and snapshot segments are special-cased, and
  words touching non-frame-polymorphic primitives keep direct
  `run … = Outcome.ok …` theorems instead of `Spec` ones. Every emitted theorem carries a `/--
  word: @effect <effect> -/` doc comment above it, so a Lean
  error can be traced back to the statement (effect text only,
  no file:line markers). `__closer` (cbrt.ffp) is parked at
  source: its macro form times out at `isDefEq`.
  Words it cannot express are clean problems naming what is
  missing. Since v22 `⊕` is a bitwise-xor operator in effects
  (translated to `xor`, defined in `Fbm/Interp.lean`), and the
  prefix operators (`tmod`/`tdiv`/`land`/`lor`/`xor`/`shl`/`shr`)
  emit their operands parenthesised, so nested `&`/`|`
  expressions parse. Since v23 each bitwise/shift/power
  operation has three spellings in effects — the F♭m symbol
  (`&`), Lean's operator (`&&&`), and the f() form
  (`land(a,b)`) — all three emitting the same helper (see the
  synonyms paragraph in the notation section below).
  `emitter.py --help` prints the short usage. See `HELP.md`
  §Contract system.
- `pins/` — permanent regression pins for the new checker
  (Task 4.1): `sugar-explicit.ff` (W3b: coercion sugar and the
  explicit ensures spelling of the same contract must both
  prove) and `caught-false.ff` (W3a: a false contract must be
  refused with the residual goal stating the falsehood,
  `GOAL: B = A`). `pins/pins.py` asserts both files' expected
  outcomes (the caught-false file intentionally fails) and is
  wired as the `pins` chomp task, a dep of `test:lean`.

## Pipeline (new checker, 2026-11-30)

parse → emit → generic Lean check → clean problem / terminal
`needs @by-proof`:

1. Parse: the effect text and the word's definition, nothing
   else. No simulation, no concrete testing, no assumptions
   about lib state.
2. Emit: one `fbm_effect` declaration per effected word, with
   the word's `Prog` and generic ∀ hypotheses for each quot
   slot; `@by-proof` / `@by-induction` / `@by-axiom` ride as
   macro clauses.
3. Check: `fbm_verify` discharges the declaration token by
   token from the definition plus callee contracts, in Lean.
4. Outcome: GREEN (proved), a clean problem (the emitter
   names what it cannot express and parks the word with the
   reason), or the terminal `needs @by-proof` (no escape hatch
   expresses the proof — the checker says so and stops).

Run it: `python3 check.py <file>` (`emitter.py` is the default
and only generator since Task 3, 2026-11-30).

## Emission (Phase B, 2026-11-22): compositional `Spec` theorems

Defined words emit a `Prog` definition composed with `++` over
callee `Prog`s (e.g. `def slipProg : List Tok := [Tok.qpush] ++
[Tok.eval] ++ [Tok.qpull]`), plus one `Spec` (or `SpecErr`, for
`else ERROR` branches) theorem per `@effect`, proved by uniform
`by fbm_verify` — the tactic resolves callees itself; emission
builds no dependency list (thin-generator 1.3). `defs` never changes inside a quotation body, so every
generated post pins `d' = defs` concretely (no `defs'` binder);
post `if`-terms are lifted to fresh variables with equality
hypotheses, except bare-variable tests (`if (b ≠ 0) then …`).
Words touching non-frame-polymorphic primitives (`clr`,
`depth`, `.`, `getc`, `rand`, `clock`, `exit`) keep the old
direct `run … = Outcome.ok …` theorems. Recursive words stay
out of scope: they need human induction (`@rec-effect` /
proof-macro territory, see `PLAN.md` §3.5).
- `Fbm/Main.lean` — standalone executable entrypoint importing only
  `Fbm.Interp`: `fbm-interp [--fuel N] [file|-]` parses a
  preprocessed ff token stream and runs it in the Lean model,
  rendering the IO trace to stdout and the outcome to stderr
  (no arguments runs the README factorial demo). Build with
  `lake build fbm-interp`. Preprocessing `.ffp` stays with the
  TS preprocessor.
- chomp `test:differential` — model fidelity: the TAP suites
  (which pass on the reference TS engine) run in the Lean
  interpreter via the usual engine dispatch
  (`shell/ff-run.sh --run lean`, `prove --exec` like other
  engines' `test:tap`); TAP pass is the verification. A
  `test:lean` dependency. Known divergences no suite exercises:
  quotation code identity (Lean Defs indices vs TS codes), TS
  swap-one-element undefined leak (model errors).
- `lakefile.toml` / `lean-toolchain` — Lake package pinning
  `leanprover/lean4:v4.36.0` with Mathlib v4.36.0 as a direct
  dependency: Mathlib is load-bearing through `Fbm/Arith.lean`
  (the real / transcendental definitions effects state against,
  six Mathlib imports at `lean-proof/Fbm/Arith.lean:54-59`), so
  "core Lean 4 only" is wrong — only `Fbm/Interp.lean` and the
  interpreter entrypoints avoid Mathlib. Run `lake build` from
  `lean-proof/` before checking.
- `EFFECT-GUIDE.md` — the effect writing guide: how to add
  effects to ff code, organize a file, prove, and check.
- `HELP.md` — the generator manual (notation, scope, IO, `ensures`/
  `requires`, the proof ladder). Moved out of the module docstring
  (v19); the docstring is now a short pointer.
- `docs/` — design / research notes (non-normative; specs live in
  `openspec/specs/`): `queue-syntax-decision.md` (2026-11-19/20),
  `law-design.md` (draft), `test-notation-research.md` (research).
- `examples/` — `.ff` inputs; `outputs/generated-*.lean` are
  the outputs (regenerate with `emitter.py` into `outputs/`).

## Notation decisions — 2026-11-19/20 (decided; partly in the generator since v20)

Decided in the main chat Nov 19, recorded in `PLAN.md`
Appendix. Since v20 (Nov 20) the generator accepts the new
syntax — `word:` prefix, `requires` / `ensures` — alongside
the old spellings (`when` / `where`, word in postfix
position); `primitives.ff` is written in the new syntax.
Quotations, `.unsafe`, and `+Fail` / `+IO` are still Phase 8
/ open, and HELP.md documents both spellings.

- **`requires` / `ensures` replace `when` / `where`.** Pure
  rename, same Lean. **Outer parens dropped.** **`word:`**
  pins the word name outside the effect, dissolving the
  separator collision. **`==` kept** (`--` collides with
  decrement). **`[ ]` for inner quotation effects**, rest
  inferred inside brackets; a literal's effect is named by
  its code (`[swap]`), a variable quotation stays
  `[ ..R -- ..S ]`. The `quot:` label is dropped.
- **Statable, Phase 8:** `eval` / `?` via nested `[ ]`
  effects; `cons` as `..R A [B] == ..R [A B]` (needs effect
  composition to *use*); fold words are recursive, and a
  definition containing a fold can be proven by applying
  the fold's proven effect as a lemma instead of inlining
  it (generator support for lemma application still to be
  built; a proof macro is today's workaround).
- **Probably no queue effects at all** (leaning, not
  decided): most words are balanced by design; unbalanced
  queue ops get marked `.unsafe`. Still open: what
  `.unsafe` means for the generator (recommended: the word
  gets no effect at all), and what "balanced" means
  precisely (recommended: matched push/pull at the tail,
  queue unchanged — not just net-zero count).
  `+Fail` / `+IO` still open.

## Input format

Definitions as usual, with the effect in the existing typed-order
convention (bottom-to-top, top rightmost, exactly as typed) and
an `@effect` tag:

```forth
/* @effect A B C rot == C B A */
rot: bury swap ;
/* @effect N -- == N-1 */
--: 1 - ;
/* @effect ... A B C rot == ... C B A */
rot: bury swap ;
```

- An effect attaches by the word it names, not by position —
  the definition can come before or after the effect, anywhere
  in the file. A primitive needs no definition at all; a bare
  effect is a complete file:

```forth
/* @effect A dup == A A */
```

- The rest of the stack is implied by default (preserved):
  `A dup == A A` means the rest is there underneath,
  unchanged — you do not need to write it. `...` at the far
  left (or the Unicode `…`, what the library comments use)
  makes it explicit. `∅` at the far left means no rest on
  that side ("the stack is exactly this"). The output rest is
  preserved unless the input explicitly wrote `...` without
  the output doing so — that is a whole-stack word (clr,
  sum!): the rest goes in and does not come back out. So
  `… clr ==` and `clr == ∅` mean the same thing: the stack
  ends up exactly empty. `∅` is only allowed at the far left
  (the rest position).
- Output elements are variables, or Int expressions written
  **without spaces** (`n-1`, `a*b`). Spaces separate stack
  elements, so `n - 1` would be read as three elements.
  Two operators mean F♭m's operators, not Lean's, and are
  translated: `%` is truncating mod (sign follows the dividend;
  Lean's `%` is Euclidean) and becomes the `tmod` helper, `&`
  is bitwise and (Lean core has no Int `&`) and becomes the
  `land` helper. `!=` becomes `≠` and `==` becomes `=` (Lean's
  `!=` / `==` are boolean, not propositions). A call like
  `min(a,b)` is translated to Lean application (`min a b`).
- An effect may carry a `when` condition on its inputs:
  `/* @effect A B % == A%B when B != 0 */`. It becomes A
  hypothesis `(hw : ...)` in the theorem (the name `hw` is
  reserved — do not use it as a stack variable), and the proof
  ladder passes it to `simp`. `%` needs its `when`: the engine
  throws on division by zero, so the effect is only true when
  `b != 0`. A `when` may end in `else ERROR`
  (`/* @effect A B ^ == A^B when 0 <= B else ERROR */`): the
  word fails when the condition does NOT hold. It desugars
  into two theorems (success with `when <cond>`, error with
  `when` the negated condition — `B != 0` becomes `B == 0`,
  `0 <= b` becomes `b < 0`, a `¬ X` drops the `¬`), numbered
  `_1`/`_2` in order. `else` with anything but `ERROR` is
  not supported.
- A word may have several `@effect` comments, one per case;
  each becomes a theorem, named `<word>_effect_1`,
  `<word>_effect_2`, ... in file order (a single effect is just
  `<word>_effect`). The program is shared.
- An effect whose whole output is `ERROR` states that the word
  fails: `/* @effect A B % == ERROR when B == 0 */` becomes
  `exec ... = none`. `ERROR` must be the whole output — it is
  never a stack value, and it cannot appear in the inputs.
- An output expression may refer to `<name>.length` — the
  length of the named rest `..name`:
  `/* @effect depth: ..R == ..R #R */`. `#R` is shorthand for
  `R.length` (v27, Nov 21, 2026); both spellings emit
  `(R.length : Int)`. The rest list
  is bound as `(<name> : Stack)`; a `.length` base (or the
  name after `#`) must be
  that name. The old `rest.length` spelling is dropped (v20):
  `rest` and `rest.length` are clean problems now — name the
  rest with `..R` and use `#R` (or `R.length`). Any other `.` form is
  rejected. Note `#R` counts only what is in the named
  rest, not the whole stack: `..R a b depth` pushes
  `#R+2`, not `#R`.
- An effect may carry a `where` clause on its outputs
  (`ensures` in the new syntax):
  `/* @effect depth: ..R == ..R N ensures N = R.length */`. Only
  equations `var = expr` are supported (the equational case):
  the variable becomes an existential (`∃ n`), the expression
  is its witness, and the theorem is
  `∃ n, (n = <expr>) ∧ exec ... = some (...)`. Several equations
  join with `∧` (`where n = b ∧ m = a`). Each witness may only
  mention the inputs (and the named rest, as `<name>.length`); a `where` cannot constrain
  an input variable (use `when` for that), and every output
  variable not in the inputs must be constrained by the clause.
  Inequalities (e.g. isqrt's `r^2 <= n ∧ n < (r+1)^2`) are not
  supported yet — there is no witness to supply.
- Comparisons (`<`, `=`, `>`) push 1 or 0 (an `Int`, not a
  boolean): the step is `if a < b then 1 else 0` (and the
  analogues for `=`/`>`). An if-then-else cannot be written
  as an output element (spaces separate stack elements), so
  the effect uses a `where` clause:
  `/* @effect A B < == F where F = if A < B then 1 else 0 */`.
  (A spaceless form also works, with the branches in
  parentheses: `if(a<b)then(1)else(0)`.) The keywords
  `if`/`then`/`else` are never stack variables.
- Bitwise (`|`, `~`) and power (`^`): `|` is two's-complement
  OR, defined from `land` by De Morgan
  (`lor a b = -(land (-a-1) (-b-1)) - 1`, verified against
  JS BigInt); `~` is bitwise NOT, `~a = -a - 1`, so the effect
  is `/* @effect A ~ == ~A */`; `^` is power with A Nat
  exponent, so the effect is `/* @effect A B ^ == A^B when
  0 <= b */` and a negative exponent is an error
  (`/* @effect A B ^ == ERROR when B < 0 */`). The translator
  understands `~` (unary), `|` (to `lor`), and `^` (to
  `a ^ b.toNat`, since Lean's `^` on `Int` takes a `Nat`).
  A guarded primitive whose `when` is not the guard itself
  gets a `have hguard : ¬ <guard> := by omega` before the
  ladder (the `^` success case: `0 ≤ b` does not discharge
  `if b < 0` inside the `exec` match, because simp cannot
  simplify an `ite` that is the scrutinee of a `match` from
  a merely-equivalent hypothesis -- only from the guard
  itself or its exact `¬` form).
- Synonyms (v23): every bitwise/shift/power operation can be
  written three ways in an effect — the F♭m symbol, Lean's
  operator, or the f() form — and all three emit the same helper:
  `&` / `&&&` / `land(a,b)` → `land`; `|` / `|||` / `lor(a,b)` →
  `lor`; `⊕` / `^^^` / `xor(a,b)` → `xor`; `~` / `~~~` /
  `lnot(a)` → `lnot`; `<<` / `<<<` / `shl(a,b)` → `shl`;
  `>>` / `>>>` / `shr(a,b)` → `shr`; `^` / `pow(a,b)` → power
  (`a ^ b.toNat`). `and(a,b)` and `or(a,b)` are NOT available:
  Lean core's Bool `and`/`or` make bare `and`/`or` ambiguous as
  function names, so `&`/`|` keep the `land`/`lor` names (which
  are also Lean's `Nat.land`/`Nat.lor`). In a direct output the
  expression is one whitespace-free token, so an f() call takes
  no space after the comma (`land(a,b)`); in an `ensures`
  clause spaces are fine. `examples/synonyms.ff` (12 theorems)
  proves every spelling. The old symbol spellings keep working.
- Quotations (v24; queue-polymorphic since v28): no `Val` type; the stack stays `List Int`.
  The preamble gains a `userDefs` table (`Defs := List (List
  Tok)`, fresh code = `defs.length`) and a fuelled, defs-aware
  interpreter `execQ` / `runQ` alongside the untouched `exec` /
  `run`. Effects write a quotation slot as `[..R -- ..S]` (a
  pointer whose body has that effect), `[B]` (a plain quotation
  variable), or `[a B]` (cons's output). `eval` and the `?` run
  case are conditional on the body (`lookup defs q = some body`
  and `execQ fuel body r qq ... = ok s qq` as hypotheses, with
  the queue `qq` universally quantified since v28 so the theorem
  can be used when the queue is non-empty); `cons`
  states the fresh code and the new table entry directly.
  `cons`, `eval`, and `?` are all live in primitives.ff (34
  theorems); `?` takes one quotation plus a flag, and the
  corrected forms are the ones that prove.
- Quotation composition (v29, Phase 6; literals v30; `?` v31; direct-simp v32; nested literal v33; general composer v34): a defined word whose
  inlined program contains `eval` gets a runQ theorem
  (execQ with a queue variable `qq`), proved by
  `execQ_append` joining the body's effect and the suffix
  after `eval`. The preamble carries the two lemmas this
  needs — `execQ_ok_mono` (fuel monotonicity) and
  `execQ_append` (running `p1 ++ p2` is running `p1`,
  then `p2`). Fuel is `fuel + len(prefix) + len(suffix)
  + 2`. Only one `eval`; `cons` in a defined word,
  a `where`/`when` clause (for `eval` words), more than one `eval`, and a
  literal naming a word that itself contains a literal are
  clean problems. A quotation literal (`[X]`) run by a
  single `eval` works since v30: the literal is a code
  variable with a `lookup` hypothesis, and the simulator
  expands it at its `eval`. A single `?` (cond) works
  since v31: the proof case-splits on the flag (a bare
  variable, or the condition inside a computed flag like
  `A > B`), the output is the direct `where`-substituted
  form, and the fuel is fixed. A word with one `?` and
  one `eval` (the `?` running a concrete literal, the
  `eval` last on a variable quotation) works since v32
  by direct simp: inline everything, let `simp` reduce
  the program, close with the body's effect (the discard
  case needs an `execQ_ok_mono` lift). A word with one
  literal `[W]` where W itself contains a `?` works
  since v33 by direct simp with a trichotomy case split
  on the computed flag vs the where-clause outer
  condition; fuel is fixed (`len(outer) + len(W) +
  len(cond body)`). A word with two evals on variable
  quotations works since v34 by nested `execQ_append`
  (the general composer): the program is split at each
  eval, each body becomes a separate `p1`, the remainder
  is `p2`, proven by a nested application; body effects
  are universally quantified over input/oracle, and
  `defs` is unchanged. Since v35 the composer is
  prefix-aware: the stack at an eval dispatch need not
  equal the slot's input side — it must END with it,
  and the elements below are a prefix the body
  preserves (its output is prefix + the output value);
  a literal whose body contains an `eval` and/or a
  nested literal also works (the literal is expanded
  recursively and the inner eval counts as one of the
  composer's evals). A word whose program runs a
  quotation B and then case-splits on B's RESULT
  (a computed flag) works since v36: the proof runs
  B by `execQ_append`, `by_cases` on the flag, and
  takes the concrete arm by direct simp or the `[eval]`
  arm by a second append + mono lift. This needs a
  SINGLE-VALUE quotation slot `[..R A -- B]` — a
  bare uppercase value (not a rest) naming the one
  value the quotation produces, in scope for the
  `ensures` clause; other cases are undefined
  behavior (the theorem is silent). `slip`, `dip`, `run`,
  `sip`, `sipd`, `dipd`, `sort2`, `choose`, `branch`, `between?`, `bi`, `bi2`, `or_else`, `and_also` now prove as `@effect` in core.ff
  (45 theorems — all non-recursive core words).
- Division (`/`) is truncating, like `%`: `tdiv a b = (a - tmod
  a b) / b` (the Euclidean `/` is exact there because `a - tmod
  a b` is divisible by `b`), verified against JS BigInt. The
  effect is `/* @effect A B / == A/B when B != 0 else ERROR */`.
  Note the trap: before `/` was a primitive, `a/b` in an output
  expression passed through raw as Lean's Euclidean `/`
  (`-3/2 = -2` instead of `-1`), because `/` was not in the
  translator at all. Now `/` is translated to `tdiv`.
- IO effects (v16): Lean says a word has an IO effect by putting
  it in the type. The interpreter returns an action trace
  (`IOAction`: `putc` / `putn` / `print`) and an `Outcome`
  (`ok` / `err` / `exit`); nondeterministic words draw from an
  oracle stream so `exec` stays a function. Theorems are stated
  with `run` and `Outcome.ok` / `Outcome.err` / `Outcome.exit`.
  The six forms: `N putc == { prints char(N) }`,
  `N putn == { prints N }` (no newline -- the doc's
  `{prints N, newline}` is wrong), `… . == … { prints stack }`,
  `N exit == { exits with code N }` (short-circuits the rest of
  the program), `max rand == N when 0 < max where
  0 <= n ∧ n < max` (the range is the only inequality `where`
  the generator proves, with witness `o % max`; the `when` is
  load-bearing and the lower bound is `<=` because rand can
  push 0), `clock == T { pushes the current time T }`.
  A `{...}` note is a human note, not parsed: the generator
  strips it (`{` is `/--`, `}` is `-/`), so all note variants
  produce the same theorem, and the note is preserved in the
  doc comment above the theorem. A defined word that inlines an
  IO token is refused (only a bare effect on the IO primitive
  itself works). `getc` is not supported yet.
- Shifts (v17): `<<` and `>>` are the JS BigInt shifts. A
  NEGATIVE count does NOT throw -- it reverses direction
  (`5 << -1 = 2`, `5 >> -1 = 10`), so there is no guard and no
  `when` is needed; the helpers `shl` / `shr` reverse instead.
  `>>>` is Lean's arithmetic shift right; `<<<` does not exist
  for Int, so `<<` is multiplication by `2^b`. In an output
  expression, `<<` / `>>` become `shl` / `shr`.
- `getc` (v17): reads one byte from the input stream and pushes
  it (EOF pushes 0). The form is `getc == N {reads char}`; the
  output variable is the head of the input stream, so it is a
  binder, not an existential. The byte range (v18): a byte is
  0..255, so the form is `getc == N {reads char} where
  0 <= n ∧ n < 256` (or `n <= 255`); the `where` becomes a
  hypothesis on the binder (`_hbyte`), not an existential.
  The EOF case (empty input pushes 0) needs a way to say the
  input stream is empty, which the notation does not have yet.
- No `Int` annotations anywhere in the `.ff` file: every value
  is an Int by default. The generated Lean says `(a b c : Int)`
  once, in the binder line, and the body has no type annotations.
- `@lean` blocks (v37): a `/* @lean ... */` comment is emitted
  verbatim into the generated Lean, in file order (helpers and
  `#check`s for the proofs below it). `sorry`, `admit`, `axiom`,
  `sorryAx`, `SorryAx`, `native_decide`, `ofReduceBool`,
  `axiomOfChoice`, and `skipKernelTC` are rejected up front
  (comments masked) — a block containing them is a
  generator problem, not a theorem. check.py additionally treats
  Lean sorry warnings as errors and axiom-closure-checks every
  emitted declaration (`sorryAx` in the closure, including
  Lean error-recovery repairs, fails exactly that declaration,
  composed effects included).
- Recursive words (v37): a word that reaches itself through
  the call graph is no longer refused. Its program keeps the
  call boundary opaque — a `Tok.call self_<word>` token with
  `(self_<word> : Int)` code and `(hself_<word> : lookup defs
  self_<word> = some (<word>Prog ...))` hypotheses — instead of
  inlining forever. Callers that reach a recursive word keep
  their callee's boundary opaque the same way and compose the
  callee's proven effect lemma (`fbm_verify` applies it where
  the `Tok.call` peels). A directly self-recursive word needs
  `@by-proof` or `@by-induction` (below): `fbm_verify` alone
  cannot do induction.
- Non-leading `..R` and list splices (v37): the named rest may
  sit anywhere in the output (`..R A == A ..R` emits
  `R ++ [A]` — pushtop), and a list-valued call may be spliced
  onto the rest (`..R0 A B == ..R0 intRange(A,B+1)` emits
  `intRange A (B+1) ++ R0` — range, count).
- Functional quotation slots (v37): `[X -- F X]` is a quotation
  whose body maps `X :: R` to `(F X) :: X :: R` (F a function,
  not code). The theorem binds `(F : Int → Int)` plus the
  body's universally-quantified contract as a hypothesis, so
  `_loop` states `SpecHist2(F,N.toNat,A,R0)` and callers
  instantiate it (with `succ`, for `range`/`count`). Other
  slot shapes stay runQ-style as before.
- `@by-proof` (v37): a trailing `@by-proof <tactic>` clause
  replaces the `fbm_verify [...]` proof with the given tactic
  body (for arithmetic bridges `fbm_verify` cannot derive,
  e.g. range's `have hBA ...; have hAdd ...; fbm_verify
  [...]`, or a hand-written induction). `sorry`/`admit`/`axiom`/
  `sorryAx`/`native_decide` and kin
  are rejected up front (comments masked). Single-line rule: `;` separates
  tactics, but a `by <tac>` block absorbs a following `;` into
  itself — parenthesise it (`:= (by omega); fbm_verify ...`),
  or the rest of the script silently runs as part of the `have`.
- `@by-induction` (v37): a trailing `@by-induction <pattern>`
  clause proves by induction instead of straight `fbm_verify`:
  `N - 1` (strong Nat induction on `N.toNat`, e.g. `_loop`;
  needs a nonneg hypothesis such as a `when 0 <= N`) and
  `R.length` (List induction on the rest `R`, e.g. `pushtop`).
  Anything else is a clean problem. At most one of `@by-proof` /
  `@by-induction` per effect.

## What it did, step by step (first prototype, 2026-11-17 — historical; the current pipeline is the Pipeline section above)

1. Parses definitions and `@effect` comments.
2. For each effect, finds the program: a primitive is its own
   single token; a defined word is inlined. A recursive call is
   refused (see below) — the word gets a comment in the output,
   not a theorem.
3. Emits a self-contained Lean file: a fuel-free interpreter
   (`run` over `exec`, recursion on the program list only), each inlined
   program as data, and a theorem per effect. The proof attempt
   is `first | rfl | (simp [run, exec, step, <prog>, hw?]; try omega)`.
   `simp` needs `run` unfolded (the theorems are stated with it),
   the program unfolded (it cannot see through the
   `def`) and the `hw` hypothesis to discharge the div-by-zero
   guard in the `%` step. The `try` is load-bearing: `simp`
   sometimes closes the goal outright, and a bare `omega` after
   that fails with "no goals to be solved". There is deliberately
   no bare `simp` alternative: `first` takes the first tactic
   that does not fail, and a bare `simp` that leaves a goal
   (e.g. `n + 1 + 1 = n + 2` for a word computing `n+1+1` while
   the effect claims `n+2`) counts as success and shadows the
   `omega` alternative, leaving the theorem unproven.
4. Lean compiles it. A clean compile is the "yes".

## Verified (2026-11-17, Lean 4.22.0, core only)

| file | result |
|---|---|
| `examples/shuffles.ff` | 7 theorems (`swapd`, `bury`, `rot`, `dig`, `dupd`, `over`, `dup2`), `lean` exit 0 |
| `examples/arith.ff` | 5 theorems (`--` → `dec`, `++` → `inc`, `%` → `mod_effect_1` with `when b != 0` and `mod_effect_2` with `ERROR when b == 0`, `&` → `land`), `lean` exit 0, `#print axioms` = `[propext]` only |
| `examples/rest.ff` | 3 theorems with `... rest`, `lean` exit 0 |
| `examples/dup.ff` | bare effect, no definition: 1 theorem (`dup`), `lean` exit 0 |
| `examples/depth.ff` | 1 theorem (`depth` via `..R` / `R.length`), `lean` exit 0 |
| `examples/where.ff` | 3 theorems (`depth`, `swap`, `%` via `where`, incl. `when` + `where`), `lean` exit 0 |
| `examples/comparisons.ff` | 3 theorems (`<`, `=`, `>` via `where` with `if-then-else` witnesses), `lean` exit 0 |
| `examples/bitwise.ff` | 4 theorems (`|`, `~`, `^` success + `^` ERROR), `lean` exit 0 |
| `examples/synonyms.ff` | 12 theorems (every bitwise/shift/power op in its Lean-operator and f() spellings: `&&&`/`land(a,b)`, `|||`/`lor(a,b)`, `^^^`/`xor(a,b)`, `~~~`/`lnot(a)`, `<<<`/`shl(a,b)`, `>>>`/`shr(a,b)`, `pow(a,b)`), `lean` exit 0 |
| `examples/else-error.ff` | 8 theorems (`%`, `^`, and `/` via `when ... else ERROR`, incl. a `where` + `else ERROR` form), `lean` exit 0 |
| `examples/io.ff` | 6 theorems (`putc`, `putn`, `.`, `exit`, `rand`, `clock`), `lean` exit 0, `#print axioms` = `[propext]` (rand: `[propext, Quot.sound]`) |
| `examples/shifts.ff` | 3 theorems (`<<`, `>>`, and a defined word `dbl` using `<<`), `lean` exit 0 |
| `examples/getc.ff` | 1 theorem (`getc == n {reads char} where 0 <= n ∧ n < 256`), `lean` exit 0 |
| `examples/wrong.ff` | `rot` claimed as `b c a`: the theorem is now emitted (no concrete check any more) and `lean` rejects it — the failure is ambiguous, which is the known tradeoff of removing the mirror (see above) |
| `ff/lib/core/core.ff` (2026-11-26, v37) | 52 theorems (45 non-recursive words plus `pushtop`/`_loop` by `@by-induction`, `loop`/`times`/`seq` by callee-lemma composition, `range`/`count` by `@by-proof` arithmetic bridges), `chomp test:lean` green, `#print axioms` = `[propext, Classical.choice, Quot.sound]`, no `sorryAx` |
| `ff/__tests__/primitives.test.ffp` | 34 theorems (all primitives), `chomp test:lean` green |

Generated outputs are saved under `outputs/` as
`generated-shuffles.lean`, `generated-arith.lean`,
`generated-rest.lean`, and so on — every `generated-*.lean`
file is a regenerated test output, not a source: edit the
`.ff` input and regenerate, never the output by hand
(`generated-arith.lean` is the one exception, carrying five
hand-appended `#print axioms` lines at the end, which
regeneration wipes — re-append and re-verify them after
regenerating arith).

Note on axioms: since the `%` step was added, generated
theorems depend on `[propext]` (only). The `if b = 0` guard in
the `%` step pulls `propext` into `step`/`exec` through the
equation compiler, and every theorem mentions `exec` (via
`run`). `propext` is one of Lean's three standard axioms (with
`Classical.choice` and `Quot.sound`); no theorem depends on
`sorryAx`. `rand` also depends on `Quot.sound` (from the
`Int.emod` lemmas its range proof uses).

## Scope / what it refuses

- Body tokens: integers, `nop clr dup swap drop q< q> + - * / % & depth < = > | ~ ^ << >> putc putn . exit rand clock getc`, and calls
  to words in the same file. Nothing else yet.
- Recursive words prove by induction (v37): a self-recursive
  word keeps an opaque `Tok.call` boundary and needs `@by-proof`
  or `@by-induction`; its callers compose its proven lemma.
  Only direct self-recursion and rec-reaching callers are
  supported — mutual recursion is a clean problem.
- Quotations (`[A]`, `?`, `dip`, …) are refused: a quotation's
  effect has to be given as a hypothesis first (the `where`
  form discussed in chat), which the prototype does not parse.
- IO inside a defined word is refused: only a bare `@effect` on
  an IO primitive itself works (the trace for a composed IO word
  is not computed yet). The EOF case of `getc` (empty input
  pushes 0) is not expressible yet (it needs a way to say the
  input stream is empty). A bare `q<` / `q>` effect is not
  expressible yet either: the generator does not parse the queue
  part (after `|`), so `A Q< == | A` is a clean problem. `Q<` /
  `q>` work inside defined words whose net queue change is zero
  (e.g. `swapd: q< swap q>`), because the queue ends up empty
  and the theorem states `Outcome.ok (stack) [] []`.
  An inequality `where` is only supported for `rand` (the range)
  and `getc` (the byte range); the general case (isqrt, gcd)
  is Phase 3.
- Vague effects (`min max`, `flag`, `x'`, `a*`) are not
  formalised: `min`/`max` work as Lean functions if written
  `min(a,b)` / `max(a,b)`; `flag` and `a*` do not yet.

## Two Lean lexer traps found while building this

- `def --Prog` is not a name: `--` starts a Lean line comment.
  Symbolic words are mapped to readable names (`--` → `dec`,
  `++` → `inc`) in the generated Lean.
- `/-- --: ... -/` breaks Lean's comment lexer. Doc comments
  use the sanitised name.
- `n-1 :: []` parses as `n - (1 :: [])`. Every list element is
  parenthesised in the generated code.
- `have h : T := by tac; next` parses as `by (tac; next)`:
  the `by` block absorbs the rest of the tactic sequence. In a
  single-line `@by-proof`, parenthesise every `by` block
  (`:= (by omega); fbm_verify ...`). Multi-tactic `by` blocks
  on one line need the same treatment.
