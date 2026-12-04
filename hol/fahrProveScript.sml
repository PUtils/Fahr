(* What a function has to show, as a formula that is worked out from its statements, and the proof that showing it is enough.

   does tot P s c Q: run from s, c never does what the definition has no meaning for, and where it ends, Q holds. If tot is true, it also ends. An assertive
   stop is an end like any other. must works out a formula for that, with what is known about the local variables in a list. must_is_enough says that the formula
   is enough. *)
Theory fahrProve
Ancestors
  fahr fahrInt integer list rich_list alist pair arithmetic string option
Libs
  intLib

(* ---- Running to an end that is as wanted ---- *)

Definition good_def:
  good Q r <=> case r of Ended t sig => Q t sig | Stopped => T | Rejected => F | NoFuel => F
End

Theorem good_simps[simp]:
  (!Q t sig. good Q (Ended t sig) <=> Q t sig) /\ (!Q. good Q Stopped) /\ (!Q. ~good Q Rejected) /\ (!Q. ~good Q NoFuel)
Proof
  simp[good_def]
QED

Definition does_def:
  does tot P s c Q <=>
    if tot then ?n. good Q (run n Each P s c)
    else !n. run n Each P s c = NoFuel \/ good Q (run n Each P s c)
End

Theorem good_mono:
  !Q R r. good Q r /\ (!t sig. Q t sig ==> R t sig) ==> good R r
Proof
  rpt gen_tac >> Cases_on `r` >> simp[good_def]
QED

Theorem does_mono:
  !tot P s c Q R. does tot P s c Q /\ (!t sig. Q t sig ==> R t sig) ==> does tot P s c R
Proof
  rw[does_def] >> metis_tac[good_mono]
QED

(* With more fuel it is as good. *)
Theorem good_more:
  !n m h P s c Q. good Q (run n h P s c) /\ n <= m ==> good Q (run m h P s c)
Proof
  rpt strip_tac >> `run n h P s c <> NoFuel` by (strip_tac >> gvs[]) >>
  gvs[LESS_EQ_EXISTS] >> metis_tac[run_enough_fuel]
QED

(* What one step needs: the rest of it is run with one less fuel. *)
Theorem does_step:
  !tot P s c Q r.
    (!n. run (SUC n) Each P s c = r) /\ good Q r ==> does tot P s c Q
Proof
  rw[does_def] >- (qexists_tac `SUC 0` >> metis_tac[]) >> Cases_on `n` >> simp[run_def] >> metis_tac[]
QED

Theorem does_skip:
  !tot P s Q. Q s Next ==> does tot P s Skip Q
Proof
  rpt strip_tac >> irule does_step >> qexists_tac `Ended s Next` >> simp[run_def]
QED

Theorem does_seq:
  !tot P s a b Q.
    does tot P s a (\t sig. if sig = Next then does tot P t b Q else Q t sig) ==> does tot P s (Seq a b) Q
Proof
  rpt gen_tac >> Cases_on `tot` >> simp[does_def] >> strip_tac
  >- (Cases_on `run n Each P s a` >> fs[]
      >- (rename1 `run n Each P s a = Ended t sig` >> Cases_on `sig = Next` >> fs[]
          >- (rename1 `good Q (run m Each P t b)` >> qexists_tac `SUC (n + m)` >>
              `run (n + m) Each P s a = Ended t Next` by simp[run_enough_fuel] >>
              `good Q (run (n + m) Each P t b)` by (irule good_more >> qexists_tac `m` >> simp[]) >>
              fs[run_def, ends_def])
          >- (qexists_tac `SUC n` >> simp[run_def, ends_def]))
      >- (qexists_tac `SUC n` >> simp[run_def, ends_def]))
  >- (gen_tac >> Cases_on `n` >> simp[run_def] >> rename1 `run k Each P s a` >> first_x_assum (qspec_then `k` strip_assume_tac) >>
      Cases_on `run k Each P s a` >> fs[ends_def] >> IF_CASES_TAC >> fs[] >> metis_tac[])
QED

Theorem does_if:
  !tot P s c a b Q.
    (case bind (write Each s Truth c) truth of
       Done t w => does tot P (s with warnings := s.warnings + w) (if t then a else b) Q
     | Stop => T
     | Refuse => F) ==>
    does tot P s (If c a b) Q
Proof
  rpt strip_tac >> Cases_on `bind (write Each s Truth c) truth` >> gvs[]
  >- (Cases_on `tot` >> gvs[does_def]
      >- (rename1 `good Q (run k _ _ _ _)` >> qexists_tac `SUC k` >> simp[run_def, using_def] >> IF_CASES_TAC >> fs[])
      >- (gen_tac >> rename1 `run k _ _ _ _` >> Cases_on `k` >> simp[run_def, using_def] >> IF_CASES_TAC >> fs[]))
  >- (irule does_step >> qexists_tac `Stopped` >> simp[run_def, using_def])
QED

Theorem does_assign:
  !tot P s x k e Q.
    (case write Each s k e of
       Done v w => ~MEM (Local x) s.fixed /\ Q (set_name (Local x) v (s with warnings := s.warnings + w)) Next
     | Stop => T
     | Refuse => F) ==>
    does tot P s (Assign x k e) Q
Proof
  rpt strip_tac >> irule does_step >> qexists_tac `run (SUC 0) Each P s (Assign x k e)` >>
  Cases_on `write Each s k e` >> gvs[run_def, using_def, assign_def]
