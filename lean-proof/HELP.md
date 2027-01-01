# emitter.py — help

Task 3 (2026-11-30) deleted `generate.py`; this manual now
describes `emitter.py`, the only generator. Historical notes
that name the old generator describe deleted code.

This is the generator manual (the module docstring, moved here).
For the generator overview and usage, see README.md. For how
to write effects, see EFFECT-GUIDE.md.

Generate Lean proofs from an .ff file with @effect comments.

Usage:  python3 emitter.py in.ff [out.lean]
        python3 emitter.py in.ff | lean --stdin

If out.lean is omitted (or `-`), the Lean goes to stdout, so it
can be piped straight to the `lean` CLI or saved independently.

The generator is a pure translator: it parses, inlines, and emits
Lean. It runs no tests and has no interpreter of its own — testing
belongs to the interpreters and the unit tests, which can run
anywhere. (Nov 18, 2026 decision; the Nov 17 prototype had a
Python mirror interpreter that concrete-checked each effect first
and refused to emit a theorem on failure. That is gone: a wrong
effect now produces a theorem that Lean fails to prove, and the
failure is ambiguous — wrong effect, or true effect with a proof
too hard for the ladder. See PLAN.md §4 for the tradeoff and the
`#eval` option that would put the check back into the generated
Lean instead of the generator.)

