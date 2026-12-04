(* Shows that functions are what their contracts say: works fahrProveTheory's formula out, and decides what is left by arithmetic on integers.

   A condition in the formula is looked up in what is known, and only if neither it nor its opposite follows, both are gone through. A product of two variables is a number of
   its own for the arithmetic, with what their ends say about it. *)
structure fahrProveLib :> fahrProveLib =
struct
open HolKernel boolLib bossLib Parse
open integerTheory listTheory alistTheory pairTheory stringTheory optionTheory fahrIntTheory fahrTheory fahrProveTheory

val ERR = mk_HOL_ERR "fahrProveLib"

(* ---- Arithmetic ---- *)

val int_ty = intSyntax.int_ty

(* Whether a term is about integers and nothing else. *)
fun is_arith tm =
  if type_of tm <> bool then false
  else if aconv tm T orelse aconv tm F then true
  else if is_neg tm then is_arith (dest_neg tm)
  else if is_conj tm orelse is_disj tm orelse is_imp_only tm then is_arith (lhand tm) andalso is_arith (rand tm)
  else if is_eq tm then type_of (lhs tm) = int_ty andalso is_int (lhs tm) andalso is_int (rhs tm) orelse type_of (lhs tm) = bool andalso is_arith (lhs tm) andalso is_arith (rhs tm)
  else (intSyntax.is_leq tm orelse intSyntax.is_less tm orelse intSyntax.is_greater tm orelse intSyntax.is_geq tm) andalso is_int (lhand tm) andalso is_int (rand tm)
and is_int tm =
  is_var tm orelse intSyntax.is_int_literal tm orelse
  (intSyntax.is_plus tm orelse intSyntax.is_minus tm orelse intSyntax.is_mult tm) andalso is_int (lhand tm) andalso is_int (rand tm) orelse
  intSyntax.is_negated tm andalso is_int (rand tm) orelse
  (intSyntax.is_div tm orelse intSyntax.is_mod tm) andalso is_int (lhand tm) andalso intSyntax.is_int_literal (rand tm)

fun is_product tm = intSyntax.is_mult tm andalso not (intSyntax.is_int_literal (lhand tm)) andalso not (intSyntax.is_int_literal (rand tm))

(* Multiplied out, and worked out where there are only numbers. *)
val out_conv = QCONV (SIMP_CONV bool_ss [INT_LDISTRIB, INT_RDISTRIB, INT_SUB_LDISTRIB, INT_SUB_RDISTRIB, INT_MUL_LNEG, INT_MUL_RNEG, GSYM INT_NEG_LMUL, INT_MUL_LID, INT_MUL_RID])
val in_order = QCONV (SIMP_CONV bool_ss [AC INT_MUL_ASSOC INT_MUL_SYM])
val reduce = QCONV intLib.REDUCE_CONV

val mul_bounds = prove(
  ``!a b:int x y. 0 <= a /\ 0 <= b /\ a <= x /\ b <= y ==> 0 <= a * b /\ a * b <= x * y``,
  rpt gen_tac >> strip_tac >> `0 <= x /\ 0 <= x - a /\ 0 <= y - b` by intLib.ARITH_TAC >>
  `0 <= (x - a) * b /\ 0 <= x * (y - b) /\ 0 <= a * b` by simp[INT_LE_MUL] >>
  `a * b <= x * b /\ x * b <= x * y` by fs[INT_SUB_LDISTRIB, INT_SUB_RDISTRIB, INT_SUB_LE] >>
  metis_tac[INT_LE_TRANS])

val mul_lower = prove(
  ``!a b:int x y. 0 <= x /\ 0 <= y /\ x <= a /\ y <= b ==> x * y <= a * b``,
  rpt strip_tac >> metis_tac[mul_bounds, INT_LE_TRANS])

val div_bounds = prove(
  ``!p k:int. 0 < k ==> k * (p / k) <= p /\ p < k * (p / k) + k``,
  rpt gen_tac >> strip_tac >> `k <> 0 /\ ~(k < 0)` by intLib.ARITH_TAC >> drule INT_DIVISION >> disch_then (qspec_then `p` mp_tac) >> simp[] >>
  strip_tac >> `p / k * k = k * (p / k)` by metis_tac[INT_MUL_SYM] >> intLib.ARITH_TAC)

