-- Fbm.EffectMacro: `fbm_effect` (generic synthesis for 2.1a shapes:
-- straight-line + requires/ensures + IO; 2.1b quotation synthesis for
-- eval / cond / cons / fun slots; 2.1c-i spliced `@by-proof` tactics;
-- 2.1c-ii `@by-axiom` axiom emission; one by-name branch
-- remains for `@by-induction`, landing in 2.1c-iii/iv).
import Fbm.Prover

open Lean Elab Command Meta Term

declare_syntax_cat fbmElem
declare_syntax_cat fbmStack
syntax ".." ident : fbmElem
syntax "..." : fbmElem
syntax "∅" : fbmElem
syntax "ERROR" : fbmElem
syntax "[" fbmStack "=>" fbmStack "]" : fbmElem
-- A value glued to a slot (`F [.. R => .. S]`): without this rule the
-- trailing bracket parses as a term-level application argument (as in
-- `A [B]`) and fails fatally, since `[.. ..]` is not a core term. The
-- value is `ident` (not `term:51`): a term would gobble the bracket
-- the same fatal way; 2.1b glued values are always bare names.
syntax ident "[" fbmStack "=>" fbmStack "]" : fbmElem
syntax "[" term term "]" : fbmElem
syntax "[" term "]" : fbmElem
syntax term:51 : fbmElem
syntax fbmElem* : fbmStack

syntax (name := fbmEffect) "fbm_effect " ident term
  (" requires " term)? (" ensures " term)?
  (" error" <|> " exact" <|> " io" <|> " exit" <|> " grow" <|> " exactgrow")?
  (" with " bracketedBinder*)?
  ((" @by-proof " tacticSeq) <|> (" @by-induction " term) <|> (" @by-axiom " str) <|> (" @by-shape " str))?
  " : " fbmStack " == " fbmStack
  -- Sealed-definitions probe (task 1.2): trailing allowance, the
  -- flat name list `fbm_verify_sealed` partitions by environment
  -- kind (unfold / callee / simp). Trailing position keeps every
  -- existing `stx.getArg` index stable; the emitter will compute
  -- the list (task 2.2), authors never write it by hand.
  (" allow " "[" ident,* "]")? : command

-- 2.1a generic synthesis: straight-line + requires/ensures + IO.
-- Statement assembly (binders, pre/post lambdas, Spec-family dispatch,
-- trace selection) moves from Python string interpolation into Lean;
-- `emitter.py` keeps F♭m parsing + expression translation and emits
-- concise `fbm_effect` declarations. Proof is always bare `fbm_verify`
-- (no dep list: the tactic resolves callees itself via whnf + auto-apply).

def FbmEff.stoplist : List Name :=
  [`length, `toNat, `tmod, `tdiv, `land, `lor, `xor, `lnot, `shl, `shr,
   `min, `max, `gcd, `sqrt, `Fbm, `SpecHist2, `SpecIter, `intRange,
   `iterates, `fact, `ilog2, `ilog10, `hornerP, `hornerQ, `nexpCalc, `nexpM, `nexpK,
   `Tok, `IOAction, `List, `Int, `Nat, `Stack, `Oracle, `In, `Defs, `Spec,
   `True, `False, `hw, `qq, `defs, `rest, `tail, `o,
   `lookup, `dispatchBody, `some, `none, Name.mkSimple "d'", Name.mkSimple "s'",
   Name.mkSimple "q'", Name.mkSimple "acts'", Name.mkSimple "d''",
   `tetration, `pentation, `buckF, `mathlibAck, `ack]

def FbmEff.atomVal : Syntax → String
  | .atom _ v => v
  | _ => ""

/-- Payload term of a transparent `(" requires " term)?`-style optional
    (absent = 0 children; present = [keyword atom, term]). -/
def FbmEff.getOptTerm (opt : Syntax) : CommandElabM (Option Term) := do
  if opt.getNumArgs == 0 then return none
  let ts := opt.getArgs.toList.filter (!·.isAtom)
  match ts with
  | [t] => return some ⟨t⟩
  | _ => throwError m!"fbm_effect: malformed requires/ensures clause"

/-- Strip all spaces (flag atoms arrive as `" error"` with the syntax literal's space). -/
def FbmEff.stripSpaces (s : String) : String := String.ofList (s.toList.filter (· != ' '))

partial def FbmEff.findAtom : Syntax → Option String
  | .atom _ v => some (FbmEff.stripSpaces v)
  | .ident .. => none
  | .node _ _ args => args.toList.findSome? FbmEff.findAtom
  | _ => none

/-- Kind flag (`error` / `exact` / `io` / `exit`), trimmed. -/
def FbmEff.getFlag (opt : Syntax) : CommandElabM (Option String) := do
  if opt.getNumArgs == 0 then return none
  match FbmEff.findAtom opt with
  | some f => return some f
  | none => throwError m!"fbm_effect: malformed kind flag"

/-- Proof-clause kind + payload (`stx.getArg 7`). The clause group is
    one optional alternative (`@by-proof` / `@by-induction` /
    `@by-axiom` / `@by-shape`); the keyword atom sits at the top level
    of the alternative with the payload beside it. Only top-level
    children are inspected (tactic bodies contain their own atoms).
    Sorry/admit/axiom safety rides in `emitter.py` (`_check_lean_safe`
    rejects them at parse, before emission). -/
def FbmEff.getClause (stx : Syntax) : CommandElabM (Option (String × Syntax)) := do
  let cl := stx.getArg 7
  if cl.getNumArgs == 0 then return none
  let mut node := cl.getArg 0
  while node.getNumArgs == 1 && !node.isAtom && !node.isIdent do
    node := node.getArg 0
  let mut kind : Option String := none
  let mut payload : Option Syntax := none
  for c in node.getArgs do
    if c.isAtom then
      let k := FbmEff.stripSpaces (FbmEff.atomVal c)
      if k != "" then kind := some k
    else if payload.isNone then payload := some c
  match kind, payload with
  | some k, some p => return some (k, p)
  | _, _ => throwError m!"fbm_effect: malformed proof clause"

/-- Collect `with` binder nodes: descend through keyword atoms and
    many-nodes; a node whose first child is an opening bracket atom
    is one binder (taken whole, type included). -/
partial def FbmEff.collectWithBinders : Syntax → List Syntax
  | s =>
    if s.isAtom then []
    else
      match s.getArgs.toList with
      | first :: _ =>
        if first.isAtom then
          match FbmEff.atomVal first with
          | "(" | "{" | "[" => [s]
          | _ => s.getArgs.toList.flatMap FbmEff.collectWithBinders
        else s.getArgs.toList.flatMap FbmEff.collectWithBinders
      | [] => []

/-- Names declared by one `with` binder: the idents grouped under
    child 1 (probed `explicitBinder` shape: `["(" null[idents]
    null[":" type] null[] ")"]`). Only name-position idents — never
    the type's (a `Q` mentioned in an `hlookupQ` contract must still
    be inferred as an Int binder; probed on `_loop`, whose `Q`/`F`
    leaked into `generalizing` when this read direct children). -/
def FbmEff.withBoundNames (b : Syntax) : List Name :=
  if b.getNumArgs >= 2 then
    (b.getArg 1).getArgs.toList.filterMap fun c =>
      if c.isIdent then some c.getId else none
  else []

/-- The type ascribed by one `with` binder: the non-atom child of the
    `null[":" type]` group at child 2 (probed shape; `none` when the
    shape differs, so callers degrade to no names rather than wrong
    ones — the old `getArg 3` read the empty `null[]` group). -/
def FbmEff.binderType (b : Syntax) : Option Syntax :=
  if b.getNumArgs >= 3 then
    (b.getArg 2).getArgs.toList.find? (!·.isAtom)
  else none

/-- Split a bare applied-uppercase chain (`A B`) back into stack
    elements. `term:51` parses juxtaposition as application, so
    multi-element stacks arrive as one `Term.app`; only chains of
    bare uppercase idents / numerals split (F♭m reading: juxtaposition
    is stacking). Anything else (calls, parenthesised terms) stays one. -/
partial def FbmEff.splitApp (s : Syntax) : Option (List Syntax) := do
  if s.isIdent then some [s]
  else if s.isAtom then some [s]
  else if s.getKind == `null then do
    -- Transparent wrapper (application explicit args arrive grouped
    -- in a `null` node): splice children.
    let mut out : List Syntax := []
    for c in s.getArgs do
      out := out ++ (← FbmEff.splitApp c)
    some out
  else if s.getKind == `Lean.Parser.Term.app then do
    if s.getNumArgs == 0 then none
    else do
      let mut out ← FbmEff.splitApp (s.getArg 0)
      for i in [1 : s.getNumArgs] do
        let part ← FbmEff.splitApp (s.getArg i)
        out := out ++ part
      some out
  else none

def FbmEff.upperInitial (n : Name) : Bool :=
  match n.toString.toList with
  | c :: _ => c.isUpper
  | [] => false

/-- Reserved allocated-output names (`out_code`, `out_code1`,
    `out_body`, ...) are stack elements beside scalars/quotations,
    despite their lowercase initial. -/
def FbmEff.isOutName (n : Name) : Bool :=
  let s := n.toString
  (s.startsWith "out_code" || s.startsWith "out_body") &&
    (s.dropWhile (fun c => !c.isDigit)).all (fun c => c.isDigit) &&
    ((s == "out_code" || s == "out_body") ||
      (s.toList.any fun c => c.isDigit))

def FbmEff.termElems (t : Syntax) : List Syntax :=
  match FbmEff.splitApp t with
  | some parts =>
    if parts.all fun p => p.isAtom ||
        (p.isIdent && (FbmEff.upperInitial p.getId ||
          FbmEff.isOutName p.getId)) then parts
    else [t]
  | none => [t]