Scope (prototype, deliberately small):
  * Input is one .ff file with `/* @effect <in> == <out> */`
    comments. An effect names its word in postfix position,
    exactly as typed (`A B C rot == C B A`), or outside the
    effect as a `word:` prefix (v20, Nov 20, 2026:
    `/* @effect dup: A == A A */`); the generator attaches it
    by that name -- a definition is not required.
    If the word is a primitive (nop, clr, dup, swap, drop, q<, q>, +, -, *, /, %, &, depth, <, =, >, |, ~, ^,
    putc, putn, ., exit, rand, clock),
    the program is that one token, so a bare effect is enough:
    `/* @effect A dup == A A */` proves dup with no definition.
    If the word is defined in the file, its body is inlined.
    A word may have several `@effect` comments, one per case;
    each becomes a theorem, named `<word>_effect_1`,
    `<word>_effect_2`, ... in file order (a single effect is
    just `<word>_effect`, as before). The program is shared.
    An effect whose whole output is `ERROR` states that the
    word fails: `/* @effect A B % == ERROR when B == 0 */`
    becomes `run ... = Outcome.err` (and `ERROR` must be the whole
    output -- it is never a stack value).
  * An effect may carry a `{...}` note after the output:
    `/* @effect N putc == { prints char(N) } */`. It is a human
    note (the readable form of a Lean comment: `{` is `/--`,
    `}` is `-/`), NOT parsed: the generator strips it before
    parsing, so `{}` / `{IO}` / `{prints char(n)}` / `{blah
    blah}` / no note all produce the same theorem, and a wrong
    note is not caught. The note is preserved in the doc
    comment above the theorem, for documentation. An unclosed
    `{` or a stray `}` is a clean problem.
  * IO words (v16): Lean says a word has an IO effect by putting
    it in the type -- the interpreter returns an action trace
    (`IOAction`: `putc` / `putn` / `print`) and an `Outcome`
    (`ok` / `err` / `exit`), and nondeterministic words draw
    from an oracle stream so `exec` stays a function. Theorems
    are stated with `run` (empty queue, input, oracle, trace)
    and `Outcome.ok` / `Outcome.err` / `Outcome.exit`, not
    `exec` / `some` / `none`. `putc` / `putn` / `.` record one
    action; `exit` halts with a code (`Outcome.exit n []`) and
    short-circuits the rest of the program; `rand` pushes some
    `n` in `[0, max)` (for `max > 0`, so it needs `when 0 < max`
    and `where 0 <= n ∧ n < max` -- the only inequality `where`
    the generator proves, with witness `o % max` and the
    Int.emod lemmas; the general inequality case is Phase 3);
    `clock` pushes some `t` (witness: the oracle head `o`).
    `getc` reads one byte from the input stream and pushes it
    (EOF pushes 0): its theorem binds the input-stream head as
    the output variable and the tail as `(inp : In)`, so it is
    `run getcProg (rest) (n :: inp) [] = Outcome.ok (n :: rest)
    [] []`. The EOF case (empty input pushes 0) needs a way to
    say the input stream is empty, which the notation does not
    have yet. A defined word that inlines an IO token is refused
    -- the trace for a composed IO word is not computed yet, so
    only a bare effect on the IO primitive itself works.
  * Stack effects are written in typed order: bottom-to-top,
    top rightmost, exactly as you type the program.
    Example:  /* @effect A B C rot == C B A */
  * The rest of the stack is implied by default (preserved):
    `A dup == A A` means the rest is there underneath,
    unchanged -- you do not need to write it. `...` (or `…`)
    at the far left makes it explicit. `∅` at the far left
    means no rest on that side ("the stack is exactly this").
    A named rest `..R` at the far left (v20) names the rest
    list `r`, so an output can refer to it:
    `/* @effect depth: ..R == ..R R.length */`. The name must
    be the same on both sides when it appears on both. Since
    v37 the rest may sit anywhere in the output (`..R A == A
    ..R` emits `R ++ [A]`), and a list-valued call may be
    spliced onto it (`..R0 intRange(A,B+1)` emits
    `intRange A (B+1) ++ R0`). For loop trajectories,
    `iterates(F,N,A)` is surface sugar for
    `SpecHist2 F N.toNat A <rest>`: it takes three arguments
    (function value `F`, Int counter `N`, and Int seed `A`), with
    no spaces after commas (same convention as `intRange(A,B+1)`).
    The generator automatically applies `.toNat` to `N` and
    mechanically threads the effect's named rest (`R0` in practice)
    as the fourth argument, splicing directly without appending a
    duplicate rest.
    The output rest is preserved unless the input explicitly
    wrote `...` (or `..R`) without the output doing so -- that is a
    whole-stack word (clr, sum!): the rest goes in and does
    not come back out. So `… clr ==` and `clr == ∅` mean the
    same thing: the stack ends up exactly empty.
  * Body tokens supported: integers, nop clr dup swap drop q< q> + - * / % & depth < = > | ~ ^ << >> putc putn . exit rand clock getc,
    and calls to other words defined in the same file.
  * Shifts (v17): `<<` and `>>` are the JS BigInt shifts. A
    NEGATIVE count does NOT throw -- it reverses direction
    (`5 << -1 = 2`, `5 >> -1 = 10`), so there is no guard and
    no `when` is needed; the helpers `shl` / `shr` reverse
    instead (`shl a b = if 0 ≤ b then a * 2^b.toNat else
    a >>> (-b).toNat`; `shr` the mirror image). `>>>` is Lean's
    arithmetic shift right (Int, Nat count); `<<<` does not
    exist for Int, so `<<` is multiplication. In an output
    expression, `<<` / `>>` become `shl` / `shr`.
  * Recursive words are supported (v37): a word that reaches
    itself through the call graph is not inlined forever — the
    call boundary stays opaque as `Tok.call self_<word>` with
    `(self_<word> : Int)` and `lookup defs` hypotheses, and the
    proof composes the callee's proven effect lemma at that
    boundary. Callers reaching a recursive word work the same
    way (their `Prog` takes the callee's `self_*` params, and
    `fbm_verify` applies the callee lemma where the `Tok.call`
    peels). A directly self-recursive word needs `@by-proof`
    or `@by-induction` — `fbm_verify` alone cannot do
    induction. Mutual recursion is refused.
  * Output elements are either variables or Lean Int expressions
    in the input variables, written without spaces, e.g. `n-1`,
    `a*b`, `min(a,b)`. (Spaces separate stack elements, so an
    expression with spaces would be read as several elements.)
    Two operators mean F♭m's operators, not Lean's, and are
    translated: `%` is truncating mod (sign follows the
    dividend; Lean's `%` is Euclidean) and becomes the `tmod`
    helper, `&` is bitwise and (Lean core has no Int `&`) and
    becomes the `land` helper. `!=` becomes `≠`, `==` becomes
    `=` (Lean's `!=`/`==` are boolean, not propositions).
    Since v23 every bitwise/shift/power operation has three
    spellings — the F♭m symbol, Lean's operator, and the f()
    form — all emitting the same helper: `&` / `&&&` /
    `land(a,b)` → `land`; `|` / `|||` / `lor(a,b)` → `lor`;
    `⊕` / `^^^` / `xor(a,b)` → `xor`; `~` / `~~~` / `lnot(a)`
    → `lnot`; `<<` / `<<<` / `shl(a,b)` → `shl`; `>>` /
    `>>>` / `shr(a,b)` → `shr`; `^` / `pow(a,b)` → power.
    `and(a,b)` / `or(a,b)` are not available (Lean core's Bool
    `and`/`or` make bare `and`/`or` ambiguous). An f() call in
    a direct output takes no space after the comma
    (`land(a,b)`); in an `ensures` clause spaces are fine.
    Truncation, not floor (spelling-alignment): F♭m integer
    arithmetic truncates toward zero, so effect text writes the
    house notation `⌊x⌋₀` for toward-zero truncation — defined
    here, no reader arrives knowing it: `⌊sqrt(X)⌋₀` is the
    integer root (the exact real root, truncated toward zero).
    Bare `⌊x⌋` universally means floor toward -inf, which core
    Lean cannot represent, so it is reserved and rejected:
    always write the ₀ subscript.
    Spelling-canonical calls: one way to write each call, with
    the Lean-side helper named exactly as the effect spells it.
    `gcd(A,B)` emits `Fbm.gcd` (arity 2, checked structurally);
    `⌊sqrt(X)⌋₀` emits `⌊Fbm.sqrt X⌋₀` via the `Fbm`-scoped
    `⌊e⌋₀` notation (which elaborates to `Fbm.floor`;
    `sqrt.ffp`'s `@lean` block defines both plus the `floor_sqrt`
    bridge, and every generated file carries `open scoped Fbm`).
    `fact(N)` / `min(a,b)` keep emitting generic application.
    Arity is argument count vs the target's binder count
    (`_FBM_SPECS` in emitter.py); a mismatch is a clean
    problem. Legacy spellings are clean problems naming the
    canonical form:

    | Legacy spelling | Canonical form | Why |
    |---|---|---|
    | `isqrt(X)`, `fsqrt(X)` | `⌊sqrt(X)⌋₀` | integer root is always truncated explicitly |
    | `igcd(A,B)` | `gcd(A,B)` | spec helper is `Fbm.gcd`, spelled `gcd` |
    | `floor(E)` | `⌊E⌋₀` | the ₀ notation is the only truncation spelling |
    | bare `sqrt(X)` (outside `⌊...⌋₀`) | `⌊sqrt(X)⌋₀`, or document exact-root intent | exact-vs-truncated stays visible |
    | bare `⌊E⌋` (no ₀) | `⌊E⌋₀` | bare floor is toward -inf, reserved |

    Comparison-coercion sugar: any whole output element whose
    top-level operator is a comparison (`=`, `==`, `!=`, `<`,
    `<=`, `>`, `>=`, written without spaces) automatically
    coerces to `(if <cond> then 1 else 0)` inline in the
    postcondition, with no existential or `ensures` clause
    needed. For example, `/* @effect empty?: ..R == ..R #R=0 */`
    is sugar for `/* @effect empty?: ..R == ..R F ensures F =
    if #R = 0 then 1 else 0 */`, `/* @effect zero?: N == N=0 */`
    for `N == F ensures F = if N = 0 then 1 else 0`, and
    `/* @effect <: A B == A<B */` for `A B == F ensures F = if
    A<B then 1 else 0`. Scope limits: coercion applies ONLY to
    whole output elements whose top AST node is one of those
    seven comparisons — nested comparisons inside larger
    expressions (e.g. `(#R=0)+1`, `A<B<C`) stay in `Prop`
    position and surface as Lean type errors; logical operators
    (`∧`, `∨`, `¬`) are never coerced; `requires` / `when`
    conditions stay propositions; and the explicit `ensures` /
    `where` form continues to work unchanged.
    Quotations (v24): a quotation slot is written in brackets.
    `[..R -- ..S]` is a pointer whose body has effect
    `[..R -- ..S]`; a stack-form slot `[..R v1 .. vk -- ..S]`
    (bare output rest) emits a bound-rest body hypothesis
    `hbody : ∀ (qq0 : Stack), Spec B_body (st = vk :: ... ::
    v1 :: R ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (s' = S ∧
    q' = qq0 ∧ acts' = [] ∧ d' = defs)` — the slot's named
    rests are bound and only the queue is quantified, because a
    combinator like `slip` runs the body with the preserved
    element riding the queue (`qu = B :: qq`), which a
    `qu = qq` hypothesis does not cover. (Before 2026-12-22 the
    translation quantified over fresh input/output stacks,
    making the hypothesis unsatisfiable for every body; see
    `openspec/changes/archive/2026-12-22-quotation-body-contracts/`.) Value-form
    slots (`[A -- C]`, `[..R A B -- ..R C]`) keep their
    frame-polymorphic hypothesis. `[B]` is a plain quotation
    variable; `[a B]`
    is cons's output (a quotation built from value `a` and
    quotation `B`). A functional slot `[X -- F X]` (v37) is a
    quotation whose body maps `X :: R` to `(F X) :: X :: R`:
    the theorem binds `(F : Int → Int)` and the body's
    universally-quantified contract (so it is `apply`able,
    unlike an assumption). There is no `Val` type — the stack stays
    `List Int`, and the model gains a `userDefs` table plus a
    fuelled, defs-aware interpreter (`execQ` / `runQ`) alongside the
    ordinary `run`. `eval` and the `?` run case are conditional
    on the body (the theorem takes `lookup defs q = some body`
    and `execQ fuel body r qq ... = ok s qq` as hypotheses, with
    the queue `qq` universally quantified since v28 so the theorem
    can be used when the queue is non-empty); `cons`
    states the fresh code and the new table entry directly.
    `?` takes ONE quotation plus a flag (the runtime's `IF`):
    `..R F [..R -- ..S] == ..S requires F != 0` runs it,
    `..R F [..R -- ..S] == ..R requires F == 0` discards it.
    Short-circuit combinators state conditional evaluation
    the same split way, with no conditional-slot syntax: the
    decided arm leaves the unevaluated quotation untyped, so
    no body hypothesis is generated for a body that never
    runs, and the undecided arm carries the second
    quotation's contract. `or_else`/`and_also` in core.ff:
    `or_else: A [A -- B] Q == 1 requires B != 0` and
    `or_else: A [A -- B] [A -- C] == C requires B == 0`
    (resp. `and_also: A [A -- B] Q == 0 requires B == 0` and
    `and_also: A [A -- B] [A -- C] == C requires B != 0`).
    The decided arm admits a crashing second body exactly
    when it never runs, and an evaluate-both rewrite cannot
    prove it; a single effect typing both slots would force
    every caller to prove the second body total and would
    let the rewrite satisfy the same statement. Callers with
    an undecided first flag case-split and compose the
    matching arm, as with `branch`; the prover selects among
    sibling arms by grounding the flag binder from the body
    contract and discharging the arm's `requires`/`lookup`
    side goals, rolling a wrong arm back.
    Quotation composition (v29, Phase 6; literals v30; `?` v31; direct-simp v32; nested literal v33; general composer v34): a defined word
    whose inlined program contains `eval` gets a runQ theorem
    (execQ with a queue variable `qq`), proved by
    `execQ_append` joining the body's effect and the suffix
    after `eval`; the preamble carries `execQ_ok_mono` and
    `execQ_append` for this. Fuel is `fuel + len(prefix) +
    len(suffix) + 2`. Only one `eval`; `cons` in a defined
    word, a `where`/`when` clause (for `eval` words), more than one `eval`, and a
    literal naming a word that itself contains a literal are
    clean problems. A quotation literal (`[X]`) run by a single
    `eval` works since v30: the literal is a code variable with
    a `lookup` hypothesis, and the simulator expands it at its
    `eval`. A single `?` (cond) works since v31: the proof
    case-splits on the flag (a bare variable, or the condition
    inside a computed flag like `A > B`), the output is the
    direct `where`-substituted form, and the fuel is fixed.
    A word with one `?` and one `eval` (the `?` running a
    concrete literal, the `eval` last on a variable
    quotation) works since v32 by direct simp: inline
    everything, let `simp` reduce the program, close with
    the body's effect (the discard case needs an
    `execQ_ok_mono` lift). A word with one literal `[W]`
    where W itself contains a `?` works since v33 by
    direct simp with a trichotomy case split on the
    computed flag vs the where-clause outer condition;
    fuel is fixed (`len(outer) + len(W) + len(cond
    body)`). A word with two evals on variable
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
    behavior (the theorem is silent). `slip`, `dip`, `run`, `sip`,
    `sipd`, `dipd`, `sort2`, `choose`, `branch`, `between?`, `bi`, `bi2`, `or_else`, `and_also` now prove
    as `@effect` in core.ff (45 theorems — all non-recursive core words).
    An output expression may refer to `<name>.length` — the
    length of the named rest `..name`:
    `/* @effect depth: ..R == ..R #R */`. `#R` is shorthand for
    `R.length` (v27, Nov 21, 2026); both spellings emit
    `(R.length : Int)`. The rest list
    is bound as `(<name> : Stack)`; a `.length` base (or the
    name after `#`) must be
    that name, and `length` after a `.` is a field name, not a
    variable. The old `rest.length` spelling is dropped (v20):
    the anonymous rest has no name to write, so `rest` and
    `rest.length` are clean problems now — name the rest with
    `..R` and use `#R` (or `R.length`). Any other `.` form is rejected.
  * An effect may carry a `when` condition on its inputs
    (`requires` in the new syntax, v20 — the two spellings are
    aliases):
    `/* @effect A B % == A%B when B != 0 */`. It becomes A
    hypothesis `(hw : ...)` in the theorem (the name `hw` is
    reserved), and the proof ladder passes it to `simp`, which
    is what discharges the div-by-zero guard in the `%` step.
    `%` needs its `when`: the engine throws on division by
    zero, so the effect is only true when `b != 0`. A `when`
    may end in `else ERROR` (`/* @effect A B ^ == A^B when
    0 <= b else ERROR */`): the word fails when the condition
    does NOT hold. It desugars into two theorems (success with
    `when <cond>`, error with `when` the negated condition,
    `b < 0` from `0 <= b`), numbered `_1`/`_2` in order.
    `else` with anything but `ERROR` is not supported.
  * An effect may carry a `where` clause on its outputs
    (`ensures` in the new syntax, v20 — the two spellings are
    aliases):
    `/* @effect depth: ..R == ..R N ensures N = #R */`.
    Only equations `var = expr` are supported (the equational
    case): the variable becomes an existential (`∃ n`), the
    expression is its witness, and the theorem is
    `∃ n, (n = <expr>) ∧ exec ... = some (...)`. Several
    equations join with `∧` (`where n = b ∧ m = a`), one
    witness and one `rfl` per equation. Each witness may only
    mention the inputs (and the named rest, as `<name>.length`); a `where` cannot constrain
    an input variable (that is what `when` is for), and every
    output variable not in the inputs must be constrained by
    the `where` clause. Inequalities (e.g. isqrt's
    `r^2 <= n ∧ n < (r+1)^2`) are not supported yet -- there
    is no witness to supply, so that is the full Phase 3.

What the generator does:
  1. Parses definitions and @effect comments.
  2. For each effect, finds the program: a primitive is its own
     single token; a defined word is inlined (non-recursive only).
  3. Emits a Lean file: a fuel-free interpreter
     (recursion on the program list only, no fuel), the inlined
     program as data, and a theorem whose proof is tried as
     `rfl`, then `simp` with `run`, the program (and any `when`
     hypothesis) unfolded, then `omega` on whatever `simp`
     leaves. The ladder is `first | rfl | (simp [run, exec, step,
     <prog>, hw?{, hguard}]; try omega)`. The `try` is load-bearing:
     `simp` sometimes closes the goal outright, and a bare
     `omega` after that fails with "no goals to be solved".
     There is deliberately NO bare `simp` alternative: `first`
     takes the first tactic that does not fail, and a bare
     `simp` that leaves a goal (e.g. `n + 1 + 1 = n + 2` for a
     word computing `n+1+1` while the effect claims `n+2`)
     counts as success and shadows the `omega` alternative,
     leaving the theorem unproven. If Lean compiles it with
     no errors, that is the definite "yes". A guarded primitive
     (`%`, `^`) whose `when` is not the guard itself gets a
     `have hguard : ¬ <guard> := by omega` before the ladder
     (see GUARDS): simp cannot discharge an `if` that is the
     scrutinee of a `match` from a merely-equivalent hypothesis.
     Theorems are stated with `run` and `Outcome` (v16): the
     `run` in the simp set is what unfolds the `run` wrapper
     (without it, simp reports every argument unused and leaves
     the goal -- verified). The axioms baseline is now
     `[propext]` for every theorem (the `if` in the guarded
     steps pulls it into `exec`), with `rand` also depending
     on `Quot.sound` (from the `Int.emod` lemmas); no `sorryAx`.

Phase B emission (v34, Nov 22, 2026): defined words instead emit
a `Prog` composed with `++` over callee `Prog`s and a `Spec` /
`SpecErr` theorem proved by uniform `by fbm_verify [...]`
(`Fbm/Prover.lean`: `Spec` predicates, `Spec.*_head`
continuation lemmas, `fbm_verify` tactic). The old `run`-ladder
theorems above remain only for words touching
non-frame-polymorphic primitives (`clr`, `depth`, `.`, `getc`,
`rand`, `clock`, `exit`). Recursive words (v37) keep an opaque
`Tok.call` boundary and compose the callee's proven lemma;
self-recursive words need `@by-proof` or `@by-induction`
(below) since `fbm_verify` cannot do induction.

Generalized compositional boundary (v38): the inlining frontier is
now every ANNOTATED word, not just recursive ones — the
generalized frontier is computed once per run and every call to
an annotated callee emits a `calleeProg ... ++` reference in the
caller's `Prog` instead of flattening the callee (e.g.
`clampProg := digProg ++ maxProg lit0 ++ minProg lit1`: no `?`
at clamp's level; the `?`-prefix and literal threads of each
callee boundary are checked at the callee's own level). The
`Tok.call` path for recursive words is untouched, and
unannotated callees still inline. Last-resort conditional
splitting: when a full round makes zero progress on a `Prop`
goal whose statement carries `if`s from applied callee lemmas,
`fbm_verify` `by_cases`-splits one undecided `if` condition
(atomic per split, hypotheses named `hsplit`), then resumes the
round-robin — closer tactics (`simp_all`, `omega`, congr-closure)
get first crack at each branch. Depth cap 3 per branch: beyond
it the goal genuinely needs human tactics and fails clean as a
`needs @by-proof` problem naming the condition (prove it by
hand over the callee lemmas). The decided-check covers the
condition itself, its negation, comparison duals (`simp`
rewrites `¬(X < LO)` to `LO ≤ X` via `not_lt`, so duals are
compared too), and `Eq`/`Ne` pairs. The step fires only after
a zero-progress round, so proofs that close without it (all of
`sort2`/`between?`, `abs`, `clamp`) never observe it.

Pure-goal closers (v39, `Fbm/Prover.lean` `stepOnce`, non-`Spec`
branch, tried in order, each atomic): `rfl`, `assumption`,
`contradiction`, `intro`, conjunction-hypothesis split,
`simp_all`, `tryArithUnfold` (rewrites current-file `Eq`
theorems, e.g. `@lean` helper equations), `omega`,
congr-closure-then-`omega`, `decide`, `ac_rfl`, conjunction-goal
split, `Ne`-guard lemmas. `ac_rfl` closes
associative-commutative-ordering leaves that `omega`/`simp_all`
cannot see (`a * b = b * a` shapes, e.g. `nck`'s denominator
order — its hand `Int.mul_comm` step is gone). The
conjunction-goal split (`refine And.intro`, the goal-side twin
of the hypothesis split) and the `Ne`-guard hook fire only
after every generic closer fails: the hook `apply`s
current-file `Ne`-shaped theorems (the mirror of
`tryArithUnfold`, same discovery — e.g. an `@lean` positivity
fact like `fact_ne_zero : ∀ M, fact M ≠ 0`) to `/`/`%`
divisor-guard goals `e ≠ 0`, which `omega` can never derive
when they need induction. Recipe: state the positivity fact
once in the file's `@lean` block (hand proof, induction is
fine there), and the word's clause goes fully plain
(`fbm_verify [...]` with no `@by-proof`). Status: the hook
is landed and scratch-verified (`nck` fully plain closes over
an injected `fact_ne_zero`, full suite green), but NOT
activated — activation needs the `@lean` lemma, a second
`.ffp` edit beyond the `nck` clause, so `nck` keeps its
positivity `have`s (minus the `mul_comm` step) until that
lands. No new clause syntax was added: `@by-induction ...
using <tactic>` does not exist, and a new clause would need
generator changes — the `@lean`-theorem hook fits the
existing `tryArithUnfold` pattern instead.

