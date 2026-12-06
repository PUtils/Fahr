(* Running nanoFahr's machine on sums instead of words.

   An abstract state has a sum, or nothing known, for each register, and sums for some words of the function's frame, which are addressed
   from the atom that is the stack's top when the function was entered. Running straight-line code on it gives an abstract state that the
   machine's real state matches, for some values of the new atoms. *)
Theory fahrMach
Ancestors
  fahrSym machine integer_word words integer list rich_list alist combin
Libs
  wordsLib intLib blastLib

(* ---- What is known ---- *)

Datatype: ctx = <| tbl : (num # op # lin list) list ; rng : (num # int # int) list ; lits : (lit # bool) list ; next : num |>
End

Definition ctx_ok_def:
  ctx_ok r c <=> tbl_ok r c.tbl /\ rng_ok r c.rng /\ lits_ok r c.lits
End

(* Every atom a sum has is below n. *)
Definition below_def:
  below n ((ts, k):lin) <=> EVERY (\(a, j). a < n) ts
End

Definition lit_below_def:
  (lit_below n (LLe x) <=> below n x) /\ (lit_below n (LEq x) <=> below n x)
End

Definition ctx_wf_def:
  ctx_wf c <=>
    EVERY (\(a, q, xs). a < c.next /\ EVERY (below c.next) xs) c.tbl /\ EVERY (\(a, lo, hi). a < c.next) c.rng /\
    EVERY (\(l, b). lit_below c.next l) c.lits
End

Definition same_below_def:
  same_below n (r:num -> int) r' <=> !a. a < n ==> r' a = r a
End

(* What is known in c' about r' is all that was known in c about r, and more. *)
Definition ext_def:
  ext r c r' c' <=> same_below c.next r r' /\ c.next <= c'.next /\ ctx_ok r' c' /\ ctx_wf c'
End

Theorem tval_same:
  !ts n r r'. same_below n r r' /\ EVERY (\(a, j). a < n) ts ==> tval r' ts = tval r ts
Proof
  Induct >> simp[tval_def] >> rpt gen_tac >> PairCases_on `h` >> rw[tval_def, same_below_def] >> metis_tac[same_below_def]
QED

Theorem lval_same:
  !x n r r'. same_below n r r' /\ below n x ==> lval r' x = lval r x
Proof
  rpt gen_tac >> PairCases_on `x` >> rw[lval_def, below_def] >> metis_tac[tval_same]
QED

Theorem below_mono:
  !x n m. below n x /\ n <= m ==> below m x
Proof
  rpt gen_tac >> PairCases_on `x` >> rw[below_def, EVERY_MEM] >> res_tac >> Cases_on `e` >> fs[]
QED

Theorem same_below_trans:
  !n m r r' r''. same_below n r r' /\ same_below m r' r'' /\ n <= m ==> same_below n r r''
Proof
  rw[same_below_def]
QED

Theorem ext_trans:
  !r c r' c' r'' c''. ext r c r' c' /\ ext r' c' r'' c'' ==> ext r c r'' c''
Proof
  rw[ext_def] >> metis_tac[same_below_trans]
QED

Theorem ext_refl:
  !r c. ctx_ok r c /\ ctx_wf c ==> ext r c r c
Proof
  rw[ext_def, same_below_def]
QED

Theorem ctx_ok_same:
  !c r r'. ctx_ok r c /\ ctx_wf c /\ same_below c.next r r' ==> ctx_ok r' c
Proof
  rw[ctx_ok_def, ctx_wf_def, tbl_ok_def, rng_ok_def, lits_ok_def, EVERY_MEM] >> res_tac >>
  TRY (PairCases_on `e`) >> fs[] >> res_tac >> fs[same_below_def]
  >- (`MAP (lval r') e2 = MAP (lval r) e2` suffices_by simp[] >> irule MAP_CONG >> simp[] >> rpt strip_tac >>
      irule lval_same >> fs[EVERY_MEM] >> metis_tac[same_below_def]) >>
  Cases_on `e0` >> fs[holds_def, lit_below_def] >> metis_tac[lval_same, same_below_def]
QED

(* ---- New atoms ---- *)

Definition in_rng_def:
  (in_rng NONE (v:int) <=> T) /\ (in_rng (SOME (lo, hi)) v <=> lo <= v /\ v <= hi)
End

Definition fresh_def:
  fresh c rg =
    (c.next, c with <| next := c.next + 1 ; rng := case rg of SOME (lo, hi) => (c.next, lo, hi)::c.rng | NONE => c.rng |>)
End

Theorem fresh_ok:
  !c rg a c' r v. ctx_ok r c /\ ctx_wf c /\ in_rng rg v /\ fresh c rg = (a, c') ==>
    ext r c ((a =+ v) r) c' /\ a = c.next /\ c'.next = c.next + 1 /\ c'.tbl = c.tbl /\ c'.lits = c.lits
Proof
  rpt gen_tac >> strip_tac >> gvs[fresh_def] >>
  `same_below c.next r ((c.next =+ v) r)` by simp[same_below_def, APPLY_UPDATE_THM] >>
  `ctx_ok ((c.next =+ v) r) c` by metis_tac[ctx_ok_same] >>
  simp[ext_def] >> Cases_on `rg` >> TRY (PairCases_on `x`) >> fs[ctx_ok_def, ctx_wf_def, rng_ok_def, in_rng_def, APPLY_UPDATE_THM] >>
  fs[EVERY_MEM] >> rw[] >> TRY (PairCases_on `e`) >> fs[] >> res_tac >> fs[] >>
  TRY (Cases_on `e0` >> fs[lit_below_def]) >> metis_tac[below_mono, DECIDE ``n <= n + 1n``]
QED

(* An atom defined as an operation of sums, or the one already defined so. *)
Definition define_def:
  define c q xs rg =
    case find_def q xs c.tbl of
      SOME a => (a, c)
    | NONE => let (a, c1) = fresh c rg in (a, c1 with tbl := (a, q, xs)::c1.tbl)
End

Theorem find_def_mem:
  !tbl q xs a. find_def q xs tbl = SOME a ==> MEM (a, q, xs) tbl
Proof
  Induct >> simp[find_def_def] >> rpt gen_tac >> PairCases_on `h` >> rw[find_def_def] >> metis_tac[]
QED

Theorem define_ok:
  !c q xs rg a c' r. ctx_ok r c /\ ctx_wf c /\ EVERY (below c.next) xs /\ in_rng rg (opval q (MAP (lval r) xs)) /\
    define c q xs rg = (a, c') ==>
    ?r'. ext r c r' c' /\ a < c'.next /\ r' a = opval q (MAP (lval r) xs)
Proof
  rpt gen_tac >> strip_tac >> fs[define_def] >> Cases_on `find_def q xs c.tbl` >> fs[]
  >- (Cases_on `fresh c rg` >> fs[] >> rename1 `fresh c rg = (b, c1)` >>
      drule_all fresh_ok >> strip_tac >> gvs[] >> qexists_tac `(c.next =+ opval q (MAP (lval r) xs)) r` >>
      fs[ext_def, APPLY_UPDATE_THM, ctx_ok_def, ctx_wf_def, tbl_ok_def] >>
      `MAP (lval ((c.next =+ opval q (MAP (lval r) xs)) r)) xs = MAP (lval r) xs`
        by (irule MAP_CONG >> simp[] >> rpt strip_tac >> irule lval_same >> fs[EVERY_MEM] >> metis_tac[]) >>
      simp[] >> fs[EVERY_MEM] >> metis_tac[below_mono, DECIDE ``n <= n + 1n``]) >>
  gvs[] >> qexists_tac `r` >> simp[ext_refl] >> drule find_def_mem >> strip_tac >>
  fs[ctx_wf_def, ctx_ok_def, EVERY_MEM] >> res_tac >> fs[] >> drule_all find_def_ok >> simp[]
QED