QED

Theorem does_store:
  !tot P s x k e Q.
    ALOOKUP s.vars x <> NONE /\
    (case write Each s k e of
       Done v w => ~MEM (Local x) s.fixed /\ Q (set_name (Local x) v (s with warnings := s.warnings + w)) Next
     | Stop => T
     | Refuse => F) ==>
    does tot P s (Store (Local x) [] k e) Q
Proof
  rpt strip_tac >> `s with warnings := s.warnings = s` by simp[state_component_equality] >> irule does_step >>
  Cases_on `ALOOKUP s.vars x` >> fs[] >> Cases_on `write Each s k e` >> fs[]
  >- (qexists_tac `Ended (set_name (Local x) a (s with warnings := n + s.warnings)) Next` >>
      simp[run_def, using_def, locate_def, store_def, lookup_def, replace_def, assign_def])
  >- (qexists_tac `Stopped` >> simp[run_def, using_def, locate_def])
QED

Theorem does_return:
  !tot P s k e Q.
    (case write Each s k e of
       Done v w => Q (s with warnings := s.warnings + w) (Returns (SOME v))
     | Stop => T
     | Refuse => F) ==>
    does tot P s (Return k e) Q
Proof
  rpt strip_tac >> irule does_step >> qexists_tac `run (SUC 0) Each P s (Return k e)` >>
  Cases_on `write Each s k e` >> gvs[run_def, using_def]
QED

Theorem does_leave:
  !tot P s Q.
    (Q s (Returns NONE) ==> does tot P s ReturnVoid Q) /\
    (!lab. Q s (Breaks lab) ==> does tot P s (Break lab) Q) /\
    (!lab. Q s (Continues lab) ==> does tot P s (Continue lab) Q)
Proof
  rpt strip_tac >> irule does_step >| [qexists_tac `Ended s (Returns NONE)`, qexists_tac `Ended s (Breaks lab)`, qexists_tac `Ended s (Continues lab)`] >>
  simp[run_def]
QED

(* One turn of a loop, and what comes after it. A turn that goes on ends in I, with the measure smaller if the loop has to end. *)
Definition turn_def:
  turn tot P name c step body (I : 'w state -> bool) (m : 'w state -> num) Q t <=>
    case bind (write Each t Truth c) truth of
      Done b w =>
        let u = t with warnings := t.warnings + w in
          if b then
            does tot P u body (\v sig.
              if turns name sig then does tot P v step (\x out. out = Next /\ I x /\ (tot ==> m x < m t))
              else Q v (if broken name sig then Next else sig))
          else Q u Next
    | Stop => T
    | Refuse => F
End

Theorem loop_runs[local]:
  !P name c step body I m Q.
    (!t. I t ==> turn F P name c step body I m Q t) ==>
    !n t. I t ==> run n Each P t (Loop name c step body) = NoFuel \/ good Q (run n Each P t (Loop name c step body))
Proof
  rpt gen_tac >> strip_tac >> Induct >- simp[run_def] >> rpt strip_tac >> simp[run_def] >>
  last_assum (drule_then mp_tac) >> rewrite_tac[turn_def] >>
  Cases_on `bind (write Each t Truth c) truth` >> simp[using_def] >> rename1 `_ = Done b w` >>
  qmatch_goalsub_abbrev_tac `run n Each P u body` >> Cases_on `b` >> simp[] >>
  simp[does_def] >> strip_tac >> first_x_assum (qspec_then `n` strip_assume_tac) >> simp[ends_def] >>
  Cases_on `run n Each P u body` >> fs[ends_def] >> rename1 `_ = Ended v sig` >> Cases_on `turns name sig` >> fs[] >>
  first_x_assum (qspec_then `n` strip_assume_tac) >> simp[ends_def] >>
  Cases_on `run n Each P v step` >> fs[ends_def]
QED

Theorem loop_ends[local]:
  !P name c step body I m Q.
    (!t. I t ==> turn T P name c step body I m Q t) ==>
    !k t. I t /\ m t = k ==> ?n. good Q (run n Each P t (Loop name c step body))
Proof
  rpt gen_tac >> strip_tac >> completeInduct_on `k` >> rpt strip_tac >>
  last_assum (drule_then mp_tac) >> rewrite_tac[turn_def] >>
  Cases_on `bind (write Each t Truth c) truth` >> simp[]
  >- (rename1 `_ = Done b w` >> qmatch_goalsub_abbrev_tac `does T P u body` >> Cases_on `b` >> simp[]
      >- (simp[does_def] >> strip_tac >> rename1 `good _ (run i Each P u body)` >> Cases_on `run i Each P u body` >> fs[]
          >- (rename1 `_ = Ended v sig` >> Cases_on `turns name sig` >> fs[]
              >- (rename1 `good _ (run j Each P v step)` >> Cases_on `run j Each P v step` >> fs[]
                  >- (rename1 `_ = Ended x out` >> `m x < k` by simp[] >> first_x_assum drule >> disch_then (qspec_then `x` mp_tac) >> simp[] >>
                      strip_tac >> rename1 `good Q (run l Each P x _)` >> qexists_tac `SUC (i + j + l)` >>
                      `run (i + (j + l)) Each P u body = Ended v sig` by simp[run_enough_fuel] >>
                      `run (j + (i + l)) Each P v step = Ended x Next` by simp[run_enough_fuel] >>
                      `good Q (run (i + j + l) Each P x (Loop name c step body))` by (irule good_more >> qexists_tac `l` >> simp[]) >>
                      fs[run_def, using_def, ends_def])
                  >- (qexists_tac `SUC (i + j)` >> `run (i + j) Each P u body = Ended v sig` by simp[run_enough_fuel] >>
                      `run (j + i) Each P v step = Stopped` by simp[run_enough_fuel] >> fs[run_def, using_def, ends_def]))
              >- (qexists_tac `SUC i` >> simp[run_def, using_def, ends_def]))
          >- (qexists_tac `SUC i` >> simp[run_def, using_def, ends_def]))
      >- (strip_tac >> qexists_tac `SUC 0` >> simp[run_def, using_def]))
  >- (qexists_tac `SUC 0` >> simp[run_def, using_def])
