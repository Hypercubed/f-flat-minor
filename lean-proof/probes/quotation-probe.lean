/- Quotation body-contract probe (2026-12-22).

   Question (sealed-definitions resisting class 2): can the effect
   language state what `sip`/`bi`/`bi2`/`slip` guarantee in a form
   a frame-preserving caller can compose through sealed, without
   peeling?  Verdict: yes -- with no new effect syntax.  The
   stack-form quotation slot (`[..R A -- ..S]`) already names the
   rests; the emitter's translation of that slot into a body
   hypothesis (`_generic_stack_hyp`) is what is wrong.  It emits

     hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
       (st = A :: R0 ∧ qu = qq0 ∧ ...) (s' = S0 ∧ q' = qq0 ∧ ...)

   quantifying over the input frame `R0` and the output stack
   `S0`.  That hypothesis is unsatisfiable for every body
   (experiment 1: fix `R0`, vary `S0`), so `slip`/`dip`/`sip`/
   `run`/`branch` effect theorems are vacuous today: no caller
   with a concrete quotation can ever supply their `hbody`, and
   `dip`/`run`/`branch` only "seal" because the caller's own
   hypothesis is the same unsatisfiable shape, matched by
   `assumption`.  `sip` fails sealed because its hypothesis
   (`st = A :: R0`) is not syntactically `slip`'s (`st = R0`).

   The bound-rest form probed here quantifies only over the queue
   picture and binds the slot's named rests, exactly as the
   `eval`/`?` macro form already binds `R`/`S` (plus the queue
   generality `slip` needs, because the preserved element rides
   the queue while the body runs: experiment 2 note):

     hbody : ∀ (qq0 : Stack), Spec B_body
       (st = A :: R ∧ qu = qq0 ∧ ...) (s' = S ∧ q' = qq0 ∧ ...)

   With that one translation change, modelled below by
   hand-written `*_bound_effect` theorems identical to what a
   patched emitter emits, `slip`/`dip`/`dipd`/`run`/`sip`/`sipd`/
   `bi`/`bi2`/`branch` (both arms) all prove sealed under their
   emitter-inferred allowances with the current prover, no prover
   change.  `between?` and `bxor` also seal (the former needs
   `and_effect` in its allowance, i.e. `and` declared before
   `between?` in core.ff).  `or_else`/`and_also` still fail
   sealed, at `chooseProg`: the free-flag `branch` composition
   (resisting class 3), not the quotation contract; they are
   included ambiently only, because a failed sealed attempt does
   not roll back cleanly enough to encode the negative with
   `fail_if_success` here (measured in the design doc instead).

   This file is a probe, not library code: nothing imports it,
   the gate does not run it, and no default verdict changes.
   Findings, candidate forms, debt estimates, and the
   implementation plan (including the induction-skeleton
   regression a patched emitter causes and its guard) are in
   `openspec/changes/archive/2026-12-22-quotation-body-contracts/design.md`.
   Check with:
     cd lean-proof && lake env lean probes/quotation-probe.lean

   Pilot words model core.ff exactly as the emitter generates
   them (append chains of `Prog` constants, literal bodies as
   `hlookupLit*` hypotheses).  Allowances are the emitter's
   inferred lists (`FBM_SEALING_ENFORCE=1` emission), with
   `*_bound_effect` names substituted. -/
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
def dup2Prog : List Tok := overProg ++ overProg
def runProg : List Tok := [Tok.dup] ++ slipProg
def sipProg : List Tok := overProg ++ slipProg
def sipdProg (lit0 : Int) : List Tok := [Tok.push lit0] ++ dipProg
def biProg (lit0 : Int) : List Tok := sipdProg lit0 ++ digProg ++ slipProg ++ [Tok.swap]
def bi2Prog (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.eval]
def chooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def branchProg (lit0 : Int) : List Tok := chooseProg lit0 ++ [Tok.eval]

fbm_effect swapd_effect swapdProg : A B C == B A C
fbm_effect dupd_effect dupdProg : A B == A A B
fbm_effect dig_effect digProg : A B C == B C A
  allow [digProg, swapd_effect]
fbm_effect bury_effect buryProg : A B C == C A B
  allow [buryProg, swapd_effect]
