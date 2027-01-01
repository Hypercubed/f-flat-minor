/- Sealed-definitions probe (sealed-definitions task 1.2, 2026-12-20).

   Enforcement-mechanism experiments for design D2/D3: allowance
   encoding, candidate restriction, permitted-unfolding check,
   `simp only` over a named set vs `simp_all`, and whether sealed
   `Prog` definitions should carry Lean's `irreducible` attribute.

   This file is a probe, not library code: nothing imports it, the
   gate does not run it. The mid-chain composition spike itself
   lives in `Fbm/Prover.lean` (`FbmVerify.tryMidChainSplit`,
   default-on, gate-identical verdicts; see design.md probe
   section). Check with:
     cd lean-proof && lake env lean probes/sealed-probe.lean

   Pilot words model core.ff shuffles exactly as the emitter
   generates them (append chains of `Prog` constants):
   slip/swapd/dupd token bodies, dip/over/dig/bury/rot/dup2/sip
   composed of public callees. -/
import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

/-! ## Pilot vocabulary (core.ff shapes) -/

def slipProg : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
def swapdProg : List Tok := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]
def dupdProg : List Tok := [Tok.qpush] ++ [Tok.dup] ++ [Tok.qpull]
def dipProg : List Tok := [Tok.swap] ++ slipProg
def overProg : List Tok := dupdProg ++ [Tok.swap]
def buryProg : List Tok := [Tok.swap] ++ swapdProg
def rotProg : List Tok := buryProg ++ [Tok.swap]
def dup2Prog : List Tok := overProg ++ overProg
def sipProg : List Tok := overProg ++ slipProg

fbm_effect slip_effect slipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R QB B == .. S B
fbm_effect swapd_effect swapdProg : A B QB == B A QB
fbm_effect dupd_effect dupdProg : A QB == A A QB
fbm_effect dip_effect dipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A
fbm_effect over_effect overProg : A B == A B A
fbm_effect bury_effect buryProg : A B C == C A B
fbm_effect rot_effect rotProg : A B C == C B A
fbm_effect dup2_effect dup2Prog : A B == A B A B
fbm_effect sip_effect sipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A

/-! ## Experiment 1: `irreducible` on sealed `Prog` definitions

Question (design D3): should generated sealed `Prog` definitions
carry `irreducible`, with the owning proof reopening its own?

Findings encoded below as compiling checks:

1. Callee composition survives: `Spec.seq over_effect ...` and
   whole-shape `apply over_effect` unify `overProg` syntactically,
   no unfolding needed.
2. Peeling dies: `whnf`/`isDefEq` at default transparency do not
   unfold an irreducible `Prog`, so `headTok` sees a stuck head
   and the token-peeling path (the current leakage mechanism)
   cannot traverse it. `rfl` through the definition fails.
3. Explicit forms still open it: `unfold`/`simp only [overProg]`
   use equation lemmas, which `irreducible` does not block. So
   `irreducible` is not a seal against `@by-proof` text; the
   static audit (task 1.3) remains necessary either way.
4. The owning proof breaks too: its own body is exactly what it
   must peel. Reopening works via a scoped/local attribute
   change around the owning theorem, or `with_unfolding_all`
   around the tactic -- but both reopen *every* irreducible
   definition in scope, callees included, unless the attribute
   is toggled per definition per theorem (emitter-emitted
   `attribute [local reducible] ownProg` in a section per word,
   restored after). That is emitter + macro churn on every
   generated theorem, and it interacts with snapshot segment
   progs and `fbm_peel` in proof macros.

Decision recorded in design.md: do not adopt `irreducible` in the
initial introduction. Enforcement is allowance-based inside
`fbm_verify` (candidate restriction + permitted-unfolding check +
mid-chain composition); `irreducible` adds no `@by-proof`
protection (point 3) and taxes every owning proof (point 4).
Revisit only if non-`fbm_verify` elaboration (e.g. `simp_all`
in proof macros) is measured traversing sealed definitions
outside the audit's static forms. -/

section IrreducibleExperiment
def slip2Prog : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
attribute [local irreducible] overProg dup2Prog slip2Prog

