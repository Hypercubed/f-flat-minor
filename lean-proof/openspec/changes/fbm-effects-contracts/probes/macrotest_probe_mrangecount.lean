import Fbm.Prover
import Fbm.Arith
import Fbm.EffectMacro
open scoped Fbm
def trueProg : List Tok := [Tok.push 1]
def falseProg : List Tok := [Tok.push 0]
def decProg : List Tok := [Tok.push 1] ++ [Tok.sub]
def incProg : List Tok := [Tok.push 1] ++ [Tok.add]
def predProg : List Tok := [Tok.dup] ++ decProg
def succProg : List Tok := [Tok.dup] ++ incProg
def slipProg : List Tok := [Tok.qpush] ++ [Tok.eval] ++ [Tok.qpull]
def swapdProg : List Tok := [Tok.qpush] ++ [Tok.swap] ++ [Tok.qpull]
def dupdProg : List Tok := [Tok.qpush] ++ [Tok.dup] ++ [Tok.qpull]
def drop2Prog : List Tok := [Tok.drop] ++ [Tok.drop]
def dipProg : List Tok := [Tok.swap] ++ slipProg
def dipdProg (lit0 : Int) : List Tok := [Tok.swap] ++ [Tok.push lit0] ++ dipProg
def digProg : List Tok := swapdProg ++ [Tok.swap]
def buryProg : List Tok := [Tok.swap] ++ swapdProg
def rotProg : List Tok := buryProg ++ [Tok.swap]
def overProg : List Tok := dupdProg ++ [Tok.swap]
def dup2Prog : List Tok := overProg ++ overProg
def runProg : List Tok := [Tok.dup] ++ slipProg
def nipProg : List Tok := [Tok.swap] ++ [Tok.drop]
def tuckProg : List Tok := [Tok.swap] ++ overProg
def sipProg : List Tok := overProg ++ slipProg
def sipdProg (lit0 : Int) : List Tok := [Tok.push lit0] ++ dipProg
def biProg (lit0 : Int) : List Tok := sipdProg lit0 ++ digProg ++ slipProg ++ [Tok.swap]
def bi2Prog (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.eval]
def zero_Prog : List Tok := [Tok.push 0] ++ [Tok.eq]
def notProg : List Tok := zero_Prog
def nz_Prog : List Tok := zero_Prog ++ notProg
def truthy_Prog : List Tok := nz_Prog
def falsey_Prog : List Tok := zero_Prog
def __Prog : List Tok := [Tok.eq] ++ notProg
def leProg : List Tok := [Tok.gt] ++ notProg
def geProg : List Tok := [Tok.lt] ++ notProg
def sort2Prog (lit0 : Int) : List Tok := dup2Prog ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.cond]
def andProg : List Tok := [Tok.mul] ++ truthy_Prog
def between_Prog (lit0 lit1 : Int) : List Tok := [Tok.push lit1] ++ dipProg ++ [Tok.swap] ++ dupdProg ++ [Tok.lt] ++ buryProg ++ [Tok.lt] ++ andProg
def bxorProg : List Tok := dup2Prog ++ [Tok.lnot] ++ [Tok.land] ++ rotProg ++ [Tok.lnot] ++ [Tok.land] ++ [Tok.lor]
def orProg : List Tok := [Tok.add] ++ truthy_Prog
def nandProg : List Tok := [Tok.mul] ++ zero_Prog
def norProg : List Tok := [Tok.add] ++ zero_Prog
def chooseProg (lit0 : Int) : List Tok := rotProg ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def branchProg (lit0 : Int) : List Tok := chooseProg lit0 ++ [Tok.eval]
def or_elseProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def and_alsoProg (lit0 lit1 lit2 lit3 : Int) : List Tok := [Tok.push lit0] ++ dipProg ++ [Tok.swap] ++ [Tok.push lit1] ++ [Tok.push lit2] ++ branchProg lit3
def empty_Prog : List Tok := [Tok.depth] ++ zero_Prog
def pushtopProg (lit0 lit1 : Int) : List Tok := [Tok.depth] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit1] ++ [Tok.cond]
def _loopProg (lit0 lit1 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit1] ++ [Tok.cond]
def loopProg (self__loop : Int) : List Tok := [Tok.call self__loop] ++ [Tok.drop]
def timesProg (self_loop : Int) : List Tok := [Tok.call self_loop] ++ [Tok.drop]
def seqProg (self_times : Int) : List Tok := [Tok.swap] ++ [Tok.call self_times]
def rangeProg (self_seq : Int) (lit0 : Int) : List Tok := overProg ++ [Tok.sub] ++ [Tok.push lit0] ++ [Tok.call self_seq]
def myrangeProg (self_seq : Int) (lit0 : Int) : List Tok := overProg ++ [Tok.sub] ++ [Tok.push lit0] ++ [Tok.call self_seq]
def countProg (self_seq : Int) (lit0 : Int) : List Tok := [Tok.push 0] ++ [Tok.swap] ++ incProg ++ [Tok.push lit0] ++ [Tok.call self_seq] ++ [Tok.drop]
def mycountProg (self_seq : Int) (lit0 : Int) : List Tok := [Tok.push 0] ++ [Tok.swap] ++ incProg ++ [Tok.push lit0] ++ [Tok.call self_seq] ++ [Tok.drop]
/- true: @effect == 1 -/
fbm_effect true_effect trueProg :  == 1