QED

Theorem does_loop:
  !tot P s name c step body I m Q.
    I s /\ (!t. I t ==> turn tot P name c step body I m Q t) ==> does tot P s (Loop name c step body) Q
Proof
  rpt strip_tac >> Cases_on `tot` >> simp[does_def] >> metis_tac[loop_runs, loop_ends]
QED

(* ---- What is known about the variables ---- *)

(* The list l is right about the variables of s that are in it, and none of them is only lent to read. *)
Definition knows_def:
  knows l s <=> (!x v. ALOOKUP l x = SOME v ==> ALOOKUP s.vars x = SOME v) /\ (!x. ~MEM (Local x) s.fixed)
End

(* A state with nothing but these variables, for working an expression out. *)
Definition only_def:
  only l : unit state = <| vars := l ; globals := [] ; fixed := [] ; warnings := 0 ; world := () |>
End

Theorem only_vars[simp]:
  (only l).vars = l /\ (only l).globals = []
Proof
  simp[only_def]
QED

(* Where it is not refused, the second one is the same. *)
Definition agrees_def:
  agrees r q <=> (r <> Refuse ==> q = r)
End

Theorem agrees_bind[local]:
  !r q f g. agrees r q /\ (!v. agrees (f v) (g v)) ==> agrees (bind r f) (bind q g)
Proof
  rpt gen_tac >> simp[agrees_def] >> strip_tac >> Cases_on `r` >> fs[bind_def] >> rename1 `Done a w` >>
  first_x_assum (qspec_then `a` mp_tac) >> Cases_on `f a` >> simp[]
QED

Theorem agrees_refl[local,simp]:
  !r. agrees r r
Proof
  simp[agrees_def]
QED

(* What an expression gives with the variables in the list, it gives in every state that the list is right about. *)
Theorem eval_agrees:
  !e h s t d. (!x v. ALOOKUP (s:unit state).vars x = SOME v ==> ALOOKUP t.vars x = SOME v) /\ s.globals = [] ==>
    agrees (eval h s d e) (eval h t d e)
Proof
  Induct >> rpt strip_tac >> fs[eval_def]
  >- (rename1 `lookup _ n` >> Cases_on `n` >> simp[lookup_def] >> CASE_TAC >> res_tac >> simp[agrees_def])
  >> rpt (irule agrees_bind >> conj_tac >> rpt gen_tac >> BETA_TAC) >> rw[] >> metis_tac[agrees_refl]
QED

(* ---- The formula ---- *)

(* What e gives as type k with these variables, handed on to f. *)
Definition on_def:
  on l k e f <=> case write Each (only l) k e of Done v w => f v | Stop => T | Refuse => F
End

(* A clause of a contract holds: it is worked out as any condition, and gives true. *)
Definition holds_def:
  holds l e <=> case write Each (only l) Truth e of Done v w => v = Bool T | _ => F
End

(* What is after decreases, as a number. *)
Definition amount_def:
  amount l e = case write Each (only l) (Int plain) e of Done (Num i) w => SOME i | _ => NONE
End

(* The variables that a statement writes, each with its type. *)
Definition writes_def:
  (writes (Assign x k e) = [(x, k)]) /\
  (writes (Store n p k e) = case n of Local x => [(x, k)] | Global g => []) /\
  (writes (Seq a b) = writes a ++ writes b) /\
  (writes (If c a b) = writes a ++ writes b) /\
  (writes (Loop name c step body) = writes step ++ writes body) /\
  (writes (Call dst f args) = case dst of SOME (x, k) => [(x, k)] | NONE => []) /\
  (writes _ = [])
End

(* The list with other values for the variables that w has. *)
Definition changed_def:
  (changed w f [] = []) /\
  (changed w f ((x, v)::l) = (x, case ALOOKUP w x of SOME k => f x | NONE => v)::changed w f l)
End

Definition typed_def:
  (typed w f [] <=> T) /\
  (typed w f ((x, v)::l) <=> (case ALOOKUP w x of SOME k => has k (f x) | NONE => T) /\ typed w f l)
End

Definition value_in_def:
  value_in l x = case ALOOKUP l x of SOME v => v | NONE => Undefined
End