Proof clauses (v37, at the tail of an `@effect`, at most one of
the four — `@by-proof`, `@by-induction`, `@by-axiom`,
`@by-shape`; `sorry`/`admit`/`axiom`/`sorryAx`/`native_decide` and kin
rejected up front, comments masked):
`@by-proof <tactic>` replaces the `fbm_verify [...]` proof
with the given tactic body — an arithmetic bridge (`have` +
`fbm_verify`), an explicit normalisation (`simp_all`) before
it, or a hand-written induction. The `fbm_verify` list must then
be written by hand; the tactic accepts it but does not use it
(`FbmVerify.run (_deps : Array Term)`), so the plain-emission
`[<word>Prog]` is what a hand list should normally repeat.
`@by-induction <pattern>` generates an induction skeleton with
`fbm_verify` discharging base and step
goals: `N - 1` (strong induction on `N.toNat`, generalising the
queue, rest, and other inputs; needs nonneg — `when 0 <= N`),
`R.length` (List induction on the rest), division countdown
(`X >> 1`, `X / 10`, single-Int-var words only), or the
explicit-measure countdown-by-2 (`countdown by 2 on <measure>`
for accumulator loops). The countdown skeletons are
explicit-motive (`have key` + `Nat.strongRecOn` over the
measure's `toNat`, no `generalizing`): `by_cases` on the guard,
a pre-built `ih_call` for the recursive arm, and a fixed per-arm
dep list — only that arm's own `branch` lemma (the dead arm's
general conclusion unifies and walks a doomed path, so it is
never listed). Countdown specs
need split-free `@lean` helpers (`ilog2_base`/`ilog2_step`
shape: base and step equations with strong side conditions for
`tryArithUnfold`); the raw `if`-unfold refires and diverges.
First users: `ilb`, `ilog`. Anything else is a clean problem.
The countdown skeleton hands each arm an explicit `fbm_verify`
list. Every arm list is syntactic rather than the call-graph
walk (measured and applied Nov 29, 2026, `tdiv-countdown` 1.1;
thin-generator 1.2 box 4 removed it from every rendering site
and 1.3 deleted the walk itself): the recursive arm is `branch`'s true arm and the base
arm its false arm, so the division skeletons emit `[<word>Prog,
branch_effect_1, ih_call, ih]` (recursive) and `[<word>Prog,
branch_effect_2]` (base). `ilog` proves 162/162 with exactly
those lists -- every other transitive callee (`ge`/`not`/`zero_`
and `choose`/`rot`/`bury`/`swapd`) is inert on both arms. The
list is inert for callee unfolding (`FbmVerify.run` unfolds no
callee from it, `Fbm/Prover.lean`), so an arm list records which
lemma that arm is expected to need; adding or omitting callee
names cannot change whether a goal closes — but the two syntactic
special cases are read by name (`branch_effect_1` /
`branch_effect_2` arm preference, `ih`), so those names are
load-bearing.
Deriving the index: `branch_effect_1` is the true arm (`hf :
F ≠ 0`, body `B1`), `branch_effect_2` the false arm (`hf : F =
0`, body `C1`), and the skeleton's `by_cases h : 10 ≤ N` always
puts recursion in the true case -- so this assumes, without
checking, a body written `[rec] [base] branch`. The by-2 skeleton
and the generic countdown fallback take `<word>Prog` plus
`hbodies`; neither has a live word today, so those arm shapes are
unexercised.
`ilb` no longer uses the Python skeleton at all (it emits as
`fbm_effect … @by-induction N >> 1`, no deps), so `ilog` is the
last live user. The earlier leave-one-out still holds as the
base-arm half: dropping `ge`/`not`/`zero_` or all of
`choose`/`rot`/`bury`/`swapd` proved the base arm, and
`fbm_verify [branch_effect_2]` alone closes it.

