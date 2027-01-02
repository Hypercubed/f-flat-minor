import Fbm.Interp
import Fbm.Arith
import Lean

/- Phase 6 composition lemmas (Nov 21, 2026):
   `execQ_ok_mono` — fuel monotonicity: a program that
   succeeds with `fuel` succeeds with the same result with
   any larger fuel. `execQ_append` — running `p1 ++ p2`
   is running `p1`, then `p2` on the result. Both are
   proved by induction (on fuel / on `p1`); the case split
   follows `execQ`'s cases. `execQ_append`'s second
   hypothesis is universally quantified over the leftover
   input/oracle, because `execQ`'s `ok` result does not
   return them (so `p1`'s consumption of input/oracle is
   invisible to the conclusion). Axioms: [propext,
   Classical.choice, Quot.sound] (standard only). -/
theorem execQ_ok_mono {fuel fuel' : Nat} (h : fuel ≤ fuel') :
    ∀ (prog : List Tok) (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs)
      (s' q' : Stack) (acts' : List IOAction) (defs' : Defs),
    execQ fuel prog s q inp orc acts defs = (Outcome.ok s' q' acts', defs') →
    execQ fuel' prog s q inp orc acts defs = (Outcome.ok s' q' acts', defs') := by
  revert h fuel'
  induction fuel with
  | zero =>
    intro fuel' hle prog s q inp orc acts defs s' q' acts' defs' hok
    cases prog with
    | nil => simpa [execQ] using hok
    | cons t ts => simp [execQ] at hok
  | succ n ih =>
    intro fuel' hle prog s q inp orc acts defs s' q' acts' defs' hok
    obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
    cases prog with
    | nil => simpa [execQ] using hok
    | cons t ts =>
      cases t
      case exit =>
        cases s with
        | nil => simp [execQ] at hok
        | cons x xs => simp [execQ] at hok
      case eval =>
        cases s with
        | nil => simp [execQ] at hok
        | cons q0 s0 =>
          cases hsc : sysCont q0 s0 q inp orc acts defs with
          | none => simp [execQ, hsc] at hok
          | some p =>
            obtain ⟨rep, s', qq', inp', orc', acts', ⟨defs', _⟩⟩ := p
            simp only [execQ, hsc] at hok ⊢
            exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok
      case call code =>
        cases hsc : sysCont code s q inp orc acts defs with
        | none => simp [execQ, hsc] at hok
        | some p =>
          obtain ⟨rep, s', qq', inp', orc', acts', ⟨defs', _⟩⟩ := p
          simp only [execQ, hsc] at hok ⊢
          exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok
      case cons =>
        cases s with
        | nil => simp [execQ] at hok
        | cons b s1 =>
          cases s1 with
          | nil => simp [execQ] at hok
          | cons a s0 =>
            simp only [execQ] at hok ⊢
            exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok
      case cond =>
        cases s with
        | nil => simp [execQ] at hok
        | cons q0 s1 =>
          cases s1 with
          | nil => simp [execQ] at hok
          | cons f s0 =>
            by_cases hf : f ≠ 0
            · simp [execQ, hf] at hok ⊢
              exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok
            · have hf0 : f = 0 := by omega
              simp [execQ, hf0] at hok ⊢
              exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok
      all_goals (
        simp only [execQ] at hok ⊢
        split at hok <;> first
          | exact hok
          | exact ih (fuel' := m) (by omega) _ _ _ _ _ _ _ _ _ _ _ hok)

theorem execQ_append {F2 : Nat} {p2 : List Tok}
    {s2 q2 : Stack} {acts2 : List IOAction} {defs2 : Defs} :
    ∀ (F1 : Nat) (p1 : List Tok) (s q : Stack) (inp : In) (orc : Oracle)
      (acts : List IOAction) (defs : Defs)
      (s1 q1 : Stack) (acts1 : List IOAction) (defs1 : Defs),
    execQ F1 p1 s q inp orc acts defs = (Outcome.ok s1 q1 acts1, defs1) →
    (∀ (inp1 : In) (orc1 : Oracle),
      execQ F2 p2 s1 q1 inp1 orc1 acts1 defs1 = (Outcome.ok s2 q2 acts2, defs2)) →
    execQ (F1 + F2 + 1) (p1 ++ p2) s q inp orc acts defs = (Outcome.ok s2 q2 acts2, defs2) := by
  intro F1
  induction F1 with
  | zero =>
    intro p1 s q inp orc acts defs s1 q1 acts1 defs1 h1 h2
    cases p1 with
    | nil =>
      simp only [execQ, Prod.mk.injEq, Outcome.ok.injEq] at h1
      obtain ⟨⟨rfl, rfl, rfl⟩, rfl⟩ := h1
      simp only [List.nil_append]
      exact execQ_ok_mono (fuel := F2) (fuel' := 0 + F2 + 1) (by omega) p2 s q inp orc acts defs s2 q2 acts2 defs2 (h2 inp orc)
    | cons t ts =>
      simp [execQ] at h1
  | succ n ih =>
    intro p1 s q inp orc acts defs s1 q1 acts1 defs1 h1 h2
    cases p1 with
    | nil =>
      simp only [execQ, Prod.mk.injEq, Outcome.ok.injEq] at h1
      obtain ⟨⟨rfl, rfl, rfl⟩, rfl⟩ := h1
      simp only [List.nil_append]
      exact execQ_ok_mono (fuel := F2) (fuel' := (n + 1) + F2 + 1) (by omega) p2 s q inp orc acts defs s2 q2 acts2 defs2 (h2 inp orc)
    | cons t ts =>
      rw [show (n + 1) + F2 + 1 = (n + F2 + 1) + 1 from by omega]
      cases t
      case exit =>
        cases s with
        | nil => simp [execQ] at h1
        | cons x xs => simp [execQ] at h1
      case eval =>
        cases s with
        | nil => simp [execQ] at h1
        | cons q0 s0 =>
          cases hsc : sysCont q0 s0 q inp orc acts defs with
          | none => simp [execQ, hsc] at h1
          | some p =>
            obtain ⟨rep, s', qq', inp', orc', acts', ⟨defs', _⟩⟩ := p
            simp only [execQ, hsc] at h1
            have hIH := ih (rep ++ ts) s' qq' inp' orc' acts' defs' s1 q1 acts1 defs1 h1 h2
            rw [List.append_assoc] at hIH
            simp only [List.cons_append, execQ, hsc]
            exact hIH
      case call code =>
        cases hsc : sysCont code s q inp orc acts defs with
        | none => simp [execQ, hsc] at h1
        | some p =>
          obtain ⟨rep, s', qq', inp', orc', acts', ⟨defs', _⟩⟩ := p
          simp only [execQ, hsc] at h1
          have hIH := ih (rep ++ ts) s' qq' inp' orc' acts' defs' s1 q1 acts1 defs1 h1 h2
          rw [List.append_assoc] at hIH
          simp only [List.cons_append, execQ, hsc]
          exact hIH
      case cons =>
        cases s with
        | nil => simp [execQ] at h1
        | cons b s1 =>
          cases s1 with
          | nil => simp [execQ] at h1
          | cons a s0 =>
            simp only [execQ] at h1
            have hIH := ih ts ((256 + defs.length : Int) :: s0) q inp orc acts (defs ++ [[Tok.push a, Tok.call b]]) s1 q1 acts1 defs1 h1 h2
            simp only [List.cons_append, execQ]
            exact hIH
      case cond =>
        cases s with
        | nil => simp [execQ] at h1
        | cons q0 s1 =>
          cases s1 with
          | nil => simp [execQ] at h1
          | cons f s0 =>
            by_cases hf : f ≠ 0
            · simp [execQ, hf] at h1
              have hIH := ih (Tok.call q0 :: ts) s0 q inp orc acts defs s1 q1 acts1 defs1 h1 h2
              simp [List.cons_append, execQ, hf]
              exact hIH
            · have hf0 : f = 0 := by omega
              simp [execQ, hf0] at h1
              have hIH := ih ts s0 q inp orc acts defs s1 q1 acts1 defs1 h1 h2
              simp [List.cons_append, execQ, hf0]
              exact hIH
      all_goals (
        simp only [List.cons_append, execQ] at h1 ⊢
        split at h1 <;> first
          | exact absurd h1 (by simp)
          | exact ih _ _ _ _ _ _ _ _ _ _ _ h1 h2)

/- Compositional Spec layer (compositional-lean-prover Phase A):
   `Spec prog pre post` hides explicit fuel: `pre` describes the
   initial top-of-stack/queue (plus input, oracle, trace, and
   `defs`), `post` describes the final top-of-stack/queue/trace
   and the `defs` threading (`defs0` initial, `defs'` final).
   Ghost variables (e.g. `A B R`) are bound *outside* `Spec`, so
   `pre` and `post` share them by closure. The definition
   universally quantifies over the frame (`R` deeper stack, `qq`
   deeper queue) plus `inp`, `orc`, `acts`, and `defs`, and
   requires frame preservation as suffixes (`s1 ++ R`,
   `q1 ++ qq`): a program satisfying `Spec` works under any
   deeper stack/queue. Crucially, the conclusion is uniform in
   the leftover input/oracle (`∀ inp1 orc1`): `p1`'s consumption
   of input/oracle is invisible to the conclusion, so a second
   program must succeed for *every* leftover `inp1`/`orc1` —
   true for the pure stack combinators, which never consult
   `inp`/`orc`. `clr` (which wipes `R`) has no `Spec`; it keeps
   its direct `run` theorem. `SpecErr` is the `ERROR`
   counterpart: the program fails (`Outcome.err`, carrying the trace printed before failure) under the
   framed preconditions. Axioms: standard only. -/
def Spec (prog : List Tok)
    (pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop)
    (post : Stack → Stack → List IOAction → Defs → Prop) : Prop :=
  ∀ (R qq : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs)
    (s0 q0 : Stack),
    pre s0 q0 inp orc acts defs →
    ∃ (fuel : Nat) (s1 q1 : Stack) (acts1 : List IOAction) (defs1 : Defs),
      post s1 q1 acts1 defs1 ∧
      ∀ (inp1 : In) (orc1 : Oracle),
      execQ fuel prog (s0 ++ R) (q0 ++ qq) inp1 orc1 acts defs =
        (Outcome.ok (s1 ++ R) (q1 ++ qq) acts1, defs1)


/-- Defs extension: `d'` extends `defs` by appending new
    quotation bodies. Words are never redefined and defs is
    append-only, so this is the defs postcondition of a
    `+CONS`-flagged effect theorem; unflagged effects keep
    defs equality. Existing lookups are stable under
    extension (`lookup_ext`). -/
def DefsExt (defs d' : Defs) : Prop := ∃ extra : Defs, d' = defs ++ extra

theorem DefsExt.refl (defs : Defs) : DefsExt defs defs :=
  ⟨[], by simp⟩

theorem DefsExt.trans {a b c : Defs} (h1 : DefsExt a b)
    (h2 : DefsExt b c) : DefsExt a c := by
  obtain ⟨x, rfl⟩ := h1
  obtain ⟨y, rfl⟩ := h2
  exact ⟨x ++ y, by simp [List.append_assoc]⟩

/-- Extension invariance: appending new quotation bodies never
    changes an existing lookup. -/
theorem lookup_ext {defs : Defs} {extra : Defs} {code : Int}
    {body : List Tok} (h : lookup defs code = some body) :
    lookup (defs ++ extra) code = some body := by
  unfold lookup at h ⊢
  by_cases hc : 256 ≤ code
  · simp only [hc, if_pos] at h ⊢
    rw [List.getElem?_append_left] at *
    · exact h
    · by_contra hge
      rw [List.getElem?_eq_none_iff.mpr (by omega)] at h
      cases h
  · simp [hc] at h

/-- Lookup of a freshly appended body at its allocated code
    (`cons` pushes `defs.length`). -/
theorem lookup_append_length (defs : Defs) (body : List Tok) :
    lookup (defs ++ [body]) (256 + defs.length : Int) = some body := by
  unfold lookup
  simp

/-- Lookup of the second of two freshly appended bodies. -/
theorem lookup_append_length_succ (defs : Defs) (b1 b2 : List Tok) :
    lookup (defs ++ [b1, b2]) ((256 + defs.length : Int) + 1) = some b2 := by
  unfold lookup
  rw [if_pos (by omega)]
  have hidx : (((256 + defs.length : Int) + 1) - 256).toNat = defs.length + 1 := by
    omega
  rw [hidx]
  simp [List.getElem?_append_right]

/-- Execution only appends to defs: the final defs extends the
    initial defs (`cons` is the only growth). -/
theorem execQ_extends : ∀ (fuel : Nat) (prog : List Tok) (s q : Stack)
    (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs),
    ∃ extra, (execQ fuel prog s q inp orc acts defs).2 = defs ++ extra := by
  intro fuel
  induction fuel with
  | zero =>
    intro prog s q inp orc acts defs
    cases prog with
    | nil => exact ⟨[], by simp [execQ]⟩
    | cons t ts => exact ⟨[], by simp [execQ]⟩
  | succ fuel ih =>
    intro prog s q inp orc acts defs
    cases prog with
    | nil => exact ⟨[], by simp [execQ]⟩
    | cons t ts =>
      cases t
      case eval =>
        cases s with
        | nil => exact ⟨[], by simp [execQ]⟩
        | cons qv s' =>
          cases hsc : sysCont qv s' q inp orc acts defs with
          | none => exact ⟨[], by simp [execQ, hsc]⟩
          | some p =>
            obtain ⟨rep, s'', qq', inp', orc', acts', ⟨defs', hext⟩⟩ := p
            obtain ⟨g, hg⟩ := hext
            obtain ⟨e, he⟩ := ih (rep ++ ts) s'' qq' inp' orc' acts' defs'
            refine ⟨g ++ e, ?_⟩
            simp only [execQ, hsc]
            rw [hg] at he ⊢
            rw [List.append_assoc] at he
            exact he
      case call code =>
        cases hsc : sysCont code s q inp orc acts defs with
        | none => exact ⟨[], by simp [execQ, hsc]⟩
        | some p =>
          obtain ⟨rep, s'', qq', inp', orc', acts', ⟨defs', hext⟩⟩ := p
          obtain ⟨g, hg⟩ := hext
          obtain ⟨e, he⟩ := ih (rep ++ ts) s'' qq' inp' orc' acts' defs'
          refine ⟨g ++ e, ?_⟩
          simp only [execQ, hsc]
          rw [hg] at he ⊢
          rw [List.append_assoc] at he
          exact he
      case cons =>
        cases s with
        | nil => exact ⟨[], by simp [execQ]⟩
        | cons b s1 =>
          cases s1 with
          | nil => exact ⟨[], by simp [execQ]⟩
          | cons a s' =>
            obtain ⟨e, he⟩ := ih ts (((256 + defs.length : Int)) :: s') q inp orc acts
              (defs ++ [[Tok.push a, Tok.call b]])
            refine ⟨[[Tok.push a, Tok.call b]] ++ e, ?_⟩
            simp [execQ, he, List.append_assoc]
      case cond =>
        cases s with
        | nil => exact ⟨[], by simp [execQ]⟩
        | cons qv s1 =>
          cases s1 with
          | nil => exact ⟨[], by simp [execQ]⟩
          | cons f s' =>
            by_cases hf : f ≠ 0
            · obtain ⟨e, he⟩ := ih (Tok.call qv :: ts) s' q inp orc acts defs
              exact ⟨e, by simp [execQ, hf, he]⟩
            · have hf0 : f = 0 := by omega
              obtain ⟨e, he⟩ := ih ts s' q inp orc acts defs
              exact ⟨e, by simp [execQ, hf0, he]⟩
      case exit =>
        cases s with
        | nil => exact ⟨[], by simp [execQ]⟩
        | cons n s' => exact ⟨[], by simp [execQ]⟩
      all_goals (
        simp only [execQ]
        split
        · exact ⟨[], by simp⟩
        · rename_i s' q' inp' orc' acts' hstep
          obtain ⟨e, he⟩ := ih ts s' q' inp' orc' acts' defs
          exact ⟨e, he⟩)

lemma sysCont_ext : ∀ (s : Stack) (code : Int) (qq : Stack) (inp : In) (orc : Oracle)
    (acts : List IOAction) (defs extra : Defs)
    (rep : List Tok) (s'' qq'' : Stack) (inp'' : In) (orc'' : Oracle) (acts'' : List IOAction) (d' : Defs)
    {hprop : ∃ e, d' = defs ++ e},
    sysCont code s qq inp orc acts defs = some (rep, s'', qq'', inp'', orc'', acts'', ⟨d', hprop⟩) →
    d' = defs →
    sysCont code s qq inp orc acts (defs ++ extra) = some (rep, s'', qq'', inp'', orc'', acts'', ⟨defs ++ extra, ⟨[], by simp⟩⟩) := by
  intro s
  induction s with
  | nil =>
    intro code qq inp orc acts defs extra rep s'' qq'' inp'' orc'' acts'' d' _h hsc hd
    unfold sysCont at hsc ⊢
    split at hsc
    · simp at hsc
    · simp at hsc
    · simp at hsc
    · split at hsc
      · rename_i hle
        cases hl : lookup defs code with
        | none => simp only [hl] at hsc; simp at hsc
        | some body =>
          simp only [hl] at hsc ⊢
          simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
          obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
          rw [lookup_ext hl, if_pos hle]
      · rename_i hnle
        split at hsc
        · simp at hsc
        · simp at hsc
        · rename_i t hne heq
          split at hsc
          · simp at hsc
          · rename_i s'' q'' inp'' orc'' acts'' hstep
            simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
            obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
            rw [if_neg hnle]
  | cons x tail ih =>
    intro code qq inp orc acts defs extra rep s'' qq'' inp'' orc'' acts'' d' _h hsc hd
    unfold sysCont at hsc ⊢
    split at hsc
    · exact ih x qq inp orc acts defs extra rep s'' qq'' inp'' orc'' acts'' d' hsc hd
    · split at hsc
      · rename_i t f s3 heq
        by_cases hy : f ≠ 0
        · have hb : (f != 0) = true := by simp [hy]
          rw [if_pos hb] at hsc ⊢
          simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
          obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
          rfl
        · have hnb : ¬((f != 0) = true) := by simp [hy]
          rw [if_neg hnb] at hsc ⊢
          simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
          obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
          rfl
      · simp at hsc
    · split at hsc <;>
      first
      | (simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc;
         obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc; rfl)
      | simp at hsc
    · split at hsc
      · rename_i hle
        cases hl : lookup defs code with
        | none => simp only [hl] at hsc; simp at hsc
        | some body =>
          simp only [hl] at hsc ⊢
          simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
          obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
          rw [lookup_ext hl, if_pos hle]
      · rename_i hnle
        split at hsc
        · simp at hsc
        · cases tail with
          | nil => simp at hsc
          | cons y t2 =>
            simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
            obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
            exact absurd hd (by simp)
        · split at hsc
          · simp at hsc
          · rename_i s5 q5 inp5 orc5 acts5 hstep
            simp only [Option.some.injEq, Prod.mk.injEq, Subtype.mk.injEq] at hsc
            obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := hsc
            rw [if_neg hnle]


lemma sysCont_lookup_body {code : Int} {body : List Tok} {s qq : Stack} {inp : In} {orc : Oracle}
    {acts : List IOAction} {defs : Defs} (hl : lookup defs code = some body) :
    sysCont code s qq inp orc acts defs = some (body, s, qq, inp, orc, acts, ⟨defs, ⟨[], by simp⟩⟩) := by
  have h256 : 256 ≤ code := by
    unfold lookup at hl
    by_cases h : 256 ≤ code
    · exact h
    · simp [h] at hl
  unfold sysCont
  split
  · exfalso; omega
  · exfalso; omega
  · exfalso; omega
  · simp only [if_pos h256, hl]

/-- A looked-up body is a `dispatchBody` (lookup only succeeds at
    user codes, never 0). -/
lemma dispatchBody_of_lookup {defs : Defs} {code : Int} {body : List Tok}
    (h : lookup defs code = some body) : dispatchBody defs code = some body := by
  have h256 : 256 ≤ code := by
    unfold lookup at h
    by_cases hc : 256 ≤ code
    · exact hc
    · simp [hc] at h
  unfold dispatchBody
  rw [if_neg (by omega)]
  exact h

lemma dispatchBody_ext {defs extra : Defs} {code : Int} {body : List Tok}
    (h : dispatchBody defs code = some body) :
    dispatchBody (defs ++ extra) code = some body := by
  unfold dispatchBody at h ⊢
  by_cases hc : code = 0
  · rw [if_pos hc] at h ⊢; exact h
  · rw [if_neg hc] at h ⊢; exact lookup_ext h

/-- Dispatch of a `dispatchBody` code splices its body, including
    code 0 (empty body, nop dispatch). -/
lemma sysCont_dispatchBody {code : Int} {body : List Tok} {s qq : Stack}
    {inp : In} {orc : Oracle} {acts : List IOAction} {defs : Defs}
    (h : dispatchBody defs code = some body) :
    sysCont code s qq inp orc acts defs =
      some (body, s, qq, inp, orc, acts, ⟨defs, ⟨[], by simp⟩⟩) := by
  unfold dispatchBody at h
  by_cases hc : code = 0
  · subst hc
    simp only [if_true, Option.some.injEq] at h
    subst h
    unfold sysCont
    simp [sysCore?, step]
  · rw [if_neg hc] at h
    exact sysCont_lookup_body h

lemma execQ_call_body {n : Nat} {code : Int} {body : List Tok} {s qq : Stack} {inp : In} {orc : Oracle}
    {acts : List IOAction} {defs : Defs} (hl : lookup defs code = some body) :
    execQ (n+1) [Tok.call code] s qq inp orc acts defs = execQ n body s qq inp orc acts defs := by
  rw [execQ, sysCont_lookup_body hl]
  simp only [List.append_nil]

/-- Exact-defs transport: a run that ends with defs unchanged
    never executed `cons` (growth is append-only, so unchanged
    final defs means no allocation), and every lookup it made
    was in the initial defs, hence stable under extension
    (`lookup_ext`). The same run at `defs ++ extra` therefore
    ends at `defs ++ extra` with the same outcome. This lets a
    quotation-body contract pinned at `defs` discharge a body
    goal at an extended defs without weakening the contract. -/
theorem execQ_transport_exact : ∀ (fuel : Nat) (prog : List Tok)
    (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction)
    (defs extra : Defs) (s' q' : Stack) (acts' : List IOAction),
    execQ fuel prog s q inp orc acts defs =
      (Outcome.ok s' q' acts', defs) →
    execQ fuel prog s q inp orc acts (defs ++ extra) =
      (Outcome.ok s' q' acts', defs ++ extra) := by
  intro fuel
  induction fuel with
  | zero =>
    intro prog s q inp orc acts defs extra s' q' acts' h
    cases prog with
    | nil => simpa [execQ] using h
    | cons t ts => simp [execQ] at h
  | succ fuel ih =>
    intro prog s q inp orc acts defs extra s' q' acts' h
    cases prog with
    | nil => simpa [execQ] using h
    | cons t ts =>
      cases t
      case eval =>
        cases s with
        | nil => simp [execQ] at h
        | cons qv s0 =>
          cases hsc : sysCont qv s0 q inp orc acts defs with
          | none => simp [execQ, hsc] at h
          | some p =>
            obtain ⟨rep, s'', qq'', inp'', orc'', acts'', ⟨d'', hext⟩⟩ := p
            obtain ⟨g, hg⟩ := hext
            simp only [execQ, hsc] at h
            rw [hg] at h
            obtain ⟨e, he⟩ := execQ_extends fuel (rep ++ ts) s'' qq'' inp'' orc'' acts'' (defs ++ g)
            rw [h] at he
            have he' : defs = defs ++ g ++ e := he
            have hlen0 : (g ++ e).length = 0 := by
              have hl0 := congrArg List.length he'
              simp only [List.length_append] at hl0
              have h3 : (g ++ e).length = g.length + e.length := by simp
              omega
            have hge : g ++ e = [] := List.eq_nil_of_length_eq_zero hlen0
            obtain ⟨hg0, he0⟩ := List.append_eq_nil_iff.mp hge
            subst hg0
            simp only [List.append_nil] at hsc hg h ⊢
            have hsc' := sysCont_ext s0 qv q inp orc acts defs extra rep s'' qq'' inp'' orc'' acts'' d'' hsc hg
            simp only [execQ, hsc'] at ⊢
            exact ih (rep ++ ts) s'' qq'' inp'' orc'' acts'' defs extra s' q' acts' h
      case call code =>
        cases hsc : sysCont code s q inp orc acts defs with
        | none => simp [execQ, hsc] at h
        | some p =>
          obtain ⟨rep, s'', qq'', inp'', orc'', acts'', ⟨d'', hext⟩⟩ := p
          obtain ⟨g, hg⟩ := hext
          simp only [execQ, hsc] at h
          rw [hg] at h
          obtain ⟨e, he⟩ := execQ_extends fuel (rep ++ ts) s'' qq'' inp'' orc'' acts'' (defs ++ g)
          rw [h] at he
          have he' : defs = defs ++ g ++ e := he
          have hlen0 : (g ++ e).length = 0 := by
            have hl0 := congrArg List.length he'
            simp only [List.length_append] at hl0
            have h3 : (g ++ e).length = g.length + e.length := by simp
            omega
          have hge : g ++ e = [] := List.eq_nil_of_length_eq_zero hlen0
          obtain ⟨hg0, he0⟩ := List.append_eq_nil_iff.mp hge
          subst hg0
          simp only [List.append_nil] at hsc hg h ⊢
          have hsc' := sysCont_ext s code q inp orc acts defs extra rep s'' qq'' inp'' orc'' acts'' d'' hsc hg
          simp only [execQ, hsc'] at ⊢
          exact ih (rep ++ ts) s'' qq'' inp'' orc'' acts'' defs extra s' q' acts' h
      case cons =>
        cases s with
        | nil => simp [execQ] at h
        | cons b s1 =>
          cases s1 with
          | nil => simp [execQ] at h
          | cons a s0 =>
            simp only [execQ] at h
            obtain ⟨e, he⟩ := execQ_extends fuel ts
              (((256 + defs.length : Nat) : Int) :: s0) q inp orc acts
              (defs ++ [[Tok.push a, Tok.call b]])
            rw [h] at he
            simp at he
      case cond =>
        cases s with
        | nil => simp [execQ] at h
        | cons qv s1 =>
          cases s1 with
          | nil => simp [execQ] at h
          | cons f s0 =>
            by_cases hf : f ≠ 0
            · simp [execQ, hf] at h ⊢
              exact ih (Tok.call qv :: ts) s0 q inp orc acts defs extra s' q' acts' h
            · have hf0 : f = 0 := by omega
              simp only [execQ, hf0] at h
              simp only [execQ, hf0]
              exact ih ts s0 q inp orc acts defs extra s' q' acts' h
      case exit =>
        cases s with
        | nil => simp [execQ] at h
        | cons n s0 => simp [execQ] at h
      all_goals (
        simp only [execQ] at h ⊢
        split at h
        · simp at h
        · rename_i s1 q1 inp1 orc1 acts1 hstep
          exact ih ts s1 q1 inp1 orc1 acts1 defs extra s' q' acts' h)

/-- `Spec.contract_ext_exact`: transport an exact-defs body
    contract to an extended initial defs, exact final defs. -/
theorem Spec.contract_ext_exact {body : List Tok} {R S qq : Stack}
    {acts : List IOAction} {defs extra : Defs}
    (h : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧ d' = defs)) :
    Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs ++ extra)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        d' = defs ++ extra) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  obtain ⟨fuel, s1, q1, a1, d1, hpost, hexec⟩ :=
    h Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨hs1, hq1, ha1, hd1⟩ := hpost
  refine ⟨fuel, s1, q1, a1, defs ++ extra,
    ⟨hs1, hq1, ha1, rfl⟩, fun inp1 orc1 => ?_⟩
  rw [hs, hq, ha, hd]
  have hex := hexec inp1 orc1
  rw [hd1] at hex
  exact execQ_transport_exact fuel body (R ++ Rr) (qq ++ qq2) inp1 orc1
    acts defs extra (s1 ++ Rr) (q1 ++ qq2) a1 hex

/-- `Spec.contract_ext`: transport an exact-defs body contract
    to an extended initial defs, extension post (witness
    composed through `extra`). -/
theorem Spec.contract_ext {body : List Tok} {R S qq : Stack}
    {acts : List IOAction} {defs extra : Defs}
    (h : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧ d' = defs)) :
    Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs ++ extra)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ e : Defs, d' = defs ++ (extra ++ e)) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨fuel, s1, q1, a1, d1, hpost, hexec⟩ :=
    Spec.contract_ext_exact h Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs1, hq1, ha1, hd1⟩ := hpost
  exact ⟨fuel, s1, q1, a1, d1,
    ⟨hs1, hq1, ha1, ⟨[], by rw [hd1]; simp⟩⟩, hexec⟩

/-- `Spec.post_ext`: weaken an exact-defs body contract to the
    extension post (witness `[]`), pre unchanged. Bridges exact
    quotation-slot contracts discharging a +CONS goal whose
    allocation happens after the call/eval. -/
theorem Spec.post_ext {body : List Tok} {R S qq : Stack}
    {acts : List IOAction} {defs : Defs}
    (h : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧ d' = defs)) :
    Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ e : Defs, d' = defs ++ e) :=
  by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨fuel, s1, q1, a1, d1, hpost, hexec⟩ :=
    h Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  exact ⟨fuel, s1, q1, a1, d1,
    ⟨hpost.1, hpost.2.1, hpost.2.2.1, [], by simp [hpost.2.2.2]⟩,
    hexec⟩

def SpecErr (prog : List Tok)
    (pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop) : Prop :=
  ∀ (R qq : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs)
    (s0 q0 : Stack),
    pre s0 q0 inp orc acts defs →
    ∃ (fuel : Nat) (acts' : List IOAction) (defs' : Defs),
      execQ fuel prog (s0 ++ R) (q0 ++ qq) inp orc acts defs = (Outcome.err acts', defs')

/-- `SpecExact`: exact-stack spec for words that observe or
    wipe the whole stack (`clr` wipes, `depth` pushes the
    length, `print` traces the whole stack, `empty?` tests
    emptiness). No `R` frame: the program runs on exactly
    `s0`, so length-observing words hold. Queue stays framed
    (`qq`), input/oracle ignored (`∀ inp1 orc1`) like `Spec`.
    Axioms: standard only. -/
def SpecExact (prog : List Tok)
    (pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop)
    (post : Stack → Stack → List IOAction → Defs → Prop) : Prop :=
  ∀ (qq : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs)
    (s0 q0 : Stack),
    pre s0 q0 inp orc acts defs →
    ∃ (fuel : Nat) (s1 q1 : Stack) (acts1 : List IOAction) (defs1 : Defs),
      post s1 q1 acts1 defs1 ∧
      ∀ (inp1 : In) (orc1 : Oracle),
      execQ fuel prog s0 (q0 ++ qq) inp1 orc1 acts defs =
        (Outcome.ok s1 (q1 ++ qq) acts1, defs1)

/-- `SpecIO`: input/oracle-threading spec for `getc` (reads
    the input head), `clock`/`rand` (draw the oracle head).
    Stack/queue stay framed (`R`/`qq`); the given `inp`/`orc`
    (not fresh `∀`) is used, so the pre can pin `N :: tail`
    / `o :: tail`. The leftover stream is invisible in
    `Outcome.ok`, so the post only pins stacks/trace/defs.
    Axioms: standard only. -/
def SpecIO (prog : List Tok)
    (pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop)
    (post : Stack → Stack → List IOAction → Defs → Prop) : Prop :=
  ∀ (R qq : Stack) (acts : List IOAction) (defs : Defs)
    (s0 q0 : Stack) (inp : In) (orc : Oracle),
    pre s0 q0 inp orc acts defs →
    ∃ (fuel : Nat) (s1 q1 : Stack) (acts1 : List IOAction) (defs1 : Defs),
      post s1 q1 acts1 defs1 ∧
      execQ fuel prog (s0 ++ R) (q0 ++ qq) inp orc acts defs =
        (Outcome.ok (s1 ++ R) (q1 ++ qq) acts1, defs1)

/-- `SpecExit`: exit spec for `exit`. The program halts with
    `Outcome.exit code acts'`; the frame is discarded (like a
    wipe) and remaining tokens never run. Framed in input
    (`R`/`qq` quantified) but the post pins only the code,
    trace, and defs. Axioms: standard only. -/
def SpecExit (prog : List Tok)
    (pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop)
    (post : Int → List IOAction → Defs → Prop) : Prop :=
  ∀ (R qq : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs)
    (s0 q0 : Stack),
    pre s0 q0 inp orc acts defs →
    ∃ (fuel : Nat) (code : Int) (acts1 : List IOAction) (defs1 : Defs),
      post code acts1 defs1 ∧
      ∀ (inp1 : In) (orc1 : Oracle),
      execQ fuel prog (s0 ++ R) (q0 ++ qq) inp1 orc1 acts defs =
        (Outcome.exit code acts1, defs1)

/-- `Spec.seq`: compose two specs directly. The intermediate
    state is pinned by explicit equalities over `s1 q1 acts1 d1`
    (kept as `seq` implicits so `apply` unifies them): `h1`
    ends there, `h2` starts there. No explicit fuels appear:
    each spec supplies its own, combined via `execQ_append`.
    Stating the midpoint explicitly (instead of a bare `mid`
    predicate) keeps every leaf goal a concrete equality
    lambda, which is what `apply Spec.eval`/prims unify with.
    Posts take a single `Defs` (the final one); the initial
    `defs` is referenced through ghosts, so no threading is
    needed and `hp` fits the goal directly. -/
theorem Spec.seq {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d1 : Defs}
    (h1 : Spec p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧ d' = d1))
    (h2 : Spec p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧ defs = d1)
      post) :
    Spec (p1 ++ p2) pre post := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 R qq inp orc acts defs s q hpre
  rw [hm.1, hm.2.1, hm.2.2.1, hm.2.2.2] at hu1
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 R qq inp orc acts1 d1 s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 (s ++ R) (q ++ qq) inp1 orc1 acts defs
      (s1 ++ R) (q1 ++ qq) acts1 d1 (hu1 inp1 orc1) (fun i o => hu2 i o)⟩

/-- `Spec.seqMid`: compose two specs through a predicate midpoint.
    `Spec.seq` pins the midpoint with exact equalities, which covers
    exact-picture snapshots and equation-`ensures` snapshots; a
    snapshot whose `ensures` is not an equation (e.g. an invariant
    `0 < W'`) puts a fact in the midpoint that equalities cannot
    carry, so the midpoint becomes a predicate (existential witness
    plus facts). Proved in the snapshot probe
    (`lean-proof/probes/snapshot-probe.lean`, snapshot task 1.1) and
    landed here with the snapshot implementation. -/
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


/-- `Spec.seqExt`: compose two specs through the defs-extension
    midpoint. The first segment ends in the `+CONS` post form
    (`∃ extra, d' = d0 ++ extra`: the exact midpoint defs is
    existentially quantified, never pinned), so the second
    segment must hold at every extension `d0 ++ extra` of the
    initial defs. A `+CONS` callee post cannot weaken to
    `Spec.seq`'s exact midpoint (`d' = d1`), and pinning
    `d1 := d0` would assert the callee allocated nothing. -/
theorem Spec.seqExt {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d0 : Defs}
    (h1 : Spec p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧
        ∃ extra : Defs, d' = d0 ++ extra))
    (h2 : ∀ extra : Defs, Spec p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧
        defs = d0 ++ extra)
      post) :
    Spec (p1 ++ p2) pre post := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 R qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, extra, hd⟩ := hm
  rw [hs, hq, ha, hd] at hu1
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 extra R qq inp orc acts1 (d0 ++ extra) s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 (s ++ R) (q ++ qq) inp1 orc1 acts defs
      (s1 ++ R) (q1 ++ qq) acts1 (d0 ++ extra) (hu1 inp1 orc1)
      (fun i o => hu2 i o)⟩

/-- `Spec.seqExtEns`: `Spec.seqExt` carrying an ensures fact
    about the midpoint defs (the existential output-code
    lookup/body contract a `+CONS` construction callee states
    in its ensures). The continuation receives the fact at the
    extended defs `d0 ++ extra`, so a following `eval` can use
    the constructed quotation's contract. -/
theorem Spec.seqExtEns {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {ens : Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d0 : Defs}
    (h1 : Spec p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧
        (∃ extra : Defs, d' = d0 ++ extra) ∧ ens d'))
    (h2 : ∀ extra : Defs, ens (d0 ++ extra) → Spec p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧
        defs = d0 ++ extra)
      post) :
    Spec (p1 ++ p2) pre post := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 R qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, ⟨extra, hd⟩, hens⟩ := hm
  rw [hs, hq, ha, hd] at hu1
  rw [hd] at hens
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 extra hens R qq inp orc acts1 (d0 ++ extra) s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 (s ++ R) (q ++ qq) inp1 orc1 acts defs
      (s1 ++ R) (q1 ++ qq) acts1 (d0 ++ extra) (hu1 inp1 orc1)
      (fun i o => hu2 i o)⟩

/-- `Spec.conseq`: consequence rule — strengthen the
    precondition / weaken the postcondition around a spec.
    `fbm_verify` fires it only through the guarded
    `FbmVerify.tryAutoCalleeConseq` fallback (sealed-definitions
    stage 1): the callee effect's binders are instantiated from
    the goal pre picture first, so the `hpre`/`hpost` subgoals
    are concrete pure implications with no bare midpoint
    metavariables for a leaf to ground. -/
theorem Spec.conseq {prog : List Tok}
    {pre mid : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post mid' : Stack → Stack → List IOAction → Defs → Prop}
    (h : Spec prog mid mid')
    (hpre : ∀ (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs),
      pre s q inp orc acts defs → mid s q inp orc acts defs)
    (hpost : ∀ (s' q' : Stack) (acts' : List IOAction) (d' : Defs),
      mid' s' q' acts' d' → post s' q' acts' d') :
    Spec prog pre post := by
  intro R qq inp orc acts defs s0 q0 hpre0
  obtain ⟨f, s1, q1, a1, d1, hm, hu⟩ :=
    h R qq inp orc acts defs s0 q0 (hpre s0 q0 inp orc acts defs hpre0)
  exact ⟨f, s1, q1, a1, d1, hpost s1 q1 a1 d1 hm, hu⟩

/-- `Spec.nil`: the empty program preserves everything. Fires
    when `Spec.seq` splits off a trailing `[]`. -/
theorem Spec.nil {s0 q0 : Stack} {a0 : List IOAction} {d0 : Defs} :
    Spec []
    (fun s q _ _ acts defs => s = s0 ∧ q = q0 ∧ acts = a0 ∧ defs = d0)
    (fun s' q' acts' d' => s' = s0 ∧ q' = q0 ∧ acts' = a0 ∧ d' = d0) := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨0, s0, q0, a0, d0, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ]⟩

/-- `Spec.frame`: a `Spec` already holds under any frame, so it
    holds under an extended frame by reassociation
    (`(s0 ++ R) ++ R' = s0 ++ (R ++ R')`). -/
theorem Spec.frame {prog : List Tok} {pre post}
    (h : Spec prog pre post) :
    Spec prog
      (fun s q inp orc acts defs =>
        ∃ s0 q0 R qq, s = s0 ++ R ∧ q = q0 ++ qq ∧ pre s0 q0 inp orc acts defs)
      (fun s' q' acts' d' =>
        ∃ s1 q1 R qq, s' = s1 ++ R ∧ q' = q1 ++ qq ∧ post s1 q1 acts' d') := by
  intro R qq inp orc acts defs s q hpre
  obtain ⟨s0, q0, R0, qq0, rfl, rfl, hpre0⟩ := hpre
  obtain ⟨fuel, s1, q1, acts1, defs1, hpost, hexec⟩ :=
    h (R0 ++ R) (qq0 ++ qq) inp orc acts defs s0 q0 hpre0
  exact ⟨fuel, s1 ++ R0, q1 ++ qq0, acts1, defs1,
    ⟨s1, q1, R0, qq0, rfl, rfl, hpost⟩, by
    intro inp1 orc1
    simpa [List.append_assoc] using hexec inp1 orc1⟩

/-- `Spec.eval`: running `[Tok.eval]` on a quotation code.
    The body must satisfy a `Spec` (uniform in leftover
    input/oracle, so it composes under `Spec.seq`). -/
theorem Spec.eval {qv : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    Spec [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ Rr) = (qv :: (R ++ Rr)) := by simp
  rw [hstack]
  have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.eval_post`: `Spec.eval` with an arbitrary postcondition
    predicate, for snapshot arm composition: the arm segment chain
    ends in a predicate midpoint (picture plus `ensures` facts), not
    exact equalities, and that predicate is the eval segment's post. -/
theorem Spec.eval_post {qv : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    Spec [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ Rr) = (qv :: (R ++ Rr)) := by simp
  rw [hstack]
  have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.eval_post_code`: eval at a `dispatchBody` code
    (code 0 empty quotation included), arbitrary post. -/
theorem Spec.eval_post_code {qv : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hbody' : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    Spec [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ Rr) = (qv :: (R ++ Rr)) := by simp
  rw [hstack]
  have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hbody'
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.cons`: running `[Tok.cons]` allocates a fresh quotation
    `[push A, call B]` and pushes its code. Quotation literals
    in `@effect` words compile to `push lit` of a pre-allocated
    entry; `cons` itself keeps a direct `Spec` for the one word
    that allocates at runtime. -/
theorem Spec.cons {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.cons]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = ((256 + defs.length : Nat) : Int) :: R ∧ q' = qq ∧ acts' = acts ∧
      d' = defs ++ [[Tok.push A, Tok.call B]]) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, ((256 + defs.length : Nat) : Int) :: R, qq, acts, defs ++ [[Tok.push A, Tok.call B]],
    ⟨rfl, rfl, rfl, rfl⟩, by intro inp1 orc1; simp [execQ]⟩

/-- `Spec.call`: running `[Tok.call code]` splices the looked-up
    body. Uniform in leftover input/oracle when the body is. -/
theorem Spec.call {code : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hlookup : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    Spec [Tok.call code]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hsc : sysCont code (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1


/-- `Spec.call_post`: `Spec.call` with an arbitrary postcondition
    predicate (the `+CONS` extension post rides here). -/
theorem Spec.call_post {code : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hlookup : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    Spec [Tok.call code]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hsc : sysCont code (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.call_code`: `Spec.call` at a `dispatchBody` code (code 0
    included), for constructed-quotation chain bodies whose
    tail call may be the empty quotation. -/
theorem Spec.call_code {code : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hbody' : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    Spec [Tok.call code]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hsc : sysCont code (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hbody'
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

theorem Spec.call_head_code {code : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hbody' : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.call code] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.call_code hbody' hbody) hrest

/-- Primitive `Spec` lemmas (Phase A): one token, fuel 1,
    equality pre/post. `apply Spec.push` etc. discharges leaves;
    computed comparisons (`gt`/`lt`/`eq`) pin the result inline
    as an `if` so `split` can reconcile downstream. -/
theorem Spec.push {n : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.push n]
    (fun s q _ _ acts' defs' => s = R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = n :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, n :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.dup {A : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.dup]
    (fun s q _ _ acts' defs' => s = A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = A :: A :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, A :: A :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.swap {X Y : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.swap]
    (fun s q _ _ acts' defs' => s = Y :: X :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = X :: Y :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, X :: Y :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.drop {A : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.drop]
    (fun s q _ _ acts' defs' => s = A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.qpush {B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.qpush]
    (fun s q _ _ acts' defs' => s = B :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = B :: qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, B :: qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.qpull {B : Int} {S qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.qpull]
    (fun s q _ _ acts' defs' => s = S ∧ q = B :: qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = B :: S ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, B :: S, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.gt {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.gt]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (if A > B then 1 else 0) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (if A > B then 1 else 0) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.lt {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.lt]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (if A < B then 1 else 0) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (if A < B then 1 else 0) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.eq {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.eq]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (if A = B then 1 else 0) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (if A = B then 1 else 0) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.mul {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.mul]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (A * B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A * B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

/-- Remaining pure-stack / arithmetic / bitwise / shift prims
    (Phase B): one token, fuel 1, equality pre/post. `add` /
    `sub` / `land` / `lor` / `shl` / `shr` compute via the
    `Interp` helpers (which `step` calls directly, so `simp`
    closes); `lnot` pins `-a - 1` (what `step` computes).
    `nop` preserves the stack. -/
theorem Spec.nop {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.nop]
    (fun s q _ _ acts' defs' => s = R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.add {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.add]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (A + B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A + B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.sub {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.sub]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (A - B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A - B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.land {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.land]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (_root_.land A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (_root_.land A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.lor {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.lor]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (_root_.lor A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (_root_.lor A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.lnot {A : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.lnot]
    (fun s q _ _ acts' defs' => s = A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (-A - 1) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (-A - 1) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.shl {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.shl]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (_root_.shl A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (_root_.shl A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.shr {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.shr]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (_root_.shr A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (_root_.shr A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

/-- `putc` / `putn`: pop the top value into the trace. The
    trace extension mentions only the popped value, so the
    spec stays frame-polymorphic (`acts ++ [putc N]`). -/
theorem Spec.putc {N : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.putc]
    (fun s q _ _ acts' defs' => s = N :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ++ [IOAction.putc N] ∧
      d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts ++ [IOAction.putc N], defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem Spec.putn {N : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.putn]
    (fun s q _ _ acts' defs' => s = N :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ++ [IOAction.putn N] ∧
      d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts ++ [IOAction.putn N], defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

/-- Guarded arithmetic (Phase B): `div` / `mod` fail on a zero
    divisor, `pow` on a negative exponent. The success specs
    take the discharged guard (`hne` / `hle`) like
    `Spec.cond_nonzero` takes `hf`; the `SpecErr` companions
    below prove the `else ERROR` branch. -/
theorem Spec.div {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (hne : B ≠ 0) :
    Spec [Tok.div]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (tdiv A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (tdiv A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step, hne]⟩

theorem Spec.mod {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (hne : B ≠ 0) :
    Spec [Tok.mod]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (tmod A B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (tmod A B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step, hne]⟩

theorem Spec.pow {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (hle : 0 ≤ B) :
    Spec [Tok.pow]
    (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = (A ^ B.toNat) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  have hlt : ¬ B < 0 := by omega
  exact ⟨1, (A ^ B.toNat) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step, hlt]⟩

/-- Algebraic equation lemmas for the model vocabulary
    (`land`/`lor`/`shl`/`shr`/`tdiv` identities). The verified
    rewrite rules themselves (TS optimizer peephole rules) live
    in `ff/lib/rewrites.ff` as synthetic private words, proven
    in that file's own gate run and assumed as trusted base
    elsewhere, like `ff/lib/primitives.ff`; these equation
    lemmas are what their swap-commutativity / identity proofs
    and the sealed default ruleset reconcile with. -/
theorem land_comm (a b : Int) : land a b = land b a := by
  unfold land
  by_cases ha : 0 ≤ a <;> by_cases hb : 0 ≤ b <;>
    simp [ha, hb, Nat.and_comm, Nat.or_comm]

theorem lor_comm (a b : Int) : lor a b = lor b a := by
  unfold lor
  rw [land_comm]

theorem land_neg_one (a : Int) : land a (-1) = a := by
  unfold land
  by_cases h : 0 ≤ a <;> simp [h] <;> omega

theorem lor_zero (a : Int) : lor a 0 = a := by
  unfold lor
  rw [show (-0 - 1 : Int) = -1 by norm_num, land_neg_one]
  omega

theorem shl_zero (a : Int) : shl a 0 = a := by simp [shl]

theorem shr_zero (a : Int) : shr a 0 = a := by simp [shr]

theorem tdiv_one (a : Int) : tdiv a 1 = a := by
  unfold tdiv tmod
  by_cases h : a < 0 <;> simp [h, show ∀ n : Nat, Nat.mod n 1 = 0 from fun n => Nat.mod_one n]

/-- `SpecErr` leaves for the three guarded prims: with the
    guard holding (zero divisor / negative exponent) the
    single token fails. `clr`/`depth`/`print`/`empty?` use
    `SpecExact`, `getc`/`clock`/`rand` use `SpecIO`, and
    `exit` uses `SpecExit` (see above). -/
theorem SpecErr.div_err {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (h : B = 0) :
    SpecErr [Tok.div]
      (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧
        defs' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd, h]
  exact ⟨1, acts, defs, by simp [execQ, step]⟩

theorem SpecErr.mod_err {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (h : B = 0) :
    SpecErr [Tok.mod]
      (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧
        defs' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd, h]
  exact ⟨1, acts, defs, by simp [execQ, step]⟩

theorem SpecErr.pow_err {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs}
    (h : B < 0) :
    SpecErr [Tok.pow]
      (fun s q _ _ acts' defs' => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧
        defs' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, acts, defs, by simp [execQ, step, h]⟩

/-- `SpecExact.seq`: compose two exact specs. The midpoint is
    pinned by explicit equalities (like `Spec.seq`); only the
    queue threads a frame (`qq`), the stack is exact. -/
theorem SpecExact.seq {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d1 : Defs}
    (h1 : SpecExact p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧ d' = d1))
    (h2 : SpecExact p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧ defs = d1)
      post) :
    SpecExact (p1 ++ p2) pre post := by
  intro qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 qq inp orc acts defs s q hpre
  rw [hm.1, hm.2.1, hm.2.2.1, hm.2.2.2] at hu1
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 qq inp orc acts1 d1 s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 s (q ++ qq) inp1 orc1 acts defs
      s1 (q1 ++ qq) acts1 d1 (hu1 inp1 orc1) (fun i o => hu2 i o)⟩

/-- `SpecExact.seqMid`: `Spec.seqMid` for the exact family, for
    snapshots in exact-stack words. -/
theorem SpecExact.seqMid {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {mid : Stack → Stack → List IOAction → Defs → Prop}
    (h1 : SpecExact p1 pre mid)
    (h2 : SpecExact p2 (fun s q _ _ acts defs => mid s q acts defs) post) :
    SpecExact (p1 ++ p2) pre post := by
  intro qq inp orc acts defs s q hpre
  obtain ⟨f1, s1, q1, a1, d1, hm, hu1⟩ := h1 qq inp orc acts defs s q hpre
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ := h2 qq inp orc a1 d1 s1 q1 hm
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 s (q ++ qq) inp1 orc1 acts defs
      s1 (q1 ++ qq) a1 d1 (hu1 inp1 orc1) (fun i o => hu2 i o)⟩


/-- `SpecExact.seqExt`: `Spec.seqExt` for the exact family. -/
theorem SpecExact.seqExt {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d0 : Defs}
    (h1 : SpecExact p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧
        ∃ extra : Defs, d' = d0 ++ extra))
    (h2 : ∀ extra : Defs, SpecExact p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧
        defs = d0 ++ extra)
      post) :
    SpecExact (p1 ++ p2) pre post := by
  intro qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, extra, hd⟩ := hm
  rw [hs, hq, ha, hd] at hu1
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 extra qq inp orc acts1 (d0 ++ extra) s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 s (q ++ qq) inp1 orc1 acts defs
      s1 (q1 ++ qq) acts1 (d0 ++ extra) (hu1 inp1 orc1)
      (fun i o => hu2 i o)⟩

/-- `SpecExact.seqExtEns`: `Spec.seqExtEns` for the exact family. -/
theorem SpecExact.seqExtEns {p1 p2 : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    {ens : Defs → Prop}
    {s1 q1 : Stack} {acts1 : List IOAction} {d0 : Defs}
    (h1 : SpecExact p1 pre
      (fun s' q' acts' d' => s' = s1 ∧ q' = q1 ∧ acts' = acts1 ∧
        (∃ extra : Defs, d' = d0 ++ extra) ∧ ens d'))
    (h2 : ∀ extra : Defs, ens (d0 ++ extra) → SpecExact p2
      (fun s q _ _ acts defs => s = s1 ∧ q = q1 ∧ acts = acts1 ∧
        defs = d0 ++ extra)
      post) :
    SpecExact (p1 ++ p2) pre post := by
  intro qq inp orc acts defs s q hpre
  obtain ⟨f1, t1, u1, b1, e1, hm, hu1⟩ := h1 qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, ⟨extra, hd⟩, hens⟩ := hm
  rw [hs, hq, ha, hd] at hu1
  rw [hd] at hens
  obtain ⟨f2, s2, q2, a2, d2, hp, hu2⟩ :=
    h2 extra hens qq inp orc acts1 (d0 ++ extra) s1 q1 ⟨rfl, rfl, rfl, rfl⟩
  exact ⟨f1 + f2 + 1, s2, q2, a2, d2, hp, fun inp1 orc1 =>
    execQ_append f1 p1 s (q ++ qq) inp1 orc1 acts defs
      s1 (q1 ++ qq) acts1 (d0 ++ extra) (hu1 inp1 orc1)
      (fun i o => hu2 i o)⟩

/-- `SpecExact.contract_ext_exact`: `Spec.contract_ext_exact`
    for the exact family. -/
theorem SpecExact.contract_ext_exact {body : List Tok} {R S qq : Stack}
    {acts : List IOAction} {defs extra : Defs}
    (h : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧ d' = defs)) :
    SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs ++ extra)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        d' = defs ++ extra) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  obtain ⟨fuel, s1, q1, a1, d1, hpost, hexec⟩ :=
    h qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨hs1, hq1, ha1, hd1⟩ := hpost
  refine ⟨fuel, s1, q1, a1, defs ++ extra,
    ⟨hs1, hq1, ha1, rfl⟩, fun inp1 orc1 => ?_⟩
  rw [hs, hq, ha, hd]
  have hex := hexec inp1 orc1
  rw [hd1] at hex
  exact execQ_transport_exact fuel body R (qq ++ qq2) inp1 orc1
    acts defs extra s1 (q1 ++ qq2) a1 hex

/-- `Spec.toExact`: a framed spec holds on the exact stack
    (empty frame). Lets a `Spec` callee effect (`zero?` under
    `empty?` = `depth` + `zero?`) compose at an exact-stack
    goal through `SpecExact.conseq` instead of being peeled
    token-by-token inside `SpecExact`. The converse does not
    hold (exact words observe the whole stack). -/
theorem Spec.toExact {prog : List Tok}
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (h : Spec prog pre post) : SpecExact prog pre post := by
  intro qq inp orc acts defs s0 q0 hpre
  obtain ⟨f, s1, q1, a1, d1, hpost, hu⟩ :=
    h [] qq inp orc acts defs s0 q0 hpre
  exact ⟨f, s1, q1, a1, d1, hpost, fun inp1 orc1 => by
    simpa using hu inp1 orc1⟩

/-- `SpecExact.conseq`: `Spec.conseq` for the exact family. -/
theorem SpecExact.conseq {prog : List Tok}
    {pre mid : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post mid' : Stack → Stack → List IOAction → Defs → Prop}
    (h : SpecExact prog mid mid')
    (hpre : ∀ (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs),
      pre s q inp orc acts defs → mid s q inp orc acts defs)
    (hpost : ∀ (s' q' : Stack) (acts' : List IOAction) (d' : Defs),
      mid' s' q' acts' d' → post s' q' acts' d') :
    SpecExact prog pre post := by
  intro qq inp orc acts defs s0 q0 hpre0
  obtain ⟨f, s1, q1, a1, d1, hm, hu⟩ :=
    h qq inp orc acts defs s0 q0 (hpre s0 q0 inp orc acts defs hpre0)
  exact ⟨f, s1, q1, a1, d1, hpost s1 q1 a1 d1 hm, hu⟩

/-- `SpecExact.nil`: the empty program preserves everything. -/
theorem SpecExact.nil {s0 q0 : Stack} {a0 : List IOAction} {d0 : Defs} :
    SpecExact []
    (fun s q _ _ acts defs => s = s0 ∧ q = q0 ∧ acts = a0 ∧ defs = d0)
    (fun s' q' acts' d' => s' = s0 ∧ q' = q0 ∧ acts' = a0 ∧ d' = d0) := by
  intro qq inp orc acts defs s q hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨0, s0, q0, a0, d0, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ]⟩

/-- Exact-stack leaves: `clr` wipes, `depth` pushes the
    length, `print` traces the whole stack. `push`/`eq` are
    also exact (for peeling `empty?` = `depth` + `push 0` +
    `eq` entirely within `SpecExact`). -/
theorem SpecExact.clr {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.clr]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = [] ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, [], qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.depth {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.depth]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = ((R.length : Int) :: R) ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, ((R.length : Int) :: R), qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.print {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.print]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧
      acts' = acts ++ [IOAction.print R] ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts ++ [IOAction.print R], defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.push {n : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.push n]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = n :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, n :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.sub {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.sub]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (A - B) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A - B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.eq {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.eq]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (if A = B then 1 else 0) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (if A = B then 1 else 0) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

/-- `SpecIO.getc`: push the input head. Holds for any `N`
    (the byte range `0 <= N ∧ N < 256` rides along as an
    unused `_hbyte` hypothesis in generated theorems). -/
theorem SpecIO.getc {N : Int} {R qq : Stack} {tail : In}
    {acts : List IOAction} {defs : Defs} :
    SpecIO [Tok.getc]
    (fun s q inp _ acts' d => s = R ∧ q = qq ∧ inp = N :: tail ∧
      acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = N :: R ∧ q' = qq ∧ acts' = acts ∧
      d' = defs) := by
  intro Rr qq2 acts0 defs0 s0 q0 inp0 orc0 hpre
  obtain ⟨hs, hq, hi, ha, hd⟩ := hpre
  rw [hs, hq, hi, ha, hd]
  exact ⟨1, N :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by simp [execQ, step]⟩

/-- `SpecIO.clock`: push the oracle head. -/
theorem SpecIO.clock {o : Int} {R qq : Stack} {tail : Oracle}
    {acts : List IOAction} {defs : Defs} :
    SpecIO [Tok.clock]
    (fun s q _ orc acts' d => s = R ∧ q = qq ∧ orc = o :: tail ∧
      acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = o :: R ∧ q' = qq ∧ acts' = acts ∧
      d' = defs) := by
  intro Rr qq2 acts0 defs0 s0 q0 inp0 orc0 hpre
  obtain ⟨hs, hq, ho, ha, hd⟩ := hpre
  rw [hs, hq, ho, ha, hd]
  exact ⟨1, o :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by simp [execQ, step]⟩

/-- `SpecIO.rand`: push `o % max` with its range. The guard
    `0 < max` arrives as an explicit hypothesis (closed from
    the outer `hw` by `assumption`/`omega`); the range rides
    in the post, proved once here by the `Int.emod` lemmas. -/
theorem SpecIO.rand {M o : Int} {R qq : Stack} {tail : Oracle}
    {acts : List IOAction} {defs : Defs} (h : 0 < M) :
    SpecIO [Tok.rand]
    (fun s q _ orc acts' d => s = M :: R ∧ q = qq ∧ orc = o :: tail ∧
      acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (o % M) :: R ∧ q' = qq ∧ acts' = acts ∧
      d' = defs ∧ 0 ≤ o % M ∧ o % M < M) := by
  intro Rr qq2 acts0 defs0 s0 q0 inp0 orc0 hpre
  obtain ⟨hs, hq, ho, ha, hd⟩ := hpre
  rw [hs, hq, ho, ha, hd]
  have hne : M ≠ 0 := by omega
  have hnonneg : 0 ≤ o % M := Int.emod_nonneg o hne
  have hlt : o % M < M := by
    have h := Int.emod_lt o hne
    rwa [Int.natAbs_of_nonneg (by omega : 0 ≤ M)] at h
  exact ⟨1, (o % M) :: R, qq, acts, defs,
    ⟨rfl, rfl, rfl, rfl, hnonneg, hlt⟩,
    by simp [execQ, step]⟩

/-- `SpecExit.exit`: halt with the top input as the code. -/
theorem SpecExit.exit {N : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExit [Tok.exit]
    (fun s q _ _ acts' d => s = N :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun code acts' d' => code = N ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, N, acts, defs, ⟨rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ]⟩

/-- `Spec.cond` (nonzero): `?` runs the quotation body when the
    flag is decided nonzero. -/
theorem Spec.cond_nonzero {qv F : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    Spec [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 2, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: F :: R) ++ Rr) = (qv :: F :: (R ++ Rr)) := by simp
  rw [hstack]
  have hb : (F != 0) = true := by simp [hf]
  have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hb, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.cond` (zero): `?` drops the quotation and keeps `R`
    when the flag is decided zero. -/
theorem Spec.cond_zero {qv F : Int} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} (hf : F = 0) :
    Spec [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  refine ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: F :: R) ++ Rr) = (qv :: F :: (R ++ Rr)) := by simp
  rw [hstack]
  simp [execQ, hf]

/-- `Spec.cond_nonzero_post`: `Spec.cond_nonzero` with an arbitrary
    postcondition predicate, for snapshot arm composition. The arm
    segment chain ends in a predicate midpoint (merge picture plus
    `ensures` facts); composition plugs the arm chain into the
    concrete `hbody` here, not into `branch`'s effect theorems,
    whose quotation hypothesis no concrete arm can supply (snapshot
    probe finding). -/
theorem Spec.cond_nonzero_post {qv F : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    Spec [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 2, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: F :: R) ++ Rr) = (qv :: F :: (R ++ Rr)) := by simp
  rw [hstack]
  have hb : (F != 0) = true := by simp [hf]
  have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hb, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `Spec.cond_zero_post`: the discard arm with an arbitrary
    postcondition, discharged by a proof that the post holds of the
    untouched stack. For a merge snapshot that holds on both paths. -/
theorem Spec.cond_zero_post {qv F : Int} {R qq : Stack}
    {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hf : F = 0) (hpost : post R qq acts defs) :
    Spec [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  refine ⟨1, R, qq, acts, defs, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: F :: R) ++ Rr) = (qv :: F :: (R ++ Rr)) := by simp
  rw [hstack]
  simp [execQ, hf]

/-- `Spec.cond_if`: `?` on a computed flag. The flag value is an
    `if` inline (produced by a comparison prim upstream); the
    post pins both branches inline. Proved once by `by_cases`
    on the condition; `fbm_verify` just applies it, reconciling
    the `if`-shaped post via `Spec.conseq`. -/
theorem Spec.cond_if {qv : Int} {c : Prop} [Decidable c] {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    Spec [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: (if c then 1 else 0) :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (if c then S else R) ∧ q' = qq ∧ acts' = acts ∧
      d' = (if c then defs' else defs)) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  by_cases hc : c
  · have hflag : (if c then (1 : Int) else 0) = 1 := by simp [hc]
    have hS : (if c then S else R) = S := by simp [hc]
    have hD : (if c then defs' else defs) = defs' := by simp [hc]
    obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
      hbody Rr qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
    rw [hflag]
    refine ⟨fb + 2, s1, q1, a1, d1, ?_, ?_⟩
    · rw [hS, hD]; exact hpost
    · intro inp1 orc1
      have hstack : ((qv :: (1 : Int) :: R) ++ Rr) = (qv :: 1 :: (R ++ Rr)) := by simp
      rw [hstack]
      have hb : ((1 : Int) != 0) = true := by simp
      have hsc : sysCont qv (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
          some (body, R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
        sysCont_dispatchBody hlookup
      simp only [execQ, hb, hsc, List.append_nil]
      exact hue inp1 orc1
  · have hflag : (if c then (1 : Int) else 0) = 0 := by simp [hc]
    have hS : (if c then S else R) = R := by simp [hc]
    have hD : (if c then defs' else defs) = defs := by simp [hc]
    rw [hflag]
    refine ⟨1, R, qq, acts, defs, ?_, ?_⟩
    · rw [hS, hD]; exact ⟨rfl, rfl, rfl, rfl⟩
    · intro inp1 orc1
      have hstack : ((qv :: (0 : Int) :: R) ++ Rr) = (qv :: 0 :: (R ++ Rr)) := by simp
      rw [hstack]
      simp [execQ]

/- Head-peeling continuation lemmas (deterministic forward
   `fbm_verify`): each peels one head token `[t]` off
   `([t] ++ rest)`, computing the exact concrete mid-state from
   the pre, and leaves a single `Spec rest mid post` subgoal
   with zero metavariables. No implicit midpoints: every ghost
   (`A`, `R`, `S`, ...) is pinned by the pre (prims) or shared
explicitly between the two `Spec` premises (`eval`/`call`/
   nonzero-`cond`, whose body proof grounds them). All are
   one-line `Spec.seq` compositions over the leaf lemmas. -/
theorem Spec.push_head {n : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = n :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.push n] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.push h

theorem Spec.dup_head {A : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = A :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.dup] ++ rest)
      (fun s q _ _ a d => s = A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.dup h

theorem Spec.swap_head {X Y : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = X :: Y :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.swap] ++ rest)
      (fun s q _ _ a d => s = Y :: X :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.swap h

theorem Spec.drop_head {A : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.drop] ++ rest)
      (fun s q _ _ a d => s = A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.drop h

theorem Spec.qpush_head {B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = R ∧ q = B :: qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.qpush] ++ rest)
      (fun s q _ _ a d => s = B :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.qpush h

theorem Spec.qpull_head {B : Int} {rest : List Tok} {S qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = B :: S ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.qpull] ++ rest)
      (fun s q _ _ a d => s = S ∧ q = B :: qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.qpull h

theorem Spec.gt_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (if A > B then 1 else 0) :: R ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    Spec ([Tok.gt] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.gt h

theorem Spec.lt_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (if A < B then 1 else 0) :: R ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    Spec ([Tok.lt] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.lt h

theorem Spec.eq_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (if A = B then 1 else 0) :: R ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    Spec ([Tok.eq] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.eq h

theorem Spec.mul_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (A * B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.mul] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.mul h

theorem Spec.nop_head {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.nop] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.nop h

/-- System dispatch: op code 0 is nop by dispatch (`sysCore? 0 = some .nop`),
    so `Tok.call 0` steps as an identity and never reads the defs table
    (`lookup defs 0 = none` once user codes start at 256). -/
theorem Spec.call0_head {rest : List Tok} {S qq : Stack} {acts : List IOAction}
    {defs' : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.call 0] ++ rest)
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post := by
  have h0 : Spec [Tok.call 0]
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs')
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    rw [hs, hq, ha, hd]
    refine ⟨1, S, qq, acts, defs', ⟨rfl, rfl, rfl, rfl⟩, ?_⟩
    intro inp1 orc1
    have hsc : sysCont 0 (S ++ Rr) (qq ++ qq2) inp1 orc1 acts defs' =
        some ([], S ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs', ⟨[], by simp⟩⟩) := by
      unfold sysCont; simp [sysCore?, step]
    simp only [execQ, hsc]
    simp [execQ]
  exact Spec.seq h0 h

/-- System dispatch: `Tok.eval` at quotation code 0 dispatches nop
    definitionally (`dispatchBody defs 0 = some []`), consumes the
    pushed pointer, and never reads the defs table, so the eval is an
    identity on the remaining stack. -/
theorem Spec.eval0_head {rest : List Tok} {S qq : Stack} {acts : List IOAction}
    {defs' : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.eval] ++ rest)
      (fun s q _ _ a d => s = 0 :: S ∧ q = qq ∧ a = acts ∧ d = defs') post := by
  have h0 : Spec [Tok.eval]
      (fun s q _ _ a d => s = 0 :: S ∧ q = qq ∧ a = acts ∧ d = defs')
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    rw [hs, hq, ha, hd]
    refine ⟨1, S, qq, acts, defs', ⟨rfl, rfl, rfl, rfl⟩, ?_⟩
    intro inp1 orc1
    have hsc : sysCont 0 (S ++ Rr) (qq ++ qq2) inp1 orc1 acts defs' =
        some ([], S ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs', ⟨[], by simp⟩⟩) := by
      unfold sysCont; simp [sysCore?, step]
    simp [execQ, hsc]
  exact Spec.seq h0 h

theorem Spec.add_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (A + B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.add] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.add h

theorem Spec.sub_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (A - B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.sub] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.sub h

theorem Spec.land_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (_root_.land A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.land] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.land h

theorem Spec.lor_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (_root_.lor A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.lor] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.lor h

theorem Spec.lnot_head {A : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (-A - 1) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.lnot] ++ rest)
      (fun s q _ _ a d => s = A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.lnot h

theorem Spec.shl_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (_root_.shl A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.shl] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.shl h

theorem Spec.shr_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (_root_.shr A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.shr] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.shr h

theorem Spec.putc_head {N : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ++ [IOAction.putc N] ∧
        d = defs) post) :
    Spec ([Tok.putc] ++ rest)
      (fun s q _ _ a d => s = N :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.putc h

theorem Spec.putn_head {N : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ++ [IOAction.putn N] ∧
        d = defs) post) :
    Spec ([Tok.putn] ++ rest)
      (fun s q _ _ a d => s = N :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.putn h

theorem Spec.div_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (hne : B ≠ 0)
    (h : Spec rest
      (fun s q _ _ a d => s = (tdiv A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.div] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.div hne) h

theorem Spec.mod_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (hne : B ≠ 0)
    (h : Spec rest
      (fun s q _ _ a d => s = (tmod A B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.mod] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.mod hne) h

theorem Spec.pow_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (hle : 0 ≤ B)
    (h : Spec rest
      (fun s q _ _ a d => s = (A ^ B.toNat) :: R ∧ q = qq ∧ a = acts ∧
        d = defs) post) :
    Spec ([Tok.pow] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.pow hle) h

theorem Spec.cons_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : Spec rest
      (fun s q _ _ a d => s = (256 + defs.length : Int) :: R ∧ q = qq ∧ a = acts ∧
        d = defs ++ [[Tok.push A, Tok.call B]]) post) :
    Spec ([Tok.cons] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq Spec.cons h

theorem Spec.eval_head {qv : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.eval] ++ rest)
      (fun s q _ _ a d => s = qv :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.eval hlookup hbody) hrest

theorem Spec.call_head {code : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hlookup : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.call code] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.call hlookup hbody) hrest

theorem Spec.cond_zero_head {qv F : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post} (hf : F = 0)
    (hrest : Spec rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    Spec ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.cond_zero hf) hrest

theorem Spec.cond_nonzero_head {qv F : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  Spec.seq (Spec.cond_nonzero hf hlookup hbody) hrest


/-- Extension-midpoint heads (`+CONS` composition): the head
    segment ends in the extension post form, so the
    continuation holds at every extension `defs ++ extra`.
    `eval`/`call`/`cond` body contracts keep exact defs
    (`d' = defs'`); only the segment boundary is existential. -/
theorem Spec.eval_head_ext {qv : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    Spec ([Tok.eval] ++ rest)
      (fun s q _ _ a d => s = qv :: R ∧ q = qq ∧ a = acts ∧ d = defs)
      post :=
  Spec.seqExt (Spec.eval_post hlookup hbody) hrest

theorem Spec.call_head_ext {code : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hlookup : dispatchBody defs code = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    Spec ([Tok.call code] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      post :=
  Spec.seqExt (Spec.call_post hlookup hbody) hrest

theorem Spec.cond_nonzero_head_ext {qv F : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : Spec body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    Spec ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧
        d = defs)
      post :=
  Spec.seqExt (Spec.cond_nonzero_post hf hlookup hbody) hrest

/-- `SpecExact` head-peeling continuations (for `fbm_verify`):
    peel one head token off `([t] ++ rest)`, computing the
    exact mid-state from the pre. -/
theorem SpecExact.clr_head {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = [] ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.clr] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.clr h

theorem SpecExact.depth_head {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = ((R.length : Int) :: R) ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    SpecExact ([Tok.depth] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.depth h

theorem SpecExact.print_head {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧
        a = acts ++ [IOAction.print R] ∧ d = defs) post) :
    SpecExact ([Tok.print] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.print h

theorem SpecExact.push_head {n : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = n :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.push n] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.push h

theorem SpecExact.sub_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = (A - B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.sub] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.sub h

theorem SpecExact.dup {A : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.dup]
    (fun s q _ _ acts' d => s = A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = A :: A :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, A :: A :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.drop {A : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.drop]
    (fun s q _ _ acts' d => s = A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.add {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.add]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (A + B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A + B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.mul {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.mul]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (A * B) :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (A * B) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.dup_head {A : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = A :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.dup] ++ rest)
      (fun s q _ _ a d => s = A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.dup h

theorem SpecExact.drop_head {A : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.drop] ++ rest)
      (fun s q _ _ a d => s = A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.drop h

theorem SpecExact.add_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = (A + B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.add] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.add h

theorem SpecExact.mul_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = (A * B) :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.mul] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.mul h

theorem SpecExact.eq_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = (if A = B then 1 else 0) :: R ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    SpecExact ([Tok.eq] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.eq h

/-- `SpecExact` leaves and heads for frame-polymorphic tokens used inside
    exact programs (v37, `pushtop`): `gt` (branch flag), `swap`/`qpush` /
    `qpull` (queue shuffles), `eval` / `call` (quotation recursion), and
    `cond` (branch). Proved like their `Spec` counterparts but for
    `SpecExact` (exact stack, framed queue). Axioms: standard only. -/
theorem SpecExact.gt {A B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.gt]
    (fun s q _ _ acts' d => s = B :: A :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = (if A > B then 1 else 0) :: R ∧ q' = qq ∧
      acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, (if A > B then 1 else 0) :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.gt_head {A B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = (if A > B then 1 else 0) :: R ∧ q = qq ∧
        a = acts ∧ d = defs) post) :
    SpecExact ([Tok.gt] ++ rest)
      (fun s q _ _ a d => s = B :: A :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.gt h

theorem SpecExact.swap {X Y : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.swap]
    (fun s q _ _ acts' d => s = Y :: X :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = X :: Y :: R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, X :: Y :: R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.swap_head {X Y : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = X :: Y :: R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.swap] ++ rest)
      (fun s q _ _ a d => s = Y :: X :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.swap h

theorem SpecExact.qpush {B : Int} {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.qpush]
    (fun s q _ _ acts' d => s = B :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = B :: qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, R, B :: qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.qpush_head {B : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = R ∧ q = B :: qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.qpush] ++ rest)
      (fun s q _ _ a d => s = B :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.qpush h

theorem SpecExact.qpull {B : Int} {S qq : Stack} {acts : List IOAction} {defs : Defs} :
    SpecExact [Tok.qpull]
    (fun s q _ _ acts' d => s = S ∧ q = B :: qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = B :: S ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  exact ⟨1, B :: S, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩,
    by intro inp1 orc1; simp [execQ, step]⟩

theorem SpecExact.qpull_head {B : Int} {S qq : Stack} {rest : List Tok}
    {acts : List IOAction} {defs : Defs} {post}
    (h : SpecExact rest
      (fun s q _ _ a d => s = B :: S ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.qpull] ++ rest)
      (fun s q _ _ a d => s = S ∧ q = B :: qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq SpecExact.qpull h

theorem SpecExact.eval {qv : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    SpecExact [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ []) = (qv :: (R ++ [])) := by simp
  have hsc : sysCont qv R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.eval_head {qv : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    SpecExact ([Tok.eval] ++ rest)
      (fun s q _ _ a d => s = qv :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq (SpecExact.eval hlookup hbody) hrest

theorem SpecExact.call {code : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hlookup : dispatchBody defs code = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    SpecExact [Tok.call code]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hsc : sysCont code R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.call_head {code : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hlookup : dispatchBody defs code = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    SpecExact ([Tok.call code] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq (SpecExact.call hlookup hbody) hrest

theorem SpecExact.cond_nonzero {qv F : Int} {body : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs')) :
    SpecExact [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = acts ∧ d' = defs') := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 2, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hb : (F != 0) = true := by simp [hf]
  have hsc : sysCont qv R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hb, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.cond_zero {qv F : Int} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} (hf : F = 0) :
    SpecExact [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  refine ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩, ?_⟩
  intro inp1 orc1
  simp [execQ, hf]

theorem SpecExact.cond_nonzero_head {qv F : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs defs' : Defs} {post}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d => s' = S ∧ q' = qq ∧ a = acts ∧ d = defs'))
    (hrest : SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    SpecExact ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq (SpecExact.cond_nonzero hf hlookup hbody) hrest

theorem SpecExact.cond_zero_head {qv F : Int} {rest : List Tok} {R qq : Stack}
    {acts : List IOAction} {defs : Defs} {post} (hf : F = 0)
    (hrest : SpecExact rest
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs) post) :
    SpecExact ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧ d = defs) post :=
  SpecExact.seq (SpecExact.cond_zero hf) hrest


/-- `SpecExact.eval_post` / `call_post` / `cond_nonzero_post`:
    arbitrary-post variants (the `+CONS` extension post rides
    here), and the extension-midpoint heads built on them. -/
theorem SpecExact.eval_post {qv : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    SpecExact [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ []) = (qv :: (R ++ [])) := by simp
  have hsc : sysCont qv R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

/-- `SpecExact.eval_post_code`: eval at a `dispatchBody` code
    (code 0 empty quotation included). -/
theorem SpecExact.eval_post_code {qv : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hbody' : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    SpecExact [Tok.eval]
    (fun s q _ _ acts' d => s = qv :: R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hstack : ((qv :: R) ++ []) = (qv :: (R ++ [])) := by simp
  have hsc : sysCont qv R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hbody'
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.call_post {code : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hlookup : dispatchBody defs code = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    SpecExact [Tok.call code]
    (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
    post := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 1, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hsc : sysCont code R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.cond_nonzero_post {qv F : Int} {body : List Tok}
    {R qq : Stack} {acts : List IOAction} {defs : Defs}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ acts' d => s = R ∧ q = qq ∧ acts' = acts ∧ d = defs)
      post) :
    SpecExact [Tok.cond]
    (fun s q _ _ acts' d => s = qv :: F :: R ∧ q = qq ∧ acts' = acts ∧
      d = defs)
    post := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  obtain ⟨fb, s1, q1, a1, d1, hpost, hue⟩ :=
    hbody qq2 inp orc acts defs R qq ⟨rfl, rfl, rfl, rfl⟩
  refine ⟨fb + 2, s1, q1, a1, d1, hpost, ?_⟩
  intro inp1 orc1
  have hb : (F != 0) = true := by simp [hf]
  have hsc : sysCont qv R (qq ++ qq2) inp1 orc1 acts defs =
      some (body, R, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) :=
    sysCont_dispatchBody hlookup
  simp only [execQ, hb, hsc, List.append_nil]
  exact hue inp1 orc1

theorem SpecExact.eval_head_ext {qv : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    SpecExact ([Tok.eval] ++ rest)
      (fun s q _ _ a d => s = qv :: R ∧ q = qq ∧ a = acts ∧ d = defs)
      post :=
  SpecExact.seqExt (SpecExact.eval_post hlookup hbody) hrest

theorem SpecExact.call_head_ext {code : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hlookup : dispatchBody defs code = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    SpecExact ([Tok.call code] ++ rest)
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      post :=
  SpecExact.seqExt (SpecExact.call_post hlookup hbody) hrest

theorem SpecExact.cond_nonzero_head_ext {qv F : Int} {body rest : List Tok}
    {R S qq : Stack} {acts : List IOAction} {defs : Defs} {post}
    (hf : F ≠ 0) (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => s' = S ∧ q' = qq ∧ a = acts ∧
        ∃ extra : Defs, d' = defs ++ extra))
    (hrest : ∀ extra : Defs, SpecExact rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧
        d = defs ++ extra) post) :
    SpecExact ([Tok.cond] ++ rest)
      (fun s q _ _ a d => s = qv :: F :: R ∧ q = qq ∧ a = acts ∧
        d = defs)
      post :=
  SpecExact.seqExt (SpecExact.cond_nonzero_post hf hlookup hbody) hrest

/-- `Spec.dip_exact_ext`: `dip` (`swap q< eval q>`) over an
    exact-stack quotation body whose postcondition is an
    arbitrary predicate `P` on the body result stack, trace,
    and final defs — in particular a `+CONS` body such as
    `stack`, whose post existentially quantifies the allocated
    output code, the defs extension, and the output body
    contract. `dip_effect` only composes framed bodies ending
    at exact defs, so it cannot carry that existential through
    the dip; here the body runs on exactly `R` (the preserved
    value `A` rides the queue, pinned in the body post so
    `qpull` can restore it), and the conclusion existentially
    packages the body result stack under `A` with `P` intact,
    defs extension and output contract included. -/
theorem Spec.dip_exact_ext {qv A : Int} {body : List Tok}
    {R qq : Stack} {defs : Defs}
    {P : Stack → List IOAction → Defs → Prop}
    (hlookup : dispatchBody defs qv = some body)
    (hbody : SpecExact body
      (fun s q _ _ a d => s = R ∧ q = A :: qq ∧ a = [] ∧ d = defs)
      (fun s' q' a d' => q' = A :: qq ∧ P s' a d')) :
    SpecExact [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]
      (fun s q _ _ a d => s = qv :: A :: R ∧ q = qq ∧ a = [] ∧ d = defs)
      (fun s' q' a d' => ∃ sBody, s' = A :: sBody ∧ q' = qq ∧ P sBody a d') := by
  refine SpecExact.seqMid (p1 := [Tok.swap, Tok.qpush, Tok.eval])
    (p2 := [Tok.qpull])
    (mid := fun s' q' a d' => q' = A :: qq ∧ P s' a d') ?_ ?_
  · refine SpecExact.seqMid (p1 := [Tok.swap, Tok.qpush])
      (p2 := [Tok.eval])
      (mid := fun s q a d => s = qv :: R ∧ q = A :: qq ∧ a = [] ∧
        d = defs) ?_ ?_
    · exact SpecExact.seq SpecExact.swap SpecExact.qpush
    · intro qq2 inp orc acts0 defs0 s0 q0 hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact SpecExact.eval_post_code hlookup hbody qq2 inp orc acts0 defs0 s0 q0
        ⟨hs, hq, ha, hd⟩
  · intro qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hq, hP⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, d1, hpost, hexec⟩ :=
      SpecExact.qpull (B := A) (S := s0) (qq := qq) (acts := acts0)
        (defs := defs0) qq2 inp orc acts0 defs0 s0 q0 ⟨rfl, hq, rfl, rfl⟩
    obtain ⟨hs1, hq1, ha1, hd1⟩ := hpost
    rw [← ha1, ← hd1] at hP
    exact ⟨fuel, s1, q1, a1, d1, ⟨s0, hs1, hq1, hP⟩, hexec⟩


/-- `Spec.in_empty_ext`: the `in` construction
    (`[stack] dip dip [stack] dip dip`) over a quotation body
    whose contract is known only on the empty stack — the
    construction runs the body exactly there (first dive
    captures the frame, second restores it), so a framed
    `∀ R0, R0 → Out ++ R0` contract is stronger than needed
    and false for composed bodies such as `[last!] compose`
    or `[reverse!] compose`, whose exact-stack callees observe
    the whole stack. `hstack` is the `stack` capture contract
    at every defs extension of `defs` (supplied by
    `stack_effect` at the use site, so this lemma stays
    independent of the library word list); the conclusion
    existentially packages the allocated output code, the
    defs extension, and the output body contract pushing
    `Out`. -/
theorem Spec.in_empty_ext {defs : Defs} {QB self_stack lit0 lit1 : Int}
    {Fr qq Out : Stack} {B_body stackBody : List Tok}
    (hlookupLit0 : dispatchBody defs lit0 = some [Tok.call self_stack])
    (hlookupLit1 : dispatchBody defs lit1 = some [Tok.call self_stack])
    (hlookupStack : dispatchBody defs self_stack = some stackBody)
    (hstack : ∀ (extra : Defs) (Fr0 qq0 : Stack),
      SpecExact stackBody
        (fun s q _ _ a d => s = Fr0 ∧ q = qq0 ∧ a = [] ∧ d = defs ++ extra)
        (fun s' q' a d' => ∃ code, s' = [code] ∧ q' = qq0 ∧ a = [] ∧
          (∃ e : Defs, d' = (defs ++ extra) ++ e) ∧
          ∃ body, dispatchBody d' code = some body ∧
            ∀ (R0 qq1 : Stack), Spec body
              (fun st qu _ _ acts d => st = R0 ∧ qu = qq1 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Fr0 ++ R0 ∧ q'' = qq1 ∧
                acts' = [] ∧ d'' = d')))
    (hlookupQB : dispatchBody defs QB = some B_body)
    (hbodyEmpty : ∀ qq0 : Stack, SpecExact B_body
      (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
        acts' = [] ∧ d' = defs)) :
    SpecExact ([Tok.push lit0] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        ([Tok.push lit1] ++ [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
      (fun s q _ _ a d => s = QB :: Fr ∧ q = qq ∧ a = [] ∧ d = defs)
      (fun s' q' a d' => ∃ out_code, s' = out_code :: Fr ∧ q' = qq ∧
        a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
        ∃ out_body, dispatchBody d' out_code = some out_body ∧
          ∀ (X qq0 : Stack), Spec out_body
            (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
            (fun s'' q'' acts' d'' => s'' = Out ++ X ∧ q'' = qq0 ∧
              acts' = [] ∧ d'' = d')) := by
  have hdip1 : ∀ Fr : Stack,
      SpecExact [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]
        (fun s q _ _ a d => s = lit0 :: QB :: Fr ∧ q = qq ∧ a = [] ∧ d = defs)
        (fun s' q' a d' => ∃ sBody, s' = QB :: sBody ∧ q' = qq ∧
          ∃ code, sBody = [code] ∧ a = [] ∧
            (∃ extra : Defs, d' = defs ++ extra) ∧
            ∃ body, dispatchBody d' code = some body ∧
              ∀ (R0 qq0 : Stack), Spec body
                (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
                (fun s'' q'' acts' d'' => s'' = Fr ++ R0 ∧ q'' = qq0 ∧
                  acts' = [] ∧ d'' = d')) := by
    intro Fr
    refine Spec.dip_exact_ext (P := fun sBody a d' =>
      ∃ code, sBody = [code] ∧ a = [] ∧
        (∃ extra : Defs, d' = defs ++ extra) ∧
        ∃ body, dispatchBody d' code = some body ∧
          ∀ (R0 qq0 : Stack), Spec body
            (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
            (fun s'' q'' acts' d'' => s'' = Fr ++ R0 ∧ q'' = qq0 ∧
              acts' = [] ∧ d'' = d')) hlookupLit0 ?_
    refine SpecExact.conseq
      (SpecExact.call_post hlookupStack
        (SpecExact.conseq (hstack [] Fr (QB :: qq))
          (fun s q inp orc acts d hpre => by
            obtain ⟨hs, hq, ha, hd⟩ := hpre
            exact ⟨hs, hq, ha, by simpa using hd⟩)
          (fun s' q' acts' d' hpost => hpost)))
      (fun s q inp orc acts d hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨code, hs, hq, ha, ⟨e, he⟩, hens⟩ := hpost
    exact ⟨hq, code, hs, ha, ⟨e, by simpa using he⟩, hens⟩
  have hdip2 : ∀ (code : Int) (e1 : Defs) (Out : Stack),
      (∀ qq0 : Stack, SpecExact B_body
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs)) →
      SpecExact [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]
        (fun s q _ _ a d => s = QB :: [code] ∧ q = qq ∧ a = [] ∧
          d = defs ++ e1)
        (fun s' q' a d' => ∃ sBody, s' = code :: sBody ∧ q' = qq ∧
          sBody = Out ∧ a = [] ∧ d' = defs ++ e1) := by
    intro code e1 Out hbodyOut
    refine Spec.dip_exact_ext (P := fun sBody a d' => sBody = Out ∧ a = [] ∧ d' = defs ++ e1) (dispatchBody_ext hlookupQB) ?_
    refine SpecExact.conseq
      (SpecExact.contract_ext_exact (hbodyOut (code :: qq)))
      (fun s q inp orc acts d hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨hs, hq, ha, hd⟩ := hpost
    exact ⟨hq, hs, ha, hd⟩
  have hdip3 : ∀ (code : Int) (e1 : Defs) (Out : Stack),
      SpecExact ([Tok.push lit1] ++
          [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
        (fun s q _ _ a d => s = code :: Out ∧ q = qq ∧ a = [] ∧
          d = defs ++ e1)
        (fun s' q' a d' => ∃ sBody, s' = code :: sBody ∧ q' = qq ∧
          ∃ code2, sBody = [code2] ∧ a = [] ∧
            (∃ extra : Defs, d' = (defs ++ e1) ++ extra) ∧
            ∃ body, dispatchBody d' code2 = some body ∧
              ∀ (R0 qq0 : Stack), Spec body
                (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
                (fun s'' q'' acts' d'' => s'' = Out ++ R0 ∧ q'' = qq0 ∧
                  acts' = [] ∧ d'' = d')) := by
    intro code e1 Out
    refine SpecExact.seq SpecExact.push ?_
    refine Spec.dip_exact_ext (P := fun sBody a d' =>
      ∃ code2, sBody = [code2] ∧ a = [] ∧
        (∃ extra : Defs, d' = (defs ++ e1) ++ extra) ∧
        ∃ body, dispatchBody d' code2 = some body ∧
          ∀ (R0 qq0 : Stack), Spec body
            (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
            (fun s'' q'' acts' d'' => s'' = Out ++ R0 ∧ q'' = qq0 ∧
              acts' = [] ∧ d'' = d')) (dispatchBody_ext hlookupLit1) ?_
    refine SpecExact.conseq
      (SpecExact.call_post (dispatchBody_ext hlookupStack)
        (hstack e1 Out (code :: qq)))
      (fun s q inp orc acts d hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨code2, hs, hq, ha, hext, hens⟩ := hpost
    exact ⟨hq, code2, hs, ha, hext, hens⟩
  have hdip4 : ∀ (Fr : Stack) (code code2 : Int) (e1 e2 : Defs)
      (body1 : List Tok),
      dispatchBody (defs ++ e1) code = some body1 →
      (∀ (R0 qq0 : Stack), Spec body1
        (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ e1)
        (fun s'' q'' acts' d'' => s'' = Fr ++ R0 ∧ q'' = qq0 ∧
          acts' = [] ∧ d'' = defs ++ e1)) →
      SpecExact [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]
        (fun s q _ _ a d => s = code :: [code2] ∧ q = qq ∧ a = [] ∧
          d = (defs ++ e1) ++ e2)
        (fun s' q' a d' => ∃ sBody, s' = code2 :: sBody ∧ q' = qq ∧
          sBody = Fr ∧ a = [] ∧ d' = (defs ++ e1) ++ e2) := by
    intro Fr code code2 e1 e2 body1 hlookupcode hens1
    refine Spec.dip_exact_ext (P := fun sBody a d' => sBody = Fr ∧ a = [] ∧ d' = (defs ++ e1) ++ e2) (dispatchBody_ext hlookupcode) ?_
    refine SpecExact.conseq
      (Spec.toExact (Spec.contract_ext_exact (hens1 [] (code2 :: qq))))
      (fun s q inp orc acts d hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨hs, hq, ha, hd⟩ := hpost
    exact ⟨hq, by simpa using hs, ha, hd⟩
  have key : SpecExact ([Tok.push lit0] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        ([Tok.push lit1] ++ [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
        (fun s q _ _ a d => s = QB :: Fr ∧ q = qq ∧ a = [] ∧ d = defs)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: Fr ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    show SpecExact ([Tok.push lit0] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull] ++
        ([Tok.push lit1] ++ [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) ++
        [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) _ _
    refine SpecExact.seqMid
      (p1 := [Tok.push lit0] ++ [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
      (mid := fun s' q' a d' => ∃ sBody, s' = QB :: sBody ∧ q' = qq ∧
        ∃ code, sBody = [code] ∧ a = [] ∧
          (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ body, dispatchBody d' code = some body ∧
            ∀ (R0 qq0 : Stack), Spec body
              (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Fr ++ R0 ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) ?_ ?_
    · exact SpecExact.seq SpecExact.push (hdip1 Fr)
    · intro qq2 inp orc acts0 defs0 s0 q0 hpre
      obtain ⟨sBody, hs, hq, code, hsBody, ha, ⟨e1, hd1⟩, body1,
        hlookupcode, hens1⟩ := hpre
      subst hsBody
      rw [hd1] at hlookupcode hens1
      refine (SpecExact.seqMid
        (p1 := [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
        (mid := fun s' q' a d' => ∃ sBody, s' = code :: sBody ∧ q' = qq ∧
          sBody = Out ∧ a = [] ∧ d' = defs ++ e1) (hdip2 code e1 Out hbodyEmpty) ?_)
        qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hd1⟩
      intro qq3 inp3 orc3 acts3 defs3 s3 q3 hpre3
      obtain ⟨sBody3, hs3, hq3, hsBody3, ha3, hd3⟩ := hpre3
      rw [hsBody3] at hs3
      refine (SpecExact.seqMid
        (p1 := [Tok.push lit1] ++ [Tok.swap, Tok.qpush, Tok.eval, Tok.qpull])
        (mid := fun s' q' a d' => ∃ sBody, s' = code :: sBody ∧ q' = qq ∧
          ∃ code2, sBody = [code2] ∧ a = [] ∧
            (∃ extra : Defs, d' = (defs ++ e1) ++ extra) ∧
            ∃ body, dispatchBody d' code2 = some body ∧
              ∀ (R0 qq0 : Stack), Spec body
                (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d')
                (fun s'' q'' acts' d'' => s'' = Out ++ R0 ∧ q'' = qq0 ∧
                  acts' = [] ∧ d'' = d')) (hdip3 code e1 Out) ?_)
        qq3 inp3 orc3 acts3 defs3 s3 q3 ⟨hs3, hq3, ha3, hd3⟩
      intro qq4 inp4 orc4 acts4 defs4 s4 q4 hpre4
      obtain ⟨sBody4, hs4, hq4, code2, hsBody4, ha4, ⟨e2, hd4⟩, body2,
        hlookupcode2, hens2⟩ := hpre4
      subst hsBody4
      rw [hd4] at hlookupcode2 hens2
      refine (SpecExact.conseq (hdip4 Fr code code2 e1 e2 body1
          hlookupcode hens1)
        (fun s q inp orc acts d hpre => hpre) ?_)
        qq4 inp4 orc4 acts4 defs4 s4 q4 ⟨hs4, hq4, ha4, hd4⟩
      intro s' q' acts' d' hpost
      obtain ⟨sBody5, hs5, hq5, hsBody5, ha5, hd5⟩ := hpost
      subst hsBody5
      refine ⟨code2, hs5, hq5, ha5, ⟨e1 ++ e2, ?_⟩, body2, ?_, ?_⟩
      · rw [hd5, List.append_assoc]
      · rw [hd5]; exact hlookupcode2
      · rw [hd5]; exact hens2
  exact key

/-- Base case: the empty program preserves everything, so a
    `Spec []` goal follows from the pure implication
    `pre → post`. `fbm_verify` discharges the implication by
    intro + `assumption`/`simp_all`/`omega`/`decide` (branch
    decisions in context reconcile computed vs stated posts). -/
theorem Spec.nil_close {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (h : ∀ (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs),
      pre s q inp orc acts defs → post s q acts defs) :
    Spec [] pre post := by
  intro R qq inp orc acts defs s q hpre
  exact ⟨0, s, q, acts, defs, h s q inp orc acts defs hpre,
    by intro inp1 orc1; simp [execQ]⟩

/-- Base case for `SpecExact`: `SpecExact []` follows from
    `pre → post` (same dischargers as `Spec.nil_close`). -/
theorem SpecExact.nil_close
    {pre : Stack → Stack → In → Oracle → List IOAction → Defs → Prop}
    {post : Stack → Stack → List IOAction → Defs → Prop}
    (h : ∀ (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction) (defs : Defs),
      pre s q inp orc acts defs → post s q acts defs) :
    SpecExact [] pre post := by
  intro qq inp orc acts defs s q hpre
  exact ⟨0, s, q, acts, defs, h s q inp orc acts defs hpre,
    by intro inp1 orc1; simp [execQ]⟩

/- Iteration and range helpers (complete-core-ff-effects Phase 1):
   `_loop` executes an arbitrary quotation `[B]` `N` times (`N ≥ 0`).
   `SpecIter` folds a Lean endofunction on stacks `n` times so
   `_loop_effect`, `loop_effect`, `times_effect`, and `seq_effect`
   state clean contracts; `intRange` builds the concrete integer
   lists that `range_effect` and `count_effect` instantiate with
   `succ`. Axioms: standard only. -/
def SpecIter : Nat → (Stack → Stack) → Stack → Stack
  | 0, _, s => s
  | n + 1, f, s => f (SpecIter n f s)

theorem SpecIter_zero (f : Stack → Stack) (s : Stack) :
    SpecIter 0 f s = s := rfl

theorem SpecIter_succ (n : Nat) (f : Stack → Stack) (s : Stack) :
    SpecIter (n + 1) f s = f (SpecIter n f s) := rfl

theorem SpecIter_add (m n : Nat) (f : Stack → Stack) (s : Stack) :
    SpecIter (m + n) f s = SpecIter m f (SpecIter n f s) := by
  induction m generalizing s with
  | zero => simp [SpecIter]
  | succ k ih =>
    have h : k + 1 + n = (k + n) + 1 := by omega
    rw [h]
    simp [SpecIter_succ, ih]

/-- `SpecIterN f n a` iterates a single-value map `f : Int → Int`
    `n` times starting from `a`. This is the form `_loop`'s
    contract uses: the quotation `[B]` maps the accumulator `X`
    to `f X` (rest and queue preserved), so after `N` iterations
    the accumulator is `SpecIterN f N.toNat A`. -/
def SpecIterN (f : Int → Int) : Nat → Int → Int
  | 0, a => a
  | n + 1, a => f (SpecIterN f n a)

theorem SpecIterN_zero (f : Int → Int) (a : Int) :
    SpecIterN f 0 a = a := rfl

theorem SpecIterN_succ (n : Nat) (f : Int → Int) (a : Int) :
    SpecIterN f (n + 1) a = f (SpecIterN f n a) := rfl

/-- One `_loop` iteration step on stacks: `B` maps `X :: r` to
    `(F X) :: X :: r` (pushes `F X` on top, preserves `X` and the
    rest — the contract of a functional quotation slot
    `[X -- F X]`, e.g. `succ`). -/
def SpecPush1 (F : Int → Int) : Stack → Stack
  | [] => []
  | x :: r => (F x) :: x :: r

/-- `_loop`'s accumulator history: `n` iterations of `B` starting
    from `A :: R0`, outermost-first. `SpecHist2 F 0 A R0 = [A] ++ R0`
    and each step pushes the next value on top, so
    `SpecHist2 succ 4 3 [] = [7, 6, 5, 4, 3]` (top-first), i.e.
    `range 3 7` pushes `3, 4, 5, 6, 7`. -/
def SpecHist2 (F : Int → Int) (n : Nat) (A : Int) (R0 : Stack) : Stack :=
  SpecIter n (SpecPush1 F) (A :: R0)

@[simp] theorem SpecHist2_zero (F : Int → Int) (A : Int) (R0 : Stack) :
    SpecHist2 F 0 A R0 = A :: R0 := rfl

@[simp] theorem SpecHist2_succ (F : Int → Int) (n : Nat) (A : Int) (R0 : Stack) :
    SpecHist2 F (n + 1) A R0 =
      SpecPush1 F (SpecHist2 F n A R0) := rfl

/-- `SpecIter` commutes with one more application on the left:
    iterating `n` times starting from `s x` is one step applied
    to iterating `n` times from `x`. -/
theorem SpecIter_step_comm (n : Nat) (s : Stack → Stack) (x : Stack) :
    SpecIter n s (s x) = s (SpecIter n s x) := by
  induction n generalizing x with
  | zero => rfl
  | succ k ih => simp [SpecIter_succ, ih]

/-- The `_loop` assembly equation: one outer iteration from `A`
    is `k` iterations starting from the pushed value `F A` on top
    of `A :: R0`. Closes the inductive step of `_loop`/`loop`/`times`/
    `seq` when `simp` rewrites with it. -/
@[simp] theorem SpecHist2_shift (F : Int → Int) (k : Nat) (A : Int) (R0 : Stack) :
    SpecHist2 F (k + 1) A R0 =
      SpecHist2 F k (F A) (A :: R0) :=
  (SpecIter_step_comm k _ _).symm

/-- Assembly in pushed form: `k` iterations from the pushed value
    `(F X) :: X :: R` is one `SpecPush1` step applied to `k`
    iterations from `X :: R`. This is the exact shape fbm_verify's
    final reconciliation needs after the body hypothesis assigns
    the accumulator and rest metas. -/
@[simp] theorem SpecHist2_push (F : Int → Int) (k : Nat) (X : Int) (R : Stack) :
    SpecHist2 F k (F X) (X :: R) =
      SpecPush1 F (SpecHist2 F k X R) :=
  SpecIter_step_comm k (SpecPush1 F) (X :: R)


/-- `intRange lo hi` is `[hi-1, ..., lo]` (top-first order: the head
    is the top of the pushed range). Empty when `hi ≤ lo`. Defined by
    recursion on the Nat distance so `range`/`count` specs compute it
    directly from `A`, `B` inputs; `..R (intRange A B)` then means
    `intRange A B ++ R`. -/
def intRangeAux : Nat → Int → List Int
  | 0, _ => []
  | n + 1, lo => (lo + (n : Int)) :: intRangeAux n lo

def intRange (lo hi : Int) : List Int :=
  intRangeAux ((hi - lo).toNat) lo

theorem intRange_of_le (lo hi : Int) (h : hi ≤ lo) :
    intRange lo hi = [] := by
  have h0 : (hi - lo).toNat = 0 := by omega
  simp [intRange, intRangeAux, h0]

@[simp] theorem intRange_succ_of_le (lo hi : Int) (h : lo ≤ hi) :
    intRange lo (hi + 1) = hi :: intRange lo hi := by
  have hge : (0 : Int) ≤ hi - lo := by omega
  have h1 : hi + 1 - lo = (hi - lo) + 1 := by omega
  have h2 : ((hi + 1 - lo).toNat) = ((hi - lo).toNat + 1) := by
    rw [h1, Int.toNat_add hge (by omega : (0 : Int) ≤ 1)]
    rfl
  have hcast : (Nat.cast ((hi - lo).toNat) : Int) = hi - lo :=
    Int.toNat_of_nonneg hge
  simp only [intRange, h2, intRangeAux]
  congr 1
  omega

/-- List-append / depth helpers for rotation and range posts:
    `R ++ [A]` length, cons-append reassociation, and
    `List.length` casting used by `pushtop`/`depth` reasoning. -/
theorem append_singleton_length (R : Stack) (A : Int) :
    (R ++ [A]).length = R.length + 1 := by
  simp

theorem cons_append_singleton (A : Int) (R : Stack) (B : Int) :
    (A :: R) ++ [B] = A :: (R ++ [B]) := by
  rfl

theorem length_cons_add_one (A : Int) (R : Stack) :
    (A :: R).length = R.length + 1 := by
  simp

/-- History of `succ` iterations is the integer range: `n`
    iterations from `A` push `A, ..., A+n`, i.e. `intRange`.
    Connects `seq`-based proofs (`range`, `count`) to `intRange` posts. -/
@[simp]
theorem SpecHist2_succ_range (n : Nat) (A : Int) (R0 : Stack) :
    SpecHist2 (fun x => x + 1) n A R0 = intRange A (A + (n : Int) + 1) ++ R0 := by
  induction n generalizing A with
  | zero =>
    have h : (A + 1 - A).toNat = 1 := by omega
    simp [SpecHist2, SpecIter, intRange, h, intRangeAux]
  | succ k ih =>
    have h1 : A ≤ A + (k : Int) := by omega
    have h2 : A ≤ A + ((k + 1 : Nat) : Int) := by omega
    have e1 := intRange_succ_of_le A (A + (k : Int)) h1
    have e2 := intRange_succ_of_le A (A + ((k + 1 : Nat) : Int)) h2
    have e1b : intRange A (A + ((k + 1 : Nat) : Int)) =
        (A + (k : Int)) :: intRange A (A + (k : Int)) := by
      have ce : A + ((k + 1 : Nat) : Int) = A + (k : Int) + 1 := by omega
      rw [ce]; exact e1
    have key : (A + (k : Int)) + 1 = A + ((k + 1 : Nat) : Int) := by omega
    simp only [SpecHist2_succ]
    rw [ih, e2, e1b, e1]
    simp only [List.cons_append, SpecPush1]
    rw [key]

open Lean Elab Tactic Meta in
section
/- `fbm_verify` automation (compositional-lean-prover Phase A):
   discharges `Spec` goals directly: unfolds `++` `Prog`
   definitions, splits `p1 ++ p2` via `Spec.seq`, discharges
   primitives via the `Spec.*` prim lemmas, `eval`/`call` via
   quotation-slot hypotheses, `cond` via `Spec.cond_if`
   (computed flags) / `cond_nonzero` / `cond_zero` (decided
   flags), allocates quotation literals via `Spec.cons`,
   applies callee `Spec` lemmas passed in `[...]`, reconciles
   postconditions via `Spec.conseq`, and closes arithmetic
   with `split`/`omega`/`decide`. Uniform proof for
   non-recursive `@effect` goals; recursive words stay
   `@rec-effect` with human induction. -/
syntax "fbm_verify" ("[" term,* "]")? : tactic
syntax "fbm_verify_sealed" "[" ident,* "]" : tactic

/-- Goal type with `mdata` stripped. A `have` (like the decision
    facts the `@by-induction` Nat skeleton emits) can wrap the
    goal's type in `mdata`, which `getAppFn` / `getAppArgs` /
    `isConstOf` do not see through (empty args, wrapper head).
    Every top-level goal-type dissection must use this. -/
def FbmVerify.goalTy (mvar : MVarId) : TacticM Expr := do
  return (← instantiateMVars (← mvar.getType)).consumeMData

/-- Whether an expression carries the `+CONS` defs-extension
    conjunct (`∃ extra : Defs, d' = defs ++ extra`). Gates every
    extension-composition automation path, so unflagged proof
    search does not move. -/
def FbmVerify.postHasExt (e : Expr) : Bool :=
  (e.find? fun x =>
    x.isAppOf `Exists && (x.getAppArgs[0]!).isConstOf `Defs).isSome

/-- Whether the main goal is a `Spec`-family goal whose post
    carries the `+CONS` extension conjunct. -/
def FbmVerify.goalPostHasExt : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let args := ty.getAppArgs
    if args.size != 3 then return false
    return FbmVerify.postHasExt args[2]!
  catch _ => return false

/-- Whether the main goal's pre pins defs to an append
    (`d = defs ++ extra`): the shape a `+CONS` continuation or
    a transported body contract presents. Gates contract
    transport automation. -/
def FbmVerify.goalPreHasAppend : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let args := ty.getAppArgs
    if args.size != 3 then return false
    return (args[1]!.find? fun x =>
      x.isAppOf `HAppend.hAppend || x.isAppOf `List.append).isSome
  catch _ => return false

def FbmVerify.falsePresent : TacticM Bool := do
  try
    for g in (← getGoals) do
      if (← FbmVerify.goalTy g).isConstOf `False then return true
    return false
  catch _ => return false

/-- Run `act`, rolling back on failure (`false` or exception).
    Uses full `saveState`/`restoreState` (not just goals+mctx):
    a failing `exact`/`apply` can otherwise leak postponed
    elaboration, caches, or error state that poison later
    attempts on the same goal. -/
def FbmVerify.atomic (act : TacticM Bool) : TacticM Bool := do
  let saved ← saveState
  try
    if ← act then return true
    else
      restoreState saved
      return false
  catch e =>
    restoreState saved
    throw e

def FbmVerify.tryApply (stx : TSyntax `tactic) : TacticM Bool := do
  FbmVerify.atomic do
    try
      let hadFalse ← FbmVerify.falsePresent
      (try evalTactic stx catch e => throw e)
      -- A step that simplifies some goal to `False` (`simp_all`
      -- refuting via a hyp) is a vacuous branch if the `False`
      -- closes, else a wrong grounding that must not count as
      -- progress: abandon it (the throw backtracks goals and
      -- metas) so the underlying mismatch stays loud.
      if !hadFalse then
        if ← FbmVerify.falsePresent then
          -- Vacuous branch: close it as real progress.
          try evalTactic (← `(tactic| contradiction)) catch _ => pure ()
          try evalTactic (← `(tactic| omega)) catch _ => pure ()
          if ← FbmVerify.falsePresent then
            logInfo m!"fbm_verify: abandoning refuting step {stx}"
            throwError "fbm_verify: step produced unclosable False"
      return true
    catch _ => return false

/-- Closer: run `stx` on the focused goal, succeeding only if the
    focused goal is discharged (assigned). Anything else —
    simplify-without-close, new side goals — is rolled back, so a
    heavy tactic like `simp_all` can never mangle a live `Spec`
    goal. Used for contradictory branches (dead `cond` arms after
    `splitSingle`): `contradiction`/`simp_all`/`omega` derive
    `False` from the branch hyps and close any goal. -/
def FbmVerify.tryClose (stx : TSyntax `tactic) : TacticM Bool := do
  FbmVerify.atomic do
    try
      let mvar ← getMainGoal
      evalTactic stx
      return (← mvar.isAssigned)
    catch _ => return false

/-- Per-hypothesis atomic `assumption`: for each local
    hypothesis (most recent first), `isDefEq`-unify its type
    against the goal and `assign` on success, rolling back
    after every failed hypothesis. Uses the hypothesis `Expr`
    directly (no name resolution, no elaborator): `exact h`
    via syntax can miss hyps that iteration sees when the
    ambient context lags the goal's. A bare `assumption`
    leaves partial assignments from one failed hypothesis
    behind, poisoning the next attempt when several
    `Spec`/`lookup` hyps share side-goal metavariables
    (`?body`, midpoints). -/
def FbmVerify.atomicAssumption : TacticM Bool := do
  try
    let mut decls : Array LocalDecl := #[]
    for ldecl in (← getLCtx) do decls := decls.push ldecl
    for ldecl in decls.reverse do
      if ldecl.isImplementationDetail then continue
      let ok ← FbmVerify.atomic do
        let hty ← instantiateMVars (← inferType ldecl.toExpr)
        let mvar ← getMainGoal
        let gty ← instantiateMVars (← mvar.getType)
        if ← isDefEq hty gty then
          mvar.assign ldecl.toExpr
          return true
        else return false
      if ok then return true
      -- (B) SPIKE: a generic body contract `∀ (R0 qq0 : Stack), Spec body ...`
      -- cannot close an eval-point goal by plain isDefEq (a Pi type is not
      -- defeq to a Spec application). Instantiate its binders with fresh
      -- metavariables and retry: unification then derives the frame R0
      -- (the dispatch stack below the body's inputs) and the queue qq0
      -- from the goal's pre — the dispatch stack is computed by the
      -- unifier, not by Python.
      -- Guards (learned from the first version breaking 4/162):
      -- only data binders (no Prop binders) and only a Spec/SpecExact
      -- body. A ∀ induction hypothesis like `ih` has Prop binders
      -- (`0 ≤ N`, `N.toNat = k`); instantiating it here would assign the
      -- goal while leaving those proof metavariables dangling
      -- ("don't know how to synthesize placeholder"). `ih` stays on its
      -- guarded tryIHDep path. Generic body contracts quantify only over
      -- frame/queue/value variables, so the guards do not exclude them.
      let okForall ← FbmVerify.atomic do
        let hty ← instantiateMVars (← inferType ldecl.toExpr)
        if !hty.isForall then return false
        let (mvars, _, body) ← forallMetaTelescope hty
        for mv in mvars do
          let bty ← inferType mv
          if ← isProp bty then return false
        let bfn := body.getAppFn
        if !(bfn.isConstOf `Spec || bfn.isConstOf `SpecExact) then return false
        let mvar ← getMainGoal
        let gty ← instantiateMVars (← mvar.getType)
        if ← isDefEq body gty then
          mvar.assign (mkAppN ldecl.toExpr mvars)
          return true
        else return false
      if okForall then return true
    return false
  catch _ => return false

def FbmVerify.introFresh : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    -- Do not intro into a `Spec`: `seq`/`eval`/prims apply at
    -- `Spec` level; the `∃ fuel` inside is supplied by lemmas.
    -- Do not intro a negation (`F ≠ 0`, `¬P`): that masks an
    -- unprovable side-goal as `⊢ False` instead of leaving it
    -- for `assumption`/`omega`/`decide`. (`whnfR` is
    -- reducible-only and need not unfold `Ne`/`Not`, so check
    -- the heads before unfolding too.)
    if ty.getAppFn.isConstOf `Ne then return false
    if ty.getAppFn.isConstOf `Not then return false
    let tyWhnf ← whnfR ty
    if tyWhnf.getAppFn.isConstOf `Spec then return false
    if tyWhnf.getAppFn.isConstOf `SpecExact then return false
    if tyWhnf.getAppFn.isConstOf `SpecIO then return false
    if tyWhnf.getAppFn.isConstOf `SpecExit then return false
    if tyWhnf.getAppFn.isConstOf `Ne then return false
    if tyWhnf.isForall then
      let (_, body) ← forallTelescope tyWhnf fun xs b =>
        return (xs, b)
      if body.isConstOf `False then return false
    let n ← mkFreshUserName `h
    return ← FbmVerify.atomic do
      evalTactic (← `(tactic| intro $(mkIdent n):ident))
      return true
  catch _ => return false

def FbmVerify.isZeroLit : Expr → Bool
  | .lit (.natVal 0) => true
  | e =>
    e.getAppFn.isConstOf `OfNat.ofNat &&
    e.getAppArgs.any fun a => match a with
      | .lit (.natVal 0) => true
      | _ => false

/-- Match `s = qv :: F :: rest` (up to reducible unfolding),
    returning the flag `F`. -/
def FbmVerify.flagOfStackEq (s : Expr) (h : Expr) : MetaM (Option Expr) := do
  if !h.getAppFn.isConstOf `Eq then return none
  let args := h.getAppArgs
  if args.size != 3 then return none
  if args[1]! != s then return none
  let rhsWhnf ← whnf args[2]!
  let a1 := rhsWhnf.getAppArgs
  if a1.size < 3 then return none
  let restWhnf ← whnf a1[2]!
  let a2 := restWhnf.getAppArgs
  if a2.size < 3 then return none
  return some a2[1]!

/-- Extract the `cond` flag `F` from a `Spec [Tok.cond]` goal
    (`s = qv :: F :: rest` in the pre), if the goal has that
    shape. -/
def FbmVerify.condGoalFlag : TacticM (Option Expr) := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(ty.getAppFn.isConstOf `Spec || ty.getAppFn.isConstOf `SpecExact) then return none
    let args := ty.getAppArgs
    if args.size != 3 then return none
    let progWhnf ← whnf args[0]!
    if !progWhnf.getAppFn.isConstOf `List.cons then return none
    let pargs := progWhnf.getAppArgs
    if pargs.size < 3 then return none
    if pargs[1]! != mkConst `Tok.cond then return none
    let pre := args[1]!
    forallTelescope (← inferType pre) fun xs _ => do
      if xs.size < 6 then return none
      let body ← whnf (mkAppN pre xs)
      let mut conj := body
      let mut found : Option Expr := none
      for _ in List.range 8 do
        if found.isSome then break
        if conj.getAppFn.isConstOf `And then
          let cargs := conj.getAppArgs
          if cargs.size != 2 then break
          if let some F ← FbmVerify.flagOfStackEq xs[0]! cargs[0]! then
            found := some F
          conj := cargs[1]!
        else
          if let some F ← FbmVerify.flagOfStackEq xs[0]! conj then
            found := some F
          break
      return found
  catch _ => return none

/-- Head token constructor of the goal program: unfolds `Prog`
    definitions and `++` via `whnf`. Returns `` `nil `` for the
    empty program, the `Tok.*` constructor name for a head
    token, or `none` when the head is stuck (neutral/metas).
    `refine` + `isDefEq` replays the same unfolding when the
    head lemma is applied, so no goal rewriting is needed. -/
def FbmVerify.headTok : TacticM (Option Name) := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    if !(fn.isConstOf `Spec || fn.isConstOf `SpecExact ||
         fn.isConstOf `SpecIO || fn.isConstOf `SpecExit) then return none
    let args := ty.getAppArgs
    -- `Spec`/`SpecExact`/`SpecIO`/`SpecExit` goals carry
    -- `(prog, pre, post)`; `SpecErr` goals carry `(prog, pre)`.
    -- Either way the program is `args[0]`.
    if args.size != 3 && args.size != 2 then return none
    let prog ← instantiateMVars args[0]!
    if prog.hasMVar then return none
    let pw ← whnf prog
    if pw.getAppFn.isConstOf `List.nil then return some `nil
    -- `List.cons {α} head tail`: head is args[1] (args[0] is `α`).
    if !pw.isAppOfArity `List.cons 3 then return none
    let t ← whnf (pw.getAppArgs[1]!)
    if t.hasMVar then return none
    match t.getAppFn with
    | .const n _ => return some n
    | _ => return none
  catch _ => return none

/-- Head of the pre stack (`qv` in `s = qv :: R`), if the goal
has that shape. -/
def FbmVerify.preHeadQv : TacticM (Option Expr) := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(ty.getAppFn.isConstOf `Spec || ty.getAppFn.isConstOf `SpecExact) then return none
    let args := ty.getAppArgs
    if args.size != 3 then return none
    let pre := args[1]!
    forallTelescope (← inferType pre) fun xs _ => do
      if xs.size < 6 then return (none : Option Expr)
      let body ← whnf (mkAppN pre xs)
      let mut conj := body
      let mut result : Option Expr := none
      for _ in List.range 8 do
        if result.isSome then break
        if conj.getAppFn.isConstOf `And then
          let cargs := conj.getAppArgs
          if cargs.size != 2 then break
          let h := cargs[0]!
          if h.getAppFn.isConstOf `Eq then
            let ha := h.getAppArgs
            if ha.size == 3 && ha[1]! == xs[0]! then
              let rhs ← whnf ha[2]!
              let a1 := rhs.getAppArgs
              if a1.size >= 3 then result := some a1[1]!
          conj := cargs[1]!
        else
          if conj.getAppFn.isConstOf `Eq then
            let ha := conj.getAppArgs
            if ha.size == 3 && ha[1]! == xs[0]! then
              let rhs ← whnf ha[2]!
              let a1 := rhs.getAppArgs
              if a1.size >= 3 then result := some a1[1]!
          break
      return result
  catch _ => return none

/-- Whether `Spec.eval` / `Spec.call` may fire: the quotation
    slot `qv` (head of the pre stack) must be determined, else
    the `hlookup` subgoal's `assumption` first-matches a wrong
    hypothesis and poisons `?body`. -/
def FbmVerify.qvOk : TacticM Bool := do
  try
    let some qv ← FbmVerify.preHeadQv | return false
    let qvi ← instantiateMVars qv
    return !qvi.hasMVar
  catch _ => return false

/-- Whether `Spec.cond_nonzero` (`nonzero = true`) or
    `Spec.cond_zero` may fire on the current goal. Blocks when
    the goal is `Spec [Tok.cond]` with a flag that must take the
    other branch: a contrary hypothesis in context (`F = 0`
    blocks nonzero; `F ≠ 0` blocks zero, including negated
    forms from `split`), a computed (`if`) flag (which belongs
    to `split`), or a literal flag taking the other branch. A
    free flag variable with no deciding hypothesis defers to
    `splitCondFlag` (`by_cases`); anything else unrecognized
    allows the apply. -/
def FbmVerify.condOk (nonzero : Bool) : TacticM Bool := do
  try
    let some F ← FbmVerify.condGoalFlag
      | return false
    -- Ungrounded (metavariable-containing) flags must wait: firing
    -- `cond_nonzero`/`cond_zero` now would orphan `hf` as an
    -- unclosable term goal and `isDefEq` probes below could assign
    -- the shared `seq` midpoint metas as a side effect.
    if F.hasMVar then return false
    let Fr ← whnfR F
    if Fr.getAppFn.isConstOf `ite || Fr.getAppFn.isConstOf `dite then
      return false
    -- Literal flags decide directly: zero blocks nonzero and
    -- any nonzero literal blocks zero. Check both raw and
    -- unfolded forms: `whnfR` can reduce `OfNat.ofNat` to
    -- `Int.ofNat`, hiding the literal from `isZeroLit`.
    let isNz : Expr → Bool := fun e => match e with
      | .lit (.natVal n) => n != 0
      | _ => (e.getAppFn.isConstOf `OfNat.ofNat ||
          e.getAppFn.isConstOf `Int.ofNat) &&
        e.getAppArgs.any fun a => match a with
          | .lit (.natVal n) => n != 0
          | _ => false
    if FbmVerify.isZeroLit F || FbmVerify.isZeroLit Fr then
      -- Literal zero: decided; allow iff this is the zero lemma.
      return !nonzero
    if isNz F || isNz Fr then
      -- Literal nonzero: decided; allow iff this is the nonzero lemma.
      return nonzero
    -- A free flag variable with no decision in context must wait
    -- for `splitCondFlag` (`by_cases`): firing a `cond_*` lemma
    -- now would orphan an unprovable `hf` side goal. Track
    -- whether any hypothesis actually decides the flag.
    let mut decided := false
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let ht ← instantiateMVars (← inferType ldecl.toExpr)
      -- Full `whnf` (not `whnfR`): `Ne`/`Not` are not reducible,
      -- so `whnfR` leaves `¬(F = 0)` as a `Not`-app and the
      -- negated-form checks below never fire.
      let hr ← whnf ht
      -- Direct: `Eq F 0` blocks nonzero, decides zero.
      if hr.isAppOfArity `Eq 3 then
        let ha := hr.getAppArgs
        if (← isDefEq ha[1]! F) && FbmVerify.isZeroLit ha[2]! then
          if nonzero then return false
          else decided := true
      -- Direct: `Ne F 0` blocks zero (if `Ne` survived `whnfR`),
      -- decides nonzero.
      if hr.isAppOfArity `Ne 3 then
        let ha := hr.getAppArgs
        if (← isDefEq ha[0]! F) && FbmVerify.isZeroLit ha[1]! then
          if !nonzero then return false
          else decided := true
      -- Negated: `¬P` shape (`∀ _ : P, False`).
      if hr.isForall then
        let (xs, body) ← forallTelescope hr fun xs b => return (xs, b)
        if body.isConstOf `False && xs.size == 1 then
          let P ← whnf xs[0]!
          -- `¬(F = 0)` blocks zero, decides nonzero.
          if P.isAppOfArity `Eq 3 then
            let pa := P.getAppArgs
            if (← isDefEq pa[1]! F) && FbmVerify.isZeroLit pa[2]! then
              if !nonzero then return false
              else decided := true
          -- `¬(F ≠ 0)` blocks nonzero, decides zero.
          if P.isAppOfArity `Ne 3 then
            let pa := P.getAppArgs
            if (← isDefEq pa[0]! F) && FbmVerify.isZeroLit pa[1]! then
              if nonzero then return false
              else decided := true
          if P.isForall then
            let (ys, yb) ← forallTelescope P fun ys b => return (ys, b)
            if yb.isConstOf `False && ys.size == 1 then
              let Q ← whnf ys[0]!
              if Q.isAppOfArity `Eq 3 then
                let qa := Q.getAppArgs
                if (← isDefEq qa[1]! F) && FbmVerify.isZeroLit qa[2]! then
                  if nonzero then return false
                  else decided := true
    if F.isFVar && !decided then return false
    return true
  catch _ => return true

/-- If the main goal is `Spec [Tok.cond]` whose pinned stack has
    a free flag variable with no decision in context, case-split
    on it. Computed (`if`) flags go through `Spec.cond_if`
    instead; decided flags through `cond_nonzero`/`cond_zero`. -/
def FbmVerify.splitCondFlag : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(ty.getAppFn.isConstOf `Spec || ty.getAppFn.isConstOf `SpecExact) then return false
    let args := ty.getAppArgs
    if args.size != 3 then return false
    let progWhnf ← whnf args[0]!
    if !progWhnf.getAppFn.isConstOf `List.cons then return false
    let pargs := progWhnf.getAppArgs
    if pargs.size < 3 then return false
    if pargs[1]! != mkConst `Tok.cond then return false
    let pre := args[1]!
    let found ← forallTelescope (← inferType pre) fun xs _ => do
      if xs.size < 6 then return (none : Option Expr)
      let body ← whnf (mkAppN pre xs)
      let mut conj := body
      let mut result : Option Expr := none
      for _ in List.range 8 do
        if result.isSome then break
        if conj.getAppFn.isConstOf `And then
          let cargs := conj.getAppArgs
          if cargs.size != 2 then break
          if let some F ← FbmVerify.flagOfStackEq xs[0]! cargs[0]! then
            result := some F
          conj := cargs[1]!
        else
          if let some F ← FbmVerify.flagOfStackEq xs[0]! conj then
            result := some F
          break
      return result
    let some F := found | return false
    let .fvar fid := F | return false
    for ldecl in (← getLCtx) do
      let ht ← instantiateMVars (← inferType ldecl.toExpr)
      if (ht.find? (· == F)).isSome && (ht.find? FbmVerify.isZeroLit).isSome then
        return false
    let uname ← fid.getUserName
    let hname := mkIdent (← mkFreshUserName `hflag)
    return ← FbmVerify.atomic do
      evalTactic (← `(tactic| by_cases $hname:ident : $(mkIdent uname):ident = 0))
      return true
  catch _ => return false

def FbmVerify.splitConjHyp : TacticM Bool := do
  try
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let ty ← instantiateMVars (← inferType ldecl.toExpr)
      if (← whnfR ty).isAppOfArity `And 2 then
        return ← FbmVerify.atomic do
          evalTactic (← `(tactic| cases $(mkIdent ldecl.userName):ident))
          return true
    return false
  catch _ => return false

/-- Obtain an existential hypothesis (the output-code
    lookup/body contract a `+CONS` callee's ensures carries):
    `cases` it into witness plus facts for `assumption`. -/
def FbmVerify.obtainExistsHyp : TacticM Bool := do
  try
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let ty ← instantiateMVars (← inferType ldecl.toExpr)
      if (← whnfR ty).isAppOf `Exists then
        return ← FbmVerify.atomic do
          evalTactic (← `(tactic| cases $(mkIdent ldecl.userName):ident))
          return true
    return false
  catch _ => return false

/-- First `ite`/`dite` under the `Spec` pre/post lambdas, if
    any. Searched after `forallTelescope`, so conditions may
    mention the bound stack/queue/ghost variables as fvars. -/
def FbmVerify.findIte (p : Expr) : TacticM (Option Expr) := do
  try
    -- NOTE: `p` is a *lambda*, not a pi type: apply it to the
    -- telescoped binders and `whnf` (beta) to expose the body.
    -- `forallTelescope`'s own `body` would just be `Prop`.
    forallTelescope (← inferType p) fun xs _ => do
      let body ← whnf (mkAppN p xs)
      let bodyI ← instantiateMVars body
      return bodyI.find? fun e =>
        e.getAppFn.isConstOf `ite || e.getAppFn.isConstOf `dite
  catch _ => return none

/-- `split`, but only when the `Spec` goal contains exactly one
    `ite`/`dite` across pre and post. Unrestricted `split` on
    multi-`ite` goals branches exponentially (`2^n` goals) and
    burns the heartbeat budget in `whnf`. Multi-`ite` goals must
    first be decomposed by `seq` (or discharged per-branch after
    a single split higher up). -/
def FbmVerify.splitSingle : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(ty.getAppFn.isConstOf `Spec || ty.getAppFn.isConstOf `SpecExact) then return false
    -- No `hasMVar` gate: the flag itself was already checked
    -- concrete by the caller; pre/post midpoint metas are safely
    -- carried into both `split` branches and ground later.
    let args := ty.getAppArgs
    if args.size != 3 then return false
    let preIte ← FbmVerify.findIte args[1]!
    let postIte ← FbmVerify.findIte args[2]!
    match preIte, postIte with
    | none, none => return false
    | some _, some _ => return false
    | some ite, none =>
      -- No second `ite` anywhere else: neither in the other
      -- predicate nor nested inside this `ite`'s branches.
      let rest := ite.getAppArgs[3:].toArray        if rest.any (fun a => (a.find? fun e =>
          e.getAppFn.isConstOf `ite || e.getAppFn.isConstOf `dite).isSome) then
          return false
    | none, some ite =>
      let rest := ite.getAppArgs[3:].toArray        if rest.any (fun a => (a.find? fun e =>
          e.getAppFn.isConstOf `ite || e.getAppFn.isConstOf `dite).isSome) then
          return false
    return ← FbmVerify.atomic do
      evalTactic (← `(tactic| split))
      return true
  catch _ => return false

/-- First `ite`/`dite` condition with no metavariables and no nested
    `ite`/`dite` inside it, if any (preorder, so the outermost
    split candidate wins). Returns the condition, not the `ite`. -/
def FbmVerify.firstSplitCond (e : Expr) : Option Expr := do
  let s ← e.find? fun s =>
    if s.getAppFn.isConstOf `ite || s.getAppFn.isConstOf `dite then
      let a := s.getAppArgs
      if a.size < 2 then false
      else
        let c := a[1]!
        if c.hasMVar then false
        else !(((c.find? fun t =>
          t.getAppFn.isConstOf `ite || t.getAppFn.isConstOf `dite).isSome))
    else false
  let a := s.getAppArgs
  if a.size < 2 then none else some a[1]!

/-- Whether two expressions share a free variable. A hypothesis
    sharing no free variable with the goal cannot be an `if` the
    goal depends on. -/
def FbmVerify.sharesFVar (a b : Expr) : Bool :=
  ((a.find? fun e => match e with
    | .fvar _ => (b.find? fun x => x == e).isSome
    | _ => false).isSome)

/-- Dual comparisons of `c`: expressions `d` with `d ↔ ¬c` (empty
    unless `c` is a comparison). Needed because the round-robin
    `simp_all` rewrites split hypotheses via `not_lt`/`not_le`, so a
    negative branch `¬(X < 0)` appears in context as `0 ≤ X` — neither
    syntactically `¬c` nor defeq to `c`. Rebuilt with `mkAppM` so
    instance arguments are fresh unification variables. -/
def FbmVerify.dualConds (c : Expr) : TacticM (Array Expr) := do
  try
    let fn := c.getAppFn
    let args := c.getAppArgs
    if fn.isConstOf `LT.lt && args.size == 4 then
      return #[← mkAppM `LE.le #[args[3]!, args[2]!]]
    if fn.isConstOf `LE.le && args.size == 4 then
      return #[← mkAppM `LT.lt #[args[3]!, args[2]!]]
    if fn.isConstOf `GT.gt && args.size == 4 then
      return #[← mkAppM `GE.ge #[args[3]!, args[2]!]]
    if fn.isConstOf `GE.ge && args.size == 4 then
      return #[← mkAppM `GT.gt #[args[3]!, args[2]!]]
    if fn.isConstOf `Eq && args.size == 3 then
      return #[← mkAppM `Ne #[args[1]!, args[2]!]]
    if fn.isConstOf `Ne && args.size == 3 then
      return #[← mkAppM `Eq #[args[1]!, args[2]!]]
    return #[]
  catch _ => return #[]

/-- Whether `c` is already decided in context. Uses `isDefEq` (never
    syntactic `==`: elaborated hypothesis types can carry metadata or
    different-but-equal instances that `==` misses, which would loop
    the splitter on an already-decided condition). Each probe runs
    inside `atomic`, so a failed unification rolls back any partial
    midpoint assignments. Covers `c`, `¬c`, comparison duals (see
    `dualConds`), and `¬`-of-dual. -/
def FbmVerify.condDecided (c : Expr) : TacticM Bool := do
  try
    let notc := mkApp (mkConst `Not) c
    let mut duals : Array Expr := #[notc]
    for d in ← FbmVerify.dualConds c do
      duals := duals.push d
      duals := duals.push (mkApp (mkConst `Not) d)
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let hty ← instantiateMVars (← inferType ldecl.toExpr)
      if ← FbmVerify.atomic do pure (← isDefEq hty c) then return true
      for d in duals do
        if ← FbmVerify.atomic do pure (← isDefEq hty d) then return true
    return false
  catch _ => return false

/-- This branch's conditional-splitting depth: each split adds one
    `hsplit`-named hypothesis, so their count in context is the
    depth. Per-branch (contexts are branch-local), no threading. -/
def FbmVerify.splitDepth : TacticM Nat := do
  try
    let mut depth := 0
    for ldecl in (← getLCtx) do
      if ldecl.userName.toString.startsWith "hsplit" then depth := depth + 1
    return depth
  catch _ => return 0

/-- Split conditions worth a `by_cases`: the goal's first splittable
    `if` condition, then relevant hypotheses' (sharing a free
    variable with the goal), deduplicated, undecided ones only.
    Empty means no split applies (the caller reports stuck). -/
def FbmVerify.splitCandidates (ty : Expr) : TacticM (Array Expr) := do
  try
    let mut cands : Array Expr := #[]
    if let some c := FbmVerify.firstSplitCond ty then
      cands := cands.push c
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let hty ← instantiateMVars (← inferType ldecl.toExpr)
      if !FbmVerify.sharesFVar hty ty then continue
      if let some c := FbmVerify.firstSplitCond hty then
        if !cands.any (· == c) then cands := cands.push c
    let mut todo : Array Expr := #[]
    for c in cands do
      if !(← FbmVerify.condDecided c) then todo := todo.push c
    return todo
  catch _ => return #[]

/-- `by_cases` on one stuck-goal `if` condition, if any. Atomic
    rollback per split: a failing elaboration leaves no trace.
    Depth-capped (see `FbmVerify.splitDepth`): beyond the cap the
    goal genuinely needs human tactics, reported as a clean
    `needs @by-proof` problem rather than explored further. -/
def FbmVerify.splitOneStuck : TacticM Bool := do
  let mvar ← getMainGoal
  let ty ← FbmVerify.goalTy mvar
  if (← inferType ty) != mkSort Level.zero then return false
  let cands ← FbmVerify.splitCandidates ty
  if cands.isEmpty then return false
  let depth ← FbmVerify.splitDepth
  if depth >= 3 then
    throwError m!"fbm_verify: conditional splitting needs `@by-proof` (depth {depth} on {cands[0]!}); prove this goal by hand over the callee lemmas (see HELP.md)"
  for c in cands do
    let ok ← FbmVerify.atomic do
      try
        let hname := mkIdent (← mkFreshUserName `hsplit)
        let t ← Lean.PrettyPrinter.delab c
        evalTactic (← `(tactic| by_cases $hname:ident : $t:term))
        return true
      catch _ => return false
    if ok then return true
  return false

/-- Last-resort conditional splitting over the active goals: try
    `splitOneStuck` on each active `Prop` goal in order, keeping
    the first success. Runs only after a full round with zero
    progress (see `FbmVerify.run`), so proofs that close without
    it never observe it. Restores the goal list on failure. -/
def FbmVerify.lastResortSplit (active : Array MVarId) : TacticM Bool := do
  let saved ← getGoals
  for g in active do
    if ← g.isAssigned then continue
    let isP ← g.withContext do
      try
        let gty ← instantiateMVars (← g.getType)
        pure ((← inferType gty) == mkSort Level.zero)
      catch _ => pure false
    if !isP then continue
    setGoals (g :: (active.toList.filter (· != g)))
    let done ← g.withContext FbmVerify.splitOneStuck
    if done then
      let now ← getGoals
      -- Reassemble: the split branches first, then every other
      -- still-unassigned goal from before (the split goal `g` is
      -- assigned by `by_cases`).
      let mut others : List MVarId := []
      for h in saved do
        if h == g then continue
        if ← h.isAssigned then continue
        others := others ++ [h]
      setGoals (now ++ others)
      return true
    setGoals saved
  setGoals saved
  return false

/-- Third stack element (branch flag `F` in `QC :: QB :: F :: R`),
    if the goal has that shape. `condGoalFlag` extracts the second
    element (`F` in `qv :: F :: R` for `Tok.cond`); branch needs the
    third (the two quotations sit on top). -/
def FbmVerify.branchFlagOfStackEq (s : Expr) (h : Expr) : MetaM (Option Expr) := do
  if !h.getAppFn.isConstOf `Eq then return none
  let args := h.getAppArgs
  if args.size != 3 then return none
  if args[1]! != s then return none
  let rhsWhnf ← whnf args[2]!
  let a1 := rhsWhnf.getAppArgs
  if a1.size < 3 then return none
  let tail1Whnf ← whnf a1[2]!
  let a2 := tail1Whnf.getAppArgs
  if a2.size < 3 then return none
  let tail2Whnf ← whnf a2[2]!
  let a3 := tail2Whnf.getAppArgs
  if a3.size < 3 then return none
  return some a3[1]!

/-- Extract the branch flag `F` from a `Spec (branchProg ...)` goal
    (`s = QC :: QB :: F :: R` in the pre), if the goal has that shape. -/
def FbmVerify.branchGoalFlag : TacticM (Option Expr) := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(ty.getAppFn.isConstOf `Spec || ty.getAppFn.isConstOf `SpecExact) then return none
    let args := ty.getAppArgs
    if args.size != 3 then return none
    let pre := args[1]!
    forallTelescope (← inferType pre) fun xs _ => do
      if xs.size < 6 then return (none : Option Expr)
      let body ← whnf (mkAppN pre xs)
      let mut conj := body
      let mut found : Option Expr := none
      for _ in List.range 8 do
        if found.isSome then break
        if conj.getAppFn.isConstOf `And then
          let cargs := conj.getAppArgs
          if cargs.size != 2 then break
          if let some F ← FbmVerify.branchFlagOfStackEq xs[0]! cargs[0]! then
            found := some F
          conj := cargs[1]!
        else
          if let some F ← FbmVerify.branchFlagOfStackEq xs[0]! conj then
            found := some F
          break
      return found
  catch _ => return none

/-- Whether `branch_effect_1` (`nonzero = true`) / `branch_effect_2`
    may fire on the current goal. Mirrors `condOk`: blocks when the
    branch flag must take the other arm (contrary hyp in context,
    computed `if` flag, or literal flag taking the other branch). A free
    flag with no decision defers (returns false for both arms), so
    existing peeling (e.g. `or_else` with free `A`) is untouched. -/
def FbmVerify.branchOk (nonzero : Bool) : TacticM Bool := do
  try
    let some F ← FbmVerify.branchGoalFlag
      | return false
    if F.hasMVar then return false
    let Fr ← whnfR F
    let isNz : Expr → Bool := fun e => match e with
      | .lit (.natVal n) => n != 0
      | _ => (e.getAppFn.isConstOf `OfNat.ofNat ||
          e.getAppFn.isConstOf `Int.ofNat) &&
        e.getAppArgs.any fun a => match a with
          | .lit (.natVal n) => n != 0
          | _ => false
    if Fr.getAppFn.isConstOf `ite || Fr.getAppFn.isConstOf `dite then
      -- Computed flag (`if N > 1 then 1 else 0` in `__log2`):
      -- decided when the skeleton context decides the
      -- condition by arithmetic. Trial-prove the condition
      -- and its negation with `omega`, restoring state either
      -- way; undecided conditions keep deferring to peeling.
      let fargs := Fr.getAppArgs
      if fargs.size < 5 then return false
      let cond := fargs[1]!
      let thenV := fargs[fargs.size - 2]!
      let elseV := fargs[fargs.size - 1]!
      let thenNz := isNz thenV && FbmVerify.isZeroLit elseV
      let elseNz := FbmVerify.isZeroLit thenV && isNz elseV
      if !thenNz && !elseNz then return false
      let tryProve (p : Expr) : TacticM Bool := do
        let saved ← saveState
        let ok ← try
          let mvar ← mkFreshExprMVar p
          setGoals [mvar.mvarId!]
          evalTactic (← `(tactic| omega))
          mvar.mvarId!.isAssigned
        catch _ => pure false
        restoreState saved
        return ok
      if ← tryProve cond then return nonzero == thenNz
      if ← tryProve (mkApp (mkConst `Not) cond) then
        return nonzero == elseNz
      return false
    if FbmVerify.isZeroLit F || FbmVerify.isZeroLit Fr then
      return !nonzero
    if isNz F || isNz Fr then
      return nonzero
    let mut decided := false
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      let ht ← instantiateMVars (← inferType ldecl.toExpr)
      let hr ← whnf ht
      if hr.isAppOfArity `Eq 3 then
        let ha := hr.getAppArgs
        if (← isDefEq ha[1]! F) && FbmVerify.isZeroLit ha[2]! then
          if nonzero then return false
          else decided := true
      if hr.isAppOfArity `Ne 3 then
        let ha := hr.getAppArgs
        if (← isDefEq ha[0]! F) && FbmVerify.isZeroLit ha[1]! then
          if !nonzero then return false
          else decided := true
      if hr.isForall then
        let (xs, body) ← forallTelescope hr fun xs b => return (xs, b)
        if body.isConstOf `False && xs.size == 1 then
          let P ← whnf xs[0]!
          if P.isAppOfArity `Eq 3 then
            let pa := P.getAppArgs
            if (← isDefEq pa[1]! F) && FbmVerify.isZeroLit pa[2]! then
              if !nonzero then return false
              else decided := true
          if P.isAppOfArity `Ne 3 then
            let pa := P.getAppArgs
            if (← isDefEq pa[0]! F) && FbmVerify.isZeroLit pa[1]! then
              if nonzero then return false
              else decided := true
          if P.isForall then
            let (ys, yb) ← forallTelescope P fun ys b => return (ys, b)
            if yb.isConstOf `False && ys.size == 1 then
              let Q ← whnf ys[0]!
              if Q.isAppOfArity `Eq 3 then
                let qa := Q.getAppArgs
                if (← isDefEq qa[1]! F) && FbmVerify.isZeroLit qa[2]! then
                  if nonzero then return false
                  else decided := true
    if F.isFVar && !decided then return false
    return true
  catch _ => return true

/-- Unfold a `Spec` goal program to a token list (`Tok.*` exprs),
    via `whnf` (unfolds `Prog` defs and `++`). Returns `none` on
    fuel exhaustion, metas, or neutral tails (safe fallback: no split). -/
def FbmVerify.progTokList (prog : Expr) : MetaM (Option (List Expr)) := do
  try
    let mut toks : List Expr := []
    let mut cur := prog
    for _ in List.range 256 do
      let curI ← instantiateMVars cur
      if curI.hasMVar then return none
      let w ← whnf curI
      if w.getAppFn.isConstOf `List.nil then
        return some toks
      else if w.isAppOfArity `List.cons 3 then
        let args := w.getAppArgs
        let head := args[1]!
        let tail := args[2]!
        let headW ← whnf head
        if headW.hasMVar then return none
        toks := toks ++ [headW]
        cur := tail
      else
        return none
    return none
  catch _ => return none

/-- Whether the goal program's head token is `Tok.call 0` (system
    dispatch: code 0 is nop definitionally, never a defs lookup). -/
def FbmVerify.headCallCodeIsZero : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let args := ty.getAppArgs
    let prog ← instantiateMVars args[0]!
    let some toks ← FbmVerify.progTokList prog | return false
    match toks[0]? with
    | some t =>
      unless t.getAppFn.isConstOf `Tok.call do return false
      let targs := t.getAppArgs
      if targs.size < 1 then return false
      let code ← instantiateMVars targs[0]!
      return code.int? == some 0
    | _ => return false
  catch _ => return false

/-- Whether the goal program's head token is `Tok.eval` at quotation
    code 0 (system dispatch: code 0 is nop definitionally). -/
def FbmVerify.headEvalCodeIsZero : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let args := ty.getAppArgs
    let prog ← instantiateMVars args[0]!
    let some toks ← FbmVerify.progTokList prog | return false
    match toks[0]? with
    | some t =>
      unless t.getAppFn.isConstOf `Tok.eval do return false
      let some qv ← FbmVerify.preHeadQv | return false
      let qvi ← instantiateMVars qv
      return qvi.int? == some 0
    | _ => return false
  catch _ => return false

/-- First `Tok.call code` in the goal program (after unfolding),
    with its index and code, if any. -/
def FbmVerify.findCallToken : TacticM (Option (Nat × Expr)) := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    if !(fn.isConstOf `Spec || fn.isConstOf `SpecExact) then return none
    let args := ty.getAppArgs
    if args.size != 3 then return none
    let some toks ← FbmVerify.progTokList args[0]! | return none
    let mut idx := 0
    for t in toks do
      if t.getAppFn.isConstOf `Tok.call then
        let targs := t.getAppArgs
        if targs.size >= 1 then
          return some (idx, targs[0]!)
      idx := idx + 1
    return none
  catch _ => return none

/-- Whether an `ih` induction hypothesis is in context (the
    `@by-induction N - 1` skeleton names it `ih`). -/
def FbmVerify.hasIH : TacticM Bool := do
  try
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      if ldecl.userName == `ih then return true
    return false
  catch _ => return false

/-- Split `Spec prog` at the first `Tok.call` token: `prog = p1 ++ p2`
    with `p1 = prefix ++ [call]` (left, closed by `Spec.call ... ih`)
    and `p2 = suffix` (right, closed by the token-peeling loop). The
    split point is found by walking the unfolded program to the call
    token (generalizing the hand proof's fixed positions). Only fires
    when `ih` is present and both sides are non-empty (avoids trivial
    `[call] ++ []` splits); leaves both subgoals for the main loop. -/
def FbmVerify.tryCallSplit : TacticM Bool := do
  try
    if !(← FbmVerify.hasIH) then return false
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    if !(fn.isConstOf `Spec || fn.isConstOf `SpecExact) then return false
    let args := ty.getAppArgs
    if args.size != 3 then return false
    let some toks ← FbmVerify.progTokList args[0]! | return false
    let mut idx : Nat := 0
    let mut found : Option Nat := none
    for t in toks do
      if t.getAppFn.isConstOf `Tok.call then
        found := some idx
        break
      idx := idx + 1
    let some ci := found | return false
    if ci + 1 >= toks.length then return false
    if ci == 0 && toks.length == 1 then return false
    let preToks := toks.take (ci + 1)
    let postToks := toks.drop (ci + 1)
    if preToks.isEmpty || postToks.isEmpty then return false
    let mut preTerms : Array (TSyntax `term) := #[]
    for t in preToks do
      let td ← Lean.PrettyPrinter.delab t
      preTerms := preTerms.push td
    let mut postTerms : Array (TSyntax `term) := #[]
    for t in postToks do
      let td ← Lean.PrettyPrinter.delab t
      postTerms := postTerms.push td
    if ← FbmVerify.goalPostHasExt then
      if ← FbmVerify.tryApply (← `(tactic| refine Spec.seqExtEns (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
      if ← FbmVerify.tryApply (← `(tactic| refine SpecExact.seqExtEns (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
      if ← FbmVerify.tryApply (← `(tactic| refine Spec.seqExt (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
      if ← FbmVerify.tryApply (← `(tactic| refine SpecExact.seqExt (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
    if ← FbmVerify.tryApply (← `(tactic| refine Spec.seq (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
    if ← FbmVerify.tryApply (← `(tactic| refine SpecExact.seq (p1 := [$preTerms,*]) (p2 := [$postTerms,*]) ?_ ?_)) then return true
    return false
  catch _ => return false

/-- Constants from the current file plus imported `ff.lib.*` sidecar modules.
    Sidecar declarations behave like pasted `@lean` declarations for generic
    local-helper discovery. -/
def FbmVerify.localHelperConstants : MetaM (Array (Name × ConstantInfo)) := do
  let env ← getEnv
  let mut out : Array (Name × ConstantInfo) :=
    env.constants.foldStage2 (fun acc n ci => acc.push (n, ci)) #[]
  for idx in [0:env.header.moduleNames.size] do
    let mod := env.header.moduleNames[idx]!
    if (`ff.lib).isPrefixOf mod then
      if let some data := env.header.moduleData[idx]? then
        for ci in data.constants do
          out := out.push (ci.name, ci)
  return out

/-- Local (current-file or sidecar) equality theorems (the `@lean` helper
    equations like `fact_zero`/`factNat_succ`/`fact_step`): `Prog`
    defs and `Spec` theorems are excluded by the `Eq` check (their
    types are `List Tok` / `Spec`, not `Eq`). Used by `tryArithUnfold`
    to `rw` helper equations generically, so `omega` / `congr/omega`
    (tried in later loop iterations) close nil-close leaves. -/
def FbmVerify.localEqThms : MetaM (Array Name) := do
  try
    let mut out : Array Name := #[]
    let all ← FbmVerify.localHelperConstants
    for (n, ci) in all do
      let ty := ci.type
      let isEq ← forallTelescope ty fun _ body =>
        pure (body.getAppFn.isConstOf `Eq)
      if isEq then out := out.push n
    return out
  catch _ => return #[]

/-- Induction target `N` from `e : N.toNat = k + 1` (the `@by-induction
    N - 1` skeleton names its equation `e`), as a `Term` for explicit
    `rw [stepLemma N]` (which pins the correct `fact N` occurrence,
    avoiding the wrong `fact (N - 1)` that bare `rw [stepLemma]` picks). -/
def FbmVerify.inductionTargetTerm : TacticM (Option Term) := do
  try
    for ldecl in (← getLCtx) do
      if ldecl.isImplementationDetail then continue
      if ldecl.userName != `e then continue
      let ht ← instantiateMVars (← inferType ldecl.toExpr)
      if !ht.isAppOfArity `Eq 3 then continue
      let args := ht.getAppArgs
      let lhs := args[1]!
      let lhsW := lhs
      if !lhsW.getAppFn.isConstOf `Int.toNat then continue
      let largs := lhsW.getAppArgs
      if largs.size < 1 then continue
      let nExpr := largs[0]!
      if nExpr.hasMVar then continue
      let td ← Lean.PrettyPrinter.delab nExpr
      return some td
    return none
  catch _ => return none

/-- Sealed-mode simp set, set by `FbmVerify.runInner` for the
    duration of a sealed proof: the default ruleset plus the
    allowance's simp lemmas. `none` is ambient mode: unrestricted
    `simp_all`. Read by every sealed side-goal closer that would
    otherwise fall back to ambient simplification
    (`fbm_side_close`, `tryAutoCalleeConseq`, and the
    `tryArithUnfold`/`tryNeGuard` suffixes via `sealedSimpTac`),
    so no sealed proof closes a side goal through a global
    `@[simp]` lemma the allowance does not list. -/
initialize fbmSealedSimpRef : IO.Ref (Option (Array Name)) ←
  IO.mkRef none

/-- Last undischarged named RHS hypothesis (Option C1): a callee
    side goal tagged with an author hypothesis name (`hpos`,
    `hcontract`, ...) that discharge-from-context could not close.
    Recorded so the sealed/no-progress failure names the hypothesis
    instead of silently assuming it or reporting only the callee.
    Cleared at each `FbmVerify.run`. -/
initialize fbmUndischargedHypRef : IO.Ref (Option String) ←
  IO.mkRef none

/-- Marker for an author named RHS hypothesis (Option C1): the
    emitter binds `requires hname : p` as `(hname : FbmNamedHyp p)`.
    Reducible, so the hypothesis is usable as a proof of `p` in
    `@by-proof` bodies and discharge closers see through it; the
    head constant is how caller composition recognizes the
    obligation precisely (goal tags alone cannot: generated side
    goals share the `h*` shape). -/
abbrev FbmNamedHyp (p : Prop) : Prop := p

/-- The proposition inside a named-hypothesis goal type, if it is
    one. -/
def FbmVerify.namedHypProp? (ty : Expr) : Option Expr :=
  if ty.getAppFn.isConstOf `FbmNamedHyp then
    ty.getAppArgs[0]?
  else none

/-- The simp tactic for a side goal: `simp_all only` over the
    sealed simp set in sealed mode, ambient `simp_all`
    otherwise. -/
def FbmVerify.sealedSimpTac (extra : Array Name := #[]) :
    TacticM (TSyntax `Lean.Parser.Tactic.tacticSeq) := do
  let tac ← match ← fbmSealedSimpRef.get with
    | some simpNames => do
      let simpLemmas ← (simpNames ++ extra).mapM fun n =>
        `(Lean.Parser.Tactic.simpLemma| $(mkIdent n):ident)
      `(tactic| simp_all only [$[$simpLemmas],*])
    | none => do
      let simpLemmas ← extra.mapM fun n =>
        `(Lean.Parser.Tactic.simpLemma| $(mkIdent n):ident)
      if extra.isEmpty then `(tactic| simp_all)
      else `(tactic| simp_all [$[$simpLemmas],*])
  return ⟨tac.raw⟩

def FbmVerify.tryArithUnfold (allow : Option (Array Name) := none) :
    TacticM Bool := do
  try
    let thms ← FbmVerify.localEqThms
    let thms := match allow with
      | some names => thms.filter names.contains
      | none => thms
    let simpTac ← FbmVerify.sealedSimpTac
    for d in thms do
      let t : Term ← `(term| $(mkIdent d))
      let r : TSyntax `Lean.Parser.Tactic.rwRule ← `(Lean.Parser.Tactic.rwRule| $t:term)
      let ok ← FbmVerify.tryApply (← `(tactic| rw [$r] <;> (first | rfl | assumption | contradiction | omega | $simpTac | decide)))
      if ok then return true
    for d in thms do
      let some nTerm ← FbmVerify.inductionTargetTerm | continue
      let t : Term ← `(term| $(mkIdent d) $nTerm)
      let r : TSyntax `Lean.Parser.Tactic.rwRule ← `(Lean.Parser.Tactic.rwRule| $t:term)
      let ok ← FbmVerify.tryApply (← `(tactic| rw [$r] <;> (first | rfl | assumption | contradiction | omega | $simpTac | decide)))
      if ok then return true
    return false
  catch _ => return false

/-- Local (current-file or sidecar) `Ne` theorems (the `@lean` positivity
    facts, e.g. `fact_ne_zero`): `Eq`-shaped helper equations are
    picked up by `tryArithUnfold` via `rw`; guard goals (`/`, `%`
    divisor `e ≠ 0`) need `Ne`-shaped facts, which `omega` can never
    derive when they need induction. Collected the same way
    (current-file plus imported `ff.lib.*` sidecar constants, `Prog`
    defs and `Spec` theorems excluded by the `Ne` check). -/
def FbmVerify.localNeThms : MetaM (Array Name) := do
  try
    let mut out : Array Name := #[]
    let all ← FbmVerify.localHelperConstants
    for (n, ci) in all do
      let ty := ci.type
      let isNe ← forallTelescope ty fun _ body =>
        pure (body.getAppFn.isConstOf `Ne)
      if isNe then out := out.push n
    return out
  catch _ => return #[]

/-- Split a conjunction GOAL (`A ∧ B`, e.g. a multi-divisor guard
    `¬fact (N - K) = 0 ∧ ¬fact K = 0`): `splitConjHyp` only splits
    hypotheses. Atomic: fires only on `And` goals, leaving both
    conjuncts for later loop iterations. -/
def FbmVerify.trySplitConjGoal : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    if !(← whnfR ty).isAppOfArity `And 2 then return false
    return ← FbmVerify.atomic do
      evalTactic (← `(tactic| refine And.intro ?_ ?_))
      return true
  catch _ => return false

/-- Close `e ≠ 0` guard goals with caller-supplied local `Ne`
    lemmas (`@lean` positivity facts): `apply d` with the
    pure-closer suffix for side goals. Atomic per lemma (rollback
    on failure), so a wrong lemma never poisons the goal. Only
    fires on `Ne`/`Not` goals, after every generic closer failed. -/
def FbmVerify.tryNeGuard (allow : Option (Array Name) := none) :
    TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let w ← whnfR ty
    if !(w.getAppFn.isConstOf `Ne || w.getAppFn.isConstOf `Not) then return false
    let thms ← FbmVerify.localNeThms
    let thms := match allow with
      | some names => thms.filter names.contains
      | none => thms
    let simpTac ← FbmVerify.sealedSimpTac
    for d in thms do
      let t : Term ← `(term| $(mkIdent d))
      let ok ← FbmVerify.tryApply (← `(tactic| apply $t <;> (first | rfl | assumption | contradiction | omega | $simpTac | decide | ac_rfl)))
      if ok then return true
    return false
  catch _ => return false

/-- Local (current-file or sidecar) `Spec`-family theorems (callee
    `*_effect` lemmas). Collected like `localEqThms`/`localNeThms`
    (current-file plus imported `ff.lib.*` sidecar constants, `Prog`
    defs excluded by the `Spec`-family check). Used by `tryAutoCallee`
    to `apply` callee lemmas without a dep list (lean-effect-macro:
    `fbm_effect` takes no deps; the tactic resolves callees itself via
    `whnf` (Prog unfolding) + auto-`apply` (Spec lemmas). `branch_*`
    handled with `branchOk` guard by the caller. -/
def FbmVerify.localSpecThms : MetaM (Array Name) := do
  try
    let mut out : Array Name := #[]
    let all ← FbmVerify.localHelperConstants
    for (n, ci) in all do
      let ty := ci.type
      let isSpec ← forallTelescope ty fun _ body =>
        pure (body.getAppFn.isConstOf `Spec || body.getAppFn.isConstOf `SpecExact ||
          body.getAppFn.isConstOf `SpecIO || body.getAppFn.isConstOf `SpecExit ||
          body.getAppFn.isConstOf `SpecErr)
      if isSpec then out := out.push n
    return out
  catch _ => return #[]

/-- Program argument of a `Spec`-family lemma (first explicit arg of
    its conclusion), with binders replaced by fresh metavariables so
    the result can one-sided-match a goal program via `isDefEq`. -/
def FbmVerify.lemmaProg (n : Name) : MetaM (Option Expr) := do
  try
    let ci ← getConstInfo n
    let (_, _, body) ← forallMetaTelescope ci.type
    let args := body.getAppArgs
    if args.size == 0 then return none
    return some args[0]!
  catch _ => return none

/-- First two tokens of a program expression (after `whnf`), as
    `(head, second)`. `second` is `none` when the program has fewer
    than two tokens or the second token is a metavariable / not
    concrete. Returns `(none, none)` when even the head is not a
    concrete token. Used to index callee `Spec` lemmas by a
    two-token prefix, which is far more selective than the head
    alone (many lemmas share common heads like `Tok.dup`). -/
def FbmVerify.progFirstTwo (prog : Expr) : MetaM (Option Name × Option Name) := do
  try
    let pw ← whnf prog
    if pw.getAppFn.isConstOf `List.nil then return (some `nil, none)
    if !pw.isAppOfArity `List.cons 3 then return (none, none)
    let t1 ← whnf (pw.getAppArgs[1]!)
    if t1.hasMVar then return (none, none)
    let h1 ← match t1.getAppFn with
      | .const n _ => pure (some n)
      | _ => pure none
    let tail := pw.getAppArgs[2]!
    let tw ← whnf tail
    if tw.getAppFn.isConstOf `List.nil then return (h1, none)
    if !tw.isAppOfArity `List.cons 3 then return (h1, none)
    let t2 ← whnf (tw.getAppArgs[1]!)
    if t2.hasMVar then return (h1, none)
    let h2 ← match t2.getAppFn with
      | .const n _ => pure (some n)
      | _ => pure none
    return (h1, h2)
  catch _ => return (none, none)

/-- Index callee `Spec` lemmas by the first two tokens of their
    program, so `tryAutoCallee` only attempts candidates whose
    two-token prefix matches the goal's (a prefix mismatch cannot
    unify, so skipping them is sound). Returns `(index, unknown)`:
    `index` is an association list of `(head, second)` →
    candidate names; `unknown` is the candidates whose head is not
    a concrete token (always tried, conservatively). Candidates
    whose second token is unknown (`none`) are stored under their
    head with second `none` and are always included when the head
    matches (a one-token or unknown-second program can only match
    by `isDefEq`, which fails fast on length mismatch). Built once
    per proof by the caller. -/
/- Per-candidate two-token prefix cache, shared across proofs in
    one generated file: a candidate theorem's program prefix never
    changes once the theorem exists, but recomputing it
    (`lemmaProg` + `whnf` over append chains of `Prog` defs) for
    every candidate in every proof times out on exp-scale files
    (the `icosh` snapshot segments: even `[push 0, swap]` spent
    its whole heartbeat budget rebuilding the index). -/
initialize fbmProgIndexCache :
    IO.Ref (Lean.NameMap (Option Name × Option Name)) ←
  IO.mkRef {}

def FbmVerify.indexSpecThms (thms : Array Name) :
    MetaM (Array ((Option Name × Option Name) × Array Name) × Array Name) := do
  let mut index : Array ((Option Name × Option Name) × Array Name) := #[]
  let mut unknown : Array Name := #[]
  for d in thms do
    let (h1, h2) ← match (← fbmProgIndexCache.get).find? d with
      | some hit => pure hit
      | none => do
        let computed ← match ← FbmVerify.lemmaProg d with
          | none => pure ((none : Option Name), (none : Option Name))
          | some lp => FbmVerify.progFirstTwo lp
        fbmProgIndexCache.modify (·.insert d computed)
        pure computed
    match h1 with
    | none => unknown := unknown.push d
    | some _ =>
      let key := (h1, h2)
      let mut found := false
      for i in List.range index.size do
        if index[i]!.1 == key then
          index := index.set! i (key, index[i]!.2.push d)
          found := true
          break
      if !found then index := index.push (key, #[d])
  return (index, unknown)

/-- Default simplification ruleset for sealed proofs (design
    D4), sized from the audit's measured simp consumption
    (60 distinct lemmas after stage 1; this is the generic subset
    -- the rest are file-local/Arith lemmas that join via named
    rulesets, never ambiently). Every sealed proof gets this set;
    `@ruleset NAME` clauses add their lemmas through the
    allowance. -/
def FbmVerify.defaultRuleset : Array Name :=
  #[`eq_self, `and_self, `List.cons.injEq, `not_false_eq_true,
    `and_true, `true_and, `and_false, `false_or,
    `not_true_eq_false, `List.append_assoc, `List.append_nil,
    `List.nil_append, `mul_one, `one_mul, `mul_neg, `neg_mul,
    `pow_zero, `pow_one, `Nat.cast_zero, `Nat.cast_one,
    `Nat.cast_add, `Nat.cast_mul, `abs_nonneg, `ite_not,
    `mul_ite, `int_pow_two, `MulZeroClass.mul_zero, `Nat.zero_le,
    `Int.ofNat_toNat,
    -- Effect-language division: `/` is real division and truncation is
    -- `⌊·⌋₀`, so every sealed proof composing the primitive needs the
    -- truncating-integer bridge.
    `tdiv_real_floor,
    -- Stage 1 (if-then post reconciliation): sealed `hpost`
    -- goals reduce `if B = B then …` after `split` + hypothesis
    -- rewriting; without these the ruleset cannot finish.
    `ite_true, `ite_false,
    -- Stage 2 (emitter allowances): the remaining generic lemmas
    -- from the audit's measured consumption, resolvable in the
    -- generated-file context (`Fbm.Prover` + `Fbm.Arith` +
    -- `Fbm.EffectMacro`). `sup_of_le_left` is load-bearing
    -- sealed: range/count snapshot segment 1 closes ambiently
    -- through it (`max K' 0` under `0 ≤ K'`) and failed sealed
    -- without it. File-local/Arith lemmas the audit measured
    -- (`shr_toNat`, `floor_log2_step`, `SpecHist2_*`, ...) are
    -- deliberately not here: they join via named `fbm_ruleset`
    -- declarations beside their lemmas, so this set stays generic
    -- vocabulary rather than file-local interface.
    `sup_of_le_left, `pow_pos, `pow_ne_zero, `ne_eq,
    `OfNat.ofNat_ne_zero, `CharP.cast_eq_zero,
    `Nat.cast_pos', `Int.pred_toNat,
    -- Snapshot witness existentials (`∃ K', B - A = K' ∧ ...` in
    -- range/count segment 1) reconcile through these; ambient
    -- `simp_all` uses them as simp procs/lemmas the audit's lemma
    -- list does not name separately.
    `existsAndEq, `Int.sub_nonneg, `add_sub_cancel,
    -- The generic tail of the measured consumption (stage-2 audit
    -- re-run, 60 distinct): everything ambient `simp_all` used
    -- that is not file-local/Arith interface.
    `Option.some.injEq, `ite_self, `false_and, `or_self,
    `sub_self, `sub_zero, `zero_sub, `add_zero, `neg_neg,
    `abs_neg, `Int.cast_one, `Int.cast_neg, `Int.toNat_natCast,
    `ite_mul, `MulZeroClass.zero_mul, `implies_true,
    -- Verified rewrite equation lemmas (TS optimizer rules):
    -- algebraic identities for postcondition reconciliation.
    `lor_zero, `land_neg_one, `shl_zero, `shr_zero, `tdiv_one,
    `land_comm, `lor_comm,
    -- `1 ^` / `1 /` rewrite words (rewrites.ff) reconcile
    -- through these in sealed mode.
    `Int.toNat_one, `div_one, `Fbm.floor_intCast,
    `Nat.sub_eq_zero_of_le, `add_tsub_cancel_right]

/-- Named simplification rulesets (sealed-definitions design D4,
    stage 2): `fbm_ruleset NAME [lemma, ...]` declared beside the
    lemmas it contains, in the owning file's sidecar (or an `@lean`
    block). The emitter parses the same declaration text to expand
    `@ruleset NAME` clauses on `@effect`/`@snapshot` into the
    theorem's allowance, so contents are enumerable without running
    Lean; this command is the Lean-side authority that every listed
    name exists, is a theorem (a definition would partition as
    may-unfold in the allowance, not as a simp lemma -- list its
    helper/equation lemmas instead), and is not a `Spec`-family
    effect theorem (callee candidates come from the segment's
    direct calls, never from a ruleset). Names are fully qualified
    as written: the allowance's simp names resolve at the use site
    in the generated file. The registry makes a duplicate ruleset
    name -- same file or across imported sidecars -- an error at
    declaration; the emitter additionally enforces single owning
    file with file/line diagnostics. -/
initialize fbmRulesetExt :
    SimplePersistentEnvExtension (Name × Array Name)
      (Array (Name × Array Name)) ←
  registerSimplePersistentEnvExtension {
    addEntryFn := Array.push
    addImportedFn := Array.flatten }

syntax "fbm_ruleset" ident "[" ident,* "]" : command

elab_rules : command
  | `(command| fbm_ruleset $name:ident [$lemmas:ident,*]) => do
    let env ← getEnv
    let rsName := name.getId
    if env.find? rsName |>.isSome then
      throwError m!"fbm_ruleset {rsName}: name already denotes a \
        declaration; pick a ruleset name that is not a lemma name"
    if (fbmRulesetExt.getState env).any (·.1 == rsName) then
      throwError m!"fbm_ruleset {rsName}: ruleset already declared \
        (a ruleset name resolves in exactly one owning file)"
    let lemmaNames := lemmas.getElems.map (·.getId)
    if lemmaNames.isEmpty then
      throwError m!"fbm_ruleset {rsName}: ruleset has no lemmas"
    for n in lemmaNames do
      if (lemmaNames.filter (· == n)).size > 1 then
        throwError m!"fbm_ruleset {rsName}: duplicate lemma {n}"
      match env.find? n with
      | none =>
        throwError m!"fbm_ruleset {rsName}: unknown lemma {n} \
          (write the fully qualified name)"
      | some (.defnInfo _) =>
        throwError m!"fbm_ruleset {rsName}: {n} is a definition, \
          not a simplification lemma; list its helper or equation \
          lemmas instead"
      | some ci =>
        let mut ty := ci.type
        while ty.isForall do
          ty := ty.bindingBody!
        match ty.getAppFn with
        | .const head _ =>
          if head == `Spec || head == `SpecExact || head == `SpecIO ||
              head == `SpecExit || head == `SpecErr then
            throwError m!"fbm_ruleset {rsName}: {n} is a Spec-family \
              effect theorem; callee candidates come from the \
              segment's direct calls, not from a ruleset"
        | _ => pure ()
    modifyEnv fun env => fbmRulesetExt.addEntry env (rsName, lemmaNames)

/-- Side-goal closer for `tryAutoCallee` (snapshot pilots, design
    D7): the simple closers cannot discharge two callee side-goal
    shapes that snapshot segments routinely produce -- a pure
    post-reconciliation goal (e.g. `SpecHist2 .. = intRange ..`
    under snapshot facts, or `|Y - floor (10^0 * cosh X)| <= 1`
    against a `floor (cosh X)` post), which `simp_all` closes from
    the context, and a quotation-body hypothesis
    (`∀ X R qr, Spec body ..`, e.g. `seq`'s `[succ]` body), which
    a nested `fbm_verify` closes. Both are shape-guarded: an
    unguarded `simp_all` in the side-closer list times out
    `_loop`'s induction proof (it fires on lookup/program goals
    at every auto-callee attempt), so `simp_all` runs only on
    pure Eq/inequality goals mentioning no `lookup`, `Spec`,
    token, or `Prog` constant, and the nested verify only on
    `∀`-quantified `Spec` goals. Anything else fails, leaving
    the caller's atomic rollback to discard the callee attempt. -/
/- Close a defs-extension goal (`∃ extra, d = defs ++ extra`)
    from context equalities: the witness is `[]` when defs is
    unchanged, else the appended suffix the hypotheses name
    (composed through append associativity). Must-close only:
    `fbm_verify` tries it through `tryClose` rollback. -/
syntax "fbm_ext_close" : tactic

elab_rules : tactic
  | `(tactic| fbm_ext_close) => do
    let g ← getMainGoal
    let ty ← FbmVerify.goalTy g
    if !(ty.isAppOf `Exists &&
        (ty.getAppArgs[0]!).isConstOf `Defs) then
      throwError "fbm_ext_close: goal is not a defs-extension existential"
    let simpTac ← FbmVerify.sealedSimpTac #[`List.append_assoc]
    evalTactic (← `(tactic| first
      | solve | exact ⟨[], by $simpTac⟩
      | solve | exact ⟨_, by $simpTac⟩
      | solve | refine ⟨?_, by $simpTac⟩))

/-- Close a `lookup` equality goal across a defs extension:
    a freshly appended body at its allocated code
    (`lookup_append_length`), or an existing lookup transported
    over an append (`lookup_ext` + assumption). Gated to lookup
    goals: unguarded `apply lookup_ext` unification on arbitrary
    equality side goals is expensive enough to heartbeat-timeout
    unrelated induction proofs. -/
syntax "fbm_lookup_close" : tactic

elab_rules : tactic
  | `(tactic| fbm_lookup_close) => do
    let g ← getMainGoal
    let ty ← FbmVerify.goalTy g
    let isLookupEq := match ty.eq? with
      | some (_, lhs, _) => lhs.getAppFn.isConstOf `lookup
      | none => false
    let isDispatchEq := match ty.eq? with
      | some (_, lhs, _) => lhs.getAppFn.isConstOf `dispatchBody
      | none => false
    if isDispatchEq then
      evalTactic (← `(tactic| first
        | assumption
        | exact dispatchBody_of_lookup (by assumption)
        | exact dispatchBody_of_lookup (lookup_append_length _ _)
        | (apply dispatchBody_ext <;> first
            | assumption
            | exact dispatchBody_of_lookup (lookup_append_length _ _))))
      return
    if !isLookupEq then
      throwError "fbm_lookup_close: goal is not a lookup equality"
    evalTactic (← `(tactic| first
      | exact lookup_append_length _ _
      | (apply lookup_ext <;> assumption)))

syntax "fbm_side_close" : tactic

elab_rules : tactic
  | `(tactic| fbm_side_close) => do
    let g ← getMainGoal
    let ty ← FbmVerify.goalTy g
    let isForallSpec ← forallTelescope ty fun _ body =>
      pure (body.getAppFn.isConstOf `Spec ||
        body.getAppFn.isConstOf `SpecExact)
    if isForallSpec && ty.isForall then
      evalTactic (← `(tactic| intros; fbm_verify))
    else
      let fn := ty.getAppFn
      let pureHead := fn.isConstOf `Eq || fn.isConstOf `LE.le ||
        fn.isConstOf `LT.lt || fn.isConstOf `Ne ||
        fn.isConstOf `And || fn.isConstOf `Or ||
        fn.isConstOf `Not || fn.isConstOf `Iff
      let badConst := ty.find? fun e => match e with
        | .const n _ =>
          let s := n.toString
          s == "lookup" || s == "dispatchBody" || s == "Spec" || s == "SpecExact" ||
            s.startsWith "Tok." || s.endsWith "Prog"
        | _ => false
      if pureHead && badConst.isNone then
        match ← fbmSealedSimpRef.get with
        | some simpNames =>
          let simpLemmas ← simpNames.mapM fun n =>
            `(Lean.Parser.Tactic.simpLemma| $(mkIdent n):ident)
          evalTactic (← `(tactic| simp_all only [$[$simpLemmas],*]))
        | none =>
          evalTactic (← `(tactic| first | simpa | simp_all))
      else if ty.isForall then
        evalTactic (← `(tactic| intros; first | omega | fbm_verify))
      else
        throwError "fbm_side_close: goal shape not side-closeable"

/-- Conjuncts of an `And` chain (pre/post picture bodies). -/
partial def FbmVerify.conjuncts (e : Expr) : Array Expr :=
  let e := e.consumeMData
  if e.isAppOfArity `And 2 then
    FbmVerify.conjuncts e.getAppArgs[0]! ++
      FbmVerify.conjuncts e.getAppArgs[1]!
  else #[e]

/-- Picture equations of a `Spec` precondition lambda, as
    `(binder index, rhs)` pairs: `st = <picture>` is index 0,
    `qu = qq` index 1, `acts = []` index 4, `d = defs` index 5
    (the `Stack → Stack → In → Oracle → List IOAction → Defs →
    Prop` convention every generated pre follows). Equations
    whose rhs mentions a lambda binder are dropped (they cannot
    ground a callee binder); extra conjuncts (`requires` facts)
    are ignored here and discharged by the `hpre` implication
    in `tryAutoCalleeConseq`. -/
def FbmVerify.preEqRhs (pre : Expr) : MetaM (Array (Nat × Expr)) := do
  try
    lambdaTelescope pre fun fvars body => do
      let mut out : Array (Nat × Expr) := #[]
      for c in FbmVerify.conjuncts body do
        let c := c.consumeMData
        if c.isAppOfArity `Eq 3 then
          let lhs := c.getAppArgs[1]!
          let rhs := c.getAppArgs[2]!
          let mentionsBinder := (rhs.find? fun e =>
            match e with
            | .fvar id => fvars.any fun fv =>
              match fv with
              | .fvar fid => fid == id
              | _ => false
            | _ => false).isSome
          if mentionsBinder then continue
          match lhs with
          | .fvar lid =>
            for i in List.range fvars.size do
              match fvars[i]! with
              | .fvar fid => if lid == fid then out := out.push (i, rhs)
              | _ => pure ()
          | _ => pure ()
      return out
  catch _ => return #[]

/-- If-then post reconciliation (sealed-definitions stage 1,
    probe resisting class 1): a same-shape callee whose effect
    post is an `if`-then picture (`not`/`zero?`/`truthy?`
    tails: `!=`, `<=`, `>=`, `nand`, `nor`, `empty?`, `and`,
    `or`, `nz?`) does not `apply` directly, because the effect
    post (`if (if A = B then 1 else 0) = 0 …`, or a C-lifted
    `C0` post with `hC0` in context) does not unify with the
    goal post (`if A ≠ B …` / `C0`). Compose through
    `Spec.conseq` instead of peeling the callee: instantiate
    the effect binders from the goal pre picture equations
    (`defs`/`rest`/`qq` and the Int picture positions are
    exactly the standard pre conjuncts), then close the
    resulting concrete `hpre`/`hpost` pure implications
    (head-picture `refine`/`congr` + `split` + simp +
    `omega`; ruleset-only `simp_all only` in sealed mode).
    Guards keep it narrow and cheap: same-shape program
    (checked by the caller), `ite` in the effect post, no
    Prop binders (quotation-body callees keep the `okBody`
    path in `tryAutoCallee`), and every effect binder assigned
    from the pre picture (a binder only the post could ground
    would leave a synthetic-opaque meta `simp_all` cannot
    assign — the probe's recorded blocker). Atomic: any
    failure rolls back and peeling proceeds exactly as before,
    so verdicts are preserved wherever reconciliation does
    not apply. A `Spec` effect at a `SpecExact` goal (`zero?`
    under `empty?`) composes via `Spec.toExact`; a
    `SpecExact` effect never frames to a `Spec` goal. -/
def FbmVerify.tryAutoCalleeConseq (d : Name) : TacticM Bool := do
  FbmVerify.atomic do
    try
      let mvar ← getMainGoal
      let ty ← FbmVerify.goalTy mvar
      let fn := ty.getAppFn
      let isSpec := fn.isConstOf `Spec
      let isExact := fn.isConstOf `SpecExact
      if !(isSpec || isExact) then return false
      let args := ty.getAppArgs
      if args.size != 3 then return false
      let ci ← getConstInfo d
      let (mvars, _, body) ← forallMetaTelescope ci.type
      for mv in mvars do
        if ← isProp (← inferType mv) then return false
      let bfn := body.getAppFn
      let effSpec := bfn.isConstOf `Spec
      let effExact := bfn.isConstOf `SpecExact
      if !(effSpec || effExact) then return false
      if isSpec && !effSpec then return false
      let bargs := body.getAppArgs
      if bargs.size != 3 then return false
      let postHasIte := (bargs[2]!.find? fun e =>
        match e with
        | .const n _ => n == `ite
        | _ => false).isSome
      if !postHasIte then return false
      -- Instantiate effect binders from the goal pre picture.
      let effEqs ← FbmVerify.preEqRhs bargs[1]!
      let goalEqs ← FbmVerify.preEqRhs args[1]!
      if effEqs.isEmpty || goalEqs.isEmpty then return false
      for (i, erhs) in effEqs do
        match goalEqs.find? fun p => p.1 == i with
        | some (_, grhs) =>
          if !(← isDefEq erhs grhs) then return false
        | none => pure ()
      for mv in mvars do
        match mv with
        | .mvar id => if !(← id.isAssigned) then return false
        | _ => return false
      if !(← isDefEq bargs[0]! args[0]!) then return false
      let effApp ← instantiateMVars
        (mkAppN (← mkConstWithFreshMVarLevels d) mvars)
      -- Build the conseq application directly in Meta:
      -- `mkAppM`/`mkAppOptM` refuse results containing the
      -- `hpre`/`hpost` metavariables, `refine … ?_ ?_` leaks
      -- synthetic-opaque placeholders, and delaborating the
      -- pre/post lambdas can leave cast metavariables
      -- (`↑(List.length R)` under `empty?`). Instantiate the
      -- conseq theorem's binders explicitly instead: implicits
      -- from the goal/effect, `h` from the instantiated
      -- effect, and the remaining `hpre`/`hpost` mvars are
      -- the side goals.
      let mid ← instantiateMVars bargs[1]!
      let mid' ← instantiateMVars bargs[2]!
      let effApp ←
        if isExact && effSpec then do
          let tci ← getConstInfo `Spec.toExact
          let (tmvars, _, _) ← forallMetaTelescope tci.type
          if tmvars.size != 4 then return false
          tmvars[0]!.mvarId!.assign args[0]!
          tmvars[1]!.mvarId!.assign mid
          tmvars[2]!.mvarId!.assign mid'
          tmvars[3]!.mvarId!.assign effApp
          pure (mkAppN (← mkConstWithFreshMVarLevels `Spec.toExact)
            tmvars)
        else
          pure effApp
      let conseqName :=
        if isExact then `SpecExact.conseq else `Spec.conseq
      let cci ← getConstInfo conseqName
      let (cmvars, _, _) ← forallMetaTelescope cci.type
      if cmvars.size != 8 then return false
      cmvars[0]!.mvarId!.assign args[0]!
      cmvars[1]!.mvarId!.assign args[1]!
      cmvars[2]!.mvarId!.assign mid
      cmvars[3]!.mvarId!.assign args[2]!
      cmvars[4]!.mvarId!.assign mid'
      cmvars[5]!.mvarId!.assign effApp
      let sideGoals := #[cmvars[6]!.mvarId!, cmvars[7]!.mvarId!]
      let restGoals := (← getGoals).drop 1
      mvar.assign
        (mkAppN (← mkConstWithFreshMVarLevels conseqName) cmvars)
      let simpTac : TSyntax `tactic ←
        match ← fbmSealedSimpRef.get with
        | some simpNames => do
          let simpLemmas ← simpNames.mapM fun n =>
            `(Lean.Parser.Tactic.simpLemma| $(mkIdent n):ident)
          `(tactic| simp_all only [$[$simpLemmas],*])
        | none => `(tactic| simp_all)
      let closers : Array Syntax := #[
        (← `(tactic| intros _ _ _ _ _ _ h; exact h)).raw,
        (← `(tactic| intros _ _ _ _ h; exact h)).raw,
        -- Head-picture reconciliation first: `refine`/`congr`
        -- reduces the post conjunction to the head-value
        -- equation, which `split` + ruleset simp + `omega`
        -- closes with a kernel-clean proof term (a bare
        -- `simp_all` over the whole conjunction can leave
        -- metavariables in its proof term).
        (← `(tactic| intros _ _ _ _ h;
            obtain ⟨hs, hq, ha, hd⟩ := h;
            subst hs; subst hq; subst ha; subst hd;
            refine ⟨?_, rfl, rfl, rfl⟩; congr 1;
            split <;> split <;> $simpTac <;> omega)).raw,
        (← `(tactic| intros _ _ _ _ h;
            obtain ⟨hs, hq, ha, hd⟩ := h;
            subst hs; subst hq; subst ha; subst hd; $simpTac)).raw,
        (← `(tactic| intros; $simpTac)).raw,
        -- Sealed-mode `simp_all only` over the default ruleset
        -- cannot reconcile nested ifs by rewriting alone;
        -- `split` cases on the if conditions and `omega`
        -- discharges the contradictory literal cases
        -- (`1 = 0` under a `1 = 0` hypothesis) that rewriting
        -- leaves. Arithmetic closers are allowance-exempt
        -- (design D3), so this stays sealed-honest.
        (← `(tactic| intros _ _ _ _ h;
            obtain ⟨hs, hq, ha, hd⟩ := h;
            subst hs; subst hq; subst ha; subst hd;
            split <;> split <;> $simpTac <;> omega)).raw,
        (← `(tactic| intros;
            split <;> split <;> $simpTac <;> omega)).raw
      ]
      for g in sideGoals do
        setGoals [g]
        let mut closed := false
        for c in closers do
          let ok ← FbmVerify.atomic do
            try
              evalTactic c
              return ← g.isAssigned
            catch _ => return false
          if ok then closed := true; break
        if !closed then return false
      setGoals restGoals
      return true
    catch _ => return false

syntax "fbm_peel" : tactic

/-- Lightweight head-peeling tactic: normalizes `List.append_assoc` /
    `List.singleton_append` and repeatedly applies `Spec.<prim>_head`
    (plus `Spec.nil_close` at `[]`) without `tryAutoCallee`,
    `tryCallSplit`, or `simp_all`. Stops cleanly when the head is
    non-primitive (`cond`, `eval`, `call`) or `[]`. -/
def FbmPeel.run : TacticM Unit := do
  try
    evalTactic (← `(tactic| set_option linter.unusedSimpArgs false in
      simp only [List.append_assoc, List.singleton_append, List.nil_append, List.cons_append]))
  catch _ => pure ()
  let peelPrim (tac : TSyntax `tactic) : TacticM Bool :=
    FbmVerify.atomic do
      try
        evalTactic tac
        return true
      catch _ => return false
  let peelGuarded (tac : TSyntax `tactic) : TacticM Bool :=
    FbmVerify.atomic do
      try
        evalTactic tac
        let gs ← getGoals
        let mut remaining : List MVarId := []
        for g in gs do
          let ty ← FbmVerify.goalTy g
          let fn := ty.getAppFn
          if fn.isConstOf `Spec then
            remaining := remaining ++ [g]
          else
            setGoals [g]
            let closed ← g.withContext do
              try
                evalTactic (← `(tactic| first | assumption | omega))
                return (← g.isAssigned)
              catch _ => return false
            if !closed then return false
        setGoals remaining
        return true
      catch _ => return false
  for _ in List.range 512 do
    let gs ← getGoals
    let mut active : Array MVarId := #[]
    for g in gs do
      if !(← g.isAssigned) then active := active.push g
    if active.isEmpty then
      setGoals []
      return
    setGoals active.toList
    let some hd ← FbmVerify.headTok | return
    let progressed ← match hd with
      | `nil => do
          let ok ← peelPrim (← `(tactic| apply Spec.nil_close))
          if ok then
            let _ ← FbmVerify.atomic do
              try
                evalTactic (← `(tactic| (intro _ _ _ _ _ _ hpre; exact hpre)))
                return true
              catch _ => return false
          return
      | `Tok.push => peelPrim (← `(tactic| apply Spec.push_head))
      | `Tok.dup => peelPrim (← `(tactic| apply Spec.dup_head))
      | `Tok.swap => peelPrim (← `(tactic| apply Spec.swap_head))
      | `Tok.drop => peelPrim (← `(tactic| apply Spec.drop_head))
      | `Tok.qpush => peelPrim (← `(tactic| apply Spec.qpush_head))
      | `Tok.qpull => peelPrim (← `(tactic| apply Spec.qpull_head))
      | `Tok.gt => peelPrim (← `(tactic| apply Spec.gt_head))
      | `Tok.lt => peelPrim (← `(tactic| apply Spec.lt_head))
      | `Tok.eq => peelPrim (← `(tactic| apply Spec.eq_head))
      | `Tok.mul => peelPrim (← `(tactic| apply Spec.mul_head))
      | `Tok.nop => peelPrim (← `(tactic| apply Spec.nop_head))
      | `Tok.add => peelPrim (← `(tactic| apply Spec.add_head))
      | `Tok.sub => peelPrim (← `(tactic| first | apply Spec.sub_head | apply SpecExact.sub_head))
      | `Tok.land => peelPrim (← `(tactic| apply Spec.land_head))
      | `Tok.lor => peelPrim (← `(tactic| apply Spec.lor_head))
      | `Tok.lnot => peelPrim (← `(tactic| apply Spec.lnot_head))
      | `Tok.shl => peelPrim (← `(tactic| apply Spec.shl_head))
      | `Tok.shr => peelPrim (← `(tactic| apply Spec.shr_head))
      | `Tok.putc => peelPrim (← `(tactic| apply Spec.putc_head))
      | `Tok.putn => peelPrim (← `(tactic| apply Spec.putn_head))
      | `Tok.cons => peelPrim (← `(tactic| apply Spec.cons_head))
      | `Tok.div => peelGuarded (← `(tactic| apply Spec.div_head))
      | `Tok.mod => peelGuarded (← `(tactic| apply Spec.mod_head))
      | `Tok.pow => peelGuarded (← `(tactic| apply Spec.pow_head))
      | _ => pure false
    if !progressed then return


/-- Pure token-list program (cons/nil/append of `Tok.*`
    literals, no `Prog` constant): an own-body fragment or a
    quotation literal body, whose tokens peel directly. -/
partial def FbmVerify.isTokListProg (prog : Expr) : Bool :=
  let prog := prog.consumeMData
  let fn := prog.getAppFn
  let args := prog.getAppArgs
  if fn.isConstOf `List.nil then true
  else if fn.isConstOf `List.cons && args.size == 3 then
    (match args[1]!.getAppFn with
     | .const tn _ => tn.toString.startsWith "Tok."
     | _ => false) &&
    FbmVerify.isTokListProg args[2]!
  else if (fn.isConstOf `HAppend.hAppend ||
      fn.isConstOf `List.append) && args.size >= 2 then
    FbmVerify.isTokListProg args[args.size - 2]! &&
    FbmVerify.isTokListProg args[args.size - 1]!
  else false

/-- Discharge one determined pure side goal (`requires` fact or
    `lookup` hypothesis left by applying a sibling-arm callee)
    from the local context, closing it. Cheap closers first;
    `fbm_side_close` (shape-guarded `simp_all`, sealed-ruleset
    aware) last, and it refuses `lookup`/`Spec`/`Prog` goals, so
    a wrong arm's contradictory `lookup` goal is never
    simp-hunted. Atomic per closer: failure leaves the goal
    untouched for the caller's rollback. -/
def FbmVerify.dischargePureGoal (g : MVarId) : TacticM Bool := do
  g.withContext do
    setGoals [g]
    if ← FbmVerify.atomicAssumption then return true
    let closers : Array (TSyntax `tactic) := #[
      ← `(tactic| rfl),
      ← `(tactic| omega),
      ← `(tactic| decide),
      ← `(tactic| contradiction),
      ← `(tactic| ac_rfl),
      ← `(tactic| fbm_side_close)]
    for c in closers do
      -- Not `tryClose`: a closer that transforms the goal
      -- without closing it (`simp_all` simplifying a wrong
      -- arm's `B = 0` against `hw : B ≠ 0` to a stranded
      -- `False` subgoal) assigns the original metavariable,
      -- so assigned-ness alone would report a discharge that
      -- never happened and the `False` goal would be dropped
      -- by the caller's goal restoration. Discharge means no
      -- subgoal remains.
      let closed ← FbmVerify.atomic do
        try
          setGoals [g]
          evalTactic c
          let gs ← getGoals
          for g' in gs do
            if !(← g'.isAssigned) then return false
          return true
        catch _ => return false
      if closed then return true
    return false

/-- Ground one body side goal by assumption against the
    context contract of the same name. Name guidance matters:
    an undecided arm's two body goals (`hbodyB`, `hbodyC`)
    have the same picture shape differing only in the output
    value, so an unguided `assumption` matches the first
    contract it tries and grounds the flag binder to the
    wrong output (`B := C`), stranding the arm's `requires`.
    The apply goal's tag is the candidate binder name, and
    the caller's contract for that quotation carries the same
    name by emitter convention. With no same-named contract
    (a concrete quotation body, or a differently named
    hypothesis) fall back to unguided assumption. -/
def FbmVerify.groundBodyGoal (g : MVarId) : TacticM Bool := do
  g.withContext do
    setGoals [g]
    let tag ← g.getTag
    let mut named : Option LocalDecl := none
    for ldecl in (← getLCtx) do
      if !ldecl.isImplementationDetail &&
          ldecl.userName == tag then
        named := some ldecl
    match named with
    | some ldecl =>
      FbmVerify.atomic do
        try
          let hty ← instantiateMVars (← inferType ldecl.toExpr)
          let gty ← instantiateMVars (← g.getType)
          if ← isDefEq hty gty then
            g.assign ldecl.toExpr
            return true
          else return false
        catch _ => return false
    | none => FbmVerify.atomicAssumption

/-- Sibling-arm selection check over the side goals an apply
    left: every `False` goal (a closer simplifying a wrong
    arm's contradictory `requires` to `False` succeeds as a
    tactic, so the strict attempt would otherwise commit it)
    and, when `needsDischarge`, every determined pure goal
    (the arm's `requires`, its `lookup` hypotheses) must
    discharge from context. Goals still containing
    metavariables are deferred -- a later body goal may assign
    them, and the main loop closes them then. Restores the
    surviving goals in apply order; the caller rolls back on
    `false`. -/
def FbmVerify.dischargeSideGoals (gs : List MVarId)
    (needsDischarge : Bool) : TacticM Bool := do
  -- Per-attempt lifecycle: an undischarged-hypothesis diagnostic
  -- belongs to this candidate attempt only. Reset here (and at
  -- each candidate in `tryAutoCallee`, cleared on commit and in
  -- `FbmVerify.run`'s finally) so a stale name from an earlier
  -- candidate/goal never leaks into a later failure message.
  -- A failed attempt's diagnostic survives its rollback until
  -- the next attempt resets it, which is what the sealed-head
  -- error reads.
  fbmUndischargedHypRef.set none
  -- Ground the arm's binders first: a decided arm's flag
  -- binder (`B` in `or_else: A [A -- B] Q == 1 requires
  -- B != 0`) is determined neither by the goal pre nor post,
  -- only by the first quotation's body contract, so the
  -- `requires` goal still contains a metavariable at apply
  -- time and would be deferred below -- committing whichever
  -- arm is tried first. Grounding closes the body goals
  -- against the context contracts (generic caller) or, after
  -- the `lookup` goals assign the concrete body, by nested
  -- verify (concrete caller), making `requires` determined
  -- and dischargeable or refutable. A body goal that grounds
  -- neither way (a recursive literal body under `ih`, where
  -- nested verify has no `ih` dep) stays for the main loop;
  -- `branchOk` has already selected that arm by its flag.
  let isBodyGoal (ty : Expr) : TacticM Bool := do
    let isForallSpec ← forallTelescope ty fun _ body =>
      pure (body.getAppFn.isConstOf `Spec ||
        body.getAppFn.isConstOf `SpecExact)
    return (isForallSpec && ty.isForall) ||
      ty.getAppFn.isConstOf `Spec ||
      ty.getAppFn.isConstOf `SpecExact
  -- Every determined pure goal (and every `False` goal) must
  -- discharge; metavariable goals are deferred to a later
  -- phase or the main loop.
  let dischargePure : TacticM Bool := do
    for g in gs do
      if ← g.isAssigned then continue
      let ty ← FbmVerify.goalTy g
      if ty.isConstOf `False then
        if !(← FbmVerify.dischargePureGoal g) then
          return false
      else if needsDischarge && !ty.hasMVar && !ty.isForall then
        let fn := ty.getAppFn
        let pureHead := fn.isConstOf `Eq ||
          fn.isConstOf `LE.le || fn.isConstOf `LT.lt ||
          fn.isConstOf `Ne || fn.isConstOf `And ||
          fn.isConstOf `Or || fn.isConstOf `Not ||
          fn.isConstOf `Iff
        if pureHead && !(← FbmVerify.dischargePureGoal g) then
          return false
    return true
  let mut allOk := true
  -- Named RHS hypotheses (C1) must discharge from context or the
  -- candidate rolls back: never a silent assumption. A determined
  -- named-hypothesis goal no closer discharges is recorded so
  -- the failure names it; a metavariable goal defers to the
  -- grounding phases / main loop like other side goals.
  for g in gs do
    if ← g.isAssigned then continue
    let ty ← FbmVerify.goalTy g
    if let some prop := FbmVerify.namedHypProp? ty then
      if !ty.hasMVar then
        if !(← FbmVerify.dischargePureGoal g) then
          if !(← g.isAssigned) then
            fbmUndischargedHypRef.set
              (some s!"{← g.getTag} : {← ppExpr prop}")
            allOk := false
  if needsDischarge then
    -- Phase 1: ground body goals by assumption against the
    -- context contracts.
    for g in gs do
      if ← g.isAssigned then continue
      if ← isBodyGoal (← FbmVerify.goalTy g) then
        let _ ← FbmVerify.groundBodyGoal g
    -- Phase 2: discharge determined pure goals; the `lookup`
    -- goals assign concrete bodies by assumption unification.
    allOk := allOk && (← dischargePure)
    -- Phase 3: ground remaining body goals by nested verify
    -- (concrete quotation bodies), except under an induction
    -- hypothesis, where the nested verify has no `ih` dep
    -- and strands the recursive arm body.
    if allOk && !(← FbmVerify.hasIH) then
      for g in gs do
        if ← g.isAssigned then continue
        let ty ← FbmVerify.goalTy g
        if ← isBodyGoal ty then
          let _ ← FbmVerify.atomic do
            try
              g.withContext do
                setGoals [g]
                evalTactic (← `(tactic| fbm_side_close))
                let gs' ← getGoals
                for g' in gs' do
                  if !(← g'.isAssigned) then return false
                return true
            catch _ => return false
      -- Phase 4: pure goals the grounding determined (the
      -- arm's `requires` above all) must discharge now.
      allOk := allOk && (← dischargePure)
  else
    allOk := allOk && (← dischargePure)
  -- Final named-hypothesis retry after every grounding phase:
  -- a hypothesis still undischarged here rolls the candidate
  -- back and is recorded by name (try-or-rollback, C1), rather
  -- than stranding in the main loop or being silently assumed.
  for g in gs do
    if ← g.isAssigned then continue
    let ty ← FbmVerify.goalTy g
    if let some prop := FbmVerify.namedHypProp? ty then
      if ← isBodyGoal prop then
        let _ ← FbmVerify.groundBodyGoal g
      if !(← g.isAssigned) then
        let _ ← FbmVerify.dischargePureGoal g
      if !(← g.isAssigned) then
        let ty' ← FbmVerify.goalTy g
        let prop' := (FbmVerify.namedHypProp? ty').getD ty'
        fbmUndischargedHypRef.set
          (some s!"{← g.getTag} : {← ppExpr prop'}")
        allOk := false
  let mut remaining : List MVarId := []
  for g in gs do
    if !(← g.isAssigned) then
      remaining := remaining ++ [g]
  setGoals remaining
  return allOk

/-- Auto-apply a callee `Spec` lemma (no-dep compositional).
    The candidate list is computed once per proof (caller passes the
    cached `localSpecThms`) since a full-environment fold per step is
    prohibitive. Three guards keep this sound and cheap: (1)
    metavariable programs (`Spec ?body` from `eval`/`call` heads)
    are skipped (closed by `assumption` against the explicit body
    hypothesis; auto-applying a random lemma here grounds the body
    wrongly); (2) only same-shape programs are tried (a sibling
    case shares one `Prog`; unrelated words fail fast on head
    mismatch instead of attempting full unification); (3) strict
    backtracking as in `tryIHDep` (a sibling-case lemma unifies the
    program but strands contradictory side goals, so only a
    fully-closing instantiation commits). `branch_effect_1`/
    `branch_effect_2` respect `branchOk` (only the decided arm
    applies). Sibling-arm selection (short-circuit contracts):
    both commit paths below (strict and quotation-body
    `okBody`) can commit an arm without closing every side
    goal -- the strict closers can even simplify a wrong arm's
    contradictory `requires` to a stranded `False` goal and
    still succeed as tactics -- so for a candidate with a
    sibling arm (another candidate for the same `Prog`: the
    two `branch`/`or_else`/`and_also`
    arms) or a same-shape candidate for a different word
    (`or_else`'s arms matching `and_also`'s program shape,
    differing only in literal bodies), every determined pure
    side goal the apply leaves -- the arm's `requires`, its
    `lookup` hypotheses -- must discharge from context before
    the commit. A wrong arm strands a contradictory `requires`
    (`B ≠ 0` against `hw : B = 0`) or `lookup` goal and rolls
    back, so the matching arm (or peeling, ambiently) gets its
    turn; an undecided flag discharges neither arm and does
    not compose, exactly as the split contract states. Single-
    arm direct callees keep the unguarded commit: their side
    goals are the main loop's to close, as before. -/
def FbmVerify.tryAutoCallee (auto : Array Name)
    (index : Array ((Option Name × Option Name) × Array Name))
    (unknown : Array Name) : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    if !(fn.isConstOf `Spec || fn.isConstOf `SpecExact ||
         fn.isConstOf `SpecIO || fn.isConstOf `SpecExit ||
         fn.isConstOf `SpecErr) then return false
    let args := ty.getAppArgs
    if args.size == 0 then return false
    let prog := args[0]!
    if prog.hasMVar then return false
    -- Two-token pre-filter (task 5): only try candidates whose
    -- first two program tokens match the goal's. A prefix mismatch
    -- cannot unify, so skipping them is sound and avoids the
    -- per-candidate `lemmaProg` + `isDefEq` cost. Candidates with
    -- unknown second token (`none`) are always included when the
    -- head matches. If the goal head is unknown, fall back to all.
    let (gh1, gh2) ← FbmVerify.progFirstTwo prog
    let cands : Array Name ← match gh1 with
      | none => pure auto
      | some _ =>
        let mut out := unknown
        for ((h1, h2), ds) in index do
          if h1 == gh1 && (h2 == gh2 || h2.isNone) then out := out ++ ds
        pure out
    -- Candidate preference (sealed-definitions stage 1):
    -- alias `Prog` definitions (`notProg := zero_x3fProg`,
    -- `truthy_x3fProg := nz_x3fProg`) make several effects
    -- same-shape by definitional equality, and committing the
    -- first closing alias composes through a non-direct
    -- callee (`nand`'s `zero?` tail closing via `not_effect`)
    -- where the direct callee's effect also closes. Prefer an
    -- exact goal-`Prog` constant match, then a non-alias
    -- `Prog`, then alias/unknown programs; order within each
    -- class is unchanged.
    let goalProgName : Option Name :=
      match prog.consumeMData.getAppFn with
      | .const n _ => some n
      | _ => none
    let mut scored : Array (Nat × Name × Option Name) := #[]
    for d in cands do
      let (score, candProgName) ← try
        match ← FbmVerify.lemmaProg d with
        | none => pure (2, none)
        | some lp =>
          match lp.consumeMData.getAppFn with
          | .const n _ =>
            if some n == goalProgName then pure (0, some n)
            else
              match (← getEnv).find? n with
              | some (.defnInfo di) =>
                match di.value.consumeMData.getAppFn with
                | .const m _ =>
                  pure ((if m.toString.endsWith "Prog" then 2 else 1),
                    some n)
                | _ => pure (1, some n)
              | _ => pure (1, some n)
          | _ => pure (1, none)
      catch _ => pure (2, none)
      scored := scored.push (score, d, candProgName)
    let cands :=
      (scored.filter (·.1 == 0)).map (fun x => (x.2.1, x.2.2)) ++
      (scored.filter (·.1 == 1)).map (fun x => (x.2.1, x.2.2)) ++
      (scored.filter (·.1 == 2)).map (fun x => (x.2.1, x.2.2))
    -- Induction guard (quotation-body-contracts): bound-rest
    -- `branch_effect_1/2` are genuinely applyable for the first
    -- time (their old stack-form `hbody` was unsatisfiable, so
    -- they could never close). The strict attempt inside an
    -- induction skeleton strands the recursive literal body and
    -- times out `!`/`__horner`/`__square_loop2`: its
    -- `fbm_side_close` nested verify has no `ih` dep. Branch
    -- candidates under an induction hypothesis therefore skip
    -- the strict/conseq attempts and commit only through the
    -- okBody path below, leaving the arm goals to the main
    -- loop, which closes them with the skeleton's `ih` dep
    -- (sealed-migration exp/core; `__horner`/`__square_loop2`/
    -- `__log2` now compose `branch` instead of peeling it).
    let mut hasIH := false
    for ldecl in (← getLCtx) do
      if ldecl.userName == `ih || ldecl.userName == `ih_call then
        hasIH := true
    for (d, candProgName) in cands do
      -- Sibling-arm / cross-word same-shape candidate: both
      -- commit paths must discharge determined pure side
      -- goals first (see the doc comment above).
      let hasSibling := candProgName.isSome &&
        cands.any fun (d2, p2) => d2 != d && p2 == candProgName
      let crossWord := match candProgName, goalProgName with
        | some a, some b => a != b
        | _, _ => false
      let needsDischarge := hasSibling || crossWord
      let s := d.toString
      let mut branchUnderIH := false
      if s.endsWith "branch_effect_1" then
        if !(← FbmVerify.branchOk true) then continue
        branchUnderIH := hasIH
      else if s.endsWith "branch_effect_2" then
        if !(← FbmVerify.branchOk false) then continue
        branchUnderIH := hasIH
      -- Same-shape only. Fresh lemma metas make this a one-sided
      -- match; the goal program has no metavariables, and failed
      -- matches assign only fresh unreachable metas, so no
      -- rollback is needed.
      let same ← try
        match ← FbmVerify.lemmaProg d with
        | none => pure false
        | some lp =>
          -- A pure token-list goal (own fragment / quotation
          -- literal body) that merely happens to equal some
          -- uncalled word's body is not a call to that word:
          -- composing through its effect is non-direct
          -- leakage (`_loop`'s `[dup slip]` quotation closing
          -- via `run_effect`). Peel the tokens instead.
          match lp.consumeMData.getAppFn with
          | .const lpn _ =>
            if FbmVerify.isTokListProg prog &&
                !prog.getUsedConstants.contains lpn then
              pure false
            else isDefEq lp prog
          | _ => isDefEq lp prog
      catch _ => pure false
      if !same then continue
      fbmUndischargedHypRef.set none
      let t : Term ← `(term| $(mkIdent d))
      -- Under an induction hypothesis a branch candidate skips
      -- the strict attempt: its `fbm_side_close` nested verify
      -- has no `ih` dep and strands the recursive arm body
      -- (the timeout the guard above recorded). The okBody
      -- commit below leaves the arm goals to the main loop,
      -- which closes them with the skeleton's `ih` dep.
      if !branchUnderIH then
        let ok ← FbmVerify.atomic do
          try
            evalTactic (← `(tactic| apply $t <;> (first | rfl | assumption | contradiction | omega | fbm_side_close | decide | fbm_lookup_close | fbm_ext_close)))
            -- The closers can succeed as tactics while leaving
            -- a wrong arm's contradictory `requires` simplified
            -- to `False`, or a determined pure side goal no
            -- closer discharged: that is not a closing
            -- instantiation, so roll back and let the matching
            -- arm (or peeling) get its turn.
            FbmVerify.dischargeSideGoals (← getGoals)
              needsDischarge
          catch _ => return false
        if ok then
          fbmUndischargedHypRef.set none
          return true
      -- If-then post reconciliation (sealed-definitions stage
      -- 1): direct `apply` fails when the callee effect post is
      -- an `if`-then picture that does not unify with the goal
      -- post (`not`/`zero?`/`truthy?` tails). Compose through
      -- `Spec.conseq` with binders instantiated from the goal
      -- pre picture instead of peeling the callee; atomic
      -- rollback to the paths below on any failure.
      if !branchUnderIH then
        if ← FbmVerify.tryAutoCalleeConseq d then
          fbmUndischargedHypRef.set none
          return true
      -- Quotation-body callees (`seq`, `times`, `loop`, ...): the
      -- strict attempt cannot close the `∀ X R qr, Spec body ..`
      -- hypothesis plus the post-reconciliation goal in one
      -- combinator pass, yet the main loop closes both (intro +
      -- body callee, `simp_all` on the pure goal) -- exactly how
      -- an explicit dep (`fbm_verify [seq_effect, succ_effect]`,
      -- the old `range`/`count` macros) already commits. Mirror
      -- that commit for auto-callees, guarded to attempts whose
      -- side goals are all main-loop shapes and at least one is
      -- a quotation-body hypothesis, so sibling-case attempts
      -- without a body hypothesis keep strict backtracking.
      -- `+CONS` callee: no okBody commit. Its ensures/body
      -- side goals can be genuinely unprovable at the call
      -- site (compose's depth-body contract in `length` is a
      -- framed `Spec` a `clr` body cannot satisfy), and
      -- committing strands them; the strict attempt above
      -- (with extension closers) is the only commit path, so
      -- a failing composition rolls back to peeling.
      let candExt ← match (← getEnv).find? d with
        | some ci => pure (FbmVerify.postHasExt ci.type)
        | none => pure false
      if candExt then continue
      let okBody ← FbmVerify.atomic do
        try
          evalTactic (← `(tactic| apply $t))
          let gs ← getGoals
          let mut hasBody := false
          let mut allOk := true
          for g in gs do
            if ← g.isAssigned then continue
            -- A named RHS hypothesis (C1) commits like a body
            -- hypothesis: dischargeSideGoals must discharge it
            -- from context or roll the candidate back naming it,
            -- never leave it for a silent assumption.
            let ty ← FbmVerify.goalTy g
            if (FbmVerify.namedHypProp? ty).isSome then
              hasBody := true
            let isForallSpec ← forallTelescope ty fun _ body =>
              pure (body.getAppFn.isConstOf `Spec ||
                body.getAppFn.isConstOf `SpecExact)
            if isForallSpec && ty.isForall then
              hasBody := true
            else
              let fn := ty.getAppFn
              -- Deferred type-valued goals (`⊢ Stack`,
              -- `⊢ List Tok` for unassigned rest/body metas)
              -- are main-loop shapes too: the loop skips them
              -- until side goals assign them. Without this a
              -- `branch` commit under `ih` always rolled back
              -- on its two quotation-body metas.
              let okShape := ty.isSort || ty.isForall ||
                (FbmVerify.namedHypProp? ty).isSome ||
                (← inferType ty).isSort ||
                fn.isConstOf `Spec || fn.isConstOf `SpecExact ||
                fn.isConstOf `Eq || fn.isConstOf `LE.le ||
                fn.isConstOf `LT.lt || fn.isConstOf `Ne ||
                fn.isConstOf `And || fn.isConstOf `Or ||
                fn.isConstOf `Not || fn.isConstOf `Iff
              if !okShape then allOk := false
          -- Sibling-arm selection (see `dischargeSideGoals`):
          -- a sibling/cross-word candidate commits only when
          -- every determined pure side goal it leaves
          -- discharges from context now; a determined goal
          -- that does not is the wrong arm (contradictory flag
          -- `requires`, or a `lookup` naming another word's
          -- literal body), so roll the whole attempt back.
          if hasBody && allOk then
            allOk ← FbmVerify.dischargeSideGoals gs
              needsDischarge
          return hasBody && allOk
        catch _ => return false
      if okBody then
        fbmUndischargedHypRef.set none
        return true
    return false
  catch _ => return false

/-- Sealed-definitions probe (task 1.2) + mid-chain composition
    spike (task 3.1 feasibility, design D3): a direct public
    callee appearing as the head component of an append chain is
    composed through its effect theorem at its chain position
    (`Spec.seq` split, head closed by the existing same-shape
    `tryAutoCallee`) instead of peeled token-by-token through
    `whnf`. Default-on in `fbm_verify`; the split is atomic with
    rollback to peeling when the callee effect does not close
    the head segment, so verdicts are preserved by construction
    on every proof where composition does not apply (gate
    evidence in the sealed-definitions design probe section).

    Guards: token-list heads are peeled first (own tokens);
    private (`_x5f`-encoded `_`-prefixed) helpers are unfolded,
    never split; a whole-program sealed callee is never
    delta-unfolded to find a split (only the proof's own `Prog`,
    private helpers, and allowance-listed definitions unfold);
    `branch`/`choose` quotation shapes compose only when their
    effect theorem actually closes the head segment under the
    existing `branchOk` guard, else rollback. -/
def FbmVerify.isProgName (n : Name) : Bool :=
  n.toString.endsWith "Prog"

def FbmVerify.isPrivateProgName (n : Name) : Bool :=
  FbmVerify.isProgName n && n.toString.startsWith "_x5f"

def FbmVerify.isPublicProgName (n : Name) : Bool :=
  FbmVerify.isProgName n && !n.toString.startsWith "_x5f"


/-- `(lhs, rhs)` of an append application (`HAppend.hAppend` as
    generated, or raw `List.append` after `normTac`/unification). -/
def FbmVerify.appendArgs (e : Expr) : Option (Expr × Expr) :=
  let fn := e.getAppFn
  let args := e.getAppArgs
  if (fn.isConstOf `HAppend.hAppend || fn.isConstOf `List.append) &&
      args.size >= 2 then
    some (args[args.size - 2]!, args[args.size - 1]!)
  else none

def FbmVerify.isNilList (e : Expr) : Bool :=
  e.consumeMData.getAppFn.isConstOf `List.nil

/-- Token-list view of a program fragment: `some toks` when the
    fragment is exactly a list of primitive tokens (cons/nil
    form, appends of token lists, or an own/private/allowance
    definition unfolding to one). -/
partial def FbmVerify.progTokPrefix (own : Option Name)
    (allowUnfold : Array Name) (prog : Expr) :
    MetaM (Option (Array Expr)) := do
  let prog ← instantiateMVars prog.consumeMData
  if prog.hasMVar then return none
  match FbmVerify.appendArgs prog with
  | some (lhs, rhs) =>
    match ← FbmVerify.progTokPrefix own allowUnfold lhs,
        ← FbmVerify.progTokPrefix own allowUnfold rhs with
    | some a, some b => return some (a ++ b)
    | _, _ => return none
  | none =>
    if FbmVerify.isNilList prog then return some #[]
    let fn := prog.getAppFn
    let args := prog.getAppArgs
    if fn.isConstOf `List.cons && args.size == 3 then
      let tok := args[1]!
      match tok.getAppFn with
      | .const tn _ =>
        if tn.toString.startsWith "Tok." then
          match ← FbmVerify.progTokPrefix own allowUnfold args[2]! with
          | some rest => return some (#[tok] ++ rest)
          | none => return none
        else return none
      | _ => return none
    match fn with
    | .const n _ =>
      if some n == own || FbmVerify.isPrivateProgName n ||
          allowUnfold.contains n then
        match ← unfoldDefinition? prog with
        | some body =>
          FbmVerify.progTokPrefix own allowUnfold body.headBeta
        | none => return none
      else return none
    | _ => return none

/-- First public-callee component of a goal program, with the
    primitive-token prefix before it and the remaining chain:
    `(prefixToks, calleeProgName, headProg, restProg)`. Reads
    only the chain structure the own body legitimately
    contains; delta-unfolds solely `own`, private helpers, and
    `allowUnfold` definitions, never a sealed callee.

    The token prefix matters (sealed-migration exp/core): a
    callee after own tokens (`[lnot, land] ++ rotProg ++ …` in
    `bxor`) was never composed, because token peeling reached
    it first and the head-lemma `apply` unification
    whnf-unfolded it into cons form (`swap :: (swapdProg ++
    …)`), so neither mid-chain composition nor the sealed
    head check ever saw an append-head callee again. Finding
    the callee behind its token prefix lets the split below
    compose it at its chain position instead. -/
partial def FbmVerify.progFindCallee (own : Option Name)
    (allowUnfold : Array Name) (prog : Expr) :
    MetaM (Option (Array Expr × Name × Expr × Expr)) := do
  let prog ← instantiateMVars prog.consumeMData
  if prog.hasMVar then return none
  let unfoldable (n : Name) : Bool :=
    some n == own || FbmVerify.isPrivateProgName n ||
      allowUnfold.contains n
  match FbmVerify.appendArgs prog with
  | some (lhs, rhs) =>
    if FbmVerify.isNilList rhs then
      return ← FbmVerify.progFindCallee own allowUnfold lhs
    match ← FbmVerify.progFindCallee own allowUnfold lhs with
    | some (pre, hn, h, r) =>
      if FbmVerify.isNilList r then return some (pre, hn, h, rhs)
      return some (pre, hn, h, ← mkAppM `List.append #[r, rhs])
    | none =>
      match ← FbmVerify.progTokPrefix own allowUnfold lhs with
      | some toks =>
        match ← FbmVerify.progFindCallee own allowUnfold rhs with
        | some (pre, hn, h, r) => return some (toks ++ pre, hn, h, r)
        | none => return none
      | none => return none
  | none =>
    if FbmVerify.isNilList prog then return none
    let fn := prog.getAppFn
    let args := prog.getAppArgs
    if fn.isConstOf `List.cons && args.size == 3 then
      let tok := args[1]!
      match tok.getAppFn with
      | .const tn _ =>
        if tn.toString.startsWith "Tok." then
          match ← FbmVerify.progFindCallee own allowUnfold args[2]! with
          | some (pre, hn, h, r) => return some (#[tok] ++ pre, hn, h, r)
          | none => return none
        else return none
      | _ => return none
    match fn with
    | .const n _ =>
      if FbmVerify.isPublicProgName n && some n != own then
        return some ((#[] : Array Expr), n, prog,
          mkApp (mkConst `List.nil [0]) (mkConst `Tok))
      if unfoldable n then
        match ← unfoldDefinition? prog with
        | some body =>
          return ← FbmVerify.progFindCallee own allowUnfold body.headBeta
        | none => return none
      return none
    | _ => return none

/-- A token prefix the split may commit ahead of: deterministic
    primitive tokens only. A `cond`/`eval`/`call` prefix may
    not reach the callee on every branch, and its midpoint
    stack need not be the single picture the callee effect
    assigns, so those shapes keep peeling exactly as before. -/
def FbmVerify.simpleTokPrefix (toks : Array Expr) : Bool :=
  toks.all fun tok =>
    match tok.getAppFn with
    | .const tn _ =>
      !(tn == `Tok.cond || tn == `Tok.eval || tn == `Tok.call)
    | _ => false

/-- Token-list expression for a prefix. -/
def FbmVerify.tokListExpr (toks : Array Expr) : Expr :=
  toks.foldr (fun tok acc =>
    mkApp2 (mkApp (mkConst `List.cons [0]) (mkConst `Tok)) tok acc)
    (mkApp (mkConst `List.nil [0]) (mkConst `Tok))

/-- Mid-chain callee composition: split `Spec (prefix ++
    calleeProg ++ rest)` via `Spec.seq`/`SpecExact.seq` (the
    token prefix, when present, is split off first so the
    callee segment is reached in append-head form) and close
    the callee segment through its effect theorem (existing
    same-shape `tryAutoCallee`, `branchOk` guards included).
    Atomic: if the callee segment does not close by
    composition, roll back and let peeling proceed exactly as
    before. -/
def FbmVerify.tryMidChainSplit (auto : Array Name)
    (index : Array ((Option Name × Option Name) × Array Name))
    (unknown : Array Name) (own : Option Name)
    (allowUnfold : Array Name) : TacticM Bool := do
  try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    let isExact := fn.isConstOf `SpecExact
    if !(fn.isConstOf `Spec || isExact) then return false
    let args := ty.getAppArgs
    if args.size != 3 then return false
    let prog := args[0]!
    if prog.hasMVar then return false
    let some (pre, hn, head, rest) ←
      FbmVerify.progFindCallee own allowUnfold prog | return false
    if some hn == own then return false
    if !FbmVerify.simpleTokPrefix pre then return false
    -- No prefix split inside an induction skeleton: composing
    -- a shuffle mid-chain there re-shapes the goal the
    -- skeleton's `ih` application must unify with, and
    -- arithmetic-heavy skeletons (`cbrt` `__loop`, whose `ih`
    -- is a strong-recursion hypothesis) burn the heartbeat
    -- budget in `whnf` where peeling proved. Head-callee
    -- splits (empty prefix) are unchanged, and `branch`
    -- behind a token prefix still splits under `ih`: that is
    -- the `__horner`/`__square_loop2`/`__log2` composition,
    -- whose arm goals the main loop closes with the `ih`
    -- dep.
    if !pre.isEmpty && (← FbmVerify.hasIH) &&
        !hn.toString.endsWith "branchProg" then return false
    -- A head callee with no candidate effect theorem in scope
    -- cannot compose; skip the split/rollback cost. In sealed
    -- mode `auto` is already allowance-filtered, so this is
    -- also the candidate-restriction check.
    let (gh1, gh2) ← FbmVerify.progFirstTwo head
    let cands : Array Name ← match gh1 with
      | none => pure auto
      | some _ =>
        let mut out := unknown
        for ((h1, h2), ds) in index do
          if h1 == gh1 && (h2 == gh2 || h2.isNone) then out := out ++ ds
        pure out
    let mut hasCandidate := false
    let mut calleeExt := false
    for d in cands do
      match ← FbmVerify.lemmaProg d with
      | some lp =>
        if ← isDefEq lp head then
          hasCandidate := true
          let env ← getEnv
          match env.find? d with
          | some ci => calleeExt := FbmVerify.postHasExt ci.type
          | none => pure ()
          break
      | none => pure ()
    if !hasCandidate then return false
    let headTerm ← Lean.PrettyPrinter.delab head
    let restTerm ← Lean.PrettyPrinter.delab rest
    let prefixTerm ← Lean.PrettyPrinter.delab
      (FbmVerify.tokListExpr pre)
    let suffixProg ← if FbmVerify.isNilList rest then pure head
      else mkAppM `List.append #[head, rest]
    let suffixTerm ← Lean.PrettyPrinter.delab suffixProg
    let seqTac (p1 p2 : Term) : TacticM (TSyntax `tactic) :=
      -- `apply`, not `refine`: midpoint implicits must stay
      -- assignable metas for the callee apply to ground
      -- (refine makes them synthetic-opaque and the head
      -- segment can never close; probed on dup2/over).
      if isExact then
        `(tactic| apply SpecExact.seq (p1 := $p1) (p2 := $p2))
      else
        `(tactic| apply Spec.seq (p1 := $p1) (p2 := $p2))
    -- `+CONS` callee: the head segment ends in the extension
    -- post, so the continuation holds at every extension
    -- (`Spec.seqExt`); the deterministic token prefix still
    -- splits through the exact midpoint (`seqTac` above).
    let seqExtTac (p1 p2 : Term) : TacticM (TSyntax `tactic) :=
      if isExact then
        `(tactic| apply SpecExact.seqExtEns (p1 := $p1) (p2 := $p2))
      else
        `(tactic| apply Spec.seqExtEns (p1 := $p1) (p2 := $p2))
    let ok ← FbmVerify.atomic do
      try
        if !pre.isEmpty then
          -- Split the token prefix off first; the suffix goal
          -- then holds the callee in append-head form, where
          -- composition can reach it. Close the prefix segment
          -- inside the atomic split, before composing the
          -- callee: the prefix outcome grounds the midpoint
          -- picture, and composing against an ungrounded
          -- midpoint lets the callee effect's binders float
          -- (pure closers then assign them wrongly, e.g.
          -- `bxor`'s `rot` segment deriving `A = B`). The
          -- nested close is `FbmPeel.run` -- own tokens peel,
          -- nothing composes -- so it cannot traverse or apply
          -- a non-direct effect, and stays cheap where a full
          -- nested verify loop burned the heartbeat budget
          -- retrying splits in arithmetic-heavy proofs
          -- (`cbrt` `__loop`).
          evalTactic (← seqTac prefixTerm suffixTerm)
          let mut prefixGoal : Option MVarId := none
          let mut suffixGoal : Option MVarId := none
          for g in ← getGoals do
            if ← g.isAssigned then continue
            let gty ← FbmVerify.goalTy g
            let gargs := gty.getAppArgs
            if gargs.size != 3 then continue
            if ← isDefEq gargs[0]! (FbmVerify.tokListExpr pre) then
              prefixGoal := some g
            match ← FbmVerify.progFindCallee own allowUnfold
                gargs[0]! with
            | some (gpre, ghn, _, _) =>
              if gpre.isEmpty && ghn == hn then suffixGoal := some g
            | none => pure ()
          let some pg := prefixGoal | return false
          let some sg := suffixGoal | return false
          let others := (← getGoals).filter
            (fun g => g != pg && g != sg)
          -- Isolate the prefix goal: the nested verify loop
          -- processes every goal it can see, and the suffix
          -- goal must not be peeled or sealed-checked before
          -- its midpoint is grounded.
          setGoals [pg]
          FbmPeel.run
          if !(← pg.isAssigned) then return false
          for g in ← getGoals do
            if !(← g.isAssigned) then return false
          setGoals (sg :: others)
        if !FbmVerify.isNilList rest then
          if calleeExt then
            evalTactic (← seqExtTac headTerm restTerm)
          else
            evalTactic (← seqTac headTerm restTerm)
        -- Main goal is now the callee segment; composition
        -- must close it (side goals from a quotation-body
        -- callee may remain for the main loop, as in
        -- `tryAutoCallee`).
        let headGoal ← getMainGoal
        if ← FbmVerify.tryAutoCallee auto index unknown then
          return ← headGoal.isAssigned
        if ← FbmVerify.atomicAssumption then
          return ← headGoal.isAssigned
        return false
      catch _ => return false
    return ok
  catch _ => return false

/-- Sealed-mode permitted-unfolding check (design D3): after
    whole-shape and mid-chain composition have had their chance,
    a goal whose head is a sealed callee (whole program or
    append-chain head component) must not fall through to token
    peeling. Fail naming the sealed definition instead. The walk
    delta-unfolds only the proof's own `Prog` and
    allowance-listed definitions: an alias-shaped own body
    (`useincProg := incwProg`) resolves to the sealed callee it
    aliases, and a private helper outside the allowance (a
    cross-file private helper, or a recursive-frontier helper
    composed through its effect) is sealed here even though
    ambient decomposition unfolds private helpers by name.
    Only called when an allowance is in force. -/
partial def FbmVerify.sealedHeadCheckProg (own : Option Name)
    (allowUnfold : Array Name) (prog : Expr) (midChain : Bool) :
    TacticM Unit := do
  let prog ← instantiateMVars prog.consumeMData
  if prog.hasMVar then return
  match FbmVerify.appendArgs prog with
  | some (lhs, rhs) =>
    if FbmVerify.isNilList rhs then return
    FbmVerify.sealedHeadCheckProg own allowUnfold lhs true
  | none =>
    match prog.getAppFn with
    | .const n _ =>
      if some n == own || allowUnfold.contains n then
        match ← unfoldDefinition? prog with
        | some body =>
          FbmVerify.sealedHeadCheckProg own allowUnfold
            body.headBeta midChain
        | none => return
      else if FbmVerify.isProgName n then
        let undischarged ← match ← fbmUndischargedHypRef.get with
          | some h =>
            pure m!"; undischarged named hypothesis {h} (discharge \
              it from context or strengthen the caller contract; \
              it is never silently assumed)"
          | none => pure m!""
        if midChain then
          throwError m!"fbm_verify_sealed: sealed definition {n} may \
            not be unfolded mid-chain; compose it through its effect \
            theorem (allowance must list it and the effect must \
            close){undischarged}"
        else
          throwError m!"fbm_verify_sealed: sealed definition {n} may \
            not be unfolded; compose it through its effect theorem \
            (allowance must list it and the effect must \
            close){undischarged}"
    | _ => return

def FbmVerify.sealedHeadCheck (own : Option Name)
    (allowUnfold : Array Name) : TacticM Unit := do
  let mvar ← getMainGoal
  let ty ← FbmVerify.goalTy mvar
  let fn := ty.getAppFn
  let args := ty.getAppArgs
  -- `SpecErr` carries `(prog, pre)`; the other families carry
  -- `(prog, pre, post)`. The boundary is the same for all: an
  -- error/IO/exit effect must not peel a sealed callee either.
  if fn.isConstOf `SpecErr then
    if args.size != 2 then return
  else if fn.isConstOf `Spec || fn.isConstOf `SpecExact ||
      fn.isConstOf `SpecIO || fn.isConstOf `SpecExit then
    if args.size != 3 then return
  else return
  FbmVerify.sealedHeadCheckProg own allowUnfold args[0]! false
  -- A sealed callee behind a deterministic token prefix
  -- (`[lnot, land] ++ rotProg ++ …`, or the cons form token
  -- peeling leaves behind) is reached by peeling just as
  -- surely as an append-head callee; composition above has
  -- already had its chance, so refuse the peel by name
  -- instead of letting head-lemma unification whnf-unfold
  -- the callee into cons form unseen.
  match ← FbmVerify.progFindCallee own allowUnfold args[0]! with
  | some (pre, hn, _, _) =>
    if FbmVerify.simpleTokPrefix pre then
      let undischarged ← match ← fbmUndischargedHypRef.get with
        | some h =>
          pure m!"; undischarged named hypothesis {h} (discharge \
            it from context or strengthen the caller contract; \
            it is never silently assumed)"
        | none => pure m!""
      throwError m!"fbm_verify_sealed: sealed definition {hn} may \
        not be unfolded mid-chain; compose it through its effect \
        theorem (allowance must list it and the effect must \
        close){undischarged}"
  | none => return

/-- Apply an `ih` dep with backtracking: `apply ih` unifies the
    conclusion, leaving `0 ≤ N'`, `N'.toNat = k` side goals. If those
    are closable via `omega`/`assumption` the instantiation was correct
    (call-site `N-1`); if not (top-level premature `N` with
    `N.toNat = k` contradicting `e : N.toNat = k+1`) roll back so
    peeling proceeds instead. Non-`ih` deps are untouched. -/
def FbmVerify.tryIHDep (dep : Term) : TacticM Bool := do
  FbmVerify.atomic do
    try
      evalTactic (← `(tactic| apply $dep <;> (first | rfl | assumption | contradiction | omega | decide)))
      return true
    catch _ => return false

def FbmVerify.runInner (_deps : Array Term)
    (allowance : Option (Array Name) := none) : TacticM Unit := do
  -- Sealed-definitions probe (task 1.2): `allowance` is the flat
  -- name list from `fbm_effect ... allow [...]` /
  -- `fbm_verify_sealed [...]`, partitioned here by environment
  -- kind so emitter and tactic share one list with no second
  -- copy: definitions may unfold, `Spec`-family theorems are
  -- the candidate callees, other theorems join the default
  -- simplification ruleset. `none` is ambient mode (today's
  -- behaviour plus mid-chain composition). An unknown allowance
  -- name is a clean error naming it.
  let mut allowUnfold : Array Name := #[]
  let mut allowCallees : Array Name := #[]
  let mut allowSimp : Array Name := #[]
  if let some names := allowance then
    let env ← getEnv
    for n in names do
      match env.find? n with
      | none =>
        throwError m!"fbm_verify_sealed: unknown allowance name {n}"
      | some (.defnInfo _) => allowUnfold := allowUnfold.push n
      | some ci =>
        let isSpec ← forallTelescope ci.type fun _ body =>
          pure (body.getAppFn.isConstOf `Spec ||
            body.getAppFn.isConstOf `SpecExact ||
            body.getAppFn.isConstOf `SpecIO ||
            body.getAppFn.isConstOf `SpecExit ||
            body.getAppFn.isConstOf `SpecErr)
        if isSpec then allowCallees := allowCallees.push n
        else allowSimp := allowSimp.push n
    fbmSealedSimpRef.set
      (some (FbmVerify.defaultRuleset ++ allowSimp))
  -- The proof's own `Prog` (initial goal program head constant):
  -- the one public definition mid-chain decomposition may
  -- delta-unfold. A sealed callee reached later is never
  -- unfolded to find a split.
  let ownProg : Option Name ← try
    let mvar ← getMainGoal
    let ty ← FbmVerify.goalTy mvar
    let fn := ty.getAppFn
    if fn.isConstOf `Spec || fn.isConstOf `SpecExact ||
        fn.isConstOf `SpecIO || fn.isConstOf `SpecExit ||
        fn.isConstOf `SpecErr then
      let args := ty.getAppArgs
      if args.size == 0 then pure none
      else match args[0]!.consumeMData.getAppFn with
        | .const n _ => pure (some n)
        | _ => pure none
    else pure none
  catch _ => pure none
  -- Callee `Prog` definitions unfold by definitional unfolding
  -- (`whnf` inspection + `refine` unification), so the `deps`
  -- list is accepted but unused: every head is peeled by a
  -- `Spec.*_head` continuation lemma with zero shared metas.
  -- `apply` (not `refine`) throughout: when the goal pre/post
  -- still contains unassigned midpoint metas, a head lemma's
  -- implicits absorb them, and `refine` errors with "don't
  -- know how to synthesize" while `apply` defers them as new
  -- goals (closed as side effects later).
  let nilCloseTac ← `(tactic| apply Spec.nil_close)
  let exactNilCloseTac ← `(tactic| apply SpecExact.nil_close)
  let exactClrTac ← `(tactic| apply SpecExact.clr_head)
  let exactDepthTac ← `(tactic| apply SpecExact.depth_head)
  let exactPrintTac ← `(tactic| apply SpecExact.print_head)
  let exactPushTac ← `(tactic| apply SpecExact.push_head)
  let exactEqTac ← `(tactic| apply SpecExact.eq_head)
  let exactGtTac ← `(tactic| apply SpecExact.gt_head)
  let exactSwapTac ← `(tactic| apply SpecExact.swap_head)
  let exactQpushTac ← `(tactic| apply SpecExact.qpush_head)
  let exactQpullTac ← `(tactic| apply SpecExact.qpull_head)
  let exactEvalTac ← `(tactic| apply SpecExact.eval_head)
  let exactCallTac ← `(tactic| apply SpecExact.call_head)
  let exactZeroTac ← `(tactic| apply SpecExact.cond_zero_head)
  let exactNonzeroTac ← `(tactic| apply SpecExact.cond_nonzero_head)
  let ioGetcTac ← `(tactic| apply SpecIO.getc)
  let ioClockTac ← `(tactic| apply SpecIO.clock)
  let ioRandTac ← `(tactic| apply SpecIO.rand)
  let exitTac ← `(tactic| apply SpecExit.exit)
  let pushTac ← `(tactic| apply Spec.push_head)
  let dupTac ← `(tactic| apply Spec.dup_head)
  let exactDupTac ← `(tactic| apply SpecExact.dup_head)
  let exactDropTac ← `(tactic| apply SpecExact.drop_head)
  let exactAddTac ← `(tactic| apply SpecExact.add_head)
  let exactMulTac ← `(tactic| apply SpecExact.mul_head)
  let swapTac ← `(tactic| apply Spec.swap_head)
  let dropTac ← `(tactic| apply Spec.drop_head)
  let qpushTac ← `(tactic| apply Spec.qpush_head)
  let qpullTac ← `(tactic| apply Spec.qpull_head)
  let gtTac ← `(tactic| apply Spec.gt_head)
  let ltTac ← `(tactic| apply Spec.lt_head)
  let eqTac ← `(tactic| apply Spec.eq_head)
  let mulTac ← `(tactic| apply Spec.mul_head)
  let nopTac ← `(tactic| apply Spec.nop_head)
  let addTac ← `(tactic| apply Spec.add_head)
  let subTac ← `(tactic| apply Spec.sub_head)
  let exactSubTac ← `(tactic| apply SpecExact.sub_head)
  let landTac ← `(tactic| apply Spec.land_head)
  let lorTac ← `(tactic| apply Spec.lor_head)
  let lnotTac ← `(tactic| apply Spec.lnot_head)
  let shlTac ← `(tactic| apply Spec.shl_head)
  let shrTac ← `(tactic| apply Spec.shr_head)
  let putcTac ← `(tactic| apply Spec.putc_head)
  let putnTac ← `(tactic| apply Spec.putn_head)
  let divTac ← `(tactic| apply Spec.div_head)
  let modTac ← `(tactic| apply Spec.mod_head)
  let powTac ← `(tactic| apply Spec.pow_head)
  let divErrTac ← `(tactic| apply SpecErr.div_err)
  let modErrTac ← `(tactic| apply SpecErr.mod_err)
  let powErrTac ← `(tactic| apply SpecErr.pow_err)
  let consTac ← `(tactic| apply Spec.cons_head)
  -- `apply` (not `refine`): `body` is undetermined by the
  -- conclusion, so it (plus the `S`/`defs'` midpoints) becomes
  -- deferred type-valued goals, solved as side effects when
  -- `assumption` closes the `hlookup`/`hbody` side goals.
  let evalTac ← `(tactic| apply Spec.eval_head)
  let callTac ← `(tactic| apply Spec.call_head)
  let sysCall0Tac ← `(tactic| apply Spec.call0_head)
  let sysEval0Tac ← `(tactic| apply Spec.eval0_head)
  let zeroTac ← `(tactic| apply Spec.cond_zero_head)
  -- `apply`: `body`/`S`/`defs'` are undetermined by the
  -- conclusion (as with `eval_head`).
  let nonzeroTac ← `(tactic| apply Spec.cond_nonzero_head)
  -- Extension-midpoint heads, selected only when the goal post
  -- carries the `+CONS` extension conjunct (`postHasExt`).
  let evalExtTac ← `(tactic| apply Spec.eval_head_ext)
  let callExtTac ← `(tactic| apply Spec.call_head_ext)
  let nonzeroExtTac ← `(tactic| apply Spec.cond_nonzero_head_ext)
  let exactEvalExtTac ← `(tactic| apply SpecExact.eval_head_ext)
  let exactCallExtTac ← `(tactic| apply SpecExact.call_head_ext)
  let exactNonzeroExtTac ← `(tactic| apply SpecExact.cond_nonzero_head_ext)
  -- Normalize `++`: right-associate and eliminate `[]`. Includes
  -- `List.append` itself: `refine` unification exposes raw
  -- `List.append` heads (delta-unfolding `HAppend` instances)
  -- which the `HAppend`-stated lemmas cannot match. Goal-only,
  -- cheap, idempotent; `Prog` defs unfold by `whnf`/`isDefEq`.
  let normTac ← `(tactic| set_option linter.unusedSimpArgs false in
    simp only [List.append_assoc, List.nil_append, List.cons_append, List.append])
  -- Full `simp_all` for pure (non-`Spec`) goals: branch
  -- decisions in context reconcile computed vs stated posts.
  -- No `execQ` appears in these goals, so this is cheap.
  let simpAllTac ← match allowance with
    | none => `(tactic| simp_all)
    | some _ =>
      let simpLemmas ← (FbmVerify.defaultRuleset ++ allowSimp).mapM
        fun n => `(Lean.Parser.Tactic.simpLemma| $(mkIdent n):ident)
      `(tactic| simp_all only [$[$simpLemmas],*])
  let rflTac ← `(tactic| rfl)
  let contradictionTac ← `(tactic| contradiction)
  let omegaTac ← `(tactic| omega)
  -- Congruence-then-arithmetic: `omega` treats uninterpreted
  -- applications (`intRange`, `++`) as opaque atoms, so an equation
  -- like `intRange A X = intRange A Y` (or under `++ R0`) defeats
  -- it even when `X = Y` is linear arithmetic (`hw` in context).
  -- Peel up to three congruence levels, then `omega` on the
  -- arithmetic leaves. Tried only after plain `omega` fails, and
  -- as a must-close (atomic rollback), so over-decomposition can
  -- never mangle a live goal.
  let congrOmegaTac ← `(tactic| first | (congr 1 <;> omega) | (congr 1 <;> congr 1 <;> omega) | (congr 1 <;> congr 1 <;> congr 1 <;> omega))
  let decideTac ← `(tactic| decide)
  -- Associative-commutative closure: `omega`/`simp_all` normalize linear
  -- arithmetic but not `*`-ordering, so `a * b = b * a` shaped leaves
  -- (e.g. `nck`'s denominator order) need `ac_rfl`. Tried last among
  -- the pure closers, as a must-apply (atomic rollback), before giving up.
  let acRflTac ← `(tactic| ac_rfl)
  -- Current-file `Spec`-family lemmas for no-dep callee resolution,
  -- computed once per proof (see `tryAutoCallee`). The two-token
  -- index is built here too (task 5): it costs one `lemmaProg` per
  -- candidate per proof, and saves one per candidate per step.
  let autoCallees ← FbmVerify.localSpecThms
  let autoCallees := match allowance with
    | none => autoCallees
    | some _ => autoCallees.filter allowCallees.contains
  -- Verified-rewrite candidates: the `ff/lib/rewrites.ff`
  -- prelude effects (emitter-registered in every sealed
  -- allowance; `_rw_*` words sanitise to the `_x5frw__`
  -- prefix). They are partitioned out of the ordinary callee
  -- candidates and tried only after ordinary callees and, in
  -- sealed mode, the sealed-head check: a rewrite whose token
  -- sequence matches a sealed callee's body must never compose
  -- through that body in place of the callee's contract
  -- (unification would whnf-unfold the sealed `Prog`).
  let isRewrite : Name → Bool := fun n =>
    n.toString.startsWith "_x5frw__"
  let rewriteCallees := autoCallees.filter isRewrite
  let autoCallees := autoCallees.filter (fun n => !isRewrite n)
  let (autoIndex, autoUnknown) ← FbmVerify.indexSpecThms autoCallees
  let (rewriteIndex, rewriteUnknown) ←
    FbmVerify.indexSpecThms rewriteCallees
  -- One pass over the current main goal. Returns true on progress.
  -- Single focus (no round-robin): every head lemma consumes its
  -- head token (or closes its goal), side conditions are `Prop`s
  -- closed immediately, and continuations queue behind in order.
  let stepOnce : TacticM Bool := do
    -- Never touch a bare-metavariable goal.
    let isBare ← (try do
      let mvar ← getMainGoal
      let ty ← FbmVerify.goalTy mvar
      pure ty.isMVar
    catch _ => pure false)
    if isBare then return false
    -- Non-`Spec` goals are always `Prop`s here (side conditions
    -- `hlookup`/`hf`, pure `nil_close` implications): closers,
    -- intro (for the implications), then arithmetic.
    do
      let mvar ← getMainGoal
      let ty ← FbmVerify.goalTy mvar
      -- `SpecErr` goals: close by assumption, then the three
      -- guarded-prim error leaves (side condition `h` closes by
      -- assumption/omega like the success guards).
      if ty.getAppFn.isConstOf `SpecErr then
        if ← FbmVerify.atomicAssumption then return true
        if allowance.isSome then
          -- Sealed error effects compose through the callee's
          -- error contract first (allowance-restricted
          -- candidates); only then may the primitive error
          -- leaves fire, and only once the program boundary
          -- check passes -- an alias to an uncontracted public
          -- callee (`caller: badmod ;`, `badmod: % ;`) must fail
          -- naming `badmodProg`, not peel through both aliases
          -- into `SpecErr.mod_err`. A direct primitive body
          -- (`directmod: % ;`) unfolds its own `Prog` to the
          -- token list and passes the check.
          if ← FbmVerify.tryAutoCallee autoCallees autoIndex
              autoUnknown then return true
          FbmVerify.sealedHeadCheck ownProg allowUnfold
        if ← FbmVerify.tryApply divErrTac then return true
        if ← FbmVerify.tryApply modErrTac then return true
        if ← FbmVerify.tryApply powErrTac then return true
        if ← FbmVerify.tryApply simpAllTac then return true
        if ← FbmVerify.tryApply omegaTac then return true
        if ← FbmVerify.tryApply decideTac then return true
        return false
      let _fn := ty.getAppFn
      if !(_fn.isConstOf `Spec || _fn.isConstOf `SpecExact ||
           _fn.isConstOf `SpecIO || _fn.isConstOf `SpecExit) then
        if (← inferType ty) == mkSort Level.zero then
          if ← FbmVerify.tryApply rflTac then return true
          if ← FbmVerify.atomicAssumption then return true
          if ← FbmVerify.tryClose
              (← `(tactic| fbm_lookup_close)) then
            return true
          if ← FbmVerify.tryClose (← `(tactic| fbm_ext_close)) then
            return true
          if ← FbmVerify.tryApply contradictionTac then return true
          if ← FbmVerify.introFresh then return true
          if ← FbmVerify.splitConjHyp then return true
          if ← FbmVerify.obtainExistsHyp then return true
          if ← FbmVerify.tryApply simpAllTac then return true
          if ← FbmVerify.tryArithUnfold allowance then return true
          if ← FbmVerify.tryApply omegaTac then return true
          if ← FbmVerify.tryClose congrOmegaTac then return true
          if ← FbmVerify.tryApply decideTac then return true
          if ← FbmVerify.tryApply acRflTac then return true
          if ← FbmVerify.trySplitConjGoal then return true
          if ← FbmVerify.tryNeGuard allowance then return true
        return false
    -- `Spec` goals: per-hyp atomic `assumption` first. This
    -- closes body-spec subgoals against the context `Spec`
    -- hyps (assigning shared midpoint metas from the matching
    -- hyp) and exact duplicates; each failed hypothesis is
    -- rolled back, so a wrong hyp never poisons the right one.
    if ← FbmVerify.atomicAssumption then return true
    -- `+CONS` contract transport: a body contract pinned at
    -- exact defs discharging a goal at extended defs
    -- (`Spec.contract_ext` / `contract_ext_exact`). Gated on
    -- the append-shaped pre so unflagged search does not move.
    if ← FbmVerify.goalPostHasExt then
      -- Atomic: weakening only counts when the exact contract
      -- in context discharges it immediately.
      if ← FbmVerify.tryApply
          (← `(tactic| apply Spec.post_ext <;> apply_assumption)) then
        return true
    if ← FbmVerify.goalPreHasAppend then
      if ← FbmVerify.tryApply
          (← `(tactic| apply Spec.contract_ext)) then return true
      if ← FbmVerify.tryApply
          (← `(tactic| apply Spec.contract_ext_exact)) then return true
      if ← FbmVerify.tryApply
          (← `(tactic| apply SpecExact.contract_ext_exact)) then
        return true
    -- Primitive-recursion branch backtracking: try the arm whose flag
    -- is decided in context (`have hN0`/`have hNe` from the skeleton),
    -- instead of committing to the first dep (which dooms the zero case).
    -- Free flags (no decision) try neither, preserving existing peeling.
    do
      for dep in _deps do
        let s ← try pure (← Lean.PrettyPrinter.ppTerm dep).pretty catch _ => pure ""
        if s == "branch_effect_1" then
          if ← FbmVerify.branchOk true then
            let applied ← FbmVerify.atomic do
              try evalTactic (← `(tactic| apply $dep)); return true catch _ => return false
            if applied then return true
        else if s == "branch_effect_2" then
          if ← FbmVerify.branchOk false then
            let applied ← FbmVerify.atomic do
              try evalTactic (← `(tactic| apply $dep)); return true catch _ => return false
            if applied then return true
    -- Split at `Tok.call`: `Spec (prefix ++ [call] ++ suffix)` becomes
    -- `Spec (prefix ++ [call])` (left, closed by `Spec.call ... ih`) and
    -- `Spec suffix` (right, peeling loop). Walk finds the call token.
    if ← FbmVerify.tryCallSplit then return true
    -- Callee `Spec` lemmas (`dip_spec`, `sort2_spec`, ...): close
    -- hbody goals compositionally. Bare-peeling a
    -- cond-containing callee with a midpoint-meta post shares
    -- those metas across `split` branches: the first branch to
    -- close grounds them and dooms the other. A callee lemma's
    -- concrete (branch-aware) post grounds the midpoint once,
    -- correctly. Non-theorem deps (`Prog` defs) fail `apply`
    -- harmlessly inside `atomic`.
    for dep in _deps do
      let isIH ← try
        let fmt ← Lean.PrettyPrinter.ppTerm dep
        pure (fmt.pretty == "ih")
      catch _ => pure false
      if isIH then
        if ← FbmVerify.tryIHDep dep then return true
      else
        let applied ← FbmVerify.atomic do
          try
            evalTactic (← `(tactic| apply $dep))
            return true
          catch _ => return false
        if applied then return true
    -- No-dep callee resolution (lean-effect-macro): `fbm_effect` emits plain
    -- `fbm_verify` (no dep list); the tactic finds callee `*_effect` lemmas
    -- in the current file itself (they precede callers topologically) and
    -- `apply`s them with strict backtracking. Deps (old path) tried
    -- first; auto-apply covers the new path. Candidate list cached per
    -- proof in `autoCallees` (a full-environment fold per step is
    -- prohibitive).
    if ← FbmVerify.tryAutoCallee autoCallees autoIndex autoUnknown then return true
    -- Mid-chain composition (sealed-definitions D3): compose a
    -- direct public callee at the head of the append chain
    -- through its effect instead of peeling it. Atomic with
    -- rollback to peeling below when composition does not close.
    if ← FbmVerify.tryMidChainSplit autoCallees autoIndex
        autoUnknown ownProg allowUnfold then return true
    -- Sealed mode: no peeling -- and no rewrite composition --
    -- through a sealed head definition. Ordinary allowed
    -- callees above compose through their contracts first; the
    -- check then refuses a sealed head by name before any
    -- rewrite candidate can match its body token sequence.
    if allowance.isSome then
      FbmVerify.sealedHeadCheck ownProg allowUnfold
    -- Verified rewrites (rewrites.ff prelude): compose through
    -- an identity/algebraic token sequence in one step.
    if ← FbmVerify.tryAutoCallee rewriteCallees rewriteIndex
        rewriteUnknown then return true
    if ← FbmVerify.tryMidChainSplit rewriteCallees rewriteIndex
        rewriteUnknown ownProg allowUnfold then return true
    if ← FbmVerify.tryApply normTac then return true
    let some hd ← FbmVerify.headTok | return false
    match hd with
    | `nil =>
        if ← FbmVerify.tryApply nilCloseTac then return true
        if ← FbmVerify.tryApply exactNilCloseTac then return true
    | `Tok.push =>
        if ← FbmVerify.tryApply pushTac then return true
        if ← FbmVerify.tryApply exactPushTac then return true
    | `Tok.dup =>
        if ← FbmVerify.tryApply dupTac then return true
        if ← FbmVerify.tryApply exactDupTac then return true
    | `Tok.swap =>
        if ← FbmVerify.tryApply swapTac then return true
        if ← FbmVerify.tryApply exactSwapTac then return true
    | `Tok.drop =>
        if ← FbmVerify.tryApply dropTac then return true
        if ← FbmVerify.tryApply exactDropTac then return true
    | `Tok.qpush =>
        if ← FbmVerify.tryApply qpushTac then return true
        if ← FbmVerify.tryApply exactQpushTac then return true
    | `Tok.qpull =>
        if ← FbmVerify.tryApply qpullTac then return true
        if ← FbmVerify.tryApply exactQpullTac then return true
    | `Tok.gt =>
        if ← FbmVerify.tryApply gtTac then return true
        if ← FbmVerify.tryApply exactGtTac then return true
    | `Tok.lt => if ← FbmVerify.tryApply ltTac then return true
    | `Tok.eq =>
        if ← FbmVerify.tryApply eqTac then return true
        if ← FbmVerify.tryApply exactEqTac then return true
    | `Tok.clr => if ← FbmVerify.tryApply exactClrTac then return true
    | `Tok.depth => if ← FbmVerify.tryApply exactDepthTac then return true
    | `Tok.print => if ← FbmVerify.tryApply exactPrintTac then return true
    | `Tok.getc => if ← FbmVerify.tryApply ioGetcTac then return true
    | `Tok.clock => if ← FbmVerify.tryApply ioClockTac then return true
    | `Tok.rand => if ← FbmVerify.tryApply ioRandTac then return true
    | `Tok.exit => if ← FbmVerify.tryApply exitTac then return true
    | `Tok.mul =>
        if ← FbmVerify.tryApply mulTac then return true
        if ← FbmVerify.tryApply exactMulTac then return true
    | `Tok.nop => if ← FbmVerify.tryApply nopTac then return true
    | `Tok.add =>
        if ← FbmVerify.tryApply addTac then return true
        if ← FbmVerify.tryApply exactAddTac then return true
    | `Tok.sub =>
        if ← FbmVerify.tryApply subTac then return true
        if ← FbmVerify.tryApply exactSubTac then return true
    | `Tok.land => if ← FbmVerify.tryApply landTac then return true
    | `Tok.lor => if ← FbmVerify.tryApply lorTac then return true
    | `Tok.lnot => if ← FbmVerify.tryApply lnotTac then return true
    | `Tok.shl => if ← FbmVerify.tryApply shlTac then return true
    | `Tok.shr => if ← FbmVerify.tryApply shrTac then return true
    | `Tok.putc => if ← FbmVerify.tryApply putcTac then return true
    | `Tok.putn => if ← FbmVerify.tryApply putnTac then return true
    | `Tok.div => if ← FbmVerify.tryApply divTac then return true
    | `Tok.mod => if ← FbmVerify.tryApply modTac then return true
    | `Tok.pow => if ← FbmVerify.tryApply powTac then return true
    | `Tok.cons => if ← FbmVerify.tryApply consTac then return true
    | `Tok.eval =>
        if ← FbmVerify.headEvalCodeIsZero then
          if ← FbmVerify.tryApply sysEval0Tac then return true
        if ← FbmVerify.goalPostHasExt then
          if ← FbmVerify.qvOk then
            if ← FbmVerify.tryApply evalExtTac then return true
          if ← FbmVerify.qvOk then
            if ← FbmVerify.tryApply exactEvalExtTac then return true
        if ← FbmVerify.qvOk then
          if ← FbmVerify.tryApply evalTac then return true
        if ← FbmVerify.qvOk then
          if ← FbmVerify.tryApply exactEvalTac then return true
    | `Tok.call =>
        if ← FbmVerify.headCallCodeIsZero then
          if ← FbmVerify.tryApply sysCall0Tac then return true
        if ← FbmVerify.goalPostHasExt then
          if ← FbmVerify.qvOk then
            if ← FbmVerify.tryApply callExtTac then return true
          if ← FbmVerify.qvOk then
            if ← FbmVerify.tryApply exactCallExtTac then return true
        if ← FbmVerify.qvOk then
          if ← FbmVerify.tryApply callTac then return true
        if ← FbmVerify.qvOk then
          if ← FbmVerify.tryApply exactCallTac then return true
    | `Tok.cond => do
        let some F ← FbmVerify.condGoalFlag | return false
        let Fi ← instantiateMVars F
        if Fi.hasMVar then return false
        let Fr ← whnfR Fi
        -- Computed flag: split the single `if` first; the two
        -- branches get literal flags handled below.
        if Fr.getAppFn.isConstOf `ite || Fr.getAppFn.isConstOf `dite then
          if ← FbmVerify.splitSingle then return true
          else return false
        if ← FbmVerify.condOk true then
          if ← FbmVerify.goalPostHasExt then
            if ← FbmVerify.tryApply nonzeroExtTac then return true
            if ← FbmVerify.tryApply exactNonzeroExtTac then return true
          if ← FbmVerify.tryApply nonzeroTac then return true
          if ← FbmVerify.tryApply exactNonzeroTac then return true
        if ← FbmVerify.condOk false then
          if ← FbmVerify.tryApply zeroTac then return true
          if ← FbmVerify.tryApply exactZeroTac then return true
        -- Free undecided flag: case-split, then decide per branch.
        if ← FbmVerify.splitCondFlag then return true
        pure ()
    | _ => pure ()
    -- Contradictory-branch closers (dead `cond` arms after
    -- `splitSingle`): sound, and rolled back unless the focused
    -- goal is discharged. `contradiction` first (cheap), then
    -- `omega` (arithmetic refutation), then `simp_all` (heavy:
    -- evaluates lengths, substitutes equations, refutes).
    if ← FbmVerify.tryClose contradictionTac then return true
    if ← FbmVerify.tryClose omegaTac then return true
    if ← FbmVerify.tryClose simpAllTac then return true
    return false
  -- Single-focus loop over `Prop` goals: each iteration closes
  -- or transforms the focused goal (head peels strictly shrink
  -- the main line; side conditions are `Prop`s discharged
  -- immediately). Deferred type-valued goals (`⊢ Stack` /
  -- `⊢ Defs` / `⊢ List Tok` from `apply Spec.eval_head`) are
  -- skipped: they are assigned as side effects when per-hyp
  -- `assumption` closes the `hlookup`/`hbody` side goals. A
  -- `false` step means the goal is stuck: report it loudly via
  -- `MessageData`, so fvars pretty-print with their names.
  for _ in List.range 512 do
    let gs ← getGoals
    let mut active : Array MVarId := #[]
    for g in gs do
      if !(← g.isAssigned) then active := active.push g
    if active.isEmpty then
      setGoals []
      return
    setGoals active.toList
    -- Round-robin over `Prop` goals: the first `Prop` goal may
    -- be temporarily stuck (e.g. a `cond` whose post still has
    -- midpoint metas that a later hrest goal will assign), so
    -- try each in order until one progresses. Every mutating
    -- step is atomic, so failed attempts leave no trace.
    let mut props : Array MVarId := #[]
    for g in active do
      let isProp ← g.withContext do
        let ty ← instantiateMVars (← g.getType)
        pure ((← inferType ty) == mkSort Level.zero)
      if isProp then props := props.push g
    if props.isEmpty then
      -- Dead branch whose `Prop` goals all closed by refutation,
      -- leaving only deferred (`Stack`/`Defs`) goals: close them by
      -- the same refutation. Anything unclosable restores state and
      -- throws exactly as before (no behavior change for live
      -- proofs: closers fail on consistent hyps and roll back).
      let saved ← saveState
      let mut allClosed := true
      for g in active do
        setGoals [g]
        let closed ← g.withContext do
          if ← FbmVerify.tryClose contradictionTac then return true
          if ← FbmVerify.tryClose omegaTac then return true
          if ← FbmVerify.tryClose simpAllTac then return true
          return false
        if !closed then allClosed := false; break
      if allClosed then continue
      restoreState saved
      throwError m!"fbm_verify: stuck with only deferred type goals"
    let mut progressed := false
    for f in props do
      setGoals (f :: (active.toList.filter (· != f)))
      -- Run the step inside the focused goal's own local context:
      -- ambient `getLCtx` would otherwise see a frozen outer
      -- context (missing branch hyps like `hflag`), causing
      -- endless `by_cases` re-splits and invisible `exact`s.
      if ← f.withContext stepOnce then progressed := true; break
    if progressed then continue
    else
      -- Last resort (compositional callee composition): a full round
      -- with zero progress. One conditional-hypothesis split over
      -- the active goals; proofs that close without it never
      -- observe it. On failure the original stuck report below
      -- fires unchanged.
      let splitDone ← FbmVerify.lastResortSplit active
      if splitDone then continue
      let gs2 ← getGoals
      let mut msg : MessageData :=
        m!"fbm_verify: no progress, {gs2.length} goals:"
      if let some h ← fbmUndischargedHypRef.get then
        msg := msg ++ m!"\nundischarged named hypothesis {h} \
          (never silently assumed)"
      for g in gs2 do
        let ty ← g.withContext (instantiateMVars (← g.getType))
        msg := msg ++ m!"\nGOAL: {ty}"
        let cmsg ← g.withContext do
          let mut m : MessageData := m!""
          let ctx ← getLCtx
          for ldecl in ctx do
            if ldecl.isImplementationDetail then continue
            let lty ← instantiateMVars ldecl.type
            m := m ++ m!"\n  {ldecl.userName} : {lty}"
          return m
        msg := msg ++ cmsg
      throwError msg
  let gsEnd ← getGoals
  let mut msgEnd : MessageData :=
    m!"fbm_verify: iteration limit, {gsEnd.length} goals:"
  for g in gsEnd.take 3 do
    let ty ← instantiateMVars (← g.getType)
    msgEnd := msgEnd ++ m!"\nGOAL: {ty}"
  throwError msgEnd


/-- `FbmVerify.run` with sealed-simp-set save/restore: a sealed
    proof's ruleset must not leak into later ambient proofs in
    the same generated file, and a nested sealed proof restores
    the outer set. -/
def FbmVerify.run (_deps : Array Term)
    (allowance : Option (Array Name) := none) : TacticM Unit := do
  let prevHyp ← fbmUndischargedHypRef.get
  fbmUndischargedHypRef.set none
  let prev ← fbmSealedSimpRef.get
  try
    FbmVerify.runInner _deps allowance
  finally
    fbmSealedSimpRef.set prev
    fbmUndischargedHypRef.set prevHyp

elab_rules : tactic
  | `(tactic| fbm_verify) => FbmVerify.run #[]
  | `(tactic| fbm_verify [$deps:term,*]) => FbmVerify.run deps.getElems
  | `(tactic| fbm_verify_sealed [$names:ident,*]) =>
      FbmVerify.run #[] (allowance := some (names.getElems.map (·.getId)))
  | `(tactic| fbm_peel) => FbmPeel.run

/-- Deliberate hygiene bypass for proof macros: strip macro scopes
    from every identifier in the tactic sequence and evaluate it in
    the use-site context, so a proof body written against effect
    binders (`N`, `X`, `rest`, `qq`, `defs`), literal names, and
    callee effect theorems resolves exactly as emitter-pasted text
    did. This is the single documented place where paste semantics
    are restored inside Lean; proof macros wrap their verbatim body
    in `fbm_unscoped ( … )` and nothing else should need it.
    Resolution is at the use site: a definition-site `open` does not
    carry, so bodies qualify names (`Fbm.log2`). -/
elab "fbm_unscoped" "(" tac:tacticSeq ")" : tactic => do
  let stripped := tac.raw.rewriteBottomUp fun s =>
    match s with
    | .ident info rawVal val _ => .ident info rawVal val.eraseMacroScopes []
    | _ => s
  evalTactic (⟨stripped⟩ : TSyntax `Lean.Parser.Tactic.tacticSeq)

/-- Sealing audit (sealed-definitions task 1.1, audit mode only):
    inspect a finished theorem's proof term and log one
    `FBM_AUDIT` info line classifying the constants it used
    against the sealing boundary (design D1): public `Prog`
    definitions traversed without their effect theorem being
    applied, effect theorems applied for words the segment does
    not directly call, sidecar/local model definitions or their
    equation lemmas referenced beyond the statement, and
    `@[simp]` lemmas consumed. Emitted only when the emitter's
    audit mode is on (`FBM_SEALING_AUDIT=1`); the command runs
    after the theorem and cannot change its verdict. Arguments:
    theorem name, ff word, own `Prog` name, then the direct
    callees' effect theorem names. Fields are tab-separated;
    name lists are comma-separated. -/
elab "fbm_audit_thm" thm:ident word:str ownProg:str
    direct:str* "segments" "[" segs:ident,* "]" : command => do
  let env ← getEnv
  let some ci := env.find? thm.getId
    | logInfo m!"FBM_AUDIT\t{thm.getId}\t{word.getString}\tmissing"
  let value := match ci with
    | .thmInfo ti => some ti.value
    | .defnInfo di => some di.value
    | _ => none
  match value with
  | none =>
    logInfo m!"FBM_AUDIT\t{thm.getId}\t{word.getString}\tassumed"
  | some proof =>
    -- Strip the theorem's own leading binders before collecting
    -- constants: binder types are the statement interface
    -- (`hself_seq : lookup defs self_seq = some (seqProg …)`,
    -- `hlookupLit0 : lookup defs lit0 = some sipProg`), and
    -- naming a callee `Prog` there is not traversing it. Only
    -- constants the proof body itself uses are classified; a
    -- body that peels a callee still mentions its `Prog` below
    -- the binders and is still counted.
    let rec stripBinders : Expr → Expr
      | .lam _ _ body _ => stripBinders body
      | e => e
    let used := (stripBinders proof).getUsedConstants
    -- Snapshot segment proofs the composed theorem delegates
    -- to: a callee effect applied there is composition, even
    -- when the composition equation in this proof names the
    -- callee `Prog` (`range` naming `overProg` while segment 1
    -- applies `over_effect`). Segment constants stay grouped
    -- per segment: the final body's naming exemption may
    -- consult any segment, but a traversal inside segment S
    -- is exempt only when S itself applies the effect — one
    -- segment's composition must not suppress another
    -- segment's peeling of the same callee. Non-direct/model
    -- classification stays on this theorem's own body.
    let segNames : Array Name := segs.getElems.map (·.getId)
    let segUsedList : Array (Array Name) :=
        segNames.map (fun segName =>
          match env.find? segName with
          | some (.thmInfo ti) =>
            (stripBinders ti.value).getUsedConstants
          | some (.defnInfo di) =>
            (stripBinders di.value).getUsedConstants
          | _ => #[])
    let segUsed : Array Name :=
        segUsedList.foldl (· ++ ·) #[]
    let stmt := ci.type.getUsedConstants
    let moduleOf (n : Name) : String :=
      match env.getModuleIdxFor? n with
      | some i => (env.header.moduleNames[i.toNat]!).toString
      | none => ""
    let isLocal (n : Name) : Bool :=
      let m := moduleOf n
      m == "" || m.startsWith "ff.lib."
    let effectBase (s : String) : Option String :=
      match s.splitOn "_effect" with
      | [base, rest] =>
        if rest == "" ||
            (rest.startsWith "_" &&
             (rest.drop 1).all Char.isDigit) then
          some (base ++ "_effect")
        else none
      | _ => none
    let directSet := direct.map (·.getString)
    let ownEffect := (ownProg.getString.dropEnd 4).toString ++ "_effect"
    let mut sealedProg : Array String := #[]
    let mut nonDirect : Array String := #[]
    let mut modelRefs : Array String := #[]
    let mut simpUsed : Array String := #[]
    let simpThms : SimpTheorems ← Lean.Elab.Command.liftCoreM getSimpTheorems
    for n in used do
      let s := n.toString
      if isLocal n then
        if s.endsWith "Prog" && s != ownProg.getString &&
            !s.startsWith "_x5f_" && !s.startsWith "_" then
          let eff := (s.dropEnd 4).toString ++ "_effect"
          if !(used ++ segUsed).any (fun u =>
              (effectBase u.toString) == some eff) then
            sealedProg := sealedProg.push s
        match effectBase s with
        | some base =>
          -- Verified-rewrite effects (rewrites.ff prelude) are
          -- trusted-base composition, not non-direct leakage.
          if base != ownEffect && !directSet.contains base &&
              !base.startsWith "_x5frw__" then
            nonDirect := nonDirect.push s
        | none => pure ()
        -- Model definitions and their equation lemmas: a sidecar
        -- (or local @lean) definition referenced beyond the
        -- statement, or an equation lemma of one. `Prog`/`lit`
        -- generated defs are classified above / exempt.
        let isEqLemma := s.contains ".eq_" || s.endsWith "_unfold"
        match env.find? n with
        | some nci =>
          -- Own-model exemption: a model named after the word
          -- (nexpCalc/nexpM for nexp) in its defining proof.
          if !s.startsWith (ownProg.getString.dropEnd 4).toString &&
              (isEqLemma || ((match nci with | .defnInfo _ => true | _ => false) && !s.endsWith "Prog" &&
              !(s.startsWith "lit" &&
                (s.drop 3).all Char.isDigit) &&
              !stmt.contains n)) then
            modelRefs := modelRefs.push s
        | none => pure ()
      if !s.startsWith "Fbm." &&
          (effectBase s).isNone &&
          simpThms.isLemma (.decl n) then
        simpUsed := simpUsed.push s
    -- Per-segment traversals: a sealed `Prog` named in segment
    -- S's proof body without S applying its effect is debt,
    -- even when a different segment composes the same callee
    -- (which exempts only the final body's composition
    -- equation naming it). One item per `Prog` per theorem,
    -- matching the final-body counting unit.
    for segConsts in segUsedList do
      for n in segConsts do
        let s := n.toString
        if isLocal n && s.endsWith "Prog" &&
            s != ownProg.getString &&
            !s.startsWith "_x5f_" && !s.startsWith "_" &&
            !sealedProg.contains s then
          let eff := (s.dropEnd 4).toString ++ "_effect"
          if !segConsts.any (fun u =>
              (effectBase u.toString) == some eff) then
            sealedProg := sealedProg.push s
    let join (a : Array String) : String :=
      String.intercalate "," a.toList
    logInfo m!"FBM_AUDIT\t{thm.getId}\t{word.getString}\tproven\t{join sealedProg}\t{join nonDirect}\t{join modelRefs}\t{join simpUsed}"

end

namespace Fbm

/-- Determinism of a single binary `Spec` step on `[a, b]` (top-first)
    from interpreter determinism and `execQ_ok_mono`. -/
private theorem spec_bin_unique {qb : List Tok} {defs : Defs} {a b c1 c2 : Int}
    (h1 : Spec qb
      (fun st qu _ _ acts d => st = a :: b :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [c1] ∧ q' = [] ∧ acts' = [] ∧ d' = defs))
    (h2 : Spec qb
      (fun st qu _ _ acts d => st = a :: b :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [c2] ∧ q' = [] ∧ acts' = [] ∧ d' = defs)) :
    c1 = c2 := by
  obtain ⟨f1, s1, q1, acts1, d1, ⟨hs1, hq1, ha1, _⟩, he1⟩ :=
    h1 [] [] [] [] [] defs [a, b] [] ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, acts2, d2, ⟨hs2, hq2, ha2, _⟩, he2⟩ :=
    h2 [] [] [] [] [] defs [a, b] [] ⟨rfl, rfl, rfl, rfl⟩
  subst hs1; subst hq1; subst ha1; subst hs2; subst hq2; subst ha2
  have hm1 := he1 [] []
  have hm2 := he2 [] []
  simp only [List.append_nil] at hm1 hm2
  have m1 := execQ_ok_mono (Nat.le_max_left f1 f2) qb [a, b] [] [] [] [] defs [c1] [] [] d1 hm1
  have m2 := execQ_ok_mono (Nat.le_max_right f1 f2) qb [a, b] [] [] [] [] defs [c2] [] [] d2 hm2
  rw [m1] at m2
  injection m2 with h_out _
  injection h_out with h_st _
  injection h_st

/-- Determinism of a single unary `Spec` step on `[a]`. -/
private theorem spec_unary_unique {qb : List Tok} {defs : Defs} {a c1 c2 : Int}
    (h1 : Spec qb
      (fun st qu _ _ acts d => st = [a] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [c1] ∧ q' = [] ∧ acts' = [] ∧ d' = defs))
    (h2 : Spec qb
      (fun st qu _ _ acts d => st = [a] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [c2] ∧ q' = [] ∧ acts' = [] ∧ d' = defs)) :
    c1 = c2 := by
  obtain ⟨f1, s1, q1, acts1, d1, ⟨hs1, hq1, ha1, _⟩, he1⟩ :=
    h1 [] [] [] [] [] defs [a] [] ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, acts2, d2, ⟨hs2, hq2, ha2, _⟩, he2⟩ :=
    h2 [] [] [] [] [] defs [a] [] ⟨rfl, rfl, rfl, rfl⟩
  subst hs1; subst hq1; subst ha1; subst hs2; subst hq2; subst ha2
  have hm1 := he1 [] []
  have hm2 := he2 [] []
  simp only [List.append_nil] at hm1 hm2
  have m1 := execQ_ok_mono (Nat.le_max_left f1 f2) qb [a] [] [] [] [] defs [c1] [] [] d1 hm1
  have m2 := execQ_ok_mono (Nat.le_max_right f1 f2) qb [a] [] [] [] [] defs [c2] [] [] d2 hm2
  rw [m1] at m2
  injection m2 with h_out _
  injection h_out with h_st _
  injection h_st

/-- Relational elementwise map (`map`) over a top-first `Stack`:
    each element `x` maps via unary `Spec qb` to `b`, order preserved. -/
inductive mapSpec (qb : List Tok) (defs : Defs) : List Int → List Int → Prop where
  | nil : mapSpec qb defs [] []
  | cons (x b : Int) (xs ys : List Int) :
      Spec qb
        (fun st qu _ _ acts d => st = [x] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [b] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      mapSpec qb defs xs ys →
      mapSpec qb defs (x :: xs) (b :: ys)

/-- Relational selective filter (`filter`) over a top-first `Stack`:
    element `x` is kept exactly when the predicate body's flag is
    nonzero; order preserved, output a subsequence. -/
inductive filterSpec (qb : List Tok) (defs : Defs) : List Int → List Int → Prop where
  | nil : filterSpec qb defs [] []
  | keep (x b : Int) (xs ys : List Int) :
      b ≠ 0 →
      Spec qb
        (fun st qu _ _ acts d => st = [x] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [b] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      filterSpec qb defs xs ys →
      filterSpec qb defs (x :: xs) (x :: ys)
  | drop (x : Int) (xs ys : List Int) :
      Spec qb
        (fun st qu _ _ acts d => st = [x] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [0] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      filterSpec qb defs xs ys →
      filterSpec qb defs (x :: xs) ys

theorem mapSpec_unique {qb : List Tok} {defs : Defs} {xs ys1 ys2 : List Int}
    (h1 : mapSpec qb defs xs ys1) (h2 : mapSpec qb defs xs ys2) : ys1 = ys2 := by
  induction h1 generalizing ys2 with
  | nil => cases h2; rfl
  | cons x b xs ys hstep _ ih =>
    cases h2 with
    | cons _ b2 _ ys2 hstep2 hrec2 =>
      have hb : b = b2 := spec_unary_unique hstep hstep2
      subst hb
      rw [ih hrec2]

theorem filterSpec_unique {qb : List Tok} {defs : Defs} {xs ys1 ys2 : List Int}
    (h1 : filterSpec qb defs xs ys1) (h2 : filterSpec qb defs xs ys2) : ys1 = ys2 := by
  induction h1 generalizing ys2 with
  | nil => cases h2; rfl
  | keep x b xs ys hb hstep _ ih =>
    cases h2 with
    | keep _ b2 _ ys2 _ hstep2 hrec2 => rw [ih hrec2]
    | drop _ _ ys2 hstep2 _ =>
      have : b = 0 := spec_unary_unique hstep hstep2
      exact absurd this hb
  | drop x xs ys hstep _ ih =>
    cases h2 with
    | keep _ b2 _ ys2 hb2 hstep2 _ =>
      have : (0 : Int) = b2 := spec_unary_unique hstep hstep2
      exact absurd this.symm hb2
    | drop _ _ ys2 _ hrec2 => exact ih hrec2

/-- Noncomputable term wrapper for `mapSpec` via `Classical.choice`;
    `[]` when no witness exists (predicate body not unary-total). -/
noncomputable def mapFn (qb : List Tok) (defs : Defs) (xs : List Int) : List Int :=
  letI := Classical.propDecidable
  if h : ∃ ys, mapSpec qb defs xs ys then Classical.choose h else []

/-- Noncomputable term wrapper for `filterSpec` via `Classical.choice`. -/
noncomputable def filterFn (qb : List Tok) (defs : Defs) (xs : List Int) : List Int :=
  letI := Classical.propDecidable
  if h : ∃ ys, filterSpec qb defs xs ys then Classical.choose h else []

theorem mapFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs ys : List Int}
    (h : mapSpec qb defs xs ys) : mapFn qb defs xs = ys := by
  classical
  simp only [mapFn]
  split
  · rename_i hex
    exact mapSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨ys, h⟩ hnex

theorem filterFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs ys : List Int}
    (h : filterSpec qb defs xs ys) : filterFn qb defs xs = ys := by
  classical
  simp only [filterFn]
  split
  · rename_i hex
    exact filterSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨ys, h⟩ hnex

/-- Bottom element of a top-first stack (`head!`/`first` model):
    the last list element, `0` on empty (callers require nonempty). -/
def seqHead : List Int → Int
  | [] => 0
  | [x] => x
  | _ :: xs => seqHead xs

/-- Stack without its bottom element (`tail!`/`tail` model):
    `dropLast` on a top-first stack. -/
def seqTail : List Int → List Int
  | [] => []
  | [_] => []
  | x :: xs => x :: seqTail xs

theorem seqHead_append_singleton (T : List Int) (H : Int) :
    seqHead (T ++ [H]) = H := by
  induction T with
  | nil => rfl
  | cons x xs ih =>
    cases xs with
    | nil => rfl
    | cons y ys => exact ih

theorem seqTail_append_singleton (T : List Int) (H : Int) :
    seqTail (T ++ [H]) = T := by
  induction T with
  | nil => rfl
  | cons x xs ih =>
    cases xs with
    | nil => rfl
    | cons y ys =>
      show x :: seqTail ((y :: ys) ++ [H]) = x :: y :: ys
      rw [ih]

/-- Relational unseeded right fold (`reduce!`, `reduce_r!`)
    over a top-first `Stack`: reduces top two elements `[x, y]` via `Spec qb`
    and continues on `xy :: rest`. Empty list has no witness (`False`). -/
inductive reduceSpec (qb : List Tok) (defs : Defs) : List Int → Int → Prop where
  | single (x : Int) : reduceSpec qb defs [x] x
  | step (x y xy : Int) (rest : List Int) (c : Int) :
      Spec qb
        (fun st qu _ _ acts d => st = x :: y :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [xy] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      reduceSpec qb defs (xy :: rest) c →
      reduceSpec qb defs (x :: y :: rest) c

/-- Relational unseeded left fold (`reduce_l!`) over a top-first
    `Stack`: reduces the deeper tail `y :: rest` to `acc`, then combines `[x, acc]`
    via `Spec qb`. Empty list has no witness (`False`). -/
inductive reduceLSpec (qb : List Tok) (defs : Defs) : List Int → Int → Prop where
  | single (x : Int) : reduceLSpec qb defs [x] x
  | step (x y : Int) (rest : List Int) (acc c : Int) :
      reduceLSpec qb defs (y :: rest) acc →
      Spec qb
        (fun st qu _ _ acts d => st = x :: acc :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [c] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      reduceLSpec qb defs (x :: y :: rest) c

/-- Relational seeded left fold (`foldl!`, `foldl`) over a top-first `Stack`
    from starting value `z` at the bottom: `[] → z`; `x :: xs → Spec qb <[x, acc] ↦ [c]>`. -/
inductive foldlSpec (qb : List Tok) (defs : Defs) : List Int → Int → Int → Prop where
  | nil (z : Int) : foldlSpec qb defs [] z z
  | cons (x : Int) (xs : List Int) (z acc c : Int) :
      foldlSpec qb defs xs z acc →
      Spec qb
        (fun st qu _ _ acts d => st = x :: acc :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [c] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) →
      foldlSpec qb defs (x :: xs) z c

/-- Relational seeded right fold (`foldr!`, `foldr`) matching `pushtop reduce_r!`:
    `[] → z`; non-empty `xs → reduceSpec qb defs (xs ++ [z]) c`. -/
def foldrSpec (qb : List Tok) (defs : Defs) (xs : List Int) (z c : Int) : Prop :=
  match xs with
  | [] => c = z
  | _ :: _ => reduceSpec qb defs (xs ++ [z]) c

theorem reduceSpec_nil_false {qb : List Tok} {defs : Defs} {c : Int} :
    ¬ reduceSpec qb defs [] c := by
  intro h; cases h

theorem reduceLSpec_nil_false {qb : List Tok} {defs : Defs} {c : Int} :
    ¬ reduceLSpec qb defs [] c := by
  intro h; cases h

private theorem reduceSpec_unique_len {qb : List Tok} {defs : Defs} :
    ∀ (n : Nat) (xs : List Int) (c1 c2 : Int),
      xs.length = n →
      reduceSpec qb defs xs c1 →
      reduceSpec qb defs xs c2 →
      c1 = c2 := by
  intro n
  induction n using Nat.strongRecOn with
  | ind n ih =>
    intro xs c1 c2 hlen h1 h2
    cases h1 with
    | single x =>
      cases h2
      rfl
    | step x y xy1 rest c1 hstep1 hrec1 =>
      cases h2 with
      | step _ _ xy2 _ _ hstep2 hrec2 =>
        have hxy : xy1 = xy2 := spec_bin_unique hstep1 hstep2
        subst hxy
        have hlt : (xy1 :: rest).length < n := by
          rw [← hlen]; simp
        exact ih (xy1 :: rest).length hlt (xy1 :: rest) c1 c2 rfl hrec1 hrec2

theorem reduceSpec_unique {qb : List Tok} {defs : Defs} {xs : List Int} {c1 c2 : Int}
    (h1 : reduceSpec qb defs xs c1) (h2 : reduceSpec qb defs xs c2) : c1 = c2 :=
  reduceSpec_unique_len xs.length xs c1 c2 rfl h1 h2

theorem reduceLSpec_unique {qb : List Tok} {defs : Defs} {xs : List Int} {c1 c2 : Int}
    (h1 : reduceLSpec qb defs xs c1) (h2 : reduceLSpec qb defs xs c2) : c1 = c2 := by
  induction h1 generalizing c2 with
  | single x =>
    cases h2
    rfl
  | step x y rest acc1 c1 hrec1 hstep1 ih =>
    cases h2 with
    | step _ _ _ acc2 _ hrec2 hstep2 =>
      have hacc : acc1 = acc2 := ih hrec2
      subst hacc
      exact spec_bin_unique hstep1 hstep2

theorem foldlSpec_unique {qb : List Tok} {defs : Defs} {xs : List Int} {z c1 c2 : Int}
    (h1 : foldlSpec qb defs xs z c1) (h2 : foldlSpec qb defs xs z c2) : c1 = c2 := by
  induction h1 generalizing c2 with
  | nil z =>
    cases h2
    rfl
  | cons x xs z acc1 c1 hrec1 hstep1 ih =>
    cases h2 with
    | cons _ _ _ acc2 _ hrec2 hstep2 =>
      have hacc : acc1 = acc2 := ih hrec2
      subst hacc
      exact spec_bin_unique hstep1 hstep2

theorem foldrSpec_unique {qb : List Tok} {defs : Defs} {xs : List Int} {z c1 c2 : Int}
    (h1 : foldrSpec qb defs xs z c1) (h2 : foldrSpec qb defs xs z c2) : c1 = c2 := by
  cases xs with
  | nil =>
    simp only [foldrSpec] at h1 h2
    exact h1.trans h2.symm
  | cons x xs' =>
    simp only [foldrSpec] at h1 h2
    exact reduceSpec_unique h1 h2

/-- Noncomputable term wrapper for `reduceSpec` via `Classical.choice`. -/
noncomputable def reduceFn (qb : List Tok) (defs : Defs) (xs : List Int) : Int :=
  letI := Classical.propDecidable
  if h : ∃ c, reduceSpec qb defs xs c then Classical.choose h else 0

/-- Noncomputable term wrapper for `reduceLSpec` via `Classical.choice`. -/
noncomputable def reduceLFn (qb : List Tok) (defs : Defs) (xs : List Int) : Int :=
  letI := Classical.propDecidable
  if h : ∃ c, reduceLSpec qb defs xs c then Classical.choose h else 0

/-- Noncomputable term wrapper for `foldlSpec` via `Classical.choice`. -/
noncomputable def foldlFn (qb : List Tok) (defs : Defs) (xs : List Int) (z : Int) : Int :=
  letI := Classical.propDecidable
  if h : ∃ c, foldlSpec qb defs xs z c then Classical.choose h else 0

/-- Noncomputable term wrapper for `foldrSpec` via `Classical.choice`. -/
noncomputable def foldrFn (qb : List Tok) (defs : Defs) (xs : List Int) (z : Int) : Int :=
  letI := Classical.propDecidable
  if h : ∃ c, foldrSpec qb defs xs z c then Classical.choose h else 0

theorem reduceFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs : List Int} {c : Int}
    (h : reduceSpec qb defs xs c) : reduceFn qb defs xs = c := by
  classical
  simp only [reduceFn]
  split
  · rename_i hex
    exact reduceSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨c, h⟩ hnex

theorem reduceLFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs : List Int} {c : Int}
    (h : reduceLSpec qb defs xs c) : reduceLFn qb defs xs = c := by
  classical
  simp only [reduceLFn]
  split
  · rename_i hex
    exact reduceLSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨c, h⟩ hnex

theorem foldlFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs : List Int} {z c : Int}
    (h : foldlSpec qb defs xs z c) : foldlFn qb defs xs z = c := by
  classical
  simp only [foldlFn]
  split
  · rename_i hex
    exact foldlSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨c, h⟩ hnex

theorem foldrFn_eq_of_spec {qb : List Tok} {defs : Defs} {xs : List Int} {z c : Int}
    (h : foldrSpec qb defs xs z c) : foldrFn qb defs xs z = c := by
  classical
  simp only [foldrFn]
  split
  · rename_i hex
    exact foldrSpec_unique (Classical.choose_spec hex) h
  · rename_i hnex
    exact absurd ⟨c, h⟩ hnex

theorem reduceFn_singleton (qb : List Tok) (defs : Defs) (x : Int) :
    reduceFn qb defs [x] = x :=
  reduceFn_eq_of_spec (reduceSpec.single x)

theorem reduceLFn_singleton (qb : List Tok) (defs : Defs) (x : Int) :
    reduceLFn qb defs [x] = x :=
  reduceLFn_eq_of_spec (reduceLSpec.single x)

theorem foldlFn_nil (qb : List Tok) (defs : Defs) (z : Int) :
    foldlFn qb defs [] z = z :=
  foldlFn_eq_of_spec (foldlSpec.nil z)

theorem foldrFn_nil (qb : List Tok) (defs : Defs) (z : Int) :
    foldrFn qb defs [] z = z :=
  foldrFn_eq_of_spec (by simp [foldrSpec])

end Fbm

