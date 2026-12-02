(* The meaning of Fahr's core: expressions, statements and calls.

   A program here is one the compiler has already read. Each place an integer goes to carries its destination, with any over applied, since the
   mode at every line is known when the program is compiled. Not yet covered: f64, structs, pointers, globals, hosts, bit operations, generics and threads. *)
Theory fahr
Ancestors
  fahrInt integer list alist arithmetic finite_map string option
Libs
  intLib

(* An array is its elements, in order, and a grid is an array of arrays. *)
Datatype: value = Num int | Undefined | Bool bool | Arr (value list)
End

Datatype: op = Plus | Minus | Times | Divide | Remainder
End

Datatype: cmp = Equal | Less | AtMost
End

(* Bin has no destination of its own: it follows that of where the expression is written. A comparison, an index and a cast say theirs. *)
Datatype:
  exp = Const int | Var string | Bin op exp exp | Cast dest exp | Index exp dest exp
      | BoolConst bool | Compare cmp dest exp exp | In dest exp int int | IsUndefined dest exp
      | Not exp | And exp exp | Or exp exp | Choose exp exp exp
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

Definition compute_def:
  compute h d f v w =
    case (v, w) of
      (Num a, Num b) => (case arith f a b of SOME i => after h d (Num i) | NONE => Refuse)
    | (Num a, Undefined) => if f = Divide \/ f = Remainder then Refuse else after h d Undefined
    | (Undefined, Num b) => if arith f 0 b = NONE then Refuse else after h d Undefined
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

Definition truth_def:
  (truth (Bool b) = Done b 0) /\
  (truth _ = Refuse)
End

