# W1 — loop-family and plain-family generality (structural vs name-coupled?)

Repo `lean` @ 5e2ef56. Scratch copies only; repo untouched (`/home/jmh/.hermes/cache/scratch/fbm-probes/`).

## Verdict table

| probe | mutation diff | flatten exit | check.py exit | TAP | emitted Prog + theorem | Lean error |
|---|---|---|---|---|---|---|
| W1a myloop (loop-family clone, fresh name) | `+myloop: _loop drop ; .inline /* @effect myloop: A [X -- F X] N == iterates(F,N,A) [X -- F X] when 0 <= N */` after `loop:` line (diff §1) | 0 | 0 | 53/53 ok; `ok 49 - myloop: ...` | `def myloopProg (self__loop : Int) : List Tok := [Tok.call self__loop] ++ [Tok.drop]` + `theorem myloop_effect ... := by fbm_verify [myloopProg]` (Python-path `Spec` theorem, NOT `fbm_effect` decl) | none (GREEN) |
| W1b myzero? (plain clone, fresh name) | `+myzero?: 0 = ; /* @effect myzero?: N == N=0 */` after `zero?:` line (diff §2) | 0 | 0 | 53/53 ok; `ok 26 - myzero?: N == N=0` | `def myzero_Prog : List Tok := [Tok.push 0] ++ [Tok.eq]` + `theorem myzero__effect ... := by fbm_verify [myzero_Prog]` (Python-path `Spec` theorem, same shape as probe-C myclip) | none (GREEN) |
| W1c line-classification of L6760 loop box | n/a (read-only; box NOT triggered — see judgment) | n/a | n/a | n/a | n/a | n/a |

Diff §1 (`diff core.pristine.ff w1a_myloop.ff`):
```
@@ -89,6 +89,7 @@
 _loop: dup [ -- [ dup slip ] dip _loop ] ? ; ...
 loop: _loop drop ; ...
+myloop: _loop drop ; .inline ...   (same body/effect as loop, fresh name)
```
Diff §2 (`diff core.pristine.ff w1b_myzero.ff`):
```
 /* inquisitive */
 zero?: 0 = ; ...
+myzero?: 0 = ; ...   (same body/effect as zero?, fresh name)
```
Generator stderr both probes: `generator: wrote stdout (53 theorem(s) emitted, 0 problem(s))`.

## Judgment

**A2 loop box (L6760 `loop`, and siblings `times`/`seq`/`range`/`count`): NAME-COUPLED — the fresh loop clone does NOT take the macro path.**
The gate line is L6760 itself: `if self.name == "loop" and self.by_proof is None ...` (likewise L6801 `times`, seq/range/count). All structural-looking conditions below it (recursive caller, not self-recursive, exactly-one fun slot, `requires`, no where/ERROR/quot/runQ, plain-`Spec` flat, `++`/no-`(if ` output shape) are **unreachable for any fresh name** because the outer `if` never fires and `_fbm_effect_loop_plain` is never set. Proof the flag never set for `myloop`: emitted output is a Python-path `theorem myloop_effect ... Spec (myloopProg ...) ... := by fbm_verify [myloopProg]`, versus `loop`'s `fbm_effect loop_effect loopProg self__loop requires ... with ...` macro decl two lines above it in the same file. Prediction in the task ("GREEN via macro path with `_fbm_effect_loop_plain`") is **falsified**: TAP is green, but via the generic Python fallback (`elif ... self.name in self.defs ...` at L7847 does not return False for it; it falls to `_emit_spec_recursive` since `is_recursive` is True — i.e. NOT "parked", still proved). So W1c's "parked" prediction is also falsified: the word is emitted and proved, just not through the name box.

**A4 plain box (L7655 `true/false/--/++/.../zero?/not/...`, 22 names): NAME-COUPLED as a box, but STRUCTURALLY REDUNDANT for plain words — the fresh plain clone is green without any box.**
Gate line L7655: `if self.name in ("true", "false", ..., "zero?", "not", ...) and ...: ... self._fbm_effect_plain = True`. `myzero?` never enters it, yet still emits `theorem myzero__effect ... Spec (myzero_Prog) ... := by fbm_verify [myzero_Prog]` and passes — same Python-path shape as probe-C `myclip`. `zero?` itself takes the macro path (`fbm_effect zero__effect zero_Prog ...`), the clone takes the generic `_emit_spec_normal` fallback, and `fbm_verify` closes both. So for straight-line words the box only chooses the emitter; generality holds via the fallback, not via the box.

## W1c — L6760 `loop` box line classification (no fix proposed)

- `if self.name == "loop" and self.by_proof is None and self.by_induction is None and self.by_assume is None:` — **name-coupled** (the gate; decides everything below).
- `if not self.is_recursive: return False` — structural (caller-shape).
- `if self._self_recursive(): return False` — structural.
- `if self.name in ("eval", "cons", "?"): return False` — name-coupled (hardcoded exclusion list).
- `if any(... is_runq* ...): return False` — structural (flag-shape).
- `if self.is_error: return False` — structural.
- `if len(... rec_fun_slots ...) != 1: return False` — structural.
- `if self.cond_lean is None: return False` — structural (`requires` present).
- `if self.where_text is not None: return False` — structural.
- flat-token IO/exit/trace denylist scan — structural.
- `_out_stack_lean({})` + `"++" not in _assembled → False`; `"(if " in _assembled → False` — structural (output-shape).
- `self._fbm_effect_loop_plain = True` — effect is structural, but **assignment is gated by the name check**, so unreachable for fresh names.

Net: 1 name gate + 1 name exclusion list on top of ~10 structural conditions; fresh names fail at the gate line before any structural condition is evaluated.
