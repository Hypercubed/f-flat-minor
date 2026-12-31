# F♭m Lean effect writing guide

How to add a Lean-verified effect to F♭m code: what to write, where it goes, how to prove it, and how to check it. Written for users and agents adding effects to `ff/` code.

The three documents in this directory divide the work:

- `README.md` — generator overview and usage.
- `EFFECT-GUIDE.md` (this file) — the authoring how-to.
- `HELP.md` — the generator manual: exhaustive notation, scope, and internals. When this guide says "see HELP.md", the depth lives there; this guide does not restate it.

Normative requirements live in `openspec/specs/lean-effect-prover/spec.md`. This guide is practice, not specification: if the two disagree, the code and the spec win, and the guide is the bug.

## 1. What an effect is

An effect is a contract written as a comment next to a word definition. The generator (`emitter.py`) translates it into a Lean theorem about the word's program; Lean either proves the theorem or reports why not. The generator itself proves nothing and simulates nothing: Python parses and translates, Lean checks token by token from the definition plus the contracts of the words it calls.

```forth
dbl: dup + ; /* @effect dbl: N == 2*N */
```

That one line states: for every integer `N`, running `dbl` on a stack with `N` on top leaves `2*N` on top and preserves everything underneath. It becomes one Lean theorem, proved by the default tactic with no further annotation.

Rules that follow from the mechanism:

- **Opt-in, gradual.** A word with no `@effect` is invisible to the checker and skipped silently. Adding an effect opts that word in; nothing else changes.
- **One theorem per effect.** A word may carry several `@effect` comments (one per case, split by `requires`); each becomes its own theorem. See `branch` in `ff/lib/core/core.ff`, which has two effects, one for a nonzero flag and one for zero.
- **Proven vs assumed is always visible.** A proved effect reports `ok` in the TAP output. An admitted one (see the proof-clause ladder, §4) also reports `ok`, but with a `# ASSUMED: <justification>` diagnostic, and every run prints `# proven N, assumed M`. Green therefore never silently means "everything is proved"; it means "every open assumption is named".
- **Verification finds bugs in words, not just in proofs.** When an effect fails, the possibilities are: the effect is wrong, the word is wrong, or the proof needs help. Decide case by case whether to fix the word or fix the effect — both happen in practice, and a false effect that the prover refuses is the system working. The permanent `caught-false` pin (§8) exists to keep that refusal sharp: a false contract must fail with the residual goal stating the falsehood (`GOAL: B = A`).

## 2. Anatomy of an effect

```text
/* @effect <word>: <inputs> == <outputs> [requires <cond>]
           [ensures <prop>] [proof clause] */
```

- **Naming.** Prefer the `word:` prefix form (`@effect dbl: N == 2*N`). The older postfix form names the word as the last input token (`@effect A dup == A A`); it still works and is the only form needed for a bare primitive effect with no definition. The effect attaches by name, not by position: it conventionally sits after the definition's `;`, but the definition may come before or after it in the file. A primitive needs no definition at all — `/* @effect A dup == A A */` is a complete, provable annotation. The two forms are interchangeable for ordinary words — they emit identical theorems — but prefer the prefix: it names the word outside the stack picture, so the inputs are exactly the stack inputs, and it matches the `word: body ;` definition syntax. In postfix form a bare stack effect like `@effect A B == B A` misparses the last input variable as the word name (a clean "unknown word" error, but a baffling one); postfix is the original form, kept for backward compatibility.
- **Stack order.** Inputs and outputs are written in typed order, bottom-to-top, top rightmost, exactly as the word is used: `A B` means `B` is on top. Every value is an integer; there are no type annotations. Output elements are variables or spaceless expressions (`N-1`, `2*N`, `fact(N)`); spaces separate stack elements, so a spaced expression is several elements, not one.
- **The rest of the stack.** By default the rest underneath is implied and preserved: `N == 2*N` says nothing about what is below `N`, and whatever is there survives. Write `...` (or `…`) at the far left to make the rest explicit, `∅` at the far left for "the stack is exactly this", and a named rest `..R` when the effect needs to refer to the rest itself:

  ```forth
  slip: q< eval q> ; /* @effect slip: ..R [..R -- ..S] B == ..S B */
  empty?: depth zero? ; /* @effect empty?: ..R == ..R #R=0 */
  pushtop: depth 1 > [ swap [pushtop] dip ] ? ;
    /* @effect pushtop: ..R A == A ..R @by-induction R.length */
  ```

  (`ff/lib/core/core.ff`.) `#R` is shorthand for the named rest's length. If the input names a rest and the output does not, the rest is consumed — that is how whole-stack words are stated. Only one bare rest per stack pattern is expressible; words needing two (some `ff/lib/seq/seq.ffp` folds) park with `-effect` (§4) until the notation grows.