(* ---- The machine's operations on sums ---- *)

Definition umax_def:
  umax = 18446744073709551615i
End

Definition gen_def:
  gen c f x y = let (a, c') = define c (OAlu f) [x; y] (SOME (imin, imax)) in (latom a, c')
End

(* The same test of whether a sum is 0, whichever sign it is written with. *)
Definition zcanon_def:
  zcanon (x:lin) = if lead_neg x then lscale (-1) x else x
End

Definition salu_rest_def:
  salu_rest c f x y =
    case f of
      Add => (ladd x y, c)
    | Sub => (lsub x y, c)
    | Mul =>
        (case lnum x of
           SOME k => (lscale k y, c)
         | NONE => case lnum y of
                     SOME k => (lscale k x, c)
                   | NONE => let (a, c') = define c OMul [x; y] NONE in (latom a, c'))
    | Slt =>
        if within c.rng imin imax x /\ within c.rng imin imax y then
          let (a, c') = define c OLe [ladd (lsub x y) (lconst 1)] (SOME (0, 1)) in (latom a, c')
        else gen c f x y
    | Ltu =>
        if within c.rng 0 umax x /\ within c.rng 0 umax y then
          let (a, c') = define c OLe [ladd (lsub x y) (lconst 1)] (SOME (0, 1)) in (latom a, c')
        else gen c f x y
    | Eq =>
        let d = lsub x y in
          if within c.rng 0 1 d then (lsub (lconst 1) d, c)
          else if within c.rng (-1) 0 d then (ladd (lconst 1) d, c)
          else if within c.rng (-umax) umax d then
            let (a, c') = define c OEq [zcanon d] (SOME (0, 1)) in (latom a, c')
          else gen c f x y
    | Cadd =>
        if within c.rng (imin + 1) imax x /\ within c.rng (imin + 1) imax y /\ within c.rng (imin + 1) imax (ladd x y)
        then (ladd x y, c) else gen c f x y
    | Csub =>
        if within c.rng (imin + 1) imax x /\ within c.rng (imin + 1) imax y /\ within c.rng (imin + 1) imax (lsub x y)
        then (lsub x y, c) else gen c f x y
    | _ => gen c f x y
End

(* Operations on two numbers are worked out. *)
Definition salu_def:
  salu c f x y =
    case (lnum x, lnum y) of
      (SOME a, SOME b) => (lconst (w2i (alu_eval f (i2w a) (i2w b) : word64)), c)
    | _ => salu_rest c f x y
End

Theorem i2w_w2i_word:
  !w:word64. i2w (w2i w) = w
Proof
  simp[integer_wordTheory.i2w_w2i]
QED

Theorem gen_ok:
  !c f x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ gen c f x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval f (i2w (lval r x)) (i2w (lval r y))
Proof
  rw[gen_def] >> pairarg_tac >> gvs[] >>
  drule_at (Pos last) define_ok >> disch_then (qspec_then `r` mp_tac) >>
  gvs[in_rng_def, opval_def, w2i_bounds] >> strip_tac >>
  qexists_tac `r'` >> simp[latom_def, lval_def, tval_def, below_def, opval_def]
QED

Theorem lval_canon_zero:
  !x r. (lval r (zcanon x) = 0) <=> (lval r x = 0)
Proof
  rw[zcanon_def] >> intLib.ARITH_TAC
QED

Theorem within_rng:
  !c lo hi x r. ctx_ok r c /\ within c.rng lo hi x ==> lo <= lval r x /\ lval r x <= hi
Proof
  rw[ctx_ok_def] >> metis_tac[within_ok]
QED

Theorem every_tadd:
  !xs ys n. EVERY (\(a, j). a < n) xs /\ EVERY (\(a, j). a < n) ys ==> EVERY (\(a, j). a < (n:num)) (tadd xs ys)
Proof
  recInduct tadd_ind >> rw[tadd_def] >> fs[]
QED

Theorem every_tscale:
  !xs k n. EVERY (\(a, j). a < n) xs ==> EVERY (\(a, j). a < (n:num)) (tscale k xs)
Proof
  rw[tscale_def] >> Induct_on `xs` >> simp[] >> Cases >> simp[]
QED

Theorem below_ops:
  (!n x y. below n x /\ below n y ==> below n (ladd x y)) /\
  (!n k x. below n x ==> below n (lscale k x)) /\
  (!n x y. below n x /\ below n y ==> below n (lsub x y)) /\
  (!n c. below n (lconst c)) /\
  (!n a. a < n ==> below n (latom a)) /\
  (!n x. below n x ==> below n (zcanon x))
Proof
  rpt conj_tac >> rpt gen_tac >> TRY (PairCases_on `x`) >> TRY (PairCases_on `y`) >>
  rw[below_def, ladd_def, lscale_def, lsub_def, lconst_def, latom_def, zcanon_def] >> fs[below_def] >>
  metis_tac[every_tadd, every_tscale]
QED

Theorem word_cases:
  !x:int. ~(x < 0) ==> &Num x = x
Proof
  intLib.ARITH_TAC
QED

Theorem w2n_i2w_pos:
  !x. 0 <= x /\ x <= umax ==> w2n (i2w x : word64) = Num x
Proof
  rpt strip_tac >> `&w2n (i2w x : word64) = x % &dimword (:64)` by simp[integer_wordTheory.w2n_i2w] >>
  `x % &dimword (:64) = x` by (irule integerTheory.INT_LESS_MOD >> fs[umax_def] >> intLib.ARITH_TAC) >>
  fs[] >> intLib.ARITH_TAC
QED

Theorem w2i_min:
  w2i (INT_MINw : word64) = imin
Proof
  simp[imin_def] >> EVAL_TAC
QED

Theorem i2w_not_min:
  !v. imin + 1 <= v /\ v <= imax ==> w2i (i2w v : word64) = v /\ (i2w v : word64) <> INT_MINw
Proof
  gen_tac >> strip_tac >> conj_asm1_tac >- (irule w2i_i2w64 >> intLib.ARITH_TAC) >>
  strip_tac >> qpat_x_assum `w2i _ = v` mp_tac >> asm_rewrite_tac[w2i_min] >> intLib.ARITH_TAC
QED

Theorem salu_add:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Add x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Add (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def, i2w_add]
QED

Theorem salu_sub:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Sub x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Sub (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def, i2w_sub]
QED

Theorem salu_mul:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Mul x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Mul (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  Cases_on `lnum x` >> fs[]
  >- (Cases_on `lnum y` >> fs[]
      >- (pairarg_tac >> gvs[] >> drule_at (Pos last) define_ok >> disch_then (qspec_then `r` mp_tac) >>
          gvs[in_rng_def] >> strip_tac >> qexists_tac `r'` >> simp[below_ops, opval_def, alu_eval_def, i2w_mul]) >>
      gvs[] >> qexists_tac `r` >> imp_res_tac lnum_some >> simp[ext_refl, below_ops, alu_eval_def, i2w_mul] >>
      metis_tac[integerTheory.INT_MUL_COMM]) >>
  gvs[] >> qexists_tac `r` >> imp_res_tac lnum_some >> simp[ext_refl, below_ops, alu_eval_def, i2w_mul]
QED

Theorem salu_ltu:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Ltu x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Ltu (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  Cases_on `within c.rng 0 umax x /\ within c.rng 0 umax y` >> fs[] >- (
    pairarg_tac >> gvs[] >> drule_at (Pos last) define_ok >> disch_then (qspec_then `r` mp_tac) >>
    impl_tac >- (simp[below_ops, in_rng_def, opval_def] >> rw[]) >> strip_tac >> qexists_tac `r'` >>
    simp[below_ops, opval_def, alu_eval_def, WORD_LO] >>
    imp_res_tac within_rng >> simp[w2n_i2w_pos] >>
    `&Num (lval r x) = lval r x /\ &Num (lval r y) = lval r y` by simp[integerTheory.INT_OF_NUM] >>
    `Num (lval r x) < Num (lval r y) <=> lval r x < lval r y` by metis_tac[integerTheory.INT_LT] >>
    Cases_on `lval r x < lval r y` >> simp[] >> IF_CASES_TAC >> TRY (EVAL_TAC >> NO_TAC) >> CCONTR_TAC >> intLib.ARITH_TAC) >>
  qpat_x_assum `(if _ then _ else _) = _` mp_tac >> asm_simp_tac std_ss [] >> strip_tac >> drule_all gen_ok >> simp[]
QED

Theorem salu_slt:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Slt x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Slt (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  Cases_on `within c.rng imin imax x /\ within c.rng imin imax y` >> fs[] >- (
    pairarg_tac >> gvs[] >> drule_at (Pos last) define_ok >> disch_then (qspec_then `r` mp_tac) >>
    impl_tac >- (simp[below_ops, in_rng_def, opval_def] >> rw[]) >> strip_tac >> qexists_tac `r'` >>
    simp[below_ops, opval_def, alu_eval_def, integer_wordTheory.WORD_LTi] >>
    imp_res_tac within_rng >> simp[w2i_i2w64] >>
    Cases_on `lval r x < lval r y` >> simp[] >> IF_CASES_TAC >> TRY (EVAL_TAC >> NO_TAC) >> CCONTR_TAC >> intLib.ARITH_TAC) >>
  qpat_x_assum `(if _ then _ else _) = _` mp_tac >> asm_simp_tac std_ss [] >> strip_tac >> drule_all gen_ok >> simp[]
QED

Theorem salu_eq:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Eq x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Eq (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  qabbrev_tac `d = lsub x y` >> `below c.next d` by simp[Abbr `d`, below_ops] >>
  `lval r d = lval r x - lval r y` by simp[Abbr `d`] >>
  `!lo hi. within c.rng lo hi d ==> lo <= lval r x - lval r y /\ lval r x - lval r y <= hi` by metis_tac[within_rng] >>
  `-18446744073709551616 < lval r x - lval r y /\ lval r x - lval r y < 18446744073709551616 ==>
   ((i2w (lval r x) : word64) = i2w (lval r y) <=> lval r x = lval r y)` by (strip_tac >> irule i2w_eq >> simp[]) >>
  Cases_on `within c.rng 0 1 d` >> fs[]
  >- (gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def] >> res_tac >>
      `-18446744073709551616 < lval r x - lval r y /\ lval r x - lval r y < 18446744073709551616` by intLib.ARITH_TAC >>
      fs[] >> Cases_on `lval r x = lval r y` >> fs[] >- EVAL_TAC >>
      `lval r x - lval r y = 1` by intLib.ARITH_TAC >> simp[] >> EVAL_TAC) >>
  Cases_on `within c.rng (-1) 0 d` >> fs[]
  >- (gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def] >> res_tac >>
      `-18446744073709551616 < lval r x - lval r y /\ lval r x - lval r y < 18446744073709551616` by intLib.ARITH_TAC >>
      fs[] >> Cases_on `lval r x = lval r y` >> fs[] >- EVAL_TAC >>
      `lval r x - lval r y = -1` by intLib.ARITH_TAC >> simp[] >> EVAL_TAC) >>
  Cases_on `within c.rng (-umax) umax d` >> fs[]
  >- (pairarg_tac >> gvs[] >> drule_at (Pos last) define_ok >> disch_then (qspec_then `r` mp_tac) >>
      impl_tac >- (simp[below_ops, in_rng_def, opval_def] >> rw[]) >> strip_tac >> qexists_tac `r'` >>
      simp[below_ops, opval_def, alu_eval_def, lval_canon_zero] >> res_tac >> fs[umax_def] >>
      `-18446744073709551616 < lval r x - lval r y /\ lval r x - lval r y < 18446744073709551616` by intLib.ARITH_TAC >>
      fs[] >> Cases_on `lval r x = lval r y` >> fs[] >> EVAL_TAC) >>
  drule_all gen_ok >> simp[]
QED

Theorem salu_cadd:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Cadd x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Cadd (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  qmatch_asmsub_abbrev_tac `if cond then _ else _` >> Cases_on `cond` >> fs[markerTheory.Abbrev_def]
  >- (gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def, checked_def, undefined_word_def] >>
      imp_res_tac within_rng >> fs[] >>
      imp_res_tac i2w_not_min >> simp[] >> fs[imin_def, imax_def] >> rw[] >> intLib.ARITH_TAC) >>
  drule_all gen_ok >> simp[]
QED

Theorem salu_csub:
  !c x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu_rest c Csub x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval Csub (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >> fs[salu_rest_def] >>
  qmatch_asmsub_abbrev_tac `if cond then _ else _` >> Cases_on `cond` >> fs[markerTheory.Abbrev_def]
  >- (gvs[] >> qexists_tac `r` >> simp[ext_refl, below_ops, alu_eval_def, checked_def, undefined_word_def] >>
      imp_res_tac within_rng >> fs[] >>
      imp_res_tac i2w_not_min >> simp[] >> fs[imin_def, imax_def] >> rw[] >> intLib.ARITH_TAC) >>
  drule_all gen_ok >> simp[]
QED

Theorem salu_ok:
  !c f x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ salu c f x y = (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ i2w (lval r' z) = alu_eval f (i2w (lval r x)) (i2w (lval r y))
Proof
  rpt gen_tac >> strip_tac >>
  Cases_on `?a b. lnum x = SOME a /\ lnum y = SOME b`
  >- (fs[] >> gvs[salu_def] >> qexists_tac `r` >> imp_res_tac lnum_some >> fs[ext_refl, below_ops]) >>
  `salu_rest c f x y = (z, c')` by (qpat_x_assum `salu _ _ _ _ = _` mp_tac >> simp[salu_def] >>
                                    Cases_on `lnum x` >> Cases_on `lnum y` >> fs[]) >>
  qpat_x_assum `salu _ _ _ _ = _` kall_tac >>
  Cases_on `f` >>
  TRY (fs[salu_rest_def] >> drule_all gen_ok >> simp[] >> NO_TAC) >>
  FIRST (map (fn th => drule_all th >> simp[] >> NO_TAC)
               [salu_add, salu_sub, salu_mul, salu_ltu, salu_slt, salu_eq, salu_cadd, salu_csub])
QED

(* ---- An abstract state ---- *)

(* rs: each register's sum, if it is known. sl: words of the frame, by their place below the stack's top at the start of the function,
   which is the atom sp. at: the instruction. kn: what is known. *)
Datatype: ast = <| rs : lin option list ; sl : (int # lin) list ; at : num ; kn : ctx |>
End

Definition ast_wf_def:
  ast_wf sp (a:ast) <=>
    ctx_wf a.kn /\ sp < a.kn.next /\ LENGTH a.rs = 16 /\
    EVERY (\x. case x of SOME y => below a.kn.next y | NONE => T) a.rs /\ EVERY (\(q, y). below a.kn.next y) a.sl
End

(* The machine's state m is a, for the atoms' values r. data is the program's constants, at address 0. lo is the lowest place in the frame. *)
Definition mrel_def:
  mrel data sp lo r (a:ast) (m:machine$state) <=>
    m.pc = a.at /\ m.stat = Running /\
    (!i x. i < 16 /\ EL i a.rs = SOME x ==> m.regs i = i2w (lval r x)) /\
    EVERY (\(off, x). lo <= off /\ off + 8 <= 0 /\ load_le m.mem (Num (r sp + off)) 8 = i2w (lval r x)) a.sl /\
    (!k. k < LENGTH data ==> m.mem k = EL k data) /\
    ctx_ok r a.kn
End

(* The frame lies above the constants and inside memory. *)
Definition frame_ok_def:
  frame_ok (p:prog) data sp lo r <=>
    &LENGTH data <= r sp + lo /\ lo <= 0 /\ r sp <= &p.mem_size /\ p.mem_size < 9223372036854775808
End

(* The code, decoded. *)
Definition code_ok_def:
  code_ok (p:prog) code <=> LENGTH code = p.code_len /\ !i. i < LENGTH code ==> fetch p i = SOME (EL i code)
End

(* ---- One instruction ---- *)

Definition getr_def:
  getr (a:ast) n = if n < 16 then EL n a.rs else NONE
End

(* A place in the frame, if the sum is the stack's top and a number. *)
Definition frame_off_def:
  frame_off sp ((ts, k):lin) = if ts = [(sp, 1)] then SOME k else NONE
End

(* Writing 8 bytes at off leaves a word that does not overlap them as it was. *)
Definition apart_def:
  apart (off:int) (q, (x:lin)) <=> q + 8 <= off \/ off + 8 <= q
End

Definition data_word_def:
  data_word data k = load_le (\j. if j < LENGTH data then EL j data else 0w) k 8
End

Definition sins_def:
  sins (n:num) data sp lo (a:ast) i =
    let nx = a.at + 1 in
    if ~(nx < n) then NONE else
    case i of
      Li d imm => if d < 16 then SOME (a with <| rs := LUPDATE (SOME (lconst (w2i imm))) d a.rs ; at := nx |>) else NONE
    | Mov d b => if d < 16 /\ b < 16 then SOME (a with <| rs := LUPDATE (getr a b) d a.rs ; at := nx |>) else NONE
    | Alu f d b e =>
        if d < 16 /\ b < 16 /\ e < 16 then
          case (getr a b, getr a e) of
            (SOME x, SOME y) => let (z, k) = salu a.kn f x y in SOME (a with <| rs := LUPDATE (SOME z) d a.rs ; at := nx ; kn := k |>)
          | _ => SOME (a with <| rs := LUPDATE NONE d a.rs ; at := nx |>)
        else NONE
    | Load W64 d b imm =>
        if ~(d < 16 /\ b < 16) then NONE else
        (case getr a b of
           NONE => NONE
         | SOME x =>
             let ad = ladd x (lconst (w2i imm)) in
             case frame_off sp ad of
               SOME off =>
                 if lo <= off /\ off + 8 <= 0 then
                   case ALOOKUP a.sl off of
                     SOME v => SOME (a with <| rs := LUPDATE (SOME v) d a.rs ; at := nx |>)
                   | NONE =>
                       let (f, k) = fresh a.kn (SOME (imin, imax)) in
                         SOME (a with <| rs := LUPDATE (SOME (latom f)) d a.rs ; sl := (off, latom f)::a.sl ; at := nx ; kn := k |>)
                 else NONE
             | NONE =>
                 case lnum ad of
                   SOME k => if 0 <= k /\ k + 8 <= &LENGTH data then
                               SOME (a with <| rs := LUPDATE (SOME (lconst (w2i (data_word data (Num k))))) d a.rs ; at := nx |>)
                             else NONE
                 | NONE => NONE)
    | Store W64 s b imm =>
        if ~(s < 16 /\ b < 16) then NONE else
        (case getr a b of
           NONE => NONE
         | SOME x =>
             case frame_off sp (ladd x (lconst (w2i imm))) of
               SOME off =>
                 if lo <= off /\ off + 8 <= 0 then
                   let kept = FILTER (apart off) a.sl in
                     SOME (a with <| sl := (case getr a s of SOME v => (off, v)::kept | NONE => kept) ; at := nx |>)
                 else NONE
             | NONE => NONE)
    | Jmp t => if a.at < t /\ t < n then SOME (a with at := t) else NONE
    | _ => NONE
End

(* ---- The machine, with fuel left out ---- *)

Definition nstep_def:
  nstep fo host p ((s:machine$state), (w:'w)) =
    if s.stat <> Running then (s, w)
    else if ~(s.pc < p.code_len) then (s with stat := Trapped BadPc, w)
    else case fetch p s.pc of
           NONE => (s with stat := Trapped Illegal, w)
         | SOME i => exec fo host p s w i
End

Definition nrun_def:
  (nrun fo host p 0 x = x) /\
  (nrun fo host p (SUC n) x = nrun fo host p n (nstep fo host p x))
End

Theorem nrun_add:
  !a b x fo host p. nrun fo host p (a + b) x = nrun fo host p b (nrun fo host p a x)
Proof
  Induct >> simp[nrun_def, arithmeticTheory.ADD_CLAUSES]
QED

(* ---- Memory ---- *)

Theorem load_le_num:
  load_le m a 0 = 0w /\ (0 < n ==> load_le m a n = w2w (m a) + 256w * load_le m (a + 1) (n - 1))
Proof
  Cases_on `n` >> simp[load_le_def]
QED

Theorem load_le_write:
  !m a (v:word64). load_le (mem_write m a 8 v) a 8 = v
Proof
  rpt gen_tac >> simp[load_le_num, mem_write_def, byte_of_def] >> BBLAST_TAC
QED

Theorem load_le_agree:
  !n m1 m2 a. (!k. a <= k /\ k < a + n ==> m1 k = m2 k) ==> load_le m1 a n = load_le m2 a n
Proof
  Induct >> rw[load_le_def] >> first_x_assum (qspecl_then [`m1`, `m2`, `a + 1`] mp_tac) >> simp[]
QED

Theorem load_le_apart:
  !m a b (v:word64) n. b + n <= a \/ a + 8 <= b ==> load_le (mem_write m a 8 v) b n = load_le m b n
Proof
  rpt strip_tac >> irule load_le_agree >> rw[mem_write_def]
QED

(* ---- One instruction, proved ---- *)

Theorem sw2sw_imm:
  !imm:word32. (sw2sw imm : word64) = i2w (w2i imm)
Proof
  gen_tac >> `imm = i2w (w2i imm)` by simp[] >> pop_assum (fn th => CONV_TAC (LAND_CONV (ONCE_REWRITE_CONV [th]))) >>
  irule integer_wordTheory.sw2sw_i2w >> simp[integer_wordTheory.w2i_le, integer_wordTheory.w2i_ge]
QED

Theorem w2i_imm_bounds:
  !imm:word32. -2147483648 <= w2i imm /\ w2i imm <= 2147483647
Proof
  gen_tac >> qspec_then `imm` mp_tac integer_wordTheory.w2i_le >> qspec_then `imm` mp_tac integer_wordTheory.w2i_ge >>
  simp[wordsTheory.INT_MIN_def, wordsTheory.INT_MAX_def]
QED

Theorem frame_off_ok:
  !sp x off r. frame_off sp x = SOME off ==> lval r x = r sp + off
Proof
  rpt gen_tac >> PairCases_on `x` >> rw[frame_off_def, lval_def, tval_def]
QED

Theorem frame_addr:
  !p data sp lo r off. frame_ok p data sp lo r /\ lo <= off /\ off + 8 <= 0 ==>
    w2n (i2w (r sp + off) : word64) = Num (r sp + off) /\ LENGTH data <= Num (r sp + off) /\
    Num (r sp + off) + 8 <= p.mem_size
Proof
  rpt gen_tac >> rw[frame_ok_def] >> TRY (irule w2n_i2w_pos) >> fs[umax_def] >> intLib.ARITH_TAC
QED

Theorem ast_wf_upd:
  !sp a d x. ast_wf sp a /\ d < 16 /\ (case x of SOME y => below a.kn.next y | NONE => T) ==>
    ast_wf sp (a with rs := LUPDATE x d a.rs)
Proof
  rw[ast_wf_def] >> fs[EVERY_EL, EL_LUPDATE] >> rw[] >> fs[]
QED

Theorem getr_below:
  !sp a n x. ast_wf sp a /\ getr a n = SOME x ==> below a.kn.next x
Proof
  rw[ast_wf_def, getr_def] >> fs[EVERY_EL] >>
  qpat_x_assum `!n. n < LENGTH a.rs ==> _` (qspec_then `n` mp_tac) >> simp[]
QED

Theorem mrel_reg:
  !data sp lo r a m n x. mrel data sp lo r a m /\ getr a n = SOME x ==> m.regs n = i2w (lval r x)
Proof
  rw[mrel_def, getr_def] >> fs[]
QED

(* The state after one instruction, when the next one is in the code. *)
Theorem next_state:
  !p r m s t. t < p.code_len ==> goto p r m s t = s with <| regs := r ; mem := m ; pc := t ; stat := Running |>
Proof
  rw[goto_def]
QED

Theorem mrel_same_below:
  !data sp lo r r' a m. mrel data sp lo r a m /\ ast_wf sp a /\ same_below a.kn.next r r' /\ ctx_ok r' a.kn ==>
    mrel data sp lo r' a m
Proof
  rw[mrel_def, ast_wf_def]
  >- (fs[EVERY_EL] >> qpat_x_assum `!n. n < LENGTH a.rs ==> _` (qspec_then `i` mp_tac) >> simp[] >> strip_tac >>
      res_tac >> simp[] >> metis_tac[lval_same]) >>
  `r' sp = r sp` by fs[same_below_def] >>
  fs[EVERY_MEM] >> rpt strip_tac >> PairCases_on `e` >> res_tac >> fs[] >> metis_tac[lval_same]
QED

Theorem ast_wf_kn:
  !sp a k. ast_wf sp a /\ ctx_wf k /\ a.kn.next <= k.next ==> ast_wf sp (a with kn := k)
Proof
  rw[ast_wf_def]
  >- (qpat_x_assum `EVERY _ a.rs` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
      irule below_mono >> qexists_tac `a.kn.next` >> simp[]) >>
  qpat_x_assum `EVERY _ a.sl` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
  irule below_mono >> qexists_tac `a.kn.next` >> simp[]
QED

Theorem ast_wf_slot:
  !sp a off y. ast_wf sp a /\ below a.kn.next y ==> ast_wf sp (a with sl := (off, y)::a.sl)
Proof
  rw[ast_wf_def]
QED

Theorem ast_wf_at:
  !sp a t. ast_wf sp (a with at := t) <=> ast_wf sp a
Proof
  rw[ast_wf_def]
QED

Theorem wf_mono_rs:
  !sp a k d z. ast_wf sp a /\ ctx_wf k /\ a.kn.next <= k.next /\ d < 16 /\
    (case z of SOME y => below k.next y | NONE => T) ==>
    ast_wf sp (a with <| rs := LUPDATE z d a.rs ; kn := k |>)
Proof
  rpt strip_tac >> drule_all ast_wf_kn >> strip_tac >>
  drule ast_wf_upd >> disch_then (qspecl_then [`d`, `z`] mp_tac) >> simp[]
QED

Theorem frame_ok_same:
  !p data sp lo r r' a. frame_ok p data sp lo r /\ ast_wf sp a /\ same_below a.kn.next r r' ==> frame_ok p data sp lo r'
Proof
  rw[frame_ok_def, ast_wf_def, same_below_def]
QED

Theorem mrel_gen:
  !data sp lo r a m d z v t k sl' a' m'.
    mrel data sp lo r a m /\ LENGTH a.rs = 16 /\ d < 16 /\ (!x. z = SOME x ==> v = i2w (lval r x)) /\ ctx_ok r k /\
    EVERY (\(off, x). lo <= off /\ off + 8 <= 0 /\ load_le m.mem (Num (r sp + off)) 8 = i2w (lval r x)) sl' /\
    a'.rs = LUPDATE z d a.rs /\ a'.sl = sl' /\ a'.at = t /\ a'.kn = k /\
    m'.regs = (d =+ v) m.regs /\ m'.mem = m.mem /\ m'.pc = t /\ m'.stat = Running ==>
    mrel data sp lo r a' m'
Proof
  rpt gen_tac >> strip_tac >> fs[mrel_def] >> rpt strip_tac >> Cases_on `i = d`
  >- (gvs[] >> rpt (qpat_x_assum `EL _ _ = _` mp_tac) >> simp[EL_LUPDATE, APPLY_UPDATE_THM] >> strip_tac >> gvs[]) >>
  qpat_x_assum `!i x. _` (qspecl_then [`i`, `x`] mp_tac) >> rpt (qpat_x_assum `EL _ _ = _` mp_tac) >>
  simp[EL_LUPDATE, APPLY_UPDATE_THM]
QED

Theorem mrel_A:
  !data sp lo r a m d z v t. mrel data sp lo r a m /\ LENGTH a.rs = 16 /\ d < 16 /\ (!x. z = SOME x ==> v = i2w (lval r x)) ==>
    mrel data sp lo r (a with <| rs := LUPDATE z d a.rs ; at := t |>)
      (m with <| regs := (d =+ v) m.regs ; mem := m.mem ; pc := t ; stat := Running |>)
Proof
  rpt strip_tac >> match_mp_tac mrel_gen >> qexistsl_tac [`a`, `m`, `d`, `z`, `v`, `t`, `a.kn`, `a.sl`] >> fs[mrel_def]
QED

Theorem mrel_B:
  !data sp lo r a m d z v t k. mrel data sp lo r a m /\ LENGTH a.rs = 16 /\ d < 16 /\ (!x. z = SOME x ==> v = i2w (lval r x)) /\
    ctx_ok r k ==>
    mrel data sp lo r (a with <| rs := LUPDATE z d a.rs ; at := t ; kn := k |>)
      (m with <| regs := (d =+ v) m.regs ; mem := m.mem ; pc := t ; stat := Running |>)
Proof
  rpt strip_tac >> match_mp_tac mrel_gen >> qexistsl_tac [`a`, `m`, `d`, `z`, `v`, `t`, `k`, `a.sl`] >> fs[mrel_def]
QED

Theorem ast_wf_gen:
  !sp a k d z sl' a'. ast_wf sp a /\ ctx_wf k /\ a.kn.next <= k.next /\ d < 16 /\
    (!y. z = SOME y ==> below k.next y) /\ EVERY (\(q, y). below k.next y) sl' /\
    a'.rs = LUPDATE z d a.rs /\ a'.sl = sl' /\ a'.kn = k ==> ast_wf sp a'
Proof
  rpt gen_tac >> strip_tac >> fs[ast_wf_def] >> irule IMP_EVERY_LUPDATE >> conj_tac
  >- (Cases_on `z` >> fs[]) >>
  qpat_x_assum `EVERY _ a.rs` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
  irule below_mono >> qexists_tac `a.kn.next` >> simp[]
QED

Theorem ast_wf_A:
  !sp a d z t. ast_wf sp a /\ d < 16 /\ (!y. z = SOME y ==> below a.kn.next y) ==>
    ast_wf sp (a with <| rs := LUPDATE z d a.rs ; at := t |>)
Proof
  rpt strip_tac >> match_mp_tac ast_wf_gen >> qexistsl_tac [`a`, `a.kn`, `d`, `z`, `a.sl`] >> fs[ast_wf_def]
QED

Theorem ast_wf_B:
  !sp a d z t k. ast_wf sp a /\ ctx_wf k /\ a.kn.next <= k.next /\ d < 16 /\ (!y. z = SOME y ==> below k.next y) ==>
    ast_wf sp (a with <| rs := LUPDATE z d a.rs ; at := t ; kn := k |>)
Proof
  rpt strip_tac >> match_mp_tac ast_wf_gen >> qexistsl_tac [`a`, `k`, `d`, `z`, `a.sl`] >> fs[ast_wf_def] >>
  qpat_x_assum `EVERY _ a.sl` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
  irule below_mono >> qexists_tac `a.kn.next` >> simp[]
QED

Theorem ast_wf_sl:
  !sp a sl' t. ast_wf sp a /\ EVERY (\(q, y). below a.kn.next y) sl' ==> ast_wf sp (a with <| sl := sl' ; at := t |>)
Proof
  rw[ast_wf_def]
QED

Theorem sins_li:
  !p code data sp lo a a' r m (w:'w) fo host d imm.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Li d imm) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Li d imm))) /\ SND (exec fo host p m w (Li d imm)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >>  fs[sins_def] >>
  `ctx_ok r a.kn /\ ctx_wf a.kn /\ LENGTH a.rs = 16` by fs[mrel_def, ast_wf_def] >> gvs[] >>
  fs[exec_def, next_state, set_reg_def] >> qexists_tac `r` >> fs[ext_refl] >> conj_tac
  >- (irule mrel_A >> simp[sw2sw_imm]) >> irule ast_wf_A >> simp[below_ops]
QED

Theorem sins_mov:
  !p code data sp lo a a' r m (w:'w) fo host d b.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Mov d b) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Mov d b))) /\ SND (exec fo host p m w (Mov d b)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >>  fs[sins_def] >>
  `ctx_ok r a.kn /\ ctx_wf a.kn /\ LENGTH a.rs = 16` by fs[mrel_def, ast_wf_def] >> gvs[] >>
  fs[exec_def, next_state, set_reg_def] >> qexists_tac `r` >> fs[ext_refl] >> conj_tac
  >- (irule mrel_A >> simp[] >> metis_tac[mrel_reg]) >> irule ast_wf_A >> simp[] >> metis_tac[getr_below]
QED

Theorem sins_alu:
  !p code data sp lo a a' r m (w:'w) fo host f d b e.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Alu f d b e) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Alu f d b e))) /\ SND (exec fo host p m w (Alu f d b e)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >>  fs[sins_def] >>
  `ctx_ok r a.kn /\ ctx_wf a.kn /\ LENGTH a.rs = 16` by fs[mrel_def, ast_wf_def] >>
  Cases_on `getr a b` >> Cases_on `getr a e` >> fs[] >> gvs[] >>
  TRY (fs[exec_def, next_state, set_reg_def] >> qexists_tac `r` >> fs[ext_refl] >>
       conj_tac >- (irule mrel_A >> simp[]) >> irule ast_wf_A >> simp[] >> NO_TAC) >>
  rename1 `getr a b = SOME x` >> rename1 `getr a e = SOME y` >>
  Cases_on `salu a.kn f x y` >> fs[] >> gvs[] >> rename1 `salu a.kn f x y = (z, k)` >>
  `below a.kn.next x /\ below a.kn.next y` by metis_tac[getr_below] >>
  drule_all salu_ok >> strip_tac >> qexists_tac `r'` >> simp[] >>
  `m.regs b = i2w (lval r x) /\ m.regs e = i2w (lval r y)` by metis_tac[mrel_reg] >>
  fs[exec_def, next_state, set_reg_def] >>
  `ctx_ok r' a.kn` by (irule ctx_ok_same >> fs[ext_def] >> metis_tac[]) >>
  `mrel data sp lo r' a m` by (irule mrel_same_below >> fs[ext_def] >> metis_tac[]) >>
  rpt conj_tac
  >- (irule mrel_B >> fs[ext_def])
  >- (irule ast_wf_B >> fs[ext_def])
  >> irule frame_ok_same >> fs[ext_def] >> metis_tac[]
QED

Theorem sins_load:
  !p code data sp lo a a' r m (w:'w) fo host wd d b imm.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Load wd d b imm) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Load wd d b imm))) /\ SND (exec fo host p m w (Load wd d b imm)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >> Cases_on `wd` >> fs[sins_def] >> Cases_on `getr a b` >> fs[] >>
  rename1 `getr a b = SOME x` >>
  `ctx_ok r a.kn /\ ctx_wf a.kn /\ LENGTH a.rs = 16` by fs[mrel_def, ast_wf_def] >>
  `m.regs b = i2w (lval r x)` by metis_tac[mrel_reg] >>
  `below a.kn.next x` by metis_tac[getr_below] >>
  `m.regs b + sw2sw imm = i2w (lval r (ladd x (lconst (w2i imm))))` by (qpat_x_assum `m.regs b = _` SUBST1_TAC >> rewrite_tac[sw2sw_imm, i2w_add, lval_simps]) >>
  Cases_on `frame_off sp (ladd x (lconst (w2i imm)))` >> fs[]
  >- (Cases_on `lnum (ladd x (lconst (w2i imm)))` >> fs[] >> gvs[] >>
      rename1 `lnum _ = SOME k` >> drule lnum_some >> disch_then (qspec_then `r` assume_tac) >>
      `w2n (i2w k : word64) = Num k` by (irule w2n_i2w_pos >> fs[umax_def, frame_ok_def] >> intLib.ARITH_TAC) >>
      `Num k + 8 <= LENGTH data` by intLib.ARITH_TAC >>
      `Num k + 8 <= p.mem_size` by (fs[frame_ok_def] >> intLib.ARITH_TAC) >>
      `load_le m.mem (Num k) 8 = data_word data (Num k)` by
        (simp[data_word_def] >> irule load_le_agree >> rpt strip_tac >> fs[mrel_def]) >>
      fs[exec_def, LET_THM, in_bounds_def, width_bytes_def, next_state, set_reg_def] >>
      qexists_tac `r` >> fs[ext_refl] >> conj_tac
      >- (irule mrel_A >> simp[]) >> irule ast_wf_A >> simp[below_ops]) >>
  rename1 `frame_off _ _ = SOME off` >> drule frame_off_ok >> disch_then (qspec_then `r` assume_tac) >>
  Cases_on `lo <= off /\ off + 8 <= 0` >> fs[] >>
  drule_all frame_addr >> strip_tac >>
  Cases_on `ALOOKUP a.sl off` >> fs[] >> gvs[]
  >- (Cases_on `fresh a.kn (SOME (imin, imax))` >> fs[] >> gvs[] >> rename1 `fresh _ _ = (f, k)` >>
      qabbrev_tac `ww = load_le m.mem (Num (r sp + off)) 8` >>
      qspecl_then [`a.kn`, `SOME (imin, imax)`, `f`, `k`, `r`, `w2i ww`] mp_tac fresh_ok >> simp[in_rng_def, w2i_bounds] >> strip_tac >> gvs[] >>
      qabbrev_tac `r1 = (a.kn.next =+ w2i ww) r` >>
      `same_below a.kn.next r r1` by fs[ext_def] >>
      `ctx_ok r1 a.kn` by (irule ctx_ok_same >> metis_tac[]) >>
      `mrel data sp lo r1 a m` by (irule mrel_same_below >> metis_tac[]) >>
      `r1 sp = r sp` by fs[same_below_def, ast_wf_def] >>
      `r1 a.kn.next = w2i ww` by simp[Abbr `r1`, APPLY_UPDATE_THM] >>
      qexists_tac `r1` >> fs[exec_def, LET_THM, in_bounds_def, width_bytes_def, next_state, set_reg_def] >>
      rpt conj_tac
      >- (match_mp_tac mrel_gen >>
          qexistsl_tac [`a`, `m`, `d`, `SOME (latom a.kn.next)`, `ww`, `a.at + 1`, `k`, `(off, latom a.kn.next)::a.sl`] >>
          fs[ext_def] >> qpat_x_assum `mrel _ _ _ r1 a m` mp_tac >> simp[mrel_def] >> strip_tac >> simp[Abbr `ww`])
      >- (match_mp_tac ast_wf_gen >> qexistsl_tac [`a`, `k`, `d`, `SOME (latom a.kn.next)`, `(off, latom a.kn.next)::a.sl`] >>
          fs[ext_def, below_ops] >> fs[ast_wf_def] >>
          qpat_x_assum `EVERY _ a.sl` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
          irule below_mono >> qexists_tac `a.kn.next` >> simp[])
      >> fs[frame_ok_def]) >>
  rename1 `ALOOKUP a.sl off = SOME y` >> imp_res_tac ALOOKUP_MEM >>
  `load_le m.mem (Num (r sp + off)) 8 = i2w (lval r y)` by (fs[mrel_def, EVERY_MEM] >> res_tac >> fs[]) >>
  `below a.kn.next y` by (fs[ast_wf_def, EVERY_MEM] >> res_tac >> fs[]) >>
  fs[exec_def, LET_THM, in_bounds_def, width_bytes_def, next_state, set_reg_def] >>
  qexists_tac `r` >> fs[ext_refl] >> conj_tac >- (irule mrel_A >> simp[]) >> irule ast_wf_A >> simp[]
QED

Theorem sins_store:
  !p code data sp lo a a' r m (w:'w) fo host wd s b imm.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Store wd s b imm) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Store wd s b imm))) /\ SND (exec fo host p m w (Store wd s b imm)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >> Cases_on `wd` >> fs[sins_def] >> Cases_on `getr a b` >> fs[] >>
  rename1 `getr a b = SOME x` >>
  `ctx_ok r a.kn /\ ctx_wf a.kn /\ LENGTH a.rs = 16` by fs[mrel_def, ast_wf_def] >>
  `m.regs b = i2w (lval r x)` by metis_tac[mrel_reg] >>
  `m.regs b + sw2sw imm = i2w (lval r (ladd x (lconst (w2i imm))))` by (qpat_x_assum `m.regs b = _` SUBST1_TAC >> rewrite_tac[sw2sw_imm, i2w_add, lval_simps]) >>
  Cases_on `frame_off sp (ladd x (lconst (w2i imm)))` >> fs[] >>
  rename1 `frame_off _ _ = SOME off` >> drule frame_off_ok >> disch_then (qspec_then `r` assume_tac) >>
  Cases_on `lo <= off /\ off + 8 <= 0` >> fs[] >> drule_all frame_addr >> strip_tac >> gvs[] >>
  fs[exec_def, LET_THM, in_bounds_def, width_bytes_def, next_state] >>
  qexists_tac `r` >> fs[ext_refl] >>
  qabbrev_tac `ea = Num (r sp + off)` >>
  `!q. lo <= q /\ q + 8 <= 0 /\ (q + 8 <= off \/ off + 8 <= q) ==>
       load_le (mem_write m.mem ea 8 (m.regs s)) (Num (r sp + q)) 8 = load_le m.mem (Num (r sp + q)) 8` by
    (rpt strip_tac >> irule load_le_apart >> fs[frame_ok_def, Abbr `ea`] >> intLib.ARITH_TAC) >>
  `!k. k < LENGTH data ==> mem_write m.mem ea 8 (m.regs s) k = m.mem k` by
    (rpt strip_tac >> simp[mem_write_def] >> fs[Abbr `ea`] >> intLib.ARITH_TAC) >>
  `!y. getr a s = SOME y ==> m.regs s = i2w (lval r y)` by metis_tac[mrel_reg] >>
  `EVERY (\(q, y). lo <= q /\ q + 8 <= 0 /\ load_le (mem_write m.mem ea 8 (m.regs s)) (Num (r sp + q)) 8 = i2w (lval r y))
     (FILTER (apart off) a.sl)` by
    (qpat_x_assum `mrel _ _ _ _ _ _` mp_tac >> simp[mrel_def] >> strip_tac >>
     simp[EVERY_FILTER] >> qpat_x_assum `EVERY _ a.sl` mp_tac >> match_mp_tac EVERY_MONOTONIC >>
     Cases >> simp[apart_def] >> rpt strip_tac >> fs[]) >>
  conj_tac
  >- (qpat_x_assum `mrel _ _ _ _ _ _` mp_tac >> simp[mrel_def] >> strip_tac >>
      Cases_on `getr a s` >> fs[] >>
      TRY (simp[load_le_write] >> qpat_x_assum `EVERY _ (FILTER _ _)` mp_tac >> asm_rewrite_tac[] >> simp[] >> NO_TAC)) >>
  `EVERY (\(q, y). below a.kn.next y) (FILTER (apart off) a.sl)` by
    (fs[ast_wf_def, EVERY_FILTER] >> qpat_x_assum `EVERY (\(q, y). below _ y) a.sl` mp_tac >>
     match_mp_tac EVERY_MONOTONIC >> Cases >> simp[]) >>
  irule ast_wf_sl >> simp[] >> Cases_on `getr a s` >> simp[] >> drule_all getr_below >> simp[]
QED

Theorem sins_jmp:
  !p code data sp lo a a' r m (w:'w) fo host t.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    a.at + 1 < p.code_len /\ m.pc = a.at /\ m.stat = Running /\
    sins (LENGTH code) data sp lo a (Jmp t) = SOME a' ==>
    ?r'. ext r a.kn r' a'.kn /\ mrel data sp lo r' a' (FST (exec fo host p m w (Jmp t))) /\ SND (exec fo host p m w (Jmp t)) = w /\
         ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >> fs[sins_def] >> gvs[] >>
  `ctx_ok r a.kn /\ ctx_wf a.kn` by fs[mrel_def, ast_wf_def] >>
  `t < p.code_len` by fs[code_ok_def] >> fs[exec_def, goto_def] >> qexists_tac `r` >> fs[ext_refl] >>
  fs[mrel_def, ast_wf_def]