fbm_effect rot_effect rotProg : A B C == C B A
  allow [rotProg, bury_effect]
fbm_effect over_effect overProg : A B == A B A
  allow [overProg, dupd_effect]
fbm_effect dup2_effect dup2Prog : A B == A B A B
  allow [dup2Prog, over_effect]


/-! ## Experiment 1: the current stack-form hypothesis is vacuous

`slip_old_effect`/`dip_old_effect` carry today's emitted
`hbody` (`∀ R0 S0 qq0`).  `dip` composes through `slip` sealed
only because the two hypotheses are identical; `sip`'s
(`st = A :: R0`) does not match `slip`'s (`st = R0`), so the
sealed proof fails and the ambient proof peels `slipProg` --
the measured class-2 shape from `sealed-probe.lean`, restated
here against the same pilot vocabulary.  The two
`*_unsat` theorems at the end of the file prove no body can
satisfy either hypothesis shape at all. -/

fbm_effect slip_old_effect slipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R QB B == .. S B
fbm_effect dip_old_effect dipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A
  allow [dipProg, slip_old_effect]
example (defs : Defs) (A QB : Int) (R qq : Stack)
    (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    Spec sipProg
      (fun st qu _ _ acts d => st = QB :: A :: R ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: S ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fail_if_success fbm_verify_sealed [sipProg, over_effect, slip_old_effect]
  fbm_verify

/-! ## Experiment 2: bound-rest stack-form hypothesis seals

Every `*_bound_effect` below is the theorem a patched emitter
would emit for the same `@effect` text: identical statement,
`hbody` quantifying only over `qq0` with the slot rests bound
(`st = R` / `st = A :: R`, `s' = S` / `s' = T` for the second
`branch` arm, whose output rest the current translation also
gets wrong by naming the universal `S0`).

The queue quantifier is load-bearing, measured: the weaker
`qu = qq` form (no quantifier, as the `eval` macro emits)
fails `slip`'s own proof, because `q<` puts the preserved
element on the queue and the body runs at `qu = B :: qq`,
which a `qu = qq` hypothesis does not cover.  Quantify the
queue, bind the rests.

`bi`/`bi2` need no prover change either: their value-form
hypotheses (`∀ R0 qq0, A :: R0 → C :: R0`) instantiate at the
bound rest (`R0 := R`, `S := C :: R`) through the existing
`okBody` commit plus main-loop intro/assumption path. -/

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
fbm_effect dipd_bound_effect dipdProg lit0 with (lit0 : Int) (B_body : List Tok) (S : Stack)
    (hlookupLit0 : lookup defs lit0 = some dipProg)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A B QB == .. S A B
  allow [dipdProg, dip_bound_effect]
fbm_effect run_bound_effect runProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R QB == .. S QB
  allow [runProg, slip_bound_effect]
fbm_effect sip_bound_effect sipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A
  allow [sipProg, over_effect, slip_bound_effect]
fbm_effect sipd_bound_effect sipdProg lit0 with (lit0 : Int) (B_body : List Tok) (S : Stack)
    (hlookupLit0 : lookup defs lit0 = some sipProg)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB C == .. S A C
  allow [sipdProg, dip_bound_effect, sip_bound_effect]
fbm_effect bi_bound_effect biProg lit0 with (lit0 : Int) (B_body C_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some sipProg)
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs))
    (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (D) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB QC == .. R C D
  allow [biProg, sipd_bound_effect, dig_effect, slip_bound_effect]
fbm_effect bi2_bound_effect bi2Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (B_body C_body : List Tok)
    (hlookupLit0 : lookup defs lit0 = some dup2Prog)
    (hlookupLit1 : lookup defs lit1 = some [Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval, Tok.swap, Tok.qpush, Tok.swap, Tok.qpull])
    (hlookupQB : lookup defs QB = some B_body)
    (hlookupQC : lookup defs QC = some C_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (B) :: (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs))
    (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body
      (fun st qu _ _ acts d => st = (B) :: (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (D) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A B QB QC == .. R C D
  allow [bi2Prog, dup2_effect, dip_bound_effect, bury_effect]
def or__elseProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def and__alsoProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3

-- `or_else`/`and_also`: ambient only, and placed before
-- `choose_bound_effect`/`branch_bound_effect_*` to mirror
-- core.ff declaration order.  Sealed, both fail at
-- `chooseProg` (free-flag `branch`, class 3) even with
-- `branch_bound_effect_1/2` added to the allowance; the
-- quotation (`dip`/`sip`) part composes.  Ambiently with
-- `choose_bound_effect` already in the environment both also
-- fail (measured): the prover commits the `choose` composition
-- at the free flag and strands a
-- `lookup defs (if B = 0 then lit2 else lit1) = ...` goal, so
-- reordering `choose`/`branch` before `or_else` in core.ff is
-- not a safe way to put `branch` in their allowances.  See
-- design doc.
fbm_effect or_else_bound_effect or__elseProg lit0 lit1 lit2 lit3 requires (((B = 0) ∨ (B = 1)) ∧ ((C = 0) ∨ (C = 1))) with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1]) (hlookupLit2 : lookup defs lit2 = some [Tok.eval]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) : A QB QC == (if (B ≠ 0) then 1 else C)

fbm_effect and_also_bound_effect and__alsoProg lit0 lit1 lit2 lit3 requires (((B = 0) ∨ (B = 1)) ∧ ((C = 0) ∨ (C = 1))) with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.eval]) (hlookupLit2 : lookup defs lit2 = some [Tok.drop, Tok.drop, Tok.push 0]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) : A QB QC == (if (B ≠ 0) then C else 0)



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

