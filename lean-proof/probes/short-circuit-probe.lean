/- Short-circuit conditional quotation contract probe (2026-12-22).

   Question: can an effect state that `or_else`/`and_also`'s
   second quotation is only required to behave when the first
   quotation's flag does not decide the result -- so that a
   non-short-circuit rewrite (evaluate both, combine with `or`)
   cannot prove the same effect?  Today both value-form slots
   get unconditional body hypotheses (`_generic_body_hyp` in
   emitter.py: `hbodyC : ∀ R0 qq0, Spec C_body ...`), and the
   effects additionally `requires` both flags in {0,1}.  That
   contract is stronger than the definition: the second body
   never runs when the first decides, yet a caller must prove
   it total/pure on the input anyway, and a rewrite that runs
   it unconditionally satisfies the same statement.

   Verdict: expressible today with no new syntax, via split
   decided-arm effects (experiment 1): the decided arm leaves
   the second quotation untyped, so no body hypothesis is
   generated for a body that never runs.  All four arms seal
   (matching branch arm in allowance), a caller with a
   crashing second quotation composes sealed through the
   decided arm (experiment 3), and concrete execution
   distinguishes `or_else` from the evaluate-both rewrite
   (experiment 2).  The single-theorem conditional hypothesis
   `hbodyC : B = 0 → ∀ R0 qq0, Spec C_body ...` is the
   cleanest statement but the prover strands the final
   `Spec C_body` goal with `B = 0` in context -- it does not
   instantiate conditional hypotheses (measured, design.md).
   Implementation needs sibling-arm selection by `requires`
   discharge: both branch arms in an allowance, or sibling
   arms ambiently, commit the wrong arm today.

   This file is a probe, not library code: nothing imports it,
   the gate does not run it, and no default verdict changes.
   Check with:
     cd lean-proof && lake env lean probes/short-circuit-probe.lean -/
import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff
set_option linter.unusedVariables false