The dep-free *tactic* route is parked: `fbm_verify`'s no-dep path
cannot apply a branch lemma here (a branch lemma must leave a body
`Spec`, so auto-application re-unifies with its own deferred body
goal and loops), and the guard arithmetic is not the missing
piece (`simp_all` derives `N < 10`, hence the flag, from
`requires`). Four variants were measured and reverted -- see
`openspec/changes/tdiv-countdown/design.md`. A truly dep-free base
arm needs a one-shot / fixed-program discipline in
`tryAutoCallee`, a `Fbm/Prover.lean` restructuring.
The by-2 arm (deleted Python skeleton; the macro's `isShr`
branch is the live equivalent) has motive `∀ (m) (<measure> <accumulators>...) (qq),
<measure>.toNat = m → Spec ...` — measure FIRST, NO nonneg
premise (a by-2 step goes negative: `ODD = 1` recurses at
`-1`), and `ih_call := ih ((M - 2).toNat) h_lt (M - 2)`
(measure ground so it cannot misfire at the top-level goal,
accumulators free to unify from the call site; needs
file-local `sub2_toNat`). Status (Nov 27, 2026): the arm is
landed but unproven in the field — `__tail_loop` (atan core)
parks on it: motive + WF model (`tailP`/`tailQ` +
`tailP_base/step`, `tailQ_base/step` in `atan-core.ffp`'s
`@lean`) elaborate, the base arm closes in isolation, but the
recursive arm doom-loops (`iteration limit`, `Stack` goals,
unassigned `S`/`defs'` midpoint metas) in the composer over
the 3-level-nested dip quotations (the inlining the
single-word-literal rule forces; quotation-manipulating
helpers cannot take plain `@effect`s — the runQ path demands
slots). Resume path: teach the composer the nested-dip case,
or state the accumulator updates in the clause, then re-add
`@effect __tail_loop: ... @by-induction countdown by 2 on ODD`. Single-line rule: `;` separates tactics, but a
`by <tac>` block absorbs a following `;` into itself —
parenthesise it (`:= (by omega); fbm_verify ...`).
`@by-axiom "<justification>"` records the word as an assumed
lemma:
the generator emits its `Spec` statement as a Lean `axiom`
(statement-identical to the theorem it would have proven, with
a `-- ASSUMED: <justification>` comment above it) instead of a
`theorem ... := by fbm_verify`; `Prog` emission is unchanged and
callers compose over the assumed lemma by `whnf` unfolding
exactly as if it were proven (their `fbm_verify` list is their
own `Prog` only, so nothing names `<word>_effect`). The
justification is mandatory (empty `@by-axiom` is a parse
error); mixing `@by-axiom` and proven clauses on one word
is an error (the axiom and theorem would collide). Lifecycle:
admit now → prove later → delete the clause; everything
downstream recompiles unchanged when the assumption is
discharged. Audit with `grep axiom` (open assumptions in
generated Lean — Python path only) alongside `grep ASSUMED`
(TAP + generator output, both paths) and `grep by-axiom`
(macro-path assumptions: `fbm_effect ... @by-axiom` expands to
an axiom only at elaboration, so `grep axiom` alone misses the
macro path while both emission paths coexist);
open assumptions are declared debt at archive review, not done.

Standing rule (lean-effect-macro 2.1c): the `fbm_effect` macro
must never see F♭m syntax — the emitter passes pre-translated
Lean stacks, and the macro assembles exactly the Python
statement from them. Concretely: `requires` arrives as the
already-translated `cond_lean` expression, equational `where`
clauses arrive substituted into the output stacks (the emitter
mirrors `_out_stack_lean(wit)`, so no `ensures` rides the
macro declaration), and the `@by-proof` verbatim tactic then
proves exactly that statement. The proof is `M = X/10^N`: the
emitter substitutes the translated `X / 10 ^ N` witness into
the output stack before emission, so the macro never parses
`/`-vs-`//` or `^` from F♭m text — future emitter work must
preserve this boundary (translate first, emit Lean, splice
verbatim).

Naming conventions carry semantic weight across the boundary
(2.1c-vi-1 lesson, same class as the `is_recursive` trap:
`is_recursive` means the word *reaches* the recursive frontier,
not that it is self-recursive — annotated at its definition).
The emitter's code-var choice is load-bearing for the macro:
quotation/fun slots ride pre-mapped to UPPERCASE `Q` (loop-plain
`rec_fun_slots` precedent), because the macro's `termElems`
splits juxtaposed stack elements only for uppercase-led chains
— a lowercase `q B` stays one function application and mistypes.
The Python-side name (`runq_q = q`) stays for the parked Python
path; the macro path rewrites whole-word (`\bq\b`, guarding
`qq`) to `Q` everywhere (stacks + `hlookup`/`hbody`; `run`
queues the code itself as `(Q) :: qq`). A collision with an
effect variable parks the word (clean problem) rather than
renaming silently — future grammar or macro-tokenizer changes
must preserve this contract.

The same rule covers output *values* (2.1c-vi-6/vi-7 lesson,
third instance of the class): the compose outputs ride renamed
to UPPERCASE (`s`->`S1`, `t`->`T1`) for the same reason — a
lowercase `s t` stays one function application and mistypes.
Only parenthesised stack occurrences rename (the `s'` lambda
binder is untouched); a rename collision parks the word, same
as code vars. The computed-flag outputs are the fourth instance
(`b`->`B1`, `c`->`C1`, whole-word — the slot-output originals
`B`/`C` map onto the same targets so the fresh `where`
translation and the prepared body stacks converge). Rule of thumb: every stack element the macro sees
must be uppercase-led (or a rest / `C`-var); a lowercase
survivor is an emitter bug, not an inference the macro makes.