val mod_div = prove(``!p k:int. 0 < k ==> p % k = p - k * (p / k)``,
  rpt strip_tac >> `k <> 0` by intLib.ARITH_TAC >> drule INT_DIVISION >> disch_then (qspec_then `p` strip_assume_tac) >>
  `p / k * k = k * (p / k)` by metis_tac[INT_MUL_SYM] >> intLib.ARITH_TAC)

(* A sum as numbers times atoms, and a number. Anything that is not a sum is an atom. *)
fun sum_of tm : (term * Arbint.int) list * Arbint.int =
  let
    open Arbint
    fun add ((v, n), l) = (case List.partition (fn (u, _) => aconv u v) l of ([(_, m)], r) => (v, n + m) :: r | (_, r) => (v, n) :: r)
    fun times k (l, c) = (map (fn (v, n) => (v, k * n)) l, k * c)
    fun plus ((l, c), (l2, c2)) = (foldl add l2 l, c + c2)
    fun go t =
      if intSyntax.is_int_literal t then ([], intSyntax.int_of_term t)
      else if intSyntax.is_plus t then plus (go (lhand t), go (rand t))
      else if intSyntax.is_minus t then plus (go (lhand t), times (~one) (go (rand t)))
      else if intSyntax.is_negated t then times (~one) (go (rand t))
      else if intSyntax.is_mult t andalso intSyntax.is_int_literal (lhand t) then times (intSyntax.int_of_term (lhand t)) (go (rand t))
      else if intSyntax.is_mult t andalso intSyntax.is_int_literal (rand t) then times (intSyntax.int_of_term (rand t)) (go (lhand t))
      else ([(t, one)], zero)
    val (l, c) = go tm
  in (filter (fn (_, n) => n <> zero) l, c) end

(* What hyps say about the ends of each variable: first those about one variable, and then, as x <= y + 3 does, those that pass an end on. *)
fun all_ends hyps =
  let
    open Arbint
    (* x - y <= c, where either can be missing *)
    fun leq (a, b) strict neg =
      let
        val (a, b, strict) = if neg then (b, a, not strict) else (a, b, strict)
        val (l, c) = sum_of (intSyntax.mk_minus (a, b))
        val c = ~c - (if strict then one else zero)
      in
        case l of
          [(u, n)] => if n = one then [(SOME u, NONE, c)] else if n = ~one then [(NONE, SOME u, c)] else []
        | [(u, n), (v, m)] => if n = one andalso m = ~one then [(SOME u, SOME v, c)] else if n = ~one andalso m = one then [(SOME v, SOME u, c)] else []
        | _ => []
      end
    fun about tm =
      if is_conj tm then about (lhand tm) @ about (rand tm)
      else let val (neg, t) = if is_neg tm then (true, dest_neg tm) else (false, tm)
           in if intSyntax.is_leq t then leq (lhand t, rand t) false neg else if intSyntax.is_less t then leq (lhand t, rand t) true neg
              else if is_eq t andalso not neg andalso type_of (lhs t) = int_ty then leq (lhs t, rhs t) false false @ leq (rhs t, lhs t) false false else [] end
    val rules = List.concat (map about hyps)
    fun look v l = case List.find (fn (u, _) => aconv u v) l of SOME (_, x) => SOME x | NONE => NONE
    fun better f (v, x) l = case look v l of NONE => (v, x) :: l | SOME y => if f (x, y) then (v, x) :: filter (fn (u, _) => not (aconv u v)) l else l
    fun one_rule ((SOME x, NONE, c), (lo, hi)) = (lo, better (op <) (x, c) hi)
      | one_rule ((NONE, SOME y, c), (lo, hi)) = (better (op >) (y, ~c) lo, hi)
      | one_rule ((SOME x, SOME y, c), (lo, hi)) =
          (case look x lo of SOME l => better (op >) (y, l - c) lo | NONE => lo, case look y hi of SOME h => better (op <) (x, h + c) hi | NONE => hi)
      | one_rule (_, r) = r
    fun go 0 r = r | go n r = go (Int.- (n, 1)) (foldl one_rule r rules)
    val (lo, hi) = go 4 ([], [])
  in fn v => if intSyntax.is_int_literal v then (SOME (intSyntax.int_of_term v), SOME (intSyntax.int_of_term v)) else (look v lo, look v hi) end