(* eval h env d e: e's value, its operations following d. and, or and ?: work out only what they need. *)
Definition eval_def:
  (eval h env d (Const i) = Done (Num i) 0) /\
  (eval h env d (Var x) = case FLOOKUP env x of SOME v => Done v 0 | NONE => Refuse) /\
  (eval h env d (Bin f a b) =
     bind (eval h env d a) (\v. bind (eval h env d b) (\w. compute h d f v w))) /\
  (eval h env d (Cast c e) = bind (eval h env c e) (put c)) /\
  (eval h env d (Index a c i) =
     bind (eval h env d a) (\v. bind (bind (eval h env c i) (put c)) (index v))) /\
  (eval h env d (BoolConst b) = Done (Bool b) 0) /\
  (eval h env d (Compare f c a b) =
     bind (bind (eval h env c a) (put c)) (\v. bind (bind (eval h env c b) (put c)) (compare f v))) /\
  (eval h env d (In c e a b) =
     bind (bind (eval h env c e) (put c))
       (\v. case v of Num i => Done (Bool (a <= i /\ i < b)) 0 | _ => Refuse)) /\
  (eval h env d (IsUndefined c e) =
     bind (bind (eval h env c e) (put c)) (\v. Done (Bool (v = Undefined)) 0)) /\
  (eval h env d (Not a) = bind (bind (eval h env d a) truth) (\b. Done (Bool (~b)) 0)) /\
  (eval h env d (And a b) =
     bind (bind (eval h env d a) truth) (\t. if t then eval h env d b else Done (Bool F) 0)) /\
  (eval h env d (Or a b) =
     bind (bind (eval h env d a) truth) (\t. if t then Done (Bool T) 0 else eval h env d b)) /\
  (eval h env d (Choose c a b) =
     bind (bind (eval h env d c) truth) (\t. if t then eval h env d a else eval h env d b))
End

(* What a variable, a parameter or a result is: an integer with its destination, or anything else, a bool or an array, which is taken as it is. *)
Datatype: kind = Int dest | Whole
End

Definition write_def:
  (write h env (Int d) e = bind (eval h env d e) (put d)) /\
  (write h env Whole e =
     bind (eval h env <| mode := SOME Panic ; ity := I64 ; range := NONE |> e)
       (\v. case v of Bool b => Done v 0 | Arr vs => Done v 0 | _ => Refuse))
End

(* ---- Statements ---- *)

(* An edit argument is a variable. The caller cannot use it while it is borrowed, so copying it in and back out is the same as sharing it. *)
Datatype: arg = Value exp | Edit string
End

(* Loop name cond step body is for and while: step runs after each turn, and after a continue. Assign x is an assignment to x, and Store one to an element of it.
   Call x f args puts f's result in x, and Run f args has no use for it. *)
Datatype:
  stmt = Skip | Assign string kind exp | Store string ((dest # exp) list) kind exp
       | Seq stmt stmt | If exp stmt stmt | Loop (string option) exp stmt stmt
       | Break (string option) | Continue (string option)
       | Return kind exp | ReturnVoid
       | Call string kind string (arg list) | Run string (arg list)
End

Datatype: func = <| params : (string # kind) list ; body : stmt |>
End

(* How a statement ends: going on to the next, leaving a loop, going on with one, or leaving the function. *)
Datatype: signal = Next | Breaks (string option) | Continues (string option) | Returns (value option)
End

Datatype: state = <| vars : string |-> value ; warnings : num |>
End

Datatype: result = Ended state signal | Stopped | Rejected | NoFuel
End

(* Goes on with what was worked out, counting its warnings. *)
Definition using_def:
  (using (Done a w) s f = f a (s with warnings := s.warnings + w)) /\
  (using Stop s f = Stopped) /\
  (using Refuse s f = Rejected)
End

Definition set_var_def:
  set_var x v s = s with vars := s.vars |+ (x, v)
End

Definition replace_def:
  (replace v [] new = SOME new) /\
  (replace (Arr vs) (i::is) new =
     (if 0 <= i /\ i < &LENGTH vs then
        case replace (EL (integer$Num i) vs) is new of SOME u => SOME (Arr (LUPDATE u (integer$Num i) vs)) | NONE => NONE
      else NONE)) /\
  (replace _ _ new = NONE)
End

Definition indices_def:
  (indices h env [] = Done [] 0) /\
  (indices h env ((d, e)::es) =
     bind (bind (eval h env d e) (put d))
       (\v. case v of Num i => bind (indices h env es) (\is. Done (i::is) 0) | _ => Refuse))
End

(* The arguments' values, put in the parameters' kinds, as the function's first variables. *)
Definition enter_def:
  (enter h env [] [] = Done FEMPTY 0) /\
  (enter h env ((x, k)::ps) (a::args) =
     bind (case a of
             Value e => write h env k e
           | Edit y => (case FLOOKUP env y of SOME v => Done v 0 | NONE => Refuse))
       (\v. bind (enter h env ps args) (\m. Done (m |+ (x, v)) 0))) /\
  (enter h env _ _ = Refuse)
End

(* What an edit parameter holds at the end goes back to the caller's variable. *)
Definition leave_def:
  (leave ins ((x, k)::ps) (Edit y::args) vars =
     leave ins ps args (case FLOOKUP ins x of SOME v => vars |+ (y, v) | NONE => vars)) /\
  (leave ins (p::ps) (a::args) vars = leave ins ps args vars) /\
  (leave ins _ _ vars = vars)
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

(* A call is over: what was lent comes back, and the result, if it is used, goes where it is put. *)
Definition back_def:
  back fn args s u = <| vars := leave u.vars fn.params args s.vars ; warnings := u.warnings |>
End

Definition deliver_def:
  (deliver x (Int d) v s = using (put d v) s (\w t. Ended (set_var x w t) Next)) /\
  (deliver x Whole v s = Ended (set_var x v s) Next)
End

(* Fuel is how deep the running goes, not a limit the program has: a program that ends, ends for some fuel. *)
Definition run_def:
  (run 0 h P s c = NoFuel) /\
  (run (SUC n) h P s Skip = Ended s Next) /\
  (run (SUC n) h P s (Assign x k e) = using (write h s.vars k e) s (\v t. Ended (set_var x v t) Next)) /\
  (run (SUC n) h P s (Store x is k e) =
     using (indices h s.vars is) s (\js t. using (write h s.vars k e) t (\v u.
       case FLOOKUP u.vars x of
         SOME old => (case replace old js v of SOME new => Ended (set_var x new u) Next | NONE => Rejected)
       | NONE => Rejected))) /\
  (run (SUC n) h P s (Seq a b) =
     ends (run n h P s a) (\t sig. if sig = Next then run n h P t b else Ended t sig)) /\
  (run (SUC n) h P s (If c a b) =
     using (bind (write h s.vars Whole c) truth) s (\t u. if t then run n h P u a else run n h P u b)) /\
  (run (SUC n) h P s (Loop name c step body) =
     using (bind (write h s.vars Whole c) truth) s (\t u.
       if t then
         ends (run n h P u body) (\v sig.
           if turns name sig then
             ends (run n h P v step) (\w out.
               if out = Next then run n h P w (Loop name c step body) else Rejected)
           else Ended v (if broken name sig then Next else sig))
       else Ended u Next)) /\
  (run (SUC n) h P s (Break lab) = Ended s (Breaks lab)) /\
  (run (SUC n) h P s (Continue lab) = Ended s (Continues lab)) /\
  (run (SUC n) h P s (Return k e) = using (write h s.vars k e) s (\v t. Ended t (Returns (SOME v)))) /\
  (run (SUC n) h P s ReturnVoid = Ended s (Returns NONE)) /\
  (run (SUC n) h P s (Call x k f args) =
     case ALOOKUP P f of
       NONE => Rejected
     | SOME fn =>
         using (enter h s.vars fn.params args) s (\m t.
           ends (run n h P (t with vars := m) fn.body) (\u sig.
             case sig of
               Returns (SOME v) => deliver x k v (back fn args t u)
             | _ => Rejected))) /\
  (run (SUC n) h P s (Run f args) =
     case ALOOKUP P f of
       NONE => Rejected
     | SOME fn =>
         using (enter h s.vars fn.params args) s (\m t.
           ends (run n h P (t with vars := m) fn.body) (\u sig.
             case sig of
               Returns v => Ended (back fn args t u) Next
             | Next => Ended (back fn args t u) Next
             | _ => Rejected)))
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
              match_mp_tac more_if, match_mp_tac more_lookup, conj_tac, gen_tac, CHANGED_TAC BETA_TAC, split_lookup])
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

Definition holds_def:
  (holds d (Num i) <=> from d <= i /\ i < to d) /\
  (holds d Undefined <=> holds_undefined d) /\
  (holds d _ <=> F)
End

Theorem put_holds:
  !d v w n. dest_ok d /\ put d v = Done w n ==> holds d w
Proof
  rpt gen_tac >> Cases_on `v` >> rw[put_def] >> gvs[AllCaseEqs(), holds_def] >>
  metis_tac[fit_bounds, fit_undef]
QED

Theorem write_holds:
  !h env d e w n. dest_ok d /\ write h env (Int d) e = Done w n ==> holds d w
Proof
  rw[write_def] >> Cases_on `eval h env d e` >> gvs[bind_def, AllCaseEqs()] >> metis_tac[put_holds]
QED