(* l2 has all of l's variables, with those that w has still of their types and the others as they were. *)
Definition goes_on_def:
  (goes_on w l2 [] <=> T) /\
  (goes_on w l2 ((x, v)::l) <=>
     (case ALOOKUP l2 x of
        SOME u => (case ALOOKUP w x of SOME k => has k u | NONE => u = v)
      | NONE => F) /\ goes_on w l2 l)
End

Definition smaller_def:
  smaller m l2 l1 <=>
    case m of
      NONE => F
    | SOME e =>
        case (amount l2 e, amount l1 e) of
          (SOME j, SOME i) => 0 <= j /\ j < i
        | _ => F
End

(* What is known about a function that is called: its parameters, all copies, the ones it writes, what it requires and ensures, its type, and whether it is shown to end. *)
Datatype:
  deal = <| params : (string # kind) list ; changes : (string # kind) list ; asks : exp list ; gives : exp list ; result : kind option ; stops : bool |>
End

Definition given_def:
  (given l [] args f <=> args = [] /\ f []) /\
  (given l ((x, k)::ps) args f <=>
     case args of
       Value e::rest => on l k e (\v. has k v /\ given l ps rest (\vs. f ((x, v)::vs)))
     | _ => F)
End

(* A call is over, and gave v. *)
Definition into_def:
  into l dst v f <=>
    case dst of
      NONE => f l
    | SOME (x, k) =>
        case v of
          NONE => F
        | SOME r =>
            case k of
              Int d => (case put d r of Done u w => f (set_key x u l) | Stop => T | Refuse => F)
            | _ => has k r /\ f (set_key x r l)
End

Definition after_call_def:
  after_call c m l dst f <=>
    !g r. typed c.changes g m /\
      (case c.result of
         NONE => EVERY (holds (changed c.changes g m)) c.gives ==> into l dst NONE f
       | SOME k => has k r /\ EVERY (holds (("ret", r)::changed c.changes g m)) c.gives ==> into l dst (SOME r) f)
End

(* What has to be shown so that a statement, with the variables in l, ends as Q says. A gives each loop its invariants and what gets smaller, and C each function what is
   known about it. *)
Definition must_def:
  (must A C tot l Skip Q <=> Q l Next) /\
  (must A C tot l (Assign x k e) Q <=> on l k e (\v. Q (set_key x v l) Next)) /\
  (must A C tot l (Store n p k e) Q <=>
     case (n, p) of
       (Local x, []) => ALOOKUP l x <> NONE /\ on l k e (\v. Q (set_key x v l) Next)
     | _ => F) /\
  (must A C tot l (Seq a b) Q <=> must A C tot l a (\l2 sig. if sig = Next then must A C tot l2 b Q else Q l2 sig)) /\
  (must A C tot l (If c a b) Q <=> on l Truth c (\v. case v of Bool T => must A C tot l a Q | Bool F => must A C tot l b Q | _ => F)) /\
  (must A C tot l (Loop name c step body) Q <=>
     let an = A (Loop name c step body) ; w = writes step ++ writes body in
       goes_on w l l /\ EVERY (holds (changed w (value_in l) l)) (FST an) /\
       !f. typed w f l /\ EVERY (holds (changed w f l)) (FST an) ==>
         let l1 = changed w f l in
           on l1 Truth c (\v.
             case v of
               Bool T =>
                 must A C tot l1 body (\l2 sig.
                   if turns name sig then
                     must A C tot l2 step (\l3 out.
                       out = Next /\ goes_on w l3 l /\ EVERY (holds (changed w (value_in l3) l)) (FST an) /\
                       (tot ==> smaller (SND an) (changed w (value_in l3) l) l1))
                   else Q l2 (if broken name sig then Next else sig))
             | Bool F => Q l1 Next
             | _ => F)) /\
  (must A C tot l (Break lab) Q <=> Q l (Breaks lab)) /\
  (must A C tot l (Continue lab) Q <=> Q l (Continues lab)) /\
  (must A C tot l (Return k e) Q <=> on l k e (\v. Q l (Returns (SOME v)))) /\
  (must A C tot l ReturnVoid Q <=> Q l (Returns NONE)) /\
  (must A C tot l (Call dst f args) Q <=>
     case C f of
       NONE => F
     | SOME c =>
         (tot ==> c.stops) /\
         given l c.params args (\m. EVERY (holds m) c.asks /\ after_call c m l dst (\l2. Q l2 Next)))
End

(* How a function may end: with a value of its type that its ensures hold for. *)
Definition kept_def:
  kept c m l2 sig <=>
    goes_on c.changes l2 m /\
    case c.result of
      NONE => (sig = Next \/ sig = Returns NONE) /\ EVERY (holds (changed c.changes (value_in l2) m)) c.gives
    | SOME k => ?v. sig = Returns (SOME v) /\ has k v /\ EVERY (holds (("ret", v)::changed c.changes (value_in l2) m)) c.gives
End

(* Function f of P is what c says. *)
Definition meets_def:
  meets P f c <=>
    ?body. ALOOKUP P.funcs f = SOME (Fun (MAP (\(x, k). (x, Copy, k)) c.params) body) /\
      !m s. MAP FST m = MAP FST c.params /\ EVERY2 (\(x, k) (y, v). has k v) c.params m /\ EVERY (holds m) c.asks /\ s.vars = m /\ (!x. ~MEM (Local x) s.fixed) ==>
        does c.stops P s body (\t sig. ?l2. knows l2 t /\ kept c m l2 sig)
End

(* ---- It is enough ---- *)

Theorem knows_write[local]:
  !l s k e. knows l s ==> agrees (write Each (only l) k e) (write Each s k e)
Proof
  rpt strip_tac >> fs[knows_def] >>
  `!d. agrees (eval Each (only l) d e) (eval Each s d e)` by (gen_tac >> irule eval_agrees >> simp[]) >>
  Cases_on `k` >> simp[write_def] >> irule agrees_bind >> simp[]
QED

Theorem knows_set[local]:
  !l s x v n. knows l s ==> knows (set_key x v l) (set_name (Local x) v (s with warnings := n))
Proof
  rw[knows_def, set_name_def, alookup_set_key] >> rw[] >> fs[]
QED

Theorem knows_warnings[simp]:
  !l s n. knows l (s with warnings := n) <=> knows l s
Proof
  simp[knows_def]
QED

Theorem changed_lookup[local]:
  !l w f x. ALOOKUP (changed w f l) x =
    case ALOOKUP l x of NONE => NONE | SOME v => SOME (case ALOOKUP w x of SOME k => f x | NONE => v)
Proof
  Induct >- simp[changed_def] >> Cases >> rw[changed_def] >> fs[]
QED

Theorem goes_on_lookup[local]:
  !l w l2 x v. goes_on w l2 l /\ ALOOKUP l x = SOME v ==>
    ?u. ALOOKUP l2 x = SOME u /\ (case ALOOKUP w x of SOME k => has k u | NONE => u = v)
Proof
  Induct >- simp[] >> Cases >> rename1 `(y, u)::l` >> rpt gen_tac >> simp[goes_on_def] >> strip_tac >>
  Cases_on `ALOOKUP l2 y` >> fs[] >> Cases_on `y = x` >> fs[]
QED

(* The list that a turn ends with is right, so the one it started from is, with the new values. *)
Theorem goes_on_knows:
  !l w l2 s. goes_on w l2 l /\ knows l2 s ==> knows (changed w (value_in l2) l) s
Proof
  rw[knows_def, changed_lookup] >> gvs[AllCaseEqs()] >> drule_all goes_on_lookup >> strip_tac >> gvs[] >>
  Cases_on `ALOOKUP w x` >> gvs[value_in_def]
QED

Theorem goes_on_typed:
  !l w l2. goes_on w l2 l ==> typed w (value_in l2) l
Proof
  Induct >- simp[typed_def] >> Cases >> rename1 `(y, u)::l` >> rpt gen_tac >> simp[goes_on_def, typed_def] >> strip_tac >>
  Cases_on `ALOOKUP l2 y` >> fs[] >> Cases_on `ALOOKUP w y` >> fs[value_in_def]
QED

Theorem on_write[local]:
  !l s. knows l s ==> !k e f. on l k e f ==>
    (case write Each s k e of Done v w => f v | Stop => T | Refuse => F)
Proof
  rpt strip_tac >> drule_then (qspecl_then [`k`, `e`] mp_tac) knows_write >> fs[on_def, agrees_def] >>
  Cases_on `write Each (only l) k e` >> fs[]
QED

(* The measure of a loop in a state: what is after decreases, with the variables that l has. *)
Definition height_def:
  height an (t : 'w state) =
    case an of
      NONE => 0
    | SOME e => (case write Each t (Int plain) e of Done (Num i) w => integer$Num i | _ => 0n)
End

Theorem height_amount[local]:
  !l t e i. knows l t /\ amount l e = SOME i ==> height (SOME e) t = integer$Num i
Proof
  rpt strip_tac >> drule_then (qspecl_then [`Int plain`, `e`] mp_tac) knows_write >> fs[amount_def, height_def, agrees_def] >>
  gvs[AllCaseEqs()]
QED

Theorem smaller_height[local]:
  !an l2 l1 x t. smaller an l2 l1 /\ knows l2 x /\ knows l1 t ==> height an x < height an t
Proof
  rpt strip_tac >> fs[smaller_def] >> Cases_on `an` >> fs[] >> rename1 `amount _ e` >> Cases_on `amount l2 e` >> fs[] >>
  Cases_on `amount l1 e` >> fs[] >> imp_res_tac height_amount >> simp[] >> intLib.ARITH_TAC
QED

(* ---- Calls ---- *)

Theorem given_enter[local]:
  !ps l s args f. given l ps args f /\ knows l s ==>
    (case enter Each s (MAP (\(x, k). (x, Copy, k)) ps) args of
       Done (m, ls) w => ls = [] /\ MAP FST m = MAP FST ps /\ EVERY2 (\(x, k) (y, v). has k v) ps m /\ f m
     | Stop => T
     | Refuse => F)
Proof
  Induct_on `ps` >- simp[given_def, enter_def] >> simp[FORALL_PROD] >> rpt strip_tac >> rename1 `given l ((x, k)::ps) args f` >>
  fs[given_def] >> Cases_on `args` >> fs[] >> Cases_on `h` >> fs[] >> rename1 `Value e::rest` >>
  drule_then drule on_write >> simp[enter_def, give_def] >> Cases_on `write Each s k e` >> simp[bind_def] >> strip_tac >>
  first_x_assum drule_all >> Cases_on `enter Each s (MAP (\(x, k). (x, Copy, k)) ps) rest` >> simp[bind_def] >>
  rename1 `_ = Done r w` >> Cases_on `r` >> simp[]
QED

(* No parameter that is a copy makes anything only readable. *)
Theorem fixes_copy[local]:
  !ps old. (!x. ~MEM (Local x) old) ==> !x. ~MEM (Local x) (fixes (MAP (\(x, k). (x, Copy, k)) ps) [] old)
Proof
  rpt gen_tac >> strip_tac >> gen_tac >> Induct_on `ps` >> fs[fixes_def, MEM_FILTER, is_global_def, FORALL_PROD]
QED

(* What is shown to end well also goes well with any fuel. *)
Theorem does_weaken:
  !P s c Q b. does b P s c Q ==> does F P s c Q
Proof
  rpt gen_tac >> Cases_on `b` >> simp[does_def] >> disch_then (qx_choose_then `i` assume_tac) >> qx_gen_tac `j` >>
  Cases_on `run j Each P s c = NoFuel` >> simp[] >> `run i Each P s c <> NoFuel` by (strip_tac >> fs[]) >>
  `run j Each P s c = run i Each P s c` by metis_tac[run_one_end] >> simp[]
QED

Theorem back_nothing[local,simp]:
  !s u. back [] s u = s with <| globals := u.globals ; warnings := u.warnings ; world := u.world |>
Proof
  simp[back_def, return_def]
QED

Theorem knows_rest[local,simp]:
  !l s g w x. knows l (s with <| globals := g ; warnings := w ; world := x |>) <=> knows l s
Proof
  simp[knows_def]
QED

Theorem knows_assign[local]:
  !l s x v. knows l s ==> ?t. assign (Local x) v s = Ended t Next /\ knows (set_key x v l) t
Proof
  rw[knows_def, assign_def, set_name_def, alookup_set_key] >> rw[] >> fs[]
QED

Theorem into_deliver[local]:
  !l dst v R s. into l dst v R /\ knows l s ==> good (\u out. out = Next /\ ?l3. knows l3 u /\ R l3) (deliver dst v s)
Proof
  rpt strip_tac >> Cases_on `dst` >> fs[into_def, deliver_def]
  >- metis_tac[]
  >> PairCases_on `x` >> fs[] >> Cases_on `v` >> fs[] >> rename1 `set_key _ r l` >> Cases_on `x1` >> fs[]
  >- (rename1 `put d r` >> Cases_on `put d r` >> fs[using_def] >> rename1 `_ = Done a w` >>
      `knows l (s with warnings := w + s.warnings)` by simp[] >> drule_then (qspecl_then [`x0`, `a`] strip_assume_tac) knows_assign >> fs[] >> metis_tac[])
  >> drule_then (qspecl_then [`x0`, `r`] strip_assume_tac) knows_assign >> simp[] >> metis_tac[]
QED

(* How a call goes on once its function has ended. *)
Theorem call_ends[local]:
  !c m l dst R s t l2 sig. kept c m l2 sig /\ after_call c m l dst R /\ knows l s ==>
    good (\u out. out = Next /\ ?l3. knows l3 u /\ R l3)
      (case sig of Returns v => deliver dst v (back [] s t) | Next => deliver dst NONE (back [] s t) | _ => Rejected)
Proof
  rpt strip_tac >> fs[kept_def] >> imp_res_tac goes_on_typed >> fs[after_call_def] >> Cases_on `c.result` >> fs[] >>
  first_x_assum (qspec_then `value_in l2` mp_tac) >> simp[] >> strip_tac >> res_tac >>
  simp[] >> irule into_deliver >> simp[] >> metis_tac[]
QED

Theorem begin_vars[local,simp]:
  !ps m ls s. (begin ps m ls s).vars = m
Proof
  simp[begin_def]
QED

Theorem begin_fixed[local]:
  !ps m s. (!x. ~MEM (Local x) s.fixed) ==> !x. ~MEM (Local x) (begin (MAP (\(x, k). (x, Copy, k)) ps) m [] s).fixed
Proof
  simp[begin_def] >> metis_tac[fixes_copy]
QED

(* What the function's end makes of the call. *)
Theorem call_step[local]:
  !P f ps body s args q w n c l dst R.
    ALOOKUP P.funcs f = SOME (Fun ps body) /\ enter Each s ps args = Done (q, []) w /\ after_call c q l dst R /\ knows l s /\
    good (\t sig. ?l2. knows l2 t /\ kept c q l2 sig) (run n Each P (begin ps q [] (s with warnings := s.warnings + w)) body) ==>
    good (\u out. out = Next /\ ?l3. knows l3 u /\ R l3) (run (SUC n) Each P s (Call dst f args))
Proof
  rpt strip_tac >> simp[run_def, using_def, clash_def] >>
  `s with warnings := w + s.warnings = s with warnings := s.warnings + w` by simp[] >> fs[] >>
  qabbrev_tac `r = run n Each P (begin ps q [] (s with warnings := w + s.warnings)) body` >> Cases_on `r` >> fs[ends_def] >>
  rename1 `Ended t sig` >> qspecl_then [`c`, `q`, `l`, `dst`, `R`, `s with warnings := w + s.warnings`, `t`, `l2`, `sig`] mp_tac call_ends >> simp[]
QED

Theorem does_call:
  !tot P f c l s dst args R.
    meets P f c /\ knows l s /\ (tot ==> c.stops) /\ given l c.params args (\m. EVERY (holds m) c.asks /\ after_call c m l dst R) ==>
    does tot P s (Call dst f args) (\u out. out = Next /\ ?l3. knows l3 u /\ R l3)
Proof
  rpt strip_tac >> fs[meets_def] >> drule_all given_enter >>
  Cases_on `enter Each s (MAP (\(x, k). (x, Copy, k)) c.params) args` >> simp[]
  >- (rename1 `_ = Done q w` >> PairCases_on `q` >> simp[] >> strip_tac >> gvs[] >>
      qabbrev_tac `b0 = begin (MAP (\(x, k). (x, Copy, k)) c.params) q0 [] (s with warnings := s.warnings + w)` >>
      `b0.vars = q0` by simp[Abbr `b0`] >>
      `!x. ~MEM (Local x) b0.fixed` by (simp[Abbr `b0`] >> irule begin_fixed >> fs[knows_def]) >>
      `does c.stops P b0 body (\t sig. ?l2. knows l2 t /\ kept c q0 l2 sig)` by (first_x_assum (qspec_then `b0` mp_tac) >> simp[]) >>
      `!n. good (\t sig. ?l2. knows l2 t /\ kept c q0 l2 sig) (run n Each P b0 body) ==>
           good (\u out. out = Next /\ ?l3. knows l3 u /\ R l3) (run (SUC n) Each P s (Call dst f args))` by
        (rpt strip_tac >> qspecl_then [`P`, `f`, `MAP (\(x, k). (x, Copy, k)) c.params`, `body`, `s`, `args`, `q0`, `w`, `n`, `c`, `l`, `dst`, `R`] mp_tac call_step >> simp[]) >>
      Cases_on `tot`
      >- (fs[does_def] >> metis_tac[])
      >> drule does_weaken >> simp[does_def] >> strip_tac >> Cases >- simp[run_def] >> rename1 `SUC i` >>
      first_x_assum (qspec_then `i` strip_assume_tac) >- (disj1_tac >> fs[run_def, using_def, clash_def, ends_def, Abbr `b0`]) >> metis_tac[])
  >> irule does_step >> qexists_tac `Stopped` >> simp[run_def, using_def]
QED

(* ---- The formula is enough ---- *)

Theorem must_loop[local]:
  !A C tot P name c step body l Q s.
    (!l Q s. must A C tot l step Q /\ knows l s ==> does tot P s step (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (!l Q s. must A C tot l body Q /\ knows l s ==> does tot P s body (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    must A C tot l (Loop name c step body) Q /\ knows l s ==>
    does tot P s (Loop name c step body) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rpt strip_tac >> fs[must_def] >> qabbrev_tac `an = A (Loop name c step body)` >> qabbrev_tac `w = writes step ++ writes body` >>
  irule does_loop >>
  qexistsl_tac [`\t. ?f. typed w f l /\ EVERY (holds (changed w f l)) (FST an) /\ knows (changed w f l) t`, `height (SND an)`] >>
  conj_tac
  >- (simp[] >> qexists_tac `value_in l` >> simp[] >> metis_tac[goes_on_typed, goes_on_knows])
  >> simp[PULL_EXISTS] >> rpt strip_tac >> first_x_assum (qspec_then `f` mp_tac) >> simp[] >> strip_tac >>
  drule_then drule on_write >> simp[turn_def] >> Cases_on `write Each t Truth c` >> simp[bind_def] >>
  rename1 `_ = Done v k` >> Cases_on `v` >> simp[] >> rename1 `Bool b` >> Cases_on `b` >> simp[truth_def, bind_def]
  >- (strip_tac >> qabbrev_tac `u = t with warnings := k + t.warnings` >> `knows (changed w f l) u` by simp[Abbr `u`] >>
      qpat_x_assum `!l Q s. must A C tot l body Q /\ _ ==> _` drule_all >> strip_tac >> drule_then irule does_mono >>
      simp[] >> rpt strip_tac >> rename1 `knows l2 v` >> rename1 `turns name sig` >> Cases_on `turns name sig` >> fs[]
      >- (qpat_x_assum `!l Q s. must A C tot l step Q /\ _ ==> _` drule_all >> strip_tac >> drule_then irule does_mono >>
          simp[] >> rpt strip_tac >> fs[]
          >- (rename1 `knows l3 x` >> qexists_tac `value_in l3` >> metis_tac[goes_on_typed, goes_on_knows])
          >> metis_tac[goes_on_knows, smaller_height])
      >> metis_tac[])
  >> strip_tac >> qexists_tac `changed w f l` >> simp[]
QED

Theorem must_assign[local]:
  !A C tot P x k e l Q s. must A C tot l (Assign x k e) Q /\ knows l s ==> does tot P s (Assign x k e) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rw[must_def] >> irule does_assign >> drule_then drule on_write >> Cases_on `write Each s k e` >> simp[] >> strip_tac >> rename1 `Done v w` >>
  `~MEM (Local x) s.fixed` by fs[knows_def] >> simp[] >> qexists_tac `set_key x v l` >> simp[] >>
  drule_then (qspecl_then [`x`, `v`, `w + s.warnings`] mp_tac) knows_set >> simp[]
QED

Theorem must_store[local]:
  !A C tot P n p k e l Q s. must A C tot l (Store n p k e) Q /\ knows l s ==> does tot P s (Store n p k e) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rpt strip_tac >> Cases_on `n` >> Cases_on `p` >> fs[must_def] >> rename1 `Local x` >> irule does_store >>
  drule_then drule on_write >> Cases_on `write Each s k e` >> simp[]
  >- (strip_tac >> rename1 `Done v w` >> `~MEM (Local x) s.fixed` by fs[knows_def] >>
      `ALOOKUP s.vars x <> NONE` by (Cases_on `ALOOKUP l x` >> fs[knows_def] >> res_tac >> simp[]) >> simp[] >>
      qexists_tac `set_key x v l` >> simp[] >> drule_then (qspecl_then [`x`, `v`, `w + s.warnings`] mp_tac) knows_set >> simp[])
  >> Cases_on `ALOOKUP l x` >> fs[knows_def] >> res_tac >> simp[]
QED

Theorem must_return[local]:
  !A C tot P k e l Q s. must A C tot l (Return k e) Q /\ knows l s ==> does tot P s (Return k e) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rw[must_def] >> irule does_return >> drule_then drule on_write >> Cases_on `write Each s k e` >> simp[] >> strip_tac >> qexists_tac `l` >> simp[]
QED

Theorem must_if[local]:
  !A C tot P c a b l Q s.
    (!l Q s. must A C tot l a Q /\ knows l s ==> does tot P s a (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (!l Q s. must A C tot l b Q /\ knows l s ==> does tot P s b (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    must A C tot l (If c a b) Q /\ knows l s ==>
    does tot P s (If c a b) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rw[must_def] >> irule does_if >> drule_then drule on_write >> Cases_on `write Each s Truth c` >> simp[bind_def] >>
  rename1 `_ = Done v k` >> Cases_on `v` >> simp[truth_def] >> rename1 `Bool t` >> Cases_on `t` >> simp[truth_def, bind_def] >>
  metis_tac[knows_warnings]
QED

Theorem must_seq[local]:
  !A C tot P a b l Q s.
    (!l Q s. must A C tot l a Q /\ knows l s ==> does tot P s a (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (!l Q s. must A C tot l b Q /\ knows l s ==> does tot P s b (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    must A C tot l (Seq a b) Q /\ knows l s ==>
    does tot P s (Seq a b) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rw[must_def] >> irule does_seq >> qpat_x_assum `!l Q s. must A C tot l a Q /\ _ ==> _` drule_all >> strip_tac >>
  drule_then irule does_mono >> simp[] >> rpt strip_tac >> rename1 `sig = Next` >> Cases_on `sig = Next` >> fs[] >> metis_tac[]
QED

Theorem must_leave[local]:
  !A C tot P l Q s. knows l s ==>
    (must A C tot l ReturnVoid Q ==> does tot P s ReturnVoid (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (!lab. must A C tot l (Break lab) Q ==> does tot P s (Break lab) (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (!lab. must A C tot l (Continue lab) Q ==> does tot P s (Continue lab) (\t sig. ?l2. knows l2 t /\ Q l2 sig)) /\
    (must A C tot l Skip Q ==> does tot P s Skip (\t sig. ?l2. knows l2 t /\ Q l2 sig))
Proof
  simp[must_def] >> rpt strip_tac >>
  (qspecl_then [`tot`, `P`, `s`, `\t sig. ?l2. knows l2 t /\ Q l2 sig`] strip_assume_tac does_leave ORELSE all_tac) >>
  qspecl_then [`tot`, `P`, `s`, `\t sig. ?l2. knows l2 t /\ Q l2 sig`] assume_tac does_skip >> fs[] >> metis_tac[]
QED

Theorem must_call[local]:
  !A C tot P dst f args l Q s.
    (!f d. C f = SOME d ==> meets P f d) /\ must A C tot l (Call dst f args) Q /\ knows l s ==>
    does tot P s (Call dst f args) (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  rw[must_def] >> Cases_on `C f` >> fs[] >> first_x_assum drule >> strip_tac >> drule_all does_call >> strip_tac >>
  drule_then irule does_mono >> simp[] >> metis_tac[]
QED

Theorem must_is_enough:
  !c A C tot l Q s P.
    (!f d. C f = SOME d ==> meets P f d) /\ must A C tot l c Q /\ knows l s ==>
    does tot P s c (\t sig. ?l2. knows l2 t /\ Q l2 sig)
Proof
  Induct_on `c` >> rpt strip_tac
  >- metis_tac[must_leave]
  >- metis_tac[must_assign]
  >- metis_tac[must_store]
  >- (irule must_seq >> metis_tac[])
  >- (irule must_if >> metis_tac[])
  >- (irule must_loop >> metis_tac[])
  >- metis_tac[must_leave]
  >- metis_tac[must_leave]
  >- metis_tac[must_return]
  >- metis_tac[must_leave]
  >- (irule must_call >> metis_tac[])
QED

(* What a function has to show to be what c says. *)
Definition shows_def:
  shows A C c body <=>
    !m. MAP FST m = MAP FST c.params /\ EVERY2 (\(x, k) (y, v). has k v) c.params m /\ EVERY (holds m) c.asks ==>
      must A C c.stops m body (kept c m)
End

Theorem shows_is_enough:
  !A C c body P f.
    (!g d. C g = SOME d ==> meets P g d) /\ ALOOKUP P.funcs f = SOME (Fun (MAP (\(x, k). (x, Copy, k)) c.params) body) /\ shows A C c body ==>
    meets P f c
Proof
  rpt strip_tac >> simp[meets_def] >> rpt strip_tac >> fs[shows_def] >> qpat_x_assum `!m. _` (qspec_then `s.vars` mp_tac) >> simp[] >> strip_tac >>
  irule must_is_enough >> qexistsl_tac [`A`, `C`, `s.vars`] >> simp[knows_def] >> metis_tac[]
QED
