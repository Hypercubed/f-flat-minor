import Fbm.Prover
import Fbm.Arith
open scoped Fbm

theorem fold_body_det {B_body : List Tok} {defs : Defs} {A w C C0 : Int} {ws' q : Stack}
    (h1 : Spec B_body
      (fun st qu _ _ acts d => st = A :: w :: ws' ∧ qu = q ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = C :: ws' ∧ q' = q ∧ acts' = [] ∧ d' = defs))
    (h2 : Spec B_body
      (fun st qu _ _ acts d => st = A :: w :: [] ∧ qu = q ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = C0 :: [] ∧ q' = q ∧ acts' = [] ∧ d' = defs)) :
    C = C0 := by
  obtain ⟨f1, s1, q1, a1, dextra, ⟨hs1, hq1, ha1, hdextra⟩, he1⟩ :=
    h1 [] [] [] [] [] defs (A :: w :: ws') q ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, a2, d2, ⟨hs2, hq2, ha2, hd2⟩, he2⟩ :=
    h2 ws' [] [] [] [] defs (A :: w :: []) q ⟨rfl, rfl, rfl, rfl⟩
  have he1' := he1 [] []
  have he2' := he2 [] []
  simp only [List.append_nil, List.nil_append, List.cons_append] at he1' he2'
  rw [hs1, hq1, ha1, hdextra] at he1'
  rw [hs2, hq2, ha2, hd2] at he2'
  have hm1 := execQ_ok_mono (Nat.le_max_left f1 f2) B_body (A :: w :: ws') q [] [] [] defs (C :: ws') q [] defs he1'
  have hm2 := execQ_ok_mono (Nat.le_max_right f1 f2) B_body (A :: w :: ws') q [] [] [] defs (C0 :: ws') q [] defs he2'
  rw [hm1] at hm2
  injection hm2 with hout _
  injection hout with hst _
  injection hst


theorem fold_body_det2 {B_body : List Tok} {defs : Defs} {A w Cq Ce : Int} {q : Stack}
    (hq : Spec B_body
      (fun st qu _ _ acts d => st = A :: w :: [] ∧ qu = q ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Cq :: [] ∧ q' = q ∧ acts' = [] ∧ d' = defs))
    (he : Spec B_body
      (fun st qu _ _ acts d => st = A :: w :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Ce :: [] ∧ q' = [] ∧ acts' = [] ∧ d' = defs)) :
    Cq = Ce := by
  obtain ⟨f1, s1, q1, a1, dextra, ⟨hs1, hq1, ha1, hdextra⟩, he1⟩ :=
    hq [] [] [] [] [] defs (A :: w :: []) q ⟨rfl, rfl, rfl, rfl⟩
  obtain ⟨f2, s2, q2, a2, d2, ⟨hs2, hq2, ha2, hd2⟩, he2⟩ :=
    he [] q [] [] [] defs (A :: w :: []) [] ⟨rfl, rfl, rfl, rfl⟩
  have he1' := he1 [] []
  have he2' := he2 [] []
  simp only [List.append_nil, List.nil_append, List.cons_append] at he1' he2'
  rw [hs1, hq1, ha1, hdextra] at he1'
  rw [hs2, hq2, ha2, hd2] at he2'
  have hm1 := execQ_ok_mono (Nat.le_max_left f1 f2) B_body (A :: w :: []) q [] [] [] defs (Cq :: []) q [] defs he1'
  have hm2 := execQ_ok_mono (Nat.le_max_right f1 f2) B_body (A :: w :: []) q [] [] [] defs (Ce :: []) q [] defs he2'
  rw [hm1] at hm2
  injection hm2 with hout _
  injection hout with hst _
  injection hst



/-- System dispatch: op code 0 is nop by dispatch (`sysCore? 0 = some .nop`),
    so `Tok.call 0` runs as an identity and never reads the defs table
    (`lookup defs 0 = none` once user codes start at 256). -/
theorem call0_spec {R qq : Stack} {acts : List IOAction} {defs : Defs} :
    Spec [Tok.call 0]
    (fun s q _ _ acts' defs' => s = R ∧ q = qq ∧ acts' = acts ∧ defs' = defs)
    (fun s' q' acts' d' => s' = R ∧ q' = qq ∧ acts' = acts ∧ d' = defs) := by
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  rw [hs, hq, ha, hd]
  refine ⟨1, R, qq, acts, defs, ⟨rfl, rfl, rfl, rfl⟩, ?_⟩
  intro inp1 orc1
  have hsc : sysCont 0 (R ++ Rr) (qq ++ qq2) inp1 orc1 acts defs =
      some ([], R ++ Rr, qq ++ qq2, inp1, orc1, acts, ⟨defs, ⟨[], by simp⟩⟩) := by
    unfold sysCont; simp [sysCore?, step]
  simp only [execQ, hsc]
  simp [execQ]

theorem call0_head {rest : List Tok} {S qq : Stack} {acts : List IOAction}
    {defs' : Defs} {post}
    (hrest : Spec rest
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post) :
    Spec ([Tok.call 0] ++ rest)
      (fun s q _ _ a d => s = S ∧ q = qq ∧ a = acts ∧ d = defs') post :=
  Spec.seq (call0_spec (R := S) (qq := qq) (acts := acts) (defs := defs')) hrest

macro "reduce_proof" : tactic => `(tactic| fbm_unscoped (
  trace_state
  have key2 : ∀ (ws : Stack) (N A : Int) (qq0 : Stack), 0 <= N -> N.toNat = List.length ws ->
    SpecExact ([Tok.dup] ++ [Tok.push _x5floop_lit1] ++ [Tok.cond])
      (fun s q _ _ acts d => s = N :: QB :: A :: ws ∧ q = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = 0 :: QB :: ((Fbm.reduceFn B_body defs (A :: ws)) :: []) ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs ∧ Fbm.reduceSpec B_body defs (A :: ws) (Fbm.reduceFn B_body defs (A :: ws))) := by
    intro ws
    induction ws with
    | nil =>
      intro N A qq0 hnn hlen
      have hN0 : N = 0 := by
        have hc0 : (N.toNat : Int) = N := Int.toNat_of_nonneg hnn
        simp only [List.length_nil] at hlen
        rw [hlen] at hc0
        omega
      subst hN0
      refine SpecExact.dup_head (A := 0) ?_
      refine SpecExact.push_head (n := _x5floop_lit1) ?_
      refine SpecExact.cond_zero_head (qv := _x5floop_lit1) (F := 0) (by omega) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      have hA : Fbm.reduceFn B_body defs (A :: []) = A := Fbm.reduceFn_singleton B_body defs A
      rw [hA]
      exact ⟨hs, hq, ha, hd, Fbm.reduceSpec.single A⟩
    | cons w ws' ih =>
      intro N A qq0 hnn hlen
      have hlen1 : N.toNat = ws'.length + 1 := by simpa [List.length_cons] using hlen
      have hc : (N.toNat : Int) = N := Int.toNat_of_nonneg hnn
      rw [hlen1] at hc
      have hcast : ((ws'.length + 1 : Nat) : Int) = (ws'.length : Int) + 1 := by push_cast; ring
      have hnn2 : (0 : Int) <= (ws'.length : Int) := by exact_mod_cast Nat.zero_le ws'.length
      have hNval : N = (ws'.length : Int) + 1 := hc.symm.trans hcast
      have hNpos : N ≠ 0 := by omega
      have hNsub : 0 <= N - 1 := by omega
      have hlen' : (N - 1).toNat = List.length ws' := by
        rw [Int.pred_toNat N, hlen1]
        simp
      obtain ⟨C, hC⟩ := hbodyB w A ws' (QB :: (N - 1) :: qq0)
      obtain ⟨C0q, hC0q⟩ := hbodyB w A [] (QB :: (N - 1) :: qq0)
      obtain ⟨C0e, hC0e⟩ := hbodyB w A [] []
      have hCe : C = C0e := (fold_body_det hC hC0q).trans (fold_body_det2 hC0q hC0e)
      rw [hCe] at hC
      have hCex : SpecExact B_body
        (fun s q _ _ acts d => s = A :: w :: ws' ∧ q = QB :: (N - 1) :: qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = C0e :: ws' ∧ q' = QB :: (N - 1) :: qq0 ∧ acts' = [] ∧ d' = defs) := Spec.toExact hC
      have hlit0 : SpecExact ([Tok.dup] ++ [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull])
        (fun s q _ _ acts d => s = QB :: A :: w :: ws' ∧ q = (N - 1) :: qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = QB :: C0e :: ws' ∧ q' = (N - 1) :: qq0 ∧ acts' = [] ∧ d' = defs) := by
        refine SpecExact.dup_head (A := QB) ?_
        refine SpecExact.qpush_head (B := QB) ?_
        refine SpecExact.eval_head hlookupQB hCex ?_
        refine SpecExact.qpull_head (B := QB) (S := C0e :: ws') ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
      have hihW := ih (N - 1) C0e qq0 hNsub hlen'
      have hihP : SpecExact ([Tok.dup] ++ [Tok.push _x5floop_lit1] ++ [Tok.cond])
        (fun s q _ _ acts d => s = (N - 1) :: QB :: C0e :: ws' ∧ q = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = 0 :: QB :: ((Fbm.reduceFn B_body defs (C0e :: ws')) :: []) ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) :=
        SpecExact.conseq hihW (fun s q inp orc acts defs hpre => hpre)
          (fun s' q' acts' d' h => by obtain ⟨a,b,c,d,_⟩ := h; exact ⟨a,b,c,d⟩)
      have hwih : Fbm.reduceSpec B_body defs (C0e :: ws') (Fbm.reduceFn B_body defs (C0e :: ws')) := by
        have hh := hihW [] [] [] [] defs ((N - 1) :: QB :: C0e :: ws') qq0 ⟨rfl, rfl, rfl, rfl⟩
        obtain ⟨fuel, s1, q1, a1, dextra, ⟨hs, hq, ha, hd, hw1⟩, hu⟩ := hh
        exact hw1
      have hEq : Fbm.reduceFn B_body defs (A :: w :: ws') = Fbm.reduceFn B_body defs (C0e :: ws') :=
        Fbm.reduceFn_eq_of_spec (Fbm.reduceSpec.step (x := A) (y := w) (xy := C0e) (rest := ws') (c := Fbm.reduceFn B_body defs (C0e :: ws')) hC0e hwih)
      have hWout : Fbm.reduceSpec B_body defs (A :: w :: ws') (Fbm.reduceFn B_body defs (A :: w :: ws')) := by
        rw [hEq]
        exact Fbm.reduceSpec.step (x := A) (y := w) (xy := C0e) (rest := ws') (c := Fbm.reduceFn B_body defs (C0e :: ws')) hC0e hwih
      have hlit1 : SpecExact ([Tok.push 1] ++ [Tok.sub] ++ [Tok.push _x5floop_lit0] ++ [Tok.swap] ++ [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull] ++ [Tok.call self__x5floop])
        (fun s q _ _ acts d => s = N :: QB :: A :: w :: ws' ∧ q = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = 0 :: QB :: ((Fbm.reduceFn B_body defs (C0e :: ws')) :: []) ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
        refine SpecExact.push_head (n := 1) ?_
        refine SpecExact.sub_head (A := N) (B := 1) ?_
        refine SpecExact.push_head (n := _x5floop_lit0) ?_
        refine SpecExact.swap_head (X := N - 1) (Y := _x5floop_lit0) ?_
        refine SpecExact.qpush_head (B := N - 1) ?_
        refine SpecExact.eval_head hlookup_x5floopLit0 hlit0 ?_
        refine SpecExact.qpull_head (B := N - 1) (S := QB :: C0e :: ws') ?_
        refine SpecExact.call_head hself__x5floop hihP ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
      refine SpecExact.dup_head (A := N) ?_
      refine SpecExact.push_head (n := _x5floop_lit1) ?_
      refine SpecExact.cond_nonzero_head (qv := _x5floop_lit1) (F := N) (by omega : N ≠ 0) hlookup_x5floopLit1 hlit1 ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      have hs2 : s = 0 :: QB :: ((Fbm.reduceFn B_body defs (A :: w :: ws')) :: []) := by
        rw [hs, hEq]
      exact ⟨hs2, hq, ha, hd, hWout⟩
  cases E with
  | nil => exact absurd hw (by simp)
  | cons A ws =>
    have hlen2 : (QB :: A :: ws).length = ws.length + 2 := by simp
    have hlen3 : (A :: ws).length = ws.length + 1 := by simp
    have hw' : (1 : Int) <= ((ws.length : Nat) : Int) + 1 := by
      have := hw
      simp only [List.length_cons] at this
      exact_mod_cast this
    have hnn' : 0 <= ((↑(QB :: A :: ws).length : Int) - 2) := by
      have h4 : ((QB :: A :: ws).length : Int) = ((ws.length : Nat) : Int) + 2 := by exact_mod_cast hlen2
      omega
    have hlen' : (((↑(QB :: A :: ws).length : Int) - 2)).toNat = ws.length := by
      have h4 : ((QB :: A :: ws).length : Int) = ((ws.length : Nat) : Int) + 2 := by exact_mod_cast hlen2
      have h7 : ((↑(QB :: A :: ws).length : Int) - 2) = ((ws.length : Nat) : Int) := by omega
      rw [h7]
      simp
    have hkey2 := key2 ws ((↑(QB :: A :: ws).length : Int) - 2) A qq hnn' hlen'
    have hb : SpecExact (_x5floopProg _x5floop_lit0 _x5floop_lit1)
      (fun s q _ _ acts d => s = ((↑(QB :: A :: ws).length : Int) - 2) :: QB :: A :: ws ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [0, QB, Fbm.reduceFn B_body defs (A :: ws)] ∧ q' = qq ∧ acts' = [] ∧ d' = defs ∧ Fbm.reduceSpec B_body defs (A :: ws) (Fbm.reduceFn B_body defs (A :: ws))) := hkey2
    have hcall : SpecExact [Tok.call self__x5floop]
      (fun s q _ _ acts d => s = ((↑(QB :: A :: ws).length : Int) - 2) :: QB :: A :: ws ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [0, QB, Fbm.reduceFn B_body defs (A :: ws)] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      SpecExact.call hself__x5floop (SpecExact.conseq hb (fun s q inp orc acts defs hpre => hpre) (fun s' q' acts' d' h => by obtain ⟨a,b,c,d,_⟩ := h; exact ⟨a,b,c,d⟩))
    have hloop : SpecExact (loopProg self__x5floop)
      (fun s q _ _ acts d => s = ((↑(QB :: A :: ws).length : Int) - 2) :: QB :: A :: ws ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = QB :: (Fbm.reduceFn B_body defs (A :: ws)) :: [] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
      refine SpecExact.seq hcall ?_
      refine SpecExact.drop_head (A := 0) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨hs, hq, ha, hd⟩
    have htimes : SpecExact (timesProg self_loop)
      (fun s q _ _ acts d => s = ((↑(QB :: A :: ws).length : Int) - 2) :: QB :: A :: ws ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (A :: ws)] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
      refine SpecExact.seq (SpecExact.call hself_loop hloop) ?_
      refine SpecExact.drop_head (A := QB) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨hs, hq, ha, hd⟩
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 2) ?_
    refine SpecExact.sub_head (A := ↑(QB :: A :: ws).length) (B := 2) ?_
    refine SpecExact.call hself_times htimes
  fbm_verify
))

@[simp] theorem reduceFn_add_wit {defs : Defs} : ∀ (x : Int) (xs : Stack),
    Fbm.reduceSpec [Tok.add] defs (x :: xs) (List.sum (x :: xs)) := by
  intro x xs
  induction xs generalizing x with
  | nil =>
    have h1 : List.sum (x :: []) = x := by simp
    rw [h1]
    exact Fbm.reduceSpec.single x
  | cons w ws' ih =>
    have hstep : Spec [Tok.add]
      (fun st qu _ _ acts d => st = x :: w :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (w + x) :: [] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) :=
      Spec.add (A := w) (B := x) (R := []) (qq := []) (acts := []) (defs := defs)
    have hsum : List.sum (x :: w :: ws') = List.sum ((w + x) :: ws') := by
      simp [List.sum_cons]
      ring
    rw [hsum]
    refine Fbm.reduceSpec.step (x := x) (y := w) (xy := w + x) (rest := ws') (c := List.sum ((w + x) :: ws')) hstep ?_
    exact ih (w + x)

theorem reduceFn_add {defs : Defs} (x : Int) (xs : Stack) :
    Fbm.reduceFn [Tok.add] defs (x :: xs) = List.sum (x :: xs) :=
  Fbm.reduceFn_eq_of_spec (reduceFn_add_wit (defs := defs) x xs)

@[simp] theorem reduceFn_mul_wit {defs : Defs} : ∀ (x : Int) (xs : Stack),
    Fbm.reduceSpec [Tok.mul] defs (x :: xs) (List.prod (x :: xs)) := by
  intro x xs
  induction xs generalizing x with
  | nil =>
    have h1 : List.prod (x :: []) = x := by simp
    rw [h1]
    exact Fbm.reduceSpec.single x
  | cons w ws' ih =>
    have hstep : Spec [Tok.mul]
      (fun st qu _ _ acts d => st = x :: w :: [] ∧ qu = [] ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (w * x) :: [] ∧ q' = [] ∧ acts' = [] ∧ d' = defs) :=
      Spec.mul (A := w) (B := x) (R := []) (qq := []) (acts := []) (defs := defs)
    have hprod : List.prod (x :: w :: ws') = List.prod ((w * x) :: ws') := by
      simp [List.prod_cons]
      ring
    rw [hprod]
    refine Fbm.reduceSpec.step (x := x) (y := w) (xy := w * x) (rest := ws') (c := List.prod ((w * x) :: ws')) hstep ?_
    exact ih (w * x)

theorem reduceFn_mul {defs : Defs} (x : Int) (xs : Stack) :
    Fbm.reduceFn [Tok.mul] defs (x :: xs) = List.prod (x :: xs) :=
  Fbm.reduceFn_eq_of_spec (reduceFn_mul_wit (defs := defs) x xs)

macro "reduce_r_proof2" : tactic => `(tactic| fbm_unscoped (
  have key : ∀ (m : Nat) (E : Stack), List.length E = m -> 2 <= m ->
    SpecExact (reduce__r_x21Prog lit0 lit1 lit2)
      (fun s q _ _ acts d => s = QB :: E ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs E] ∧ q' = qq ∧ acts' = [] ∧ d' = defs ∧ Fbm.reduceSpec B_body defs E (Fbm.reduceFn B_body defs E)) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro E hlen hm2
      by_cases h3 : ((↑(QB :: E).length : Int) > 3)
      · have hf2 : ((if (if ((↑(QB :: E).length : Int) > 3) then (1:Int) else 0) = 0 then (1:Int) else 0)) = 0 := by rw [if_pos h3]; simp
        refine SpecExact.depth_head ?_
        refine SpecExact.push_head (n := 3) ?_
        refine SpecExact.gt_head ?_
        refine SpecExact.push_head (n := 0) ?_
        refine SpecExact.eq_head ?_
        refine SpecExact.push_head (n := lit0) ?_
        refine SpecExact.push_head (n := lit1) ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.push_head (n := lit2) ?_
        refine SpecExact.cond_zero_head (qv := lit2) hf2 ?_
        refine SpecExact.drop_head (A := lit0) ?_
        cases E with
        | nil => exact absurd h3 (by norm_num)
        | cons x xs =>
          cases xs with
          | nil => exact absurd h3 (by norm_num)
          | cons w ws =>
            obtain ⟨C, hC⟩ := hbodyB w x ws (QB :: qq)
            obtain ⟨C0e, hC0e⟩ := hbodyB w x [] []
            obtain ⟨C0q, hC0q⟩ := hbodyB w x [] (QB :: qq)
            have hCe : C = C0e := ((fold_body_det hC hC0q).trans (fold_body_det2 hC0q hC0e))
            rw [hCe] at hC
            have hCex : SpecExact B_body
              (fun s q _ _ acts d => s = x :: w :: ws ∧ q = QB :: qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = C0e :: ws ∧ q' = QB :: qq ∧ acts' = [] ∧ d' = defs) := Spec.toExact hC
            have hlenb2 : (x :: w :: ws).length = m := hlen
            simp only [List.length_cons] at hlenb2
            have hdcons2 : (C0e :: ws).length = ws.length + 1 := by simp
            have hlt2 : (C0e :: ws).length < m := by omega
            have hge2 : 2 <= (C0e :: ws).length := by
              have h3n : (QB :: x :: w :: ws).length > 3 := by exact_mod_cast h3
              simp only [List.length_cons] at h3n
              omega
            have hihW := ih ((C0e :: ws).length) hlt2 (C0e :: ws) rfl hge2
            have hihP : SpecExact (reduce__r_x21Prog lit0 lit1 lit2)
              (fun s q _ _ acts d => s = QB :: (C0e :: ws) ∧ q = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (C0e :: ws)] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
              SpecExact.conseq hihW (fun s q inp orc acts defs hpre => hpre) (fun s' q' acts' d' h => by obtain ⟨a,b,c,d,_⟩ := h; exact ⟨a,b,c,d⟩)
            have hwih : Fbm.reduceSpec B_body defs (C0e :: ws) (Fbm.reduceFn B_body defs (C0e :: ws)) := by
              have hh := hihW [] [] [] [] defs (QB :: (C0e :: ws)) qq ⟨rfl, rfl, rfl, rfl⟩
              obtain ⟨fuel, s1, q1, a1, dextra, ⟨hs, hq, ha, hd, hw1⟩, hu⟩ := hh
              exact hw1
            have hih := hihP
            have hlit1body : SpecExact ([Tok.dup] ++ [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull] ++ [Tok.call self_reduce__r_x21])
              (fun s q _ _ acts d => s = QB :: x :: w :: ws ∧ q = qq ∧ acts = [] ∧ d = defs)
              (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (C0e :: ws)] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
              refine SpecExact.dup_head (A := QB) ?_
              refine SpecExact.qpush_head (B := QB) ?_
              refine SpecExact.eval_head hlookupQB hCex ?_
              refine SpecExact.qpull_head (B := QB) (S := C0e :: ws) ?_
              refine SpecExact.call_head hself_reduce__r_x21 hihP ?_
              apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd⟩ := hpre
              exact ⟨hs, hq, ha, hd⟩
            refine SpecExact.eval_head hlookupLit1 hlit1body ?_
            have hstep : Fbm.reduceSpec B_body defs (x :: w :: ws) (Fbm.reduceFn B_body defs (C0e :: ws)) :=
              Fbm.reduceSpec.step (x := x) (y := w) (xy := C0e) (rest := ws) (c := Fbm.reduceFn B_body defs (C0e :: ws)) hC0e hwih
            have hEq : Fbm.reduceFn B_body defs (x :: w :: ws) = Fbm.reduceFn B_body defs (C0e :: ws) :=
              Fbm.reduceFn_eq_of_spec hstep
            apply SpecExact.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd⟩ := hpre
            rw [hEq]
            exact ⟨hs, hq, ha, hd, hstep⟩
      · have hf1 : ((if (if ((↑(QB :: E).length : Int) > 3) then (1:Int) else 0) = 0 then (1:Int) else 0)) = 1 := by rw [if_neg h3]; simp
        have hf1ne : ((if (if ((↑(QB :: E).length : Int) > 3) then (1:Int) else 0) = 0 then (1:Int) else 0)) ≠ 0 := by rw [hf1]; norm_num
        refine SpecExact.depth_head ?_
        refine SpecExact.push_head (n := 3) ?_
        refine SpecExact.gt_head ?_
        refine SpecExact.push_head (n := 0) ?_
        refine SpecExact.eq_head ?_
        refine SpecExact.push_head (n := lit0) ?_
        refine SpecExact.push_head (n := lit1) ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.push_head (n := lit2) ?_
        have hE2 : List.length E = 2 := by
          have h1 : ((QB :: E).length : Int) <= 3 := by
            have := h3
            push_cast at this
            omega
          have h2 : ((QB :: E).length : Nat) = E.length + 1 := by simp
          omega
        refine SpecExact.cond_nonzero_head (qv := lit2) hf1ne hlookupLit2 (SpecExact.swap (X := lit1) (Y := lit0) (R := QB :: E) (qq := qq)) ?_
        refine SpecExact.drop_head (A := lit1) ?_
        cases E with
        | nil => exact absurd hE2 (by simp)
        | cons x xs =>
          cases xs with
          | nil => exact absurd hE2 (by simp)
          | cons y ys =>
            cases ys with
            | nil =>
              obtain ⟨C, hC⟩ := hbodyB y x [] qq
              obtain ⟨C0e, hC0e⟩ := hbodyB y x [] []
              obtain ⟨C0q, hC0q⟩ := hbodyB y x [] qq
              have hCe : C = C0e := ((fold_body_det hC hC0q).trans (fold_body_det2 hC0q hC0e))
              rw [hCe] at hC
              have hCex : SpecExact B_body
                (fun s q _ _ acts d => s = x :: y :: [] ∧ q = qq ∧ acts = [] ∧ d = defs)
                (fun s' q' acts' d' => s' = C0e :: [] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := Spec.toExact hC
              refine SpecExact.eval_head hlookupLit0 (SpecExact.eval hlookupQB hCex) ?_
              apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd⟩ := hpre
              have hstep : Fbm.reduceSpec B_body defs (x :: y :: []) C0e :=
                Fbm.reduceSpec.step (x := x) (y := y) (xy := C0e) (rest := []) (c := C0e) hC0e (Fbm.reduceSpec.single C0e)
              have hEq : Fbm.reduceFn B_body defs (x :: y :: []) = C0e := Fbm.reduceFn_eq_of_spec hstep
              rw [hEq]
              exact ⟨hs, hq, ha, hd, hstep⟩
            | cons z zs => exact absurd hE2 (by simp)
  have hk := key (List.length E) E rfl (by omega)
  exact SpecExact.conseq hk (fun s q inp orc acts defs hpre => hpre) (fun s' q' acts' d' h => by obtain ⟨a,b,c,d,_⟩ := h; exact ⟨a,b,c,d⟩)
))

theorem foldrFn_eq_reduce {qb : List Tok} {defs : Defs} {xs : Stack} {z : Int} :
    Fbm.foldrFn qb defs xs z = Fbm.reduceFn qb defs (xs ++ [z]) := by
  cases xs with
  | nil =>
    have h1 : Fbm.reduceFn qb defs ([] ++ [z]) = z := by
      simpa using Fbm.reduceFn_singleton qb defs z
    have h2 : Fbm.foldrFn qb defs [] z = z := by
      unfold Fbm.foldrFn
      split
      · rename_i h
        have hs := Classical.choose_spec h
        simp only [Fbm.foldrSpec] at hs
        exact hs
      · rename_i hnex
        exact absurd ⟨z, by simp [Fbm.foldrSpec]⟩ hnex
    rw [h1, h2]
  | cons x xs' =>
    unfold Fbm.foldrFn Fbm.reduceFn
    split
    · rename_i hf
      have wf := Classical.choose_spec hf
      simp only [Fbm.foldrSpec] at wf
      split
      · rename_i hr
        have wr := Classical.choose_spec hr
        have heq : Classical.choose hf = Classical.choose hr := Fbm.reduceSpec_unique wf wr
        rw [heq]
      · rename_i hnex
        exact absurd ⟨Classical.choose hf, wf⟩ hnex
    · rename_i hfnex
      split
      · rename_i hr
        have wr := Classical.choose_spec hr
        exact absurd ⟨Classical.choose hr, by simp only [Fbm.foldrSpec]; exact wr⟩ hfnex
      · rfl

theorem foldrFn_add {defs : Defs} (xs : Stack) (z : Int) :
    Fbm.foldrFn [Tok.add] defs xs z = List.sum xs + z := by
  rw [foldrFn_eq_reduce]
  cases xs with
  | nil =>
    simp only [List.nil_append]
    rw [Fbm.reduceFn_singleton]
    simp
  | cons x xs' =>
    have hred : Fbm.reduceFn [Tok.add] defs (x :: (xs' ++ [z])) =
        List.sum (x :: (xs' ++ [z])) :=
      reduceFn_add x (xs' ++ [z])
    rw [List.cons_append, hred]
    have hz : List.sum (xs' ++ [z]) = List.sum xs' + z := by
      simp [List.sum_append]
    simp only [List.sum_cons]
    rw [hz]
    ring

theorem foldrFn_mul {defs : Defs} (xs : Stack) (z : Int) :
    Fbm.foldrFn [Tok.mul] defs xs z = List.prod xs * z := by
  rw [foldrFn_eq_reduce]
  cases xs with
  | nil =>
    simp only [List.nil_append]
    rw [Fbm.reduceFn_singleton]
    simp
  | cons x xs' =>
    have hred : Fbm.reduceFn [Tok.mul] defs (x :: (xs' ++ [z])) =
        List.prod (x :: (xs' ++ [z])) :=
      reduceFn_mul x (xs' ++ [z])
    rw [List.cons_append, hred]
    have hz : List.prod (xs' ++ [z]) = List.prod xs' * z := by
      simp [List.prod_append]
    simp only [List.prod_cons]
    rw [hz]
    ring

theorem foldrFn_add_zero {defs : Defs} (xs : Stack) :
    Fbm.foldrFn [Tok.add] defs xs 0 = List.sum xs := by
  rw [foldrFn_add]
  simp

theorem foldrFn_mul_one {defs : Defs} (xs : Stack) :
    Fbm.foldrFn [Tok.mul] defs xs 1 = List.prod xs := by
  rw [foldrFn_mul]
  simp
macro "sum_proof" : tactic => `(tactic| fbm_unscoped (
  cases E with
  | nil => exact absurd hw (by simp)
  | cons x xs =>
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.call hself_reduce_x21 ?_
    have hcal := reduce_x21_effect defs lit0 (x :: xs) (by simp) qq self__x5floop self_loop self_reduce_x21 self_times _x5floop_lit0 _x5floop_lit1 [Tok.add] hself__x5floop hself_loop hself_reduce_x21 hself_times hlookup_x5floopLit0 hlookup_x5floopLit1 hlookupLit0 (fun A B R0 qq0 => ⟨A + B, Spec.add (R := R0) (qq := qq0)⟩)
    refine SpecExact.conseq hcal (fun s q inp orc acts defs hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨hs, hq, ha, hd⟩ := hpost
    rw [reduceFn_add x xs] at hs
    exact ⟨hs, hq, ha, hd⟩
))

macro "foldr_proof" : tactic => `(tactic| fbm_unscoped (
  have hlen : (Z :: QB :: E).length = E.length + 2 := by simp
  by_cases hE : E = []
  · subst hE
    have hf0 : (if ((Z :: QB :: [] : Stack).length : Int) > 2 then (1:Int) else 0) = 0 := by simp
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 2) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_zero_head (qv := lit2) hf0 ?_
    refine SpecExact.drop_head (A := lit0) ?_
    have hnip : SpecExact nipProg
      (fun s q _ _ acts d => s = Z :: QB :: [] ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Z :: [] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      Spec.toExact (nip_effect defs QB Z [] qq)
    refine SpecExact.eval_head hlookupLit1 hnip ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    have hz : Fbm.foldrFn B_body defs [] Z = Z := Fbm.foldrFn_nil B_body defs Z
    refine ⟨?_, hq, ha, hd⟩
    rw [hz]
    exact hs
  · obtain ⟨x, xs, hEx⟩ : ∃ x xs, E = x :: xs := by
      cases E with
      | nil => exact absurd rfl hE
      | cons a b => exact ⟨a, b, rfl⟩
    subst hEx
    have hF1 : ((if ((Z :: QB :: x :: xs).length : Int) > 2 then (1:Int) else 0)) = 1 := by
      have h2 : (Z :: QB :: x :: xs).length = xs.length + 3 := by simp
      simp [h2]
      omega
    have hF1ne : ((if ((Z :: QB :: x :: xs).length : Int) > 2 then (1:Int) else 0)) ≠ 0 := by rw [hF1]; norm_num
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 2) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_nonzero_head (qv := lit2) hF1ne hlookupLit2 (SpecExact.swap (X := lit1) (Y := lit0) (R := Z :: QB :: x :: xs) (qq := qq)) ?_
    refine SpecExact.drop_head (A := lit1) ?_
    have hreq : 2 <= ((x :: xs ++ [Z]).length : Int) := by simp; omega
    have hreduce : SpecExact (reduce__r_x21Prog reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2)
      (fun s q _ _ acts d => s = QB :: (x :: xs ++ [Z]) ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      reduce__r_x21_effect defs QB (x :: xs ++ [Z]) hreq qq self_reduce__r_x21 reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2 B_body hself_reduce__r_x21 hlookupreduce__r_x21Lit0 hlookupreduce__r_x21Lit1 hlookupreduce__r_x21Lit2 hlookupQB hbodyB
    have hpushtop : SpecExact (pushtopProg pushtop_lit0 pushtop_lit1)
      (fun s q _ _ acts d => s = Z :: QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (QB :: x :: xs) ++ [Z] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      pushtop_effect defs Z (QB :: x :: xs) qq self_pushtop pushtop_lit0 pushtop_lit1 hself_pushtop hlookuppushtopLit0 hlookuppushtopLit1
    have hmid : SpecExact [Tok.call self_reduce__r_x21]
      (fun s q _ _ acts d => s = QB :: (x :: xs ++ [Z]) ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      SpecExact.call hself_reduce__r_x21 hreduce
    have hbody0 : SpecExact ([Tok.call self_pushtop] ++ [Tok.call self_reduce__r_x21])
      (fun s q _ _ acts d => s = Z :: QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
      refine SpecExact.call_head hself_pushtop hpushtop ?_
      refine SpecExact.conseq hmid (fun s q inp orc acts defs hpre => hpre) (fun s' q' acts' d' h => h)
    refine SpecExact.eval_head hlookupLit0 hbody0 ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    have hbr : Fbm.foldrFn B_body defs (x :: xs) Z = Fbm.reduceFn B_body defs (x :: xs ++ [Z]) := foldrFn_eq_reduce (qb := B_body) (defs := defs) (xs := x :: xs) (z := Z)
    refine ⟨?_, hq, ha, hd⟩
    rw [hbr]
    exact hs
))

macro "product_x21_proof" : tactic => `(tactic| fbm_unscoped (
  have hcal := foldr_x21_effect defs lit0 1 E qq self_foldr_x21 self_pushtop self_reduce__r_x21 foldr_x21_lit0 foldr_x21_lit1 foldr_x21_lit2 pushtop_lit0 pushtop_lit1 reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2 [Tok.mul] hself_foldr_x21 hself_pushtop hself_reduce__r_x21 hlookupfoldr_x21Lit0 hlookupfoldr_x21Lit1 hlookupfoldr_x21Lit2 hlookuppushtopLit0 hlookuppushtopLit1 hlookupreduce__r_x21Lit0 hlookupreduce__r_x21Lit1 hlookupreduce__r_x21Lit2 hlookupLit0 (fun A B R0 qq0 => ⟨A * B, Spec.mul (R := R0) (qq := qq0)⟩)
  refine SpecExact.push_head (n := lit0) ?_
  refine SpecExact.push_head (n := 1) ?_
  refine SpecExact.call_head hself_foldr_x21 hcal ?_
  apply SpecExact.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨?_, hq, ha, hd⟩
  rw [foldrFn_mul_one] at hs
  exact hs
))

macro "sum_foldr_head_proof" : tactic => `(tactic| fbm_unscoped (
  have hcal := foldr_effect defs QB 0 lit0 rest qq self__x5floop self_foldr self_foldr_x21 self_in self_loop self_pushtop self_reduce__r_x21 self_stack self_times foldr_lit0 foldr_lit1 foldr_lit2 _x5floop_lit0 _x5floop_lit1 foldr_x21_lit0 foldr_x21_lit1 foldr_x21_lit2 in_lit0 in_lit1 pushtop_lit0 pushtop_lit1 reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2 stack_lit0 A B_body [Tok.add] hself__x5floop hself_foldr hself_foldr_x21 hself_in hself_loop hself_pushtop hself_reduce__r_x21 hself_stack hself_times hlookupfoldrLit0 hlookupfoldrLit1 hlookupfoldrLit2 hlookup_x5floopLit0 hlookup_x5floopLit1 hlookupfoldr_x21Lit0 hlookupfoldr_x21Lit1 hlookupfoldr_x21Lit2 hlookupinLit0 hlookupinLit1 hlookuppushtopLit0 hlookuppushtopLit1 hlookupreduce__r_x21Lit0 hlookupreduce__r_x21Lit1 hlookupreduce__r_x21Lit2 hlookupstackLit0 hlookupQB hlookupLit0 hbodyB (fun A B R0 qq0 => ⟨A + B, Spec.add (R := R0) (qq := qq0)⟩)
  refine Spec.push_head (n := 0) ?_
  refine Spec.push_head (n := lit0) ?_
  refine Spec.call_head_ext hself_foldr hcal ?_
  intro extra
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨?_, hq, ha, ⟨extra, hd⟩⟩
  rw [foldrFn_add_zero] at hs
  exact hs
))
macro "product_head_proof" : tactic => `(tactic| fbm_unscoped (
  have hcal := foldr_effect defs QB 1 lit0 rest qq self__x5floop self_foldr self_foldr_x21 self_in self_loop self_pushtop self_reduce__r_x21 self_stack self_times foldr_lit0 foldr_lit1 foldr_lit2 _x5floop_lit0 _x5floop_lit1 foldr_x21_lit0 foldr_x21_lit1 foldr_x21_lit2 in_lit0 in_lit1 pushtop_lit0 pushtop_lit1 reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2 stack_lit0 A B_body [Tok.mul] hself__x5floop hself_foldr hself_foldr_x21 hself_in hself_loop hself_pushtop hself_reduce__r_x21 hself_stack hself_times hlookupfoldrLit0 hlookupfoldrLit1 hlookupfoldrLit2 hlookup_x5floopLit0 hlookup_x5floopLit1 hlookupfoldr_x21Lit0 hlookupfoldr_x21Lit1 hlookupfoldr_x21Lit2 hlookupinLit0 hlookupinLit1 hlookuppushtopLit0 hlookuppushtopLit1 hlookupreduce__r_x21Lit0 hlookupreduce__r_x21Lit1 hlookupreduce__r_x21Lit2 hlookupstackLit0 hlookupQB hlookupLit0 hbodyB (fun A B R0 qq0 => ⟨A * B, Spec.mul (R := R0) (qq := qq0)⟩)
  refine Spec.push_head (n := 1) ?_
  refine Spec.push_head (n := lit0) ?_
  refine Spec.call_head_ext hself_foldr hcal ?_
  intro extra
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨?_, hq, ha, ⟨extra, hd⟩⟩
  rw [foldrFn_mul_one] at hs
  exact hs
))
macro "reverse_proof" : tactic => `(tactic| fbm_unscoped (
  have key : ∀ (m : Nat) (R0 : Stack) (qq0 : Stack), List.length R0 = m ->
    SpecExact (reverse_x21Prog lit0 lit1)
      (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = List.reverse R0 ++ [] ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro R0 qq0 hlen
      by_cases hle : List.length R0 <= 1
      case pos =>
        cases R0 with
        | nil => fbm_verify
        | cons x xs =>
          have hxs : xs = [] := by
            cases xs with
            | nil => rfl
            | cons y ys => exact absurd hle (by simp)
          subst hxs
          fbm_verify
      case neg =>
        obtain ⟨x, xs, hRx⟩ : ∃ x xs, R0 = x :: xs := by
          cases R0 with
          | nil => exact absurd hle (by simp)
          | cons a b => exact ⟨a, b, rfl⟩
        subst hRx
        have hlenxs : List.length xs + 1 = m := by simpa using hlen
        have hlt : List.length xs < m := Nat.lt_of_lt_of_le (Nat.lt_succ_self xs.length) (Nat.le_of_eq hlenxs)
        have hrec := ih (List.length xs) hlt xs (x :: qq0) rfl
        have hbodyrec : SpecExact [Tok.call self_reverse_x21]
          (fun s q _ _ a d => s = xs ∧ q = x :: qq0 ∧ a = [] ∧ d = defs)
          (fun s' q' a d => s' = List.reverse xs ++ [] ∧ q' = x :: qq0 ∧ a = [] ∧ d = defs) :=
          SpecExact.call hself_reverse_x21 hrec
        refine SpecExact.depth_head ?_
        refine SpecExact.push_head (n := 1) ?_
        refine SpecExact.gt_head (A := ((x :: xs).length : Int)) (B := 1) ?_
        refine SpecExact.push_head (n := lit1) ?_
        have hxsne : xs ≠ [] := by cases xs <;> simp_all [hle]
        have hf : (if ((x :: xs).length : Int) > 1 then (1:Int) else (0:Int)) ≠ 0 := by
          have hgt : (1:Int) < ((x :: xs).length : Int) := by exact_mod_cast (by omega : 1 < (x :: xs).length)
          rw [if_pos hgt]
          norm_num
        refine SpecExact.cond_nonzero_head (qv := lit1) (defs' := defs) (S := (x :: xs).reverse ++ []) hf hlookupLit1 ?_ ?_
        · refine SpecExact.push_head (n := lit0) ?_
          refine SpecExact.swap_head (X := x) (Y := lit0) (R := xs) ?_
          refine SpecExact.qpush_head (B := x) ?_
          refine SpecExact.eval_head hlookupLit0 hbodyrec ?_
          refine SpecExact.qpull_head (B := x) (S := List.reverse xs ++ []) ?_
          fbm_verify
        · apply SpecExact.nil_close
          intro s q inp orc acts d hpre
          obtain ⟨hs, hq, ha, hd⟩ := hpre
          exact ⟨hs, hq, ha, hd⟩
  exact key (List.length E) E qq rfl
))





theorem foldlSpec_to_reduceL {qb : List Tok} {defs : Defs} {xs : Stack} {z c : Int}
    (h : Fbm.foldlSpec qb defs xs z c) : Fbm.reduceLSpec qb defs (xs ++ [z]) c := by
  induction h with
  | nil z =>
    exact Fbm.reduceLSpec.single z
  | cons x xs z acc c hrec hstep ih =>
    cases xs with
    | nil =>
      have hs : Fbm.reduceLSpec qb defs [z] acc := by
        have hacc : acc = z := by
          cases hrec with
          | nil z => rfl
        rw [hacc]
        exact Fbm.reduceLSpec.single z
      exact Fbm.reduceLSpec.step x z [] acc c hs hstep
    | cons y ys =>
      rw [List.cons_append] at ih
      exact Fbm.reduceLSpec.step x y (ys ++ [z]) acc c ih hstep

theorem reduceL_to_foldlSpec {qb : List Tok} {defs : Defs} : ∀ (xs : Stack) (z c : Int),
    Fbm.reduceLSpec qb defs (xs ++ [z]) c → Fbm.foldlSpec qb defs xs z c := by
  intro xs
  induction xs with
  | nil =>
    intro z c h
    have hz : Fbm.reduceLSpec qb defs [z] c := by simpa using h
    cases hz with
    | single x => exact Fbm.foldlSpec.nil z
  | cons x xs ih =>
    intro z c h
    cases xs with
    | nil =>
      have h2 : Fbm.reduceLSpec qb defs [x, z] c := by simpa using h
      cases h2 with
      | step x' y rest acc c' hrec hstep =>
        have hs : Fbm.reduceLSpec qb defs [z] acc := by simpa using hrec
        have hac : acc = z := by
          cases hs with
          | single x0 => rfl
        rw [hac] at hstep
        exact Fbm.foldlSpec.cons x [] z z c (Fbm.foldlSpec.nil z) hstep
    | cons y ys =>
      have hy : (x :: y :: ys) ++ [z] = x :: y :: (ys ++ [z]) := by simp
      rw [hy] at h
      cases h with
      | step x' y' rest acc c' hrec hstep =>
        have hrec2 := ih z acc (by rw [List.cons_append]; exact hrec)
        exact Fbm.foldlSpec.cons x (y :: ys) z acc c hrec2 hstep

theorem foldlFn_eq_reduceL {qb : List Tok} {defs : Defs} {xs : Stack} {z : Int} :
    Fbm.foldlFn qb defs xs z = Fbm.reduceLFn qb defs (xs ++ [z]) := by
  cases xs with
  | nil =>
    have h1 : Fbm.reduceLFn qb defs ([] ++ [z]) = z := by
      simpa using Fbm.reduceLFn_singleton qb defs z
    have h2 : Fbm.foldlFn qb defs [] z = z := Fbm.foldlFn_nil qb defs z
    rw [h1, h2]
  | cons x xs' =>
    unfold Fbm.foldlFn Fbm.reduceLFn
    split
    · rename_i hf
      have wf := Classical.choose_spec hf
      have wr := foldlSpec_to_reduceL wf
      split
      · rename_i hr
        have wr2 := Classical.choose_spec hr
        have heq : Classical.choose hf = Classical.choose hr := Fbm.reduceLSpec_unique wr wr2
        rw [heq]
      · rename_i hnex
        exact absurd ⟨Classical.choose hf, wr⟩ hnex
    · rename_i hfnex
      split
      · rename_i hr
        have wr := Classical.choose_spec hr
        exact absurd ⟨Classical.choose hr, reduceL_to_foldlSpec _ _ (Classical.choose hr) wr⟩ hfnex
      · rfl
macro "foldl_probe" : tactic => `(tactic| fbm_unscoped (
  have hlen : (Z :: QB :: E).length = E.length + 2 := by simp
  by_cases hE : E = []
  · subst hE
    have hf0 : (if ((Z :: QB :: [] : Stack).length : Int) > 2 then (1:Int) else 0) = 0 := by simp
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 2) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_zero_head (qv := lit2) hf0 ?_
    refine SpecExact.drop_head (A := lit0) ?_
    have hnip : SpecExact nipProg
      (fun s q _ _ acts d => s = Z :: QB :: [] ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Z :: [] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      Spec.toExact (nip_effect defs QB Z [] qq)
    refine SpecExact.eval_head hlookupLit1 hnip ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    have hz : Fbm.foldlFn B_body defs [] Z = Z := Fbm.foldlFn_nil B_body defs Z
    refine ⟨?_, hq, ha, ⟨[], by rw [hd]; simp⟩⟩
    rw [hz]
    exact hs
  · obtain ⟨x, xs, hEx⟩ : ∃ x xs, E = x :: xs := by
      cases E with
      | nil => exact absurd rfl hE
      | cons a b => exact ⟨a, b, rfl⟩
    subst hEx
    have hF1 : ((if ((Z :: QB :: x :: xs).length : Int) > 2 then (1:Int) else 0)) = 1 := by
      have h2 : (Z :: QB :: x :: xs).length = xs.length + 3 := by simp
      simp [h2]
      omega
    have hF1ne : ((if ((Z :: QB :: x :: xs).length : Int) > 2 then (1:Int) else 0)) ≠ 0 := by rw [hF1]; norm_num
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 2) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_nonzero_head (qv := lit2) hF1ne hlookupLit2 (SpecExact.swap (X := lit1) (Y := lit0) (R := Z :: QB :: x :: xs) (qq := qq)) ?_
    refine SpecExact.drop_head (A := lit1) ?_
    have hreq : 2 <= ((x :: xs ++ [Z]).length : Int) := by simp; omega
    have hreduce : SpecExact (reduce__l_x21Prog self_reduce__r_x21 self_reverse_x21 reduce__l_x21_lit0 reduce__l_x21_lit1 reduce__l_x21_lit2)
      (fun s q _ _ acts d => s = QB :: (x :: xs ++ [Z]) ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceLFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ ∃ extra : Defs, d' = defs ++ extra) :=
      reduce__l_x21_effect defs QB (x :: xs ++ [Z]) hreq qq self_pushtop self_reduce__l_x21 self_reduce__r_x21 self_reverse_x21 reduce__l_x21_lit0 reduce__l_x21_lit1 reduce__l_x21_lit2 pushtop_lit0 pushtop_lit1 reduce__r_x21_lit0 reduce__r_x21_lit1 reduce__r_x21_lit2 reverse_x21_lit0 reverse_x21_lit1 B_body hself_pushtop hself_reduce__l_x21 hself_reduce__r_x21 hself_reverse_x21 hlookupreduce__l_x21Lit0 hlookupreduce__l_x21Lit1 hlookupreduce__l_x21Lit2 hlookuppushtopLit0 hlookuppushtopLit1 hlookupreduce__r_x21Lit0 hlookupreduce__r_x21Lit1 hlookupreduce__r_x21Lit2 hlookupreverse_x21Lit0 hlookupreverse_x21Lit1 hlookupQB hbodyB
    have hpushtop : SpecExact (pushtopProg pushtop_lit0 pushtop_lit1)
      (fun s q _ _ acts d => s = Z :: QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = (QB :: x :: xs) ++ [Z] ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
      pushtop_effect defs Z (QB :: x :: xs) qq self_pushtop pushtop_lit0 pushtop_lit1 hself_pushtop hlookuppushtopLit0 hlookuppushtopLit1
    have hmid : SpecExact [Tok.call self_reduce__l_x21]
      (fun s q _ _ acts d => s = QB :: (x :: xs ++ [Z]) ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceLFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ ∃ extra : Defs, d' = defs ++ extra) :=
      SpecExact.call_post hself_reduce__l_x21 hreduce
    have hbody0 : SpecExact ([Tok.call self_pushtop] ++ [Tok.call self_reduce__l_x21])
      (fun s q _ _ acts d => s = Z :: QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceLFn B_body defs (x :: xs ++ [Z])] ∧ q' = qq ∧ acts' = [] ∧ ∃ extra : Defs, d' = defs ++ extra) := by
      refine SpecExact.call_head hself_pushtop hpushtop ?_
      refine SpecExact.conseq hmid (fun s q inp orc acts defs hpre => hpre) (fun s' q' acts' d' h => h)
    refine SpecExact.eval_head_ext hlookupLit0 hbody0 ?_
    intro extra
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    have hbr : Fbm.foldlFn B_body defs (x :: xs) Z = Fbm.reduceLFn B_body defs (x :: xs ++ [Z]) := foldlFn_eq_reduceL (qb := B_body) (defs := defs) (xs := x :: xs) (z := Z)
    refine ⟨?_, hq, ha, ⟨extra, hd⟩⟩
    rw [hbr]
    exact hs
))

macro "unit_proof" : tactic => `(tactic| fbm_unscoped (
  refine Spec.push_head (n := 0) ?_
  refine Spec.cons_head ?_
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨(256 + defs.length : Int), hs, hq, ha, ⟨[[Tok.push A, Tok.call 0]], hd⟩, ?_⟩
  refine ⟨[Tok.push A, Tok.call 0], ?_, ?_⟩
  · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length defs _)
  · intro R0 qq0
    refine Spec.push_head (n := A) ?_
    refine call0_head (defs' := d) (S := A :: R0) ?_
    apply Spec.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    exact ⟨by simpa using hs, hq, ha, hd⟩
))

macro "pair_proof" : tactic => `(tactic| fbm_unscoped (
  refine Spec.push_head (n := 0) ?_
  refine Spec.cons_head ?_
  refine Spec.cons_head ?_
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨(256 + (defs ++ [[Tok.push B, Tok.call 0]]).length : Int), hs, hq, ha,
    ⟨[[Tok.push B, Tok.call 0],
      [Tok.push A, Tok.call (256 + defs.length : Int)]], by rw [hd]; simp⟩, ?_⟩
  refine ⟨[Tok.push A, Tok.call (256 + defs.length : Int)], ?_, ?_⟩
  · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length _ _)
  · intro R0 qq0
    refine Spec.push_head (n := A) ?_
    refine Spec.call_head (defs' := d) (S := B :: A :: R0)
      (body := [Tok.push B, Tok.call 0]) ?_ ?_ ?_
    · rw [hd]; exact dispatchBody_of_lookup (lookup_ext (lookup_append_length defs _))
    · refine Spec.push_head (n := B) ?_
      refine call0_head (defs' := d) (S := B :: A :: R0) ?_
      apply Spec.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨by simpa using hs, hq, ha, hd⟩
    · apply Spec.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨by simpa using hs, hq, ha, hd⟩
))

macro "compose_proof" : tactic => `(tactic| fbm_unscoped (
  refine Spec.push_head (n := lit1) ?_
  refine Spec.cons_head ?_
  refine Spec.cons_head ?_
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨(256 + (defs ++ [[Tok.push QC, Tok.call lit1]]).length : Int), hs, hq, ha,
    ⟨[[Tok.push QC, Tok.call lit1],
      [Tok.push QB, Tok.call (256 + defs.length : Int)]], by rw [hd]; simp⟩, ?_⟩
  refine ⟨[Tok.push QB, Tok.call (256 + defs.length : Int)], ?_, ?_⟩
  · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length _ _)
  · intro qq0
    have hd2 : d = defs ++ [[Tok.push QC, Tok.call lit1],
        [Tok.push QB, Tok.call (256 + defs.length : Int)]] := by
      rw [hd]; simp
    refine Spec.push_head (n := QB) ?_
    refine Spec.call_head (defs' := d) (S := T)
      (body := [Tok.push QC, Tok.call lit1]) ?_ ?_ ?_
    · rw [hd]; exact dispatchBody_of_lookup (lookup_ext (lookup_append_length defs _))
    · refine Spec.push_head (n := QC) ?_
      refine Spec.call_head (defs' := d) (S := T)
        (body := [Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval,
          Tok.qpull, Tok.eval]) ?_ ?_ ?_
      · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit1)
      · refine Spec.push_head (n := lit0) ?_
        refine Spec.swap_head ?_
        refine Spec.qpush_head ?_
        refine Spec.eval_head (qv := lit0) (body := [Tok.eval])
          (S := S) (defs' := d) ?_ ?_ ?_
        · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit0)
        · refine Spec.eval_head (qv := QB) (body := B_body)
            (S := S) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupQB)
          · rw [hd2]; exact Spec.contract_ext_exact (hbodyB _)
          · apply Spec.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd⟩ := hpre
            exact ⟨hs, hq, ha, hd⟩
        · refine Spec.qpull_head ?_
          refine Spec.eval_head (qv := QC) (body := C_body)
            (S := T) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupQC)
          · rw [hd2]; exact Spec.contract_ext_exact (hbodyC _)
          · apply Spec.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd⟩ := hpre
            exact ⟨hs, hq, ha, hd⟩
      · apply Spec.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
    · apply Spec.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨hs, hq, ha, hd⟩
))

macro "in_proof" : tactic => `(tactic| fbm_unscoped (
  have hstack : ∀ (extra : Defs) (Fr0 qq0 : Stack),
      SpecExact (stackProg self_times stack_lit0)
        (fun s q _ _ a d => s = Fr0 ∧ q = qq0 ∧ a = [] ∧ d = defs ++ extra)
        (fun s' q' a d' => ∃ code, s' = [code] ∧ q' = qq0 ∧ a = [] ∧
          (∃ e : Defs, d' = (defs ++ extra) ++ e) ∧
          ∃ body, dispatchBody d' code = some body ∧
            ∀ (R0 qq1 : Stack), Spec body
              (fun st qu _ _ acts d => st = R0 ∧ qu = qq1 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Fr0 ++ R0 ∧ q'' = qq1 ∧
                acts' = [] ∧ d'' = d')) := by
    intro extra Fr0 qq0
    exact stack_effect (defs ++ extra) Fr0 qq0
      self__x5floop self_loop self_stack self_times stack_lit0
      _x5floop_lit0 _x5floop_lit1
      (dispatchBody_ext hself__x5floop) (dispatchBody_ext hself_loop)
      (dispatchBody_ext hself_stack) (dispatchBody_ext hself_times)
      (dispatchBody_ext hlookupstackLit0) (dispatchBody_ext hlookup_x5floopLit0)
      (dispatchBody_ext hlookup_x5floopLit1)
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
    Spec.in_empty_ext (Fr := rest ++ Rr) hlookupLit0 hlookupLit1
      hself_stack hstack hlookupQB
      (fun qq0 => by
        have h := Spec.toExact (hbodyB [] qq0)
        refine SpecExact.conseq h (fun s q inp orc acts d hpre => hpre) ?_
        intro s' q' acts' d' hpost
        obtain ⟨hs, hq, ha, hd⟩ := hpost
        exact ⟨by simpa using hs, hq, ha, hd⟩)
      qq2 inp orc acts0 defs0 (QB :: (rest ++ Rr)) q0 ⟨rfl, hq, ha, hd⟩
  obtain ⟨out_code, hs1, hq1, ha1, hext, hens⟩ := hpost
  refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
  · exact ⟨out_code, rfl, hq1, ha1, hext, hens⟩
  · intro inp1 orc1
    have hex := hexec inp1 orc1
    rw [hs1] at hex
    have hstack2 : s0 ++ Rr = QB :: (rest ++ Rr) := by
      rw [hs]; simp [List.append_assoc]
    rw [hstack2]
    simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
))

macro "last_proof" : tactic => `(tactic| fbm_unscoped (
  have hcomp : ∀ (Out : Stack) (L : Int),
      (∀ qq0 : Stack, SpecExact B_body
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs)) →
      (∀ qq0 : Stack, SpecExact (last_x21Prog lit0)
        (fun st qu _ _ acts d => st = Out ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = [L] ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs)) →
      Spec [Tok.push lit1, Tok.push lit3, Tok.cons, Tok.cons]
        (fun s q _ _ a d => s = QB :: rest ∧ q = qq ∧ a = [] ∧ d = defs)
        (fun s' q' a d' => ∃ compCode, s' = compCode :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ compBody, dispatchBody d' compCode = some compBody ∧
            ∀ qq0 : Stack, SpecExact compBody
              (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = [L] ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro Out L hbodyOut hlastOut
    refine Spec.push_head (n := lit1) ?_
    refine Spec.push_head (n := lit3) ?_
    refine Spec.cons_head ?_
    refine Spec.cons_head ?_
    apply Spec.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    refine ⟨(256 + (defs ++ [[Tok.push lit1, Tok.call lit3]]).length : Int),
      hs, hq, ha,
      ⟨[[Tok.push lit1, Tok.call lit3],
        [Tok.push QB, Tok.call (256 + defs.length : Int)]], by rw [hd]; simp⟩,
      [Tok.push QB, Tok.call (256 + defs.length : Int)], ?_, ?_⟩
    · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length _ _)
    · intro qq0
      refine SpecExact.push_head (n := QB) ?_
      refine SpecExact.call_head (defs' := d) (S := [L])
        (body := [Tok.push lit1, Tok.call lit3]) ?_ ?_ ?_
      · rw [hd]; exact dispatchBody_of_lookup (lookup_ext (lookup_append_length defs _))
      · refine SpecExact.push_head (n := lit1) ?_
        refine SpecExact.call_head (defs' := d) (S := [L])
          (body := [Tok.push lit2, Tok.swap, Tok.qpush, Tok.eval,
            Tok.qpull, Tok.eval]) ?_ ?_ ?_
        · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit3)
        · refine SpecExact.push_head (n := lit2) ?_
          refine SpecExact.swap_head ?_
          refine SpecExact.qpush_head ?_
          refine SpecExact.eval_head (qv := lit2) (body := [Tok.eval])
            (S := Out) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit2)
          · refine SpecExact.eval_head (qv := QB) (body := B_body)
              (S := Out) (defs' := d) ?_ ?_ ?_
            · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupQB)
            · refine SpecExact.conseq
                (SpecExact.contract_ext_exact (extra := [[Tok.push lit1, Tok.call lit3],
                    [Tok.push QB, Tok.call (256 + defs.length : Int)]])
                  (hbodyOut (lit1 :: qq0)))
                (fun s q inp orc acts d hpre => by
                  obtain ⟨hs, hq, ha, hd'⟩ := hpre
                  exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
              intro s' q' acts' d' hpost
              obtain ⟨hs, hq, ha, hd'⟩ := hpost
              exact ⟨by simpa using hs, hq, ha, by rw [hd, hd']; simp⟩
            · apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd'⟩ := hpre
              exact ⟨hs, hq, ha, hd'⟩
          · refine SpecExact.qpull_head ?_
            refine SpecExact.eval_head (qv := lit1)
              (body := last_x21Prog lit0) (S := [L]) (defs' := d) ?_ ?_ ?_
            · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit1)
            · refine SpecExact.conseq
                (SpecExact.contract_ext_exact (extra := [[Tok.push lit1, Tok.call lit3],
                    [Tok.push QB, Tok.call (256 + defs.length : Int)]]) (hlastOut qq0))
                (fun s q inp orc acts d hpre => by
                  obtain ⟨hs, hq, ha, hd'⟩ := hpre
                  exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
              intro s' q' acts' d' hpost
              obtain ⟨hs, hq, ha, hd'⟩ := hpost
              exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
            · apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd'⟩ := hpre
              exact ⟨hs, hq, ha, hd'⟩
        · apply SpecExact.nil_close
          intro s q inp orc acts d hpre
          obtain ⟨hs, hq, ha, hd'⟩ := hpre
          exact ⟨hs, hq, ha, hd'⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd'⟩ := hpre
        exact ⟨hs, hq, ha, hd'⟩
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (L : Int),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = [L] ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = [L] ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody L hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  show Spec ([Tok.push lit1, Tok.push lit3, Tok.cons, Tok.cons] ++
      [Tok.call self_in] ++ [Tok.eval]) _ _
  refine Spec.seqMid
    (p1 := [Tok.push lit1, Tok.push lit3, Tok.cons, Tok.cons])
    (hcomp _ _ (fun qq0 => by
        refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
          (fun s q inp orc acts d hpre => hpre) ?_
        intro s' q' acts' d' hpost
        obtain ⟨hs, hq, ha, hd⟩ := hpost
        exact ⟨by simpa using hs, hq, ha, hd⟩) (fun qq0 =>
        last_x21_effect defs _ _ qq0 lit0 hlookupLit0)) ?_
  · intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    change (∃ compCode, s0 = compCode :: rest ∧ q0 = qq ∧ acts0 = [] ∧
      (∃ extra : Defs, defs0 = defs ++ extra) ∧
      ∃ compBody, dispatchBody defs0 compCode = some compBody ∧
        ∀ qq0 : Stack, SpecExact compBody
          (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs0)
          (fun s'' q'' acts' d'' => s'' = [T] ∧ q'' = qq0 ∧
            acts' = [] ∧ d'' = defs0)) at hpre
    obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
      hens⟩ := hpre
    rw [hdcomp] at hlookup hens
    refine (Spec.seqMid (p1 := [Tok.call self_in])
      (hin compCode ecomp compBody _ hlookup hens) ?_)
      Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
    intro Rr3 qq3 inp3 orc3 acts3 defs3 s3 q3 hpre3
    change (∃ out_code, s3 = out_code :: rest ∧ q3 = qq ∧ acts3 = [] ∧
      (∃ extra : Defs, defs3 = defs ++ extra) ∧
      ∃ out_body, dispatchBody defs3 out_code = some out_body ∧
        ∀ (X qq0 : Stack), Spec out_body
          (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = defs3)
          (fun s'' q'' acts' d'' => s'' = [T] ++ X ∧ q'' = qq0 ∧
            acts' = [] ∧ d'' = defs3)) at hpre3
    obtain ⟨out_code, hs3, hq3, ha3, hext3, out_body, hlookup3,
      hens3⟩ := hpre3
    obtain ⟨fuel, s4, q4, a4, d4, hpost, hexec⟩ :=
      Spec.eval_post_code hlookup3 (hens3 rest qq)
        Rr3 qq3 inp3 orc3 acts3 defs3 s3 q3 ⟨hs3, hq3, ha3, rfl⟩
    obtain ⟨hs5, hq5, ha5, hd5⟩ := hpost
    exact ⟨fuel, s4, q4, a4, d4,
      ⟨by simpa using hs5, hq5, ha5, by rw [hd5]; exact hext3⟩, hexec⟩
))

macro "reverse_in_proof" : tactic => `(tactic| fbm_unscoped (
  have hcomp : ∀ (Out Out2 : Stack),
      (∀ qq0 : Stack, SpecExact B_body
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs)) →
      (∀ qq0 : Stack, SpecExact (reverse_x21Prog reverse_x21_lit0
          reverse_x21_lit1)
        (fun st qu _ _ acts d => st = Out ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs)) →
      Spec [Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons]
        (fun s q _ _ a d => s = QB :: rest ∧ q = qq ∧ a = [] ∧ d = defs)
        (fun s' q' a d' => ∃ compCode, s' = compCode :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ compBody, dispatchBody d' compCode = some compBody ∧
            ∀ qq0 : Stack, SpecExact compBody
              (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro Out Out2 hbodyOut hrevOut
    refine Spec.push_head (n := lit0) ?_
    refine Spec.push_head (n := lit2) ?_
    refine Spec.cons_head ?_
    refine Spec.cons_head ?_
    apply Spec.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    refine ⟨(256 + (defs ++ [[Tok.push lit0, Tok.call lit2]]).length : Int),
      hs, hq, ha,
      ⟨[[Tok.push lit0, Tok.call lit2],
        [Tok.push QB, Tok.call (256 + defs.length : Int)]], by rw [hd]; simp⟩,
      [Tok.push QB, Tok.call (256 + defs.length : Int)], ?_, ?_⟩
    · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length _ _)
    · intro qq0
      refine SpecExact.push_head (n := QB) ?_
      refine SpecExact.call_head (defs' := d) (S := Out2)
        (body := [Tok.push lit0, Tok.call lit2]) ?_ ?_ ?_
      · rw [hd]; exact dispatchBody_of_lookup (lookup_ext (lookup_append_length defs _))
      · refine SpecExact.push_head (n := lit0) ?_
        refine SpecExact.call_head (defs' := d) (S := Out2)
          (body := [Tok.push lit1, Tok.swap, Tok.qpush, Tok.eval,
            Tok.qpull, Tok.eval]) ?_ ?_ ?_
        · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit2)
        · refine SpecExact.push_head (n := lit1) ?_
          refine SpecExact.swap_head ?_
          refine SpecExact.qpush_head ?_
          refine SpecExact.eval_head (qv := lit1) (body := [Tok.eval])
            (S := Out) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit1)
          · refine SpecExact.eval_head (qv := QB) (body := B_body)
              (S := Out) (defs' := d) ?_ ?_ ?_
            · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupQB)
            · refine SpecExact.conseq
                (SpecExact.contract_ext_exact (extra := [[Tok.push lit0, Tok.call lit2],
                    [Tok.push QB, Tok.call (256 + defs.length : Int)]])
                  (hbodyOut (lit0 :: qq0)))
                (fun s q inp orc acts d hpre => by
                  obtain ⟨hs, hq, ha, hd'⟩ := hpre
                  exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
              intro s' q' acts' d' hpost
              obtain ⟨hs, hq, ha, hd'⟩ := hpost
              exact ⟨by simpa using hs, hq, ha, by rw [hd, hd']; simp⟩
            · apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd'⟩ := hpre
              exact ⟨hs, hq, ha, hd'⟩
          · refine SpecExact.qpull_head ?_
            refine SpecExact.eval_head (qv := lit0)
              (body := [Tok.call self_reverse_x21])
              (S := Out2) (defs' := d) ?_ ?_ ?_
            · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit0)
            · refine SpecExact.call_head (defs' := d) (S := Out2)
                (body := reverse_x21Prog reverse_x21_lit0 reverse_x21_lit1)
                ?_ ?_ ?_
              · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hself_reverse_x21)
              · refine SpecExact.conseq
                  (SpecExact.contract_ext_exact (extra := [[Tok.push lit0, Tok.call lit2],
                      [Tok.push QB, Tok.call (256 + defs.length : Int)]]) (hrevOut qq0))
                  (fun s q inp orc acts d hpre => by
                    obtain ⟨hs, hq, ha, hd'⟩ := hpre
                    exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
                intro s' q' acts' d' hpost
                obtain ⟨hs, hq, ha, hd'⟩ := hpost
                exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
              · apply SpecExact.nil_close
                intro s q inp orc acts d hpre
                obtain ⟨hs, hq, ha, hd'⟩ := hpre
                exact ⟨hs, hq, ha, hd'⟩
            · apply SpecExact.nil_close
              intro s q inp orc acts d hpre
              obtain ⟨hs, hq, ha, hd'⟩ := hpre
              exact ⟨hs, hq, ha, hd'⟩
        · apply SpecExact.nil_close
          intro s q inp orc acts d hpre
          obtain ⟨hs, hq, ha, hd'⟩ := hpre
          exact ⟨hs, hq, ha, hd'⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd'⟩ := hpre
        exact ⟨hs, hq, ha, hd'⟩
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (Out2 : Stack),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody Out2 hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  show Spec ([Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons] ++
      [Tok.call self_in]) _ _
  refine Spec.seqMid
    (p1 := [Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons])
    (hcomp _ _ (fun qq0 => by
        refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
          (fun s q inp orc acts d hpre => hpre) ?_
        intro s' q' acts' d' hpost
        obtain ⟨hs, hq, ha, hd⟩ := hpost
        exact ⟨by simpa using hs, hq, ha, hd⟩) (fun qq0 =>
        reverse_x21_effect defs _ qq0 self_pushtop self_reverse_x21
          reverse_x21_lit0 reverse_x21_lit1 pushtop_lit0 pushtop_lit1
          hself_pushtop hself_reverse_x21 hlookupreverse_x21Lit0
          hlookupreverse_x21Lit1 hlookuppushtopLit0 hlookuppushtopLit1)) ?_
  · intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
      hens⟩ := hpre
    rw [hdcomp] at hlookup hens
    refine (hin compCode ecomp compBody _ hlookup hens)
      Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
))


def stackChainP (body : List Tok) (consumed : Stack) (d : Defs) : Prop :=
  ∀ (R0 qq0 : Stack), Spec body
    (fun st qu _ _ acts dd => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ dd = d)
    (fun s' q' acts' d'' => s' = consumed ++ R0 ∧ q' = qq0 ∧ acts' = [] ∧ d'' = d)

theorem stackLoop (self__x5floop _x5floop_lit0 _x5floop_lit1 Q A : Int) :
    ∀ (defs : Defs) (hself : dispatchBody defs self__x5floop = some ([Tok.dup, Tok.push _x5floop_lit1, Tok.cond]))
    (hds : dispatchBody defs _x5floop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull])
    (hl1 : dispatchBody defs _x5floop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _x5floop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__x5floop])
    (n : Nat) (N Q' A' : Int) (rest consumed : Stack) (qq : Stack) (acts : List IOAction),
    0 ≤ N → N.toNat = n → List.length rest = n →
    dispatchBody defs Q' = some [Tok.cons] → (∃ bodyA0, dispatchBody defs A' = some bodyA0) →
    (∀ (dd : Defs), (∃ extra, dd = defs ++ extra) → ∀ bodyA' : List Tok, dispatchBody dd A' = some bodyA' → stackChainP bodyA' consumed dd) →
    SpecExact [Tok.call self__x5floop]
      (fun s q _ _ a d => s = N :: Q' :: A' :: rest ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => ∃ c b extra, s' = 0 :: Q' :: c :: rest.drop n ∧ q' = qq ∧ a = acts ∧
        d' = defs ++ extra ∧ dispatchBody d' c = some b ∧ stackChainP b (consumed ++ rest) d') := by
  intro defs hself hds hl1 n N Q' A' rest consumed qq acts h0 hN hlen hQ' hA' hchain
  induction n generalizing defs hself hds hl1 N Q' A' rest consumed h0 hQ' hA' hchain with
  | zero =>
    have hN0 : N = 0 := by omega
    have hrestnil : rest = [] := by
      cases rest with
      | nil => rfl
      | cons x xs => simp at hlen
    subst hrestnil
    subst hN0
    refine SpecExact.conseq (mid := (fun s q _ _ a d => s = 0 :: Q' :: A' :: [] ∧ q = qq ∧ a = acts ∧ d = defs)) (mid' := (fun s' q' acts' d' => s' = 0 :: Q' :: A' :: [] ∧ q' = qq ∧ acts' = acts ∧ d' = defs)) (SpecExact.call hself ?_) ?_ ?_
    · refine SpecExact.dup_head ?_
      refine SpecExact.push_head (n := _x5floop_lit1) ?_
      refine SpecExact.cond_zero_head (hf := (by omega)) ?_
      refine SpecExact.nil_close (fun s q inp orc acts0 d0 hpre =>
        ⟨hpre.1, hpre.2.1, hpre.2.2.1, hpre.2.2.2⟩)
    · intro s q inp orc acts0 d0 hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨hs, hq, ha, hd⟩
    · intro s' q' acts' d' hmid
      obtain ⟨hs, hq, ha, hd⟩ := hmid
      obtain ⟨bodyA0, hA'body⟩ := hA'
      refine ⟨A', bodyA0, [], hs, hq, ha, ?_, ?_, ?_⟩
      · rw [hd]; simp
      · rw [hd]; exact hA'body
      · intro R0 qq0
        rw [hd]
        have := hchain defs ⟨[], by simp⟩ bodyA0 hA'body R0 qq0
        simpa using this
  | succ k ih =>
    have hNpos : (1:Int) ≤ N := by omega
    obtain ⟨e, rest', hresteq⟩ : ∃ e rest', rest = e :: rest' := by
      cases rest with
      | nil => simp at hlen
      | cons x xs => exact ⟨x, xs, rfl⟩
    subst hresteq
    have hlen' : List.length rest' = k := by simpa [List.length_cons] using hlen
    have hNsub : (N - 1).toNat = k := by omega
    have hNsubpos : (0:Int) ≤ N - 1 := by omega
    set b := [Tok.push e, Tok.call A'] with hbdef
    have hlookc : lookup (defs ++ [b]) (256 + defs.length : Int) = some b := lookup_append_length defs b
    have hextQ' : dispatchBody (defs ++ [b]) Q' = some [Tok.cons] := dispatchBody_ext (extra := [b]) hQ'
    obtain ⟨bodyA0, hA'body⟩ := hA'
    have hextA' : dispatchBody (defs ++ [b]) A' = some bodyA0 := dispatchBody_ext hA'body
    have hchainc0 : stackChainP b (consumed ++ [e]) (defs ++ [b]) := by
      intro R0 qq0
      have hA := hchain (defs ++ [b]) ⟨[b], by simp⟩ bodyA0 hextA' (e :: R0) qq0
      refine Spec.push_head (n := e) ?_
      refine Spec.call_head_code (S := consumed ++ e :: R0) (defs' := defs ++ [b]) hextA' ?_ ?_
      · exact hA
      · apply Spec.nil_close
        intro s q inp orc acts0 d0 hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        refine ⟨by rw [List.append_assoc]; simpa using hs, hq, ha, hd⟩
    have hchainc : ∀ (dd : Defs), (∃ extra, dd = (defs ++ [b]) ++ extra) → ∀ body : List Tok, dispatchBody dd (256 + defs.length : Int) = some body → stackChainP body (consumed ++ [e]) dd := by
      intro dd hext body hbody
      obtain ⟨extra, hdd⟩ := hext
      subst hdd
      have hb2 : dispatchBody ((defs ++ [b]) ++ extra) (256 + defs.length : Int) = some b := dispatchBody_of_lookup (lookup_ext (extra := extra) hlookc)
      have hbb : body = b := by
        have h3 : some body = some b := hbody.symm.trans hb2
        exact Option.some.inj h3
      subst hbb
      intro R0 qq0
      exact Spec.contract_ext_exact (hchainc0 R0 qq0)
    -- main assembly
    have hbody : SpecExact [Tok.dup, Tok.push _x5floop_lit1, Tok.cond]
      (fun s q _ _ a d => s = N :: Q' :: A' :: e :: rest' ∧ q = qq ∧ a = acts ∧ d = defs)
      (fun s' q' a d' => ∃ c2 b2 extra2, s' = 0 :: Q' :: c2 :: rest'.drop k ∧ q' = qq ∧ a = acts ∧
        d' = (defs ++ [b]) ++ extra2 ∧ dispatchBody d' c2 = some b2 ∧ stackChainP b2 (consumed ++ [e] ++ rest') d') := by
      refine SpecExact.dup_head ?_
      refine SpecExact.push_head (n := _x5floop_lit1) ?_
      refine SpecExact.cond_nonzero_post (hf := (by omega : N ≠ 0)) hl1 ?_
      refine SpecExact.push_head (n := 1) ?_
      refine SpecExact.sub_head ?_
      refine SpecExact.push_head (n := _x5floop_lit0) ?_
      refine SpecExact.swap_head ?_
      refine SpecExact.qpush_head ?_
      refine SpecExact.eval_head (S := Q' :: (256 + defs.length : Int) :: rest') (qq := (N-1) :: qq) (defs' := defs ++ [b]) (acts := acts) hds ?_ ?_
      · refine SpecExact.dup_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.eval_head (S := (256 + defs.length : Int) :: rest') (qq := Q' :: (N-1) :: qq) (defs' := defs ++ [b]) (acts := acts) hQ' ?_ ?_
        · refine SpecExact.conseq (Spec.toExact (Spec.cons (A := e) (B := A') (R := rest') (qq := Q' :: (N-1) :: qq) (acts := acts) (defs := defs))) ?_ ?_
          · intro s q inp orc acts0 d0 hpre
            obtain ⟨hs, hq, ha, hd⟩ := hpre
            exact ⟨hs, hq, ha, hd⟩
          · intro s' q' acts' d' hmid
            obtain ⟨hs, hq, ha, hd⟩ := hmid
            exact ⟨hs, hq, ha, hd⟩
        · refine SpecExact.qpull_head ?_
          apply SpecExact.nil_close
          intro s q inp orc acts0 d0 hpre
          obtain ⟨hs, hq, ha, hd⟩ := hpre
          exact ⟨hs, hq, ha, hd⟩
      · refine SpecExact.qpull_head ?_
        trace_state
        have ih' := ih (defs ++ [b]) (dispatchBody_ext (extra := [b]) hself) (dispatchBody_ext (extra := [b]) hds) (dispatchBody_ext (extra := [b]) hl1) (N - 1) Q' (256 + defs.length : Int) rest' (consumed ++ [e]) hNsubpos hNsub hlen' hextQ' ⟨b, dispatchBody_of_lookup hlookc⟩ hchainc
        refine SpecExact.conseq ih' ?_ ?_
        · intro s q inp orc acts0 d0 hpre
          exact hpre
        · intro s' q' acts' d' hmid
          exact hmid
    refine SpecExact.conseq (SpecExact.call_post hself hbody) ?_ ?_
    · intro s q inp orc acts0 d0 hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      exact ⟨hs, hq, ha, hd⟩
    · intro s' q' acts' d' hmid
      obtain ⟨c2, b2, extra2, hs2, hq2, ha2, hd2, hlook, hchain2⟩ := hmid
      refine ⟨c2, b2, [b] ++ extra2, ?_, hq2, ha2, ?_, hlook, ?_⟩
      · simpa [List.drop_cons] using hs2
      · rw [hd2]; simp [List.append_assoc]
      · simpa [List.append_assoc] using hchain2


theorem dropSpec {X : Int} {rest qq : Stack} {acts : List IOAction} {defs d0 : Defs} {post : Stack → Stack → List IOAction → Defs → Prop}
    (hpost : ∀ s' q' acts' d', s' = rest ∧ q' = qq ∧ acts' = acts ∧ d' = d0 → post s' q' acts' d') :
    SpecExact [Tok.drop]
      (fun s q _ _ aa dd => s = X :: rest ∧ q = qq ∧ aa = acts ∧ dd = d0)
      post := by
  intro qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨1, rest, q0, acts0, defs0, hpost rest q0 acts0 defs0 ⟨rfl, hq, ha, hd⟩, ?_⟩
  intro inp1 orc1
  simp [hs, execQ, step]

macro "stack_proof" : tactic => `(tactic| fbm_unscoped (
  have hchain0 : ∀ (dextra : Defs), (∃ extra, dextra = defs ++ extra) → ∀ bodyA' : List Tok, dispatchBody dextra 0 = some bodyA' → stackChainP bodyA' [] dextra := by
    intro dextra hext bodyA' hlook
    have hb0 : bodyA' = [] := by
      unfold dispatchBody at hlook
      simp only [if_true, Option.some.injEq] at hlook
      exact hlook.symm
    subst hb0
    intro R0 qq0
    refine Spec.nil_close ?_
    intro s q inp orc acts0 d0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    exact ⟨by simpa using hs, hq, ha, hd⟩
  have hloop := stackLoop self__x5floop _x5floop_lit0 _x5floop_lit1 lit0 0 defs hself__x5floop hlookup_x5floopLit0 hlookup_x5floopLit1 R.length ((R.length : Int)) lit0 0 R [] qq [] (by simp) (by simp) rfl hlookupLit0 ⟨[], by unfold dispatchBody; simp⟩ hchain0
  have hdrop1 : SpecExact [Tok.drop]
      (fun s q _ _ acts dextra => ∃ c b extra, s = 0 :: lit0 :: c :: R.drop R.length ∧ q = qq ∧ acts = [] ∧ dextra = defs ++ extra ∧ dispatchBody dextra c = some b ∧ stackChainP b ([] ++ R) dextra)
      (fun s' q' a d' => ∃ c b extra, s' = lit0 :: c :: R.drop R.length ∧ q' = qq ∧ a = [] ∧ d' = defs ++ extra ∧ dispatchBody d' c = some b ∧ stackChainP b ([] ++ R) d') := by
    intro qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨c, b, extra, hs, hq, ha, hd, hlook, hchain⟩ := hpre
    refine ⟨1, lit0 :: c :: R.drop R.length, q0, acts0, defs0, ⟨c, b, extra, by simpa using hs, hq, ha, hd, hlook, hchain⟩, ?_⟩
    intro inp1 orc1
    have hs0 : s0 = 0 :: lit0 :: c :: [] := by simpa using hs
    simp [hs0, execQ, step]
  have hloopd := SpecExact.seqMid hloop hdrop1
  have hdropQ : SpecExact [Tok.drop]
      (fun s q _ _ acts dextra => ∃ c b extra, s = lit0 :: c :: R.drop R.length ∧ q = qq ∧ acts = [] ∧ dextra = defs ++ extra ∧ dispatchBody dextra c = some b ∧ stackChainP b ([] ++ R) dextra)
      (fun s' q' acts' d' => ∃ out_code, s' = [out_code] ∧ q' = qq ∧ acts' = [] ∧ (∃ extra, d' = defs ++ extra) ∧ ∃ out_body, dispatchBody d' out_code = some out_body ∧ ∀ (R0 qq0 : Stack), Spec out_body (fun st qu _ _ acts d => st = R0 ∧ qu = qq0 ∧ acts = [] ∧ d = d') (fun s' q' acts' d'' => s' = R ++ R0 ∧ q' = qq0 ∧ acts' = [] ∧ d'' = d')) := by
    intro qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨c, b, extra, hs, hq, ha, hd, hlook, hchain⟩ := hpre
    refine ⟨1, c :: R.drop R.length, q0, acts0, defs0, ⟨c, by simp, hq, ha, ⟨extra, hd⟩, ⟨b, hlook, hchain⟩⟩, ?_⟩
    intro inp1 orc1
    have hs0 : s0 = lit0 :: c :: [] := by simpa using hs
    simp [hs0, execQ, step]
  have htimes := SpecExact.seqMid (SpecExact.call_post (hself_loop) hloopd) hdropQ
  refine SpecExact.depth_head ?_
  refine SpecExact.push_head (n := 0) ?_
  refine SpecExact.swap_head ?_
  refine SpecExact.push_head (n := lit0) ?_
  refine SpecExact.swap_head ?_
  refine SpecExact.call_post (hself_times) htimes
))


/-- Elementwise model existence from a total unary body contract
    (the `[A -- B]` slot hypothesis shape). -/
theorem mapSpec_exists_of_total {B_body : List Tok} {defs : Defs}
    (hbody : ∀ (A : Int) (R0 qq0 : Stack), ∃ (B : Int), Spec B_body
      (fun st qu _ _ acts d => st = A :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    ∀ xs : List Int, ∃ ys, Fbm.mapSpec B_body defs xs ys := by
  intro xs
  induction xs with
  | nil => exact ⟨[], Fbm.mapSpec.nil⟩
  | cons x xs ih =>
    obtain ⟨b, hb⟩ := hbody x [] []
    obtain ⟨ys, hys⟩ := ih
    exact ⟨b :: ys, Fbm.mapSpec.cons x b xs ys hb hys⟩

theorem filterSpec_exists_of_total {B_body : List Tok} {defs : Defs}
    (hbody : ∀ (A : Int) (R0 qq0 : Stack), ∃ (B : Int), Spec B_body
      (fun st qu _ _ acts d => st = A :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = B :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) :
    ∀ xs : List Int, ∃ ys, Fbm.filterSpec B_body defs xs ys := by
  intro xs
  induction xs with
  | nil => exact ⟨[], Fbm.filterSpec.nil⟩
  | cons x xs ih =>
    obtain ⟨b, hb⟩ := hbody x [] []
    obtain ⟨ys, hys⟩ := ih
    by_cases hb0 : b = 0
    · subst hb0
      exact ⟨ys, Fbm.filterSpec.drop x xs ys hb hys⟩
    · exact ⟨x :: ys, Fbm.filterSpec.keep x b xs ys hb0 hb hys⟩

theorem mapFn_nil {B_body : List Tok} {defs : Defs} :
    Fbm.mapFn B_body defs [] = [] :=
  Fbm.mapFn_eq_of_spec Fbm.mapSpec.nil

theorem filterFn_nil {B_body : List Tok} {defs : Defs} :
    Fbm.filterFn B_body defs [] = [] :=
  Fbm.filterFn_eq_of_spec Fbm.filterSpec.nil

/-- `reduce!` with `[drop]` keeps the bottom element. -/
theorem reduceSpec_drop_seqHead {defs : Defs} :
    ∀ (E : List Int), E ≠ [] →
      Fbm.reduceSpec [Tok.drop] defs E (Fbm.seqHead E) := by
  intro E
  induction E with
  | nil => intro h; exact absurd rfl h
  | cons x xs ih =>
    intro _
    cases xs with
    | nil => exact Fbm.reduceSpec.single x
    | cons y ys =>
      have hstep : Fbm.reduceSpec [Tok.drop] defs (x :: y :: ys)
          (Fbm.seqHead (y :: ys)) :=
        Fbm.reduceSpec.step x y y ys (Fbm.seqHead (y :: ys))
          (Spec.drop (A := x) (R := [y]) (qq := []) (acts := [])
            (defs := defs))
          (ih (by simp))
      cases ys with
      | nil => exact hstep
      | cons z zs => exact hstep

theorem reduceFn_drop_eq_seqHead {defs : Defs} (E : List Int) (hE : E ≠ []) :
    Fbm.reduceFn [Tok.drop] defs E = Fbm.seqHead E :=
  Fbm.reduceFn_eq_of_spec (reduceSpec_drop_seqHead E hE)

theorem seqTail_eq_reverse_tail_reverse (E : List Int) :
    Fbm.seqTail E = ((List.reverse E).tail).reverse := by
  induction E using List.reverseRecOn with
  | nil => rfl
  | append_singleton T H _ =>
    rw [Fbm.seqTail_append_singleton]
    simp

macro "head_x21_proof" : tactic => `(tactic| fbm_unscoped (
  have hbodyDrop : ∀ (A B : Int) (R0 qq0 : Stack), ∃ (C : Int),
      Spec [Tok.drop]
        (fun st qu _ _ acts d => st = B :: A :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = C :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) :=
    fun A B R0 qq0 => ⟨A, Spec.drop (A := B) (R := A :: R0) (qq := qq0)
      (acts := []) (defs := defs)⟩
  have hreduce : SpecExact (reduce_x21Prog self_times)
      (fun s q _ _ acts d => s = lit0 :: E ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = [Fbm.reduceFn [Tok.drop] defs E] ∧
        q' = qq ∧ acts' = [] ∧ d' = defs) :=
    reduce_x21_effect defs lit0 E (by omega) qq self__x5floop self_loop
      self_reduce_x21 self_times _x5floop_lit0 _x5floop_lit1 [Tok.drop]
      hself__x5floop hself_loop hself_reduce_x21 hself_times
      hlookup_x5floopLit0 hlookup_x5floopLit1 hlookupLit0 hbodyDrop
  refine SpecExact.push_head (n := lit0) ?_
  refine SpecExact.call_head hself_reduce_x21 hreduce ?_
  apply SpecExact.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨?_, hq, ha, hd⟩
  have hne : E ≠ [] := by
    intro hE
    subst hE
    simp at hw
  rw [reduceFn_drop_eq_seqHead E hne] at hs
  exact hs
))

theorem reverse_eq_seqHead_cons_tail (E : List Int) (hE : E ≠ []) :
    List.reverse E = Fbm.seqHead E :: (List.reverse E).tail := by
  induction E using List.reverseRecOn with
  | nil => exact absurd rfl hE
  | append_singleton T H _ =>
    rw [Fbm.seqHead_append_singleton]
    simp

macro "tail_x21_proof" : tactic => `(tactic| fbm_unscoped (
  have hrev : ∀ (R0 : Stack) (qq0 : Stack),
      SpecExact (reverse_x21Prog reverse_x21_lit0 reverse_x21_lit1)
        (fun s q _ _ acts d => s = R0 ∧ q = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = (List.reverse R0) ++ [] ∧
          q' = qq0 ∧ acts' = [] ∧ d' = defs) :=
    fun R0 qq0 => reverse_x21_effect defs R0 qq0 self_pushtop
      self_reverse_x21 reverse_x21_lit0 reverse_x21_lit1 pushtop_lit0
      pushtop_lit1 hself_pushtop hself_reverse_x21
      hlookupreverse_x21Lit0 hlookupreverse_x21Lit1 hlookuppushtopLit0
      hlookuppushtopLit1
  have hrevE : SpecExact (reverse_x21Prog reverse_x21_lit0 reverse_x21_lit1)
      (fun s q _ _ acts d => s = E ∧ q = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Fbm.seqHead E :: (List.reverse E).tail ∧
        q' = qq ∧ acts' = [] ∧ d' = defs) := by
    refine SpecExact.conseq (hrev E qq) (fun s q inp orc acts d hpre => hpre) ?_
    intro s' q' acts' d' hpost
    obtain ⟨hs, hq, ha, hd⟩ := hpost
    refine ⟨?_, hq, ha, hd⟩
    have hne : E ≠ [] := by
      intro hE
      subst hE
      simp at hw
    rw [hs, List.append_nil]
    conv_lhs => rw [reverse_eq_seqHead_cons_tail E hne]
  refine SpecExact.call_head hself_reverse_x21 hrevE ?_
  refine SpecExact.drop_head ?_
  refine SpecExact.call_head hself_reverse_x21
    (hrev ((List.reverse E).tail) qq) ?_
  apply SpecExact.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨?_, hq, ha, hd⟩
  rw [seqTail_eq_reverse_tail_reverse]
  simpa using hs
))

macro "map_x21_proof" : tactic => `(tactic| fbm_unscoped (
  have hmapFnCons : ∀ (x : Int) (xs : List Int) (R0 qq0 : Stack),
      ∃ (b : Int), Fbm.mapFn B_body defs (x :: xs) = b :: Fbm.mapFn B_body defs xs ∧
        Spec B_body
          (fun st qu _ _ acts d => st = x :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
          (fun s' q' acts' d' => s' = b :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
    intro x xs R0 qq0
    obtain ⟨b, hb⟩ := hbodyB x R0 qq0
    obtain ⟨b0, hb0⟩ := hbodyB x [] []
    have hbb : b = b0 := by
      -- framed body value is frame-independent (determinism via Spec)
      obtain ⟨f1, s1, q1, a1, d1, ⟨hs1, hq1, ha1, hd1⟩, he1⟩ :=
        hb [] [] [] [] [] defs (x :: R0) qq0 ⟨rfl, rfl, rfl, rfl⟩
      obtain ⟨f2, s2, q2, a2, d2, ⟨hs2, hq2, ha2, hd2⟩, he2⟩ :=
        hb0 R0 qq0 [] [] [] defs [x] [] ⟨rfl, rfl, rfl, rfl⟩
      have he1' := he1 [] []
      have he2' := he2 [] []
      simp only [List.append_nil, List.nil_append, List.cons_append] at he1' he2'
      rw [hs1, hq1, ha1, hd1] at he1'
      rw [hs2, hq2, ha2, hd2] at he2'
      have hm1 := execQ_ok_mono (Nat.le_max_left f1 f2) B_body (x :: R0) qq0
        [] [] [] defs (b :: R0) qq0 [] defs he1'
      have hm2 := execQ_ok_mono (Nat.le_max_right f1 f2) B_body (x :: R0) qq0
        [] [] [] defs (b0 :: R0) qq0 [] defs he2'
      rw [hm1] at hm2
      injection hm2 with hout _
      injection hout with hst _
      injection hst
    obtain ⟨ys, hys⟩ := mapSpec_exists_of_total hbodyB xs
    refine ⟨b, ?_, hb⟩
    rw [hbb]
    rw [Fbm.mapFn_eq_of_spec (Fbm.mapSpec.cons x b0 xs ys hb0 hys),
      Fbm.mapFn_eq_of_spec hys]
  have h__map : ∀ (xs : List Int) (x : Int) (qq0 : Stack),
      SpecExact (_x5f__mapProg _x5f__map_lit0)
        (fun s q _ _ acts d => s = QB :: x :: xs ∧ q = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = QB :: x :: Fbm.mapFn B_body defs xs ∧
          q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
    intro xs
    induction xs with
    | nil =>
      intro x qq0
      refine SpecExact.depth_head ?_
      refine SpecExact.push_head (n := 2) ?_
      refine SpecExact.gt_head ?_
      refine SpecExact.push_head (n := _x5f__map_lit0) ?_
      refine SpecExact.cond_zero_head (qv := _x5f__map_lit0) (by simp) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      refine ⟨?_, hq, ha, hd⟩
      rw [mapFn_nil]
      simpa using hs
    | cons y ys ih =>
      intro x qq0
      obtain ⟨b, hcons, hb⟩ := hmapFnCons y ys (Fbm.mapFn B_body defs ys)
        (QB :: x :: qq0)
      have hf : (if ((QB :: x :: y :: ys).length : Int) > 2 then (1:Int) else 0) ≠ 0 := by
        have hgt : (2:Int) < ((QB :: x :: y :: ys).length : Int) := by
          simp only [List.length_cons, Nat.cast_add, Nat.cast_one]; omega
        rw [if_pos hgt]; norm_num
      refine SpecExact.depth_head ?_
      refine SpecExact.push_head (n := 2) ?_
      refine SpecExact.gt_head ?_
      refine SpecExact.push_head (n := _x5f__map_lit0) ?_
      refine SpecExact.cond_nonzero_head (qv := _x5f__map_lit0)
        (S := QB :: x :: Fbm.mapFn B_body defs (y :: ys)) (defs' := defs) hf
        hlookup_x5f__mapLit0 ?_ ?_
      · refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.call_head hself__x5f__map (ih y (x :: qq0)) ?_
        refine SpecExact.dup_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.eval_head hlookupQB (Spec.toExact hb) ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.swap_head ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        refine ⟨?_, hq, ha, hd⟩
        rw [hcons]
        exact hs
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
  by_cases hA : A = []
  · subst hA
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 1) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_zero_head (qv := lit2) (by simp) ?_
    refine SpecExact.drop_head (A := lit0) ?_
    refine SpecExact.eval_head hlookupLit1
      (SpecExact.drop (A := QB) (R := []) (qq := qq) (acts := []) (defs := defs)) ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    refine ⟨?_, hq, ha, hd⟩
    rw [mapFn_nil]
    simpa using hs
  · obtain ⟨x, xs, rfl⟩ : ∃ x xs, A = x :: xs := by
      cases A with
      | nil => exact absurd rfl hA
      | cons a b => exact ⟨a, b, rfl⟩
    obtain ⟨b, hcons, hb⟩ := hmapFnCons x xs (Fbm.mapFn B_body defs xs) qq
    have hf : (if ((QB :: x :: xs).length : Int) > 1 then (1:Int) else 0) ≠ 0 := by
      have hgt : (1:Int) < ((QB :: x :: xs).length : Int) := by
        simp only [List.length_cons, Nat.cast_add, Nat.cast_one]; omega
      rw [if_pos hgt]; norm_num
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 1) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit0) ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.cond_nonzero_head (qv := lit2) hf hlookupLit2
      (SpecExact.swap (X := lit1) (Y := lit0) (R := QB :: x :: xs) (qq := qq)) ?_
    refine SpecExact.drop_head (A := lit1) ?_
    have hbody0 : SpecExact ([Tok.call self__x5f__map] ++ [Tok.eval])
        (fun s q _ _ acts d => s = QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Fbm.mapFn B_body defs (x :: xs) ∧
          q' = qq ∧ acts' = [] ∧ d' = defs) := by
      refine SpecExact.call_head hself__x5f__map (h__map xs x qq) ?_
      refine SpecExact.eval_head hlookupQB (Spec.toExact hb) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      refine ⟨?_, hq, ha, hd⟩
      rw [hcons]
      exact hs
    refine SpecExact.eval_head hlookupLit0 hbody0 ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    exact ⟨by simpa using hs, hq, ha, hd⟩
))

macro "filter_x21_proof" : tactic => `(tactic| fbm_unscoped (
  have hfilterFnCons : ∀ (x : Int) (xs : List Int) (R0 qq0 : Stack),
      ∃ (b : Int),
        Fbm.filterFn B_body defs (x :: xs) =
          (if b = 0 then Fbm.filterFn B_body defs xs
           else x :: Fbm.filterFn B_body defs xs) ∧
        Spec B_body
          (fun st qu _ _ acts d => st = x :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
          (fun s' q' acts' d' => s' = b :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
    intro x xs R0 qq0
    obtain ⟨b, hb⟩ := hbodyB x R0 qq0
    obtain ⟨b0, hb0⟩ := hbodyB x [] []
    have hbb : b = b0 := by
      obtain ⟨f1, s1, q1, a1, d1, ⟨hs1, hq1, ha1, hd1⟩, he1⟩ :=
        hb [] [] [] [] [] defs (x :: R0) qq0 ⟨rfl, rfl, rfl, rfl⟩
      obtain ⟨f2, s2, q2, a2, d2, ⟨hs2, hq2, ha2, hd2⟩, he2⟩ :=
        hb0 R0 qq0 [] [] [] defs [x] [] ⟨rfl, rfl, rfl, rfl⟩
      have he1' := he1 [] []
      have he2' := he2 [] []
      simp only [List.append_nil, List.nil_append, List.cons_append] at he1' he2'
      rw [hs1, hq1, ha1, hd1] at he1'
      rw [hs2, hq2, ha2, hd2] at he2'
      have hm1 := execQ_ok_mono (Nat.le_max_left f1 f2) B_body (x :: R0) qq0
        [] [] [] defs (b :: R0) qq0 [] defs he1'
      have hm2 := execQ_ok_mono (Nat.le_max_right f1 f2) B_body (x :: R0) qq0
        [] [] [] defs (b0 :: R0) qq0 [] defs he2'
      rw [hm1] at hm2
      injection hm2 with hout _
      injection hout with hst _
      injection hst
    obtain ⟨ys, hys⟩ := filterSpec_exists_of_total hbodyB xs
    refine ⟨b, ?_, hb⟩
    by_cases hbz : b = 0
    · rw [if_pos hbz]
      have hb0z : b0 = 0 := by rw [← hbb]; exact hbz
      subst hb0z
      rw [Fbm.filterFn_eq_of_spec (Fbm.filterSpec.drop x xs ys hb0 hys),
        Fbm.filterFn_eq_of_spec hys]
    · rw [if_neg hbz]
      rw [← hbb] at hb0
      rw [Fbm.filterFn_eq_of_spec
        (Fbm.filterSpec.keep x b xs ys hbz hb0 hys),
        Fbm.filterFn_eq_of_spec hys]
  have h__filter : ∀ (xs : List Int) (x : Int) (qq0 : Stack),
      SpecExact (_x5f__filterProg _x5f__filter_lit0 _x5f__filter_lit1)
        (fun s q _ _ acts d => s = QB :: x :: xs ∧ q = qq0 ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = QB :: x :: Fbm.filterFn B_body defs xs ∧
          q' = qq0 ∧ acts' = [] ∧ d' = defs) := by
    intro xs
    induction xs with
    | nil =>
      intro x qq0
      refine SpecExact.depth_head ?_
      refine SpecExact.push_head (n := 2) ?_
      refine SpecExact.gt_head ?_
      refine SpecExact.push_head (n := _x5f__filter_lit1) ?_
      refine SpecExact.cond_zero_head (qv := _x5f__filter_lit1) (by simp) ?_
      apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd⟩ := hpre
      refine ⟨?_, hq, ha, hd⟩
      rw [filterFn_nil]
      simpa using hs
    | cons y ys ih =>
      intro x qq0
      obtain ⟨b, hcons, hb⟩ := hfilterFnCons y ys
        (QB :: y :: Fbm.filterFn B_body defs ys) (x :: qq0)
      have hf : (if ((QB :: x :: y :: ys).length : Int) > 2 then (1:Int) else 0) ≠ 0 := by
        have hgt : (2:Int) < ((QB :: x :: y :: ys).length : Int) := by
          simp only [List.length_cons, Nat.cast_add, Nat.cast_one]; omega
        rw [if_pos hgt]; norm_num
      refine SpecExact.depth_head ?_
      refine SpecExact.push_head (n := 2) ?_
      refine SpecExact.gt_head ?_
      refine SpecExact.push_head (n := _x5f__filter_lit1) ?_
      refine SpecExact.cond_nonzero_head (qv := _x5f__filter_lit1)
        (S := QB :: x :: Fbm.filterFn B_body defs (y :: ys)) (defs' := defs) hf
        hlookup_x5f__filterLit1 ?_ ?_
      · refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.call_head hself__x5f__filter (ih y (x :: qq0)) ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.dup_head ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.dup_head ?_
        refine SpecExact.qpull_head ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.eval_head hlookupQB (Spec.toExact hb) ?_
        refine SpecExact.push_head (n := 0) ?_
        refine SpecExact.eq_head ?_
        refine SpecExact.push_head (n := _x5f__filter_lit0) ?_
        by_cases hbz : b = 0
        · have hflag : (if b = 0 then (1:Int) else 0) ≠ 0 := by
            rw [if_pos hbz]; norm_num
          refine SpecExact.cond_nonzero_head (qv := _x5f__filter_lit0) hflag
            hlookup_x5f__filterLit0
            (Spec.toExact (nip_effect defs y QB
              (Fbm.filterFn B_body defs ys) (x :: qq0))) ?_
          refine SpecExact.qpull_head ?_
          refine SpecExact.swap_head ?_
          apply SpecExact.nil_close
          intro s q inp orc acts d hpre
          obtain ⟨hs, hq, ha, hd⟩ := hpre
          refine ⟨?_, hq, ha, hd⟩
          rw [hcons, if_pos hbz]
          exact hs
        · have hflag : (if b = 0 then (1:Int) else 0) = 0 := if_neg hbz
          refine SpecExact.cond_zero_head (qv := _x5f__filter_lit0) hflag ?_
          refine SpecExact.qpull_head ?_
          refine SpecExact.swap_head ?_
          apply SpecExact.nil_close
          intro s q inp orc acts d hpre
          obtain ⟨hs, hq, ha, hd⟩ := hpre
          refine ⟨?_, hq, ha, hd⟩
          rw [hcons, if_neg hbz]
          exact hs
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
  by_cases hA : A = []
  · subst hA
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 1) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit3) ?_
    refine SpecExact.cond_zero_head (qv := lit3) (by simp) ?_
    refine SpecExact.drop_head (A := lit1) ?_
    refine SpecExact.eval_head hlookupLit2
      (SpecExact.drop (A := QB) (R := []) (qq := qq) (acts := []) (defs := defs)) ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    refine ⟨?_, hq, ha, hd⟩
    rw [filterFn_nil]
    simpa using hs
  · obtain ⟨x, xs, rfl⟩ : ∃ x xs, A = x :: xs := by
      cases A with
      | nil => exact absurd rfl hA
      | cons a b => exact ⟨a, b, rfl⟩
    obtain ⟨b, hcons, hb⟩ := hfilterFnCons x xs
      (x :: Fbm.filterFn B_body defs xs) qq
    have hf : (if ((QB :: x :: xs).length : Int) > 1 then (1:Int) else 0) ≠ 0 := by
      have hgt : (1:Int) < ((QB :: x :: xs).length : Int) := by
        simp only [List.length_cons, Nat.cast_add, Nat.cast_one]; omega
      rw [if_pos hgt]; norm_num
    refine SpecExact.depth_head ?_
    refine SpecExact.push_head (n := 1) ?_
    refine SpecExact.gt_head ?_
    refine SpecExact.push_head (n := lit1) ?_
    refine SpecExact.push_head (n := lit2) ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpush_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.qpull_head ?_
    refine SpecExact.swap_head ?_
    refine SpecExact.push_head (n := lit3) ?_
    refine SpecExact.cond_nonzero_head (qv := lit3) hf hlookupLit3
      (SpecExact.swap (X := lit2) (Y := lit1) (R := QB :: x :: xs) (qq := qq)) ?_
    refine SpecExact.drop_head (A := lit2) ?_
    have hbody0 : SpecExact
        ([Tok.call self__x5f__filter] ++ [Tok.qpush, Tok.dup, Tok.qpull,
          Tok.eval, Tok.push 0, Tok.eq, Tok.push lit0, Tok.cond])
        (fun s q _ _ acts d => s = QB :: x :: xs ∧ q = qq ∧ acts = [] ∧ d = defs)
        (fun s' q' acts' d' => s' = Fbm.filterFn B_body defs (x :: xs) ∧
          q' = qq ∧ acts' = [] ∧ d' = defs) := by
      refine SpecExact.call_head hself__x5f__filter (h__filter xs x qq) ?_
      refine SpecExact.qpush_head ?_
      refine SpecExact.dup_head ?_
      refine SpecExact.qpull_head ?_
      refine SpecExact.eval_head hlookupQB (Spec.toExact hb) ?_
      refine SpecExact.push_head (n := 0) ?_
      refine SpecExact.eq_head ?_
      refine SpecExact.push_head (n := lit0) ?_
      by_cases hbz : b = 0
      · have hflag : (if b = 0 then (1:Int) else 0) ≠ 0 := by
          rw [if_pos hbz]; norm_num
        refine SpecExact.cond_nonzero_head (qv := lit0) hflag hlookupLit0
          (SpecExact.drop (A := x) (R := Fbm.filterFn B_body defs xs)
            (qq := qq) (acts := []) (defs := defs)) ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        refine ⟨?_, hq, ha, hd⟩
        rw [hcons, if_pos hbz]
        exact hs
      · have hflag : (if b = 0 then (1:Int) else 0) = 0 := if_neg hbz
        refine SpecExact.cond_zero_head (qv := lit0) hflag ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        refine ⟨?_, hq, ha, hd⟩
        rw [hcons, if_neg hbz]
        exact hs
    refine SpecExact.eval_head hlookupLit1 hbody0 ?_
    apply SpecExact.nil_close
    intro s q inp orc acts d hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    exact ⟨by simpa using hs, hq, ha, hd⟩
))


/-- Compose a sequence quotation `QB` (pushes `Out`) with a helper
    quotation `lit0` (exact contract `Out → Out2`): the
    `[helper] compose` head of `first`/`tail`/`reverse`. -/
theorem composeHelperSpec {defs : Defs} {QB : Int} {rest qq : Stack}
    {lit0 lit1 lit2 : Int} {B_body helperBody : List Tok}
    {Out Out2 : Stack}
    (hlookupLit0 : dispatchBody defs lit0 = some helperBody)
    (hlookupLit1 : dispatchBody defs lit1 = some [Tok.eval])
    (hlookupLit2 : dispatchBody defs lit2 =
      some [Tok.push lit1, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval])
    (hlookupQB : dispatchBody defs QB = some B_body)
    (hbodyOut : ∀ qq0 : Stack, SpecExact B_body
      (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
        acts' = [] ∧ d' = defs))
    (hhelperOut : ∀ qq0 : Stack, SpecExact helperBody
      (fun st qu _ _ acts d => st = Out ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
        acts' = [] ∧ d' = defs)) :
    Spec [Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons]
      (fun s q _ _ a d => s = QB :: rest ∧ q = qq ∧ a = [] ∧ d = defs)
      (fun s' q' a d' => ∃ compCode, s' = compCode :: rest ∧ q' = qq ∧
        a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
        ∃ compBody, dispatchBody d' compCode = some compBody ∧
          ∀ qq0 : Stack, SpecExact compBody
            (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = d')
            (fun s'' q'' acts' d'' => s'' = Out2 ∧ q'' = qq0 ∧
              acts' = [] ∧ d'' = d')) := by
  refine Spec.push_head (n := lit0) ?_
  refine Spec.push_head (n := lit2) ?_
  refine Spec.cons_head ?_
  refine Spec.cons_head ?_
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  refine ⟨(256 + (defs ++ [[Tok.push lit0, Tok.call lit2]]).length : Int),
    hs, hq, ha,
    ⟨[[Tok.push lit0, Tok.call lit2],
      [Tok.push QB, Tok.call (256 + defs.length : Int)]], by rw [hd]; simp⟩,
    [Tok.push QB, Tok.call (256 + defs.length : Int)], ?_, ?_⟩
  · rw [hd]; exact dispatchBody_of_lookup (lookup_append_length _ _)
  · intro qq0
    refine SpecExact.push_head (n := QB) ?_
    refine SpecExact.call_head (defs' := d) (S := Out2)
      (body := [Tok.push lit0, Tok.call lit2]) ?_ ?_ ?_
    · rw [hd]; exact dispatchBody_of_lookup (lookup_ext (lookup_append_length defs _))
    · refine SpecExact.push_head (n := lit0) ?_
      refine SpecExact.call_head (defs' := d) (S := Out2)
        (body := [Tok.push lit1, Tok.swap, Tok.qpush, Tok.eval,
          Tok.qpull, Tok.eval]) ?_ ?_ ?_
      · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit2)
      · refine SpecExact.push_head (n := lit1) ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.eval_head (qv := lit1) (body := [Tok.eval])
          (S := Out) (defs' := d) ?_ ?_ ?_
        · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit1)
        · refine SpecExact.eval_head (qv := QB) (body := B_body)
            (S := Out) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupQB)
          · refine SpecExact.conseq
              (SpecExact.contract_ext_exact
                (extra := [[Tok.push lit0, Tok.call lit2],
                  [Tok.push QB, Tok.call (256 + defs.length : Int)]])
                (hbodyOut (lit0 :: qq0)))
              (fun s q inp orc acts d hpre => by
                obtain ⟨hs, hq, ha, hd'⟩ := hpre
                exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
            intro s' q' acts' d' hpost
            obtain ⟨hs, hq, ha, hd'⟩ := hpost
            exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
          · apply SpecExact.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd'⟩ := hpre
            exact ⟨hs, hq, ha, hd'⟩
        · refine SpecExact.qpull_head ?_
          refine SpecExact.eval_head (qv := lit0) (body := helperBody)
            (S := Out2) (defs' := d) ?_ ?_ ?_
          · rw [hd]; exact dispatchBody_ext (dispatchBody_ext hlookupLit0)
          · refine SpecExact.conseq
              (SpecExact.contract_ext_exact
                (extra := [[Tok.push lit0, Tok.call lit2],
                  [Tok.push QB, Tok.call (256 + defs.length : Int)]])
                (hhelperOut qq0))
              (fun s q inp orc acts d hpre => by
                obtain ⟨hs, hq, ha, hd'⟩ := hpre
                exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
            intro s' q' acts' d' hpost
            obtain ⟨hs, hq, ha, hd'⟩ := hpost
            exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
          · apply SpecExact.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd'⟩ := hpre
            exact ⟨hs, hq, ha, hd'⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd'⟩ := hpre
        exact ⟨hs, hq, ha, hd'⟩
    · apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd'⟩ := hpre
      exact ⟨hs, hq, ha, hd'⟩

/-- Compose a sequence quotation `QB` (pushes `Out`) with a consed
    helper quotation `[helper] cons` over `QC`: the
    `[map!] cons compose` / `[filter!] cons compose` head. The
    helper contract is for the consed body `[push QC, call lit0]`. -/
theorem composeConsHelperSpec {defs : Defs} {QB QC : Int} {rest qq : Stack}
    {lit0 lit1 lit2 : Int} {B_body : List Tok}
    {Out Out2 : Stack}
    (hlookupLit1 : dispatchBody defs lit1 = some [Tok.eval])
    (hlookupLit2 : dispatchBody defs lit2 =
      some [Tok.push lit1, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval])
    (hlookupQB : dispatchBody defs QB = some B_body)
    (hbodyOut : ∀ qq0 : Stack, SpecExact B_body
      (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Out ∧ q' = qq0 ∧
        acts' = [] ∧ d' = defs))
    (hhelperOut : ∀ qq0 : Stack, SpecExact [Tok.push QC, Tok.call lit0]
      (fun st qu _ _ acts d => st = Out ∧ qu = qq0 ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
        acts' = [] ∧ d' = defs)) :
    Spec [Tok.push lit0, Tok.cons, Tok.push lit2, Tok.cons, Tok.cons]
      (fun s q _ _ a d => s = QC :: QB :: rest ∧ q = qq ∧ a = [] ∧ d = defs)
      (fun s' q' a d' => ∃ compCode, s' = compCode :: rest ∧ q' = qq ∧
        a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
        ∃ compBody, dispatchBody d' compCode = some compBody ∧
          ∀ qq0 : Stack, SpecExact compBody
            (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧ d = d')
            (fun s'' q'' acts' d'' => s'' = Out2 ∧ q'' = qq0 ∧
              acts' = [] ∧ d'' = d')) := by
  refine Spec.push_head (n := lit0) ?_
  refine Spec.cons_head ?_
  refine Spec.push_head (n := lit2) ?_
  refine Spec.cons_head ?_
  refine Spec.cons_head ?_
  apply Spec.nil_close
  intro s q inp orc acts d hpre
  obtain ⟨hs, hq, ha, hd⟩ := hpre
  -- cons allocations, in order: compA, compB, compCode bodies
  refine ⟨(256 + (defs ++ [[Tok.push QC, Tok.call lit0],
      [Tok.push (256 + defs.length : Int), Tok.call lit2]]).length : Int),
    by simpa [List.append_assoc] using hs, hq, ha,
    ⟨[[Tok.push QC, Tok.call lit0],
      [Tok.push (256 + defs.length : Int), Tok.call lit2],
      [Tok.push QB,
        Tok.call (256 + (defs ++ [[Tok.push QC, Tok.call lit0]]).length : Int)]],
      by rw [hd]; simp⟩,
    [Tok.push QB,
      Tok.call (256 + (defs ++ [[Tok.push QC, Tok.call lit0]]).length : Int)],
    ?_, ?_⟩
  · rw [hd]
    convert dispatchBody_of_lookup (lookup_append_length _ _) using 2
    simp [List.length_append]
  · intro qq0
    refine SpecExact.push_head (n := QB) ?_
    refine SpecExact.call_head (defs' := d) (S := Out2)
      (body := [Tok.push (256 + defs.length : Int), Tok.call lit2]) ?_ ?_ ?_
    · rw [hd]
      exact dispatchBody_of_lookup
        (lookup_ext (lookup_append_length _ _))
    · refine SpecExact.push_head (n := (256 + defs.length : Int)) ?_
      refine SpecExact.call_head (defs' := d) (S := Out2)
        (body := [Tok.push lit1, Tok.swap, Tok.qpush, Tok.eval,
          Tok.qpull, Tok.eval]) ?_ ?_ ?_
      · rw [hd]; exact dispatchBody_ext (dispatchBody_ext (dispatchBody_ext hlookupLit2))
      · refine SpecExact.push_head (n := lit1) ?_
        refine SpecExact.swap_head ?_
        refine SpecExact.qpush_head ?_
        refine SpecExact.eval_head (qv := lit1) (body := [Tok.eval])
          (S := Out) (defs' := d) ?_ ?_ ?_
        · rw [hd]
          exact dispatchBody_ext (dispatchBody_ext (dispatchBody_ext hlookupLit1))
        · refine SpecExact.eval_head (qv := QB) (body := B_body)
            (S := Out) (defs' := d) ?_ ?_ ?_
          · rw [hd]
            exact dispatchBody_ext (dispatchBody_ext (dispatchBody_ext hlookupQB))
          · refine SpecExact.conseq
              (SpecExact.contract_ext_exact
                (extra := [[Tok.push QC, Tok.call lit0],
                  [Tok.push (256 + defs.length : Int), Tok.call lit2],
                  [Tok.push QB, Tok.call
                    (256 + (defs ++ [[Tok.push QC, Tok.call lit0]]).length : Int)]])
                (hbodyOut ((256 + defs.length : Int) :: qq0)))
              (fun s q inp orc acts d hpre => by
                obtain ⟨hs, hq, ha, hd'⟩ := hpre
                exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
            intro s' q' acts' d' hpost
            obtain ⟨hs, hq, ha, hd'⟩ := hpost
            exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
          · apply SpecExact.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd'⟩ := hpre
            exact ⟨hs, hq, ha, hd'⟩
        · refine SpecExact.qpull_head ?_
          refine SpecExact.eval_head (qv := (256 + defs.length : Int))
            (body := [Tok.push QC, Tok.call lit0])
            (S := Out2) (defs' := d) ?_ ?_ ?_
          · rw [hd]
            exact dispatchBody_of_lookup
              (lookup_ext (lookup_ext (lookup_append_length defs _)))
          · refine SpecExact.conseq
              (SpecExact.contract_ext_exact
                (extra := [[Tok.push QC, Tok.call lit0],
                  [Tok.push (256 + defs.length : Int), Tok.call lit2],
                  [Tok.push QB, Tok.call
                    (256 + (defs ++ [[Tok.push QC, Tok.call lit0]]).length : Int)]])
                (hhelperOut qq0))
              (fun s q inp orc acts d hpre => by
                obtain ⟨hs, hq, ha, hd'⟩ := hpre
                exact ⟨hs, hq, ha, by rw [hd', hd]; simp⟩) ?_
            intro s' q' acts' d' hpost
            obtain ⟨hs, hq, ha, hd'⟩ := hpost
            exact ⟨hs, hq, ha, by rw [hd, hd']; simp⟩
          · apply SpecExact.nil_close
            intro s q inp orc acts d hpre
            obtain ⟨hs, hq, ha, hd'⟩ := hpre
            exact ⟨hs, hq, ha, hd'⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd'⟩ := hpre
        exact ⟨hs, hq, ha, hd'⟩
    · apply SpecExact.nil_close
      intro s q inp orc acts d hpre
      obtain ⟨hs, hq, ha, hd'⟩ := hpre
      exact ⟨hs, hq, ha, hd'⟩


macro "tail_proof" : tactic => `(tactic| fbm_unscoped (
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (Out2 : Stack),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody Out2 hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  have hcomp := composeHelperSpec (rest := rest) (qq := qq) (Out := T ++ [H])
    (Out2 := Fbm.seqTail (T ++ [H]) ++ [])
    hlookupLit0 hlookupLit1 hlookupLit2 hlookupQB
    (fun qq0 => by
      refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
        (fun s q inp orc acts d hpre => hpre) ?_
      intro s' q' acts' d' hpost
      obtain ⟨hs, hq, ha, hd⟩ := hpost
      exact ⟨by simpa using hs, hq, ha, hd⟩)
    (fun qq0 => SpecExact.call hself_tail_x21
      (tail_x21_effect defs (T ++ [H]) (by simp) qq0
        self_pushtop self_reverse_x21 self_tail_x21
        pushtop_lit0 pushtop_lit1 reverse_x21_lit0 reverse_x21_lit1
        hself_pushtop hself_reverse_x21 hself_tail_x21
        hlookuppushtopLit0 hlookuppushtopLit1
        hlookupreverse_x21Lit0 hlookupreverse_x21Lit1))
  show Spec ([Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons] ++
      [Tok.call self_in]) _ _
  refine Spec.seqMid hcomp ?_
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
    hens⟩ := hpre
  rw [hdcomp] at hlookup hens
  refine Spec.conseq (hin compCode ecomp compBody _ hlookup hens)
    (fun s q inp orc acts d hpre => hpre) ?_
    Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
  intro s' q' acts' d' hpost
  obtain ⟨out_code, hs, hq, ha, hext, out_body, hlookup, hens⟩ := hpost
  refine ⟨out_code, hs, hq, ha, hext, out_body, hlookup, ?_⟩
  intro X qq0
  refine Spec.conseq (hens X qq0)
    (fun s q inp orc acts d hpre => hpre) ?_
  intro s'' q'' acts' d'' hpost
  obtain ⟨hs, hq, ha, hd⟩ := hpost
  refine ⟨?_, hq, ha, hd⟩
  rw [hs, Fbm.seqTail_append_singleton]
  simp
))

macro "first_proof" : tactic => `(tactic| fbm_unscoped (
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (Out2 : Stack),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody Out2 hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  have hcomp := composeHelperSpec (rest := rest) (qq := qq) (Out := T ++ [H])
    (Out2 := [Fbm.seqHead (T ++ [H])])
    hlookupLit0 hlookupLit1 hlookupLit2 hlookupQB
    (fun qq0 => by
      refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
        (fun s q inp orc acts d hpre => hpre) ?_
      intro s' q' acts' d' hpost
      obtain ⟨hs, hq, ha, hd⟩ := hpost
      exact ⟨by simpa using hs, hq, ha, hd⟩)
    (fun qq0 => SpecExact.call hself_head_x21
      (head_x21_effect defs (T ++ [H]) (by simp) qq0
        self__x5floop self_head_x21 self_loop self_reduce_x21 self_times
        head_x21_lit0 _x5floop_lit0 _x5floop_lit1
        hself__x5floop hself_head_x21 hself_loop hself_reduce_x21
        hself_times hlookuphead_x21Lit0
        hlookup_x5floopLit0 hlookup_x5floopLit1))
  show Spec ([Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons] ++
      [Tok.call self_in] ++ [Tok.eval]) _ _
  refine Spec.seqMid (p1 := [Tok.push lit0, Tok.push lit2, Tok.cons, Tok.cons]) hcomp ?_
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
    hens⟩ := hpre
  rw [hdcomp] at hlookup hens
  refine (Spec.seqMid (p1 := [Tok.call self_in])
    (hin compCode ecomp compBody _ hlookup hens) ?_)
    Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
  intro Rr3 qq3 inp3 orc3 acts3 defs3 s3 q3 hpre3
  obtain ⟨out_code, hs3, hq3, ha3, hext3, out_body, hlookup3,
    hens3⟩ := hpre3
  obtain ⟨fuel, s4, q4, a4, d4, hpost, hexec⟩ :=
    Spec.eval_post_code hlookup3 (hens3 rest qq)
      Rr3 qq3 inp3 orc3 acts3 defs3 s3 q3 ⟨hs3, hq3, ha3, rfl⟩
  obtain ⟨hs5, hq5, ha5, hd5⟩ := hpost
  refine ⟨fuel, s4, q4, a4, d4, ⟨?_, hq5, ha5, by rw [hd5]; exact hext3⟩,
    hexec⟩
  rw [Fbm.seqHead_append_singleton] at hs5
  simpa using hs5
))

macro "map_proof" : tactic => `(tactic| fbm_unscoped (
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (Out2 : Stack),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody Out2 hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  have hcomp := composeConsHelperSpec (rest := rest) (qq := qq) (Out := A)
    (Out2 := Fbm.mapFn C_body defs A ++ [])
    hlookupLit1 hlookupLit2 hlookupQB
    (fun qq0 => by
      refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
        (fun s q inp orc acts d hpre => hpre) ?_
      intro s' q' acts' d' hpost
      obtain ⟨hs, hq, ha, hd⟩ := hpost
      exact ⟨by simpa using hs, hq, ha, hd⟩)
    (fun qq0 => by
      refine SpecExact.push_head (n := QC) ?_
      refine SpecExact.call_head (S := Fbm.mapFn C_body defs A ++ []) (defs' := defs) hlookupLit0 ?_ ?_
      · refine SpecExact.call_head hself_map_x21
          (map_x21_effect defs QC A qq0
            self__x5f__map self_map_x21
            map_x21_lit0 map_x21_lit1 map_x21_lit2 _x5f__map_lit0 C_body
            hself__x5f__map hself_map_x21
            hlookupmap_x21Lit0 hlookupmap_x21Lit1 hlookupmap_x21Lit2
            hlookup_x5f__mapLit0 hlookupQC hbodyC) ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩)
  show Spec ([Tok.push lit0, Tok.cons, Tok.push lit2, Tok.cons, Tok.cons] ++
      [Tok.call self_in]) _ _
  refine Spec.seqMid hcomp ?_
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
    hens⟩ := hpre
  rw [hdcomp] at hlookup hens
  exact (hin compCode ecomp compBody _ hlookup hens)
    Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
))

macro "filter_proof" : tactic => `(tactic| fbm_unscoped (
  have hin : ∀ (compCode : Int) (ecomp : Defs) (compBody : List Tok)
      (Out2 : Stack),
      dispatchBody (defs ++ ecomp) compCode = some compBody →
      (∀ qq0 : Stack, SpecExact compBody
        (fun st qu _ _ acts d => st = [] ∧ qu = qq0 ∧ acts = [] ∧
          d = defs ++ ecomp)
        (fun s' q' acts' d' => s' = Out2 ∧ q' = qq0 ∧
          acts' = [] ∧ d' = defs ++ ecomp)) →
      Spec [Tok.call self_in]
        (fun s q _ _ a d => s = compCode :: rest ∧ q = qq ∧ a = [] ∧
          d = defs ++ ecomp)
        (fun s' q' a d' => ∃ out_code, s' = out_code :: rest ∧ q' = qq ∧
          a = [] ∧ (∃ extra : Defs, d' = defs ++ extra) ∧
          ∃ out_body, dispatchBody d' out_code = some out_body ∧
            ∀ (X qq0 : Stack), Spec out_body
              (fun st qu _ _ acts d => st = X ∧ qu = qq0 ∧ acts = [] ∧ d = d')
              (fun s'' q'' acts' d'' => s'' = Out2 ++ X ∧ q'' = qq0 ∧
                acts' = [] ∧ d'' = d')) := by
    intro compCode ecomp compBody Out2 hlookupcomp henscomp
    refine Spec.call_post (dispatchBody_ext hself_in) ?_
    intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
    obtain ⟨hs, hq, ha, hd⟩ := hpre
    obtain ⟨fuel, s1, q1, a1, dextra, hpost, hexec⟩ :=
      Spec.in_empty_ext (Fr := rest ++ Rr)
        (dispatchBody_ext hlookupinLit0) (dispatchBody_ext hlookupinLit1)
        (dispatchBody_ext hself_stack)
        (fun extra Fr0 qq0 =>
          stack_effect ((defs ++ ecomp) ++ extra) Fr0 qq0
            self__x5floop self_loop self_stack self_times stack_lit0
            _x5floop_lit0 _x5floop_lit1
            (dispatchBody_ext (dispatchBody_ext hself__x5floop))
            (dispatchBody_ext (dispatchBody_ext hself_loop))
            (dispatchBody_ext (dispatchBody_ext hself_stack))
            (dispatchBody_ext (dispatchBody_ext hself_times))
            (dispatchBody_ext (dispatchBody_ext hlookupstackLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit0))
            (dispatchBody_ext (dispatchBody_ext hlookup_x5floopLit1)))
        hlookupcomp henscomp
        qq2 inp orc acts0 defs0 (compCode :: (rest ++ Rr)) q0
        ⟨rfl, hq, ha, hd⟩
    obtain ⟨out_code, hs1, hq1, ha1, ⟨ein, hein⟩, hens⟩ := hpost
    refine ⟨fuel, out_code :: rest, q1, a1, dextra, ?_, ?_⟩
    · exact ⟨out_code, rfl, hq1, ha1,
        ⟨ecomp ++ ein, by rw [hein, List.append_assoc]⟩, hens⟩
    · intro inp1 orc1
      have hex := hexec inp1 orc1
      rw [hs1] at hex
      have hstack2 : s0 ++ Rr = compCode :: (rest ++ Rr) := by
        rw [hs]; simp [List.append_assoc]
      rw [hstack2]
      simpa [inProg, dipProg, slipProg, List.append_assoc] using hex
  have hcomp := composeConsHelperSpec (rest := rest) (qq := qq) (Out := A)
    (Out2 := Fbm.filterFn C_body defs A ++ [])
    hlookupLit1 hlookupLit2 hlookupQB
    (fun qq0 => by
      refine SpecExact.conseq (Spec.toExact (hbodyB [] qq0))
        (fun s q inp orc acts d hpre => hpre) ?_
      intro s' q' acts' d' hpost
      obtain ⟨hs, hq, ha, hd⟩ := hpost
      exact ⟨by simpa using hs, hq, ha, hd⟩)
    (fun qq0 => by
      refine SpecExact.push_head (n := QC) ?_
      refine SpecExact.call_head (S := Fbm.filterFn C_body defs A ++ []) (defs' := defs) hlookupLit0 ?_ ?_
      · refine SpecExact.call_head hself_filter_x21
          (filter_x21_effect defs QC A qq0
            self__x5f__filter self_filter_x21
            filter_x21_lit0 filter_x21_lit1 filter_x21_lit2 filter_x21_lit3
            _x5f__filter_lit0 _x5f__filter_lit1 C_body
            hself__x5f__filter hself_filter_x21
            hlookupfilter_x21Lit0 hlookupfilter_x21Lit1
            hlookupfilter_x21Lit2 hlookupfilter_x21Lit3
            hlookup_x5f__filterLit0 hlookup_x5f__filterLit1
            hlookupQC hbodyC) ?_
        apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩
      · apply SpecExact.nil_close
        intro s q inp orc acts d hpre
        obtain ⟨hs, hq, ha, hd⟩ := hpre
        exact ⟨hs, hq, ha, hd⟩)
  show Spec ([Tok.push lit0, Tok.cons, Tok.push lit2, Tok.cons, Tok.cons] ++
      [Tok.call self_in]) _ _
  refine Spec.seqMid hcomp ?_
  intro Rr qq2 inp orc acts0 defs0 s0 q0 hpre
  obtain ⟨compCode, hs, hq, ha, ⟨ecomp, hdcomp⟩, compBody, hlookup,
    hens⟩ := hpre
  rw [hdcomp] at hlookup hens
  exact (hin compCode ecomp compBody _ hlookup hens)
    Rr qq2 inp orc acts0 defs0 s0 q0 ⟨hs, hq, ha, hdcomp⟩
))