/-! ## Pilot vocabulary (core.ff shapes) -/
def slipProg : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
def swapdProg : List Tok := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]
def dupdProg : List Tok := [Tok.qpush] ++ [Tok.dup] ++ [Tok.qpull]
def dipProg : List Tok := [Tok.swap] ++ slipProg
def dipdProg (lit0 : Int) : List Tok := [Tok.swap] ++ [Tok.push lit0] ++ dipProg
def digProg : List Tok := swapdProg ++ [Tok.swap]
def buryProg : List Tok := [Tok.swap] ++ swapdProg
def rotProg : List Tok := buryProg ++ [Tok.swap]
def overProg : List Tok := dupdProg ++ [Tok.swap]
def sipProg : List Tok := overProg ++ slipProg
def sipdProg (lit0 : Int) : List Tok := [Tok.push lit0] ++ dipProg
def biProg (lit0 : Int) : List Tok := sipdProg lit0 ++ digProg ++ slipProg ++ [Tok.swap]
def chooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def branchProg (lit0 : Int) : List Tok := chooseProg lit0 ++ [Tok.eval]
def or__elseProg (lit0 lit1 lit2 lit3 : Int) : List Tok :=
  [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def and__alsoProg (lit0 lit1 lit2 lit3 : Int) : List Tok :=
  [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3


fbm_effect slip_bound_effect slipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R QB B == .. S B
  allow [slipProg]
fbm_effect dip_bound_effect dipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A
  allow [dipProg, slip_bound_effect]


fbm_effect swapd_effect swapdProg : A B C == B A C
fbm_effect dupd_effect dupdProg : A B == A A B
fbm_effect bury_effect buryProg : A B C == C A B
  allow [buryProg, swapd_effect]
fbm_effect rot_effect rotProg : A B C == C B A
  allow [rotProg, bury_effect]
fbm_effect choose_bound_effect chooseProg lit0 with (lit0 : Int)
    (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) :
  F A B == (if (F ≠ 0) then A else B)
  allow [chooseProg, rot_effect]
fbm_effect branch_bound_effect_1 branchProg lit0 requires (F ≠ 0) with (lit0 : Int) (B_body C_body : List Tok) (S T : Stack)
    (hlookupLit0 : lookup defs lit0 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R F QB QC == .. S
  allow [branchProg, choose_bound_effect]
fbm_effect branch_bound_effect_2 branchProg lit0 requires (F = 0) with (lit0 : Int) (B_body C_body : List Tok) (S T : Stack)
    (hlookupLit0 : lookup defs lit0 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbody : ∀ (qq0 : Stack), Spec C_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = T ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R F QB QC == .. T
  allow [branchProg, choose_bound_effect]

/-! ## Experiment 1: split decided-arm contracts (branch-style)

Arm 1 (decided): second quotation untyped -- no `hbodyC` at
all, so a crashing/diverging/IO second body is admissible.
Arm 2 (undecided): second body contract present, as today.
`allow` = own prog + `dip` (declared before `or_else` in
core.ff); `choose`/`branch` effects deliberately excluded to
mirror declaration order. -/

fbm_effect or_else_arm1_effect or__elseProg lit0 lit1 lit2 lit3
    requires (B ≠ 0)
    with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int)
    (B_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap])
    (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1])
    (hlookupLit2 : lookup defs lit2 = some [Tok.eval])
    (hlookupLit3 : lookup defs lit3 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  A QB QC == 1
  allow [or__elseProg, dip_bound_effect, branch_bound_effect_1]

fbm_effect or_else_arm2_effect or__elseProg lit0 lit1 lit2 lit3
    requires (B = 0)
    with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int)
    (B_body C_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap])
    (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1])
    (hlookupLit2 : lookup defs lit2 = some [Tok.eval])
    (hlookupLit3 : lookup defs lit3 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs))
    (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  A QB QC == C
  allow [or__elseProg, dip_bound_effect, branch_bound_effect_2]

fbm_effect and_also_arm1_effect and__alsoProg lit0 lit1 lit2 lit3
    requires (B = 0)
    with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int)
    (B_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap])
    (hlookupLit1 : lookup defs lit1 = some [Tok.eval])
    (hlookupLit2 : lookup defs lit2 = some [Tok.drop, Tok.drop, Tok.push 0])
    (hlookupLit3 : lookup defs lit3 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  A QB QC == 0
  allow [and__alsoProg, dip_bound_effect, branch_bound_effect_2]

fbm_effect and_also_arm2_effect and__alsoProg lit0 lit1 lit2 lit3
    requires (B ≠ 0)
    with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int)
    (B_body C_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap])
    (hlookupLit1 : lookup defs lit1 = some [Tok.eval])
    (hlookupLit2 : lookup defs lit2 = some [Tok.drop, Tok.drop, Tok.push 0])
    (hlookupLit3 : lookup defs lit3 = some [Tok.swap])
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs))
    (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  A QB QC == C
  allow [and__alsoProg, dip_bound_effect, branch_bound_effect_1]

/-! ## Experiment 2: negative control (concrete execution)

Second body crashes (division by zero).  First body decides.
`or_else` succeeds; the evaluate-both rewrite `bi` + `or`
errors.  Under today's unconditional contract both programs
are judged against a hypothesis the crashing body cannot
satisfy, so the contract cannot distinguish them; under the
split arm-1 contract (no `hbodyC`) only `or_else` can prove
`== 1`, because the rewrite's execution is `err`. -/
def scDefs : Defs :=
  [ [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]
  , [Tok.drop, Tok.drop, Tok.push 1]
  , [Tok.eval]
  , [Tok.swap]
  , [Tok.drop, Tok.push 1]
  , [Tok.drop, Tok.push 1, Tok.push 0, Tok.div]
  , [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ]
def orProg : List Tok := [Tok.add, Tok.push 0, Tok.eq, Tok.push 0, Tok.eq]
-- Entry 6 is `[sip]`, the quotation `bi`'s `sipd` expects;
-- entry 0 is `[sip swap]`, `or_else`'s dip literal.
def rewriteProg : List Tok := biProg 6 ++ orProg

theorem or_else_decided_ok :
    execQ 512 (or__elseProg 0 1 2 3) [5, 4, 7] [] [] [] [] scDefs
      = (Outcome.ok [1] [] [], scDefs) := by decide
theorem rewrite_decided_err :
    execQ 512 rewriteProg [5, 4, 7] [] [] [] [] scDefs
      = (Outcome.err, scDefs) := by decide

/-! ## Experiment 3: caller with crashing second quotation

`caller` pushes a decided first quotation and a crashing
second quotation, then `or_else`.  It composes sealed
through arm 1 alone: no contract for the crashing body is
needed or available. -/
def callerProg (lit0 lit1 lit2 lit3 lit4 lit5 : Int) : List Tok :=
  [Tok.push 7, Tok.push lit4, Tok.push lit5] ++ or__elseProg lit0 lit1 lit2 lit3
fbm_effect caller_effect callerProg lit0 lit1 lit2 lit3 lit4 lit5
    with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (lit4 : Int) (lit5 : Int)
    (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap])
    (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1])
    (hlookupLit2 : lookup defs lit2 = some [Tok.eval])
    (hlookupLit3 : lookup defs lit3 = some [Tok.swap])
    (hlookupLit4 : lookup defs lit4 = some [Tok.drop, Tok.push 1])
    (hlookupLit5 : lookup defs lit5 = some [Tok.drop, Tok.push 1, Tok.push 0, Tok.div]) :
  == 1
  allow [callerProg, or_else_arm1_effect]