-- (2) Definitional unfolding is blocked at default transparency:
-- `rfl` through the definition fails, `with_unfolding_all` opens it.
example : overProg = dupdProg ++ [Tok.swap] := by
  fail_if_success rfl
  with_unfolding_all rfl

-- (1) Callee composition survives: whole-shape apply and
-- `Spec.seq` composition unify `overProg` syntactically.
example (defs : Defs) (A B : Int) (rest qq : Stack) :
    Spec overProg
      (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: B :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
  over_effect defs A B rest qq

example (defs : Defs) (A B : Int) (rest qq : Stack) :
    Spec (overProg ++ overProg)
      (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: A :: B :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
  Spec.seq (over_effect defs A B rest qq) (over_effect defs B A (A :: rest) qq)

-- (3) Explicit unfolding forms still open it (equation lemmas are
-- not blocked by `irreducible`): the `@by-proof` static audit
-- remains necessary with or without the attribute.
example : overProg = dupdProg ++ [Tok.swap] := by
  unfold overProg
  rfl
example : overProg = dupdProg ++ [Tok.swap] := by
  simp only [overProg]

-- (4) The owning proof breaks when its body head is a token
-- list: peeling its own irreducible body via `fbm_verify` fails
-- (head token stuck at default transparency). Reopening works
-- (`with_unfolding_all`, or a per-definition local attribute
-- toggle around the owning theorem) but reopens callees too /
-- churns every generated theorem; see design.md.
example (defs : Defs) (QB B : Int) (rest qq : Stack)
    (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    Spec slip2Prog
      (fun st qu _ _ acts d => st = B :: QB :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: S ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fail_if_success fbm_verify
  with_unfolding_all fbm_verify

end IrreducibleExperiment

-- After the section, reducibility is restored (scoped attribute):
-- the same owning proof closes by bare `fbm_verify` again. Note
-- this also proves the pilot theorems above were proved with the
-- composition spike active (dup2/sip compose callees mid-chain).
example (defs : Defs) (A B : Int) (rest qq : Stack) :
    Spec dup2Prog
      (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: A :: B :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify

/-! ## Experiment 2: allowance encoding + enforcement pilot

Encoding chosen: a trailing flat name list on `fbm_effect`,
`allow [ownProg, callee_effect, simpLemma, ...]`, passed by the
macro to `fbm_verify_sealed [...]`, which partitions it by
environment kind (definition = may unfold, `Spec`-family theorem
= candidate callee, other theorem = ruleset lemma). One list, no
second copy for the audit to drift from; the emitter computes it
(task 2.2), authors never maintain it (the 2026-12-01 stale
dep-list lesson). Trailing position keeps every existing
`stx.getArg` index in the macro stable.

Rejected encodings, with reasons: a parametric attribute on the
theorem is applied only after the declaration elaborates, so the
proof tactic cannot read it while proving; an environment
extension keyed by theorem name cannot be read by the tactic
either (no declaration name is available in tactic state), and
keying by own `Prog` is ambiguous for sibling effects
(`branch_effect_1`/`_2`, snapshot segments). Syntax is the only
channel that reaches the tactic with the theorem's identity
already resolved.

Enforcement wired in the pilot (`FbmVerify.run` with an
allowance): candidate callees restricted to the allowance,
permitted-unfolding check refusing to peel a sealed head
definition (whole-program or append-chain head) with an error
naming it, `simp_all only` over the default ruleset plus
allowance simp names (including `fbm_side_close`), and ambient
equation/`Ne` lemma search restricted to allowance names.
Not yet wired: `@by-induction` skeletons and `@by-proof` bodies
(the macro rejects `allow` there rather than silently ignoring
it), and nested bare `fbm_verify` inside a sealed proof (proof
macros), which remains ambient -- the static audit's job. -/

-- Shuffle-heavy core slice, sealed: each caller composes its
-- direct callees through their effects mid-chain.
fbm_effect over_sealed_effect overProg : A B == A B A
  allow [overProg, dupd_effect]
fbm_effect bury_sealed_effect buryProg : A B C == C A B
  allow [buryProg, swapd_effect]
fbm_effect rot_sealed_effect rotProg : A B C == C B A
  allow [rotProg, bury_effect]
fbm_effect dup2_sealed_effect dup2Prog : A B == A B A B
  allow [dup2Prog, over_effect]
fbm_effect dip_sealed_effect dipProg with (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
  .. R A QB == .. S A
  allow [dipProg, slip_effect]
-- Caveat, measured: `sip` does NOT seal today. After composing
-- `over`, the remaining `slipProg` goal cannot apply
-- `slip_effect`: its quotation-body hypothesis
-- (`∀ R0 S0 qq0, Spec B_body (st = R0) (s' = S0)`) is not
-- supplyable from `sip`'s body contract
-- (`st = A :: R0`), because the frame below the preserved `A`
-- is not universally quantified in the right shape. Peeling
-- `slip` uses the body contract at the concrete eval frame.
-- This is a contract-vocabulary gap for quotation combinators
-- (frame-polymorphic body hypotheses), not an automation gap:
-- enforcement for `sip`/`bi`-shaped words waits on that, or on
-- a snapshot at the eval point. Ambient proof still closes.
example (defs : Defs) (A QB : Int) (R qq : Stack)
    (B_body : List Tok) (S : Stack)
    (hlookupQB : lookup defs QB = some B_body)
    (hbody : ∀ (R0 S0 qq0 : Stack), Spec B_body
      (fun st qu _ _ acts d => st = (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = S0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    Spec sipProg
      (fun st qu _ _ acts d => st = QB :: A :: R ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: S ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fail_if_success fbm_verify_sealed [sipProg, over_effect, slip_effect]
  fbm_verify

-- Negative: allowance without the direct callee's effect must
-- fail (permitted-unfolding check names `overProg`; message
-- captured in design.md), not peel through it.
example (defs : Defs) (A B : Int) (rest qq : Stack) :
    Spec dup2Prog
      (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: A :: B :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fail_if_success fbm_verify_sealed [dup2Prog]
  fail_if_success fbm_verify_sealed [dup2Prog, dupd_effect]
  fbm_verify_sealed [dup2Prog, over_effect]

-- Negative: unknown allowance name is a clean error.
example (defs : Defs) (A B : Int) (rest qq : Stack) :
    Spec dup2Prog
      (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: A :: B :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fail_if_success fbm_verify_sealed [dup2Prog, noSuchEffect]
  fbm_verify_sealed [dup2Prog, over_effect]

-- Ruleset restriction bites: a pure goal needing an ambient
-- simp lemma outside the default ruleset (`List.length_append`)
-- does not close sealed, and closes ambiently.
example (xs ys : List Int) :
    (xs ++ ys).length = xs.length + ys.length := by
  fail_if_success fbm_verify_sealed []
  simp

-- ...while the same goal closes sealed once the lemma is named
-- in the allowance (the `@ruleset` mechanism in miniature).
example (xs ys : List Int) :
    (xs ++ ys).length = xs.length + ys.length := by
  fbm_verify_sealed [List.length_append]

/-! ## Stage 1: if-then post reconciliation (probe resisting class 1)

Core `not`/`zero?`/`truthy?` tails modelled exactly as the
emitter generates them (C-lifted `C0`/`hC0` posts for
`!=`/`<=`/`>=`/`and`/`or`/`nand`/`nor`, ite post for `nz?`,
exact post for `empty?`). Each word is proved ambiently and
sealed with an allowance listing only its own `Prog` and the
tail callee's effect: the sealed proofs compose the tail
through `Spec.conseq` (`FbmVerify.tryAutoCalleeConseq`,
binders instantiated from the goal pre picture) instead of
peeling it, which the permitted-unfolding check would refuse.
`empty?` additionally exercises `Spec.toExact` +
`SpecExact.conseq` (`zero?` is a `Spec` callee under an exact
`depth` head). -/

def zero_x3fProg : List Tok := [Tok.push 0] ++ [Tok.eq]
def notProg : List Tok := zero_x3fProg
def nz_x3fProg : List Tok := zero_x3fProg ++ notProg
def truthy_x3fProg : List Tok := nz_x3fProg
def _x21_x3dProg : List Tok := [Tok.eq] ++ notProg
def _x3c_x3dProg : List Tok := [Tok.gt] ++ notProg
def _x3e_x3dProg : List Tok := [Tok.lt] ++ notProg
def andProg : List Tok := [Tok.mul] ++ truthy_x3fProg
def orProg : List Tok := [Tok.add] ++ truthy_x3fProg
def nandProg : List Tok := [Tok.mul] ++ zero_x3fProg
def norProg : List Tok := [Tok.add] ++ zero_x3fProg
def empty_x3fProg : List Tok := [Tok.depth] ++ zero_x3fProg

fbm_effect zero_x3f_effect zero_x3fProg : N == (if (N = 0) then 1 else 0)
fbm_effect not_effect notProg : F == (if (F = 0) then 1 else 0)
fbm_effect nz_x3f_effect nz_x3fProg : N == (if (N ≠ 0) then 1 else 0)
fbm_effect truthy_x3f_effect truthy_x3fProg : N == (if (N ≠ 0) then 1 else 0)

fbm_effect ne_stage1_effect _x21_x3dProg with (C0 : Int) (hC0 : C0 = (if (A ≠ B) then 1 else 0)) : A B == C0
fbm_effect ne_stage1_sealed_effect _x21_x3dProg with (C0 : Int) (hC0 : C0 = (if (A ≠ B) then 1 else 0)) : A B == C0
  allow [_x21_x3dProg, not_effect]
fbm_effect le_stage1_effect _x3c_x3dProg with (C0 : Int) (hC0 : C0 = (if (A > B) then 0 else 1)) : A B == C0
fbm_effect le_stage1_sealed_effect _x3c_x3dProg with (C0 : Int) (hC0 : C0 = (if (A > B) then 0 else 1)) : A B == C0
  allow [_x3c_x3dProg, not_effect]
fbm_effect ge_stage1_effect _x3e_x3dProg with (C0 : Int) (hC0 : C0 = (if (A < B) then 0 else 1)) : A B == C0
fbm_effect ge_stage1_sealed_effect _x3e_x3dProg with (C0 : Int) (hC0 : C0 = (if (A < B) then 0 else 1)) : A B == C0
  allow [_x3e_x3dProg, not_effect]
fbm_effect and_stage1_effect andProg with (C0 : Int) (hC0 : C0 = (if ((A * B) ≠ 0) then 1 else 0)) : A B == C0
fbm_effect and_stage1_sealed_effect andProg with (C0 : Int) (hC0 : C0 = (if ((A * B) ≠ 0) then 1 else 0)) : A B == C0
  allow [andProg, truthy_x3f_effect]
fbm_effect or_stage1_effect orProg with (C0 : Int) (hC0 : C0 = (if ((A + B) ≠ 0) then 1 else 0)) : A B == C0
fbm_effect or_stage1_sealed_effect orProg with (C0 : Int) (hC0 : C0 = (if ((A + B) ≠ 0) then 1 else 0)) : A B == C0
  allow [orProg, truthy_x3f_effect]
fbm_effect nand_stage1_effect nandProg with (C0 : Int) (hC0 : C0 = (if ((A * B) = 0) then 1 else 0)) : A B == C0
fbm_effect nand_stage1_sealed_effect nandProg with (C0 : Int) (hC0 : C0 = (if ((A * B) = 0) then 1 else 0)) : A B == C0
  allow [nandProg, zero_x3f_effect]
fbm_effect nor_stage1_effect norProg with (C0 : Int) (hC0 : C0 = (if ((A + B) = 0) then 1 else 0)) : A B == C0
fbm_effect nor_stage1_sealed_effect norProg with (C0 : Int) (hC0 : C0 = (if ((A + B) = 0) then 1 else 0)) : A B == C0
  allow [norProg, zero_x3f_effect]
fbm_effect nz_stage1_sealed_effect nz_x3fProg : N == (if (N ≠ 0) then 1 else 0)
  allow [nz_x3fProg, zero_x3f_effect, not_effect]
fbm_effect empty_stage1_effect empty_x3fProg exact : .. R == .. R (if ((R.length : Int) = 0) then 1 else 0)
fbm_effect empty_stage1_sealed_effect empty_x3fProg exact : .. R == .. R (if ((R.length : Int) = 0) then 1 else 0)
  allow [empty_x3fProg, zero_x3f_effect]