Grammar limitation (permanent, not a TODO): the macro grammar
cannot express a bare-arithmetic second output. `pred` (`N == N
N-1`) and `succ` stay on the Python path: the second output
`N-1` parses as the application `N (N-1)` ("Function expected
at N"), and parenthesizing does not help (still one
application). Lifting to a `C`-var is not a fix -- it changes
binders versus the Python inline statement, i.e. a migrated
statement with different binders is a different theorem wearing
the same TAP name, and byte-identical output is non-negotiable.
They migrate when the grammar learns bare-arithmetic outputs,
or they go with the Python path under thin-generator. If an
`@effect` with a bare-arithmetic second output fails with
"Function expected", this is why: restate with a `where`
equation or keep the word on the Python path.

`fbm_effect` syntax (lean-effect-macro 2.3): one declaration per
`@effect`, emitted by `emitter.py`, proved by bare `fbm_verify`
(no dependency list is needed -- the tactic resolves callees
itself; since thin-generator 1.2 this holds for the Python-path
emitters too, whose `fbm_verify` lists carry the word's own
`<word>Prog` only. Dep lists are inert for callee unfolding, but
not unread: `FbmVerify.run` matches two syntactic special cases by
name -- the `branch_effect_1` / `branch_effect_2` arm preference
and the `ih` dependency -- everything else in a list is ignored,
and no branch consumes the old transitive callee walk; the walk
itself is gone (thin-generator 1.3; see `@by-induction` above):

  fbm_effect <word>_effect <word>Prog [lit...]
    [requires (<cond>)] [ensures (<cond>)]
    [error | exact | io | exit] [with (<binders>...)]
    [@by-proof (<tac>) | @by-induction <pat> | @by-axiom "<just>" | @by-shape "<just>"]
    : <ins> == <outs>

`requires` and `with` binders that are manifestly unsatisfiable
(`False`-shaped, contradictory literal equalities, self-disequality,
strict self comparisons) are refused before elaboration naming the
hypothesis; a vacuous hypothesis can never count as proven.

Inputs read bottom-to-top (`A B` means B on top); `..R` / `...`
frame the rest, `∅` the empty stack, `[Q => ...]` quotation
slots (code vars ride UPPERCASE). `requires` carries the
pre-translated `cond_lean`; `where` equations arrive already
substituted into the outputs (never as `ensures`). Quotation
shapes take no proof clause except `@by-axiom`
(emitted as an axiom for per-file verification's imported
words) and no `ensures`. Examples: `drop`
(`: ... A == ...`), `clr` (`exact : ... == ∅`), `rand`
(`requires (0 < M) ensures (0 <= N ∧ N < M) io : M == N`),
`range` (`with (...) @by-proof (...) : A B == ...`). Full
grammar is the `fbmEffect` syntax in `Fbm/EffectMacro.lean`;
the boundary rules above apply (never F♭m syntax,
uppercase-led elements, bare-arithmetic outputs
unexpressible).

### Uniform pipeline and the deletion order

Emission converges on one shape per word: `Prog` in dependency
order, then `fbm_effect <word>_effect <word>Prog` proved by bare
`fbm_verify`. No proof strategy is chosen in Python and no
dependency list is built: thin-generator 1.3 deleted the
transitive-callee walk (`_transitive_words`, the
`emitted_spec`/`was_spec` bookkeeping, `rec_deps_sorted`, and
`emit(deps)`) after every rendering site stopped reading one
(1.2 boxes 1-4). Regenerating both `test:lean` inputs with the
walk gone produced byte-identical output.

"Clean problem" now means a Lean error naming the word
(`needs @by-proof`-style, tactic-raised), not a generator
refusal: a shape the repertoire cannot prove parks the theorem
red, it does not silently disappear. The Python path still
validates its own shapes first and writes a `-- no theorem
emitted` comment for a malformed effect; those are genuine
input errors, not missing proof capability.

Remaining Python shape code is retired one path at a time, each
with the same gate: regenerate both `test:lean` inputs and
require byte-identical output, then `chomp test:lean` green
(parsed-equal TAP while a deletion may legitimately add a
parked `not ok`).

| Python path | Tactic equivalent | Status |
|---|---|---|
| straight-line `_prepare_*` | `fbm_verify` head-peeling (already uniform) | delete first |
| cond / direct (`_prepare_runq_cond`, `_prepare_runq_direct`) | branch + cond backtracking | delete second |
| recursive (`_prepare_recursive` + `_emit_spec_recursive`) | seq-split + induction | delete third |
| compose / computed-flag / between | composer `ensures` (open) | delete last |
| `where`-existential | statement shape, likely macro-side | delete last |

Pins to respect. `atan_shared_abs_pair` alone keeps
`_prepare_runq_cond` alive: it is the last `?`-on-literal lib
word still consuming the Python cond tuple
(`runq_in_stack`/`runq_out_stack`/`runq_cond_binders`/
`runq_prog_app`/`spec_lit_bodies`), so migrating that word (or
retiring the builder) unblocks the whole cond router. The
`EmitCtx` flags the prepares set are still read by
`_fbm_effect_migratable` and the `_emit_fbm_effect_*` tail, so a
prepare cannot be deleted before that shared state is decoupled
(`generate-decoupling` moved the emission readers off the
prepare-computed fields, not the flags).

`@lean` blocks (v37): `/* @lean ... */` is emitted verbatim
in file order (same forbidden-token rejection, now including
`sorryAx`/`SorryAx`/`native_decide`/`ofReduceBool`/`axiomOfChoice`/
`skipKernelTC`, comments masked).

## Sidecar Lean files (ff/lib)

An `.ff` / `.ffp` file under `ff/lib` may keep its pure Lean in
a sidecar `.lean` file with the same basename beside it:
`ff/lib/math/cbrt.ffp` pairs with `ff/lib/math/cbrt.lean`. No
directive declares the pair. When a sidecar exists, the generated
header imports its module after the fixed `Fbm.*` imports; the
sidecars of flattened imported (or `.load`ed) files are imported too, in
dependency order and deduplicated. Files where neither the target
nor any flattened imported or loaded file has a sidecar generate
the same Lean as before. The sidecar writes its own
imports (typically `Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`,
plus needed Mathlib modules) and is checked as authored Lean.

- **Module naming:** repo-relative path from the repo root, `/`
to `.` and `.lean` removed: `ff/lib/math/cbrt.lean` →
`ff.lib.math.cbrt` (a component that is not a plain Lean
identifier is escaped as `«...»`). The `Ff` Lake library target
(`srcDir = ".."`, `globs = ["ff.lib.+"]`) compiles every `.lean`
file under `ff/lib`; `lake env lean` finds it in
`.lake/build/lib/lean`. Sidecars outside `ff/lib` are out of
scope. Orphan sidecars are ignored by the generator, but the glob
still compiles them, so a broken orphan fails the build loudly.
- **What goes where:** put a file's models, helper lemmas,
standalone theorems, and proof macros in its sidecar. `@lean`
blocks remain supported unchanged and may coexist with a sidecar
in the same file; moving all of a file's Lean to its sidecar is
the direction, but full migration and `@lean` removal are future
decisions. Keep shared spec definitions and mirrors in
`Fbm/Arith.lean`; sidecars may import each other directly.
- **Names and collisions:** sidecar declarations are top-level and
unnamespaced, with the same names they had in `@lean`. The model
stoplist is unchanged: a model name needs an emitter spec entry or
`FbmEff.stoplist`; a sidecar does not add stoplist entries. Two
imported sidecars (or a sidecar and an imported `@lean` block)
defining the same top-level helper name collide in the generated
file, as pasted `@lean` blocks did; share a module or use unique
names. Namespaces are a future change.
- **Safety and diagnostics:** sidecar text — including transitively
imported `ff.lib.*` Lean-only dependencies — gets the forbidden-token
check before import (`sorry` / `admit` / `axiom` / `sorryAx` /
`native_decide` and kin rejected naming
the offending sidecar file, blocking import of the parent sidecar).
Proof-macro discovery reads sidecar text with
the same recognition rule as `@lean`; a macro defined in both
`@lean` and the sidecar of one file is an error naming both
locations, and unused sidecar macros report the sidecar path and
line. A sidecar compile error fails that ff file's check with the
error attributed to the sidecar file. `check.py` builds the
imported `ff.*` sidecar modules via `lake build` before running Lean;
the build is incremental.
- **Proof macros in sidecars:** the sidecar must import
`Fbm.Prover` for `fbm_unscoped`. A proof macro body resolves its
names at the use site in the generated file, not in the sidecar:
sidecar-local `open`s do not carry into `fbm_unscoped` bodies
(qualify names such as `Fbm.log2`), and an unknown name in a body
reports at the macro invocation in the generated theorem, not at
the sidecar line. Ordinary sidecar declarations are checked
normally in the sidecar.
- **Migration recipe (per file):** create `foo.lean` beside
`foo.ff` / `foo.ffp` with its imports; move the `@lean` content
verbatim; delete the `@lean` block from the ff file without
changing word bodies or effect statements; run the single-file
check; run the gate and pins. Each file migrates independently,
and `@lean` and a sidecar may coexist during a transition.

## Checking: check.py (v21)

`emitter.py` is a pure translator — it never runs Lean. `check.py`
is the driver that does: it runs the generator, passes the output
to `lean --json`, and reports each failure against the `.ff`
statement it came from:

```sh
python3 check.py ff/lib/core/core.ff
```

It works because every theorem the generator emits carries a
`/-- word: @effect <effect> -/` doc comment above it, naming
the word and the statement as written. For each Lean error,
check.py finds the nearest theorem at or above the error's line
in the generated file and emits a TAP version 13 test for that
statement -- `not ok N - <effect text>`, with the Lean message
and goal as `#` diagnostics under it. The TAP names carry no
file:line (the word name in the effect text is unique per suite,
and `grep -rn` finds it in seconds) — but see the naming note
below: generator problems, snapshot segment names, `# ASSUMED:`
justifications, unmapped errors and sidecar errors do name files
or lines. Errors from one
theorem are grouped under its statement; generator problems
become extra `not ok` tests. Assumed axioms report as passing
tests with the assumption visible: `ok N - <effect text>` plus
a `# ASSUMED: <justification>` diagnostic (the suite stays green
while every open assumption is named). Each run also prints a
`# proven N, assumed M, primitives K` comment after its plan, so a per-file
run's conditional nature is visible at a glance (a source
`@by-axiom` word and an imported word are both assumed; paste-in
`@lean` blocks are not theorems and are not counted). TAP is the
only output (no flag, no friendly report); the chomp layer runs
one such stream per source file. Exit 0 when every emitted
theorem proves **or is admitted with its assumption named** and
the generator reported no problems — assumed words print `ok`
plus `# ASSUMED:`, and assumed > 0 does not fail the run. Exit 1
otherwise: a failing theorem, a generator problem, an unmapped
Lean error, a sorryAx (warning promoted to error, closure scan,
error-recovery taint), a missing axiom-closure record, a sealing-
debt increase above baseline, or tooling failure (Lean/Lake
missing, sidecar build, config error). Exit 2 is the usage path.
The generated Lean is kept
in a temp
file (path printed to stderr on failure) so the failing theorem
can be opened. Lean is resolved as `lean` on PATH, else
`~/.elan/bin/lean`, else `--lean PATH`.