/- false: @effect == 0 -/
fbm_effect false_effect falseProg :  == 0

/- --: @effect N == N-1 -/
fbm_effect dec_effect decProg : N == (N-1)

/- ++: @effect N == N+1 -/
fbm_effect inc_effect incProg : N == (N+1)

/-- pred: @effect N == N N-1 -/
theorem pred_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (predProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (N-1) :: (N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [predProg]

/-- succ: @effect N == N N+1 -/
theorem succ_effect (defs : Defs) (N : Int) (rest : Stack) (qq : Stack) :
    Spec (succProg) (fun st qu _ _ acts d => st = (N) :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (N+1) :: (N) :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) := by
  fbm_verify [succProg]

/- slip: @effect ..R [..R -- ..S] B == ..S B -/
fbm_effect slip_effect slipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (B) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (B) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R Q B == .. S B

/- swapd: @effect A B C == B A C -/
fbm_effect swapd_effect swapdProg : A B C == B A C

/- dupd: @effect A B == A A B -/
fbm_effect dupd_effect dupdProg : A B == A A B

/- drop2: @effect A B == -/
fbm_effect drop2_effect drop2Prog : A B == 

/- dip: @effect ..R A [..R -- ..S] == ..S A -/
fbm_effect dip_effect dipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (A) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q == .. S A

/- dipd: @effect ..R A B [..R -- ..S] == ..S A B -/
fbm_effect dipd_effect dipdProg lit0 with (S : Stack) (lit0 : Int) (body : List Tok) (hlookupLit0 : lookup defs lit0 = some dipProg) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (A) :: (B) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: (B) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A B Q == .. S A B

/- dig: @effect A B C == B C A -/
fbm_effect dig_effect digProg : A B C == B C A

/- bury: @effect A B C == C A B -/
fbm_effect bury_effect buryProg : A B C == C A B

/- rot: @effect A B C == C B A -/
fbm_effect rot_effect rotProg : A B C == C B A

/- over: @effect A B == A B A -/
fbm_effect over_effect overProg : A B == A B A

/- dup2: @effect A B == A B A B -/
fbm_effect dup2_effect dup2Prog : A B == A B A B

/- run: @effect ..R [..R -- ..S] == ..S [..R -- ..S] -/
fbm_effect run_effect runProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = R ∧ qu = (Q) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (Q) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R Q == .. S Q

/- nip: @effect A B == B -/
fbm_effect nip_effect nipProg : A B == B

/- tuck: @effect A B == B A B -/
fbm_effect tuck_effect tuckProg : A B == B A B

/- sip: @effect ..R A [..R A -- ..S] == ..S A -/
fbm_effect sip_effect sipProg with (S : Stack) (body : List Tok) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q == .. S A

/- sipd: @effect ..R A [..R A -- ..S] C == ..S A C -/
fbm_effect sipd_effect sipdProg lit0 with (S : Stack) (lit0 : Int) (body : List Tok) (hlookupLit0 : lookup defs lit0 = some sipProg) (hlookup : lookup defs Q = some body) (hbody : Spec body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (C) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = (A) :: (C) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A Q C == .. S A C

/- bi: @effect ..R A [..R A --..S] [..R A --..T] ==..S ..T -/
fbm_effect bi_effect biProg lit0 with (lit0 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some sipProg) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (S1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (S1) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (T1) :: R ∧ q' = (S1) :: qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R S1 T1

/- bi2: @effect ..R A B [..R A B --..S] [..R A B --..T] ==..S ..T -/
fbm_effect bi2_effect bi2Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some dup2Prog) (hlookupLit1 : lookup defs lit1 = some [Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval, Tok.swap, Tok.qpush, Tok.swap, Tok.qpull]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (B) :: (A) :: (B) :: (A) :: R ∧ qu = (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (S1) :: (B) :: (A) :: R ∧ q' = (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (B) :: (A) :: (S1) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (T1) :: (S1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A B QB QC == .. R S1 T1

/- zero?: @effect N == N=0 -/
fbm_effect zero__effect zero_Prog : N == (if (N = 0) then 1 else 0)

/- not: @effect F == F=0 -/
fbm_effect not_effect notProg : F == (if (F = 0) then 1 else 0)

/- nz?: @effect N == N!=0 -/
fbm_effect nz__effect nz_Prog : N == (if (N ≠ 0) then 1 else 0)

/- truthy?: @effect N == N!=0 -/
fbm_effect truthy__effect truthy_Prog : N == (if (N ≠ 0) then 1 else 0)

/- falsey?: @effect N == N=0 -/
fbm_effect falsey__effect falsey_Prog : N == (if (N = 0) then 1 else 0)

/- !=: @effect A B == A!=B -/
fbm_effect ___effect __Prog with (C0 : Int) (hC0 : C0 = (if (A ≠ B) then 1 else 0)) : A B == C0

/- <=: @effect A B == F ensures F = if A > B then 0 else 1 -/
fbm_effect le_effect leProg with (C0 : Int) (hC0 : C0 = (if (A > B) then 0 else 1)) : A B == C0

/- >=: @effect A B == F ensures F = if A < B then 0 else 1 -/
fbm_effect ge_effect geProg with (C0 : Int) (hC0 : C0 = (if (A < B) then 0 else 1)) : A B == C0

/- sort2: @effect A B == X Y ensures X = if A < B then A else B ∧ Y = if A < B then B else A -/
fbm_effect sort2_effect sort2Prog lit0 with (lit0 : Int) (C0 : Int) (C1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hC0 : C0 = (if (A < B) then B else A)) (hC1 : C1 = (if (A < B) then A else B)) : .. R A B == .. R C1 C0

/- between?: @effect LO HI N == F ensures F = if LO < HI then (if LO < N ∧ N < HI then 1 else 0) else (if HI < N ∧ N < LO then 1 else 0) -/
fbm_effect between__effect between_Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupLit1 : lookup defs lit1 = some (sort2Prog lit0)) (C0 : Int) (hC0 : C0 = (if (LO < HI) then (if ((LO < N) ∧ (N < HI)) then 1 else 0) else (if ((HI < N) ∧ (N < LO)) then 1 else 0))) : .. R LO HI N == .. R C0

/- bxor: @effect A B == A⊕B -/
fbm_effect bxor_effect bxorProg : A B == (xor (A) (B))

/- and: @effect A B == A*B!=0 -/
fbm_effect and_effect andProg with (C0 : Int) (hC0 : C0 = (if ((A * B) ≠ 0) then 1 else 0)) : A B == C0

/- or: @effect A B == A+B!=0 -/
fbm_effect or_effect orProg with (C0 : Int) (hC0 : C0 = (if ((A + B) ≠ 0) then 1 else 0)) : A B == C0

/- nand: @effect A B == A*B=0 -/
fbm_effect nand_effect nandProg with (C0 : Int) (hC0 : C0 = (if ((A * B) = 0) then 1 else 0)) : A B == C0

/- nor: @effect A B == A+B=0 -/
fbm_effect nor_effect norProg with (C0 : Int) (hC0 : C0 = (if ((A + B) = 0) then 1 else 0)) : A B == C0

/- or_else: @effect ..R A [..R A -- B] [..R A -- C] ==..R F ensures F = if B != 0 then 1 else C -/
fbm_effect or_else_effect or_elseProg lit0 lit1 lit2 lit3 with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.drop, Tok.drop, Tok.push 1]) (hlookupLit2 : lookup defs lit2 = some [Tok.eval]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R (if (B1 ≠ 0) then 1 else C1)

/- and_also: @effect ..R A [..R A -- B] [..R A -- C] ==..R F ensures F = if B != 0 then C else 0 -/
fbm_effect and_also_effect and_alsoProg lit0 lit1 lit2 lit3 with (lit0 : Int) (lit1 : Int) (lit2 : Int) (lit3 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some [Tok.qpush, Tok.dup, Tok.qpull, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.swap]) (hlookupLit1 : lookup defs lit1 = some [Tok.eval]) (hlookupLit2 : lookup defs lit2 = some [Tok.drop, Tok.drop, Tok.push 0]) (hlookupLit3 : lookup defs lit3 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : Spec B_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = (A) :: (QC) :: qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (B1) :: R ∧ q' = (A) :: (QC) :: qq ∧ acts' = [] ∧ d' = defs)) (hbodyC : Spec C_body (fun st qu _ _ acts d => st = (A) :: R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (C1) :: R ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R A QB QC == .. R (if (B1 ≠ 0) then C1 else 0)

/- choose: @effect F A B == X ensures X = if F != 0 then A else B -/
fbm_effect choose_effect chooseProg lit0 with (lit0 : Int) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) : .. R F A B == .. R (if (F ≠ 0) then A else B)

/- branch: @effect ..R F [..R -- ..S] [..R -- ..T] == ..S requires F != 0 -/
fbm_effect branch_effect_1 branchProg lit0 requires (F ≠ 0) with (lit0 : Int) (B1 C1 : List Tok) (S T : Stack) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B1) (hlookupQC : lookup defs QC = some C1) (hbody : Spec B1 (fun st qu _ _ acts d => st = R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = S ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R F QB QC == .. S

/- branch: @effect ..R F [..R -- ..S] [..R -- ..T] == ..T requires F == 0 -/
fbm_effect branch_effect_2 branchProg lit0 requires (F = 0) with (lit0 : Int) (B1 C1 : List Tok) (S T : Stack) (hlookupLit0 : lookup defs lit0 = some [Tok.swap]) (hlookupQB : lookup defs QB = some B1) (hlookupQC : lookup defs QC = some C1) (hbody : Spec C1 (fun st qu _ _ acts d => st = R ∧ qu = qq ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = T ∧ q' = qq ∧ acts' = [] ∧ d' = defs)) : .. R F QB QC == .. T

/- empty?: @effect ..R == ..R #R=0 -/
fbm_effect empty__effect empty_Prog exact : .. R == .. R (if ((R.length : Int) = 0) then 1 else 0)

/- pushtop: @effect ..R A == A ..R -/
fbm_effect pushtop_effect pushtopProg lit0 lit1 exact with (self_pushtop : Int) (lit0 lit1 : Int) (hself_pushtop : lookup defs self_pushtop = some (pushtopProg lit0 lit1)) (hlookupLit0 : lookup defs lit0 = some [Tok.call self_pushtop]) (hlookupLit1 : lookup defs lit1 = some [Tok.swap, Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull]) @by-induction R.length : .. R A == (R) ++ [(A)]

/- _loop: @effect A [X -- F X] N == iterates(F,N,A) [X -- F X] 0 when 0 <= N -/
fbm_effect _loop_effect _loopProg lit0 lit1 requires (0 <= N) with (self__loop : Int) (lit0 lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg lit0 lit1)) (hlookupLit0 : lookup defs lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookupLit1 : lookup defs lit1 = some [Tok.push 1, Tok.sub, Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) @by-induction N - 1 : A Q N == [(0)] ++ [(Q)] ++ (SpecHist2 F N.toNat A rest)

/- loop: @effect A [X -- F X] N == iterates(F,N,A) [X -- F X] when 0 <= N -/
fbm_effect loop_effect loopProg self__loop requires (0 <= N) with (self__loop : Int) (self_loop : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A Q N == [(Q)] ++ (SpecHist2 F N.toNat A rest)

/- times: @effect A [X -- F X] N == iterates(F,N,A) when 0 <= N -/
fbm_effect times_effect timesProg self_loop requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_times : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A Q N == SpecHist2 F N.toNat A rest

/- seq: @effect A N [X -- F X] == iterates(F,N,A) when 0 <= N -/
fbm_effect seq_effect seqProg self_times requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_seq : Int) (self_times : Int) (_loop_lit0 _loop_lit1 : Int) (F : Int → Int) (body : List Tok) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) (hbodyQ : ∀ (X : Int) (R qr : Stack), Spec body (fun st q0 _ _ acts d => st = X :: R ∧ q0 = qr ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (F X) :: X :: R ∧ q' = qr ∧ acts' = [] ∧ d' = defs)) (hlookupQ : lookup defs Q = some body) : A N Q == SpecHist2 F N.toNat A rest

/- range: @effect A B == intRange(A,B+1) when 0 <= B - A -/
fbm_effect range_effect rangeProg self_seq lit0 requires (0 <= (B - A)) with (self__loop : Int) (self_loop : Int) (self_range : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_range : lookup defs self_range = some (rangeProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hBA : ((B - A).toNat : Int) = B - A := Int.toNat_of_nonneg hw; have hAdd : A + (B - A) = B := (by omega); fbm_verify [rangeProg, over_effect, dupd_effect, succ_effect, inc_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : A B == (intRange A (B + 1)) ++ (rest)

/- myrange: @effect A B == intRange(A,B+1) when 0 <= B - A -/
fbm_effect myrange_effect myrangeProg self_seq lit0 requires (0 <= (B - A)) with (self__loop : Int) (self_loop : Int) (self_myrange : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_myrange : lookup defs self_myrange = some (myrangeProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hBA : ((B - A).toNat : Int) = B - A := Int.toNat_of_nonneg hw; have hAdd : A + (B - A) = B := (by omega); fbm_verify [myrangeProg, over_effect, dupd_effect, succ_effect, inc_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : A B == (intRange A (B + 1)) ++ (rest)

/- count: @effect N == intRange(0,N+1) when 0 <= N -/
fbm_effect count_effect countProg self_seq lit0 requires (0 <= N) with (self__loop : Int) (self_count : Int) (self_loop : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_count : lookup defs self_count = some (countProg self_seq lit0)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hN : (N + 1).toNat = N.toNat + 1 := (by omega); have hcast : ((N.toNat : Int)) = N := Int.toNat_of_nonneg hw; simp_all; fbm_verify [countProg, inc_effect, succ_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : N == (intRange 0 (N + 1)) ++ (rest)

/- mycount: @effect N == intRange(0,N+1) when 0 <= N -/
fbm_effect mycount_effect mycountProg self_seq lit0 requires (0 <= N) with (self__loop : Int) (self_loop : Int) (self_mycount : Int) (self_seq : Int) (self_times : Int) (lit0 : Int) (_loop_lit0 _loop_lit1 : Int) (hself__loop : lookup defs self__loop = some (_loopProg _loop_lit0 _loop_lit1)) (hself_loop : lookup defs self_loop = some (loopProg self__loop)) (hself_mycount : lookup defs self_mycount = some (mycountProg self_seq lit0)) (hself_seq : lookup defs self_seq = some (seqProg self_times)) (hself_times : lookup defs self_times = some (timesProg self_loop)) (hlookupLit0 : lookup defs lit0 = some succProg) (hlookup_loopLit0 : lookup defs _loop_lit0 = some [Tok.dup, Tok.qpush, Tok.eval, Tok.qpull]) (hlookup_loopLit1 : lookup defs _loop_lit1 = some [Tok.push 1, Tok.sub, Tok.push _loop_lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.call self__loop]) @by-proof (have hN : (N + 1).toNat = N.toNat + 1 := (by omega); have hcast : ((N.toNat : Int)) = N := Int.toNat_of_nonneg hw; simp_all; fbm_verify [mycountProg, inc_effect, succ_effect, seq_effect, times_effect, loop_effect, _loop_effect]) : N == (intRange 0 (N + 1)) ++ (rest)