val lit = intSyntax.term_of_int

(* Omega decides what is asked here, or fails, and is not let go on for long. *)
fun quick tm = Timeout.apply (Time.fromReal 10.0) Omega.OMEGA_PROVE tm handle Timeout.TIMEOUT _ => raise ERR "quick" "time"

val talk = ref false

(* The last question, for looking at one that was not shown. *)
val asked = ref T

(* hyps |- tm, or an exception. *)
fun decide hyps tm =
  let
    fun norm t = (QCONV (DEPTH_CONV (fn u => if intSyntax.is_mod u andalso intSyntax.is_int_literal (rand u)
                                              then MP (SPECL [lhand u, rand u] mod_div) (EQT_ELIM (intLib.REDUCE_CONV (intSyntax.mk_less (intSyntax.zero_tm, rand u))))
                                              else raise ERR "norm" "no mod")) THENC out_conv THENC reduce THENC in_order) t
    val ths = map norm (tm :: hyps)
    val tms = map (rhs o concl) ths
    val goal = hd tms and known = tl tms
    fun atoms t = op_mk_set aconv (List.concat (map (find_terms (fn u => is_product u orelse intSyntax.is_div u)) t))
    val found = atoms tms
    val ends = all_ends known
    (* A fact about an atom, with what it needs shown from what is known. *)
    val plain = filter (fn h => null (find_terms (fn u => is_product u orelse intSyntax.is_div u) h)) known
    fun side need = let val hs = plain
                    in foldl (fn (h, t) => MP t h) (quick (list_mk_imp (hs, need))) (map ASSUME hs) end
    fun facts p =
      (if intSyntax.is_div p then
         [CONV_RULE reduce (MP (SPECL [lhand p, rand p] div_bounds) (EQT_ELIM (intLib.REDUCE_CONV (intSyntax.mk_less (intSyntax.zero_tm, rand p)))))]
       else
         let
           val (a, b) = (lhand p, rand p)
           val ((la, ua), (lb, ub)) = (ends a, ends b)
           fun use th ts = let val t = SPECL ts th in [CONV_RULE reduce (MP t (LIST_CONJ (map side (strip_conj (#1 (dest_imp (concl t)))))))] end handle HOL_ERR _ => []
         in
           (case (ua, ub) of (SOME x, SOME y) => use mul_bounds [a, b, lit x, lit y] | _ => []) @
           (case (la, lb) of (SOME x, SOME y) => if Arbint.<= (Arbint.zero, x) andalso Arbint.<= (Arbint.zero, y) then use mul_lower [a, b, lit x, lit y] else [] | _ => [])
         end) handle HOL_ERR _ => []
    val extra = map (fn th => let val e = norm (concl th) in EQ_MP e th end) (List.concat (map facts found))
    val all = known @ map concl extra
    (* The outer ones first, so that one inside another is hidden in what is left. *)
    val sorted = sort (fn x => fn y => term_size x >= term_size y) (atoms (goal :: all))
    val (subst, _) = foldl (fn (p, (s, k)) => ((p |-> mk_var ("atom" ^ Int.toString k, int_ty)) :: s, k + 1)) ([], 0) sorted
    val subst = rev subst
    fun hide t = foldl (fn ({redex, residue}, u) => Term.subst [redex |-> residue] u) t subst
    val imp = list_mk_imp (map hide all, hide goal)
    val _ = asked := imp
    val _ = if !talk then print ("ask " ^ term_to_string imp ^ "\n") else ()
    val th = foldl (fn ({redex, residue}, t) => INST [residue |-> redex] t) (quick imp) (rev subst)
    val th1 = foldl (fn (h, t) => MP t h) th (map ASSUME known @ extra)
    val th2 = foldl (fn ((h, e), t) => PROVE_HYP (EQ_MP e (ASSUME h)) t) th1 (ListPair.zip (hyps, tl ths))
  in EQ_MP (SYM (hd ths)) th2 end

val ARITH : tactic = fn (asl, w) =>
  let val th = if is_arith w then decide (filter is_arith asl) w handle HOL_ERR _ => raise ERR "ARITH" "not shown" else raise ERR "ARITH" "not arithmetic"
  in ([], fn _ => th) end

(* ---- The formula ---- *)

val holds_cases = prove(
  ``!d v. fahr$holds d v <=> (?i. v = Num i /\ from d <= i /\ i < to d) \/ v = Undefined /\ holds_undefined d``,
  gen_tac >> Cases >> simp[fahrTheory.holds_def])

val truth_cases = prove(``!v. has Truth v <=> ?b. v = Bool b``, Cases >> simp[has_def])

(* Division cuts towards 0. By a number above 0 it is the one that arithmetic knows, on either side of 0. *)
val quot_neg0 = prove(``!a b:int. a quot b = -(-a quot b) \/ b = 0``,
  rpt gen_tac >> Cases_on `b = 0` >> simp[INT_QUOT_NEG])

val quot_up = prove(``!a b:int. 0 < b /\ 0 <= a ==> a quot b = a / b /\ a rem b = a % b``,
  rpt gen_tac >> strip_tac >> `?m. a = &m` by metis_tac[NUM_POSINT_EXISTS] >> `?n. b = &n` by metis_tac[NUM_POSINT_EXISTS, INT_LE_LT] >>
  gvs[INT_QUOT, INT_DIV, INT_REM, INT_MOD])

val quot_down = prove(``!a b:int. 0 < b /\ ~(0 <= a) ==> a quot b = -(-a / b) /\ a rem b = -(-a % b)``,
  rpt gen_tac >> strip_tac >> `b <> 0 /\ 0 <= -a` by intLib.ARITH_TAC >> `-a quot b = -a / b /\ -a rem b = -a % b` by metis_tac[quot_up] >>
  metis_tac[INT_QUOT_NEG, INT_REM_NEG, INT_NEGNEG, INT_NEG_EQ])

val has_int = prove(``!d v. has (Int d) v <=> fahr$holds d v``, simp[has_def])
val has_truth = prove(``(!b. has Truth (Bool b)) /\ (!i. ~has Truth (Num i)) /\ ~has Truth Undefined``, simp[has_def])

val defs = [must_def, on_def, fahrProveTheory.holds_def, amount_def, writes_def, changed_def, typed_def, value_in_def, goes_on_def, smaller_def, given_def, into_def,
            after_call_def, kept_def, only_def, write_def, eval_def, bind_def, put_def, fit_def, compute_def, after_def, inner_def, from_def, to_def, low_def, high_def, size_def,
            half_def, holds_undefined_def, signed_def, arith_def, compare_def, truth_def, has_int, has_truth, plain_def, lookup_def, set_key_def, turns_def, broken_def, mine_def,
            wrap_into_def, fahrTheory.holds_def]

datatype next = Condition of term | Division of term

(* The first condition or division in tm with no bound variables. What a case is about comes before what it leads to, so this is the order in which the program runs. *)
fun find_next tm =
  let
    fun ok bvs p = null (op_intersect aconv bvs (free_vars p))
    fun divides t = (intSyntax.is_quot t orelse intSyntax.is_rem t) andalso intSyntax.is_int_literal (rand t)
    fun go bvs t =
      if is_cond t andalso ok bvs (#1 (dest_cond t)) then
        let val p = #1 (dest_cond t) in (case go bvs p of SOME q => SOME q | NONE => SOME (Condition p)) end
      else if divides t andalso ok bvs t then (case go bvs (lhand t) of SOME q => SOME q | NONE => SOME (Division t))
      else if is_abs t then go (bvar t :: bvs) (body t)
      else if is_comb t then (case go bvs (rator t) of SOME p => SOME p | NONE => go bvs (rand t))
      else NONE
  in go [] tm end

(* The simplifier works the definitions out, and is never given what is known about numbers: as rewrite rules those can go round for ever. *)
val base = srw_ss () ++ boolSimps.LET_ss
val WORK : tactic = SIMP_TAC base defs

(* One condition in the goal: it holds, or it does not, or both are gone through. A division asks which side of 0 is divided. *)
val COND : tactic = fn (asl, w) =>
  let
    val known = filter is_arith asl
    fun shown q = if is_arith q then SOME (decide known q) handle HOL_ERR _ => NONE else NONE
    fun use p yes no =
      case shown p of
        SOME th => yes th
      | NONE => (case shown (mk_neg p) of
                   SOME th => no th
                 | NONE => ASM_CASES_TAC p >> pop_assum (fn th => (if is_neg (concl th) then no th else yes th) >> (if is_arith (concl th) then assume_tac th else all_tac)))
    fun part p = if is_conj p then part (lhand p) else p
  in
    case find_next w of
      NONE => raise ERR "COND" "no condition"
    | SOME (Condition p) =>
        let val p = part p
            val (p, yes, no) = if is_neg p then (dest_neg p, fn th => REWRITE_TAC [EQT_INTRO th], fn th => REWRITE_TAC [EQF_INTRO th])
                               else (p, fn th => REWRITE_TAC [EQT_INTRO th], fn th => REWRITE_TAC [EQF_INTRO th])
        in (use p yes no >> WORK) (asl, w) end
    | SOME (Division t) =>
        let val (a, k) = (lhand t, rand t)
            val above = intLib.ARITH_PROVE (intSyntax.mk_less (intSyntax.zero_tm, k))
            fun side th = fn sign => REWRITE_TAC [MATCH_MP th (CONJ above sign)]
        in (use (intSyntax.mk_leq (intSyntax.zero_tm, a)) (side quot_up) (side quot_down) >> WORK) (asl, w) end
  end

(* Everything that is not arithmetic goes back in front of the goal, to be worked out with it. *)
val BACK : tactic = fn (asl, w) =>
  case List.find (not o is_arith) asl of
    SOME a => UNDISCH_TAC a (asl, w)
  | NONE => raise ERR "BACK" "nothing"

(* A variable's value is a number in its type, or Undefined. The number gets the variable's name. *)
fun named v t =
  case SOME (stringSyntax.fromHOLstring (rand t)) handle HOL_ERR _ => NONE of
    SOME s => s
  | NONE => if is_var t then #1 (dest_var t) else v

val holds_tm = ``fahr$holds``
val truth_tm = ``has Truth``
fun is_holds a = is_comb a andalso is_comb (rator a) andalso same_const (rator (rator a)) holds_tm
fun is_truth a = is_comb a andalso aconv (rator a) truth_tm

fun put_value th : tactic = if is_var (lhs (concl th)) then SUBST_ALL_TAC th else REWRITE_TAC [th]

(* The goal is holds d v ==> ..., or the same for a bool. *)
val CASE : tactic = fn (asl, w) =>
  let
    val a = #1 (dest_imp_only w)
    val _ = is_holds a orelse is_truth a orelse raise ERR "CASE" "no"
    val used = filter (fn v => type_of v <> ``:value``) (free_varsl (w :: asl))
    val v = variant used (mk_var (named "x" (rand a), if is_holds a then int_ty else bool))
    fun ends th = if is_conj (concl th) then CONJUNCTS_THEN2 put_value (fn r => strip_assume_tac (SIMP_RULE (srw_ss ()) defs r)) th else put_value th
  in
    if is_holds a then
      (disch_then (fn th => DISJ_CASES_THEN2 (X_CHOOSE_THEN v ends) (CONJUNCTS_THEN2 put_value (fn r => mp_tac (SIMP_RULE (srw_ss ()) defs r)))
                                             (EQ_MP (SPECL [rand (rator a), rand a] holds_cases) th)) >> WORK) (asl, w)
    else (disch_then (fn th => X_CHOOSE_THEN v put_value (EQ_MP (SPEC (rand a) truth_cases) th)) >> WORK) (asl, w)
  end

(* What is in front of the goal is known from here on, if it is arithmetic. Anything else is worked out first, where it is. *)
val KNOW : tactic = fn (asl, w) =>
  let val a = #1 (dest_imp_only w)
  in if is_conj a orelse is_disj a orelse is_exists a then (disch_then strip_assume_tac >> rpt BACK) (asl, w)
     else if is_arith a then disch_tac (asl, w)
     else raise ERR "KNOW" "no" end

(* Two variables that can only be the same are made one, as arithmetic on products does not see that x * x is y * y. *)
val JOIN : tactic = fn (asl, w) =>
  let
    val known = filter is_arith asl
    val vs = filter (fn v => type_of v = int_ty) (op_mk_set aconv (List.concat (map (fn p => free_vars p) (List.concat (map (find_terms is_product) (w :: known))))))
    fun pairs [] = [] | pairs (x :: r) = map (fn y => (x, y)) r @ pairs r
    fun equal (x, y) = SOME (decide known (mk_eq (x, y))) handle Interrupt => raise Interrupt | _ => NONE
    val th = case List.mapPartial equal (List.take (pairs vs, Int.min (10, length (pairs vs)))) of th :: _ => th | [] => raise ERR "JOIN" "none"
  in (SUBST_ALL_TAC th >> WORK) (asl, w) end

fun told name (tac : tactic) : tactic = fn g =>
  if not (!talk) then tac g
  else
    let val t = Timer.startRealTimer () val r = SOME (tac g) handle HOL_ERR _ => NONE val s = Time.toString (Timer.checkRealTimer t)
    in case r of SOME r => (print ("step " ^ name ^ " " ^ s ^ " -> " ^ Int.toString (length (#1 r)) ^ ", size " ^ Int.toString (term_size (#2 g)) ^ ", " ^ Int.toString (length (#1 g)) ^ "\n"); r)
               | NONE => (if Real.> (Time.toReal (Timer.checkRealTimer t), 0.3) then print ("step no " ^ name ^ " " ^ s ^ "\n") else (); raise ERR name "no") end

(* p or q is q where p does not hold. *)
val or_left = prove(``!p q. (~p ==> q) ==> p \/ q``, metis_tac[])
val or_right = prove(``!p q. (~q ==> p) ==> p \/ q``, metis_tac[])
val OR : tactic = fn (asl, w) =>
  if not (is_disj w) then raise ERR "OR" "no" else if is_arith (lhand w) then match_mp_tac or_left (asl, w) else if is_arith (rand w) then match_mp_tac or_right (asl, w) else raise ERR "OR" "no"

val STEP = FIRST [told "arith" ARITH, told "back" (CHANGED_TAC (rpt BACK)), told "case" CASE, told "know" KNOW, told "or" OR, told "cond" COND, told "conj" conj_tac, told "gen" gen_tac,
                  told "eq" eq_tac, told "join" JOIN]

(* ---- Functions and programs ---- *)

(* A function as frc prints it. loops has the invariants and what gets smaller, for each loop in the order they are written. calls are the functions it calls. *)
type one = {name : string, params : term, asks : term, gives : term, result : term, loops : (term * term) list, calls : string list, body : term}

val stmt_ty = ``:stmt``
val note_ty = ``:exp list # exp option``

fun loops_in tm =
  if type_of tm = stmt_ty andalso same_const (#1 (strip_comb tm)) ``Loop`` then tm :: List.concat (map loops_in (#2 (strip_comb tm)))
  else if is_comb tm then loops_in (rator tm) @ loops_in (rand tm)
  else []

fun eval tm = rhs (concl (EVAL tm)) handle UNCHANGED => tm

datatype outcome = Proved of thm | Open of goal list

(* done has what is proved already: the names, the theorems that they are what their deals say, and the deals. *)
fun prove_one limit P done ({name, params, asks, gives, result, loops, calls, body} : one) =
  let
    val body = eval body
    val found = loops_in body
    val _ = length found = length loops orelse raise ERR "prove_one" ("the loops of " ^ name)
    val notes = ListPair.map (fn (l, (i, m)) => (l, pairSyntax.mk_pair (i, m))) (found, loops)
    val A = foldr (fn ((l, n), f) => mk_comb (combinSyntax.mk_update (l, n), f)) ``K ([], NONE) : stmt -> exp list # exp option`` notes
    val called = map (fn c => valOf (List.find (fn (n, _, _) => n = c) done)) calls
    val C = foldr (fn ((n, _, d), f) => mk_comb (combinSyntax.mk_update (stringSyntax.fromMLstring n, optionSyntax.mk_some d), f))
                  ``K NONE : string -> deal option`` called
    val names = eval ``MAP FST ^params``
    val changes = eval ``FILTER (\(x, k). MEM x ^names) (writes ^body)``
    val ends = List.all (fn (_, m) => optionSyntax.is_some m) loops andalso List.all (fn (_, _, d) => aconv (eval ``(^d).stops``) T) called
    val deal = ``<| params := ^params ; changes := ^changes ; asks := ^asks ; gives := ^gives ; result := ^result ; stops := ^(if ends then T else F) |>``
    val vars = map (fn n => mk_var (stringSyntax.fromHOLstring n, ``:value``)) (#1 (listSyntax.dest_list names))
    val goal = ([], ``shows ^A ^C ^deal ^body``)
    val start = SIMP_TAC base (shows_def :: MAP_EQ_CONS :: PULL_EXISTS :: FORALL_PROD :: combinTheory.APPLY_UPDATE_THM :: defs)
    val (rest, just) = Timeout.apply (Time.fromReal (Real.fromInt limit)) (start >> MAP_EVERY X_GEN_TAC vars >> rpt STEP) goal
  in
    if not (null rest) then Open rest
    else
      let
        val th = just []
        val here = ``ALOOKUP (^P).funcs ^(stringSyntax.fromMLstring name) = SOME (Fun (MAP (\(x, k). (x, Copy, k)) (^deal).params) ^body)``
        val others = prove (``!g d. ^C g = SOME d ==> meets ^P g d``,
                            rpt gen_tac >> simp [combinTheory.APPLY_UPDATE_THM, combinTheory.K_THM] >> rw [] >> simp (map #2 called))
                     handle HOL_ERR _ => raise ERR "prove_one" "the functions that are called"
      in Proved (MATCH_MP shows_is_enough (LIST_CONJ [others, ASSUME here, th])) end
  end

fun say s = print (s ^ "\n")

(* Goes through functions, each after those it calls. A line for each starts with proved or open. *)
fun prove_program limit (fs : one list) =
  let
    val P = mk_var ("P", ``:'w program``)
    fun go done [] = rev done
      | go done ((f as {name, calls, ...}) :: rest) =
          let
            val t = Timer.startRealTimer ()
            fun secs () = Int.toString (Real.round (Time.toReal (Timer.checkRealTimer t))) ^ " s"
            val missing = List.filter (fn c => not (List.exists (fn (n, _, _) => n = c) done)) calls
          in
            if not (null missing) then (say ("open " ^ name ^ " : it calls " ^ hd missing ^ ", which is not proved"); go done rest)
            else
              case SOME (prove_one limit P done f) handle Timeout.TIMEOUT _ => NONE of
                SOME (Proved th) =>
                  let val d = rand (concl th) val (ors, axs) = Tag.dest_tag (Thm.tag th)
                  in
                    if List.exists (fn x => x <> "DISK_THM") ors orelse not (null axs) then raise ERR "prove_program" "a theorem rests on more than HOL" else ();
                    say ("proved " ^ name ^ " : " ^ (if aconv (eval ``(^d).stops``) T then "it ends, " else "") ^ secs ());
                    go ((name, th, d) :: done) rest
                  end
              | SOME (Open goals) =>
                  (say ("open " ^ name ^ " : " ^ Int.toString (length goals) ^ " left, " ^ secs ());
                   app (fn (asl, w) => say ("  left: " ^ String.concatWith " /\\ " (map term_to_string (filter is_arith (rev asl))) ^ " ==> " ^ term_to_string w)) (List.take (goals, Int.min (3, length goals)));
                   go done rest)
              | NONE => (say ("open " ^ name ^ " : no proof found in " ^ secs ()); go done rest)
          end
  in go [] fs end
end