One path, split across the chomp/Python boundary: the shell
flattens (`shell/ff-preprocess.sh --pp node`, backend selectable:
go|deno|bun|node — every file, `.ff` and `.ffp` alike, since the
preprocessor walks directive-free files as a no-op), the pipe
carries the flat text, and check.py verifies (`... | python3
check.py --stdin --prove-file <file>`, which reads the program
from stdin and forwards it via `emitter.py --stdin --prove-file`;
provenance comments use the `<stdin>` marker). TAP names the
effect text from the `/- word: @effect ... -/` doc comments: one
test per emitted theorem, `<word>: <effect>`, no file:line. Not
every diagnostic is effect-text-only — which ones name files and
lines: generator clean problems print `word (path:line)` on stderr
(plus a `-- no theorem emitted (src path:line)` comment in the
generated Lean); snapshot-segment TAP names carry the ending
snapshot's source position (`word: @snapshot N (line L)`, or
`owner:line` when boundary marks supply the file); `# ASSUMED:`
justifications name files (`imported from <path>`); unmapped Lean
errors print `(generated Lean, line N)` against the temp file whose
path goes to stderr when anything fails; sidecar errors name the
sidecar file and line; the `# sealing-debt:` line names the target
file. check.py has NO `--pp` flag and spawns no
preprocessor — an old check.py `--pp` once meant "use
preprocessor", while the shell's `--pp` selects a backend; do not
"restore compatibility" by adding one.

### Per-file verification (the source file is the unit)

The preprocessor delimits every source file's inlined content with
`/* @ff-file-begin <path> */` ... `/* @ff-file-end <path> */` marks
(ordinary block comments, so nothing downstream sees them).
`emitter.py --prove-file <file>` reads those marks and: emits Prog
definitions for every word in the flattened program, emits
`fbm_effect` proof theorems only for the words whose `@effect`
annotation sits in `<file>`, and emits every other annotated
word's effect as a Lean `axiom` with the same name, binders and
statement (`@by-axiom "imported from <path>"`; imported axioms are
emitted before the local theorems so the prover's same-file callee
lookup finds them). An annotated word with no definition, or a
prove-file with no marks, is a loud problem — nothing is dropped
silently. Primitives (`dup`, `+`, `?`, ...) need no ff definition
and are handled by their Tok programs and Spec lemmas.

The set of runs is the unit of trust. `test:lean` runs one `check`
per annotated source file — 21 of them, in the hardcoded order of
the `test:lean` run line in `lean-proof/chompfile.toml`, which
respects direct imports (`pred` before `arith` before `precision`,
callees before callers; `ff/lib/primitives.ff` runs first and
proves the primitive effects every other run assumes as its
trusted-base prelude). Every file runs even
when an earlier one fails — perl `prove` does not stop at the
first failure — so a failing file fails the whole gate (prove
exits non-zero, `ok-only` validation) but its importers still run
and their assumptions are reported, not skipped. Each annotated
word's effects are proven in its own file's run exactly once per
effect (a word with two effects proves two theorems in its run);
imported words are assumed there and proven in their own files'
runs. Each run prints
`# proven N, assumed M, primitives K` and reports each assumed word with
`# ASSUMED: <justification>`. A single-file run is CONDITIONAL: its
imported words are axioms, so it can pass while a dependency is
broken (and a failing file fails the whole gate). A cyclic
import is refused by the preprocessor itself
(`Preprocessor: import cycle: a -> b -> a`), because a cycle would
leave both sides assumed and neither proven. Single file by hand:
`chomp check -- <file>` (from lean-proof/) pipes the file the same
way, always reruns, and a failing proof fails the task; `:build`
keeps the oleans fresh.

### Sealing: per-file enforcement and contract debt

Sealed definitions (OpenSpec `sealed-definitions`): a public word's
body is sealed to its callers — same-file callers included, eval-
free shuffles included, no transparent-vocabulary exemption — and a
caller composes the callee through its `@effect` theorem instead of
peeling its tokens. Public means the name does not start with `_`
(so `--` and `++` are public). Model functions in a sidecar (non-
lemma definitions such as `nexpM`, `fact`) are sealed outside their
owning file the same way; their published helper lemmas are the
interface. Primitives, the `Spec` combinators, quotation machinery,
and Mathlib definitions are not sealed.

What may unfold normally: the word's own body in its own proof (and
a model's own defining proofs in its owning file), and same-file
private (`_`-prefixed) helpers reachable from the segment being
proved, transitively. The standing exception is recursion: a
recursive helper is composed through its effect contract or the
induction hypothesis at the recursive call, not unfolded inline. A
snapshot seals its prefix likewise: each segment gets its own
inferred allowance from that segment's calls, and the suffix starts
from the snapshot state.

There is no `@unfolding` exception clause (design D8, deferred): it
is rejected wherever it appears in an annotation, on effects and
snapshots alike. A proof that needs a sealed body is measured
contract debt, fixed in preference order by (1) a stronger `@effect`
on the callee stating the fact the caller needs, (2) a snapshot when
the missing contract is a midpoint state in the caller, (3) a helper
lemma published beside the model or word, or (4) prover improvement
when the contracts are already sufficient — recorded as a prover
gap, never by weakening an effect to make sealing pass. `@unfolding`
is revisited only if audit data after composition and migration
shows legitimate exceptions resisting all four; until then the audit
report, not a source annotation, is the debt list.