- **Quotations.** `[..R -- ..S]` is a quotation slot: a code value whose own effect is `..R` to `..S`. `[A -- C]` is shorthand with the rest inferred. Combinators are stated this way (`dip`, `bi`, `branch` in `core.ff`); the full slot grammar is in HELP.md. A stack-form slot (`[..R A -- ..S]`, bare output rest) emits a bound-rest body hypothesis: the named rests are bound and only the queue is quantified (`∀ qq0, Spec B_body (st = A :: R ∧ qu = qq0 ∧ …) (s' = S ∧ q' = qq0 ∧ …)`), because a combinator like `slip` runs the body with the preserved element riding the queue. That is the contract a frame-preserving or concrete-quotation caller supplies when composing through `sip`/`dip` sealed; value-form slots keep their frame-polymorphic hypothesis.
- **Sequence quotations.** `[..A]` is a sequence value: a quotation whose evaluation pushes the list `A` (top-first). On the output side `[..EXPR]` states a newly-created sequence quotation, where `EXPR` is a bound rest (`[..T]`, `[..R]`) or a model expression (`[..map([A -- B], ..A)]`, `[..filter([A -- B], ..A)]`, `[..reverse(..E)]`); `[A]` and `[A B]` are the singleton/pair forms. The statement existentializes the allocated code and pins its lookup in the post-state defs plus its body contract (evaluating it pushes exactly `EXPR`), and defs grows by extension rather than staying equal, so the effect must declare `+CONS` (below); without the flag the emitter rejects the sequence-slot output. Input patterns `[H ..T]` (head + tail sequence) and `[..H T]` (init sequence + last) bind `H`/`T` with the corresponding body hypothesis. `map`/`filter` models are `Fbm.mapFn`/`Fbm.filterFn` over the operator quotation body, like `reduceFn`; filter keeps an element exactly when the predicate flag is nonzero, so its output is a subsequence, not an elementwise image. Examples in `ff/lib/seq/seq.ffp`: `map`, `filter`, `reverse`, `tail`, `first`, `last`, `unit`, `pair`, `stack`.
- **Capability flags (`+CONS`).** An effect may declare capability flags immediately after the `word:` prefix, before the stack picture: `/* @effect compose: +CONS [..F -- ..S] [..S -- ..T] == [..F -- ..T] */`. Flags require the prefix form; unknown or duplicate flags are emitter errors. `+CONS` means the word may grow `defs` by quotation construction (`cons`): its postcondition is defs extension (`∃ extra, d' = defs ++ extra`) instead of defs equality (`d' = defs`), which is what an unflagged effect states. Words are never redefined and `defs` is append-only, so existing lookups never change across an extension (`lookup_ext`), and exact body contracts transport across it (`Spec.contract_ext_exact`). The flag cascades: a word whose body calls a `+CONS` word or the `cons` primitive — transitively through uneffected intermediates, quotation-literal mentions included — must declare `+CONS` on each of its effects, or the emitter reports a cascade violation and emits no theorem for it. A sequence-slot output (`[..EXPR]`, `[A]`, `[A B]`) always requires `+CONS`, as does a `@by-shape` constructed quotation output; `cons` itself requires it, `eval`/`?` reject it (evaluating an input quotation is not itself construction — quotation body contracts keep defs equality), and `+CONS` cannot combine with `ERROR`/io/exit effects. `+IO` (print/put/read/write/open/close/exit/rand/clock) and `+QUEUE` (net queue growth) are specified in the `effect-capability-flags` OpenSpec change but not yet implemented; the emitter rejects them by name.
- **Short-circuit combinators: split decided-arm effects.** A combinator that evaluates a quotation only conditionally states that with two effects, `branch`-style, not one effect with both slots typed: the decided arm (the first quotation's flag determines the result) leaves the unevaluated quotation untyped, so no body hypothesis is generated for a body that never runs, and the undecided arm carries the second quotation's contract as usual. `or_else`/`and_also` in `core.ff` are the pattern:

  ```forth
  /* @effect or_else: A [A -- B] Q == 1 requires B != 0 */
  /* @effect or_else: A [A -- B] [A -- C] == C requires B == 0 */
  /* @effect and_also: A [A -- B] Q == 0 requires B == 0 */
  /* @effect and_also: A [A -- B] [A -- C] == C requires B != 0 */
  ```

  The decided arm admits a crashing, diverging, or IO second body exactly when it never runs, and an evaluate-both rewrite cannot prove it, because its execution errors on such a body where the short-circuit definition returns the decided result — the contract states non-evaluation by absence of obligation. A single effect typing both slots states the opposite: every caller must prove the second body total even when it never runs, and the rewrite satisfies the same statement. Callers whose first flag is undecided case-split and compose the matching arm, as `branch` callers already do; the prover selects among sibling arms by grounding the flag binder from the body contract and discharging the arm's `requires`/`lookup` side goals, so a wrong arm rolls back instead of stranding contradictory goals. There is no conditional-slot syntax: the split form is the way to state conditional evaluation.
- **`ERROR`.** An effect whose whole output is `ERROR` states that the word fails; `ERROR` is never a stack value. Usually paired with `else ERROR` (§3):

  ```forth
  /* @effect /: A B == ⌊A/B⌋₀ requires B != 0 else ERROR */
  ```

  (`ff/__tests__/primitives.test.ffp`.)
- **`{notes}`.** A `{...}` note after the output is a human note: stripped before parsing, preserved in the generated doc comment, never checked. Use it for IO behaviour the contract cannot state (`{ prints N }`). A wrong note is not caught, so keep notes honest or omit them. The older plain-comment form next to many library effects (`/* x icbrt == ⌊cbrt(x)⌋₀ */`) plays the same role.
- **Reserved names.** `hw` is the `requires` hypothesis name in generated proofs; `if`/`then`/`else` are never stack variables. Do not name effect variables `hw`, `qq`, `defs`, or `rest` — the macro reserves them (§6, §10).

## 3. Stating the contract

State the strongest true contract you can prove, with the domain restriction that makes it true. An effect that is false on some input in its stated domain will not prove, and should not: fix the word, fix the statement, or narrow the domain with `requires` — in that order of preference.

### `requires` — the domain

`requires <cond>` (alias `when`) restricts the claim to inputs satisfying `<cond>`, which becomes hypothesis `hw` in the proof. Guards are load-bearing, not decoration: division and remainder need a nonzero divisor, `^` needs a nonnegative exponent, scaled functions need a nonnegative scale:

```forth
divrem: dup2 / rot swap % ;
  /* @effect divrem: A B == ⌊A/B⌋₀ A%B requires B!=0 */
n->S: 10 swap ^ ; /* @effect n->S: N == 10^N requires 0 <= N */
```

(`ff/lib/math/arith.ffp`, `ff/lib/math/precision.ffp`.) `requires <cond> else ERROR` states both halves: the word succeeds as stated when `<cond>` holds and fails when it does not. It desugars to two theorems. `else` with anything but `ERROR` is unsupported, and proof clauses cannot be combined with `else ERROR`.

A manifestly unsatisfiable `requires` — `False`-shaped, contradictory literal equalities (`1 = 2`), self-disequality (`A != A`, `A ≠ A`), or strict self comparisons (`A < A`) — is refused up front with a clean problem naming the hypothesis: a vacuous hypothesis can never count as proven, and the same check runs on hand-written `fbm_effect` `with` binders at the macro level.

Write `requires` to exclude exactly the inputs where the claim is false or meaningless — no wider (a needlessly strong `requires` weakens every caller's contract) and no narrower (the proof will refuse, correctly).

### `ensures` — pinning outputs with equations

`ensures <prop>` (alias `where`) constrains outputs that are named by a bare variable. The supported, pinning form is **equational**: `var = expr`, several joined by `∧`, where `expr` mentions only inputs (and the named rest):

```forth
clamp: dig max min ;
  /* @effect clamp: LO HI X == Y requires LO <= HI
     ensures Y = if X < LO then LO else if HI < X then HI else X */
```

(`ff/lib/math/arith.ffp`.) An equational `ensures` is not carried as a hypothesis: the emitter substitutes `expr` for `var` in the output stack, so the theorem states the output *is* that expression. That substitution is what "pinning" means, and it only happens when the variable occurs as an exact output element. An equation for a variable that does not occur as an output element pins nothing.

> **Non-equational `ensures` (existential output binding).** For non-oracle `Spec` / `SpecExact` words (not `error`, `exit`, `getc`, `clock`, or `rand`), a fresh bare output variable referenced in `ensures` is existentially bound inside the postcondition instead of universally quantified:
>
> ```forth
> /* @effect nexp: N X == Y requires 0 <= N
>    ensures |Y - ⌊10^N * exp(X)⌋₀| <= 1 @by-proof nexp_proof */
> ```
>
> In `EffectMacro.lean`, a bare output identifier `Y` is existentially bound (`Exists (fun (Y : Int) => ... ∧ <ensures>)`) only when it is not on the input side, not in `requires`, not referenced in a `with` binder type, not a rest/`with`/stoplist name, and actually referenced in `ensures`. Otherwise it remains universally quantified — for example, a bare output omitted from `ensures`, or a variable that also appears in `requires` or a `with` binder type. Compound output expressions are not existentially bound. `nexp` in `ff/lib/math/exp.ffp` uses this form to state that its returned value is within 1 ulp of `⌊10^N * exp(X)⌋₀`, discharging the bound via the `@lean` theorem `nexp_off_by_one`.
>
> When `ensures` is not equational (including mixed equation + inequality clauses), the emitter skips output substitution and first tries translating the clause as FF expression syntax (so `%` means truncating `tmod` while `/` is real division: truncation must be stated explicitly with `⌊...⌋₀`, and an unfloored `/` is rejected instead of silently truncating); only if translation fails with `ExprError` does it pass the text verbatim as a raw Lean term. (Callers using `Spec.call_head` / `Spec.seq` cannot automatically compose past an existential postcondition yet, and the `rand`/`getc` range `ensures` remain special-cased oracle forms.)

Comparison outputs have sugar: a whole output element that is a top-level comparison coerces to 1/0, so `zero?: N == N=0` and the explicit `N == F ensures F = if N = 0 then 1 else 0` are the same contract — the `sugar-explicit` pin (§8) keeps them identical. Prefer whichever reads better; do not nest the comparison inside a larger expression and expect coercion.

`ensures` cannot constrain an input variable; that is what `requires` is for. Clause order is canonical: `requires` before `ensures`.

### Model functions — naming the true value

Effects state values in terms of model functions: `fact(N)`, `gcd(A,B)`, `⌊10^N * exp(X)⌋₀`, `⌊cbrt(X)⌋₀`, `⌊10^N*pi⌋₀`. Two mechanisms make a name a model function rather than a stack variable, and a name that is neither is silently read as a universally quantified integer variable — which usually makes the statement false or meaningless:

1. **Emitter-known spec names.** `gcd`, `sqrt`, `exp`, `cosh`, `sinh`, `atan`, `atanh`, `ln`, `log10`, `log2`, `cbrt`, and bare `pi` are translated by the emitter to their `Fbm.*` definitions in `lean-proof/Fbm/Arith.lean` (real definitions from Mathlib's `Real`, never derived from the ff word: math → spec → effect → word).
2. **Stoplisted `@lean` definitions.** A model defined in the file's `@lean` block (`fact` in `ff/lib/math/num.ffp`, `hornerP`/`hornerQ` in `exp.ffp`) works because its name is in the macro's stoplist (`FbmEff.stoplist` in `lean-proof/Fbm/EffectMacro.lean`), so the macro does not bind it as an integer variable. A *new* model function needs one of these two routes: an emitter spec entry, or a stoplist entry. Defining it in `@lean` alone is not enough.

`⌊e⌋₀` is truncation toward zero (`Fbm.floor`), matching F♭m truncating division results — not `Int.floor`. The `₀` is mandatory; bare `⌊e⌋` is rejected with a diagnostic. Scaled effects state the truncation of the real scaled value: `⌊10^N * exp(X)⌋₀` is the integer a caller divides by `10^N` to recover `exp(X)` to `N` places, which is why the exact floor, not an approximation of it, is the contract.

In effect expressions `/` always means real/rational division: the emitter coerces the integer operands to `Real`, so `atan(U/V)` is the arctangent of the real ratio. Truncation is stated explicitly with `⌊...⌋₀`; there is no context-sensitive integer division and no integer-division spelling. Outside a floor term a bare `/` expression is a real value, and an integer output must floor it — the emitter rejects unfloored real outputs with a clear error instead of silently truncating. `divrem` above shows the spelling: `⌊A/B⌋₀` for the quotient, `A%B` for the matching truncating remainder.


## 4. The proof-clause ladder

Try the rungs in order. Each rung down is a weaker claim about what has been checked, and the justification text is part of the contract: it is what a reader (and the TAP output) sees. At most one proof clause per effect. The tokens `sorry`, `admit`, `axiom`, `sorryAx`, `SorryAx`, `native_decide`, `ofReduceBool`, `axiomOfChoice`, and `skipKernelTC` are rejected up front in every clause body and justification — code and strings (comments are masked before the scan, so a token in a comment is inert and ignored), and including the word "axiom" in a justification sentence. Write justifications without them. Lean sorry warnings ("declaration uses `sorry`") are treated as errors by check.py, and every emitted declaration gets an axiom-closure check (`sorryAx` in the closure — including Lean error-recovery repairs — fails exactly that declaration, composed effects included).

1. **No clause (default).** The theorem is proved by bare `fbm_verify`, which resolves callee contracts itself; no dependency list is written or needed. Most effects live here, including conditional and quotation-composing words. Always try this first: add the effect, run the single-file check (§8), and only reach for a clause when the default fails.
2. **`@by-induction <pattern>`.** For a self-recursive word whose recursion matches a skeleton. The patterns are literal triggers, matched as text:
   - `N - 1` — countdown; strong induction on `N.toNat`. The countdown variable must be named `N` for the trigger to fire, inputs must be plain variables, and a `requires` must be present from which `0 <= N` follows.
   - `N >> 1` and `⌊N/10⌋₀` — division countdowns; single-integer-variable words only, `requires` present.
   - `R.length` — list induction on the named rest (the rest must be named, and not literally `rest`).

   ```forth
   !: dup [ dup -- ! * ] [ drop 1 ] branch ;
     /* @effect !: N == fact(N) requires 0 <= N @by-induction N - 1 */
   ilb: dup 1 > [ 1 >> ilb ++ ] [ drop 0 ] branch ;
     /* @effect ilb: N == ⌊log2(N)⌋₀ requires 0 <= N @by-induction N >> 1 */
   ```

   (`ff/lib/math/num.ffp`, `ff/lib/math/log.ffp`.) The skeleton discharges base and step with `fbm_verify`; what it needs from you is a statement shaped for induction (determinate outputs — no bare output variables, since `@by-induction` takes no `ensures`; equational `ensures` are substituted before the macro and are fine) and, for division countdowns, split-free base/step helper lemmas in `@lean` (§5). An unrecognized pattern is a clean error naming the expected list. Quotation slots and `ERROR` effects cannot use `@by-induction`.
3. **`@by-proof <tactic>` / `@by-proof NAME`.** Your tactic body replaces the default proof: an arithmetic bridge (`have` facts, then `fbm_verify`), a normalization step, or a hand-written induction when no skeleton fits. §6 is the writing rules; long bodies go in a proof macro (§5, §6). A self-recursive word that no skeleton fits needs this rung (or admission): `fbm_verify` alone cannot induct.
4. **`@by-axiom "<justification>"`.** The statement is admitted as a Lean axiom, statement-identical to the theorem it would have been; callers compose over it exactly as if it were proven, and discharging it later recompiles downstream unchanged. `@by-axiom` is the only full-statement admission spelling; the legacy admission spelling is eliminated — the generator rejects it with a clean error naming `@by-axiom`. Every admission is capped by the admission ledger (`lean-proof/admissions.json`, one entry per admitted effect: word, clause, justification, effect text, category, refs): the pins task fails loudly on an admission without a ledger entry, a stale entry, a justification drift between source and ledger, a false spec-absence claim, or a category whose machine check fails — new admissions are entered in the ledger with a machine-checkable justification before they can pass. Ledger accounting matches the private-effect policy: the headline ledger count and cap cover public admissions only. Private-word entries remain documentation — their justification and category stay machine-checked — but they are excluded from the headline count, cap, and gate debt number, and the private ledger count is reported separately, uncapped. The public headline has three numbers: public admitted, public proven-modulo, public proven-clean. Proven-modulo entries are public words whose proof composes through still-admitted callees (public or private), listed with their admission set; the set is derived from proof-term axiom dependence (`#print axioms` closure), never hand-maintained. `pins` prints the headline as `# ledger-accounting:` and caps public admissions at 34.
This rung is honest when the statement is believed true and the proof is genuinely out of reach today — a missing Mathlib bound, an induction pattern the skeletons do not cover, an unproven callee — and the justification says which. Examples: `npi` (exact floor via Machin computation unproven), `gcd`/`__t` (remainder-decrease needs well-founded induction), `ack` (no Lean spec). It is not honest as a way to silence a failing proof you have not diagnosed.
5. **`@by-shape "<justification>"`.** Shape-only admission: the statement keeps only the stack shape — no `requires`, no `ensures`, quotations opaque. Use it when even the full statement cannot be expressed or elaborated (nested cons output, an oracle primitive inlined in a defined word), not merely when the proof is hard; if the full statement *can* be stated, `@by-axiom` records more. Note that source `requires`/`ensures` on a `@by-shape` effect are dropped from the statement, so write the effect as shape-only to avoid implying otherwise.
6. **`-effect` (parked).** Writing `-effect` instead of `@effect` parks the statement: the generator skips it, and the comment records the intended contract and why it cannot be stated yet, conventionally with `(PARKED: …)`. Most current parks are `ff/lib/seq/seq.ffp` folds needing a second bare rest. A park is a recorded debt, not a proof status: it contributes no theorem and no assumption, and callers get no contract from it.

**No silent parks.** Every admitted or parked word records why, in the effect itself, naming the blocker precisely enough that a later reader can tell when it lifts ("callee `X` unproven", "needs well-founded induction beyond `N - 1`/`R.length` patterns"). Mixing admitted and proven clauses across one word's several effects is an error. Audit the debt with `grep -rn "by-axiom\|by-shape\|-effect" ff/lib` and the `# ASSUMED:` lines in gate output. A word whose proof no rung can express ends in the terminal diagnostic `needs @by-proof`: the checker names the word and stops; it never invents a proof, and neither should you — record the park instead.

### Private-effect policy

Four rules govern private (`_`/`__`) words and admissions.

1. **Every definition states an `@effect`, always written and always elaborated.** The contract is documentation and the composition interface; a private word's clause is no exception, and private is not a reason to leave a definition unannotated.
2. **Proving a private word's effect is optional and downstream-driven.** Discharge it only when shown to help a downstream public definition; otherwise admit it honestly on rung 4. A private admission with no public consumer stands as documentation, ledger-accounted, and is not debt that demands proof effort for its own sake. Private-word ledger entries are documentation, not headline debt: they stay machine-checked but are excluded from the headline admission count, cap, and gate debt number, and their count is reported separately, uncapped.
3. **One full-statement admission spelling.** `@by-axiom "<justification>"` is the only full-statement admission spelling; the legacy spelling is eliminated and rejected with a clean error naming `@by-axiom`. `@by-shape "<justification>"` is preserved as a distinct admission, not an alias for `@by-axiom`: shape-only statement, `requires`/`ensures` dropped, quotations opaque (rung 5). Never respell a shape-only case into `@by-axiom` to keep constraints that cannot be elaborated.
4. **Public words must not silently rest on private admissions.** Dependence on a private admission is either proven away or labeled on the public word itself; composing through an admitted private helper's contract is never a silent pass.

### Snapshots: mid-body assertions (`@snapshot`)

A snapshot is a local contract inside a word body: it states the stack (and optionally queue and facts) at that point, splits the body into segments, and each segment is proved from the previous snapshot state to the next, composing to the unchanged final `@effect`. The suffix proof starts from the snapshot state and cannot look back through the prefix, so a snapshot does inside a word what an `@effect` does at a word boundary: it pins the midpoint, names intermediate values, carries invariants and branch facts, and localizes failure to one segment.

```forth
range:
  over - /* @snapshot A K' ensures K' = B - A ∧ A + K'.toNat = B ∧ 0 <= K' */
  [succ] seq ; /* @effect range: A B == intRange(A,B+1) when 0 <= B - A @by-proof fbm_verify [seq_effect, succ_effect] */
```

(`ff/lib/core/core.ff`.) Grammar, in fixed clause order: `/* @snapshot <picture> [| <queue-picture>] [ensures <prop>] [decreases <expr>] [proof clause] */`. The picture is the existing stack notation, bottom-to-top, with no `==` and no word name; an omitted rest marker means the framed rest is preserved, an omitted queue picture means the queue is preserved, and `...`/`..R`/`∅` keep their effect meanings. `ensures` is canonical (`where` is accepted as its alias). Out-of-order or malformed clauses, a snapshot name, and unbound names are clean problems naming the word, file, and line. A snapshot outside a definition body is a clean problem (top-level assertions are a different change). Style: snapshots and effects go at the end of a line, never inline with more body tokens after them on the same line; break the definition across lines as needed.

**Weak and strong form, witness naming.** The weak form is the picture alone: shape and order. A primed name in the picture (`K'`) introduces a fresh existential witness at that snapshot; it becomes a stable named value for the `ensures` clause and every later segment. Names already bound by the effect inputs or an earlier snapshot refer to the same values; a new unprimed unbound name is a clean problem, because silently quantifying it would hide typos. The strong form adds `ensures` facts over bound and witness values (`ensures K' = B - A ∧ 0 <= K'`), which later segments use as hypotheses. Prefer weak witnesses plus relational `ensures` for values that may change under refactoring; reserve exact pictures (every intermediate value pinned, literals included) for shape-critical points, because they break under harmless body edits. Snapshots are unnamed (naming was removed 2026-12-20; the benefit was judged too thin): TAP failure attribution prints the segment position and source line.

**Placement.** A snapshot means "every time execution reaches this point, the state satisfies the assertion". On the straight-line body it applies on each entry, including recursive entries. Inside a conditional arm it applies only on that path and its segment may use the branch fact; a snapshot after the merge must hold on all paths. Inside a quotation the enclosing segment executes, it applies on every evaluation; inside a quotation only constructed as data, or a nested quotation whose execution is not modelled, it is a clean problem naming the placement. A conditional/eval unit containing arm snapshots must be isolated as its own segment by snapshots before and after it (or the effect boundaries); the clean problem tells you where to add them. Snapshots belong to the body, so every effect case instantiates the same segments under its own `requires`; a case-specific assertion goes inside the branch that distinguishes the cases.

**Per-segment proof ladder and the final-segment rule.** Each segment independently takes the ladder of §4: no clause means default automation at plain-`@effect` strength with snapshot facts as hypotheses; a proof clause on a snapshot (`@by-proof`, `@by-induction`, `@by-axiom`, `@by-shape`, same payload and justification rules as on `@effect`) covers the segment ending at that snapshot. When snapshots are present, a proof clause on the `@effect` covers **only the final segment** — one obligation, one clause, no whole-word bypass that ignores the cut points. Words without snapshots keep whole-word clause meaning. The migration hazard follows: adding a first snapshot to a word with an existing `@by-proof` silently re-scopes that proof from whole-body to final-segment. It is expected to fail loudly (the proof was written against the full body and will not close the smaller goal, or earlier segments surface their own failures), and the fix is to move the clause to the segment that needs it, shrink it to the final segment as `range` does, or remove the snapshots. An admitted segment taints the composed effect as assumed, charged once, with the segment identified in the report; `@by-axiom` on the `@effect` admits only the final segment while earlier segments still prove. A `@by-shape` segment cannot admit a new `ensures` fact at its ending snapshot; use `@by-axiom` for the whole segment contract.

**`decreases`.** Allowed only in a recursive word, on a snapshot whose following segment is exactly the recursive call, naming a measure over values bound at that snapshot. The generated obligation shows the measure strictly decreases at the call under the snapshot facts (and branch fact, in an arm), feeding the existing induction skeletons; exactly one recursive segment per effect case is supported. Any other placement is a clean problem. `decreases` is not a general assertion: it exists to feed induction, not as decoration.

**Restrictions as implemented.** A snapshot in a word using an IO primitive is a clean problem naming the primitive (`SpecIO` has no segment composition lemma yet), and snapshots under an `ERROR` effect case are likewise restricted. `@ruleset NAME` clauses on a snapshot cover the segment ending at that snapshot, and the effect's clauses cover the final segment (see Sealed definitions below); there is no snapshot `@unfolding` clause. Cons-output and list-splice picture elements are clean problems in snapshot pictures. Unsupported placements and facts fail loudly with the placement named rather than weakening silently.

**Failure attribution.** TAP reports each segment against its ending snapshot (position, file and line), the final segment and composed effect as today. A wrong snapshot localizes the bug to the segment before it; a correct snapshot with a failing suffix localizes it after. Segment obligations are not counted as separate proven words in the per-file totals; the detailed report lists segment outcomes so totals stay reconcilable.

**When to prefer a snapshot.** Reach for a snapshot when the midpoint state is the missing contract: a wrapper that needs its callee's precondition established (`0 X` before `ncosh`), a span/count fact the suffix arithmetic needs, a loop invariant, a branch-specific fact, or a long body whose failure currently localizes nowhere. Prefer a helper word when the segment is reusable or deserves its own public contract; prefer a stronger effect when the fact belongs in the word's interface for callers. A snapshot is proof-only: it emits no runtime check and does not change the word's tokens. If a pilot conversion merely relocates the same hand proof into a segment at the same size, that is a finding against default automation strength, not a success — record it and strengthen automation or choose a better cut point.

### Sealed definitions: composing callees through their contracts

An `@effect` is not only a statement to prove; it is the interface callers compose through. A public word's body is sealed to its callers: a caller proof composes the callee through its effect theorem instead of peeling the callee's tokens, and this holds for same-file callers and for eval-free shuffles (`swap`, `over`, `rot`, `bury`, and their kin) — there is no transparent-vocabulary exemption, because shuffle effects are exact and composition handles them. Public means the name does not start with `_` (so `--` and `++` are public). Model functions defined in a sidecar (a non-lemma definition such as `nexpM` or `fact`) are likewise sealed outside their owning file; their published helper lemmas are the interface other proofs compose through. Primitives, the `Spec` combinators, quotation machinery, and Mathlib definitions are not sealed: they are the trusted vocabulary proofs are built from.

What may unfold normally: the word's own body in its own proof, and same-file private (`_`-prefixed) helpers reachable from the segment being proved, transitively — private helpers are disposable implementation detail, not API. The standing exception is recursion: a recursive helper is composed through its effect contract or the induction hypothesis at the recursive call, not unfolded inline. A snapshot seals its prefix the same way: each segment gets its own inferred allowance from that segment's calls, and the suffix starts from the snapshot state.

You never write the allowance. The emitter infers it per theorem and per snapshot segment — own `Prog`, reachable same-file private helpers, direct callees' effect theorems (including callees reached inside unfolded private helpers and quotation literals, and imported effect axioms in per-file runs), plus declared ruleset lemmas — and no hand-maintained dependency list is needed or wanted. The one annotation beyond inference is `@ruleset NAME`, for simplification lemmas beyond the measured default ruleset: clauses sit trailing on the `@effect` or `@snapshot`, after `requires`/`ensures`/`decreases` and before the proof clause, any number per effect or snapshot, and a snapshot's clauses cover the segment ending at it while the effect's cover the final segment. The ruleset itself is declared beside its lemmas, in the owning file's sidecar or an `@lean` block:

```lean
theorem cube_eq (n : Int) : n * (n * n) = n ^ 3 := by ring
fbm_ruleset cube_rules [cube_eq]
```

```forth
cubew: dup dup * * ; /* @effect cubew: N == M ensures M = N ^ 3 @ruleset cube_rules */
```

A ruleset name resolves in exactly one owning file; unknown names, malformed placement, and duplicate clauses or declarations are clean problems naming the effect and line. The `fbm_ruleset` declaration rejects unknown names, duplicates, empty lists, definitions (list helper or equation lemmas instead — a definition would read as may-unfold, not simplify), and `Spec`-family effect theorems (candidates come from direct calls, never a ruleset). Lemma names are fully qualified as written, because they resolve at the use site in the generated file. Prefer a named ruleset beside file-local lemmas over widening ambient `@[simp]`: the declaration records exactly which proofs rewrite with those lemmas.

When a proof needs a sealed body, fix it in this preference order: (1) a stronger `@effect` on the callee, stating the fact the caller actually needs (an output bound in `ensures`, a pinned value, a narrower `requires`); (2) a snapshot, when the missing contract is a midpoint state inside the caller rather than the callee's interface; (3) a helper lemma beside the model or word, published as its interface; (4) prover improvement, when the contracts are already sufficient and automation is the gap — record that finding rather than weakening an effect to make sealing pass. There is no `@unfolding` exception clause: it is deferred (design D8) and rejected wherever it appears in an annotation, because measured leakage was mostly prover strategy, and an exception declared now would mostly declare away automation shortcomings. It is revisited only if, after composition and migration, audit data shows legitimate exceptions that resist effect-strengthening, snapshots, and helper lemmas.

Which files enforce is recorded in `lean-proof/sealing.toml`, one entry per gate file with a mode and a measured debt baseline; that file, not this guide, is the current record. In an `enforced` file, default-proved theorems and snapshot segments prove sealed under their inferred allowances — candidate callees restricted to the allowance, sealed-`Prog` unfolding refused with a message naming the definition, simplification by `simp only` over the default ruleset plus allowance lemmas — and `@by-proof` bodies, snapshot `@by-proof` clauses, and proof macros are statically scanned, so a direct unfolding form (`unfold NAME`, `delta NAME`, `simp [NAME]`, `simp only [NAME]`, `show`/`change` through `NAME`) naming a sealed definition is a clean problem naming it, with own-body unfolding exempt and model definitions not exempt. In an `audit` file, proofs run ambiently and every violation — sealed `Prog` traversals, non-direct callee applications, model references beyond the statement, static unfolding forms in the file's own proof bodies and macros — is measured contract debt. Every run prints `# sealing-debt: <file> mode=<mode> debt=<n> baseline=<n> leaking=<k>/<proven>`; measured debt above the recorded baseline is an extra failing test naming the leaking theorems, so a debt increase is never silent, and lowering a baseline in `sealing.toml` is the reviewed record that debt fell. A file moves to `enforced` only when its audit is empty and its sealed run passes; there is no declared-exception shortcut around that wait.

Two limits to state plainly. Sealing is proof policy, not a kernel guarantee: Lean's kernel checks definitional equality regardless of tactic policy, the `@by-proof` scan is a lint over the enumerated forms, and unfolding that leaves no constant in the proof term is invisible to the audit — the goal is measured debt and a default that does not leak, not an unbreakable wall. And clause theorems carry no allowance yet: `@by-proof` enforcement is the static scan plus the measured-debt check over the finished proof, `@by-induction` skeletons are not allowance-restricted, and snapshot segment obligations are audited per segment through the composed final theorem (a segment naming a sealed `Prog` without applying its effect is debt, even if a sibling segment composes it) plus the clause scan, so an enforced file with clause theorems rests partly on those checks rather than on sealed proving alone.

Known blockers, so a failure there reads as a known gap rather than a mistake in your effect: a caller whose flag is genuinely undecided cannot compose a split-arm combinator (`branch`, `or_else`, `and_also`) sealed in one step — neither arm's `requires` discharges, so the caller case-splits on the flag and composes the matching arm in each branch; the quotation combinators themselves (`slip`/`dip`/`sip`/`bi`/`bi2`/`branch`/`or_else`/`and_also`) compose sealed since the bound-rest body-hypothesis translation and the split decided-arm effects, with sibling arms selected by `requires`/`lookup` discharge after grounding the flag binder from the body contract. Candidate behaviour to know: inside induction skeletons (`ih`/`ih_call` in context) `branch_effect_1`/`branch_effect_2` commit only through the quotation-body path, leaving the arm goals to the main loop's `ih` dep, because the strict attempt's nested verify has no `ih` dep and strands the recursive literal body; a computed flag (`if N > 1 then 1 else 0`) is decided when the skeleton context decides its condition by arithmetic, and a public callee after own primitive tokens composes through its effect after the token prefix is split off and closed, grounding the midpoint. Bounded trial diagnostics — re-running a failing sealed proof admitting one candidate at a time to name the missing contract fact — are designed (design D5) but not implemented, so a sealed failure today names the definition it would have peeled and leaves the fix choice to the preference order above. Depth: HELP.md, "Sealing: per-file enforcement and contract debt", and `openspec/changes/sealed-definitions/design.md`.

## 5. Organizing a file

Verification is per file (§8, §10): a file's own words are proven in its run, imported words' effects are admitted there and proven in their own files' runs. Organize so each file's contracts stand on their callees':

- **Callees before callers, helpers before users.** Within a file, define and annotate helper words before the words that call them. The prover auto-applies callee contracts it can see in the generated file, and a caller whose callee has no effect has no contract to compose through, so an ambient proof peels through the callee's body and records sealing debt (below) — possible for straight-line code, fragile for anything else, and not available at all in an enforced file. Annotating the helper is usually the fix, not a bigger proof.
- **`@lean` blocks hold pure Lean.** `/* @lean ... */` is pasted verbatim into the generated file (same forbidden tokens rejected). For a migrated file, the same material lives in its sidecar (`foo.lean` beside `foo.ffp`; see the sidecar subsection below). Put model definitions, helper lemmas, and standalone theorems there: `fact` and its step lemma in `num.ffp`, the cube-root bounds in `cbrt.ffp`, the Taylor error bound in `exp.ffp`. Two constraints follow from emission ordering (§10): `@lean` is pasted *before* the program definitions, so it cannot reference generated `*Prog` definitions or `*_effect` theorems — pure math only; and generated Lean has no cross-file theorem reuse, so a helper needed by two files is either duplicated, moved to `Fbm/Arith.lean` (shared spec definitions and mirrors live there; single-file helpers do not), or the files are restructured. Duplication is the fragile option: `@lean` is pasted verbatim with no deduplication, so the same helper name defined in two files collides as soon as a third file imports both — shared helpers belong in `Arith.lean`, which is exactly why the floor-log helpers moved there. Countdown skeletons want split-free base/step equations in `@lean` (the `floor_log2_base`/`floor_log2_step` shape in Arith): raw `if`-unfoldings refire in the closer and diverge. `@[simp]` helper lemmas are picked up by the closer's `simp_all`; plain equation lemmas in the same file are collected for rewriting. Imported `ff.lib.*` sidecar declarations and plain equality theorems are collected through `localHelperConstants` / `localEqThms` (and `localNeThms` / `localSpecThms`), whereas other imported Lean modules are visible to neither mechanism unless `@[simp]`.
- **Proof macros hold long tactic bodies.** When a `@by-proof` body outgrows the effect line, move it to a proof macro in an `@lean` block and reference it by name (§6). One macro may serve several effects in the same file. Proof macros do not compose: shared sub-proofs are `@lean` helper lemmas, not nested macros.
- **Internal words.** `_`-prefixed helpers are disposable: they exist to serve the public words, their contracts may be as strong and specific as the caller needs (pin the final iterate, add the invariant to `requires`), and they may be restructured freely when a proof demands it. The public word's effect is the stable contract; spend the proof effort there. A helper whose contract has no clean statement may carry no effect at all if its only callers are admitted anyway — record why in a comment so the absence reads as a decision rather than an oversight.
- **Keep the effect with the definition.** The annotation sits after the definition's `;` (with `.inline`/`.unsafe` markers where the definition carries them). Attachment is by name, so this is convention, not mechanism — but it is the convention every reader and grep relies on.

### Sidecar Lean files (`foo.lean` beside `foo.ff` / `foo.ffp`)

A file under `ff/lib` may keep its pure Lean in a sidecar file with the same basename in the same directory: `ff/lib/math/cbrt.ffp` pairs with `ff/lib/math/cbrt.lean`. There is no directive in the ff file; the pairing is by name and directory only. The generator emits `import ff.lib.math.cbrt` in the generated header after the fixed `Fbm.*` imports, and also imports the sidecars of flattened imported files, in dependency order and deduplicated. The sidecar writes its own imports (typically `Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`, and whatever Mathlib modules it needs) and is checked as authored Lean.

**Module naming:** the module is the repo-relative path from the repo root, with `/` changed to `.` and `.lean` removed: `ff/lib/math/cbrt.lean` → `ff.lib.math.cbrt`. A path component that is not a plain Lean identifier is escaped as `«...»`. The `Ff` Lake library target (`srcDir = ".."`, `globs = ["ff.lib.+"]`) compiles every `.lean` under `ff/lib`; `lake env lean` resolves them from `.lake/build/lib/lean`. Sidecars outside `ff/lib` are out of scope. An orphan sidecar (no paired ff file) is ignored by the generator, but the glob still compiles it, so a broken orphan fails the build loudly.

**What goes where:** use a sidecar for a file's models, helper lemmas, standalone theorems, and proof macros. `@lean` blocks remain supported unchanged and may coexist with a sidecar in one file (for example during migration), but moving the file's Lean to the sidecar is preferred. Keep shared spec definitions and mirrors in `Fbm/Arith.lean` under the existing rule; sidecars can import each other or a shared sidecar module directly. Sidecar declarations are top-level and unnamespaced with the same names they had in `@lean`. Model names still need the emitter spec table or `FbmEff.stoplist`; a sidecar does not add stoplist entries. The known top-level collision rule is unchanged: if two imported sidecars (or a sidecar and an imported `@lean` block) define the same helper name, the generated file sees a duplicate declaration. Namespaces are a future remedy; name helpers uniquely or share one sidecar module.

**Checks and proof macros:** sidecar text gets the forbidden-token check before import (`sorry`, `admit`, `axiom`, `sorryAx`, `native_decide` and kin rejected naming the sidecar file; comments masked). Proof-macro discovery scans sidecar text with the same rule as `@lean`: a macro in the sidecar works with bare `@by-proof NAME`, duplicate definitions across `@lean` and the sidecar of one file error naming both locations, and unused sidecar macros are reported with the sidecar path and line. A sidecar that fails to compile fails that ff file's check, with the error naming the sidecar file. A sidecar proof macro must import `Fbm.Prover` for `fbm_unscoped`. Its body resolves names at the use site in the generated file, not at definition site: sidecar-local `open`s do not carry into `fbm_unscoped` bodies (qualify names such as `Fbm.log2`), and a bad name in a body reports at the macro invocation in the generated theorem, not at the sidecar line. Ordinary sidecar declarations follow normal Lean checking.

**Per-file migration recipe:** (1) create `foo.lean` beside `foo.ff` / `foo.ffp` with its imports; (2) move the file's `@lean` content verbatim into it; (3) delete the `@lean` block from the ff file, changing no word body or effect statement; (4) run the single-file check (`./shell/ff prove --quiet --pp node ff/lib/math/foo.ffp`); (5) run the gate (`chomp test:lean` from `lean-proof/`) and the pins. Migrate one file at a time. `@lean` remains supported; full migration of every file and eventual `@lean` removal are future decisions.

## 6. Writing `@by-proof` bodies

A `@by-proof` body is verbatim Lean tactic text run as the whole proof of the effect theorem. The machinery does not add `fbm_verify` for you: if the body needs it, the body calls it. Short bodies go inline; long or shared bodies go in a proof macro — a parameterless tactic macro in an `@lean` block wrapping the verbatim body in `fbm_unscoped`:

```forth
/* @lean
macro "needs_zero_proof" : tactic => `(tactic| fbm_unscoped (
   have hE : ∀ N : Int, 0 ≤ (if 1 < N then (1:Int) else 0) * (N - 1) :=
     (by intro N; split; omega; omega);
   fbm_verify
)) */
__needs-zero: dup dup 1 > rot -- swap drop swap dup rot * dig swap n->S < and ;
  /* @effect __needs-zero: X N == F
     ensures F = if N <= 1 then 0 else if X < 10^(N-1) then 1 else 0
     @by-proof needs_zero_proof */
```

(`ff/lib/math/print.ffp`, line-wrapped here for print; in the source each effect is one comment.) The rules, each with its reason:

- **Inline bodies are collapsed to one line; proof-macro bodies are ordinary Lean.** The emitter replaces every newline-plus-indent with a single space in an inline `@by-proof` clause before splicing it. Consequences for inline bodies: parenthesise every inner `by` block (`:= (by omega); fbm_verify`), because a bare `by tac` absorbs the following `;`-separated tactics once newlines are gone; branch with tactic `if h : cond then (…) else (…)`; and never put a `--` comment inside a multi-line inline body — after collapse it comments out the rest of the proof. A proof-macro body gets no collapse: its newline layout must parse as a Lean tactic sequence, so a `(by tac;` line whose continuation sits at outer indent does not parse inside the macro quotation — indent the continuation as Lean requires, or collapse that body to one line yourself (`nexp_proof` in `exp.ffp` is collapsed for exactly this reason).
- **The binders are already introduced.** The theorem's binders — `defs`, the effect variables, the named rest, `hw` (the `requires` hypothesis), `qq` (the queue), and any generated `with` hypotheses (callee lookup facts) — are in context when your tactics run. Do not `intro` them again; refer to them by name. `hw` is how a body uses the `requires` fact (`Int.toNat_of_nonneg hw` in `range_proof`, `core.ff`).
- **End with `fbm_verify` unless you close the goal yourself.** The usual shape is: establish the arithmetic facts `fbm_verify` cannot derive (positivity, bounds, a model-function step equation), then `fbm_verify` to compose the program. Citing callee theorems explicitly — `fbm_verify [seq_effect, succ_effect]` — records which contracts the proof leans on; the list is accepted but not consumed for program unfolding, so a stale list does not break a proof, and omitting it does not weaken one. Write it when it documents intent, as `range_proof` does.
- **Proof macros are file-local and position-independent.** `macro "NAME" : tactic => `(tactic| fbm_unscoped ( … ))` in an `@lean` block or the file's sidecar defines the body; `@by-proof NAME` references it, before or after the definition, only in the same file. A sidecar proof macro must import `Fbm.Prover` for `fbm_unscoped`, and its body resolves at the use site (sidecar-local `open`s do not carry into it). `fbm_unscoped` (in `Fbm/Prover.lean`) strips macro scopes from the body's identifiers and evaluates it in the theorem's context, so plain names resolve exactly as spliced text did — same binder context, same forbidden-token check via `@lean`. Names follow one identifier rule (`[A-Za-z_][A-Za-z0-9_'.]*`, primes allowed). Diagnostics: defining a name twice in one file is an emitter error naming both lines and no theorem is emitted from the ambiguous name; a macro no effect references is reported as a problem (dead proof text does not accumulate silently); a forbidden token rejects the `@lean` block at extraction. A `@by-proof` name matching no same-file proof macro stays literal tactic text — so `@by-proof fbm_verify` works, a typo fails in Lean as an unknown tactic rather than passing silently, and a proof macro named `fbm_verify` would shadow the tactic in its file. Do not name a proof macro after a tactic. The old `/* @proof NAME … */` blocks are removed: a surviving one is an emitter error pointing at the macro form.
- **Why `fbm_unscoped` exists, and why not a theorem.** A bare tactic macro defined in `@lean` cannot reference the effect binders or callee theorems: its identifiers carry definition-site scopes and do not resolve at expansion (`Unknown identifier X✝`, probe-verified 2026-12-13). Passing every name as a macro argument works in principle but means 45–58-parameter macros for the exp-family proofs, brittle against helper-word changes. `fbm_unscoped` is the deliberate single hygiene bypass that restores paste semantics inside Lean. A theorem in `@lean` still cannot hold a proof body: `@lean` pastes before the `Prog` definitions, so it cannot reference the program, literals, or callee effects (emission ordering, §10) — and would have to state the full `Spec` type besides. The macro body can reference all of it because it only elaborates at the use site. Resolution is therefore at the use site: a definition-site `open` does not carry into the body, so qualify names (`Fbm.log2`). An unknown name in a body fails loudly, but the error points at the macro invocation in the theorem, not at the line inside the definition.

## 7. Recursion

Recursion is where contracts earn their keep. The emitter computes a *frontier*: every word that can reach a recursive word, including non-recursive callers of recursive words. Calls to frontier words stay opaque in the generated program (`Tok.call` through a `lookup defs` hypothesis); calls to non-frontier words compose compositionally from their `Prog` definitions. Consequences for authors:

- **A recursive helper needs a proved contract to compose.** A caller cannot peel through an opaque call; it applies the callee's effect theorem. If that effect is admitted (`@by-axiom`), the caller proves *conditionally* on the admission — the gate still reports the assumption, and composing admitted specs proves nothing new. This is why `iatan`/`natan` stay admitted while `_atan__scaled` does: there is no proved callee contract to compose. Prove bottom-up: helpers first, then callers.
- **Shape loops for the skeletons.** A countdown loop whose measure is a plain variable named `N`, decrementing by one (or shifting/dividing), with determinate outputs and the invariant in `requires`, is a `@by-induction` away from proved. Accumulator loops need the accumulator in the statement. When no skeleton fits — Newton iteration in `cbrt.ffp`, where termination is "the iterate stops decreasing" — write the strong induction by hand in a proof macro, restating the helper effect to pin the final value and adding the invariant the induction needs (`cbrt(X) <= N` for `__loop`) to `requires`. Check the invariant holds at every call site; an invariant that is false at entry makes the effect false, not just hard.
- **Nested evaluation strands the prover.** Eval-free shuffles (`swapd`, `dupd`, `dig`, `bury`, `rot`, `over`, `nip`) expand to queue operations and are comparatively safe inside loop bodies. `dip`/`sip` introduce one evaluation; nested forms (`dipd`, `sipd`) inside a recursive loop body are a known doom-loop shape. Restructure the loop body before reaching for a bigger proof.
- **The queue is head-first.** `q<` pushes and `q>` pops the same head — stack-like, not FIFO. Effects normally preserve the whole queue (`qq`) untouched; a word that leaves values on the queue across a recursive call is stating something the contract language models poorly, and usually wants restructuring or an admitted effect naming that reason.


## 8. Verifying your work

Build the Lean library first, or results in a fresh checkout are untrustworthy (missing oleans report as unknown-module noise, not as proof failures):

```sh
cd lean-proof && lake build Fbm        # or ~/.elan/bin/lake
```

**Single file** (the inner loop; from the repo root):

```sh
./shell/ff prove --quiet --pp node ff/lib/math/cbrt.ffp
```

Output is TAP: one test per emitted theorem, named by its effect text, with Lean diagnostics under failures. Read it as:

- `ok N - <word>: <effect>` — proved, or admitted with a `# ASSUMED: <justification>` line beneath. Check which.
- `not ok N - …` with `#` diagnostics — the Lean message and residual goal. `GOAL: B = A` style residuals state the falsehood or the missing fact; read them before changing anything.
- `# proven N, assumed M` after the plan — the file's conditional nature at a glance.
- `# sealing-debt: <file> mode=<mode> debt=<n> baseline=<n> leaking=<k>/<proven>` — the file's sealing mode and measured contract debt against its `sealing.toml` baseline (Sealed definitions, §4). Debt above baseline is an extra failing test naming the leaking theorems; `debt=unmeasured` means measurement was switched off with `FBM_SEALING_AUDIT=0`, not that debt is zero. A single-file run proves only that file's words; imported effects are admitted there. It can pass while a dependency is broken, which is why the gate exists.
- Generator problems (malformed effect, duplicate proof macro, unused proof macro, surviving `@proof` block) are extra `not ok` tests, not silent skips. Exit 0 means every theorem proved or admitted with its assumption named, no generator problems, complete axiom closures, and sealing debt at or below baseline; exit 1 covers a failing theorem or admission, unmapped Lean errors, a sorryAx in any closure (warning promoted to error, closure scan, error-recovery taint), a missing closure record, a debt increase, or tooling failure.

**Full gate** (before committing; from `lean-proof/`):

```sh
chomp test:lean
```

One check per annotated source file — 21 runs in the hardcoded order of the `test:lean` run line (import-respecting: callees before callers, `pred` before `arith` before `precision`), every file running even when an earlier one fails — a failing file fails the gate, but its importers still run. Each annotated word's effects are proven in its own file's run, once per effect; imported words are assumed there. The set of runs is the unit of trust. Without `chomp`, the same per-file checks are the `prove --exec` line recorded in `lean-proof/chompfile.toml` (`FF_SHELL_TRACE=0 prove --exec "../shell/ff-prove.sh"` over the 21 files in the order listed there) — but that fallback runs **no pins**, so it is not a full-gate result: the admission ledger (`lean-proof/admissions.json`) and its gate aggregate are enforced only by `chomp test:lean`, which depends on `:pins`. Treat a green bare `prove --exec` as per-file evidence, not as the gate. Ledger accounting follows the private-effect policy: headline admission count and cap cover public admissions only; private-word entries remain documentation, machine-checked but excluded from headline count, cap, and gate debt, reported separately uncapped. The public headline is public admitted / public proven-modulo / public proven-clean; proven-modulo entries list public words whose proof composes through still-admitted callees with their admission set, derived from proof-term axiom dependence and never hand-maintained.

**Pins** (permanent; do not weaken):

```sh
cd lean-proof && python3 pins/pins.py
```

`sugar-explicit` keeps comparison sugar and its explicit `ensures` spelling elaborating to the identical statement. `caught-false` keeps a false contract refused with `GOAL: B = A` while its true control proves. If your change moves a pin, the change is wrong until proven otherwise.

**Interpreter tests are a separate check.** The Lean gate does not run the `.test.ffp` interpreter TAP tests. When you change a word's behaviour or a test's expected value, run both: a stale expected value survives a green gate, and a green interpreter suite says nothing about the contracts. Numeric claims deserve a grid against independently computed values (exact integer arithmetic or high-precision decimal), beyond the tested range in the test file — a word can be correct on its grid and wrong outside it.

## 9. Troubleshooting

- **`needs @by-proof` / `fbm_verify: no progress`.** The default tactic reached its repertoire limit (conditional splitting is depth-bounded; arithmetic needing induction is out of scope). Read the residual goal: it names the missing fact. Supply it as a `have` before `fbm_verify` in a `@by-proof` body, as a `@lean` helper lemma the closer can rewrite with, or restructure the statement (stronger helper contract, invariant in `requires`). If none of those is available today, admit with the blocker named (§4) rather than thrashing.
- **`fbm_verify_sealed: sealed definition … may not be unfolded`, or a debt-baseline failure.** The proof needed a callee's body (or a non-direct contract, model definition, or ambient simp lemma) beyond its inferred allowance. Work the fix preference order in Sealed definitions (§4): stronger callee `@effect`, snapshot, helper lemma, or a recorded prover gap — never weaken an effect to make sealing pass, and there is no `@unfolding` clause to declare the exception. `FBM_SEALING_ENFORCE=1` forces sealed proving for a target file whatever `sealing.toml` says, which is how an audit file's remaining leaks are enumerated by name before migration.
- **Timeouts and heartbeats.** A proof that times out is usually searching, not computing: a false or unpinned statement (§3 trap), a callee contract that does not apply, nested evaluation in a loop body (§7). Diagnose the shape first. Measure the actual cost before touching any limit; do not raise heartbeat limits silently, and do not add per-word special cases to route around a timeout — the generic path closing the word later is the fix, and the park records the wait.
- **`Unknown identifier X✝` in a proof body.** Hygiene: the body was written as a Lean tactic macro without the `fbm_unscoped` wrap, so its identifiers carry definition-site scopes and do not resolve to the effect binders or callee theorems at expansion. Wrap the body in `fbm_unscoped ( … )` (§6). An unknown name *without* the `✝` inside a proof macro is a plain wrong name; the error points at the macro invocation, so look inside the definition.
- **Unknown tactic from `@by-proof NAME`.** No same-file proof macro has that name, so the name reached Lean as literal tactic text. Check spelling and file: proof macros are file-local, and a macro in an imported file does not resolve. A surviving `/* @proof NAME … */` block is a separate emitter error: convert it to a proof macro (§6).
- **The effect proves but the word is wrong (or vice versa).** The contract is the statement you wrote, no stronger. If the statement is weaker than the truth (shape-only, over-strong `requires`, an output pinned to a formula instead of the true value), green means the weak statement holds. State the true value where one exists — `⌊10^N * cosh(X)⌋₀`, not the formula that approximates it — and let admission, not weakening, carry the unproven part.
- **A false effect the prover catches.** Treat it as a finding, not a nuisance: re-derive the true value independently, decide fix-the-word vs fix-the-effect, and check whether test expectations encoded the wrong value. Several library words were corrected exactly this way; the corrected test line is part of the fix.

## 10. Technical structure (compact)

The pipeline, at the level an author needs:

1. **Flatten.** The preprocessor inlines imports, marking each source file's region. Per-file verification (§8) reads those marks: only the named file's effects become proof theorems; imported effects become axioms with identical statements, so callee lookup works the same.
2. **Emit.** `emitter.py` parses effects and definitions, translates effect expressions to Lean (spec names via its table, equational `ensures` substituted into the outputs, proof clauses split off), and writes one Lean file per run in a fixed order:
   - header: imports (`Fbm.Prover`, `Fbm.Arith`, `Fbm.EffectMacro`), then sidecar imports (`ff.lib.*`) for the target and flattened imported files, then `open scoped Fbm`;
   - every `@lean` block, verbatim, in file order — hence `@lean` cannot reference anything generated;
   - `Prog` definitions in dependency order, callee before caller, frontier calls opaque (§7);
   - effect declarations, grouped by word, imported admissions before local theorems in per-file runs.
3. **Synthesize.** Each declaration is an `fbm_effect` macro invocation carrying pre-translated Lean stacks, `requires`/`ensures`, and the proof clause. The macro assembles the `Spec` theorem: universally quantified over the effect variables, the rest, the queue, and `defs`, with fuel existentially hidden inside `Spec` — authors never state fuel bounds. The macro never sees F♭m syntax; translation happens emitter-side, inline proof text splices verbatim, and a proof-macro reference emits the bare macro invocation.
4. **Prove.** Default and skeleton proofs run `fbm_verify`: a bounded loop that splits at calls, composes direct callees through their effect theorems mid-chain, peels head tokens, splits conditionals to a bounded depth, and closes arithmetic side goals with simplification, rewriting by current-file helper equations, and `omega`. In an enforced file the default proof instead runs sealed under the emitter's inferred allowance (Sealed definitions, §4): candidates restricted to direct callees, sealed unfolding refused by name, `simp only` over the default ruleset plus declared `@ruleset` lemmas. What it cannot close, it reports as a residual goal — the diagnostic surface of §8–§9.

Consequences authors feel: `@lean` is pure math only (ordering); inline proof bodies are spliced text (collapse), proof-macro bodies resolve at the use site via `fbm_unscoped` (hygiene bypass); model names need a translation or stoplist entry (binder collection); imported `ff.lib.*` sidecar helpers are collected via `localHelperConstants`/`localEqThms`, while other imported modules are invisible to the closer unless `@[simp]`; a callee contract must precede its caller in the generated file to be auto-applied (dependency order). Depth: `HELP.md` for the manual, `Fbm/EffectMacro.lean` for the macro grammar, `Fbm/Prover.lean` for `Spec` and `fbm_verify`, the OpenSpec spec for requirements.

## 11. Checklist for adding an effect

1. State the true contract: inputs, outputs, `requires` excluding exactly the false/meaningless domain, equational `ensures` pinning every bare output variable, model functions for true values, `⌊·⌋₀` for scaled truncation.
2. Check every model name resolves (emitter spec table or stoplist); a new model function needs one of those entries, not just an `@lean` definition.
3. Annotate callees/helpers first; keep the effect with the definition; `_`-helpers may carry caller-specific contracts.
4. Try no proof clause. Run the single-file check; read the TAP (`ok` vs `# ASSUMED`, residual goals) before changing anything.
5. Climb the ladder only as needed: `@by-induction` skeleton (literal pattern, variable named for the trigger) → `@by-proof` body (collapsed-line rules, binders already introduced, end with `fbm_verify`) → admission with the blocker named. Long bodies go in a proof macro; shared lemmas go in `@lean`.
6. Never use `sorry`/`admit`/the forbidden tokens, never park silently: admitted and `-effect` words record why, precisely enough to tell when the blocker lifts.
7. Check sealing: read the `# sealing-debt:` line — no new debt above baseline, and a sealed failure fixed by contract, snapshot, or helper lemma, never by weakening an effect.
8. Validate: single-file prove, full gate, pins — and the interpreter tests when behaviour or expected values changed. Numeric claims get an independent grid beyond the test range.
9. Report state exactly: what is proven, what is assumed and why, gate file/test counts. Green with assumptions is progress; green described as fully proven when it is not is a defect.
10. A new public word needs a non-degenerate domain. If integer input leaves only the trivial point defined, the word should not exist as a public contract; remove it rather than narrowing to that point. When a public word survives, test beyond the trivial point, not only the one defined input.