/-- Names bound by one binder node (never its type's idents). -/
partial def FbmEff.binderNames (s : Syntax) : List Name :=
  if s.isIdent then
    if s.getId == .anonymous then [] else [s.getId]
  else match s.getKind with
    | `Lean.binderIdent => s.getArgs.toList.flatMap FbmEff.binderNames
    | `Lean.Parser.Term.explicitBinder
    | `Lean.Parser.Term.implicitBinder
    | `Lean.Parser.Term.strictImplicitBinder =>
      if s.getNumArgs >= 2 then
        (s.getArg 1).getArgs.toList.flatMap FbmEff.binderNames
      else []
    | `Lean.bracketedExplicitBinders =>
      if s.getNumArgs >= 2 then
        (s.getArg 1).getArgs.toList.flatMap FbmEff.binderNames
      else []
    | `Lean.unbracketedExplicitBinders =>
      if s.getNumArgs >= 1 then
        (s.getArg 0).getArgs.toList.flatMap FbmEff.binderNames
      else []
    | `Lean.Parser.Term.typeAscription =>
      if s.getNumArgs >= 2 then FbmEff.binderNames (s.getArg 1) else []
    | `null => s.getArgs.toList.flatMap FbmEff.binderNames
    | `Lean.explicitBinders => s.getArgs.toList.flatMap FbmEff.binderNames
    | _ => []

/-- Type syntaxes carried by one binder node. -/
partial def FbmEff.binderTypes (s : Syntax) : List Syntax :=
  match s.getKind with
  | `Lean.Parser.Term.explicitBinder
  | `Lean.Parser.Term.implicitBinder
  | `Lean.Parser.Term.strictImplicitBinder =>
    if s.getNumArgs >= 3 then
      (s.getArg 2).getArgs.toList.filter (!·.isAtom)
    else []
  | `Lean.bracketedExplicitBinders =>
    if s.getNumArgs >= 4 then [s.getArg 3] else []
  | `Lean.unbracketedExplicitBinders =>
    if s.getNumArgs >= 2 then
      (s.getArg 1).getArgs.toList.filter (!·.isAtom)
    else []
  | `Lean.Parser.Term.typeAscription =>
    if s.getNumArgs >= 4 then (s.getArg 3).getArgs.toList else []
  | `null => s.getArgs.toList.flatMap FbmEff.binderTypes
  | `Lean.explicitBinders => s.getArgs.toList.flatMap FbmEff.binderTypes
  | _ => []

/-- First-seen *free* ident collection over stack / requires /
    ensures terms: idents bound by an inner `fun` / `∀` / `∃`
    (the sequence-slot ensures body contract binds `out_body`,
    `R0`, `qq0`, `st`, `qu`, `acts`, `d`, `d''`) are not theorem
    binders. Field names (`length`, `toNat`) are filtered later by
    the stoplist. -/
partial def FbmEff.collectFreeIdents (s : Syntax) (bound : List Name)
    (acc : List Name) : List Name :=
  if s.isIdent then
    -- Hierarchical (`R.length`, `X.toNat`): the head is the variable.
    -- `R.length`'s head is the rest (excluded later); `X.toNat`'s is
    -- an Int var; global heads (`IOAction`, `Fbm`) hit the stoplist.
    -- Anonymous idents (hygiene marks) are never binders.
    if s.getId == .anonymous then acc
    else
      let h := match s.getId.components with | hd :: _ => hd | [] => s.getId
      if bound.contains h || acc.contains h then acc else acc ++ [h]
  else if s.getKind == `Lean.Parser.Term.hygienicLParen ||
      s.getKind == `Lean.Parser.Term.hygienicRParen then acc
  else if s.isAtom then acc
  else if s.getKind == `Lean.Parser.Term.fun && s.getNumArgs >= 2 then
    let bf := s.getArg 1
    if bf.getKind == `Lean.Parser.Term.basicFun && bf.getNumArgs >= 4 then
      let binders := (bf.getArg 0).getArgs.toList
      let names := binders.flatMap FbmEff.binderNames
      let acc := (binders.foldl (fun (a : List Name × List Name) b =>
        ((FbmEff.binderTypes b).foldl
          (fun x t => FbmEff.collectFreeIdents t a.snd x) a.fst,
         a.snd ++ FbmEff.binderNames b)) (acc, bound)).fst
      let acc := FbmEff.collectFreeIdents (bf.getArg 1)
        (bound ++ names) acc
      FbmEff.collectFreeIdents (bf.getArg 3) (bound ++ names) acc
    else s.getArgs.toList.foldl
      (fun a c => FbmEff.collectFreeIdents c bound a) acc
  else if s.getKind == `Lean.Parser.Term.forall && s.getNumArgs >= 5 then
    let binders := (s.getArg 1).getArgs.toList
    let names := binders.flatMap FbmEff.binderNames
    let acc := (binders.foldl (fun (a : List Name × List Name) b =>
      ((FbmEff.binderTypes b).foldl
        (fun x t => FbmEff.collectFreeIdents t a.snd x) a.fst,
       a.snd ++ FbmEff.binderNames b)) (acc, bound)).fst
    let acc := FbmEff.collectFreeIdents (s.getArg 2) bound acc
    FbmEff.collectFreeIdents (s.getArg 4) (bound ++ names) acc
  else if (s.getKind == `«term∃_,_» ||
      s.getKind == `«term∃!_,_») && s.getNumArgs >= 4 then
    let bindersNode := s.getArg 1
    let names := FbmEff.binderNames bindersNode
    let acc := (FbmEff.binderTypes bindersNode).foldl
      (fun a t => FbmEff.collectFreeIdents t bound a) acc
    FbmEff.collectFreeIdents (s.getArg 3) (bound ++ names) acc
  else s.getArgs.toList.foldl
    (fun a c => FbmEff.collectFreeIdents c bound a) acc

def FbmEff.collectIdents (s : Syntax) (acc : List Name) : List Name :=
  FbmEff.collectFreeIdents s [] acc

/-- Rebuild a syntax node with one child transformed. -/
def FbmEff.modifyArg (s : Syntax) (i : Nat) (f : Syntax → Syntax) :
    Syntax :=
  match s with
  | .node info k args => .node info k (args.modify i f)
  | _ => s

mutual

/-- Substitute free idents in a binder's type parts only; the bound
    names themselves are never rewritten. -/
partial def FbmEff.substBinderTypes (s : Syntax) (bound : List Name)
    (repl : List (Name × Syntax)) : Syntax :=
  match s.getKind with
  | `Lean.Parser.Term.explicitBinder
  | `Lean.Parser.Term.implicitBinder
  | `Lean.Parser.Term.strictImplicitBinder =>
    FbmEff.modifyArg s 2 (FbmEff.substFreeIdents · bound repl)
  | `Lean.bracketedExplicitBinders =>
    FbmEff.modifyArg s 3 (FbmEff.substFreeIdents · bound repl)
  | `Lean.unbracketedExplicitBinders =>
    FbmEff.modifyArg s 1 (FbmEff.substFreeIdents · bound repl)
  | `Lean.Parser.Term.typeAscription =>
    FbmEff.modifyArg s 3 (FbmEff.substFreeIdents · bound repl)
  | `null | `Lean.explicitBinders =>
    match s with
    | .node info k args =>
      -- Sequential: each binder type sees outer bound plus
      -- earlier binder names, not its own or later names.
      let (_, args') := args.toList.foldl
        (fun (a : List Name × List Syntax) b =>
          (a.fst ++ FbmEff.binderNames b,
           a.snd ++ [FbmEff.substBinderTypes b a.fst repl]))
        (bound, [])
      .node info k args'.toArray
    | _ => s
  | _ => s

/-- Replace *free* occurrences of the named idents throughout a
    term, respecting inner `fun` / `∀` / `∃` binders. Used to
    re-scope an `ensures` clause's post variables (`s'`, `q'`,
    `acts'`, `d'`) onto the macro-built post lambda's binders:
    the clause arrives unscoped from the declaration, while the
    post binders carry quotation hygiene, so without this the
    ensures `d'` auto-binds as a separate universally quantified
    `Defs` and the clause constrains nothing about the final
    defs. -/
partial def FbmEff.substFreeIdents (s : Syntax) (bound : List Name)
    (repl : List (Name × Syntax)) : Syntax :=
  if s.isIdent then
    let head := match s.getId.components with
      | hd :: _ => hd | [] => s.getId
    if bound.contains s.getId || bound.contains head then s
    else match repl.lookup s.getId with
      | some r => r
      | none => match repl.lookup head with
        | some r =>
          if r.isIdent then
            mkIdent (Name.mkStr r.getId
              ((s.getId.toString.drop (head.toString.length + 1)).toString))
          else s
        | none => s
  else if s.isAtom then s
  else if s.getKind == `Lean.Parser.Term.fun && s.getNumArgs >= 2 then
    let bf := s.getArg 1
    if bf.getKind == `Lean.Parser.Term.basicFun && bf.getNumArgs >= 4 then
      let binders := (bf.getArg 0).getArgs.toList
      let names := binders.flatMap FbmEff.binderNames
      let bf := FbmEff.modifyArg bf 0
        (FbmEff.substBinderTypes · bound repl)
      let bf := FbmEff.modifyArg bf 1
        (FbmEff.substFreeIdents · (bound ++ names) repl)
      let bf := FbmEff.modifyArg bf 3
        (FbmEff.substFreeIdents · (bound ++ names) repl)
      FbmEff.modifyArg s 1 (fun _ => bf)
    else match s with
      | .node info k args =>
        .node info k (args.map (FbmEff.substFreeIdents · bound repl))
      | _ => s
  else if s.getKind == `Lean.Parser.Term.forall && s.getNumArgs >= 5 then
    let binders := (s.getArg 1).getArgs.toList
    let names := binders.flatMap FbmEff.binderNames
    let s := FbmEff.modifyArg s 1
      (FbmEff.substBinderTypes · bound repl)
    let s := FbmEff.modifyArg s 2 (FbmEff.substFreeIdents · bound repl)
    FbmEff.modifyArg s 4 (FbmEff.substFreeIdents · (bound ++ names) repl)
  else if (s.getKind == `«term∃_,_» ||
      s.getKind == `«term∃!_,_») && s.getNumArgs >= 4 then
    let names := FbmEff.binderNames (s.getArg 1)
    let s := FbmEff.modifyArg s 1 (FbmEff.substBinderTypes · bound repl)
    FbmEff.modifyArg s 3 (FbmEff.substFreeIdents · (bound ++ names) repl)
  else match s with
    | .node info k args =>
      .node info k (args.map (FbmEff.substFreeIdents · bound repl))
    | _ => s

end

/-- Trailing `allow [...]` allowance names (`stx.getArg 12`), if
    present. Idents are collected recursively from the optional
    group; atoms (`allow`, brackets, commas) are skipped. -/
partial def FbmEff.collectAllowIdents (s : Syntax) : Array Name :=
  if s.isIdent then #[s.getId]
  else s.getArgs.foldl (fun acc c => acc ++ FbmEff.collectAllowIdents c) #[]

def FbmEff.getAllow (stx : Syntax) : Option (Array Name) :=
  let grp := stx.getArg 12
  if grp.getNumArgs == 0 then none
  else some (FbmEff.collectAllowIdents grp)

/-- Replace ident `n` by `repl` throughout (rand `ensures` range:
    output var becomes `o % max`). Effect props have no binders. -/
partial def FbmEff.substSyn (s : Syntax) (n : Name) (repl : Syntax) : Syntax :=
  if s.isIdent then (if s.getId == n then repl else s)
  else match s with
  | .node _ k args => .node .none k (args.map fun a => FbmEff.substSyn a n repl)
  | _ => s

/-- `modProg` → `"mod"`; `[Tok.mod]` → `"mod"`. Drives IO-shape and
    trace selection (authoritative flags pick the Spec family). -/
def FbmEff.progPrim (p : Syntax) : String :=
  if p.isIdent then
    let cs := p.getId.toString.toList
    if cs.reverse.take 4 == ['g', 'o', 'r', 'P'] then
      String.ofList ((cs.reverse.drop 4).reverse)
    else p.getId.toString
  else
    let rec go : List Char → String
      | 'T' :: 'o' :: 'k' :: '.' :: rest => String.ofList (rest.takeWhile (·.isAlpha))
      | _ :: rest => go rest
      | [] => toString p
    go (toString p).toList

/-- A bracketed quotation slot. `pos` is the value position within
    its side (rest markers excluded): ptr `[.. r => .. s]` contributes
    the quotation code; var `[B]` the code itself; cons-out `[A B]`
    builds the allocation post; fun `[X => F X]` contributes the code
    with a functional contract. -/
structure FbmEff.Slot where
  kind : String := ""
  pos : Nat := 0
  restIn : Option Name := none
  restOut : Option Name := none
  ident : Option Name := none
  consA : Option Name := none
  consB : Option Name := none
  funX : Option Name := none
  funF : Option Name := none
deriving Inhabited

structure FbmEff.Side where
  namedRest : Option Syntax := none
  namedRest2 : Option Syntax := none
  anonRest : Bool := false
  empty : Bool := false
  errorTok : Bool := false
  elems : Array Syntax := #[]
  slots : Array FbmEff.Slot := #[]

/-- First and last children are `[` / `]` atoms (structural match:
    no syntax-kind names needed). -/
def FbmEff.isBracket (s : Syntax) : Bool :=
  s.getNumArgs >= 2 && (s.getArg 0).isAtom &&
    FbmEff.atomVal (s.getArg 0) == "[" &&
    (s.getArg (s.getNumArgs - 1)).isAtom &&
    FbmEff.atomVal (s.getArg (s.getNumArgs - 1)) == "]"

/-- Elements of a nested `fbmStack` (slot interior): same layout as a
    top-level side (one `null`-grouped child). -/
def FbmEff.innerElems (s : Syntax) : Array Syntax :=
  if s.getNumArgs == 0 then #[] else (s.getArg 0).getArgs

/-- Resolve a `choice` node, preferring the non-`term:51` reading
    (shared by top-level and slot-interior elements). -/
def FbmEff.resolveChoice (e0 : Syntax) : Syntax :=
  match e0.getKind with
  | `choice =>
    match e0.getArgs.toList.filter (fun c => c.getKind != `fbmElem_) with
    | best :: _ => best
    | [] => e0.getArg 0
  | _ => e0

/-- Content of a `term:51`-fallback elem (`fbmElem_` wrapping one
    term), else none. -/
def FbmEff.fallbackTerm (e : Syntax) : Option Syntax :=
  if e.getKind == `fbmElem_ && e.getNumArgs == 1 &&
    !(e.getArg 0).isAtom then some (e.getArg 0) else none

/-- A bare ident (unwrapping one `term:51`-fallback layer). -/
def FbmEff.asIdent (e : Syntax) : Option Name :=
  match FbmEff.fallbackTerm e with
  | some t => if t.isIdent then some t.getId else none
  | none => if e.isIdent then some e.getId else none

/-- A `..r` rest node. -/
def FbmEff.asRest (e : Syntax) : Option Name :=
  if e.getNumArgs == 2 && (e.getArg 0).isAtom &&
    FbmEff.atomVal (e.getArg 0) == ".." &&
    (e.getArg 1).isIdent then some (e.getArg 1).getId else none

/-- Unwrap one `null`-grouped layer (core `term[_]` interiors group
    their elements; our own `[` rules do not). -/
def FbmEff.ungroup (s : Syntax) : Syntax :=
  if s.getKind == `null && s.getNumArgs == 1 then s.getArg 0 else s

/-- `F X`: function and argument idents (explicit args arrive grouped
    in one `null` node). -/
def FbmEff.asApp2 (t : Syntax) : Option (Name × Name) :=
  if t.getKind != `Lean.Parser.Term.app || t.getNumArgs != 2 then none
  else if !(t.getArg 0).isIdent then none
  else
    let grp := t.getArg 1
    if grp.getKind != `null || grp.getNumArgs != 1 ||
      !(grp.getArg 0).isIdent then none
    else some ((t.getArg 0).getId, (grp.getArg 0).getId)

/-- `A [B]`: an application whose last explicit argument is a lone
    bracketed ident (cons input shape). Returns the function part and
    the bracketed name. -/
def FbmEff.splitBracketApp (t : Syntax) : Option (Syntax × Name) :=
  if t.getKind != `Lean.Parser.Term.app || t.getNumArgs != 2 then none
  else
    let grp := t.getArg 1
    if grp.getKind != `null || grp.getNumArgs != 1 then none
    else
      let br := grp.getArg 0
      if !FbmEff.isBracket br || br.getNumArgs != 3 then none
      else match FbmEff.asIdent (FbmEff.ungroup (br.getArg 1)) with
        | some b => some (t.getArg 0, b)
        | none => none

/-- Parse slot interior stacks (`[L => R]` sides). -/
def FbmEff.parseSlotStacks (lStx rStx : Syntax)
    (pos : Nat) : CommandElabM FbmEff.Slot := do
  let l := FbmEff.innerElems lStx
  let r := FbmEff.innerElems rStx
    if l.size != 1 || r.size != 1 then
      throwError m!"fbm_effect: slot sides hold one element in 2.1b"
    else match FbmEff.asRest (FbmEff.resolveChoice (l[0]!)) with
      | some rn =>
        match FbmEff.asRest (FbmEff.resolveChoice (r[0]!)) with
        | some sn =>
          return { kind := "ptr", pos := pos, restIn := some rn, restOut := some sn }
        | none =>
          throwError m!"fbm_effect: [.. r => ..] needs rests on both sides"
      | none =>
        match FbmEff.asIdent (FbmEff.resolveChoice (l[0]!)) with
        | some x =>
          let r0 := FbmEff.resolveChoice (r[0]!)
          let rt := FbmEff.fallbackTerm r0 |>.getD r0
          match FbmEff.asApp2 rt with
          | some (f, x2) =>
            if x2 != x then
              throwError m!"fbm_effect: [X => F X] argument must repeat X"
            else return { kind := "fun", pos := pos, funX := some x, funF := some f }
          | none => throwError m!"fbm_effect: unsupported [X => ..] slot"
        | none => throwError m!"fbm_effect: unsupported [.. => ..] slot"

/-- Parse a bracketed slot node (`[` ... `]` first/last). A value-glued
    slot (`F [.. => ..]`, 6 children) is split by the caller. -/
def FbmEff.parseSlot (e : Syntax) (pos : Nat) : CommandElabM FbmEff.Slot := do
  let n := e.getNumArgs
  if n == 3 then
    let mid := FbmEff.ungroup (e.getArg 1)
    if mid.isIdent then
      return { kind := "var", pos := pos, ident := some mid.getId }
    else match FbmEff.asApp2 mid with
      | some (a, b) =>
        return { kind := "consOut", pos := pos, consA := some a, consB := some b }
      | none => throwError m!"fbm_effect: unsupported [..] slot"
  else if n == 5 && (e.getArg 2).isAtom &&
      FbmEff.atomVal (e.getArg 2) == "=>" then
    FbmEff.parseSlotStacks (e.getArg 1) (e.getArg 3) pos
  else throwError m!"fbm_effect: unsupported bracketed slot"

/-- A value glued to a slot (`F [.. R => .. S]`: term, `[`, stacks,
    `=>`, stacks, `]`). -/
def FbmEff.isGluedSlot (e : Syntax) : Bool :=
  e.getNumArgs == 6 && !(e.getArg 0).isAtom &&
    (e.getArg 1).isAtom && FbmEff.atomVal (e.getArg 1) == "[" &&
    (e.getArg 3).isAtom && FbmEff.atomVal (e.getArg 3) == "=>" &&
    (e.getArg 5).isAtom && FbmEff.atomVal (e.getArg 5) == "]"

/-- Parse one stack side (already-unwrapped `fbmElem*` args). Rest and
    `∅` markers are only allowed at the far left (the 2.1a shapes never
    use non-leading rests); bracketed elements become quotation slots. -/
def FbmEff.parseSide (elems : Array Syntax) : CommandElabM FbmEff.Side := do
  let mut s : FbmEff.Side := {}
  let mut idx := 0
  for e0 in elems do
    -- A `choice` node (e.g. `∅`, which is both the empty-stack rule
    -- and Fbm-scope term notation): prefer the non-`term:51` reading.
    let e := FbmEff.resolveChoice e0
    if FbmEff.isGluedSlot e then
      for t in FbmEff.termElems (e.getArg 0) do
        s := { s with elems := s.elems.push t }
      let slot ← FbmEff.parseSlotStacks (e.getArg 2) (e.getArg 4) s.elems.size
      s := { s with slots := s.slots.push slot }
    else if FbmEff.isBracket e then
      let slot ← FbmEff.parseSlot e s.elems.size
      s := { s with slots := s.slots.push slot }
    else if e.isAtom then
      match FbmEff.atomVal e with
      | "..." =>
        if idx != 0 then throwError m!"fbm_effect: rest marker only at the far left"
        if s.anonRest || s.namedRest.isSome then throwError m!"fbm_effect: duplicate rest"
        s := { s with anonRest := true }
      | "∅" =>
        if idx != 0 then throwError m!"fbm_effect: ∅ is only allowed at the far left"
        if s.anonRest || s.namedRest.isSome || s.empty then throwError m!"fbm_effect: duplicate rest"
        s := { s with empty := true }
      | "ERROR" => s := { s with errorTok := true }
      | v => throwError m!"fbm_effect: unexpected stack token {v}"
    else if e.getNumArgs == 1 then
      let c := e.getArg 0
      if c.isAtom then
        match FbmEff.atomVal c with
        | "..." =>
          if idx != 0 then throwError m!"fbm_effect: rest marker only at the far left"
          if s.anonRest || s.namedRest.isSome then throwError m!"fbm_effect: duplicate rest"
          s := { s with anonRest := true }
        | "∅" =>
          if idx != 0 then throwError m!"fbm_effect: ∅ is only allowed at the far left"
          if s.anonRest || s.namedRest.isSome || s.empty then throwError m!"fbm_effect: duplicate rest"
          s := { s with empty := true }
        | "ERROR" => s := { s with errorTok := true }
        | v => throwError m!"fbm_effect: unexpected stack token {v}"
      else match FbmEff.splitBracketApp c with
        | some (fn, b) =>
          for t in FbmEff.termElems fn do
            s := { s with elems := s.elems.push t }
          s := { s with slots :=
            s.slots.push { kind := "var", pos := s.elems.size, ident := some b } }
        | none =>
          for t in FbmEff.termElems c do
            s := { s with elems := s.elems.push t }
    else if e.getNumArgs == 2 && (e.getArg 0).isAtom &&
        FbmEff.atomVal (e.getArg 0) == ".." && (e.getArg 1).isIdent then
      let r := e.getArg 1
      if idx == 0 then
        if s.anonRest || s.namedRest.isSome then throwError m!"fbm_effect: duplicate rest"
        s := { s with namedRest := some r }
      else if idx == 1 && s.namedRest.isSome && s.namedRest2.isNone then
        if s.namedRest.get!.getId == r.getId then
          throwError m!"fbm_effect: duplicate rest"
        s := { s with namedRest2 := some r }
      else
        throwError m!"fbm_effect: a named rest is only allowed at the far left"
    else
      throwError m!"fbm_effect: unsupported stack element"
    idx := idx + 1
  return s

def FbmEff.mkStackList (elems : List Syntax) (tail : Term) : CommandElabM Term := do
  let mut acc := tail
  for e in elems do
    let et : Term := ⟨e⟩
    acc ← `(term| ($et) :: $acc)
  return acc

/-- Invented binder names (`q`, `body`, `Q`), collision-free against
    taken names (`q_`, `body_`, ...). -/
partial def FbmEff.freshSupply (b : String) (taken : List Name) : Name :=
  let n := b.toName
  if n ∉ taken then n else FbmEff.freshSupply (b ++ "_") taken

/-- Strip one layer of outer parentheses. -/
def FbmEff.stripOuter (s : String) : String :=
  if s.startsWith "(" && s.endsWith ")" && s.length >= 2 then
    ((s.drop 1).take (s.length - 2)).toString
  else s

/-- Manifestly unsatisfiable hypothesis classes, checked before
    elaboration so a vacuous hypothesis can never make an effect
    prove. Internal parentheses are preserved so grouped operands
    compare as written. Returns the reason when unsat. -/
def FbmEff.unsatReason (hyp : String) : Option String :=
  let t := hyp.replace " " ""
  if FbmEff.stripOuter t == "False" then some "the hypothesis is False"
  else if t.contains "∧" || t.contains "∨" then none
  else
    let litEq := t.splitOn "="
    let litRes : Option String :=
      if litEq.length == 2 then
        let l0 := FbmEff.stripOuter litEq[0]!
        let l1 := FbmEff.stripOuter litEq[1]!
        if l0.all Char.isDigit && l1.all Char.isDigit && l0 != l1 then
          some "contradictory literal equality"
        else none
      else none
    if litRes.isSome then litRes
    else
    let selfNe := t.splitOn "!="
    if selfNe.length == 2 && selfNe[0]! == selfNe[1]! then
      some "self-disequality"
    else
      let selfNe2 := t.splitOn "≠"
      if selfNe2.length == 2 && selfNe2[0]! == selfNe2[1]! then
        some "self-disequality"
      else
        let selfLt := t.splitOn "<"
        if selfLt.length == 2 && selfLt[0]! == selfLt[1]! then
          some "strict self comparison"
        else
          let selfGt := t.splitOn ">"
          if selfGt.length == 2 && selfGt[0]! == selfGt[1]! then
            some "strict self comparison"
          else none

/-- Quotation declaration: the same statement either proved (`theorem ...
    := by fbm_verify`) or trusted (`axiom`, for per-file verification's
    imported words, which are proven in their own file's run). -/
def FbmEff.elabQuotDecl (thm : TSyntax `ident)
    (bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder)) (ty : Term)
    (axiom? : Option Syntax) (allow? : Option (Array Name) := none) :
    CommandElabM Unit := do
  match axiom? with
  | some _ =>
    -- Unused-hyp binders never occur in an axiom body; silence the
    -- linter for the axiom only (mirrors the generic axiom branch).
    elabCommand (← `(command| set_option linter.unusedVariables false in axiom $thm:ident $bnds:bracketedBinder* : $ty))
  | none =>
    match allow? with
    | some names =>
      let idents : Array (TSyntax `ident) := names.map mkIdent
      elabCommand (← `(command| theorem $thm:ident $bnds:bracketedBinder* : $ty := by fbm_verify_sealed [$[$idents],*]))
    | none =>
      elabCommand (← `(command| theorem $thm:ident $bnds:bracketedBinder* : $ty := by fbm_verify))

/-- Quotation synthesis (2.1b): eval / cond-run / cond-discard / cons /
    fun shapes. Statements mirror the Python `_emit_spec_quot`
    theorems exactly; proof is bare `fbm_verify`, or an `axiom` under
    `@by-axiom` (per-file verification's imported words).
    Slot layouts are validated exactly (top position, rest matching);
    anything else is a clean macro error. -/
def FbmEff.elabQuot (stx thmStx progStx : Syntax)
    (inSide outSide : FbmEff.Side)
    (proof? : Option Syntax := none) (axiom? : Option Syntax := none)
    (allow? : Option (Array Name) := none) : CommandElabM Unit := do
  let thm : TSyntax `ident := ⟨thmStx⟩
  let prog : Term := ⟨progStx⟩
  let prim := FbmEff.progPrim progStx
  let req? ← FbmEff.getOptTerm (stx.getArg 3)
  let ens? ← FbmEff.getOptTerm (stx.getArg 4)
  let flag? ← FbmEff.getFlag (stx.getArg 5)
  let withNodes := FbmEff.collectWithBinders (stx.getArg 6)
  let withBndrs : Array (TSyntax `Lean.Parser.Term.bracketedBinder) :=
    withNodes.toArray.map fun n => (⟨n⟩ : TSyntax `Lean.Parser.Term.bracketedBinder)
  let withNames := withNodes.flatMap FbmEff.withBoundNames
  if let some reqT := req? then
    if let some why := FbmEff.unsatReason (reqT.raw.reprint.getD "") then
      throwError m!"fbm_effect: requires hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  for n in withNodes do
    if let some bt := FbmEff.binderType n then
      if let some why := FbmEff.unsatReason (bt.reprint.getD "") then
        throwError m!"fbm_effect: binder hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  -- Only `@by-axiom` may ride a quotation shape (as an
  -- axiom, proved in the word's own file); a tactic proof has nothing
  -- to splice into or guide here.
  if proof?.isSome then
    throwError m!"fbm_effect: quotation shapes take no proof clause"
  if ens?.isSome then
    throwError m!"fbm_effect: quotation shapes take no ensures"
  if inSide.errorTok || outSide.errorTok then
    throwError m!"fbm_effect: ERROR is only allowed as the whole output"
  if inSide.namedRest2.isSome || outSide.namedRest2.isSome then
    throwError m!"fbm_effect: quotation shapes take no second rest"
  if flag?.isSome then
    throwError m!"fbm_effect: quotation shapes take no kind flag"
  if req?.isSome && prim != "cond" then
    throwError m!"fbm_effect: only cond takes requires among quotation shapes"
  let inKinds := inSide.slots.toList.map (·.kind)
  let outKinds := outSide.slots.toList.map (·.kind)
  let tag : String ← match prim, inKinds, outKinds,
      inSide.elems.size, outSide.elems.size, req?.isSome with
    | "eval", ["ptr"], [], 0, 0, false => pure "eval"
    | "cond", ["ptr"], [], 1, 0, true => pure "cond"
    | "cons", ["var"], ["consOut"], 1, 0, false => pure "cons"
    | _, ["fun"], ["fun"], 0, 0, false => pure "fun"
    | _, _, _, _, _, _ =>
      throwError m!"fbm_effect: unsupported quotation shape for {prim}"
  -- Every slot sits on top of its side's plain values.
  for s in inSide.slots do
    if s.pos != inSide.elems.size then
      throwError m!"fbm_effect: quotation slot must sit on top of its side"
  for s in outSide.slots do
    if s.pos != outSide.elems.size then
      throwError m!"fbm_effect: quotation slot must sit on top of its side"
  if inSide.namedRest.isNone && !inSide.anonRest then
    throwError m!"fbm_effect: quotation input needs an outer rest"
  if outSide.namedRest.isNone && !outSide.anonRest then
    throwError m!"fbm_effect: quotation output needs an outer rest"
  let defsI := mkIdent `defs
  let qqI := mkIdent `qq
  let defsR : Term := ⟨defsI⟩
  let qqR : Term := ⟨qqI⟩
  -- Shared binder prefix: defs, then shape binders, qq, with, hyps.
  if tag == "eval" || tag == "cond" then
    let ptr := inSide.slots[0]!
    let ri ← match ptr.restIn with
      | some n => pure n
      | none => throwError m!"fbm_effect: quotation slot needs an input rest"
    let ro ← match ptr.restOut with
      | some n => pure n
      | none => throwError m!"fbm_effect: quotation slot needs an output rest"
    let effIn ← match inSide.namedRest with
      | some r =>
        if r.getId != ri then
          throwError m!"fbm_effect: slot input rest must match the outer rest"
        else pure ri
      | none => pure ri
    -- Anonymous output inherits the slot output (eval) or the input
    -- rest (cond, where it forces the discard case).
    let effOut ← match outSide.namedRest with
      | some r => pure r.getId
      | none => pure (if tag == "eval" then ro else effIn)
    if tag == "eval" && effOut != ro then
      throwError m!"fbm_effect: eval output must be the slot output rest"
    let taken := withNames ++ [effIn, effOut]
    let qI := mkIdent (FbmEff.freshSupply "q" taken)
    let bI := mkIdent (FbmEff.freshSupply "body" (qI.getId :: taken))
    let rI := mkIdent effIn
    let sI := mkIdent effOut
    let qR : Term := ⟨qI⟩
    let bR : Term := ⟨bI⟩
    let rT : Term := ⟨rI⟩
    let sT : Term := ⟨sI⟩
    let mut bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder) := #[]
    bnds := bnds.push (← `(bracketedBinder| ($defsI : Defs)))
    bnds := bnds.push (← `(bracketedBinder| ($qI : Int)))
    bnds := bnds.push (← `(bracketedBinder| ($bI : List Tok)))
    let fName : Option Name ← if tag == "cond" then
      match FbmEff.asIdent (FbmEff.resolveChoice inSide.elems[0]!) with
        | some n => pure (some n)
        | none => throwError m!"fbm_effect: cond flag must be a bare variable"
      else pure none
    if tag == "cond" then
      let fI := mkIdent (fName.get!)
      bnds := bnds.push (← `(bracketedBinder| ($fI : Int)))
    bnds := bnds.push (← `(bracketedBinder| ($rI : Stack)))
    if effOut != effIn then
      bnds := bnds.push (← `(bracketedBinder| ($sI : Stack)))
    bnds := bnds.push (← `(bracketedBinder| ($qqI : Stack)))
    let req ← match req? with
      | some r => pure r
      | none => pure (← `(term| True))
    if tag == "cond" then
      let hwI := mkIdent `hw
      bnds := bnds.push (← `(bracketedBinder| ($hwI : $req)))
    for w in withBndrs do
      bnds := bnds.push w
    let hlookI := mkIdent `hlookup
    let hbodyI := mkIdent `hbody
    if tag == "cond" && effOut == effIn then
      -- Discard: the quotation never runs, so no body binder or hyp.
      bnds := bnds.push
        (← `(bracketedBinder| ($hlookI : dispatchBody $defsR $qR = some $bR)))
      let fT : Term := ⟨mkIdent (fName.get!)⟩
      let inStack ← `(term| ($qR) :: $fT :: $rT)
      let pre ← `(term| fun st qu _ _ acts d =>
        st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
      let post ← `(term| fun s' q' acts' d' =>
        s' = $rT ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
      let ty ← `(term| Spec ($prog) $pre $post)
      FbmEff.elabQuotDecl thm bnds ty axiom? allow?
      return
    bnds := bnds.push
      (← `(bracketedBinder| ($hlookI : dispatchBody $defsR $qR = some $bR)))
    let hpre ← `(term| fun st qu _ _ acts d =>
      st = $rT ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
    let hpost ← `(term| fun s' q' acts' d' =>
      s' = $sT ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
    bnds := bnds.push (← `(bracketedBinder| ($hbodyI : Spec $bR $hpre $hpost)))
    let inStack ← if tag == "eval" then `(term| ($qR) :: $rT)
      else do
        let fT : Term := ⟨mkIdent (fName.get!)⟩
        `(term| ($qR) :: $fT :: $rT)
    let pre ← `(term| fun st qu _ _ acts d =>
      st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
    let post ← `(term| fun s' q' acts' d' =>
      s' = $sT ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
    let ty ← `(term| Spec ($prog) $pre $post)
    FbmEff.elabQuotDecl thm bnds ty axiom? allow?
    return
  if tag == "cons" then
    let aName ← match
        FbmEff.asIdent (FbmEff.resolveChoice inSide.elems[0]!) with
      | some n => pure n
      | none => throwError m!"fbm_effect: cons value must be a bare variable"
    let bName ← match (inSide.slots[0]!).ident with
      | some b => pure b
      | none => throwError m!"fbm_effect: cons input needs [B]"
    let co := outSide.slots[0]!
    let ca ← match co.consA with
      | some a => pure a
      | none => throwError m!"fbm_effect: cons output needs [A B]"
    let cb ← match co.consB with
      | some b => pure b
      | none => throwError m!"fbm_effect: cons output needs [A B]"
    if ca != aName || cb != bName then
      throwError m!"fbm_effect: cons output must be built from the input value and quotation"
    let effIn ← match inSide.namedRest with
      | some r => pure r.getId
      | none => pure `rest
    let effOut ← match outSide.namedRest with
      | some r => pure r.getId
      | none => pure `rest
    if effIn != effOut then
      throwError m!"fbm_effect: cons input and output rests must match"
    let aI := mkIdent aName
    let aT : Term := ⟨aI⟩
    let bI := mkIdent bName
    let bT : Term := ⟨bI⟩
    let rI := mkIdent effIn
    let rT : Term := ⟨rI⟩
    let mut bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder) := #[]
    bnds := bnds.push (← `(bracketedBinder| ($defsI : Defs)))
    bnds := bnds.push (← `(bracketedBinder| ($aI : Int)))
    bnds := bnds.push (← `(bracketedBinder| ($bI : Int)))
    bnds := bnds.push (← `(bracketedBinder| ($rI : Stack)))
    bnds := bnds.push (← `(bracketedBinder| ($qqI : Stack)))
    for w in withBndrs do
      bnds := bnds.push w
    let inStack ← `(term| ($bT) :: ($aT) :: $rT)
    let lenT ← `(term| ((256 + ($defsR).length : Nat) : Int))
    let dExt ← `(term| ($defsR) ++ [[Tok.push $aT, Tok.call $bT]])
    let pre ← `(term| fun st qu _ _ acts d =>
      st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
    let post ← `(term| fun s' q' acts' d' =>
      s' = ($lenT) :: $rT ∧ q' = $qqR ∧ acts' = [] ∧ d' = $dExt)
    let ty ← `(term| Spec ($prog) $pre $post)
    FbmEff.elabQuotDecl thm bnds ty axiom? allow?
    return
  if tag == "fun" then
    let sIn := inSide.slots[0]!
    let sOut := outSide.slots[0]!
    let x ← match sIn.funX with
      | some n => pure n
      | none => throwError m!"fbm_effect: fun slot needs [X => F X]"
    let f ← match sIn.funF with
      | some n => pure n
      | none => throwError m!"fbm_effect: fun slot needs [X => F X]"
    if sOut.funX != some x || sOut.funF != some f then
      throwError m!"fbm_effect: fun slots must mirror on input and output"
    let effIn ← match inSide.namedRest with
      | some r => pure r.getId
      | none => pure `rest
    let effOut ← match outSide.namedRest with
      | some r => pure r.getId
      | none => pure `rest
    if effIn != effOut then
      throwError m!"fbm_effect: fun input and output rests must match"
    let taken := withNames ++ [effIn, f, x]
    let qI := mkIdent (FbmEff.freshSupply "Q" taken)
    let bI := mkIdent (FbmEff.freshSupply "body" (qI.getId :: taken))
    let fI := mkIdent f
    let xI := mkIdent x
    let frI := mkIdent `fr
    let qrI := mkIdent `qr
    let rI := mkIdent effIn
    let qR : Term := ⟨qI⟩
    let bR : Term := ⟨bI⟩
    let fT : Term := ⟨fI⟩
    let xT : Term := ⟨xI⟩
    let frT : Term := ⟨frI⟩
    let qrT : Term := ⟨qrI⟩
    let rT : Term := ⟨rI⟩
    let mut bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder) := #[]
    bnds := bnds.push (← `(bracketedBinder| ($defsI : Defs)))
    bnds := bnds.push (← `(bracketedBinder| ($qI : Int)))
    bnds := bnds.push (← `(bracketedBinder| ($fI : Int → Int)))
    bnds := bnds.push (← `(bracketedBinder| ($bI : List Tok)))
    bnds := bnds.push (← `(bracketedBinder| ($rI : Stack)))
    bnds := bnds.push (← `(bracketedBinder| ($qqI : Stack)))
    for w in withBndrs do
      bnds := bnds.push w
    let hlookI := mkIdent `hlookupQ
    let hbodyI := mkIdent `hbodyQ
    bnds := bnds.push
      (← `(bracketedBinder| ($hlookI : dispatchBody $defsR $qR = some $bR)))
    let hbodyQT ← `(term| ∀ ($xI : Int) ($frI $qrI : Stack), Spec $bR
      (fun st q0 _ _ acts d => st = $xT :: $frT ∧ q0 = $qrT ∧ acts = [] ∧ d = $defsR)
      (fun s' q' acts' d' => s' = ($fT $xT) :: $xT :: $frT ∧ q' = $qrT ∧ acts' = [] ∧ d' = $defsR))
    bnds := bnds.push (← `(bracketedBinder| ($hbodyI : $hbodyQT)))
    let inStack ← `(term| ($qR) :: $rT)
    let pre ← `(term| fun st qu _ _ acts d =>
      st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
    let post ← `(term| fun s' q' acts' d' =>
      s' = $inStack ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
    let ty ← `(term| Spec ($prog) $pre $post)
    FbmEff.elabQuotDecl thm bnds ty axiom? allow?
    return
  throwError m!"fbm_effect: unsupported quotation shape for {prim}"

-- Verbatim pre-assembled output stack (2.1c-iii): a single non-ident
-- output element whose syntax contains a `++` atom. The emitter passes
-- the fully assembled `_out_stack_lean` expression as one term exactly
-- when the assembly needs `++` (rest-anywhere `R ++ [A]`, splice
-- `[(0)] ++ [(Q)] ++ SpecHist2 ...`); the macro uses it as-is instead
-- of `mkStackList`. The `++` discriminator matches the emitter branch
-- exactly (whole-string-as-one-term iff the assembled output contains
-- `++`); a lone `++` never arises inside a plain element (F♭m `++` is
-- inc, translated to `+ 1`). Defined above `elabGeneric` (2.1c-iv uses
-- it on the generic path too; Lean needs the def before both uses).
partial def FbmEff.hasPlusPlus : Syntax → Bool
  | s =>
    if s.isAtom then FbmEff.stripSpaces (FbmEff.atomVal s) == "++"
    else s.getArgs.toList.any FbmEff.hasPlusPlus

-- A bare rest occurrence (`rest` itself, not a projection like
-- `R.length`): scalar outputs only ever touch the rest through
-- `.length` (the rest rides the `mkStackList` tail), while a spliced
-- output threads the rest list itself (`SpecHist2 F N.toNat A rest`).
partial def FbmEff.hasBareRest : Syntax → Name → Bool
  | s, n =>
    if s.isIdent then s.getId == n
    else s.getArgs.toList.any (FbmEff.hasBareRest · n)

/-- Head ident of a (possibly parenthesised) term application, for distinguishing
    `Stack`-valued splice calls (`SpecHist2`, `SpecIter`, `intRange`) from scalar
    fold calls (`List.sum`, `List.prod`, `Fbm.*Fn`). -/
partial def FbmEff.appHeadIdent? (s : Syntax) : Option Name :=
  if s.getKind == `Lean.Parser.Term.paren && s.getNumArgs >= 3 then
    FbmEff.appHeadIdent? (s.getArg 1)
  else if s.getKind == `Lean.Parser.Term.app && s.getNumArgs >= 1 then
    if (s.getArg 0).isIdent then some (s.getArg 0).getId else none
  else none

def FbmEff.isStackSpliceHead (n : Name) : Bool :=
  n == `SpecHist2 || n == `SpecIter || n == `intRange

def FbmEff.verbatimOut (outSide : FbmEff.Side) (restName : Name) : Option Term :=
  if outSide.elems.size != 1 then none
  else
    -- Elements arrive unwrapped (`parseSide` splices `termElems`, so
    -- the `fbmElem_` layer is gone; probed: `fallbackTerm` on the
    -- bare `term_++_` node misses and the `++` output fell through
    -- to `mkStackList`, mistyping as `List Stack`). A bare spliced
    -- trajectory (`times`: `SpecHist2 F N.toNat A rest`, no `++`)
    -- falls through the same way, so only `++` or a known stack-splice
    -- head (`SpecHist2`/`SpecIter`/`intRange`) mentioning bare rest is
    -- returned verbatim; scalar folds (`List.sum R`, `Fbm.reduceFn ... R defs`)
    -- stay on the element path (`mkStackList`).
    let t := outSide.elems[0]!
    let inner := match FbmEff.fallbackTerm t with | some u => u | none => t
    if inner.isIdent then none
    else if FbmEff.hasPlusPlus inner then some ⟨inner⟩
    else match FbmEff.appHeadIdent? inner with
      | some h =>
        if FbmEff.isStackSpliceHead h && FbmEff.hasBareRest inner restName then some ⟨inner⟩
        else none
      | none => none

/-- Generic 2.1a synthesis: straight-line + requires/ensures + IO.
    Emits a `Spec` / `SpecErr` / `SpecExact` / `SpecIO` / `SpecExit`
    theorem proved by bare `fbm_verify`. -/
def FbmEff.elabGeneric (stx thmStx progStx : Syntax)
    (proof? : Option Syntax := none) (axiom? : Option Syntax := none)
    (allow? : Option (Array Name) := none) : CommandElabM Unit := do
  let thm : TSyntax `ident := ⟨thmStx⟩
  let prog : Term := ⟨progStx⟩
  let prim := FbmEff.progPrim progStx
  let req? ← FbmEff.getOptTerm (stx.getArg 3)
  let ensRaw? ← FbmEff.getOptTerm (stx.getArg 4)
  -- Re-scope free post variables in `ensures` (`s'`/`q'`/`acts'`/
  -- `d'`) onto the quotation-hygienic post lambda binders built
  -- below; unscoped, they would auto-bind as separate universally
  -- quantified variables and constrain nothing.
  let ens? ← match ensRaw? with
    | none => pure none
    | some e => do
      let sP ← `(term| s')
      let qP ← `(term| q')
      let aP ← `(term| acts')
      let dP ← `(term| d')
      pure (some (⟨FbmEff.substFreeIdents e.raw []
        [(Name.mkSimple "s'", sP.raw), (Name.mkSimple "q'", qP.raw),
         (Name.mkSimple "acts'", aP.raw),
         (Name.mkSimple "d'", dP.raw)]⟩ : Term))
  let flag? ← FbmEff.getFlag (stx.getArg 5)
  let withNodes := FbmEff.collectWithBinders (stx.getArg 6)
  let withBndrs : Array (TSyntax `Lean.Parser.Term.bracketedBinder) :=
    withNodes.toArray.map fun n => (⟨n⟩ : TSyntax `Lean.Parser.Term.bracketedBinder)
  let withNames := withNodes.flatMap FbmEff.withBoundNames
  if let some reqT := req? then
    if let some why := FbmEff.unsatReason (reqT.raw.reprint.getD "") then
      throwError m!"fbm_effect: requires hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  for n in withNodes do
    if let some bt := FbmEff.binderType n then
      if let some why := FbmEff.unsatReason (bt.reprint.getD "") then
        throwError m!"fbm_effect: binder hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  let inMany := stx.getArg 9
  let outMany := stx.getArg 11
  let inElems := if inMany.getNumArgs == 0 then #[] else (inMany.getArg 0).getArgs
  let outElems := if outMany.getNumArgs == 0 then #[] else (outMany.getArg 0).getArgs
  let inSide ← FbmEff.parseSide inElems
  let outSide ← FbmEff.parseSide outElems

  -- Quotation shapes (2.1b): any slot dispatches to dedicated
  -- synthesis; the straight-line rest rules below do not apply
  -- (input and output rests differ by design).
  if !inSide.slots.isEmpty || !outSide.slots.isEmpty then
    FbmEff.elabQuot stx thmStx progStx inSide outSide proof? axiom? allow?
    return

  -- `@by-axiom` here also serves per-file verification's
  -- imported words: an axiom states the *same* declaration its own
  -- file proves, so `ensures` and every kind flag (exact/io/exit) are
  -- allowed -- they shape the statement type below, and there are no
  -- witnesses to substitute into a proof that does not exist. The
  -- axiom branch silences the unused-variable linter.
  -- (No `@by-axiom` restriction on ensures / kind flags: the type below
  -- is built the same either way, and an axiom has no proof to weaken.)
  if inSide.errorTok then
    throwError m!"fbm_effect: ERROR is only allowed as the whole output"
  let isErr := outSide.errorTok
  if isErr then
    if !outSide.elems.isEmpty || outSide.namedRest.isSome || outSide.anonRest || outSide.empty then
      throwError m!"fbm_effect: ERROR must be the whole output"
    if flag? != some "error" then
      throwError m!"fbm_effect: ERROR output needs the error flag"
  else if flag? == some "error" then
    throwError m!"fbm_effect: error flag needs ERROR output"
  if flag? == some "io" && !(prim == "getc" || prim == "clock" || prim == "rand") then
    throwError m!"fbm_effect: io flag needs a getc/clock/rand program"
  if (prim == "getc" || prim == "rand" || prim == "clock") && flag? != some "io" then
    throwError m!"fbm_effect: getc/clock/rand need the io flag"
  -- (2.1c-vi-1) Runq two rests: the input rest auto-binds as usual;
  -- a differing output rest rides an emitter-supplied `(S : Stack)`
  -- with-item (plus `hlookup`/`hbody` contracts), never auto-bound.
  -- Gated on all three so straight-line mismatches still error.
  -- (2.1c-vi-4) Branch two rests: the output rest rides an
  -- emitter-supplied with-item alongside the chosen arm's body
  -- contract; the lookup side is any `hlookup`-prefixed with name
  -- (`hlookup` for vi-1 single-slot words, the `hlookup<code>` pair
  -- for branch, exactly as the Python `_emit_spec_direct` spells
  -- them). Strictly a superset acceptance: every vi-1 decl passes
  -- unchanged, and synthesis below is untouched.
  let mut runqOut : Option Name := none
  let inName? : Option Name := inSide.namedRest.map (·.getId)
  let outName? : Option Name := outSide.namedRest.map (·.getId)
  match inName?, outName? with
  | some a, some b =>
    if a != b then
      if withNames.contains b && withNames.contains `hbody
          && withNames.any (fun n => "hlookup".isPrefixOf n.toString) then
        runqOut := some b
      else throwError m!"fbm_effect: rest named differently on input and output"
  | none, some _ =>
    if !inSide.empty then
      throwError m!"fbm_effect: the output names a rest the input does not name"
  | _, _ => pure ()
  let restName : Name := match inName? with
    | some n => n
    | none => match outName? with
      | some n => n
      | none => `rest
  let restStx : TSyntax `ident := match inSide.namedRest with
    | some r => ⟨r⟩
    | none => match outSide.namedRest with
      | some r => ⟨r⟩
      | none => mkIdent `rest
  let inExplicit := inSide.anonRest || inSide.namedRest.isSome
  let outExplicit := outSide.anonRest || outSide.namedRest.isSome
  let inRest := !inSide.empty
  let outRest := outExplicit || (!outSide.empty && !inSide.empty && !inExplicit)
  -- Shape arities.
  if prim == "getc" then
    if inSide.elems.size != 0 || outSide.elems.size != 1 then
      throwError m!"fbm_effect: getc needs an empty input and a single output"
    if ens?.isNone then throwError m!"fbm_effect: getc needs an ensures range"
  if prim == "clock" then
    if inSide.elems.size != 0 || outSide.elems.size != 1 then
      throwError m!"fbm_effect: clock needs an empty input and a single output"
    if ens?.isSome then throwError m!"fbm_effect: clock takes no ensures"
  if prim == "rand" then
    if inSide.elems.size != 1 || outSide.elems.size != 1 then
      throwError m!"fbm_effect: rand needs exactly one input and one output"
    if !(outSide.elems[0]!).isIdent then
      throwError m!"fbm_effect: rand needs a bare output variable"
    if ens?.isNone then throwError m!"fbm_effect: rand needs an ensures range"
  if flag? == some "exit" then
    if inSide.elems.size != 1 || outSide.elems.size != 0 then
      throwError m!"fbm_effect: exit needs exactly one input and no output"
  if (prim == "putc" || prim == "putn") && inSide.elems.isEmpty then
    throwError m!"fbm_effect: putc/putn need exactly one input"
  -- Int binders: first-seen over inputs, outputs, requires, ensures.
  -- Oracle draws (`clock`/`rand`) drop output/ensures idents: the draw
  -- is the oracle head `o`, not the stated variable.
  -- Non-oracle words with an `ensures` clause existentially bind fresh
  -- bare output variables that are referenced by `ensures` (e.g.
  -- `N X == Y requires 0 ≤ N ensures |Y - ...| ≤ 1`) inside the post
  -- instead of universally quantifying them.
  let isOracleDraw := prim == "rand" || prim == "clock"
  let isSpecPost := flag? != some "error" && prim != "getc" && prim != "clock" &&
    prim != "rand" && flag? != some "exit"
  let mut inCands : List Name := []
  for t in inSide.elems do
    inCands := FbmEff.collectIdents t inCands
  if let some r := req? then
    inCands := FbmEff.collectIdents r.raw inCands
  for w in withNodes do
    if let some ty := FbmEff.binderType w then
      inCands := FbmEff.collectIdents ty inCands
  let mut ensCands : List Name := []
  if !isOracleDraw then
    if let some e := ens? then
      ensCands := FbmEff.collectIdents e.raw ensCands
  if outSide.namedRest2.isSome then
    throwError m!"fbm_effect: two-rest pattern is only allowed on the input side"
  let rest2Name? : Option Name := inSide.namedRest2.map (·.getId)
  let isFreeVar (n : Name) : Bool :=
    n != restName && rest2Name? != some n && !withNames.contains n && !FbmEff.stoplist.contains n
  let mut freshEnsOutVars : List Name := []
  if isSpecPost && ens?.isSome then
    for t in outSide.elems do
      if t.isIdent then
        let n := t.getId
        if isFreeVar n && !inCands.contains n && ensCands.contains n && !freshEnsOutVars.contains n then
          freshEnsOutVars := freshEnsOutVars ++ [n]
  let mut cands : List Name := []
  for t in inSide.elems do
    cands := FbmEff.collectIdents t cands
  if !isOracleDraw then
    for t in outSide.elems do
      cands := FbmEff.collectIdents t cands
  if let some r := req? then
    cands := FbmEff.collectIdents r.raw cands
  if !isOracleDraw then
    if let some e := ens? then
      cands := FbmEff.collectIdents e.raw cands
  let vars := cands.filter fun n =>
    isFreeVar n && !freshEnsOutVars.contains n
  -- Binders: defs, Int vars, rest, oracle draw, hw, qq, with.
  let defsI := mkIdent `defs
  let qqI := mkIdent `qq
  let mut bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder) := #[]
  let defsB ← `(bracketedBinder| ($defsI : Defs))
  bnds := bnds.push defsB
  for v in vars do
    let vi := mkIdent v
    let vb ← `(bracketedBinder| ($vi : Int))
    bnds := bnds.push vb
  if inRest || (outRest && !isErr) then
    let restB ← `(bracketedBinder| ($restStx : Stack))
    bnds := bnds.push restB
  if let some r2 := inSide.namedRest2 then
    let r2Stx : TSyntax `ident := ⟨r2⟩
    let rest2B ← `(bracketedBinder| ($r2Stx : Stack))
    bnds := bnds.push rest2B
  let oI := mkIdent `o
  let oR : Term := ⟨oI⟩
  let tailI := mkIdent `tail
  let tailR : Term := ⟨tailI⟩
  if prim == "rand" || prim == "clock" then
    let oB ← `(bracketedBinder| ($oI : Int))
    bnds := bnds.push oB
  if prim == "getc" then
    let tailB ← `(bracketedBinder| ($tailI : In))
    bnds := bnds.push tailB
  else if prim == "rand" || prim == "clock" then
    let tailB ← `(bracketedBinder| ($tailI : Oracle))
    bnds := bnds.push tailB
  if prim == "getc" then
    match ens? with
    | some e =>
      let hbI := mkIdent `_hbyte
      let hbB ← `(bracketedBinder| ($hbI : $e))
      bnds := bnds.push hbB
    | none => throwError m!"fbm_effect: getc needs an ensures range"
  if let some r := req? then
    let hwI := mkIdent `hw
    let hwB ← `(bracketedBinder| ($hwI : $r))
    bnds := bnds.push hwB
  let qqB ← `(bracketedBinder| ($qqI : Stack))
  bnds := bnds.push qqB
  for w in withBndrs do
    bnds := bnds.push w
  -- Pre/post/type per shape.
  let defsR : Term := ⟨defsI⟩
  let qqR : Term := ⟨qqI⟩
  let restT : Term := ⟨restStx⟩
  -- (2.1c-vi-1) Runq output tail: the with-supplied `S`, else the rest.
  let outRestT : Term ← match runqOut with
    | some b => pure ⟨mkIdent b⟩
    | none => pure restT
  let nilT ← `(term| [])
  let inTail : Term ← match inSide.namedRest2 with
    | some r2 =>
      let r2T : Term := ⟨r2⟩
      `(term| $r2T ++ $restT)
    | none => pure (if inRest then restT else nilT)
  let inStack ← FbmEff.mkStackList inSide.elems.toList inTail
  let pre ← `(term| fun st qu _ _ acts d => st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
  let ty : Term ←
    if flag? == some "error" then
      `(term| SpecErr ($prog) $pre)
    else if prim == "getc" then
      let nT : Term := ⟨outSide.elems[0]!⟩
      let preG ← `(term| fun st qu inp _ acts d => st = $inStack ∧ qu = $qqR ∧ inp = $nT :: $tailR ∧ acts = [] ∧ d = $defsR)
      let postG ← `(term| fun s' q' acts' d' => s' = $nT :: $inStack ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
      `(term| SpecIO ($prog) $preG $postG)
    else if prim == "clock" then
      let preC ← `(term| fun st qu _ orc acts d => st = $inStack ∧ qu = $qqR ∧ orc = $oR :: $tailR ∧ acts = [] ∧ d = $defsR)
      let postC ← `(term| fun s' q' acts' d' => s' = $oR :: $inStack ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
      `(term| SpecIO ($prog) $preC $postC)
    else if prim == "rand" then
      let mT : Term := ⟨inSide.elems[0]!⟩
      let nName := (outSide.elems[0]!).getId
      let omT ← `(term| ($oR % $mT))
      let trueT ← `(term| True)
      let ensT := ens?.getD trueT
      let ensS : Term := ⟨FbmEff.substSyn ensT.raw nName omT.raw⟩
      let outStackR ← FbmEff.mkStackList [omT.raw] restT
      let preR ← `(term| fun st qu _ orc acts d => st = $inStack ∧ qu = $qqR ∧ orc = $oR :: $tailR ∧ acts = [] ∧ d = $defsR)
      let postR ← `(term| fun s' q' acts' d' => s' = $outStackR ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR ∧ $ensS)
      `(term| SpecIO ($prog) $preR $postR)
    else if flag? == some "exit" then
      let top : Term := ⟨inSide.elems[0]!⟩
      let postE ← `(term| fun code acts' d' => code = $top ∧ acts' = [] ∧ d' = $defsR)
      `(term| SpecExit ($prog) $pre $postE)
    else
      -- Verbatim pre-assembled output (2.1c-iv): a single `++` term
      -- rides as-is (defined-word composition over a fun slot, e.g.
      -- `loop`: `[(Q)] ++ (SpecHist2 ...)`; `times`: bare
      -- `SpecHist2 ... rest`); otherwise the element path
      -- mis-types it as `List Stack` (probed).
      let outStack ← match FbmEff.verbatimOut outSide restName with
        | some t => pure t
        | none => FbmEff.mkStackList outSide.elems.toList (if outRest then outRestT else nilT)
      let trace : Term ←
        if prim == "putc" then
          let top : Term := ⟨inSide.elems.back!⟩
          `(term| [] ++ [IOAction.putc ($top)])
        else if prim == "putn" then
          let top : Term := ⟨inSide.elems.back!⟩
          `(term| [] ++ [IOAction.putn ($top)])
        else if prim == "print" then
          `(term| [] ++ [IOAction.print ($restT)])
        else `(term| [])
      -- The extra conjunct is built inline (not spliced as `And post ens`:
      -- a spliced `fun` post elaborates without its expected type and the
      -- `And` application then mismatches). With no `ensures` there is
      -- no trailing conjunct at all (2.1c-ii: the Python `_spec_post`
      -- emits none, and callers composing over the lemma — e.g. `isqrt`
      -- over `__next_effect` — diverge on a stray `∧ True`).
      -- `grow` / `exactgrow` (sequence-slot change): the word allocates
      -- quotations at runtime, so defs grows by extension instead of
      -- staying equal. The ensures clause pins the allocated code's
      -- lookup in `d'` and its body contract.
      let defsPost : Term ←
        if flag? == some "grow" || flag? == some "exactgrow" then
          `(term| ∃ extra : Defs, d' = $defsR ++ extra)
        else `(term| d' = $defsR)
      let mut postBody ← match ens? with
        | some e => `(term| s' = $outStack ∧ q' = $qqR ∧ acts' = $trace ∧ $defsPost ∧ $e)
        | none => `(term| s' = $outStack ∧ q' = $qqR ∧ acts' = $trace ∧ $defsPost)
      for v in freshEnsOutVars.reverse do
        let vi := mkIdent v
        postBody ← `(term| Exists (fun ($vi : Int) => $postBody))
      let post ← `(term| fun s' q' acts' d' => $postBody)
      if flag? == some "exact" || flag? == some "exactgrow" then `(term| SpecExact ($prog) $pre $post)
      else `(term| Spec ($prog) $pre $post)
  -- Proof body: spliced `@by-proof` tactic sequence (2.1c-i) or bare
  -- `fbm_verify` (the tactic resolves callees itself via whnf + auto-apply).
  -- Proof body: spliced `@by-proof` tactic sequence (2.1c-i) or bare
  -- `fbm_verify` (the tactic resolves callees itself via whnf + auto-apply).
  -- With `axiom?` (2.1c-ii) there is no proof: the identical statement
  -- emits as an `axiom` (the justification lives in the generator's
  -- `-- ASSUMED:` source comment, which `check.py` reads; the macro
  -- never sees it).
  match axiom? with
  | some _ =>
    if proof?.isSome then
      throwError m!"fbm_effect: @by-proof and @by-axiom cannot combine"
    -- Unused-hyp binders (`hself`/`hlookup`) never occur in an axiom
    -- body, so the linter would flag every assumed word; silence it
    -- for the axiom only (the Python `∀`-type spelling never warned).
    let cmd ← `(command| set_option linter.unusedVariables false in axiom $thm:ident $bnds:bracketedBinder* : $ty)
    elabCommand cmd
  | none =>
    let proofTac : TSyntax `Lean.Parser.Tactic.tacticSeq ← match proof?, allow? with
      | some tac, _ => pure ⟨tac⟩
      | none, some names =>
        let idents : Array (TSyntax `ident) := names.map mkIdent
        `(tacticSeq| fbm_verify_sealed [$[$idents],*])
      | none, none => `(tacticSeq| fbm_verify)
    let cmd ← `(command| theorem $thm:ident $bnds:bracketedBinder* : $ty := by $proofTac)
    elabCommand cmd

/-- Substring test (`String.containsSubstr` is absent in this toolchain;
`replace` with `""` differs iff the needle occurred). -/
def FbmEff.hasInfix (hay ned : String) : Bool :=
  hay.replace ned "" != hay

/-- Whether the name occurs as a whole word in the text (mirrors the
exact/case-insensitive whole-word pattern matches in Python). -/
def FbmEff.wordIn (text pat : String) : Bool :=
  text.splitToList (· == ' ') |>.any (· == pat)

/-- Idents mentioned in single-name `h*` `with` hypothesis types (mirrors
the `fun_qs` exclusion in Python: the code var `Q` is determined by its
`hlookupQ` contract, so it never joins `generalizing`). Multi-name
binders are value binders, skipped. -/
def FbmEff.withHypIdents (nodes : List Syntax) : List Name :=
  nodes.flatMap fun b =>
    match FbmEff.withBoundNames b with
    | [n] => if "h".isPrefixOf n.toString then
        match FbmEff.binderType b with
        | some t => FbmEff.collectIdents t []
        | none => []
      else []
    | _ => []

/-- Bare head of an applied prog (`_loopProg lit0 lit1` → `_loopProg`;
a list literal or other prog has none). The self-prog leads every
induction dep list (probed on `!`/`ilb`: the composer needs the
peel guide before `ih`, and callee specs prove unnecessary). -/
partial def FbmEff.progHead : Syntax → Option (TSyntax `ident)
  | .node _ k args =>
    if k == `Lean.Parser.Term.app && args.size == 2 then
      FbmEff.progHead (args[0]!)
    else none
  | s => if s.isIdent then some ⟨s⟩ else none

/-- Induction target: the Int binder named by the pattern. Whole-word
match, case-sensitive first then case-insensitive (mirrors the
`_emit_induction_skeleton` whole-word search); clean error when the
pattern names nothing (the emitter is told to ask for `on <measure>`). -/
def FbmEff.indTarget (pat : String) (intVars : List Name) : CommandElabM Name := do
  let words := pat.splitToList (fun c => !(c.isAlphanum || c == '_' || c == '\''))
  for v in intVars do
    if words.any (· == v.toString) then return v
  let low := words.map (·.toLower)
  for v in intVars do
    if low.any (· == v.toString.toLower) then return v
  throwError m!"fbm_effect: @by-induction pattern names no Int binder; write `@by-induction ... on <measure>`"

/-- Recursive induction synthesis (2.1c-iii): List (`R.length`), Nat
(`N - 1`), and single-var division-countdown (`N >> 1`) skeletons over
the generic-path statement plus rec `with` items. Statement mirrors
`_emit_spec_recursive` (rec binders/hyps ride `with`, spliced after
`qq`; `exact` selects `SpecExact`); proofs mirror
`_emit_induction_skeleton` textually except dep lists, which lead
with the bare self-prog head (peel guide) then `hbody*` / `ih_call` /
`ih` — probed per arm in 2.1c-iii (`!` needs `[_Prog(, ih)]`, `ilb`
needs `[ilbProg(, ih_call, ih)]`; callee specs unnecessary).
`ilog`'s base arm is the exception and stays on the Python path).
`ensures` never rides the declaration (equational `where` substitutes
into the stacks emitter-side, as in 2.1c-i/ii); quotation slots never
reach here (fun slots arrive pre-mapped to their code var `Q`). -/
def FbmEff.elabInduction (stx thmStx progStx patStx : Syntax) : CommandElabM Unit := do
  let thm : TSyntax `ident := ⟨thmStx⟩
  let prog : Term := ⟨progStx⟩
  let pat : Term := ⟨patStx⟩
  let req? ← FbmEff.getOptTerm (stx.getArg 3)
  let ens? ← FbmEff.getOptTerm (stx.getArg 4)
  let flag? ← FbmEff.getFlag (stx.getArg 5)
  let withNodes := FbmEff.collectWithBinders (stx.getArg 6)
  let withBndrs : Array (TSyntax `Lean.Parser.Term.bracketedBinder) :=
    withNodes.toArray.map fun n => (⟨n⟩ : TSyntax `Lean.Parser.Term.bracketedBinder)
  let withNames := withNodes.flatMap FbmEff.withBoundNames
  if let some reqT := req? then
    if let some why := FbmEff.unsatReason (reqT.raw.reprint.getD "") then
      throwError m!"fbm_effect: requires hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  for n in withNodes do
    if let some bt := FbmEff.binderType n then
      if let some why := FbmEff.unsatReason (bt.reprint.getD "") then
        throwError m!"fbm_effect: binder hypothesis is manifestly unsatisfiable ({why}); a vacuous hypothesis can never count as proven"
  let inMany := stx.getArg 9
  let outMany := stx.getArg 11
  let inElems := if inMany.getNumArgs == 0 then #[] else (inMany.getArg 0).getArgs
  let outElems := if outMany.getNumArgs == 0 then #[] else (outMany.getArg 0).getArgs
  let inSide ← FbmEff.parseSide inElems
  let outSide ← FbmEff.parseSide outElems
  if !inSide.slots.isEmpty || !outSide.slots.isEmpty then
    throwError m!"fbm_effect: @by-induction takes no quotation slots (2.1b path, vii)"
  if ens?.isSome then
    throwError m!"fbm_effect: @by-induction takes no ensures (witnesses substitute into the stacks)"
  if inSide.errorTok || outSide.errorTok then
    throwError m!"fbm_effect: ERROR is only allowed as the whole output"
  if outSide.errorTok then
    throwError m!"fbm_effect: @by-induction cannot be used on an ERROR effect"
  if outSide.namedRest2.isSome then
    throwError m!"fbm_effect: two-rest pattern is only allowed on the input side"
  let head : String ← match flag? with
    | some "exact" => pure "SpecExact"
    | some f => throwError m!"fbm_effect: @by-induction takes no {f} flag"
    | none => pure "Spec"
  for t in inSide.elems do
    if !t.isIdent then
      throwError m!"fbm_effect: @by-induction inputs must be plain variables"
  let inName? : Option Name := inSide.namedRest.map (·.getId)
  let outName? : Option Name := outSide.namedRest.map (·.getId)
  match inName?, outName? with
  | some a, some b =>
    if a != b then throwError m!"fbm_effect: rest named differently on input and output"
  | none, some _ =>
    if !inSide.empty then
      throwError m!"fbm_effect: the output names a rest the input does not name"
  | _, _ => pure ()
  let restName : Name := match inName? with
    | some n => n
    | none => match outName? with
      | some n => n
      | none => `rest
  let restStx : TSyntax `ident := match inSide.namedRest with
    | some r => ⟨r⟩
    | none => match outSide.namedRest with
      | some r => ⟨r⟩
      | none => mkIdent `rest
  let inExplicit := inSide.anonRest || inSide.namedRest.isSome
  let outExplicit := outSide.anonRest || outSide.namedRest.isSome
  let inRest := !inSide.empty
  let outRest := outExplicit || (!outSide.empty && !inSide.empty && !inExplicit)
  -- Int binders: first-seen over inputs, outputs (verbatim term
  -- included), requires. No `ensures` (forbidden above).
  let mut cands : List Name := []
  for t in inSide.elems do
    cands := FbmEff.collectIdents t cands
  for t in outSide.elems do
    cands := FbmEff.collectIdents t cands
  if let some r := req? then
    cands := FbmEff.collectIdents r.raw cands
  let rest2Name? : Option Name := inSide.namedRest2.map (·.getId)
  let vars := cands.filter fun n =>
    n != restName && rest2Name? != some n && !withNames.contains n && !FbmEff.stoplist.contains n
  -- Binders: defs, Int vars, rest, hw, qq, with (rec + hbody).
  let defsI := mkIdent `defs
  let qqI := mkIdent `qq
  let mut bnds : Array (TSyntax `Lean.Parser.Term.bracketedBinder) := #[]
  let defsB ← `(bracketedBinder| ($defsI : Defs))
  bnds := bnds.push defsB
  for v in vars do
    let vi := mkIdent v
    let vb ← `(bracketedBinder| ($vi : Int))
    bnds := bnds.push vb
  if inRest || outRest then
    let restB ← `(bracketedBinder| ($restStx : Stack))
    bnds := bnds.push restB
  if let some r2 := inSide.namedRest2 then
    let r2Stx : TSyntax `ident := ⟨r2⟩
    let rest2B ← `(bracketedBinder| ($r2Stx : Stack))
    bnds := bnds.push rest2B
  if let some r := req? then
    let hwI := mkIdent `hw
    let hwB ← `(bracketedBinder| ($hwI : $r))
    bnds := bnds.push hwB
  let qqB ← `(bracketedBinder| ($qqI : Stack))
  bnds := bnds.push qqB
  for w in withBndrs do
    bnds := bnds.push w
  let defsR : Term := ⟨defsI⟩
  let qqR : Term := ⟨qqI⟩
  let restT : Term := ⟨restStx⟩
  let nilT ← `(term| [])
  let inTail : Term ← match inSide.namedRest2 with
    | some r2 =>
      let r2T : Term := ⟨r2⟩
      `(term| $r2T ++ $restT)
    | none => pure (if inRest then restT else nilT)
  let inStack ← FbmEff.mkStackList inSide.elems.toList inTail
  let outStack ← match FbmEff.verbatimOut outSide restName with
    | some t => pure t
    | none => FbmEff.mkStackList outSide.elems.toList (if outRest then restT else nilT)
  let pre ← `(term| fun st qu _ _ acts d => st = $inStack ∧ qu = $qqR ∧ acts = [] ∧ d = $defsR)
  let post ← `(term| fun s' q' acts' d' => s' = $outStack ∧ q' = $qqR ∧ acts' = [] ∧ d' = $defsR)
  let ty ← if head == "SpecExact" then `(term| SpecExact ($prog) $pre $post)
    else `(term| Spec ($prog) $pre $post)
  -- Proof skeleton dispatch on the pattern text (lowercased, mirroring
  -- the `_emit_induction_skeleton` shape tests; `tdiv` countdowns and
  -- `countdown by 2` stay on the Python path and error here).
  -- The pattern arrives as an elaborated `term` (`toString` renders
  -- s-expressions, useless for matching), so match on the original
  -- source text (probed: `R.length` vs `(«term_-_» `N ...)`).
  let patText ← match pat.raw.getSubstring? with
    | some s => pure s.toString
    | none => throwError m!"fbm_effect: @by-induction pattern has no source text"
  let low := patText.toLower
  let hypNames := FbmEff.withHypIdents withNodes
  let mentioned (v : Name) : Bool := hypNames.contains v
  -- Body-contract hyps ride `with` as `hbody*` (emitter mirrors
  -- `_emit_spec_recursive`); they join base arms and precede `ih`.
  let hbodyTs : Array (TSyntax `term) :=
    withNames.filter (fun n => "hbody".isPrefixOf n.toString)
      |>.toArray.map fun n => ⟨mkIdent n⟩
  -- Splice/layout rules (all probed 2.1c-iii, do not "simplify"):
  -- * tactic/tacticSeq-typed splices fit neither induction-arm nor
  --   `if`-branch holes (antiquoter kind mismatch), so arm bodies are
  --   inline — only idents, terms, and term-array dep lists splice.
  -- * newline-separated top-level tactics do NOT parse inside
  --   `(tacticSeq| ...)` (layout columns come from the host file), so
  --   skeletons are single-line `;`-chains with every `by`-block
  --   parenthesised (HELP.md single-line rule).
  let isList := FbmEff.hasInfix low "r.length" || FbmEff.hasInfix low "r.tail"
  let isNat := FbmEff.hasInfix low "n - 1" || FbmEff.hasInfix low "n-1"
  let isShr := FbmEff.hasInfix low ">> 1" || FbmEff.hasInfix low ">>1" ||
    FbmEff.wordIn low "shr"
  let isTdiv := FbmEff.hasInfix low "/ 10" || FbmEff.hasInfix low "/10" ||
    FbmEff.wordIn low "tdiv"
  -- Dep lists lead with the bare self-prog head (peel guide; probed:
  -- `!` needs `[_Prog]`/`[_Prog, ih]`, `ilb` needs `[ilbProg]`/
  -- `[ilbProg, ih_call, ih]` — callee specs unnecessary), then any
  -- `hbody*` contracts, then `ih`. Units over a literal prog have no
  -- head and keep the old dep lists.
  let baseDeps : Array (TSyntax `term) := match FbmEff.progHead progStx with
    | some h => #[⟨h⟩]
    | none => #[]
  -- `ih` / `ih_call` splice as the SAME syntax node in binder and
  -- reference positions: a scope-free `mkIdent` reference misses the
  -- tactic-bound fvar (probed: `Unknown identifier ih`), while the
  -- quasiquote literal would get a different scope from a prebuilt
  -- ident — so binder and use share one prebuilt node exactly.
  -- `e` (the `N.toNat` equation) is the reverse: `FbmVerify` finds
  -- it by user name (`inductionTargetTerm`, `hasIH`), so it must be
  -- scope-free — a quasiquote literal's scope hides it (probed: the
  -- `!` / `_loop` / `ilb` leftovers all needed `e`).
  let ihB : TSyntax `ident := mkIdent `ih
  let ihCallB : TSyntax `ident := mkIdent `ih_call
  -- The equation name is a `binderIdent` hole (not `ident`), so the
  -- nat skeleton splices a hand-built `elimTarget` (same two-child
  -- shape the parser produces: `null[binderIdent[e]]` + target).
  -- The countdown `intro` uses the plain ident.
  let eB : TSyntax `ident := mkIdent `e
  let ihT : TSyntax `term := ⟨ihB⟩
  let ihCallT : TSyntax `term := ⟨ihCallB⟩
  let proofTac : TSyntax `Lean.Parser.Tactic.tacticSeq ←
    if isList && !isNat && !isShr && !isTdiv then
      if req?.isSome then
        throwError m!"fbm_effect: R.length induction takes no requires (vii)"
      if restName == `rest then
        throwError m!"fbm_effect: R.length induction needs a named rest"
      if !hbodyTs.isEmpty then
        throwError m!"fbm_effect: R.length induction takes no fun slots (vii)"
      -- The elim target reuses the user's own rest ident, wrapped in the
      -- real parser shape: `elimTarget` carries the absent binderIdent
      -- as an empty `null` node plus the term (probed from the parser:
      -- a bare ident child alone mis-elaborates the target).
      let elim : TSyntax `Lean.Parser.Tactic.elimTarget :=
        ⟨.node .none `Lean.Parser.Tactic.elimTarget
          #[.node .none `null #[], restStx]⟩
      let consDeps := baseDeps.push ihT
      `(tacticSeq| induction $elim generalizing $qqI with | nil => fbm_verify [$[$baseDeps],*] | cons a $restStx $ihB => fbm_verify [$[$consDeps],*])
    else if isNat && !isList then
      if req?.isNone then
        throwError m!"fbm_effect: N - 1 induction needs `requires 0 <= N`"
      let target ← FbmEff.indTarget low vars
      let tI := mkIdent target
      let mut gens : Array (TSyntax `ident) := #[tI, qqI]
      if inRest || outRest then gens := gens.push restStx
      for v in vars do
        if v != target && v != restName && !mentioned v then
          gens := gens.push (mkIdent v)
      let zeroDeps := baseDeps ++ hbodyTs
      let stepDeps := zeroDeps.push ihT
      -- Equation-name elim (hand-built: the hole is `binderIdent`,
      -- and a quasiquote literal scope would hide `e` from
      -- `FbmVerify.inductionTargetTerm`). The `null` group holds the
      -- binderIdent AND the `:` atom (probed: omitting the colon
      -- mis-elaborates the target, as the bare-ident case did).
      let tgt : Term ← `(($tI).toNat)
      let elimNat : TSyntax `Lean.Parser.Tactic.elimTarget :=
        ⟨.node .none `Lean.Parser.Tactic.elimTarget
          #[.node .none `null
            #[.node .none `Lean.binderIdent #[eB],
              .atom .none ":"], tgt]⟩
      `(tacticSeq| have hnn : 0 ≤ $tI := (by omega); induction $elimNat generalizing $[$gens]* with | zero => (have hN0 : $tI = 0 := (by omega); fbm_verify [$[$zeroDeps],*]) | succ k $ihB => (have hNe : $tI ≠ 0 := (by omega); fbm_verify [$[$stepDeps],*]))
    else if isShr && !isTdiv && !isList then
      if req?.isNone then
        throwError m!"fbm_effect: countdown induction needs `requires 0 <= N`"
      if vars.length != 1 then
        throwError m!"fbm_effect: countdown induction needs a single Int var (vii)"
      if !hbodyTs.isEmpty then
        throwError m!"fbm_effect: countdown induction takes no fun slots (vii)"
      let target ← FbmEff.indTarget low vars
      let tI := mkIdent target
      let mut gens : Array (TSyntax `ident) := #[tI, qqI]
      for v in vars do
        if v != target && v != restName && !mentioned v then
          gens := gens.push (mkIdent v)
      -- `by_cases` bullets cannot follow `;` (probed), so the rec arm
      -- uses tactic `if h : ... then ... else ...` (same hypotheses).
      -- Shared helpers in `Fbm.Arith` (`shr_toNat`, `shr_nonneg`, `shr`)
      -- and `Nat.strongRecOn` splice as scope-free `mkIdent`s: as
      -- quasiquote literals they carry macro scopes (`✝`) and miss
      -- the file-local/global env entries (probed on `ilb`), while
      -- scope-free names resolve exactly like Python-emitted text.
      let shrToNat : TSyntax `ident := mkIdent `shr_toNat
      let shrNonneg : TSyntax `ident := mkIdent `shr_nonneg
      let shrI : TSyntax `ident := mkIdent `shr
      let strongRecOn : TSyntax `ident := mkIdent `Nat.strongRecOn
      let elseDeps := baseDeps
      let recDeps := baseDeps.push ihCallT |>.push ihT
      `(tacticSeq| have hnn : 0 ≤ $tI := (by omega); have key : ∀ (m : Nat) ($tI : Int) ($qqI : Stack), 0 ≤ $tI → ($tI).toNat = m → Spec ($prog) $pre $post := (by intro m; induction m using $strongRecOn with | ind m $ihB => (intro $tI $qqI hnn0 $eB; if h : 1 < $tI then (have h_lt : ($shrI $tI 1).toNat < m := (by have h1 : ($shrI $tI 1).toNat = ($tI).toNat / 2 := $shrToNat $tI hnn0; omega); have h_nn2 : 0 ≤ $shrI $tI 1 := $shrNonneg $tI hnn0; have $ihCallB := $ihT (($shrI $tI 1).toNat) h_lt ($shrI $tI 1) $qqI h_nn2 rfl; fbm_verify [$[$recDeps],*]) else fbm_verify [$[$elseDeps],*])); exact key ($tI).toNat $tI $qqI hnn rfl)
    else if isTdiv && !isList then
      if req?.isNone then
        throwError m!"fbm_effect: countdown induction needs `requires 0 <= N`"
      if vars.length != 1 then
        throwError m!"fbm_effect: countdown induction needs a single Int var (vii)"
      if !hbodyTs.isEmpty then
        throwError m!"fbm_effect: countdown induction takes no fun slots (vii)"
      let target ← FbmEff.indTarget low vars
      let tI := mkIdent target
      let mut gens : Array (TSyntax `ident) := #[tI, qqI]
      for v in vars do
        if v != target && v != restName && !mentioned v then
          gens := gens.push (mkIdent v)
      -- tdiv-countdown (`ilog`, `N / 10`): mirrors the `isShr` branch
      -- with `tdiv $tI 10` as the recursive argument, split on
      -- `10 ≤ $tI`, and the `Fbm.Arith` helpers `tdiv10_toNat` / `tdiv10_nonneg`
      -- helpers spliced scope-free (same macro-scope rationale as `shr`).
      -- One deliberate difference (`ilog`'s guard is the composed
      -- `10 >=` = `lt` + `not`, not a single `gt`): the branch flag is
      -- the nested if `if (if N < 10 then 1 else 0) = 0 then 1 else 0`,
      -- which `branchOk`/`condOk` decline (they reject `ite` flags up
      -- front) and `splitSingle`/`omega` cannot decide (probed: omega
      -- abstracts the inner if as an opaque atom). Each arm therefore
      -- (a) pins the INNER-if value as `hinner`/`hinner0` (closed by
      -- `simp` over the arm hypothesis) and `simp only` rewrites it into
      -- the pre, collapsing the flag to a literal `1`/`0` so the cond is
      -- decided with no case split, and (b) peels the 7-token guard
      -- prefix explicitly (`dup`, `push 10`, `lt`, `push 0`, `eq`, `push
      -- lit0`, `push lit1` via `Spec.*_head` refines, which unify
      -- through the `Prog` defs and `++` — probed) so the typeclass-free
      -- `fbm_verify` below only searches the branch/call/post. Both are
      -- required: dropping (b) makes the search re-derive the composed
      -- guard and burn the heartbeat budget in `whnf`/`isDefEq`.
      let tdiv10ToNat : TSyntax `ident := mkIdent `tdiv10_toNat
      let tdiv10Nonneg : TSyntax `ident := mkIdent `tdiv10_nonneg
      let tdivI : TSyntax `ident := mkIdent `tdiv
      let strongRecOn : TSyntax `ident := mkIdent `Nat.strongRecOn
      let elseDeps := baseDeps
      let recDeps := baseDeps.push ihCallT |>.push ihT
      `(tacticSeq| have hnn : 0 ≤ $tI := (by omega); have key : ∀ (m : Nat) ($tI : Int) ($qqI : Stack), 0 ≤ $tI → ($tI).toNat = m → Spec ($prog) $pre $post := (by intro m; induction m using $strongRecOn with | ind m $ihB => (intro $tI $qqI hnn0 $eB; if h : 10 ≤ $tI then (have h_lt : ($tdivI $tI 10).toNat < m := (by have h1 : ($tdivI $tI 10).toNat = ($tI).toNat / 10 := $tdiv10ToNat $tI hnn0; omega); have h_nn2 : 0 ≤ $tdivI $tI 10 := $tdiv10Nonneg $tI hnn0; have $ihCallB := $ihT (($tdivI $tI 10).toNat) h_lt ($tdivI $tI 10) $qqI h_nn2 rfl; have hinner : (if $tI < 10 then (1:Int) else (0:Int)) = 0 := (by have h10 : ¬ $tI < 10 := (by omega); simp [h10]); refine Spec.dup_head ?_; refine Spec.push_head ?_; refine Spec.lt_head ?_; refine Spec.push_head ?_; refine Spec.eq_head ?_; refine Spec.push_head ?_; refine Spec.push_head ?_; simp only [hinner]; fbm_verify [$[$recDeps],*]) else (have hinner0 : (if $tI < 10 then (1:Int) else (0:Int)) = 1 := (by have h10 : $tI < 10 := (by omega); simp [h10]); refine Spec.dup_head ?_; refine Spec.push_head ?_; refine Spec.lt_head ?_; refine Spec.push_head ?_; refine Spec.eq_head ?_; refine Spec.push_head ?_; refine Spec.push_head ?_; simp only [hinner0]; fbm_verify [$[$elseDeps],*]))); exact key ($tI).toNat $tI $qqI hnn rfl)
    else
      throwError m!"fbm_effect: @by-induction pattern not recognised (expected R.length / N - 1 / N >> 1 / N / 10)"
  let cmd ← `(command| theorem $thm:ident $bnds:bracketedBinder* : $ty := by $proofTac)
  elabCommand cmd

@[command_elab fbmEffect]
def elabFbmEffect : CommandElab := fun stx => do
  let thmStx := stx.getArg 1
  let progStx := stx.getArg 2
  let thmName : Name := thmStx.getId
  let allow? := FbmEff.getAllow stx
  let clause? ← FbmEff.getClause stx
  if clause?.isSome && allow?.isSome then
    throwError m!"fbm_effect: allow clause is only wired for \
      default-proved effects in the sealed probe; @by-proof is \
      audited, @by-induction skeletons and axioms are not yet \
      allowance-restricted"
  match clause? with
  | none => FbmEff.elabGeneric stx thmStx progStx (allow? := allow?)
  | some ("@by-proof", tac) => FbmEff.elabGeneric stx thmStx progStx (proof? := some tac)
  | some ("@by-induction", pat) => FbmEff.elabInduction stx thmStx progStx pat
  | some ("@by-axiom", just) =>
    FbmEff.elabGeneric stx thmStx progStx (axiom? := some just)
  | some ("@by-shape", just) =>
    -- Shape-only axiom: same as @by-axiom (no proof, no ensures, no
    -- flag). The emitter generates a bare declaration with no
    -- callee hypotheses, so the statement is just the stack shape.
    FbmEff.elabGeneric stx thmStx progStx (axiom? := some just)
  | some (k, _) => throwError m!"fbm_effect: unknown proof clause {k}"
  logInfo m!"fbm_effect {thmName}: done"

-- Units: 19 generic-path shapes (dup/requires/ensures/error/exact/io-clock/putc/putn/print/getc/rand/exit/with/quot-eval/cond-glued/cons/fun/by-proof/by-axiom/by-induction-list)
-- prove via generic synthesis (the by-proof unit rides the generic path
-- with a spliced tactic, 2.1c-i; the by-axiom unit rides it as an axiom,
-- 2.1c-ii; the by-induction list unit rides the induction path, 2.1c-iii).
-- No nat/countdown units live here: those skeletons close over a `Tok.call`
-- boundary via `ih`, so a non-recursive unit word misfires `ih` onto a
-- `toNat` equation (`fbm_verify: no progress`, probed) — the `!` / `_loop` /
-- `ilb` migrations plus the suite cover them (the countdown skeleton also
-- cites file-local `@lean` arith helpers, available only in generated
-- files). The cond-glued unit locks the
-- ident-not-term glued-slot decision: `F [.. R => .. S]` must parse via
-- the `ident`-leading rule (a `term:51` value would gobble the bracket
-- fatally, as in `A [B]`).
fbm_effect unit_dup_test [Tok.dup] : A == A A
fbm_effect unit_allow_test [Tok.dup] : A == A A allow []
fbm_effect unit_requires_test [Tok.mod] requires B ≠ 0 : A B == (tmod (A) (B))
fbm_effect unit_ensures_test [Tok.dup] ensures True : A == A A
fbm_effect unit_ensures_exist_test [Tok.dup] ensures A ≤ Y ∧ Y ≤ A @by-proof (fbm_peel; intro s q inp orc acts d' hpre; obtain ⟨rfl, rfl, rfl, rfl⟩ := hpre; exact ⟨A, rfl, rfl, rfl, rfl, Int.le_refl _, Int.le_refl _⟩) : A == Y A
fbm_effect unit_error_test [Tok.mod] requires B = 0 error : A B == ERROR
fbm_effect unit_exact_test [Tok.depth] exact : .. R == .. R (R.length : Int)
fbm_effect unit_io_test [Tok.clock] io : == T
fbm_effect unit_putc_test [Tok.putc] : N ==
fbm_effect unit_putn_test [Tok.putn] : N ==
fbm_effect unit_print_test [Tok.print] exact : ==
fbm_effect unit_getc_test [Tok.getc] ensures 0 ≤ N ∧ N < 256 io : == N
fbm_effect unit_rand_test [Tok.rand] requires 0 < M ensures 0 ≤ N ∧ N < M io : M == N
fbm_effect unit_exit_test [Tok.exit] exit : N ==
fbm_effect unit_quot_test [Tok.eval] : .. R [.. R => .. S] == .. S
fbm_effect unit_quot_axiom_test [Tok.eval] @by-axiom "unit test quot axiom" : .. R [.. R => .. S] == .. S
fbm_effect unit_cond_glued_test [Tok.cond] requires F ≠ 0 : .. R F [.. R => .. S] == .. S
fbm_effect unit_cons_test [Tok.cons] : .. R A [B] == .. R [A B]
fbm_effect unit_byproof_test [Tok.dup] @by-proof (fbm_verify) : A == A A
fbm_effect unit_byind_test [Tok.nop] @by-induction R.length : .. R == .. R
fbm_effect unit_byaxiom_test [Tok.dup] @by-axiom "unit test assumption" : A == A A
fbm_effect unit_byshape_test [Tok.dup] @by-shape "unit test shape" : A == A A
fbm_effect unit_with_test [Tok.dup] with (_h : True) : A == A A
fbm_effect unit_fun_test [Tok.nop] : .. R [X => F X] == .. R [X => F X]
fbm_effect unit_axiom_exact_test [Tok.depth] exact @by-axiom "unit test axiom exact" : .. R == .. R (R.length : Int)

-- 2.1c-ii regression guard (phantom `∧ True`, Nov 2026): an ensures-less
-- `fbm_effect` must emit exactly the Python `_spec_post` — no trailing
-- conjunct. Suite-green only proves composition over the statement; these
-- `example`s pin the statement itself (a reintroduced `∧ True` breaks
-- defeq and fails here), for both the axiom and theorem emission kinds
-- (they share the post builder).
example : ∀ (defs : Defs) (A : Int) (rest qq : Stack),
    Spec [Tok.dup]
      (fun st qu _ _ acts d => st = A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
  fun defs A rest qq => unit_byaxiom_test defs A rest qq
example : ∀ (defs : Defs) (A : Int) (rest qq : Stack),
    Spec [Tok.dup]
      (fun st qu _ _ acts d => st = A :: rest ∧ qu = qq ∧ acts = [] ∧ d = defs)
      (fun s' q' acts' d' => s' = A :: A :: rest ∧ q' = qq ∧ acts' = [] ∧ d' = defs) :=
  fun defs A rest qq => unit_dup_test defs A rest qq
