# W4 REPORT — runq/cond/branch fresh-name matrix (which A3 boxes are structural?)

Branch `lean` @ 5e2ef56. All mutations on scratch copies in
`/home/jmh/.hermes/cache/scratch/fbm-probes/` (`w4a_mychoose.ff`,
`w4b_mysort2.ff`, `w4c_myorelse.ff`); repo untouched. Fast pipeline:
`shell/ff-preprocess.sh --pp node` then `lean-proof/check.py --stdin`.

## Verdict table

| probe | mutation (diff vs core.pristine.ff) | flatten exit | check exit | TAP | theorem emitted? | Lean result |
|---|---|---|---|---|---|---|
| W4a mychoose | `+mychoose: rot [ swap ] ? drop ; .inline /* @effect mychoose: F A B == X ensures X = if F != 0 then A else B */` (byte-identical body+contract to `choose`, fresh name only) | 0 | 0 | 53 ok / 0 not-ok (`1..53`); `ok 43 - mychoose: F A B == X ensures X = if F != 0 then A else B` | YES — Python `theorem`, **not** macro decl (gen line 188) | GREEN |
| W4b mysort2 | `+mysort2: dup2 > [swap] ? ; .inline /* @effect mysort2: A B == X Y ensures X = if A < B then A else B ∧ Y = if A < B then B else A */` (byte-identical to `sort2`) | 0 | 0 | 53 ok / 0 not-ok; `ok 34 - mysort2: A B == X Y ensures …` | YES — Python `theorem`, **not** macro decl (gen lines 161–163) | GREEN |
| W4c myorelse | `+myorelse: [ sip swap ] dip swap [ drop2 true ] [eval] branch ; .inline /* @effect myorelse: ..R A [..R A -- B] [..R A -- C] ==..R F ensures F = if B != 0 then 1 else C */` (byte-identical to `or_else`) | 0 | **1** | 52 ok / **1 not-ok**; `not ok 41 - myorelse: …` + `# myorelse_effect: unexpected token '∧'; expected term` | YES but MALFORMED — broken Python `theorem` (gen lines 181–184) | RED (Lean parse error) |

## Emitted-Lean evidence (mutated tokens really in the reasoned-about program)

W4a — fresh name rides the Python `_emit_spec_cond` path (structural prepare, see below):
```lean
def mychooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
theorem mychoose_effect (defs : Defs) (F A B lit0 : Int) (R : Stack) (qq : Stack) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) :
    Spec (mychooseProg lit0) (fun st qu _ _ acts d => st = (B) :: (A) :: (F) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = ((if (F ≠ 0) then A else B)) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [mychooseProg]
```
Original `choose` in the same file emits the macro decl (`fbm_effect choose_effect chooseProg …`,
gen line 185/190); the clone does not.

W4b — same story, with the sort2-style C-lifted binders intact:
```lean
def mysort2Prog (lit0 : Int) : List Tok := dup2Prog ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.cond]
theorem mysort2_effect (defs : Defs) (A B lit0 : Int) (R : Stack) (qq : Stack) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) (hC1 : C1 = (if (A < B) then A else B)) :
    Spec (mysort2Prog lit0) … := by
  fbm_verify [mysort2Prog]
```
vs original `fbm_effect sort2_effect …` (gen line 158/184). Tactic closes on the clone.

W4c — a theorem IS emitted (so: **macro path declined, Python fallback attempted and malformed** —
not a silent park with no theorem). Same failure signature as probe D (`..R` rest dropped):
```lean
def myorelseProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
theorem myorelse_effect (defs : Defs) (qq : Stack) :
    Spec (myorelseProg lit0 lit1 lit2 lit3) (fun st qu _ _ acts d => st =  ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [myorelseProg]
```
Note `st = ` (empty pre, rest `..R` + slots unmapped), `s' = rest` (raw rest name
leaked), and `lit0..lit3` unbound in the `Prog` application. Lean rejects at parse:
`unexpected token '∧'; expected term`.

## Gate anatomy (generate.py line numbers, branch lean)