Which files enforce is recorded in `sealing.toml`, one entry per
gate file with a mode and a measured debt baseline. An
`enforced` file's default-proved theorems and snapshot segments
prove sealed under their inferred allowances — own `Prog`,
reachable same-file private helpers, direct callees' effect
theorems, declared `@ruleset` lemmas — emitted as the trailing
`allow [...]` list that switches the proof to
`fbm_verify_sealed` (candidate restriction, sealed-`Prog`
unfolding refused naming the definition, `simp only` over the
default ruleset plus allowance lemmas). Its `@by-proof` bodies,
snapshot `@by-proof` clauses, and proof macros are also
statically scanned: a direct unfolding form (`unfold`/`delta`/
`simp [NAME]`/`show`/`change`) naming a sealed definition is a
clean problem naming it. Clause theorems carry no allowance yet:
`@by-proof` enforcement is that static scan plus the measured-debt
check below over the finished proof, `@by-induction` skeletons are
not allowance-restricted, and snapshot segment obligations are
audited through the composed final theorem plus the clause scan — so
an enforced file with clause theorems rests partly on those checks,
not on sealed proving alone. Own-body unfolding is exempt in the
static scan; model definitions are not exempt, helper lemmas are
their interface. An `audit` file proves ambiently and its violations
are debt; it moves to `enforced` only when its audit is empty and
its sealed run passes.

Every run measures debt and prints one TAP diagnostic,
`# sealing-debt: <file> mode=<mode> debt=<n> baseline=<n>
leaking=<k>/<proven>`, where debt counts sealed `Prog`
traversals, non-direct callee applications, model references
beyond the statement, and static unfolding forms in the file's
own proof bodies/macros. Measured debt above the recorded
baseline is an extra failing test naming the leaking theorems,
so a debt increase is never silent; lowering a baseline in
`sealing.toml` is the reviewed record that debt fell.
`FBM_SEALING_AUDIT_OUT` names a JSONL file (appended per run)
with the per-theorem records; `sealing_audit_report.py`
aggregates a full-gate JSONL into the per-file/per-theorem
report. `FBM_SEALING_AUDIT=0` skips measurement and the debt
line says `debt=unmeasured`. Diagnostics: `FBM_SEALING_ENFORCE=1`
forces enforcement emission for the target file whatever the
config says (a leaking file then fails naming the sealed
definition it would have peeled), `=0` forces audit mode (debt
still measured and checked), and `FBM_SEALING_CONFIG` names an
alternate config (the pins use it). Sealing is proof policy,
not a kernel guarantee: the static scan is a lint over the
enumerated forms, and definitional unfolding that leaves no
constant in the proof term is invisible to the audit.

Bounded trial diagnostics (design D5 — re-running a failing sealed
proof admitting one candidate at a time to name the missing contract
fact) are not implemented: a sealed failure names the definition it
would have peeled, and the fix choice is the preference order above.
Quotation-combinator body contracts compose sealed since the
bound-rest translation above (`slip`/`dip`/`dipd`/`run`/`sip`/
`sipd`/`bi`/`bi2`/`branch`), and the short-circuit combinators
compose sealed through their split decided-arm effects
(`or_else`/`and_also`, above), with sibling arms selected by
`requires`/`lookup` discharge after grounding the flag binder
from the body contract. The remaining limit in that family is
a genuinely undecided flag: neither arm's `requires`
discharges, so the caller case-splits on the flag and composes
the matching arm in each branch. One candidate
behaviour to know: while an induction hypothesis (`ih`/`ih_call`)
is in context, `branch_effect_1`/`branch_effect_2` commit only
through the quotation-body (okBody) path, leaving the arm goals
to the main loop, which closes them with the skeleton's `ih`
dep — the strict attempt's nested verify has no `ih` dep and
strands the recursive literal body (the `!`/`__horner` timeout
shape). A computed flag (`if N > 1 then 1 else 0`) counts as
decided when the skeleton context decides its condition by
arithmetic. A public callee after own primitive tokens likewise
composes through its effect: the token prefix is split off and
closed first, grounding the midpoint, before the callee segment
composes.

`@ruleset NAME` clauses (trailing on `@effect`/`@snapshot`, after
requires/ensures/decreases, before the proof clause, any number; a
snapshot's clauses cover the segment ending at it, the effect's the
final segment) widen a proof's simplification set beyond the
measured default ruleset with a named ruleset declared beside its
lemmas in the owning file's sidecar or an `@lean` block:
`fbm_ruleset NAME [lemma, ...]`. A ruleset name resolves in exactly
one owning file; unknown names, malformed placement, and duplicate
clauses or declarations are clean problems naming the effect and
line. The declaration itself rejects unknown names, duplicates,
empty lists, definitions (list helper or equation lemmas instead),
and `Spec`-family effect theorems; lemma names are fully qualified
as written, resolving at the use site. No allowance is ever written
by hand: the emitter infers it (own `Prog`, reachable same-file
private helpers, direct callees' effect theorems, declared ruleset
lemmas) and the audit consumes the same computation.

### Admission ledger accounting

The admission ledger headline follows the private-effect policy: count and cap cover public admissions only. Private-word entries stay documentation — justification and category remain machine-checked — but they are excluded from the headline count, cap, and gate debt number; the private ledger count is reported separately, uncapped. The public headline has three numbers: public admitted, public proven-modulo, public proven-clean. Proven-modulo entries are public words whose proof composes through still-admitted callees (public or private), listed with their admission set; the set is derived from proof-term axiom dependence (`#print axioms` closure), never hand-maintained. `pins` prints `# ledger-accounting:` and enforces the public cap.

## Contract system: the new checker (emitter.py, 2026-11-30)

Effects are contracts embedded in the ff/ffp files. The Lean
prover must not make assumptions about the state of the ff lib:
Python only parses and translates; Lean checks token by token
from the definition plus callee contracts. That is the whole
tool boundary — the generator never proves anything itself, and
it never simulates the program to decide what a word does.

Gradual, opt-in: a word with no `@effect` is invisible to the
checker (skipped silently). Adding an effect opts that word in;
nothing else changes. An effect the checker cannot express is a
clean problem, not a silent skip: check.py reports it as a
`not ok` test with the reason, and the word parks with that
reason recorded (see
`openspec/changes/fbm-effects-contracts/covers-core.md` for the
parked list).

Escape hatches (explicit, auditable, in the effect itself):
`@by-proof <tactic>` — verbatim proof text, with `XProg`
tokens rewritten to the word's own `<word>Prog`; when the
stripped clause is a bare identifier naming a proof macro
defined in the same file, that macro is invoked instead
(see Proof macros below);
`@by-induction <pattern>` — the macro runs the induction
skeleton the word names; `@by-axiom` — the
statement is admitted and reported as `ok` with a `# ASSUMED:`
diagnostic naming the justification. `@by-axiom` statements are
fine: they let work continue on other lib words and come back to
the assumptions later. A word that needs a proof no escape hatch
can express ends in the terminal state `needs @by-proof` — the
checker says so and stops, it never invents a proof.

Proof macros: a long proof body lives in an `@lean` block or the
file's sidecar as a parameterless tactic macro wrapping the
verbatim body in `fbm_unscoped`:

```
/* @lean
macro "nexp_proof" : tactic => `(tactic| fbm_unscoped (
  ...proof body, plain names and all...
)) */
```

Any `@effect` in the same file (and only that file; the emitter
collects every proof macro before resolving any reference, so
position does not matter) references it with bare
`@by-proof nexp_proof`, and the generator emits the bare macro
invocation as the theorem's proof. `fbm_unscoped` (in
`Fbm/Prover.lean`) strips macro scopes from the body's
identifiers and evaluates it in the theorem's context, so
effect binders (`N`, `X`, `rest`, `qq`, `defs`), literal
names, the word's own `Prog`, and callee effect theorems
resolve by plain name exactly as emitter-pasted text used to.
That is a deliberate, single, documented hygiene bypass: a
bare tactic macro loses name hygiene for effect binders
(unresolved `X✝`-style identifiers, probe-verified
2026-12-13), and passing every name as a macro argument
would mean 45–58-parameter macros for the exp-family proofs.
One block may serve several effects. Rules: the body is an
ordinary Lean tactic sequence and its newline layout must
parse as Lean — there is no emitter collapse step to rescue
a `(by tac;` line whose continuation sits at outer indent
(`nexp_proof` is collapsed to one line for exactly this
reason); inner `by` blocks stay parenthesised and branching
stays tactic `if ... then (...) else (...)`; resolution is
at the use site, so a definition-site `open` does not carry
— qualify names (`Fbm.log2`); an unknown name fails loudly
but the error points at the macro invocation in the theorem,
not at the line inside the definition; a name that matches
no same-file proof macro stays literal tactic text (so
`@by-proof fbm_verify` and any typo'd name reach Lean
unchanged and a typo fails as an unknown tactic, not a
silent pass); defining the same proof macro twice in one
file is an emitter error naming the macro and both
definition lines, and no theorem is emitted from the
ambiguous name; a proof macro no effect references is
reported as an unused-macro problem; `sorry`/`admit`/`axiom`/
`sorryAx`/`native_decide` and kin
in a body are refused upfront by the existing `@lean`
check (comments masked). Shadowing is accepted: a proof macro named
`fbm_verify` captures `@by-proof fbm_verify` references in
its file — do not name one after a tactic. The old
`/* @proof NAME ... */` blocks are removed: a surviving one
is an emitter error pointing at the macro form. Use a proof
macro for a long or shared proof kept out of the one-line
effect; use inline `@by-proof` for short or one-off proofs;
use `@lean` helper theorems for reusable mathematics meant
for Lean, not tactic sequences. A theorem in `@lean` still
cannot hold a proof body: `@lean` blocks paste before the
`Prog` definitions, so they cannot reference program or
literal tokens or callee effect theorems — the macro body
can, because it only elaborates at the use site.

Snapshots (`@snapshot`, snapshot change): a mid-body assertion is a
local contract and proof cut point. Grammar, in fixed clause order: `/*
@snapshot <picture> [| <queue-picture>] [ensures <prop>]
[decreases <expr>] [@ruleset NAME ...] [proof clause] */`. The picture
is the existing stack notation, bottom-to-top, no `==`, no word name;
omitted rest marker means the framed rest is preserved, omitted queue
picture means the queue is preserved, `...`/`..R` names the rest and `∅`
is the exact stack, as in effects. `ensures` is canonical; `where` is
accepted as its alias through the emitter's existing normalization. A
snapshot outside a definition body, a malformed or out-of-order clause,
a snapshot name (names were removed 2026-12-20; segments are attributed by position), a witness colliding with an effect binder,
and an unbound name in the picture or `ensures` are clean problems
naming the word, file, and line.

Names already bound by the effect inputs or an earlier snapshot refer to
the same values. A primed name (`guess'`) introduces a fresh existential
witness at that snapshot, stable for the `ensures` clause and every
later segment; a new unprimed unbound name is a clean problem. The weak
form (picture only) asserts shape and order; the strong form adds
`ensures` facts later segments use as hypotheses. Prefer weak witnesses
plus relational `ensures` for values that may change; exact pictures are
for shape-critical points and break under harmless body refactors.

A body with snapshots `S1 ... Sn` under one effect is proved as `n+1`
segment obligations: effect inputs plus `requires` to `S1`, each `Si` to
`Si+1`, and `Sn` to effect outputs plus `ensures`, each in the effect's
`Spec` family, composed through `Spec.seqMid` / `SpecExact.seqMid`
(predicate midpoint carrying existential witnesses and cumulative
`ensures` facts) into the final `@effect` theorem with its statement
unchanged. Segment theorems are named `<word>_snapshot_<position>`,
the final segment `<word>_snapshot_final`. Segment
obligations use `fbm_effect` where the picture shape allows and a raw
`Spec`/`SpecExact` statement where it does not (non-preserved queue
pictures, lowercase/compound/literal picture elements, `@by-shape`
segments). A snapshot emits no runtime check and does not change the
word's compiled tokens. Words without snapshots emit exactly what they
emitted before.

Placement: a snapshot holds every time execution reaches it. Straight-
line snapshots apply on each entry, including recursive entries; arm
snapshots apply only on that path and may use the branch fact; a merge
snapshot must hold on all paths; a snapshot inside an executed quotation
applies on every evaluation. A snapshot inside a data-only quotation or
an unmodelled nested quotation is a clean problem naming the placement.
A conditional/eval unit containing arm snapshots must be isolated as its
own top-level segment by snapshots before and after it or by the effect
boundaries, otherwise the placement is a clean problem saying where to
add snapshots; the arm chain plugs into `Spec.cond_nonzero_post` /
`Spec.eval_post` as the concrete body hypothesis, and an undecided flag
splits in the generated host proof. Snapshots belong to the body: every
effect case instantiates the same segments under its own `requires`, and
a snapshot failing under one case is attributed to that case and
segment.

Proof ladder per segment: no clause is default automation (`fbm_verify`
with direct-callee effect theorems, arithmetic/rewriting closers,
snapshot facts as hypotheses) at plain-`@effect` strength. A snapshot
proof clause (`@by-proof`, `@by-induction`, `@by-axiom`,
`@by-shape`) covers the segment ending at that snapshot, with the same
payload and justification rules as on `@effect`. With snapshots present,
a proof clause on the `@effect` covers only the final segment (final-
segment rule): one obligation, one clause, no whole-word bypass;
admission taint stays precise to the admitted segment. Adding a first
snapshot to a word with an existing `@by-proof` therefore re-scopes that
proof to the final segment; it is expected to fail loudly, and EFFECT-
GUIDE.md gives the migration guidance. An admitted segment taints the
composed effect as assumed, charged once, segment named; segment
obligations are not counted as separate proven words. A `@by-shape`
segment cannot admit a new `ensures` fact at its ending snapshot; the
clean problem directs the author to `@by-axiom`.

`decreases` is allowed only in a recursive word, on a snapshot whose
following segment is exactly the recursive call (the call must be
isolated as its own segment; exactly one recursive segment per effect
case), with the measure over values bound at that snapshot. The strict-
decrease obligation is a separate generated theorem discharged by
`omega` under the effect condition, cumulative snapshot facts, and the
branch fact in an arm, feeding the existing induction skeletons. Any
other placement, or a measure the skeleton cannot consume, is a clean
problem.

Restrictions as implemented: IO snapshots are restricted with a clean
problem naming the primitive (`SpecIO` has no composition lemma and its
post does not pin leftover input/oracle); `ERROR` effect cases are
likewise restricted (no `SpecErr` segment composition); `@ruleset NAME`
clauses cover the segment ending at the snapshot (the effect's clauses
cover the final segment), and there is no snapshot `@unfolding` clause; cons-
output and list-splice picture elements are clean problems in snapshot
pictures. Failure attribution is per segment in TAP: word, effect case
where applicable, ending snapshot position, file and line,
residual goal in snapshot terms where names map back; the composed final
effect is reported as today.

Primitives-only flags: the `exact` / `io` / `exit` kind flags
exist only for primitives (`clr`, `depth`, `.`, `getc`, `rand`,
`clock`, `exit`, `putc`, `putn`, `?`, `eval`, `cons`) — the
words Interp.lean fixes — plus two shape-driven lib-word cases:
a fold-operator quotation slot (reduce!/reduce_r!) and a
whole-stack effect whose input wrote the rest without the output
doing so (sum!; the rest goes in and does not come back out, so
the statement is exact whatever the own flat tokens say). Lib
words take no flag by name, and no per-word exception: the `__closer`
Spec-theorem fallback that once routed one word around a macro
timeout was removed 2026-11-30 (it named a lib word, which is
exactly what this checker must not do), and `__closer` is
parked at source until the generic path closes it.

tdiv orientation is out of scope (Task 4.2): the checker assumes
the orientation Interp.lean's `tdiv` implements and does not
re-litigate it. The tdiv-countdown word `ilog` parks on the
Python path by design — the macro rejects the pattern and the
old induction skeleton is not rebuilt in the emitter; the fix
belongs to the countdown thread (a macro extension), not to
this change.

Real definitions (real-definitions-transcendental change, option A,
2026-12-05): an `opaque` spec name is a readable placeholder only — it
proves nothing. A real definition replaces it from textbook mathematics,
never from the ff word or its effect (math → spec → effect → word).
`Fbm.gcd` (`Nat.gcd` on magnitudes), `Fbm.sqrt`/`isqrt` (`Nat.sqrt` on
`toNat`, `floor_sqrt` bridge), and `Fbm.cbrt` (`cbrtNatAux`/`cbrtNat`
bounded search, toward-zero on `Int`, `floor_cbrt` bridge) are real; the
transcendental (`exp`, `cosh`, `sinh`, `atan`, `atanh`, `ln`, `log10`) are real definitions from Mathlib's `Real`
(`Real.exp`/`cosh`/`sinh`/`arctan`/`artanh`/`log`, `log10` by
change-of-base `Real.log x / Real.log 10`; `noncomputable`). `Fbm.floor` is `Real → Int` toward-zero, so the
`⌊...⌋₀` boundary elaboration covers the scaled effects (`⌊10^N *
exp(X)⌋₀`) with no `.ffp`/emitter change. π is the single constant
`Fbm.pi : Real := Real.pi`; effects name it bare as `pi` (emitter
`_FBM_SPECS` arity 0, e.g. `npi: N == ⌊10^N*pi⌋₀`). Halvings/quarters
use explicit nested floors (`⌊(⌊10^N*pi⌋₀)/2⌋₀`, `⌊(⌊10^N*pi⌋₀)/4⌋₀`, sign
via inline `if`); effect `/` is real division, so truncation is always
stated with `⌊...⌋₀` — the statements name `Fbm.pi` with the word's computed integer value.
The 5 π words keep `@by-axiom` (still unproven) with reasons naming
`Fbm.pi` instead of "no Lean spec".
