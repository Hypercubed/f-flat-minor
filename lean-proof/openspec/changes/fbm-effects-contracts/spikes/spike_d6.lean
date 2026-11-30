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
def countProg (self_seq : Int) (lit0 : Int) : List Tok := [Tok.push 0] ++ [Tok.swap] ++ incProg ++ [Tok.push lit0] ++ [Tok.call self_seq] ++ [Tok.drop]
def negitive_Prog : List Tok := [Tok.push 0] ++ [Tok.lt]
def positive_Prog : List Tok := [Tok.push 0] ++ [Tok.gt]
def divisor_Prog : List Tok := [Tok.mod] ++ zero_Prog
def even_Prog : List Tok := [Tok.push 2] ++ divisor_Prog
def odd_Prog : List Tok := even_Prog ++ notProg
def sgnProg : List Tok := [Tok.dup] ++ positive_Prog ++ [Tok.swap] ++ negitive_Prog ++ [Tok.sub]
def absProg (lit0 : Int) : List Tok := [Tok.dup] ++ negitive_Prog ++ [Tok.push lit0] ++ [Tok.cond]
def sqrProg : List Tok := [Tok.dup] ++ [Tok.mul]
def minProg (lit0 : Int) : List Tok := sort2Prog lit0 ++ [Tok.drop]
def maxProg (lit0 : Int) : List Tok := sort2Prog lit0 ++ nipProg
def clampProg (lit0 lit1 : Int) : List Tok := digProg ++ maxProg lit0 ++ minProg lit1
def divremProg : List Tok := dup2Prog ++ [Tok.div] ++ rotProg ++ [Tok.swap] ++ [Tok.mod]
def _Prog (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def nckProg (self__ : Int) (lit0 : Int) : List Tok := dup2Prog ++ [Tok.sub] ++ [Tok.call self__] ++ [Tok.swap] ++ [Tok.call self__] ++ [Tok.mul] ++ [Tok.push lit0] ++ dipProg ++ [Tok.div]
def n__SProg : List Tok := [Tok.push 10] ++ [Tok.swap] ++ [Tok.pow]
def n__S2Prog : List Tok := [Tok.push 2] ++ [Tok.mul] ++ n__SProg
def n__KProg : List Tok := [Tok.push 6] ++ [Tok.mul] ++ [Tok.push 4] ++ [Tok.add] ++ [Tok.push 5] ++ [Tok.div] ++ [Tok.push 10] ++ [Tok.add]
def p_q_SProg : List Tok := n__SProg ++ [Tok.swap] ++ rotProg ++ [Tok.mul] ++ [Tok.swap] ++ [Tok.div]
def ntruncProg : List Tok := n__SProg ++ [Tok.div]
def atan_shared_odd_prevProg : List Tok := [Tok.push 2] ++ [Tok.mul] ++ [Tok.push 1] ++ [Tok.sub]
def atan_shared_odd_nextProg : List Tok := [Tok.push 2] ++ [Tok.mul] ++ [Tok.push 1] ++ [Tok.add]
def atan_shared_sqr_keep2Prog : List Tok := overProg ++ sqrProg ++ overProg ++ sqrProg
def atan_shared_odd_from_precisionProg : List Tok := rotProg ++ n__KProg ++ swapdProg
def atan_shared_num_zeroProg : List Tok := drop2Prog ++ [Tok.drop] ++ [Tok.push 0]
def atan_shared_abs_pairProg (lit0 lit1 : Int) : List Tok := absProg lit0 ++ [Tok.swap] ++ absProg lit1 ++ [Tok.swap]
def atan_shared_sign_pair_productProg : List Tok := dup2Prog ++ [Tok.mul] ++ sgnProg
def _atan__needs_pi4Prog : List Tok := dup2Prog ++ [Tok.add] ++ sqrProg ++ buryProg ++ sqrProg ++ [Tok.push 2] ++ [Tok.mul] ++ buryProg ++ [Tok.drop] ++ [Tok.swap] ++ [Tok.gt]
def __math_pi_ffp_8r6301__guard_digitsProg : List Tok := [Tok.push 20]
def __math_atan_ffp_1xx71e0__diff_sumProg : List Tok := overProg ++ overProg ++ [Tok.add] ++ buryProg ++ [Tok.sub] ++ [Tok.swap]
def __math_sqrt_ffp_1m6zvi0__nextProg (lit0 lit1 : Int) : List Tok := [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit1] ++ [Tok.cond]
def __math_sqrt_ffp_1m6zvi0__baseProg (self___math_sqrt_ffp_1m6zvi0__next : Int) : List Tok := [Tok.push 2] ++ [Tok.shr] ++ [Tok.call self___math_sqrt_ffp_1m6zvi0__next] ++ [Tok.push 1] ++ [Tok.shl]
def __math_sqrt_ffp_1m6zvi0__pickProg (lit0 : Int) : List Tok := [Tok.dup] ++ incProg ++ [Tok.dup] ++ [Tok.mul] ++ digProg ++ leProg ++ [Tok.push lit0] ++ [Tok.cond]
def isqrtProg (self___math_sqrt_ffp_1m6zvi0__next : Int) (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.call self___math_sqrt_ffp_1m6zvi0__next]
def isqrtremProg (self_isqrt : Int) : List Tok := [Tok.dup] ++ [Tok.call self_isqrt] ++ tuckProg ++ [Tok.push 2] ++ [Tok.pow] ++ [Tok.sub]
def nsqrtProg (self_isqrt : Int) (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push 0] ++ [Tok.lt] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.swap] ++ n__S2Prog ++ [Tok.mul] ++ [Tok.call self_isqrt]
def __math_cbrt_ffp_1ti7iot__closerProg : List Tok := dup2Prog ++ [Tok.push 2] ++ [Tok.pow] ++ [Tok.div] ++ overProg ++ [Tok.push 2] ++ [Tok.mul] ++ [Tok.add] ++ [Tok.push 3] ++ [Tok.div]
def __math_gcd_ffp_rk8jlw__tProg (lit0 : Int) : List Tok := tuckProg ++ [Tok.mod] ++ [Tok.dup] ++ [Tok.push lit0] ++ [Tok.cond]
def gcdProg (lit0 : Int) : List Tok := [Tok.dup] ++ [Tok.push lit0] ++ [Tok.cond] ++ [Tok.drop]
def lcmProg (self_gcd : Int) : List Tok := dup2Prog ++ [Tok.call self_gcd] ++ [Tok.div] ++ [Tok.mul]
def __math_ack_ffp_1n4r6f7__F_0Prog : List Tok := [Tok.push 1] ++ [Tok.add]
def __math_ack_ffp_1n4r6f7__F_1Prog : List Tok := [Tok.push 2] ++ [Tok.add]
def __math_ack_ffp_1n4r6f7__F_2Prog : List Tok := [Tok.push 2] ++ [Tok.mul]
def __math_ack_ffp_1n4r6f7__F_3Prog : List Tok := [Tok.push 2] ++ [Tok.swap] ++ [Tok.pow]
def __math_primes_ffp_1vl47ru__simple_composite_Prog : List Tok := [Tok.dup] ++ [Tok.push 2] ++ divisor_Prog ++ [Tok.swap] ++ [Tok.push 3] ++ divisor_Prog ++ orProg
def __math_primes_ffp_1vl47ru__witness_probableProg : List Tok := drop2Prog ++ [Tok.drop] ++ falseProg
def __math_log_ffp_rs3or0__nProg : List Tok := [Tok.push 20]
def __math_log_ffp_rs3or0__sProg : List Tok := [Tok.push 100000000000000000000]
def __math_log_ffp_rs3or0__ln2Prog : List Tok := [Tok.push 69314718055994530941]
def ilbProg (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def ilogProg (lit0 lit1 lit2 : Int) : List Tok := [Tok.dup] ++ [Tok.push 10] ++ geProg ++ [Tok.push lit0] ++ [Tok.push lit1] ++ branchProg lit2
def __math_exp_ffp_drk5h9__nProg : List Tok := [Tok.push 150]
def __math_exp_ffp_drk5h9__eProg : List Tok := [Tok.push 2718281828459045235360287471352662497757247093699959574966967627724076630353547594571382178525166427427466391932003059921817413596629043572900334295260]
def __math_exp_ffp_drk5h9__termsProg : List Tok := [Tok.push 20] ++ [Tok.add] ++ n__KProg
def __math_exp_ffp_drk5h9__floor_halfProg : List Tok := [Tok.push 1] ++ [Tok.shr]
def iexpProg : List Tok := [Tok.dup] ++ __math_exp_ffp_drk5h9__eProg ++ [Tok.swap] ++ [Tok.pow] ++ [Tok.swap] ++ __math_exp_ffp_drk5h9__nProg ++ [Tok.mul] ++ n__SProg ++ [Tok.div]
def __math_prn_ffp_1pl6w5y__needs_zeroProg : List Tok := [Tok.dup] ++ [Tok.dup] ++ [Tok.push 1] ++ [Tok.gt] ++ rotProg ++ decProg ++ [Tok.swap] ++ [Tok.drop] ++ [Tok.swap] ++ [Tok.dup] ++ rotProg ++ [Tok.mul] ++ digProg ++ [Tok.swap] ++ n__SProg ++ [Tok.lt] ++ andProg

-- SPIKE B1 (rebuilt 2026-11-29 after /tmp wipe): bi2_effect exactly as
-- generated at 626af6a, except the two body hypotheses are GENERIC
-- (forall over frame R0 and queue qq0) instead of Python-instantiated
-- to the dispatch stacks. Proof is bare fbm_verify via fbm_effect.

fbm_effect bi2_effect bi2Prog lit0 lit1 with (lit0 : Int) (lit1 : Int) (B_body C_body : List Tok) (hlookupLit0 : lookup defs lit0 = some dup2Prog) (hlookupLit1 : lookup defs lit1 = some [Tok.push lit0, Tok.swap, Tok.qpush, Tok.eval, Tok.qpull, Tok.eval, Tok.swap, Tok.qpush, Tok.swap, Tok.qpull]) (hlookupQB : lookup defs QB = some B_body) (hlookupQC : lookup defs QC = some C_body) (hbodyB : ∀ (R0 qq0 : Stack), Spec B_body (fun st qu _ _ acts d => st = (B) :: (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (S1) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) (hbodyC : ∀ (R0 qq0 : Stack), Spec C_body (fun st qu _ _ acts d => st = (B) :: (A) :: R0 ∧ qu = qq0 ∧ acts = [] ∧ d = defs) (fun s' q' acts' d' => s' = (T1) :: R0 ∧ q' = qq0 ∧ acts' = [] ∧ d' = defs)) : .. R A B QB QC == .. R S1 T1

-- SPIKE D6: cross-check — evaluate the HAND-WRITTEN Prog defs with
-- Lean's own execQ (runQ) on concrete stacks. Stack lists are
-- top-first: [B, A, F] for input F A B. If a Prog def were
-- mis-transcribed, these #evals would disagree with the bun
-- interpreter results (choose=5 for F=1, 8 for F=0).


-- SPIKE D2: choose2 = rot [ nip ] [ drop ] branch, verified against
-- the bun interpreter (4/4: F=1,0,7,-3). No top-level ? token anywhere
-- in its own source. Declaration hand-written following spike_b1:
-- lit lookups only, NO hbody hyps — first attempt tests whether
-- bare fbm_verify can derive the literal-body Specs ([nip], [drop],
-- [swap]) at the cond/eval points by itself.

def choose2Prog (litA litB litC : Int) : List Tok :=
  rotProg ++ [Tok.push litA] ++ [Tok.push litB] ++ branchProg litC



-- SPIKE D3: choose3 = presel sel, presel = rot,
-- sel = [ nip ] [ drop ] branch, both verified against the bun
-- interpreter (choose3 4/4; sel directly 2/2). Helper-word path:
-- presel/sel get their own fbm_effect declarations; choose3 proves
-- from its own Prog (inlined helpers) with lit lookups only.

def preselProg : List Tok := rotProg
def selProg (litA litB litC : Int) : List Tok :=
  [Tok.push litA] ++ [Tok.push litB] ++ branchProg litC
def choose3Prog (litA litB litC : Int) : List Tok :=
  preselProg ++ selProg litA litB litC



-- SPIKE D4: choose4 = rot dup truthy? swap drop dup 1 swap - rot *
-- swap rot swap [ * ] dip +, verified against the bun interpreter
-- (8/8 incl. F=1,0,7,-3 and A=B=0). Pure arithmetic: X = B + S*(A-B)
-- with S = (F != 0). No quotations, no branch, no cond in source
-- (dip inlines an eval of the [*] literal). Tests whether bare
-- fbm_verify can reconcile T*B + S*A with the if-form ensures
-- clause via split/omega, with lit lookup only.

def choose4Prog (litD : Int) : List Tok :=
  rotProg ++ [Tok.dup] ++ truthy_Prog ++ [Tok.swap] ++ [Tok.drop] ++
  [Tok.dup] ++ [Tok.push 1] ++ [Tok.swap] ++ [Tok.sub] ++ rotProg ++
  [Tok.mul] ++ [Tok.swap] ++ rotProg ++ [Tok.swap] ++ [Tok.push litD] ++
  dipProg ++ [Tok.add]


def defs23 : Defs := [[Tok.swap, Tok.drop], [Tok.drop], [Tok.swap]]
def defs4 : Defs := [[Tok.mul]]

#eval runQ 100 (choose2Prog 0 1 2) [8, 5, 1] [] [] defs23
#eval runQ 100 (choose2Prog 0 1 2) [8, 5, 0] [] [] defs23
#eval runQ 100 (choose3Prog 0 1 2) [8, 5, 1] [] [] defs23
#eval runQ 100 (choose3Prog 0 1 2) [8, 5, 0] [] [] defs23
#eval runQ 100 (choose4Prog 0) [8, 5, 1] [] [] defs4
#eval runQ 100 (choose4Prog 0) [8, 5, 0] [] [] defs4
#eval runQ 100 (choose4Prog 0) [20, 10, 2] [] [] defs4
#eval runQ 100 (choose4Prog 0) [20, 10, 0] [] [] defs4
