import Fbm.Interp

/- README example:
     [(fact)] : dup 1 - fact * ;
     [fact]   : dup 1 - [(fact)] ? ;
     100 fact .
   Definition table indices: 256 = (fact), 257 = fact (user codes start at 256). -/
def readmeDefs : Defs :=
  [ [.dup, .push 1, .sub, .call 257, .mul]   -- 256: (fact)
  , [.dup, .push 1, .sub, .push 256, .cond]  -- 257: fact
  ]

def readmeProg : List Tok :=
  [.push 100, .call 257, .print]

def factNat : Nat → Int
  | 0 => 1
  | n + 1 => (n + 1 : Int) * factNat n

set_option maxRecDepth 8192 in
theorem readme_fact_100 :
    (runQ 2000 readmeProg [] [] [] readmeDefs).1 =
      Outcome.ok [factNat 100] [] [IOAction.print [factNat 100]] := by
  rfl

theorem fact_execQ :
    ∀ (k : Nat) (f : Nat) (ts : List Tok) (s q : Stack) (inp : In) (orc : Oracle) (acts : List IOAction),
      execQ (f + 11 * (k + 1) - 1) (.call 257 :: ts) ((k + 1 : Int) :: s) q inp orc acts readmeDefs =
      execQ (f + 4) ts (factNat (k + 1) :: s) q inp orc acts readmeDefs := by
  intro k
  induction k with
  | zero =>
    intro f ts s q inp orc acts
    rw [show f + 11 * (0 + 1) - 1 = f + 10 from by omega]
    simp only [execQ]
    unfold sysCont at ⊢
    simp [execQ, lookup, readmeDefs, step, factNat]
  | succ m ih =>
    intro f ts s q inp orc acts
    have heq : ((m + 1 : Int) + 1) - 1 = (m + 1 : Int) := by omega
    have hnz : (m + 1 : Int) ≠ 0 := by omega
    have hnzt : ((m + 1 : Int) != 0) = true := by simp [hnz]
    have hcast : ((Nat.cast (m + 1) : Int) + 1) = ((m + 1 : Int) + 1) := by simp
    have hsc257o : ∀ s' : Stack, sysCont 257 s' q inp orc acts readmeDefs =
      some ([Tok.dup, Tok.push 1, Tok.sub, Tok.push 256, Tok.cond],
        s', q, inp, orc, acts, ⟨readmeDefs, ⟨[], by simp⟩⟩) := by
      intro s'
      unfold sysCont lookup readmeDefs
      simp
    have hsc256 : ∀ s' : Stack, sysCont 256 s' q inp orc acts readmeDefs =
      some ([Tok.dup, Tok.push 1, Tok.sub, Tok.call 257, Tok.mul],
        s', q, inp, orc, acts, ⟨readmeDefs, ⟨[], by simp⟩⟩) := by
      intro s'
      unfold sysCont lookup readmeDefs
      simp
    rw [show f + 11 * (m + 1 + 1) - 1 = (f + 11 * (m + 1)) + 10 from by omega]
    simp only [execQ, step, heq, hnzt, hsc257o, hsc256, List.cons_append, List.nil_append, ite_true, hcast]
    have hIH := ih (f + 1) (.mul :: ts) ((m + 1 + 1 : Int) :: s) q inp orc acts
    rw [show f + 11 * (m + 1) = f + 1 + 11 * (m + 1) - 1 from by omega]
    rw [hIH]
    simp [execQ, step, factNat, Int.mul_comm]



theorem fact_spec (n : Int) (hn : 1 ≤ n) (rest : Stack) :
    ∃ fuel, (runQ fuel [.call 257] (n :: rest) [] [] readmeDefs).1 =
      Outcome.ok (factNat n.toNat :: rest) [] [] := by
  obtain ⟨k, hk⟩ : ∃ k : Nat, n = (k + 1 : Int) := ⟨(n - 1).toNat, by omega⟩
  refine ⟨11 * (k + 1) - 1, ?_⟩
  have h := fact_execQ k 0 [] rest [] [] [] []
  simp only [Nat.zero_add] at h
  rw [hk, show (k + 1 : Int).toNat = k + 1 from by omega]
  simp [runQ, h, execQ]



#print axioms fact_execQ
/-! ## ff token-stream parser and CLI

`fbm-interp` runs preprocessed ff code directly: it parses the
token stream the TS preprocessor emits (definitions, quotations,
symbol pushes, string literals, comments, `.inline`/`.unsafe`
directives) into `Tok`/`Defs` and executes with `execQ`.
Preprocessing `.ffp` is not a goal; the TS preprocessor is
trusted and shared, and the differential harness
(`lean-proof/differential.sh`) feeds the identical stream
to the TS engine and to this executable.

Quotation codes are user codes >= 256 (`defs[i]` is the body
of code `i + 256`); system opcodes 0..255 dispatch core words
directly, matching the TS runtime, so code 0 is nop by dispatch
and the seq contracts no longer carry the empty-quotation
premise. Named-word codes are nonnegative user codes; the TS
compiler's negative user codes remain a documented divergence
(no suite prints a named-word code raw). -/

structure PState where
  defs : Array (Option (List Tok))
  names : List (String × Nat)
  unsafeCodes : List Nat := []
  lastDef : Option Nat := none
  lastDefCodes : List Nat := []

def PState.init : PState where
  defs := #[]
  names := []

/-- Allocate (or look up) the code for a word name. A forward
    reference allocates a placeholder (`none`) that a later
    definition fills; an undefined word finalizes to a body
    that errors when evaluated, matching the TS engine's
    undefined-user-op throw at call time. -/
def PState.codeFor (st : PState) (name : String) : Nat × PState :=
  match st.names.lookup name with
  | some c => (c, st)
  | none =>
    let c := 256 + st.defs.size
    (c, { st with defs := st.defs.push none, names := (name, c) :: st.names })

def PState.allocAnon (st : PState) (body : List Tok) : Nat × PState :=
  (256 + st.defs.size, { st with defs := st.defs.push (some body) })

def systemTok : String → Option Tok
  | "nop" => some .nop
  | "eval" => some .eval
  | "clr" => some .clr
  | "rand" => some .rand
  | "exit" => some .exit
  | "." => some .print
  | "putc" => some .putc
  | "getc" => some .getc
  | "putn" => some .putn
  | "clock" => some .clock
  | "drop" => some .drop
  | "swap" => some .swap
  | "dup" => some .dup
  | "<<" => some .shl
  | ">>" => some .shr
  | "+" => some .add
  | "-" => some .sub
  | "cons" => some .cons
  | "*" => some .mul
  | "/" => some .div
  | "<" => some .lt
  | "=" => some .eq
  | ">" => some .gt
  | "?" => some .cond
  | "%" => some .mod
  | "&" => some .land
  | "(" => some .stash
  | ")" => some .fetch
  | "q<" => some .qpush
  | "q>" => some .qpull
  | "depth" => some .depth
  | "^" => some .pow
  | "|" => some .lor
  | "~" => some .lnot
  | _ => none

def digitVal (c : Char) : Option Nat :=
  if '0' ≤ c ∧ c ≤ '9' then some (c.toNat - '0'.toNat)
  else if 'a' ≤ c ∧ c ≤ 'f' then some (c.toNat - 'a'.toNat + 10)
  else if 'A' ≤ c ∧ c ≤ 'F' then some (c.toNat - 'A'.toNat + 10)
  else none

def parseDigits (base : Nat) (cs : List Char) : Option Nat :=
  cs.foldl (fun acc c => match acc, digitVal c with
    | some a, some d => if d < base then some (a * base + d) else none
    | _, _ => none) (some 0)

/-- Numeric literal, mirroring the TS compiler's `toNumber`:
    decimal/hex/binary/octal, `_` separators, sign, and decimal
    exponent (truncated toward zero, as `BigInt(+str)`). Bare
    `+`/`-` are operators, not numbers. -/
def parseNumber (tok : String) : Option Int :=
  if tok = "+" ∨ tok = "-" then none else
  let cs := (tok.toList).filter (· != '_')
  let (neg, cs) := match cs with
    | '-' :: rest => (true, rest)
    | '+' :: rest => (false, rest)
    | _ => (false, cs)
  let mag : Option Nat := match cs with
    | '0' :: 'x' :: rest => if rest.isEmpty then none else parseDigits 16 rest
    | '0' :: 'X' :: rest => if rest.isEmpty then none else parseDigits 16 rest
    | '0' :: 'b' :: rest => if rest.isEmpty then none else parseDigits 2 rest
    | '0' :: 'B' :: rest => if rest.isEmpty then none else parseDigits 2 rest
    | '0' :: 'o' :: rest => if rest.isEmpty then none else parseDigits 8 rest
    | '0' :: 'O' :: rest => if rest.isEmpty then none else parseDigits 8 rest
    | _ =>
      -- decimal, optional exponent
      match cs.span (fun c => c != 'e' ∧ c != 'E') with
      | (ds, []) => if ds.isEmpty then none else parseDigits 10 ds
      | (ds, _ :: exp) =>
        let (eneg, exp) := match exp with
          | '-' :: r => (true, r)
          | '+' :: r => (false, r)
          | _ => (false, exp)
        match parseDigits 10 ds, parseDigits 10 exp with
        | some m, some e =>
          if eneg then some (m / 10 ^ e) else some (m * 10 ^ e)
        | _, _ => none
  mag.map fun m => if neg then -(m : Int) else (m : Int)

/-- String literal unescaping, mirroring `unescapeString` in the
    TS core for the escapes ff source uses. -/
def unescapeChars : List Char → List Char
  | [] => []
  | '\\' :: 'U' :: a :: b :: c :: d :: e :: f :: g :: h :: rest =>
    match parseDigits 16 [a, b, c, d, e, f, g, h] with
    | some n => Char.ofNat n :: unescapeChars rest
    | none => unescapeChars rest
  | '\\' :: 'u' :: a :: b :: c :: d :: rest =>
    match parseDigits 16 [a, b, c, d] with
    | some n => Char.ofNat n :: unescapeChars rest
    | none => unescapeChars rest
  | '\\' :: c :: rest =>
    let r : Char := match c with
      | '0' => '\x00' | 'b' => '\x08' | 't' => '\t' | 'n' => '\n'
      | 'v' => '\x0b' | 'f' => '\x0c' | 'r' => '\r' | 's' => ' '
      | _ => c
    r :: unescapeChars rest
  | c :: rest => c :: unescapeChars rest

def stringLiteralToks (tok : String) : List Tok :=
  let inner := (tok.toList).drop 1
  let inner := if inner.getLast? = some '\'' then inner.dropLast else inner
  (unescapeChars inner).map fun c => Tok.push (c.toNat : Int)

/-- Skip a `/* ... */` comment; tokens after the closing `*/`. -/
def skipComment : Nat → List String → Except String (List String)
  | 0, _ => .error "unterminated comment"
  | _ + 1, [] => .error "unterminated comment"
  | _ + 1, "*/" :: rest => .ok rest
  | fuel + 1, _ :: rest => skipComment fuel rest

/-- Parse a token sequence until `;`, `]`, or end of input
    (terminator left unconsumed). Accumulator is reversed. -/
def parseSeq : Nat → List String → PState → List Tok →
    Except String (List Tok × List String × PState)
  | 0, _, _, _ => .error "parser fuel exhausted"
  | _ + 1, [], st, acc => .ok (acc.reverse, [], st)
  | _ + 1, ";" :: rest, st, acc => .ok (acc.reverse, ";" :: rest, st)
  | _ + 1, "]" :: rest, st, acc => .ok (acc.reverse, "]" :: rest, st)
  | fuel + 1, "/*" :: rest, st, acc => do
      let rest ← skipComment fuel rest
      parseSeq fuel rest st acc
  | fuel + 1, "[" :: rest, st, acc => do
      let (body, rest, st) ← parseSeq fuel rest st []
      match rest with
      | "]" :: rest =>
        let (c, st) := st.allocAnon body
        parseSeq fuel rest st (Tok.push (c : Int) :: acc)
      | _ => .error "unterminated quotation"
  | fuel + 1, tok :: rest, st, acc =>
      if tok = "[]" then
        parseSeq fuel rest st (Tok.push 0 :: acc)
      else if tok.startsWith "[" ∧ tok.endsWith "]" ∧ tok.length > 2 then
        let name := (String.ofList (tok.toList.drop 1 |>.dropLast)).toLower
        match parseNumber name with
        | some n => parseSeq fuel rest st (Tok.push n :: acc)
        | none =>
          -- Symbol push. A system word gets a definition whose
          -- body is the primitive, so `eval`/`cons` on it work.
          match systemTok name with
          | some t =>
            let (c, st) := st.allocAnon [t]
            parseSeq fuel rest st (Tok.push (c : Int) :: acc)
          | none =>
            let (c, st) := st.codeFor name
            parseSeq fuel rest st (Tok.push (c : Int) :: acc)
      else if tok.endsWith ":" ∧ tok.length > 1 then
        let name := (String.ofList tok.toList.dropLast).toLower
        if (systemTok name).isSome then
          .error s!"cannot define system word {name}"
        else do
          let (c, st) := st.codeFor name
          if (st.defs[(c - 256)]?).join.isSome then
            .error s!"cannot redefine {name}"
          else do
            let startSize := st.defs.size
            let (body, rest, st) ← parseSeq fuel rest st []
            match rest with
            | ";" :: rest =>
              let codes := c :: (List.range (st.defs.size - startSize)).map (· + (256 + startSize))
              let st := { st with defs := st.defs.set! (c - 256) (some body), lastDef := some c, lastDefCodes := codes }
              parseSeq fuel rest st acc
            | _ => .error s!"unterminated definition {name}"
      else if tok = ".unsafe" then
        let st := { st with unsafeCodes := st.lastDefCodes ++ st.unsafeCodes }
        parseSeq fuel rest st acc
      else if tok = ".inline" ∨ tok = ".pointer" then
        parseSeq fuel rest st acc
      else if tok = ".push" then
        match acc with
        | Tok.call c :: acc => parseSeq fuel rest st (Tok.push c :: acc)
        | _ => .error ".push without preceding call"
      else if tok = ".call" then
        match acc with
        | Tok.push n :: acc => parseSeq fuel rest st (Tok.call n :: acc)
        | _ => .error ".call without preceding push"
      else if tok.startsWith "'" ∧ tok.length > 1 then
        parseSeq fuel rest st ((stringLiteralToks tok).reverse ++ acc)
      else match parseNumber tok with
        | some n => parseSeq fuel rest st (Tok.push n :: acc)
        | none =>
          let name := tok.toLower
          match systemTok name with
          | some t => parseSeq fuel rest st (t :: acc)
          | none =>
            let (c, st) := st.codeFor name
            parseSeq fuel rest st (Tok.call (c : Int) :: acc)

/-- Queue-balance validation, mirroring the TS compiler's
    `validateDef`: within one sequence (main, a definition, or a
    quotation body) `q<`/`(` must balance `q>`/`)`, and a borrow
    with nothing stashed in the sequence requires `.unsafe` on
    the definition. -/
def validateSeq (where_ : String) (toks : List Tok) : Except String Unit :=
  let rec go : List Tok → Int → Except String Unit
    | [], q => if q = 0 then .ok () else .error s!"unbalanced queue in {where_}"
    | .qpush :: ts, q => go ts (q + 1)
    | .stash :: ts, q => go ts (q + 1)
    | .qpull :: ts, q =>
      if q = 0 then .error s!"queue borrow requires .unsafe in {where_}"
      else go ts (q - 1)
    | .fetch :: ts, q =>
      if q = 0 then .error s!"queue borrow requires .unsafe in {where_}"
      else go ts (q - 1)
    | _ :: ts, q => go ts q
  go toks 0

def parseProgram (src : String) : Except String (List Tok × Defs) := do
  let toks := ((src.split Char.isWhitespace).toList.map toString).filter (· ≠ "")
  let (prog, rest, st) ← parseSeq (toks.length + 1) toks PState.init []
  match rest with
  | [] =>
    let defs := st.defs.toList.map fun d => d.getD [Tok.call (-1)]
    validateSeq "main" prog
    let mut i := 0
    for body in defs do
      let code := 256 + i
      if code ∉ st.unsafeCodes then
        validateSeq s!"definition {code} {(st.names.find? (·.2 = code)).map (·.1) |>.getD "anon"}" body
      i := i + 1
    .ok (prog, defs)
  | t :: _ => .error s!"unexpected {t}"

/-- Render the IO trace exactly as the TS engine writes it. -/
def renderActs (acts : List IOAction) : String :=
  acts.foldl (fun out a => out ++ match a with
    | .putc n =>
      -- TS: String.fromCharCode truncates mod 65536; a lone
      -- surrogate UTF-8-encodes as U+FFFD.
      let c := (n % 65536).toNat
      if 0xD800 ≤ c ∧ c ≤ 0xDFFF then "\uFFFD"
      else String.singleton (Char.ofNat c)
    | .putn n => toString n
    | .print s => "[ " ++ String.intercalate " " (s.reverse.map toString) ++ " ]\n") ""

def outcomeLine : Outcome → String
  | .ok s q _ =>
    s!"outcome ok stack=[{String.intercalate " " (s.reverse.map toString)}] queue=[{String.intercalate " " (q.reverse.map toString)}]"
  | .err _ => "outcome err"
  | .exit n _ => s!"outcome exit {n}"

def actsOf : Outcome → List IOAction
  | .ok _ _ acts => acts
  | .err acts => acts
  | .exit _ acts => acts

/-- Deterministic oracle for `rand`/`clock`: the model draws
    `o % max` for rand and pushes `o` for clock. Values are a
    fixed hash stream so Lean runs are reproducible; the TS
    engine's rand/clock are nondeterministic and the harness
    classifies suites that observe them. -/
def oracleStream (n : Nat) : Oracle :=
  (List.range n).map fun i =>
    ((i * 2654435761 + 1234567) % 2147483647 : Nat)

def readAllStdin : IO ByteArray := do
  let stdin ← IO.getStdin
  let mut buf := ByteArray.empty
  let mut chunk ← stdin.read 65536
  while chunk.size > 0 do
    buf := buf ++ chunk
    chunk ← stdin.read 65536
  return buf

/-- Usage: `fbm-interp [--fuel N] [file|-]`. Program from file
    (stdin then supplies `getc` bytes) or stdin (getc at EOF).
    No arguments runs the README factorial demo. -/
def main (args : List String) : IO UInt32 := do
  let mut fuel : Nat := 100000000
  let mut file : Option String := none
  let mut rest := args
  while !rest.isEmpty do
    match rest with
    | "--fuel" :: n :: r =>
      fuel := n.toNat?.getD fuel
      rest := r
    | "--" :: r => rest := r
    | f :: r =>
      file := some f
      rest := r
    | [] => rest := []
  if args.isEmpty then
    let (out, _) := runQ 2000 readmeProg [] [] [] readmeDefs
    IO.println (repr out)
    return 0
  let (src, inp) ← match file with
    | some "-" =>
      let bytes ← readAllStdin
      pure (String.fromUTF8! bytes, [])
    | some f =>
      let src ← IO.FS.readFile f
      let bytes ← readAllStdin
      pure (src, bytes.toList.map fun b => (b.toNat : Int))
    | none =>
      let bytes ← readAllStdin
      pure (String.fromUTF8! bytes, [])
  match parseProgram src with
  | .error e =>
    IO.eprintln s!"parse error: {e}"
    return 2
  | .ok (prog, defs) =>
    let (out, _) := runQ fuel prog [] inp (oracleStream 1000000) defs
    let stdout ← IO.getStdout
    stdout.write (renderActs (actsOf out)).toUTF8
    stdout.flush
    IO.eprintln (outcomeLine out)
    match out with
    | .ok _ _ _ => return 0
    | .err _ => return 1
    | .exit n _ => return n.toNat.toUInt32