QED

Theorem sins_ok:
  !p code data sp lo a i a' r m (w:'w) fo host.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ a.at < LENGTH code /\
    EL a.at code = i /\ sins (LENGTH code) data sp lo a i = SOME a' ==>
    ?r'. SND (nstep fo host p (m, w)) = w /\ ext r a.kn r' a'.kn /\
         mrel data sp lo r' a' (FST (nstep fo host p (m, w))) /\ ast_wf sp a' /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >>
  `a.at + 1 < LENGTH code` by (spose_not_then assume_tac >> fs[sins_def]) >>
  `m.pc = a.at /\ m.stat = Running` by fs[mrel_def] >>
  `nstep fo host p (m, w) = exec fo host p m w i` by fs[nstep_def, code_ok_def] >>
  `a.at + 1 < p.code_len` by fs[code_ok_def] >>
  asm_rewrite_tac[] >> qpat_x_assum `EL _ _ = i` kall_tac >>
  Cases_on `i` >> TRY (fs[sins_def] >> NO_TAC) >>
  FIRST (map (fn th => drule_all th >> disch_then (qspecl_then [`w`, `fo`, `host`] strip_assume_tac) >>
                       qexists_tac `r'` >> fs[] >> NO_TAC)
             [sins_li, sins_mov, sins_alu, sins_load, sins_store, sins_jmp])
