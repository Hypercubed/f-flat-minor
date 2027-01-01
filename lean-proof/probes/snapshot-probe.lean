/- Snapshot probe (snapshot change task 1.1, 2026-12-20).

   Hand-written segment obligations and composition for the three
   shapes the design names: `rot` with a snapshot after `bury`, a
   branch word (`choose`) with snapshots after the merge on each
   path, and a recursive countdown (modeled on `_loop`/`!`) with an
   invariant snapshot and `decreases` before the recursive call.
   Plus the strong-form variants: equation `ensures` (C-var pattern)
   and inequality `ensures` (existential midpoint).

   This file is a probe, not library code: nothing imports it, the
   gate does not run it, and it changes no prover behaviour. Check
   with:  cd lean-proof && lake env lean probes/snapshot-probe.lean

   Segment obligations are stated with `fbm_effect` exactly as the
   emitter would emit them, so default segment automation strength
   is measured, not assumed. -/
import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
attribute [-simp] Order.lt_two_iff

/-! ## Candidate additional lemma: `Spec.seqMid`

`Spec.seq` pins the midpoint with exact equalities, which covers
exact-picture snapshots and equation-`ensures` snapshots (C-var
pattern below). A snapshot whose `ensures` is not an equation
(e.g. an invariant `0 < W'`) puts a fact in the midpoint that
equalities cannot carry; the midpoint must be a predicate.
`Spec.seqMid` is that generalization, proved here in the probe.
Recommendation: land it in `Fbm/Prover.lean` with the snapshot
implementation, not before. -/
theorem Spec.seqMid {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {mid : Stack → Stack → List IOAction → Defs → Prop}
    (h1 : Spec p1 pre mid)
    (h2 : Spec p2 (fun s q _ _ acts defs => mid s q acts defs) post) :
    Spec (p1 ++ p2) pre post := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨f1, s1, q1, a1, d1, hm, hu1⟩ := h1 R qq inp orc acts defs s q hpre
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ := h2 R qq inp orc a1 d1 s1 q1 hm
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 (s ++ R) (q ++ qq) inp1 orc1 acts defs
      (s1 ++ R) (q1 ++ qq) a1 d1 (hu1 inp1 orc1) (fun i o => hu2 i o)⟩

/-! ## Shape 1: `rot` with a snapshot after `bury`

`rot: bury swap`, snapshot picture `C A B` after `bury`. Both
segments close by default automation; composition is existing
`Spec.seq`, no new lemma. -/
def slipProg : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
def swapdProg : List Tok := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]
def buryProg : List Tok := [Tok.swap] ++ swapdProg
def rotProg : List Tok := buryProg ++ [Tok.swap]

fbm_effect rot_snapshot_after_bury buryProg : A B C == C A B
fbm_effect rot_final_segment [Tok.swap] : C A B == C B A

