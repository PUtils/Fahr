(* The meaning of Fahr's core: expressions, statements, calls, structs, globals and host calls.

   A program here is one the compiler has already read. Each place an integer goes to carries its destination, with any over applied, since the
   mode at every line is known when the program is compiled. Not yet covered: f64, pointers, generics and threads. *)
Theory fahr
Ancestors
  fahrInt fahrStr integer list rich_list alist arithmetic string option
Libs
  intLib

(* An array is its elements, in order, a grid is an array of arrays, and a struct is its fields, in order. A str is its code points. *)
Datatype: value = Num int | Undefined | Bool bool | Arr (value list) | Rec ((string # value) list) | Str (num list)
End

(* A type. An array's length is left out only in a read or edit parameter. Utf8 is str. *)
Datatype: kind = Int dest | Truth | Array (num option) kind | Struct ((string # kind) list) | Utf8
End

Datatype: name = Local string | Global string
End

(* fixed is what cannot be written at the moment: the function's read parameters, and the globals lent with read. *)
Datatype:
  state = <| vars : (string # value) list ; globals : (string # value) list ; fixed : name list ; warnings : num ; world : 'w |>
End

Definition set_key_def:
  (set_key x v [] = [(x, v)]) /\
  (set_key x v ((y, w)::r) = if x = y then (x, v)::r else (y, w)::set_key x v r)
End

Definition drop_key_def:
  (drop_key x [] = []) /\
  (drop_key x ((y, w)::r) = if x = y then drop_key x r else (y, w)::drop_key x r)
End

Definition lookup_def:
  (lookup s (Local x) = ALOOKUP s.vars x) /\
  (lookup s (Global x) = ALOOKUP s.globals x)
End

Definition set_name_def:
  (set_name (Local x) v s = s with vars := set_key x v s.vars) /\
  (set_name (Global x) v s = s with globals := set_key x v s.globals)
End

(* ---- Which values a type has ---- *)

Definition holds_def:
  (holds d (Num i) <=> from d <= i /\ i < to d) /\
  (holds d Undefined <=> holds_undefined d) /\
  (holds d _ <=> F)
End

Definition has_def:
  (has (Int d) v <=> holds d v) /\
  (has Truth v <=> case v of Bool b => T | _ => F) /\
  (has (Array n k) v <=>
     case v of Arr vs => (case n of SOME m => LENGTH vs = m | NONE => T) /\ EVERY (has k) vs | _ => F) /\
  (has (Struct fs) v <=> case v of Rec vs => has_fields fs vs | _ => F) /\
  (has Utf8 v <=> case v of Str cs => EVERY code_point cs | _ => F) /\
  (has_fields [] vs <=> vs = []) /\
  (has_fields ((f, k)::fs) vs <=>
     case vs of (g, v)::r => f = g /\ has k v /\ has_fields fs r | [] => F)
End

(* T x = 0; clears all of it. A range that leaves 0 out has nothing to clear to. *)
Definition zero_def:
  (zero (Int d) = if from d <= 0 /\ 0 < to d then SOME (Num 0) else NONE) /\
  (zero Truth = SOME (Bool F)) /\
  (zero (Array n k) =
     case n of
       SOME m => (case zero k of SOME v => SOME (Arr (REPLICATE m v)) | NONE => NONE)
     | NONE => NONE) /\
  (zero (Struct fs) = case zero_fields fs of SOME vs => SOME (Rec vs) | NONE => NONE) /\
  (zero Utf8 = SOME (Str [])) /\
  (zero_fields [] = SOME []) /\
  (zero_fields ((f, k)::fs) =
     case zero k of
       SOME v => (case zero_fields fs of SOME vs => SOME ((f, v)::vs) | NONE => NONE)
     | NONE => NONE)
End

(* && || ^ << >> <<| |>> are BitAnd BitOr BitXor Shl Shr Rotl Rotr. *)
Datatype: op = Plus | Minus | Times | Divide | Remainder | BitAnd | BitOr | BitXor | Shl | Shr | Rotl | Rotr
End

Datatype: cmp = Equal | Less | AtMost
End

(* The methods of str, by what they take after the str itself: nothing, a str, or an integer. *)
Datatype: sone = Upper | Lower | Trim | TrimStart | TrimEnd | Count
End

Datatype: stext = IndexOf | LastIndexOf | Includes | StartsWith | EndsWith
End

Datatype: snum = At | SliceFrom | Repeat
End

Datatype: sreplace = Replace | ReplaceFirst | ReplaceLast
End

(* Bin has no destination of its own: it follows that of where the expression is written. A comparison and an index say theirs. Cast c b e is e as c,
   where b is what e has before it: the operations in e follow b, not c. Bit wrap c x n and WithBit wrap c x n v take the bits of x as type c, and
   wrap says n is wrapped round c's width, as in x##n. *)
Datatype:
  exp = Const int | Var name | Text string | Clear kind | Field exp string | Length exp | Bin op exp exp | Cast dest dest exp | Index exp dest exp
      | BoolConst bool | Compare cmp dest exp exp | In dest exp int int | IsUndefined dest exp
      | Not exp | And exp exp | Or exp exp | Choose exp exp exp
      | Flip exp | Bit bool dest exp exp | WithBit bool dest exp exp exp | Implies exp exp | Iff exp exp
      | Chars (num list) | Join exp exp | Order cmp exp exp | ToStr (dest option) exp
      | SOne sone exp | SText stext exp exp | SNum snum exp exp | Slice exp exp exp | Pad bool exp exp exp | Swap sreplace exp exp exp
      | SwapAt exp exp exp exp
End

(* fahr.config's express: whether a mode applies after each operation, or once at the end. *)
Datatype: express = Each | End
End

(* What comes of working something out: a value and how many wassertive warnings there were, an assertive stop, or a program that is refused. *)
Datatype: outcome = Done 'a num | Stop | Refuse
End

Definition bind_def:
  (bind (Done a w) f = case f a of Done b v => Done b (w + v) | Stop => Stop | Refuse => Refuse) /\
  (bind Stop f = Stop) /\
  (bind Refuse f = Refuse)
End

(* Puts a value in a destination. Undefined goes only where there is a place for it. *)
Definition put_def:
  (put d (Num i) =
     case fit d i of
       Fits j => Done (Num j) 0
     | Warns j => Done (Num j) 1
     | Undef => Done Undefined 0
     | Stops => Stop
     | Refused => Refuse) /\
  (put d Undefined = if holds_undefined d then Done Undefined 0 else Refuse) /\
  (put d _ = Refuse)
End

(* The destination of an operation inside an expression. A range with no mode, or with panic, is proved where it is written to, and until then its
   type's own numbers are used, as panic. The other modes apply at the range's ends every time. *)
Definition inner_def:
  inner d = if d.mode = NONE \/ d.mode = SOME Panic then d with <| mode := SOME Panic ; range := NONE |> else d
End

Definition after_def:
  (after Each d v = put (inner d) v) /\
  (after End d v = Done v 0)
End

(* Division cuts towards zero, and a divisor is proved not to be 0. *)
Definition arith_def:
  (arith Plus a b = SOME (a + b)) /\
  (arith Minus a b = SOME (a - b)) /\
  (arith Times a b = SOME (a * b)) /\
  (arith Divide a b = if b = 0 then NONE else SOME (a quot b)) /\
  (arith Remainder a b = if b = 0 then NONE else SOME (a rem b:int))
End

(* ---- Bits ---- *)

(* A number of type t as its bits, from 0 up to the type's size, and back. *)
Definition unsigned_def:
  unsigned t (i:int) = i % size t
End

Definition from_bits_def:
  from_bits t (u:int) = if signed t /\ half t <= u then u - size t else u
End

(* The lowest n bits of two numbers, put together bit by bit by f. *)
Definition bits_op_def:
  (bits_op 0 f (a:num) (b:num) = 0n) /\
  (bits_op (SUC n) f a b = 2 * bits_op n f (a DIV 2) (b DIV 2) + (if f (ODD a) (ODD b) then 1 else 0))
End

(* Bit k of a number. *)
Definition bit_of_def:
  bit_of k (a:num) = ODD (a DIV 2 ** k)
End

Definition bitwise_def:
  bitwise t f (a:int) (b:int) = from_bits t (& (bits_op (width t) f (Num (unsigned t a)) (Num (unsigned t b))))
End

(* A shift or rotate by the width or more is refused: it has to be proved smaller. << lets bits fall off whatever the mode, and >> keeps the sign. *)
Definition shift_ok_def:
  shift_ok t (n:int) <=> 0 <= n /\ n < & (width t)
End

Definition rotl_def:
  rotl t (a:int) n = let u = unsigned t a ; k = 2 ** n in from_bits t ((u * & k + u / (size t / & k)) % size t)
End

(* Bit operations work on the bits of the type the expression follows. *)
Definition opr_def:
  opr t f a b =
    case f of
      BitAnd => SOME (bitwise t $/\ a b)
    | BitOr => SOME (bitwise t $\/ a b)
    | BitXor => SOME (bitwise t (\x y. x <> y) a b)
    | Shl => if shift_ok t b then SOME (from_bits t (unsigned t (a * & (2 ** Num b)))) else NONE
    | Shr => if shift_ok t b then SOME (a / & (2 ** Num b)) else NONE
    | Rotl => if shift_ok t b then SOME (rotl t a (Num b)) else NONE
    | Rotr => if shift_ok t b then SOME (rotl t a ((width t - Num b) MOD width t)) else NONE
    | _ => arith f a b
End

(* ~ *)
Definition flip_def:
  flip t (a:int) = from_bits t (size t - 1 - unsigned t a)
End

(* x#n, and x##n when wrap is set. *)
Definition bit_at_def:
  bit_at t wrap (a:int) (n:int) =
    if wrap then SOME (bit_of (Num (n % & (width t))) (Num (unsigned t a)))
    else if shift_ok t n then SOME (bit_of (Num n) (Num (unsigned t a))) else NONE
End

(* x with #n = v *)
Definition with_bit_def:
  with_bit t wrap (a:int) (n:int) v =
    let k = (if wrap then SOME (Num (n % & (width t))) else if shift_ok t n then SOME (Num n) else NONE) in
      case k of
        NONE => NONE
      | SOME k =>
          let u = unsigned t a ; set = bit_of k (Num u) in
            SOME (from_bits t (if v = set then u else if v then u + & (2 ** k) else u - & (2 ** k)))
End

Definition compute_def:
  compute h d f v w =
    case (v, w) of
      (Num a, Num b) => (case opr d.ity f a b of SOME i => after h d (Num i) | NONE => Refuse)
    | (Num a, Undefined) => if f = Divide \/ f = Remainder then Refuse else after h d Undefined
    | (Undefined, Num b) => if opr d.ity f 0 b = NONE then Refuse else after h d Undefined
    | (Undefined, Undefined) => if f = Divide \/ f = Remainder then Refuse else after h d Undefined
    | _ => Refuse
End

Definition compare_def:
  compare c v w =
    case (v, w) of
      (Num a, Num b) =>
        Done (Bool (case c of Equal => a = b | Less => a < b | AtMost => a <= (b:int))) 0
    | _ => Refuse
End

Definition index_def:
  index v w =
    case (v, w) of
      (Arr vs, Num i) => if 0 <= i /\ i < &LENGTH vs then Done (EL (integer$Num i) vs) 0 else Refuse
    | _ => Refuse
End

Definition field_def:
  field f v = case v of Rec vs => (case ALOOKUP vs f of SOME w => Done w 0 | NONE => Refuse) | _ => Refuse
End

Definition length_def:
  length v = case v of Arr vs => Done (Num (&LENGTH vs)) 0 | Str cs => Done (Num (&bytes cs)) 0 | _ => Refuse
End

(* ---- str ---- *)

(* What a str's integer arguments are worked out in *)
Definition plain_def:
  plain = <| mode := SOME Panic ; ity := I64 ; range := NONE |>
End

Definition str_order_def:
  str_order c v w =
    case (v, w) of
      (Str a, Str b) => Done (Bool (case c of Equal => a = b | Less => str_less a b | AtMost => a = b \/ str_less a b)) 0
    | _ => Refuse
End

(* toStr(): an integer in decimal, Undefined as "Undefined", a bool as true or false *)
Definition to_text_def:
  to_text v =
    case v of
      Num i => Done (Str (int_str i)) 0
    | Undefined => Done (Str undefined_str) 0
    | Bool b => Done (Str (bool_str b)) 0
    | Str cs => Done (Str cs) 0
    | _ => Refuse
End

Definition str_one_def:
  str_one f v =
    case v of
      Str s =>
        Done (case f of
                Upper => Str (upper s) | Lower => Str (lower s) | Trim => Str (trim s)
              | TrimStart => Str (trim_start s) | TrimEnd => Str (trim_end s) | Count => Num (&LENGTH s)) 0
    | _ => Refuse
End

Definition str_text_def:
  str_text f v w =
    case (v, w) of
      (Str s, Str p) =>
        Done (case f of
                IndexOf => Num (index_of p s) | LastIndexOf => Num (last_index p s) | Includes => Bool (includes p s)
              | StartsWith => Bool (starts_with p s) | EndsWith => Bool (ends_with p s)) 0
    | _ => Refuse
End

Definition str_num_def:
  str_num f v w =
    case (v, w) of
      (Str s, Num i) =>
        (case f of
           At => (case at i s of SOME t => Done (Str t) 0 | NONE => Refuse)
         | SliceFrom => Done (Str (slice i (&LENGTH s) s)) 0
         | Repeat => (case repeat i s of SOME t => Done (Str t) 0 | NONE => Refuse))
    | _ => Refuse
End

Definition str_slice_def:
  str_slice v a b =
    case (v, a, b) of (Str s, Num i, Num j) => Done (Str (slice i j s)) 0 | _ => Refuse
End

Definition str_pad_def:
  str_pad start v n w =
    case (v, n, w) of
      (Str s, Num i, Str p) => Done (Str (if start then pad_start i p s else pad_end i p s)) 0
    | _ => Refuse
End

Definition str_swap_def:
  str_swap f v w x =
    case (v, w, x) of
      (Str s, Str p, Str t) =>
        Done (Str (case f of Replace => replace_all p t s | ReplaceFirst => replace_first p t s | ReplaceLast => replace_last p t s)) 0
    | _ => Refuse
End

Definition str_swap_at_def:
  str_swap_at v n w x =
    case (v, n, w, x) of
      (Str s, Num i, Str p, Str t) => (case replace_index i p t s of SOME r => Done (Str r) 0 | NONE => Refuse)
    | _ => Refuse
End

Definition truth_def:
  (truth (Bool b) = Done b 0) /\
  (truth _ = Refuse)
End

(* Where there is no integer to follow, operations are in panic i64, which plain is. *)

(* eval h s d e: e's value, its operations following d. and, or and ?: work out only what they need. *)
Definition eval_def:
  (eval h s d (Const i) = Done (Num i) 0) /\
  (eval h s d (Var x) = case lookup s x of SOME v => Done v 0 | NONE => Refuse) /\
  (eval h s d (Text t) = Done (Arr (MAP (\c. Num (&ORD c)) t)) 0) /\
  (eval h s d (Clear k) = case zero k of SOME v => Done v 0 | NONE => Refuse) /\
  (eval h s d (Field a f) = bind (eval h s d a) (field f)) /\
  (eval h s d (Length a) = bind (eval h s d a) length) /\
  (eval h s d (Bin f a b) =
     bind (eval h s d a) (\v. bind (eval h s d b) (\w. compute h d f v w))) /\
  (eval h s d (Cast c b e) = bind (bind (eval h s b e) (put b)) (put c)) /\
  (eval h s d (Index a c i) =
     bind (eval h s d a) (\v. bind (bind (eval h s c i) (put c)) (index v))) /\
  (eval h s d (BoolConst b) = Done (Bool b) 0) /\
  (eval h s d (Compare f c a b) =
     bind (bind (eval h s c a) (put c)) (\v. bind (bind (eval h s c b) (put c)) (compare f v))) /\
  (eval h s d (In c e a b) =
     bind (bind (eval h s c e) (put c))
       (\v. case v of Num i => Done (Bool (a <= i /\ i < b)) 0 | _ => Refuse)) /\
  (eval h s d (IsUndefined c e) =
     bind (bind (eval h s c e) (put c)) (\v. Done (Bool (v = Undefined)) 0)) /\
  (eval h s d (Not a) = bind (bind (eval h s d a) truth) (\b. Done (Bool (~b)) 0)) /\
  (eval h s d (And a b) =
     bind (bind (eval h s d a) truth) (\t. if t then eval h s d b else Done (Bool F) 0)) /\
  (eval h s d (Or a b) =
     bind (bind (eval h s d a) truth) (\t. if t then Done (Bool T) 0 else eval h s d b)) /\
  (eval h s d (Choose c a b) =
     bind (bind (eval h s d c) truth) (\t. if t then eval h s d a else eval h s d b)) /\
  (eval h s d (Flip a) =
     bind (eval h s d a) (\v. case v of Num i => after h d (Num (flip d.ity i)) | Undefined => after h d Undefined | _ => Refuse)) /\
  (eval h s d (Bit wrap c a n) =
     bind (bind (eval h s c a) (put c)) (\v. bind (eval h s c n) (\w.
       case (v, w) of
         (Num i, Num k) => (case bit_at c.ity wrap i k of SOME b => Done (Bool b) 0 | NONE => Refuse)
       | _ => Refuse))) /\
  (eval h s d (WithBit wrap c a n b) =
     bind (bind (eval h s c a) (put c)) (\v. bind (eval h s c n) (\w. bind (bind (eval h s c b) truth) (\t.
       case (v, w) of
         (Num i, Num k) => (case with_bit c.ity wrap i k t of SOME j => put c (Num j) | NONE => Refuse)
       | (Undefined, Num k) => if bit_at c.ity wrap 0 k = NONE then Refuse else put c Undefined
       | _ => Refuse)))) /\
  (eval h s d (Implies a b) =
     bind (bind (eval h s d a) truth) (\t. if t then eval h s d b else Done (Bool T) 0)) /\
  (eval h s d (Iff a b) =
     bind (bind (eval h s d a) truth) (\t. bind (bind (eval h s d b) truth) (\u. Done (Bool (t = u)) 0))) /\
  (eval h s d (Chars cs) = Done (Str cs) 0) /\
  (eval h s d (Join a b) =
     bind (eval h s plain a) (\v. bind (eval h s plain b) (\w.
       case (v, w) of (Str x, Str y) => Done (Str (x ++ y)) 0 | _ => Refuse))) /\
  (eval h s d (Order f a b) = bind (eval h s plain a) (\v. bind (eval h s plain b) (str_order f v))) /\
  (eval h s d (ToStr c e) =
     case c of
       SOME t => bind (bind (eval h s t e) (put t)) to_text
     | NONE => bind (eval h s plain e) to_text) /\
  (eval h s d (SOne f a) = bind (eval h s plain a) (str_one f)) /\
  (eval h s d (SText f a b) = bind (eval h s plain a) (\v. bind (eval h s plain b) (str_text f v))) /\
  (eval h s d (SNum f a b) = bind (eval h s plain a) (\v. bind (bind (eval h s plain b) (put plain)) (str_num f v))) /\
  (eval h s d (Slice a b c) =
     bind (eval h s plain a) (\v. bind (bind (eval h s plain b) (put plain)) (\i. bind (bind (eval h s plain c) (put plain)) (str_slice v i)))) /\
  (eval h s d (Pad start a b c) =
     bind (eval h s plain a) (\v. bind (bind (eval h s plain b) (put plain)) (\n. bind (eval h s plain c) (str_pad start v n)))) /\
  (eval h s d (Swap f a b c) =
     bind (eval h s plain a) (\v. bind (eval h s plain b) (\w. bind (eval h s plain c) (str_swap f v w)))) /\
  (eval h s d (SwapAt a n b c) =
     bind (eval h s plain a) (\v. bind (bind (eval h s plain n) (put plain)) (\i.
       bind (eval h s plain b) (\w. bind (eval h s plain c) (str_swap_at v i w)))))
End

(* An expression's value, put where a type is wanted. Only an integer is changed on the way. *)
Definition write_def:
  write h s k e =
    case k of
      Int d => bind (eval h s d e) (put d)
    | _ => bind (eval h s plain e) (\v. if has k v then Done v 0 else Refuse)
End

(* ---- Places: a variable, or part of one ---- *)

Datatype: step = At dest exp | Dot string
End

(* A step with its index worked out. *)
Datatype: part = Elem int | Named string
End

Definition locate_def:
  (locate h s [] = Done [] 0) /\
  (locate h s (Dot f::ps) = bind (locate h s ps) (\is. Done (Named f::is) 0)) /\
  (locate h s (At d e::ps) =
     bind (bind (eval h s d e) (put d))
       (\v. case v of Num i => bind (locate h s ps) (\is. Done (Elem i::is) 0) | _ => Refuse))
End

Definition inside_def:
  (inside v [] = SOME v) /\
  (inside v (Elem i::is) =
     case v of
       Arr vs => if 0 <= i /\ i < &LENGTH vs then inside (EL (integer$Num i) vs) is else NONE
     | _ => NONE) /\
  (inside v (Named f::is) =
     case v of
       Rec vs => (case ALOOKUP vs f of SOME w => inside w is | NONE => NONE)
     | _ => NONE)
End

Definition replace_def:
  (replace v [] new = SOME new) /\
  (replace v (Elem i::is) new =
     case v of
       Arr vs =>
         if 0 <= i /\ i < &LENGTH vs then
           case replace (EL (integer$Num i) vs) is new of SOME w => SOME (Arr (LUPDATE w (integer$Num i) vs)) | NONE => NONE
         else NONE
     | _ => NONE) /\
  (replace v (Named f::is) new =
     case v of
       Rec vs =>
         (case ALOOKUP vs f of
            SOME old => (case replace old is new of SOME w => SOME (Rec (set_key f w vs)) | NONE => NONE)
          | NONE => NONE)
     | _ => NONE)
End

(* ---- Statements ---- *)

(* A parameter is a copy, or is lent by the caller for the call, to read or to edit. *)
Datatype: pass = Copy | Read | Edit
End

(* What is lent is a place. A text can be given to read too, as a value. *)
Datatype: arg = Value exp | Lend name (step list)
End

(* Loop name cond step body is for and while: step runs after each turn, and after a continue. Assign x is a declaration of a local or an assignment
   to all of it, and Store one to a global or to part of a variable. Call to f args puts f's result in a local, if to names one. Each name x d e
   body is for (c in s), with x in d taking each code point of the str e in turn: Walk is how far it has got. *)
Datatype:
  stmt = Skip | Assign string kind exp | Store name (step list) kind exp
       | Seq stmt stmt | If exp stmt stmt | Loop (string option) exp stmt stmt
       | Each (string option) string dest exp stmt | Walk (string option) string dest (num list) stmt
       | Break (string option) | Continue (string option)
       | Return kind exp | ReturnVoid
       | Call ((string # kind) option) string (arg list)
End

(* A host's function has a capability's number in place of a body. *)
Datatype:
  func = Fun ((string # pass # kind) list) stmt
       | Host ((string # pass # kind) list) int (kind option)
End

(* What the host does: given its world, a capability, the numbers it is sent and how many it can write to each edit parameter, a new world, a result,
   and what it wrote. Only numbers cross. *)
Datatype:
  program = <| decls : (string # kind # exp option) list ; funcs : (string # func) list ;
               host : 'w -> int -> int list list -> num list -> 'w # int # int list list |>
End

(* How a statement ends: going on to the next, leaving a loop, going on with one, or leaving the function. *)
Datatype: signal = Next | Breaks (string option) | Continues (string option) | Returns (value option)
End

Datatype: result = Ended ('w state) signal | Stopped | Rejected | NoFuel
End

(* Goes on with what was worked out, counting its warnings. *)
Definition using_def:
  (using (Done a w) s f = f a (s with warnings := s.warnings + w)) /\
  (using Stop s f = Stopped) /\
  (using Refuse s f = Rejected)
End

(* Writes to a variable, unless it is only lent to read. *)
Definition assign_def:
  assign n v s = if MEM n s.fixed then Rejected else Ended (set_name n v s) Next
End

Definition store_def:
  store n is v s =
    case lookup s n of
      SOME old => (case replace old is v of SOME new => assign n new s | NONE => Rejected)
    | NONE => Rejected
End

(* ---- Calls ---- *)

(* A value for a parameter, and the place it was lent from. *)
Definition give_def:
  give h s p k a =
    case a of
      Value e => if p = Edit then Refuse else bind (write h s k e) (\v. Done (v, NONE) 0)
    | Lend n path =>
        if p = Copy \/ (p = Edit /\ MEM n s.fixed) then Refuse else
          bind (locate h s path) (\is.
            case lookup s n of
              SOME old =>
                (case inside old is of
                   SOME v => if has k v then Done (v, SOME (n, is)) 0 else Refuse
                 | NONE => Refuse)
            | NONE => Refuse)
End

(* Each parameter's value, in order, and what was lent: the parameter, how, the variable and the part of it. *)
Definition enter_def:
  (enter h s [] args = if args = [] then Done ([], []) 0 else Refuse) /\
  (enter h s ((x, p, k)::ps) args =
     case args of
       [] => Refuse
     | a::rest =>
         bind (give h s p k a) (\g. bind (enter h s ps rest) (\r.
           Done ((x, FST g)::FST r, case SND g of SOME (n, is) => (x, p, n, is)::SND r | NONE => SND r) 0)))
End

(* The same variable lent twice, with one of the two able to write it. *)
Definition clash_def:
  (clash [] <=> F) /\
  (clash ((x, p, n, is)::ls) <=> EXISTS (\(y, q, m, js). m = n /\ (p = Edit \/ q = Edit)) ls \/ clash ls)
End

(* Globals lent with edit are gone from under their own names until they come back. *)
Definition take_def:
  (take [] gs = gs) /\
  (take ((x, p, n, is)::ls) gs =
     case (p, n) of (Edit, Global g) => drop_key g (take ls gs) | _ => take ls gs)
End

Definition is_global_def:
  (is_global (Global g) <=> T) /\
  (is_global (Local x) <=> F)
End

Definition fixes_def:
  fixes (ps : (string # pass # kind) list) (ls : (string # pass # name # part list) list) old =
    MAP (\(x, p, k). Local x) (FILTER (\(x, p, k). p = Read) ps) ++
    FILTER is_global (MAP (\(x, p, n, is). n) (FILTER (\(x, p, n, is). p = Read) ls)) ++
    FILTER is_global old
End

Definition begin_def:
  begin (ps : (string # pass # kind) list) m ls s = s with <| vars := m ; globals := take ls s.globals ; fixed := fixes ps ls s.fixed |>
End

(* What an edit parameter holds at the end goes back to where it was lent from. *)
Definition return_def:
  (return [] m s t = t) /\
  (return ((x, p, n, is)::ls) m s t =
     if p <> Edit then return ls m s t else
       case lookup s n of
         NONE => return ls m s t
       | SOME old =>
           set_name n
             (case ALOOKUP m x of
                SOME v => (case replace old is v of SOME new => new | NONE => old)
              | NONE => old)
             (return ls m s t))
End

(* A call made in s is over, and left u. *)
Definition back_def:
  back ls s u = return ls u.vars s (s with <| globals := u.globals ; warnings := u.warnings ; world := u.world |>)
End

Definition deliver_def:
  deliver dst v s =
    case dst of
      NONE => Ended s Next
    | SOME (x, k) =>
        case v of
          NONE => Rejected
        | SOME w =>
            case k of
              Int d => using (put d w) s (\i t. assign (Local x) i t)
            | _ => if has k w then assign (Local x) w s else Rejected
End

(* ---- Host calls ---- *)

(* A range cannot be promised by a host, which writes any number. A str is only sent, as its bytes. *)
Definition host_kind_def:
  (host_kind (Int d) <=> d.range = NONE) /\
  (host_kind Truth <=> T) /\
  (host_kind (Array n k) <=> host_kind k) /\
  (host_kind (Struct fs) <=> host_fields fs) /\
  (host_kind Utf8 <=> T) /\
  (host_fields [] <=> T) /\
  (host_fields ((f, k)::fs) <=> host_kind k /\ host_fields fs)
End

(* A value as the numbers a host sees, in order. Undefined is the type's lowest number. *)
Definition raw_def:
  (raw (Int d) v = case v of Num i => [i] | Undefined => [low d.ity] | _ => []) /\
  (raw Truth v = case v of Bool b => [if b then 1 else 0] | _ => []) /\
  (raw (Array n k) v = case v of Arr vs => FLAT (MAP (raw k) vs) | _ => []) /\
  (raw (Struct fs) v = case v of Rec vs => raw_fields fs vs | _ => []) /\
  (raw Utf8 v = case v of Str cs => MAP (\b. &b) (FLAT (MAP utf8 cs)) | _ => []) /\
  (raw_fields [] vs = []) /\
  (raw_fields ((f, k)::fs) vs = case vs of (g, v)::r => raw k v ++ raw_fields fs r | [] => [])
End

(* A number from a host: its low bits, whatever it sent. *)
Definition accept_def:
  accept d i =
    let j = wrap_into (low d.ity) (high d.ity) i in
      if holds_undefined d /\ j = low d.ity then Undefined else Num j
End

Definition fill_list_def:
  (fill_list f [] is = ([], is)) /\
  (fill_list f (v::vs) is =
     let a = f v is ; b = fill_list f vs (SND a) in (FST a::FST b, SND b))
End

(* Puts the numbers a host wrote over a value's first ones. The rest stays. *)
Definition fill_def:
  (fill (Int d) v is = case is of [] => (v, []) | i::r => (accept d i, r)) /\
  (fill Truth v is = case is of [] => (v, []) | i::r => (Bool (i <> 0), r)) /\
  (fill (Array n k) v is =
     case v of Arr vs => (let a = fill_list (fill k) vs is in (Arr (FST a), SND a)) | _ => (v, is)) /\
  (fill (Struct fs) v is =
     case v of Rec vs => (let a = fill_fields fs vs is in (Rec (FST a), SND a)) | _ => (v, is)) /\
  (fill_fields [] vs is = (vs, is)) /\
  (fill_fields ((f, k)::fs) vs is =
     case vs of
       (g, v)::r => (let a = fill k v is ; b = fill_fields fs r (SND a) in ((g, FST a)::FST b, SND b))
     | [] => ([], is))
Termination
  WF_REL_TAC `measure (\x. case x of INL (k, _, _) => kind_size k | INR (fs, _, _) => list_size (pair_size (list_size char_size) kind_size) fs)`
End

(* What the host is sent, and how many numbers fit in each edit parameter. *)
Definition sent_def:
  (sent [] m = []) /\
  (sent ((x, p, k)::ps) m = case m of (y, v)::r => if p = Edit then sent ps r else raw k v::sent ps r | [] => [])
End

Definition room_def:
  (room [] m = []) /\
  (room ((x, p, k)::ps) m = case m of (y, v)::r => if p = Edit then LENGTH (raw k v)::room ps r else room ps r | [] => [])
End

(* A host that writes more than there is room for ends the program. *)
Definition wrote_def:
  (wrote [] m outs = SOME m) /\
  (wrote ((x, p, k)::ps) m outs =
     case m of
       [] => SOME []
     | (y, v)::r =>
         if p <> Edit then (case wrote ps r outs of SOME q => SOME ((y, v)::q) | NONE => NONE) else
           let a = fill k v (case outs of [] => [] | is::_ => is) in
             if SND a <> [] then NONE else
               case wrote ps r (case outs of [] => [] | _::more => more) of SOME q => SOME ((y, FST a)::q) | NONE => NONE)
End

(* A host takes no Undefined by value, and gives back one number or nothing. *)
Definition host_ok_def:
  host_ok ps m res <=>
    EVERY (\(x, p, k). host_kind k /\ (k = Utf8 ==> p <> Edit)) ps /\ EVERY (\(x, v). v <> Undefined) m /\
    (case res of NONE => T | SOME (Int d) => d.range = NONE | SOME Truth => T | _ => F)
End

Definition answer_def:
  answer res i = case res of SOME (Int d) => SOME (accept d i) | SOME Truth => SOME (Bool (i <> 0)) | _ => NONE
End

Definition ask_def:
  ask P ps cap res m ls dst s =
    if ~host_ok ps m res then Rejected else
      let a = P.host s.world cap (sent ps m) (room ps m) in
        case wrote ps m (SND (SND a)) of
          NONE => Stopped
        | SOME q => deliver dst (answer res (FST (SND a))) (back ls s (s with <| vars := q ; world := FST a |>))
End

(* Goes on from how a statement ended, if it did. *)
Definition ends_def:
  (ends (Ended s sig) f = f s sig) /\
  (ends Stopped f = Stopped) /\
  (ends Rejected f = Rejected) /\
  (ends NoFuel f = NoFuel)
End

(* A break or a continue with no name is for the innermost loop. *)
Definition mine_def:
  mine name lab <=> lab = NONE \/ lab = name
End

(* Whether a loop called name takes its next turn after its body ended so, or is over. *)
Definition turns_def:
  (turns name Next <=> T) /\
  (turns name (Continues lab) <=> mine name lab) /\
  (turns name (Breaks lab) <=> F) /\
  (turns name (Returns v) <=> F)
End

Definition broken_def:
  (broken name (Breaks lab) <=> mine name lab) /\
  (broken name Next <=> F) /\
  (broken name (Continues lab) <=> F) /\
  (broken name (Returns v) <=> F)
End

Definition str_of_def:
  str_of v = case v of Str cs => SOME cs | _ => NONE
End

(* Fuel is how deep the running goes, not a limit the program has: a program that ends, ends for some fuel. *)
Definition run_def:
  (run 0 h P s c = NoFuel) /\
  (run (SUC n) h P s Skip = Ended s Next) /\
  (run (SUC n) h P s (Assign x k e) = using (write h s k e) s (\v t. assign (Local x) v t)) /\
  (run (SUC n) h P s (Store x path k e) =
     using (locate h s path) s (\is t. using (write h s k e) t (\v u. store x is v u))) /\
  (run (SUC n) h P s (Seq a b) =
     ends (run n h P s a) (\t sig. if sig = Next then run n h P t b else Ended t sig)) /\
  (run (SUC n) h P s (If c a b) =
     using (bind (write h s Truth c) truth) s (\t u. if t then run n h P u a else run n h P u b)) /\
  (run (SUC n) h P s (Loop name c step body) =
     using (bind (write h s Truth c) truth) s (\t u.
       if t then
         ends (run n h P u body) (\v sig.
           if turns name sig then
             ends (run n h P v step) (\w out.
               if out = Next then run n h P w (Loop name c step body) else Rejected)
           else Ended v (if broken name sig then Next else sig))
       else Ended u Next)) /\
  (run (SUC n) h P s (Each name x d e body) =
     using (eval h s plain e) s (\v t. case str_of v of SOME cs => run n h P t (Walk name x d cs body) | NONE => Rejected)) /\
  (run (SUC n) h P s (Walk name x d cs body) =
     case cs of
       [] => Ended s Next
     | c::rest =>
         using (put d (Num (&c))) s (\i t.
           ends (assign (Local x) i t) (\u out.
             ends (run n h P u body) (\v sig.
               if turns name sig then run n h P v (Walk name x d rest body)
               else Ended v (if broken name sig then Next else sig))))) /\
  (run (SUC n) h P s (Break lab) = Ended s (Breaks lab)) /\
  (run (SUC n) h P s (Continue lab) = Ended s (Continues lab)) /\
  (run (SUC n) h P s (Return k e) = using (write h s k e) s (\v t. Ended t (Returns (SOME v)))) /\
  (run (SUC n) h P s ReturnVoid = Ended s (Returns NONE)) /\
  (run (SUC n) h P s (Call dst f args) =
     case ALOOKUP P.funcs f of
       NONE => Rejected
     | SOME (Host ps cap res) =>
         using (enter h s ps args) s (\c t. if clash (SND c) then Rejected else ask P ps cap res (FST c) (SND c) dst t)
     | SOME (Fun ps body) =>
         using (enter h s ps args) s (\c t.
           if clash (SND c) then Rejected else
             ends (run n h P (begin ps (FST c) (SND c) t) body) (\u sig.
               case sig of
                 Returns v => deliver dst v (back (SND c) t u)
               | Next => deliver dst NONE (back (SND c) t u)
               | _ => Rejected)))
End

(* ---- A whole program ---- *)

(* Globals start from top to bottom, each from a constant, or cleared. *)
Definition first_def:
  (first h e [] = Done [] 0) /\
  (first h e ((x, k, init)::gs) =
     bind (write h e k (case init of SOME i => i | NONE => Clear k)) (\v. bind (first h e gs) (\r. Done ((x, v)::r) 0)))
End

(* main's result, how many warnings there were, and the world it leaves. *)
Definition start_def:
  start n h P w =
    let e = <| vars := [] ; globals := [] ; fixed := [] ; warnings := 0 ; world := w |> in
      using (first h e P.decls) e (\gs s. run n h P (s with globals := gs) (Call (SOME ("", Int plain)) "main" []))
End

(* ---- More fuel changes nothing once a program ends ---- *)

Definition more_def:
  more r r' <=> r <> NoFuel ==> r' = r
End

Theorem more_same[local]:
  !r. more r r
Proof
  simp[more_def]
QED

Theorem more_ends[local]:
  !r r' f g. more r r' /\ (!s sig. more (f s sig) (g s sig)) ==> more (ends r f) (ends r' g)
Proof
  Cases >> simp[more_def, ends_def]
QED

Theorem more_using[local]:
  !r s f g. (!a t. more (f a t) (g a t)) ==> more (using r s f) (using r s g)
Proof
  Cases >> simp[more_def, using_def]
QED

Theorem more_if[local]:
  !b x y x' y'. more x x' /\ more y y' ==> more (if b then x else y) (if b then x' else y')
Proof
  Cases >> simp[]
QED

Theorem more_lookup[local]:
  !v a f g. (!x. more (f x) (g x)) ==> more (option_CASE v a f) (option_CASE v a g)
Proof
  Cases >> simp[more_same]
QED

Theorem more_list[local]:
  !l a a' f g. more a a' /\ (!x xs. more (f x xs) (g x xs)) ==> more (list_CASE l a f) (list_CASE l a' g)
Proof
  Cases >> simp[]
QED

Theorem more_func[local]:
  !v f f' g g'. (!a b. more (f a b) (f' a b)) /\ (!a b c. more (g a b c) (g' a b c)) ==> more (func_CASE v f g) (func_CASE v f' g')
Proof
  Cases >> simp[]
QED

(* Splits on whether the function called is there. Afterwards the goal has no lookup left, so this happens once. *)
val split_lookup : tactic = fn g as (_, w) =>
  let fun lookup t = same_const ``ALOOKUP`` (fst (strip_comb t)) andalso length (snd (strip_comb t)) = 2
  in (tmCases_on (find_term lookup w) [] >> asm_simp_tac bool_ss [option_case_def]) g end;

(* Each step goes into both sides at once, so nothing is split. *)
Theorem run_more[local]:
  !n h P s c. more (run n h P s c) (run (SUC n) h P s c)
Proof
  Induct >- simp[more_def, run_def] >>
  rpt gen_tac >> Cases_on `c` >> once_rewrite_tac[run_def] >>
  rpt (FIRST [MATCH_ACCEPT_TAC more_same, first_assum MATCH_ACCEPT_TAC, match_mp_tac more_ends, match_mp_tac more_using,
              match_mp_tac more_if, match_mp_tac more_func, match_mp_tac more_lookup, match_mp_tac more_list, conj_tac, gen_tac,
              CHANGED_TAC BETA_TAC, split_lookup])
QED

Theorem run_more_fuel:
  !n h P s c. run n h P s c <> NoFuel ==> run (SUC n) h P s c = run n h P s c
Proof
  metis_tac[run_more, more_def]
QED

Theorem run_enough_fuel:
  !m n h P s c. run n h P s c <> NoFuel ==> run (n + m) h P s c = run n h P s c
Proof
  Induct >> simp[] >> rpt strip_tac >> first_x_assum drule >> strip_tac >>
  `run (SUC (n + m)) h P s c = run (n + m) h P s c` by (irule run_more_fuel >> simp[]) >>
  fs[ADD_CLAUSES]
QED

(* So a program has one way to end, whatever fuel it is run with. *)
Theorem run_one_end:
  !m n h P s c. run m h P s c <> NoFuel /\ run n h P s c <> NoFuel ==> run m h P s c = run n h P s c
Proof
  rpt strip_tac >> Cases_on `m <= n` >> fs[NOT_LESS_EQUAL] >>
  imp_res_tac LESS_IMP_LESS_OR_EQ >> gvs[LESS_EQ_EXISTS] >> metis_tac[run_enough_fuel]
QED

(* ---- What is in a place after a write ---- *)

Theorem put_holds:
  !d v w n. dest_ok d /\ put d v = Done w n ==> holds d w
Proof
  rpt gen_tac >> Cases_on `v` >> rw[put_def] >> gvs[AllCaseEqs(), holds_def] >>
  metis_tac[fit_bounds, fit_undef]
QED

(* Whatever an expression is written to, what is written is a value of its type. *)
Theorem write_has:
  !h s k e v n. (!d. k = Int d ==> dest_ok d) /\ write h s k e = Done v n ==> has k v
Proof
  rpt gen_tac >> Cases_on `k` >> simp[write_def] >> rename1 `bind r` >> Cases_on `r` >>
  rw[bind_def] >> gvs[AllCaseEqs(), has_def] >> metis_tac[put_holds]
QED

Theorem zero_has:
  (!k v. zero k = SOME v ==> has k v) /\
  (!fs vs. zero_fields fs = SOME vs ==> has_fields fs vs)
Proof
  ho_match_mp_tac zero_ind >> rpt strip_tac >>
  gvs[zero_def, has_def, AllCaseEqs(), holds_def, EVERY_EL, EL_REPLICATE, LENGTH_REPLICATE]
QED

Theorem alookup_set_key:
  !l x v y. ALOOKUP (set_key x v l) y = if x = y then SOME v else ALOOKUP l y
Proof
  Induct >- rw[set_key_def] >> Cases >> rw[set_key_def] >> gvs[]
QED

Theorem alookup_drop_key:
  !l x y. ALOOKUP (drop_key x l) y = if x = y then NONE else ALOOKUP l y
Proof
  Induct >- rw[drop_key_def] >> Cases >> rw[drop_key_def] >> gvs[]
QED

(* The type of a part of a value. *)
Definition part_kind_def:
  (part_kind k [] = SOME k) /\
  (part_kind k (Elem i::is) = case k of Array n j => part_kind j is | _ => NONE) /\
  (part_kind k (Named f::is) =
     case k of Struct fs => (case ALOOKUP fs f of SOME j => part_kind j is | NONE => NONE) | _ => NONE)
End

Theorem has_field[local]:
  !fs vs f w. has_fields fs vs /\ ALOOKUP vs f = SOME w ==> ?k. ALOOKUP fs f = SOME k /\ has k w
Proof
  Induct >- simp[has_def] >> Cases >> Cases >- simp[has_def] >>
  rename1 `has_fields _ (p::_)` >> Cases_on `p` >> rw[has_def] >> gvs[] >> metis_tac[]
QED

Theorem has_set_field[local]:
  !fs vs f k w. has_fields fs vs /\ ALOOKUP fs f = SOME k /\ has k w ==> has_fields fs (set_key f w vs)
Proof
  Induct >- simp[has_def] >> Cases >> Cases >- simp[has_def] >>
  rename1 `has_fields _ (p::_)` >> Cases_on `p` >> rw[has_def, set_key_def] >> gvs[has_def]
QED

(* Writing part of a variable leaves the whole of it a value of its type. *)
Theorem replace_has:
  !v is new w k j. has k v /\ part_kind k is = SOME j /\ has j new /\ replace v is new = SOME w ==> has k w
Proof
  ho_match_mp_tac replace_ind >> rpt strip_tac >>
  gvs[replace_def, part_kind_def, AllCaseEqs()]
  >- (fs[has_def] >> irule IMP_EVERY_LUPDATE >> simp[] >> `Num i < LENGTH vs` by intLib.ARITH_TAC >> metis_tac[EVERY_EL]) >>
  fs[has_def] >> drule_all has_field >> strip_tac >> gvs[] >> metis_tac[has_set_field]
QED

(* And what is lent from part of a variable is a value of that part's type. *)
Theorem inside_has:
  !v is w k j. has k v /\ part_kind k is = SOME j /\ inside v is = SOME w ==> has j w
Proof
  ho_match_mp_tac inside_ind >> rpt strip_tac >>
  gvs[inside_def, part_kind_def, AllCaseEqs()]
  >- (fs[has_def] >> `Num i < LENGTH vs` by intLib.ARITH_TAC >> metis_tac[EVERY_EL]) >>
  fs[has_def] >> drule_all has_field >> strip_tac >> gvs[] >> metis_tac[]
QED

Theorem size_pos[local]:
  !t. low t < high t
Proof
  Cases >> EVAL_TAC
QED

(* Whatever number a host sends, the program gets a value of the type it asked for. *)
Theorem accept_holds:
  !d i. d.range = NONE ==> holds d (accept d i)
Proof
  rpt strip_tac >> `low d.ity < high d.ity` by simp[size_pos] >>
  `low d.ity <= wrap_into (low d.ity) (high d.ity) i /\ wrap_into (low d.ity) (high d.ity) i < high d.ity` by
    (simp[wrap_into_def] >>
     `high d.ity - low d.ity <> 0 /\ ~(high d.ity - low d.ity < 0)` by intLib.ARITH_TAC >>
     drule INT_MOD_BOUNDS >> disch_then (qspec_then `i - low d.ity` mp_tac) >> simp[] >> intLib.ARITH_TAC) >>
  rewrite_tac[accept_def, LET_THM] >> BETA_TAC >> pop_assum mp_tac >> pop_assum mp_tac >>
  qspec_tac (`wrap_into (low d.ity) (high d.ity) i`, `j`) >> rpt strip_tac >>
  Cases_on `holds_undefined d` >> Cases_on `j = low d.ity` >> simp[holds_def, from_def, to_def] >>
  qpat_x_assum `holds_undefined d` kall_tac >> intLib.ARITH_TAC
QED

(* ---- What is lent stays as it was ---- *)

Definition keeps_def:
  keeps (s : 'w state) (t : 'w state) <=>
    t.fixed = s.fixed /\ (!n. MEM n s.fixed ==> lookup t n = lookup s n) /\
    !g. lookup t (Global g) = NONE <=> lookup s (Global g) = NONE
End

Definition kept_def:
  kept (s : 'w state) (r : 'w result) <=> !t sig. r = Ended t sig ==> keeps s t
End

Definition edited_def:
  (edited n [] <=> F) /\
  (edited n ((x, p, m, is)::ls) <=> (p = Edit /\ m = n) \/ edited n ls)
End

Definition lendable_def:
  (lendable s [] <=> T) /\
  (lendable s ((x, p, n, is)::ls) <=> (p = Edit ==> ~MEM n s.fixed) /\ lookup s n <> NONE /\ lendable s ls)
End

Theorem keeps_refl[local]:
  !s. keeps s s
Proof
  simp[keeps_def]
QED

Theorem keeps_trans[local]:
  !s t u. keeps s t /\ keeps t u ==> keeps s u
Proof
  rw[keeps_def] >> metis_tac[]
QED

Theorem lookup_warnings[local,simp]:
  !s w n. lookup (s with warnings := w) n = lookup s n
Proof
  Cases_on `n` >> simp[lookup_def]
QED

Theorem keeps_warnings[local]:
  !s w t. keeps (s with warnings := w) t <=> keeps s t
Proof
  simp[keeps_def]
QED

Theorem lookup_set_name:
  !n v s m. lookup (set_name n v s) m = if n = m then SOME v else lookup s m
Proof
  Cases >> Cases_on `m` >> simp[set_name_def, lookup_def, alookup_set_key]
QED

Theorem set_name_fixed[local,simp]:
  !n v s. (set_name n v s).fixed = s.fixed
Proof
  Cases >> simp[set_name_def]
QED

Theorem kept_using[local]:
  !r s f. (!a w t. r = Done a w /\ t = s with warnings := s.warnings + w ==> kept t (f a t)) ==> kept s (using r s f)
Proof
  Cases >> simp[using_def] >> simp[kept_def, keeps_warnings]
QED

Theorem kept_trans[local]:
  !s t r. keeps s t /\ kept t r ==> kept s r
Proof
  rw[kept_def] >> metis_tac[keeps_trans]
QED

Theorem kept_if[local]:
  !b s x y. kept s x /\ kept s y ==> kept s (if b then x else y)
Proof
  Cases >> simp[]
QED

Theorem kept_ends[local]:
  !r s f. kept s r /\ (!t sig. keeps s t ==> kept t (f t sig)) ==> kept s (ends r f)
Proof
  Cases >> rw[ends_def] >> fs[kept_def] >> metis_tac[keeps_trans]
QED

Theorem kept_ended[local]:
  !s sig. kept s (Ended s sig)
Proof
  simp[kept_def, keeps_refl]
QED

Theorem kept_rejected[local,simp]:
  !s. kept s Rejected /\ kept s Stopped /\ kept s NoFuel
Proof
  simp[kept_def]
QED

Theorem assign_kept[local]:
  !n v s. (lookup s n <> NONE \/ ?x. n = Local x) ==> kept s (assign n v s)
Proof
  rpt gen_tac >> Cases_on `MEM n s.fixed` >> simp[assign_def, kept_def, keeps_def, lookup_set_name] >>
  rpt strip_tac >> rw[] >> gvs[] >> Cases_on `n = Global g` >> gvs[]
QED

Theorem store_kept[local]:
  !n is v s. kept s (store n is v s)
Proof
  rw[store_def] >> rpt CASE_TAC >> simp[] >> irule assign_kept >> simp[]
QED

Theorem deliver_kept[local]:
  !dst v s. kept s (deliver dst v s)
Proof
  rw[deliver_def] >> rpt CASE_TAC >> simp[kept_ended] >> TRY (irule assign_kept >> simp[]) >>
  irule kept_using >> rpt strip_tac >> simp[] >> irule assign_kept >> simp[]
QED

Theorem give_lendable[local]:
  !h s p k a v n is w. give h s p k a = Done (v, SOME (n, is)) w ==> (p = Edit ==> ~MEM n s.fixed) /\ lookup s n <> NONE
Proof
  rpt gen_tac >> Cases_on `a` >> simp[give_def]
  >- (IF_CASES_TAC >> simp[] >> rename1 `write h s k e` >> Cases_on `write h s k e` >> simp[bind_def]) >>
  IF_CASES_TAC >> simp[] >> rename1 `locate h s path` >> Cases_on `locate h s path` >> simp[bind_def] >>
  strip_tac >> gvs[AllCaseEqs()]
QED

Theorem enter_lendable[local]:
  !ps h s args r w. enter h s ps args = Done r w ==> lendable s (SND r)
Proof
  Induct >- (rw[enter_def] >> simp[lendable_def]) >>
  rpt gen_tac >> PairCases_on `h` >> simp[enter_def] >> Cases_on `args` >> simp[] >>
  rename1 `give hh s p k a` >> Cases_on `give hh s p k a` >> simp[bind_def] >>
  Cases_on `enter hh s ps t` >> simp[bind_def] >> strip_tac >> gvs[] >>
  rename1 `give hh s p k a = Done g m` >> PairCases_on `g` >> first_x_assum drule >> strip_tac >>
  Cases_on `g1` >> simp[] >> rename1 `SOME l` >> PairCases_on `l` >> simp[lendable_def] >> metis_tac[give_lendable]
QED

Theorem take_lookup:
  !ls gs g. ALOOKUP (take ls gs) g = if edited (Global g) ls then NONE else ALOOKUP gs g
Proof
  Induct >- simp[take_def, edited_def] >> rpt gen_tac >> PairCases_on `h` >>
  Cases_on `h1` >> Cases_on `h2` >> rw[take_def, edited_def, alookup_drop_key] >> gvs[]
QED

Theorem return_lookup[local]:
  !ls m s t n.
    (~edited n ls ==> lookup (return ls m s t) n = lookup t n) /\
    (edited n ls /\ lendable s ls ==> lookup (return ls m s t) n <> NONE) /\
    (return ls m s t).fixed = t.fixed
Proof
  Induct >- simp[return_def, edited_def] >> rpt gen_tac >> PairCases_on `h` >>
  first_x_assum (qspecl_then [`m`, `s`, `t`, `n`] strip_assume_tac) >>
  simp[return_def, edited_def, lendable_def] >> Cases_on `h1 = Edit` >> gvs[] >>
  Cases_on `lookup s h2` >> gvs[lookup_set_name] >> Cases_on `h2 = n` >> gvs[]
QED

Theorem edited_lendable[local]:
  !ls s n. edited n ls /\ lendable s ls ==> ~MEM n s.fixed /\ lookup s n <> NONE
Proof
  Induct >- simp[edited_def] >> rpt gen_tac >> PairCases_on `h` >> simp[edited_def, lendable_def] >> metis_tac[]
QED

Theorem back_keeps[local]:
  !ls s u.
    lendable s ls /\
    (!g. ~edited (Global g) ls ==>
       (MEM (Global g) s.fixed ==> ALOOKUP u.globals g = ALOOKUP s.globals g) /\
       (ALOOKUP u.globals g = NONE <=> ALOOKUP s.globals g = NONE)) ==>
    keeps s (back ls s u)
Proof
  rw[keeps_def, back_def, return_lookup]
  >- (`~edited n ls` by metis_tac[edited_lendable] >> simp[return_lookup] >> Cases_on `n` >> simp[lookup_def]) >>
  Cases_on `edited (Global g) ls` >- metis_tac[return_lookup, edited_lendable] >>
  simp[return_lookup] >> simp[lookup_def]
QED

Theorem begin_back_keeps[local]:
  !ps m ls s u. lendable s ls /\ keeps (begin ps m ls s) u ==> keeps s (back ls s u)
Proof
  rpt strip_tac >> irule back_keeps >> simp[] >> gen_tac >> strip_tac >>
  fs[keeps_def, begin_def] >> first_x_assum (qspec_then `g` mp_tac) >>
  first_x_assum (qspec_then `Global g` mp_tac) >>
  simp[lookup_def, take_lookup, fixes_def, MEM_FILTER, is_global_def]
QED

Theorem ask_kept[local]:
  !P ps cap res m ls dst s. lendable s ls ==> kept s (ask P ps cap res m ls dst s)
Proof
  rpt strip_tac >>
  `!q w. keeps s (back ls s (s with <| vars := q ; world := w |>))` by (rpt gen_tac >> irule back_keeps >> simp[]) >>
  simp[ask_def, LET_THM] >> IF_CASES_TAC >> simp[] >> CASE_TAC >> simp[] >> irule kept_trans >> irule_at Any deliver_kept >> simp[]
QED

Theorem lendable_warnings[local,simp]:
  !ls s w. lendable (s with warnings := w) ls <=> lendable s ls
Proof
  Induct >- simp[lendable_def] >> rpt gen_tac >> PairCases_on `h` >> simp[lendable_def]
QED

Theorem call_kept[local]:
  !s ps m ls r dst.
    lendable s ls /\ kept (begin ps m ls s) r ==>
    kept s (ends r (\u sig.
      case sig of
        Returns v => deliver dst v (back ls s u)
      | Next => deliver dst NONE (back ls s u)
      | _ => Rejected))
Proof
  rpt strip_tac >> Cases_on `r` >> simp[ends_def] >> rename1 `Ended u sg` >>
  `keeps (begin ps m ls s) u` by fs[kept_def] >>
  `keeps s (back ls s u)` by metis_tac[begin_back_keeps] >>
  Cases_on `sg` >> simp[] >> irule kept_trans >> irule_at Any deliver_kept >> simp[]
QED

Theorem call_run_kept[local]:
  !n h (P : 'w program) s dst f args. (!h (P : 'w program) s c. kept s (run n h P s c)) ==> kept s (run (SUC n) h P s (Call dst f args))
Proof
  rpt strip_tac >> simp[run_def] >> Cases_on `ALOOKUP P.funcs f` >> simp[] >> rename1 `ALOOKUP P.funcs f = SOME fn` >>
  Cases_on `fn` >> simp[] >> match_mp_tac kept_using >> rpt gen_tac >> strip_tac >> BETA_TAC >> imp_res_tac enter_lendable >>
  `lendable t (SND a)` by simp[] >> qpat_x_assum `t = _` kall_tac >> match_mp_tac kept_if >> simp[]
  >- (irule call_kept >> simp[] >> metis_tac[]) >>
  irule ask_kept >> simp[]
QED

Theorem run_kept[local]:
  !n h P s c. kept s (run n h P s c)
Proof
  Induct >- simp[run_def] >> rpt gen_tac >> Cases_on `?dst f args. c = Call dst f args` >- metis_tac[call_run_kept] >>
  Cases_on `c` >> fs[] >> simp[run_def, kept_ended] >>
  rpt (FIRST [MATCH_ACCEPT_TAC kept_ended, rewrite_tac[kept_rejected] >> NO_TAC, first_assum MATCH_ACCEPT_TAC, MATCH_ACCEPT_TAC store_kept,
              match_mp_tac kept_using, match_mp_tac kept_ends, match_mp_tac kept_if, conj_tac, gen_tac, strip_tac, CHANGED_TAC BETA_TAC,
              irule assign_kept >> simp[] >> NO_TAC, CASE_TAC]) >>
  irule assign_kept >> simp[]
QED

(* A read parameter, and a global lent with read, are the same when a statement ends as when it started, whatever it calls. *)
Theorem run_keeps_fixed:
  !n h P s c t sig m. run n h P s c = Ended t sig /\ MEM m s.fixed ==> lookup t m = lookup s m
Proof
  metis_tac[run_kept, kept_def, keeps_def]
QED

(* A global lent with edit has no value under its own name for the whole call, so a program that uses it is refused. *)
Theorem edited_is_gone:
  !n h P ps m ls s c t sig g.
    edited (Global g) ls /\ run n h P (begin ps m ls s) c = Ended t sig ==>
    lookup (begin ps m ls s) (Global g) = NONE /\ lookup t (Global g) = NONE
Proof
  rpt strip_tac >>
  `lookup (begin ps m ls s) (Global g) = NONE` by simp[lookup_def, begin_def, take_lookup] >>
  metis_tac[run_kept, kept_def, keeps_def]
QED