QED

(* ---- Straight-line code ---- *)

(* Where symbolic running stops: an instruction that branches, calls, returns, halts or calls the host, or a jump back. *)
Definition is_stop_def:
  is_stop pc i <=>
    case i of
      Bnz _ _ => T | Jal _ _ => T | Jr _ => T | Halt _ => T | Host _ => T | HostIo _ => T | Jmp t => t <= pc | _ => F
End

(* Just before a test: the instructions from pc to the next bnz only write the registers frc uses for working out a comparison.
   Where the machine stops is a choice that nothing proved depends on. *)
Definition scratch_write_def:
  scratch_write i <=>
    case i of
      Li d _ => MEM d [4; 12; 13] | Mov d _ => MEM d [4; 12; 13] | Alu _ d _ _ => MEM d [4; 12; 13]
    | Load _ d _ _ => MEM d [4; 12; 13] | _ => F
End

Definition prelude_def:
  (prelude code pc 0 <=> F) /\
  (prelude code pc (SUC k) <=>
     pc < LENGTH code /\
     case EL pc code of Bnz _ _ => T | i => scratch_write i /\ prelude code (pc + 1) k)
End

Definition soft_def:
  soft code pc <=> pc < LENGTH code /\ (case EL pc code of Bnz _ _ => F | _ => prelude code pc 4)