def trueProg : List Tok := [Tok.push 1]
def falseProg : List Tok := [Tok.push 0]
def drop2Prog : List Tok := [Tok.drop] ++ [Tok.drop]
def zero_x3fProg : List Tok := [Tok.push 0] ++ [Tok.eq]
def notProg : List Tok := zero_x3fProg
def nz_x3fProg : List Tok := zero_x3fProg ++ notProg
def truthy_x3fProg : List Tok := nz_x3fProg
def andProg : List Tok := [Tok.mul] ++ truthy_x3fProg
def sort2Prog (lit0 : Int) : List Tok := dup2Prog ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.cond]
def between_x3fProg (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.swap] ++ dupdProg ++ [Tok.lt] ++ buryProg ++ [Tok.lt] ++ andProg
def bxorProg : List Tok := dup2Prog ++ [Tok.lnot] ++ [Tok.land] ++ rotProg ++ [Tok.lnot] ++ [Tok.land] ++ [Tok.lor]

fbm_effect true_effect trueProg :  == 1
fbm_effect false_effect falseProg :  == 0
fbm_effect drop2_effect drop2Prog : A B ==
fbm_effect zero_x3f_effect zero_x3fProg : N == (if (N = 0) then 1 else 0)
fbm_effect not_effect notProg : F == (if (F = 0) then 1 else 0)
  allow [notProg, zero_x3f_effect]
fbm_effect nz_x3f_effect nz_x3fProg : N == (if (N ≠ 0) then 1 else 0)
  allow [nz_x3fProg, zero_x3f_effect, not_effect]
fbm_effect truthy_x3f_effect truthy_x3fProg : N == (if (N ≠ 0) then 1 else 0)
  allow [truthy_x3fProg, nz_x3f_effect]
fbm_effect and_effect andProg with (C0 : Int) (hC0 : C0 = (if ((A * B) ≠ 0) then 1 else 0)) : A B == C0
  allow [andProg, truthy_x3f_effect]
fbm_effect sort2_effect sort2Prog lit0 with (lit0 : Int) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) (hC1 : C1 = (if (A < B) then A else B)) : A B == C1 C0
  allow [sort2Prog, dup2_effect]
-- `between?` seals with `and_effect` in the allowance; the
-- emitter omits it today only because `and` is declared after
-- `between?` in core.ff (declared-before allowance rule).
fbm_effect between_bound_effect between_x3fProg lit0 lit1 with (lit0 : Int) (lit1 : Int) (C0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupLit1 : lookup defs lit1 = some (sort2Prog lit0)) (hC0 : C0 = (if (LO < HI) then (if ((LO < N) ∧ (N < HI)) then 1 else 0) else (if ((HI < N) ∧ (N < LO)) then 1 else 0))) : LO HI N == C0
  allow [between_x3fProg, sort2_effect, dip_bound_effect, dupd_effect, bury_effect, and_effect]