- Macro boxes (name-coupled, all): `choose` L7019 `if self.name == "choose"`,
  `sort2` L7349 `if self.name == "sort2"`, `or_else` L7257 `if self.name == "or_else"`.
  Each sets its `_fbm_effect_*` flag only after the name check passes → fresh names
  never reach the macro path. Catch-all park L7847 (`elif … self.name in self.defs
  and not <any flag> …: return False`) declines them from `_fbm_effect_migratable`.
- Structural predicate exists but sits *behind* the name check: `_is_cond_shape()`
  L2840–2845 (`_shape_quot_tokens() == {"?"}`, L2801) is purely token-shape based and
  name-free — yet every cond box calls it only after `self.name == …` (L7039 choose,
  L7369 sort2, L7423/7471/7519/7573/7626 abs/min/max/clamp/pick).
- Prepare dispatch is already name-free: L5591–5594 routes `_toks == {"?","eval"}`
  +2 evals → `_prepare_runq_computed_flag`, `{"?","eval"}` → `_prepare_runq_direct`,
  `{"?"}` → `_prepare_runq_cond` (L3118 `_prepare_runq_cond` uses only `name = self.name`
  for program lookup, no name gating). `emit()` L8934 routes `is_runq_cond` →
  `_emit_spec_cond` (also name-free; `_emit_spec_cond` L6166 renders `runq_*` state).
  This is why W4a/W4b emit valid Python theorems and close: the whole Python cond
  pipeline is already structural; only the *macro* boxes are name-coupled.
- W4c RED mechanism: `_prepare_runq_computed_flag` (L4714, itself name-free — no
  `self.name` refs in L4714–5480) still sets `is_runq_computed_flag` for `myorelse`,
  but the macro box L7257 requires `self.name == "or_else"` so `_fbm_effect_cf` stays
  unset → catch-all L7847 parks it → `emit()` finds no `is_runq_cond`, no recursion →
  falls to `_emit_spec_normal` (L8943). The old `_emit_spec_cf` emitter was **deleted
  in vii** ("zero callers" — only macro-path words remain), so nothing on the Python
  path can render quot-slot/`..R` shapes; `_emit_spec_normal` emits the malformed
  `st = ∧ … s' = rest` above. Same defect class as probe D, one level up.

## Judgment

- **cond family (choose/sort2/abs/min/max/clamp/pick): STRUCTURAL underneath, name-coupled
  only at the macro gate** (L7019/L7349/…​). `_is_cond_shape` + prepare + `_emit_spec_cond`
  + `fbm_verify` all generalize to fresh names today (W4a, W4b GREEN as Python theorems).
  Generalizing the gate is a pure gate edit.
- **sort2 sub-case: same verdict.** The C-lift statement shape (comparison-flag `if`s →
  C-vars) reproduces byte-identically for the clone and the tactic closes — no
  tactic-generality issue (contrast probe B).
- **computed-flag family (or_else/and_also): NAME-COUPLED end-to-end for fresh names.**
  Macro box name-gated (L7257) *and* no Python fallback survives (`_emit_spec_cf`
  deleted) → fresh clones die at generation with a malformed theorem (W4c RED).
  Structuralizing this family requires resurrecting a Python `_emit_spec_cf` (or
  teaching `_emit_spec_normal` quot-slot/`..R` rendering) *in addition to* widening
  the macro box.

## Best FIRST structural-predicate candidate

**The cond family** — specifically unifying boxes vi-2/vi-3 (sort2/choose) plus
vi-10/11/12 (abs/min/max, same single-`?` `_is_cond_shape`) behind the existing
`_is_cond_shape()` predicate. Reasons: (1) the classifier already exists and is
name-free (L2840); (2) both statement sub-shapes (choose-style bare-var-test inline
`if`, sort2-style comparison-flag C-lift) are proven rename-proof by W4a/W4b, so the
unified box needs only an if-form classifier, not new proof machinery; (3) the Python
fallback (`_emit_spec_cond`) survives, so any word the widened gate declines still
gets a valid theorem. Computed-flag should go second (needs emitter resurrection);
runq vi-1 last (needs the probe-D `..R`-rest mapping fix first, since even its
prepare output can't render for fresh names).