End

(* Runs straight-line code until a stop, or until just before a test, but not at the instruction it starts from. *)
Definition srun1_def:
  (srun1 0 first code data sp lo a = NONE) /\
  (srun1 (SUC n) first code data sp lo a =
     if a.at < LENGTH code then
       if is_stop a.at (EL a.at code) \/ (first /\ soft code a.at) then SOME a
       else case sins (LENGTH code) data sp lo a (EL a.at code) of
              SOME a' => srun1 n T code data sp lo a'
            | NONE => NONE
     else NONE)
End

Definition srun_def:
  (srun 0 code data sp lo a = NONE) /\
  (srun (SUC n) code data sp lo a = srun1 n F code data sp lo a)
End

Theorem srun1_ok:
  !n first code data sp lo a a' p r m (w:'w) fo host.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ srun1 n first code data sp lo a = SOME a' ==>
    ?k r' m'. nrun fo host p k (m, w) = (m', w) /\ ext r a.kn r' a'.kn /\ mrel data sp lo r' a' m' /\ ast_wf sp a' /\
              frame_ok p data sp lo r' /\ a'.at < LENGTH code
Proof
  Induct >> simp[srun1_def] >> rpt gen_tac >> strip_tac >>
  Cases_on `a.at < LENGTH code` >> fs[] >>
  Cases_on `is_stop a.at (EL a.at code) \/ (first /\ soft code a.at)` >> fs[]
  >> TRY (gvs[] >> qexists_tac `0` >> qexists_tac `r` >> simp[nrun_def] >> irule ext_refl >> fs[mrel_def, ast_wf_def] >> NO_TAC) >>
  Cases_on `sins (LENGTH code) data sp lo a (EL a.at code)` >> fs[] >> rename1 `sins _ _ _ _ _ _ = SOME b` >>
  qspecl_then [`p`, `code`, `data`, `sp`, `lo`, `a`, `EL a.at code`, `b`, `r`, `m`, `w`, `fo`, `host`] mp_tac sins_ok >>
  simp[] >> strip_tac >>
  Cases_on `nstep fo host p (m, w)` >> fs[] >> rename1 `nstep _ _ _ _ = (m1, w1)` >> gvs[] >>
  first_x_assum drule_all >> disch_then (qspecl_then [`w`, `fo`, `host`] strip_assume_tac) >>
  qexists_tac `SUC k` >> qexists_tac `r''` >> qexists_tac `m'` >> simp[nrun_def] >> metis_tac[ext_trans]
QED

Theorem srun_ok:
  !n code data sp lo a a' p r m (w:'w) fo host.
    code_ok p code /\ frame_ok p data sp lo r /\ mrel data sp lo r a m /\ ast_wf sp a /\ srun n code data sp lo a = SOME a' ==>
    ?k r' m'. nrun fo host p k (m, w) = (m', w) /\ ext r a.kn r' a'.kn /\ mrel data sp lo r' a' m' /\ ast_wf sp a' /\
              frame_ok p data sp lo r' /\ a'.at < LENGTH code
Proof
  Cases >> simp[srun_def] >> rpt strip_tac >> drule_all srun1_ok >> simp[]
QED

(* ---- Branches ---- *)

(* Comparisons that hold exactly when x is not 0 (with T), or exactly when it is 0 (with F), from how x was defined. *)
Definition def_lits_def:
  def_lits c (x:lin) =
    case x of
      ([(k, 1)], 0) =>
        (case ALOOKUP c.tbl k of
           SOME (OLe, [y]) => [(LLe y, T)]
         | SOME (OEq, [y]) => [(LEq y, T)]
         | SOME (OAlu Xor, [y; z]) => if within c.rng (-umax) umax (lsub y z) then [(LEq (lsub y z), F)] else []
         | _ => [])
    | ([(k, -1)], 1) =>
        (case ALOOKUP c.tbl k of
           SOME (OLe, [y]) => [(LLe y, F)]
         | SOME (OEq, [y]) => [(LEq y, F)]
         | _ => [])
    | _ => []
End

Definition assume_all_def:
  (assume_all c [] (nz:bool) = c) /\
  (assume_all c ((l, p)::ls) nz =
     let (rg, fs) = assume c.rng c.lits (l, p = nz) in assume_all (c with <| rng := rg ; lits := fs |>) ls nz)
End

(* What is known after the machine went one way at a bnz on x: taken means x was not 0. That x is 0 when the word is 0 needs x to be
   less than 2^64 either way. *)
Definition branch_def:
  branch c x taken =
    if taken \/ within c.rng (-umax) umax x then assume_all c ((LEq x, F)::def_lits c x) taken else c
End

Theorem xor_zero:
  !a b:word64. (a ?? b = 0w) <=> (a = b)
Proof
  blastLib.BBLAST_TAC
QED

Theorem def_lits_ok:
  !c x r. ctx_ok r c ==> EVERY (\(l, p). holds r l = (p <=> lval r x <> 0)) (def_lits c x)
Proof
  rpt strip_tac >> simp[def_lits_def] >> rpt (CASE_TAC >> simp[]) >> gvs[] >>
  imp_res_tac ALOOKUP_MEM >> fs[ctx_ok_def, tbl_ok_def, EVERY_MEM] >> res_tac >> fs[opval_def] >>
  simp[holds_def, lval_def, tval_def] >> rw[] >> fs[alu_eval_def] >>
  TRY intLib.ARITH_TAC >>
  rename1 `within c.rng _ _ (lsub y z)` >> drule_all within_ok >> simp[] >> strip_tac >>
  qspecl_then [`lval r y`, `lval r z`] mp_tac i2w_eq >> impl_tac >- (fs[umax_def] >> intLib.ARITH_TAC) >> strip_tac >>
  `(w2i ((i2w (lval r y) : word64) ?? i2w (lval r z)) = 0) <=> ((i2w (lval r y) : word64) = i2w (lval r z))` by
    simp[integer_wordTheory.w2i_eq_0, xor_zero] >>
  fs[]
QED

Theorem assume_all_ok:
  !ls c nz r. ctx_ok r c /\ EVERY (\(l, p). holds r l = (p <=> nz)) ls ==>
    ctx_ok r (assume_all c ls nz) /\ (assume_all c ls nz).tbl = c.tbl /\ (assume_all c ls nz).next = c.next
Proof
  Induct >> simp[assume_all_def] >> rpt gen_tac >> PairCases_on `h` >> simp[assume_all_def] >> strip_tac >>
  Cases_on `assume c.rng c.lits (h0, h1 <=> nz)` >> rename1 `_ = (rg, fs')` >> simp[] >>
  first_x_assum (qspecl_then [`c with <| rng := rg ; lits := fs' |>`, `nz`, `r`] mp_tac) >>
  impl_tac >- (fs[ctx_ok_def] >> drule_all assume_ok >> simp[]) >> simp[]
QED

Theorem branch_nz:
  !c x r. ctx_ok r c /\ ((i2w (lval r x) : word64) = 0w ==> within c.rng (-umax) umax x) ==>
    ((i2w (lval r x) : word64) <> 0w <=> lval r x <> 0)
Proof
  rpt strip_tac >> Cases_on `(i2w (lval r x) : word64) = 0w` >> fs[]
  >- (drule_all within_rng >> strip_tac >>
      qspecl_then [`lval r x`, `0`] mp_tac i2w_eq >> impl_tac >- (fs[umax_def] >> intLib.ARITH_TAC) >>
      fs[integer_wordTheory.i2w_0]) >>
  strip_tac >> fs[integer_wordTheory.i2w_0]
QED

Theorem branch_ok:
  !c x taken r. ctx_ok r c /\ (taken <=> (i2w (lval r x) : word64) <> 0w) ==>
    ctx_ok r (branch c x taken) /\ (branch c x taken).tbl = c.tbl /\ (branch c x taken).next = c.next
Proof
  rpt gen_tac >> strip_tac >> gvs[branch_def] >> IF_CASES_TAC >> simp[] >>
  `(i2w (lval r x) : word64) <> 0w <=> lval r x <> 0` by (irule branch_nz >> fs[] >> metis_tac[]) >>
  qspecl_then [`(LEq x, F)::def_lits c x`, `c`, `(i2w (lval r x) : word64) <> 0w`, `r`] mp_tac assume_all_ok >>
  impl_tac >- (fs[holds_def] >> drule def_lits_ok >> disch_then (qspec_then `x` mp_tac) >>
               match_mp_tac EVERY_MONOTONIC >> Cases >> simp[]) >>
  simp[]
QED

(* ---- Ways that cannot happen ---- *)

(* A comparison of numbers alone, known to go the other way than it does. *)
Definition lit_const_bad_def:
  lit_const_bad ((l, b) : lit # bool) <=>
    case l of
      LLe x => (case lnum x of SOME k => ((k <= 0) <=> ~b) | NONE => F)
    | LEq x => (case lnum x of SOME k => ((k = 0) <=> ~b) | NONE => F)
End

Definition infeasible_def:
  infeasible c <=> EXISTS lit_const_bad c.lits
End

Theorem infeasible_ok:
  !c r. infeasible c ==> ~ctx_ok r c
Proof
  rw[infeasible_def, ctx_ok_def, lits_ok_def, EXISTS_MEM, EVERY_MEM] >> spose_not_then strip_assume_tac >>
  first_x_assum drule >> PairCases_on `e` >> simp[] >> Cases_on `e0` >> fs[lit_const_bad_def, holds_def] >>
  rename1 `lnum p` >> Cases_on `lnum p` >> fs[] >> drule lnum_some >> disch_then (qspec_then `r` assume_tac) >> fs[] >>
  Cases_on `e1` >> fs[]
QED