theorem rot_via_snapshot : ∀ (defs : Defs) (A B C : ℤ) (rest qq : Stack),
    Spec rotProg (fun st qu _ _ acts d => st = C :: B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: B :: C :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  intro defs A B C rest qq
  exact Spec.seq (rot_snapshot_after_bury defs A B C rest qq)
    (rot_final_segment defs C A B rest qq)

/-! ## Strong form, equation `ensures`

Word `dup2 + *` with snapshot `A B W' ensures W' = A + B`. The
emitter's existing C-var pattern (as for `sort2`) turns the witness
into a shared binder `C0` with `hC0 : C0 = A + B`; both segment
theorems carry the binder, the midpoint stays exact equalities,
and `Spec.seq` composes. No new lemma. -/
def dupdProg : List Tok := [Tok.qpush] ++ [Tok.dup] ++ [Tok.qpull]
def overProg : List Tok := dupdProg ++ [Tok.swap]
def dup2Prog : List Tok := overProg ++ overProg
def seg1Prog : List Tok := dup2Prog ++ [Tok.add]
def wordProg : List Tok := seg1Prog ++ [Tok.mul]

fbm_effect seg1 seg1Prog with (C0 : Int) (hC0 : C0 = A + B) : A B == A B C0
fbm_effect seg2 [Tok.mul] with (C0 : Int) (hC0 : C0 = A + B) (C1 : Int) (hC1 : C1 = B * C0) : A B C0 == A C1

theorem word_via_snapshot : ∀ (defs : Defs) (A B : ℤ) (rest qq : Stack),
    Spec wordProg (fun st qu _ _ acts d => st = B :: A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (B * (A + B)) :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  intro defs A B rest qq
  exact Spec.seq (seg1 defs A B rest qq (A + B) rfl)
    (seg2 defs A B rest qq (A + B) rfl (B * (A + B)) rfl)

/-! ## Strong form, inequality `ensures`

Snapshot `N W' ensures W' = N + 1 ∧ 0 < W'` after `dup ++`: the
midpoint is an existential with facts, stated as a raw `Spec`
(`fbm_effect` has no syntax for this shape; the emitter would emit
the `Spec` statement directly or via a sibling segment
declaration). Bare `fbm_verify` closes the segment, and
`Spec.seqMid` is the composition lemma this shape needs. -/
theorem seg1_ineq (defs : Defs) (N : ℤ) (rest qq : Stack) (hN : 0 ≤ N) :
    Spec ([Tok.dup] ++ [Tok.push 1] ++ [Tok.add])
      (fun st qu _ _ acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => ∃ W, s' = W :: N :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs ∧ W = N + 1 ∧ 0 < W) := by
  fbm_verify

/-! ## Shape 2: branch word `choose`

`choose: rot [swap] ? drop`. Snapshot after `rot` (picture
`B A F`), snapshot after the merge, final `drop` segment. The
merge picture differs per path (`A B` if `F ≠ 0`, `B A` if
`F = 0`), so segment obligations are per branch case, composed
with `Spec.seq` each. All segments close by default automation,
including the cond segment given the arm lookup.

Note: segment programs need named `Prog` definitions. A
parenthesized prog expression applied to a literal argument
(`([Tok.push lit0] ++ [Tok.cond]) lit0`) elaborates with a
`sorry` program instead of erroring, so the emitter must emit a
named segment `Prog` def per segment, as it already does per word.

Also note: composition does not go through `branch`'s effect
theorems. Their quotation hypothesis is
`∀ R0 S0 qq0, Spec B_body (st = R0) (s' = S0)` with `S0`
universally quantified independently, which no concrete arm can
supply; in-arm segment obligations instead plug into
`Spec.cond_nonzero`'s concrete `hbody` (shape 3), or the cond
segment is proved by automation peeling the arm, as here. -/
def chooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def chooseCondProg (lit0 : Int) : List Tok := [Tok.push lit0] ++ [Tok.cond]

fbm_effect choose_seg1 rotProg : F A B == B A F
fbm_effect choose_seg2_ne chooseCondProg lit0 requires (F ≠ 0)
  with (lit0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : B A F == A B
fbm_effect choose_seg2_eq chooseCondProg lit0 requires (F = 0)
  with (lit0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : B A F == B A
fbm_effect choose_seg3_ne [Tok.drop] : A B == A
fbm_effect choose_seg3_eq [Tok.drop] : B A == B

theorem choose_via_snapshots_ne (defs : Defs) (F A B : ℤ) (rest qq : Stack)
    (lit0 : Int) (hlookup : lookup defs lit0 = some [Tok.swap]) (hF : F ≠ 0) :
    Spec (chooseProg lit0)
      (fun st qu _ _ acts d => st = B :: A :: F :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  rw [show chooseProg lit0 = rotProg ++ (chooseCondProg lit0 ++ [Tok.drop]) by
        simp [chooseProg, chooseCondProg, List.append_assoc]]
  refine Spec.seq (choose_seg1 defs F A B rest qq) ?_
  exact Spec.seq (choose_seg2_ne defs B A F rest hF qq lit0 hlookup)
    (choose_seg3_ne defs A B rest qq)

theorem choose_via_snapshots_eq (defs : Defs) (F A B : ℤ) (rest qq : Stack)
    (lit0 : Int) (hlookup : lookup defs lit0 = some [Tok.swap]) (hF : F = 0) :
    Spec (chooseProg lit0)
      (fun st qu _ _ acts d => st = B :: A :: F :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  rw [show chooseProg lit0 = rotProg ++ (chooseCondProg lit0 ++ [Tok.drop]) by
        simp [chooseProg, chooseCondProg, List.append_assoc]]
  refine Spec.seq (choose_seg1 defs F A B rest qq) ?_
  exact Spec.seq (choose_seg2_eq defs B A F rest hF qq lit0 hlookup)
    (choose_seg3_eq defs B A rest qq)

/-! ## Shape 3: recursive countdown with invariant snapshot + `decreases`

`cd: dup [ -- cd ] ?`, effect `N == 0 requires 0 <= N`, modeled on
`_loop`'s `dup [..] ?` shape (real `!` adds a `branch` layer whose
effect hypothesis cannot be supplied, per shape 2's note; the
segment structure is otherwise the same). Snapshot inside the arm
before the recursive call: picture `N-1`, `ensures 0 <= N-1`,
`decreases N-1`. The arm obligation is segment-composed
(`[--]` segment, then recursive-call segment via the induction
hypothesis through `Spec.call`) and plugs into
`Spec.cond_nonzero`. The `decreases` obligation
(`(N-1).toNat < N.toNat`) discharges by `omega` from the branch
fact `N ≠ 0` and `requires 0 <= N`. -/
def cdProg (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0] ++ [Tok.cond]
def cdPrefixProg (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0]

-- NB: `fbm_effect ... : N == N N lit0` misparses (duplicate output
-- variable reads as application), so this segment is a raw Spec.
theorem cd_prefix (defs : Defs) (N : ℤ) (rest qq : Stack) (lit0 : Int) :
    Spec (cdPrefixProg lit0)
      (fun st qu _ _ acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = lit0 :: N :: N :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  unfold cdPrefixProg
  fbm_verify
fbm_effect cd_arm_prefix ([Tok.push 1] ++ [Tok.sub]) : N == N-1

theorem cd_spec (defs : Defs) (self lit0 : Int)
    (hself : lookup defs self = some (cdProg lit0))
    (harm : lookup defs lit0 = some [Tok.push 1, Tok.sub, Tok.call self]) :
    ∀ (m : Nat) (N : Int) (rest qq : Stack), 0 ≤ N → N.toNat = m →
      Spec (cdProg lit0)
        (fun st qu _ _ acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = 0 :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  intro m
  induction m using Nat.strong_induction_on with
  | _ m ih =>
    intro N rest qq hN hm
    by_cases hNz : N = 0
    · subst hNz
      rw [show cdProg lit0 = cdPrefixProg lit0 ++ [Tok.cond] by simp [cdProg, cdPrefixProg]]
      refine Spec.seq (cd_prefix defs 0 rest qq lit0) ?_
      exact Spec.cond_zero (F := (0 : Int)) (R := (0 : Int) :: rest) (qq := qq) rfl
    · have hN1 : 0 ≤ N - 1 := by omega
      have hdec : (N - 1).toNat < m := by
        rw [← hm]; omega
      have harmSpec : Spec [Tok.push 1, Tok.sub, Tok.call self]
          (fun st qu _ _ acts d => st = N :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
          (fun s' q' acts' d' => s' = 0 :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
        rw [show [Tok.push 1, Tok.sub, Tok.call self]
              = ([Tok.push 1] ++ [Tok.sub]) ++ [Tok.call self] by simp]
        refine Spec.seq (cd_arm_prefix defs N rest qq) ?_
        exact Spec.call hself (ih (N - 1).toNat hdec (N - 1) rest qq hN1 rfl)
      rw [show cdProg lit0 = cdPrefixProg lit0 ++ [Tok.cond] by simp [cdProg, cdPrefixProg]]
      refine Spec.seq (cd_prefix defs N rest qq lit0) ?_
      exact Spec.cond_nonzero hNz harm harmSpec