fbm_effect bxor_bound_effect bxorProg : A B == (xor (A) (B))
  allow [bxorProg, dup2_effect, rot_effect]
/-! ## Experiment 3: vacuity of the old form, satisfiability of the new -/

/-- Old stack-form `hbody` is unsatisfiable for every body:
fix `R0 = []`, vary `S0 = [1]` vs `[2]`; fuel monotonicity
(`execQ_ok_mono`) makes the two executions collide. -/
theorem old_stack_hbody_unsat (body : List Tok) (defs : Defs) :
    ¬ ∀ (R0 S0 qq0 : Stack), Spec body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
  intro h
  obtain ⟨f1, s1, q1, a1, d1, hp1, he1⟩ :=
    h [] [1] [] [] [] [] [] [] defs [] [] ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, a2, d2, hp2, he2⟩ :=
    h [] [2] [] [] [] [] [] [] defs [] [] ⟨rfl, rfl, rfl, rfl⟩
  have e1 := he1 [] []
  have e2 := he2 [] []
  rw [hp1.1, hp1.2.1, hp1.2.2.1] at e1
  rw [hp2.1, hp2.2.1, hp2.2.2.1] at e2
  simp only [List.append_nil] at e1 e2
  have m1 := execQ_ok_mono (fuel := f1) (fuel' := f1 + f2) (by omega)
    body [] [] [] [] [] defs [1] [] [] d1 e1
  have m2 := execQ_ok_mono (fuel := f2) (fuel' := f1 + f2) (by omega)
    body [] [] [] [] [] defs [2] [] [] d2 e2
  rw [m1] at m2
  simp at m2

/-- Sip-shaped old `hbody` likewise (fix `R0 = []`, vary `S0`). -/
theorem old_sip_hbody_unsat (body : List Tok) (defs : Defs) (A : Int) :
    ¬ ∀ (R0 S0 qq0 : Stack), Spec body
      (fun st qu _ _ acts d => st = A :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
  intro h
  obtain ⟨f1, s1, q1, a1, d1, hp1, he1⟩ :=
    h [] [1] [] [] [] [] [] [] defs [A] [] ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, a2, d2, hp2, he2⟩ :=
    h [] [2] [] [] [] [] [] [] defs [A] [] ⟨rfl, rfl, rfl, rfl⟩
  have e1 := he1 [] []
  have e2 := he2 [] []
  rw [hp1.1, hp1.2.1, hp1.2.2.1] at e1
  rw [hp2.1, hp2.2.1, hp2.2.2.1] at e2
  simp only [List.append_nil] at e1 e2
  have m1 := execQ_ok_mono (fuel := f1) (fuel' := f1 + f2) (by omega)
    body [A] [] [] [] [] defs [1] [] [] d1 e1
  have m2 := execQ_ok_mono (fuel := f2) (fuel' := f1 + f2) (by omega)
    body [A] [] [] [] [] defs [2] [] [] d2 e2
  rw [m1] at m2
  simp at m2

-- The bound-rest hypothesis is satisfiable: concrete body
-- `[dup]` at `R = [A]`, `S = [A, A]`, any queue picture.  A
-- caller with a concrete quotation can supply it, which no
-- caller can do for the old form above.
example (defs : Defs) (A : Int) :
    ∀ (qq0 : Stack), Spec [Tok.dup]
      (fun st qu _ _ acts d => st = [A] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [A, A] ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
  intro qq0
  fbm_verify

-- External caller composing through sip_b sealed, concrete
-- quotation body supplied via its hbody (frame A preserved):
-- caller word `over sip` shape is sip itself; instead a caller
-- `dip` under a preserved element: prog = [swap] ++ sipProg is
-- not a lib word; use sipd-shaped caller already proved. Here:
-- a caller whose body is `slip` under frame: Spec slipProg goal
-- closed by slip_bound_effect with a value-form body hypothesis.
example (defs : Defs) (A QB B : Int) (R qq : Stack)
    (B_body : List Tok)
    (hlookupQB : lookup defs QB = some B_body)
    (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (A) :: (A) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    Spec slipProg
      (fun st qu _ _ acts d => st = B :: QB :: A :: R ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: A :: A :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify_sealed [slip_bound_effect]
