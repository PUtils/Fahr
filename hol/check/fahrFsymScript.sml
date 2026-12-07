(* Fahr's expressions worked out on sums, as the definition works them out on numbers.

   An integer is a sum, with a mark that says whether the sum's lowest 64-bit value stands for Undefined, as it does in panic i64. A bool is a
   formula of comparisons. Each is what the definition gives, for every value of the atoms that what is known allows, whenever the definition
   gives anything. *)
Theory fahrFsym
Ancestors
  fahrSym fahrMach machine fahrInt fahr integer_word words integer list alist
Libs
  wordsLib intLib

Datatype: bf = BLin lin | BLit lit | BNot bf | BAnd bf bf | BOr bf bf
End

Datatype: sv = SInt lin bool | SBool bf
End

Definition bval_def:
  (bval r (BLin x) <=> lval r x <> 0) /\
  (bval r (BLit l) <=> holds r l) /\
  (bval r (BNot f) <=> ~bval r f) /\
  (bval r (BAnd f g) <=> bval r f /\ bval r g) /\
  (bval r (BOr f g) <=> bval r f \/ bval r g)
End

Definition vof_def:
  vof r x u = if u /\ lval r x = imin then Undefined else Num (lval r x)
End

Definition svrel_def:
  (svrel r (SInt x u) v <=> v = vof r x u) /\
  (svrel r (SBool f) v <=> v = Bool (bval r f))
End

Definition bf_below_def:
  (bf_below n (BLin x) <=> below n x) /\
  (bf_below n (BLit l) <=> lit_below n l) /\
  (bf_below n (BNot f) <=> bf_below n f) /\
  (bf_below n (BAnd f g) <=> bf_below n f /\ bf_below n g) /\
  (bf_below n (BOr f g) <=> bf_below n f /\ bf_below n g)
End

Definition sv_below_def:
  (sv_below n (SInt x u) <=> below n x) /\ (sv_below n (SBool f) <=> bf_below n f)
End

Definition env_rel_def:
  env_rel r (env : (string # sv) list) (s : 'w fahr$state) <=> EVERY (\(x, v). ?w. ALOOKUP s.vars x = SOME w /\ svrel r v w) env
End

Definition env_below_def:
  env_below n (env : (string # sv) list) <=> EVERY (\(x, v). sv_below n v) env
End

(* ---- Atoms keep their values ---- *)

Theorem lit_same[local]:
  !l n r r'. same_below n r r' /\ lit_below n l ==> holds r' l = holds r l
Proof
  Cases >> rw[fahrSymTheory.holds_def, lit_below_def] >> drule_all lval_same >> simp[]
QED

Theorem bval_same:
  !f n r r'. same_below n r r' /\ bf_below n f ==> bval r' f = bval r f
Proof
  Induct >> rw[bval_def, bf_below_def] >> TRY (drule_all lval_same >> simp[] >> NO_TAC) >>
  TRY (drule_all lit_same >> simp[] >> NO_TAC) >> res_tac >> simp[]
QED

Theorem svrel_same:
  !v n r r' w. same_below n r r' /\ sv_below n v ==> (svrel r' v w <=> svrel r v w)
Proof
  Cases >> rw[svrel_def, sv_below_def, vof_def] >> imp_res_tac lval_same >> imp_res_tac bval_same >> fs[]
QED

Theorem env_rel_same:
  !env n r r' s. same_below n r r' /\ env_below n env /\ env_rel r env s ==> env_rel r' env s
Proof
  rw[env_rel_def, env_below_def, EVERY_MEM] >> PairCases_on `e` >> res_tac >> fs[] >>
  qspecl_then [`e1`, `n`, `r`, `r'`, `w`] mp_tac svrel_same >> simp[]
QED

Theorem lit_below_mono[local]:
  !l n m. lit_below n l /\ n <= m ==> lit_below m l
Proof
  Cases >> rw[lit_below_def] >> irule below_mono >> qexists_tac `n` >> simp[]
QED

Theorem bf_below_mono:
  !f n m. bf_below n f /\ n <= m ==> bf_below m f
Proof
  Induct >> rw[bf_below_def] >> TRY (irule below_mono >> qexists_tac `n` >> simp[] >> NO_TAC) >>
  TRY (irule lit_below_mono >> qexists_tac `n` >> simp[] >> NO_TAC) >> res_tac
QED

Theorem sv_below_mono:
  !v n m. sv_below n v /\ n <= m ==> sv_below m v
Proof
  Cases >> rw[sv_below_def] >- (irule below_mono >> qexists_tac `n` >> simp[]) >>
  irule bf_below_mono >> qexists_tac `n` >> simp[]
QED

Theorem env_below_mono:
  !env n m. env_below n env /\ n <= m ==> env_below m env
Proof
  rw[env_below_def, EVERY_MEM] >> PairCases_on `e` >> res_tac >> fs[] >> irule sv_below_mono >> qexists_tac `n` >> simp[]
QED

(* ---- Putting a value in a destination ---- *)

Definition sput_def:
  sput c d v =
    case v of
      SInt x u =>
        if ~u then (if within c.rng (from d) (to d - 1) x then SOME (SInt x F) else NONE)
        else if holds_undefined d /\ d.ity = I64 /\ within c.rng imin (to d - 1) x then SOME (SInt x T) else NONE
    | SBool f => NONE
End

Theorem from_undef_i64[local]:
  !d. holds_undefined d /\ d.ity = I64 ==> from d = imin + 1 /\ d.range = NONE
Proof
  rw[from_def, holds_undefined_def] >> simp[low_def, signed_def, half_def, imin_def]
QED

Theorem sput_ok:
  !c d v v' r w w' n. ctx_ok r c /\ sput c d v = SOME v' /\ svrel r v w /\ put d w = Done w' n ==> svrel r v' w' /\ v' = v
Proof
  rpt gen_tac >> strip_tac >> Cases_on `v` >> fs[sput_def] >> rename1 `SInt x u` >>
  `within c.rng (if u then imin else from d) (to d - 1) x /\ (u ==> holds_undefined d /\ d.ity = I64) /\ v' = SInt x u` by
    (Cases_on `u` >> fs[] >> qpat_x_assum `_ = SOME v'` mp_tac >> rw[]) >>
  gvs[svrel_def, vof_def] >> drule_all within_rng >> strip_tac >>
  Cases_on `u` >> fs[]
  >- (drule from_undef_i64 >> strip_tac >> Cases_on `lval r x = imin` >> fs[put_def] >> gvs[] >>
      `fit d (lval r x) = Fits (lval r x)` by (irule fit_inside >> intLib.ARITH_TAC) >> gvs[]) >>
  `fit d (lval r x) = Fits (lval r x)` by (irule fit_inside >> intLib.ARITH_TAC) >> gvs[put_def]
QED

(* ---- Arithmetic ---- *)

Definition sarith_def:
  sarith c f x y =
    case f of
      Plus => SOME (ladd x y, c)
    | Minus => SOME (lsub x y, c)
    | Times =>
        (case lnum x of
           SOME k => SOME (lscale k y, c)
         | NONE => case lnum y of
                     SOME k => SOME (lscale k x, c)
                   | NONE => let (a, c') = define c OMul [x; y] NONE in SOME (latom a, c'))
    | _ => NONE
End

(* The machine's checked operation for f, which gives the lowest 64-bit value for Undefined. *)
Definition checked_op_def:
  (checked_op Plus = SOME Cadd) /\ (checked_op Minus = SOME Csub) /\ (checked_op Times = SOME Cmul) /\ (checked_op _ = NONE)
End

(* An operation in panic i64 whose result is not known to fit, or whose sides could be Undefined. *)
Definition schecked_def:
  schecked c h d f x y u v =
    case checked_op f of
      SOME g =>
        if h = Each /\ holds_undefined (inner d) /\ (inner d).ity = I64 /\
           within c.rng (if u then imin else imin + 1) imax x /\ within c.rng (if v then imin else imin + 1) imax y
        then let (a, c') = define c (OAlu g) [x; y] (SOME (imin, imax)) in SOME (SInt (latom a) T, c')
        else NONE
    | NONE => NONE
End

Definition scompute_def:
  scompute c h d f va vb =
    case (va, vb) of
      (SInt x u, SInt y v) =>
        if ~u /\ ~v then
          (case sarith c f x y of
             SOME (z, c1) =>
               (case h of
                  End => SOME (SInt z F, c1)
                | Each => (case sput c1 (inner d) (SInt z F) of SOME w => SOME (w, c1) | NONE => schecked c h d f x y u v))
           | NONE => NONE)
        else schecked c h d f x y u v
    | _ => NONE
End

Theorem sput_same:
  !c d v v'. sput c d v = SOME v' ==> v' = v
Proof
  rw[sput_def] >> gvs[AllCaseEqs()]
QED

Theorem sarith_ok:
  !c f x y z c' r. ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ sarith c f x y = SOME (z, c') ==>
    ?r'. ext r c r' c' /\ below c'.next z /\ arith f (lval r x) (lval r y) = SOME (lval r' z)
Proof
  rpt gen_tac >> strip_tac >> Cases_on `f` >> fs[sarith_def] >> gvs[]
  >- (qexists_tac `r` >> simp[ext_refl, arith_def] >> fs[below_ops])
  >- (qexists_tac `r` >> simp[ext_refl, arith_def] >> fs[below_ops]) >>
  Cases_on `lnum x` >> fs[] >> gvs[]
  >- (Cases_on `lnum y` >> fs[] >> gvs[]
      >- (Cases_on `define c OMul [x; y] NONE` >> rename1 `define _ _ _ _ = (aa, cc)` >> fs[] >>
          qspecl_then [`c`, `OMul`, `[x; y]`, `NONE`, `aa`, `cc`, `r`] mp_tac define_ok >> simp[in_rng_def] >>
          strip_tac >> gvs[] >> qexists_tac `r'` >> simp[opval_def, arith_def] >> simp[below_def, latom_def]) >>
      qexists_tac `r` >> imp_res_tac lnum_some >> simp[ext_refl, arith_def, below_ops] >>
      metis_tac[integerTheory.INT_MUL_COMM]) >>
  qexists_tac `r` >> imp_res_tac lnum_some >> simp[ext_refl, arith_def, below_ops]
QED

Theorem inner_i64:
  !d. holds_undefined (inner d) /\ (inner d).ity = I64 ==>
    inner d = <| mode := SOME Panic ; ity := I64 ; range := NONE |> /\
    !n. fit (inner d) n = if imin < n /\ n <= imax then Fits n else Undef
Proof
  gen_tac >> strip_tac >>
  `inner d = <| mode := SOME Panic ; ity := I64 ; range := NONE |>` by
    (fs[inner_def, holds_undefined_def] >> rw[] >> fs[fahrIntTheory.dest_component_equality]) >>
  fs[fit_panic_i64, imin_def, imax_def] >> rw[] >> intLib.ARITH_TAC
QED

Theorem checked_word:
  !g f a b. checked_op f = SOME g /\ imin <= a /\ a <= imax /\ imin <= b /\ b <= imax ==>
    alu_eval g (i2w a) (i2w b) : word64 =
      if a = imin \/ b = imin then INT_MINw
      else case arith f a b of
             SOME n => if imin < n /\ n <= imax then i2w n else INT_MINw
           | NONE => 0w
Proof
  rpt gen_tac >> strip_tac >> `w2i (i2w a : word64) = a /\ w2i (i2w b : word64) = b` by fs[w2i_i2w64] >>
  `!v. imin <= v /\ v <= imax ==> ((i2w v : word64) = INT_MINw <=> v = imin)` by
    (rpt strip_tac >> eq_tac >> strip_tac
     >- (qpat_x_assum `_ = INT_MINw` (mp_tac o AP_TERM ``w2i : word64 -> int``) >> pure_rewrite_tac[w2i_min] >> fs[w2i_i2w64])
     >> gvs[] >> simp[imin_def] >> EVAL_TAC) >>
  Cases_on `f` >> fs[checked_op_def] >> gvs[] >> simp[alu_eval_def, checked_def, undefined_word_def, arith_def] >>
  rw[] >> gvs[] >> rpt (qpat_x_assum `!v. _` kall_tac) >> fs[imin_def, imax_def] >>
  CCONTR_TAC >> fs[] >> intLib.ARITH_TAC
QED

Theorem w2i_min_lit:
  w2i (0x8000000000000000w : word64) = imin
Proof
  simp[imin_def] >> EVAL_TAC
QED

Theorem w2i_is_min:
  !q:word64. w2i q = imin <=> q = INT_MINw
Proof
  gen_tac >> eq_tac >> strip_tac
  >- (qpat_x_assum `w2i q = imin` (mp_tac o AP_TERM ``i2w : int -> word64``) >> simp[integer_wordTheory.i2w_w2i] >>
      strip_tac >> simp[imin_def] >> EVAL_TAC) >>
  pop_assum SUBST1_TAC >> ACCEPT_TAC w2i_min
QED

Theorem schecked_ok:
  !c h d f x y u v z c' r.
    ctx_ok r c /\ ctx_wf c /\ below c.next x /\ below c.next y /\ schecked c h d f x y u v = SOME (z, c') ==>
    ?r'. ext r c r' c' /\ sv_below c'.next z /\
         !w n. compute h d f (vof r x u) (vof r y v) = Done w n ==> svrel r' z w
Proof
  rpt gen_tac >> strip_tac >> fs[schecked_def] >> Cases_on `checked_op f` >> fs[] >> rename1 `checked_op f = SOME g` >>
  Cases_on `define c (OAlu g) [x; y] (SOME (imin, imax))` >> fs[] >> gvs[] >>
  qspecl_then [`c`, `OAlu g`, `[x; y]`, `SOME (imin, imax)`, `q`, `c'`, `r`] mp_tac define_ok >>
  simp[in_rng_def, opval_def, w2i_bounds] >> strip_tac >>
  qexists_tac `r'` >> simp[sv_below_def, svrel_def, vof_def, below_def, latom_def, lval_def, tval_def] >>
  rpt gen_tac >> strip_tac >>
  drule_all inner_i64 >> strip_tac >>
  imp_res_tac within_rng >>
  `imin <= lval r x /\ lval r x <= imax /\ imin <= lval r y /\ lval r y <= imax` by
    (Cases_on `u` >> Cases_on `v` >> fs[] >> intLib.ARITH_TAC) >>
  qspecl_then [`g`, `f`, `lval r x`, `lval r y`] mp_tac checked_word >> impl_tac >- fs[] >> strip_tac >>
  `!q. w2i (q : word64) = imin <=> q = INT_MINw` by simp[w2i_is_min] >>
  `(~u ==> lval r x <> imin) /\ (~v ==> lval r y <> imin)` by (Cases_on `u` >> Cases_on `v` >> fs[] >> intLib.ARITH_TAC) >>
  `!q. arith f q (lval r y) <> NONE /\ arith f (lval r x) q <> NONE /\ arith f 0 q <> NONE` by
    (Cases_on `f` >> fs[checked_op_def, arith_def]) >>
  `f <> Divide /\ f <> Remainder` by (Cases_on `f` >> fs[checked_op_def]) >>
  `!t a b. opr t f a b = arith f a b` by (Cases_on `f` >> fs[checked_op_def, opr_def]) >>
  Cases_on `u` >> Cases_on `v` >> Cases_on `lval r x = imin` >> Cases_on `lval r y = imin` >>
  fs[vof_def, compute_def, after_def] >> gvs[] >>
  TRY (Cases_on `arith f (lval r x) (lval r y)` >> fs[]) >>
  fs[put_def, holds_undefined_def, signed_def, fit_panic_i64] >>
  qpat_x_assum `_ = Done _ _` mp_tac >> rw[] >> fs[w2i_min, w2i_min_lit] >>
  TRY (rename1 `arith f _ _ = SOME nn` >> `w2i (i2w nn : word64) = nn` by (irule w2i_i2w64 >> fs[imin_def, imax_def] >> intLib.ARITH_TAC) >>
       fs[]) >>
  TRY (rename1 `i2w nn = 0x8000000000000000w` >>
       `w2i (i2w nn : word64) = imin` by (qpat_x_assum `i2w nn = _` SUBST1_TAC >> rewrite_tac[w2i_min_lit])) >>
  fs[imin_def, imax_def] >> intLib.ARITH_TAC
QED

Theorem scompute_ok:
  !c h d f va vb z c' r.
    ctx_ok r c /\ ctx_wf c /\ sv_below c.next va /\ sv_below c.next vb /\ scompute c h d f va vb = SOME (z, c') ==>
    ?r'. ext r c r' c' /\ sv_below c'.next z /\
         !a b w n. svrel r va a /\ svrel r vb b /\ compute h d f a b = Done w n ==> svrel r' z w
Proof
  rpt gen_tac >> strip_tac >> Cases_on `va` >> Cases_on `vb` >> fs[scompute_def, sv_below_def, svrel_def] >>
  Cases_on `~b /\ ~b'` >> fs[]
  >- (Cases_on `sarith c f p p'` >> fs[] >> rename1 `sarith _ _ _ _ = SOME pp` >> Cases_on `pp` >> rename1 `sarith _ _ _ _ = SOME (zz, cc)` >> fs[] >>
      drule_all sarith_ok >> strip_tac >>
      `!t a b. opr t f a b = arith f a b` by (Cases_on `f` >> fs[sarith_def, opr_def]) >>
      `!w n. compute h d f (vof r p F) (vof r p' F) = after h d (Num (lval r' zz))` by simp[compute_def, vof_def] >>
      Cases_on `h` >> fs[after_def]
      >- (Cases_on `sput cc (inner d) (SInt zz F)` >> fs[]
          >- (drule_all schecked_ok >> strip_tac >> qexists_tac `r''` >> fs[] >> rpt strip_tac >>
              qpat_x_assum `!w n. _ ==> svrel _ _ _` (qspecl_then [`w`, `n`] mp_tac) >> fs[]) >>
          rename1 `sput cc (inner d) (SInt zz F) = SOME ww` >> `ww = SInt zz F` by metis_tac[sput_same] >> gvs[] >>
          qexists_tac `r'` >> fs[sv_below_def] >> rpt strip_tac >> gvs[] >> fs[ext_def] >>
          qspecl_then [`c'`, `inner d`, `SInt zz F`, `SInt zz F`, `r'`, `Num (lval r' zz)`, `w`, `n`] mp_tac sput_ok >>
          simp[svrel_def, vof_def]) >>
      gvs[] >> qexists_tac `r'` >> fs[svrel_def, vof_def, sv_below_def]) >>
  gvs[] >> drule_all schecked_ok >> strip_tac >> qexists_tac `r'` >> fs[]
QED

(* ---- Expressions ---- *)

Definition cmp_lit_def:
  (cmp_lit Equal x y = LEq (lsub x y)) /\
  (cmp_lit Less x y = LLe (ladd (lsub x y) (lconst 1))) /\
  (cmp_lit AtMost x y = LLe (lsub x y))
End

Definition seval_def:
  (seval c h env d (Const i) = SOME (SInt (lconst i) F, c)) /\
  (seval c h env d (Var n) =
     case n of Local x => (case ALOOKUP env x of SOME v => SOME (v, c) | NONE => NONE) | _ => NONE) /\
  (seval c h env d (Bin f a b) =
     case seval c h env d a of
       SOME (va, c1) => (case seval c1 h env d b of SOME (vb, c2) => scompute c2 h d f va vb | NONE => NONE)
     | NONE => NONE) /\
  (seval c h env d (Cast cd bd e) =
     case seval c h env bd e of
       SOME (v, c1) => (case sput c1 bd v of SOME v1 => (case sput c1 cd v1 of SOME v2 => SOME (v2, c1) | NONE => NONE) | NONE => NONE)
     | NONE => NONE) /\
  (seval c h env d (BoolConst b) = SOME (SBool (BLin (lconst (if b then 1 else 0))), c)) /\
  (seval c h env d (Compare f cd a b) =
     case seval c h env cd a of
       SOME (va, c1) =>
         (case sput c1 cd va of
            SOME (SInt x u) =>
              (case seval c1 h env cd b of
                 SOME (vb, c2) => (case sput c2 cd vb of SOME (SInt y v) => SOME (SBool (BLit (cmp_lit f x y)), c2) | _ => NONE)
               | NONE => NONE)
          | _ => NONE)
     | NONE => NONE) /\
  (seval c h env d (In cd e lo hi) =
     case seval c h env cd e of
       SOME (v, c1) =>
         (case sput c1 cd v of
            SOME (SInt x u) => SOME (SBool (BAnd (BLit (LLe (lsub (lconst lo) x))) (BLit (LLe (ladd (lsub x (lconst hi)) (lconst 1))))), c1)
          | _ => NONE)
     | NONE => NONE) /\
  (seval c h env d (IsUndefined cd e) =
     case seval c h env cd e of
       SOME (v, c1) =>
         (case sput c1 cd v of
            SOME (SInt x u) => SOME (SBool (if u then BLit (LEq (lsub x (lconst imin))) else BLin (lconst 0)), c1)
          | _ => NONE)
     | NONE => NONE) /\
  (seval c h env d (Not a) =
     case seval c h env d a of SOME (SBool f, c1) => SOME (SBool (BNot f), c1) | _ => NONE) /\
  (seval c h env d (And a b) =
     case seval c h env d a of
       SOME (SBool f, c1) => (case seval c1 h env d b of SOME (SBool g, c2) => SOME (SBool (BAnd f g), c2) | _ => NONE)
     | _ => NONE) /\
  (seval c h env d (Or a b) =
     case seval c h env d a of
       SOME (SBool f, c1) => (case seval c1 h env d b of SOME (SBool g, c2) => SOME (SBool (BOr f g), c2) | _ => NONE)
     | _ => NONE) /\
  (seval c h env d _ = NONE)
End

(* ---- Expressions, proved ---- *)

Theorem cmp_lit_ok:
  !f x y r. compare f (Num (lval r x)) (Num (lval r y)) = Done (Bool (holds r (cmp_lit f x y))) 0
Proof
  Cases >> simp[compare_def, cmp_lit_def, fahrSymTheory.holds_def] >> rpt gen_tac >> intLib.ARITH_TAC
QED

Theorem ext_env[local]:
  !r c r' c' env s. ext r c r' c' /\ env_below c.next env /\ env_rel r env s ==>
    env_rel r' env s /\ env_below c'.next env
Proof
  rw[ext_def] >- (irule env_rel_same >> qexistsl_tac [`c.next`, `r`] >> simp[]) >>
  irule env_below_mono >> qexists_tac `c.next` >> simp[]
QED

Theorem svrel_ext[local]:
  !r c r' c' v w. ext r c r' c' /\ sv_below c.next v /\ svrel r v w ==> svrel r' v w /\ sv_below c'.next v
Proof
  rw[ext_def] >- (qspecl_then [`v`, `c.next`, `r`, `r'`, `w`] mp_tac svrel_same >> simp[]) >>
  irule sv_below_mono >> qexists_tac `c.next` >> simp[]
QED

Theorem bval_ext[local]:
  !r c r' c' f. ext r c r' c' /\ bf_below c.next f ==> bval r' f = bval r f
Proof
  rw[ext_def] >> irule bval_same >> qexists_tac `c.next` >> simp[]
QED

Theorem sput_below[local]:
  !c d v v' n. sput c d v = SOME v' /\ sv_below n v ==> sv_below n v'
Proof
  rw[sput_def] >> gvs[AllCaseEqs(), sv_below_def]
QED

Theorem svrel_num:
  !r x u i. svrel r (SInt x u) (Num i) ==> i = lval r x
Proof
  rw[svrel_def, vof_def] >> pop_assum mp_tac >> rw[]
QED

Theorem seval_ok:
  !e c h env d v c' r s.
    ctx_ok r c /\ ctx_wf c /\ env_below c.next env /\ env_rel r env s /\ seval c h env d e = SOME (v, c') ==>
    ?r'. ext r c r' c' /\ sv_below c'.next v /\ !w n. eval h s d e = Done w n ==> svrel r' v w
Proof
  Induct >> rpt gen_tac >> strip_tac
  >~ [`Const`]
  >- (fs[seval_def] >> gvs[] >> qexists_tac `r` >> fs[ext_refl, sv_below_def, below_ops, eval_def, svrel_def, vof_def])
  >~ [`Var`]
  >- (fs[seval_def] >> Cases_on `n` >> fs[] >> Cases_on `ALOOKUP env s'` >> fs[] >> gvs[] >> qexists_tac `r` >> fs[ext_refl] >>
      imp_res_tac ALOOKUP_MEM >> fs[env_rel_def, env_below_def, EVERY_MEM] >> res_tac >> fs[] >>
      simp[eval_def, lookup_def] >> rpt strip_tac >> gvs[])
  >~ [`Bin`]
  >- (rename [`seval c0 h env d0 (Bin f a b) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env d0 a` >> fs[] >> rename1 `seval c0 h env d0 a = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env d0 a = SOME (va, c1)` >> fs[] >>
      Cases_on `seval c1 h env d0 b` >> fs[] >> rename1 `seval c1 h env d0 b = SOME pb` >> Cases_on `pb` >>
      rename1 `seval c1 h env d0 b = SOME (vb, c2)` >> fs[] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d a = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r c0 r1 c1` >>
      drule_all ext_env >> strip_tac >>
      `ctx_ok r1 c1 /\ ctx_wf c1` by fs[ext_def] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d b = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r1 c1 r2 c2` >>
      `ctx_ok r2 c2 /\ ctx_wf c2` by fs[ext_def] >>
      `sv_below c2.next va` by (fs[ext_def] >> irule sv_below_mono >> qexists_tac `c1.next` >> simp[]) >>
      drule_all scompute_ok >> strip_tac >> rename1 `ext r2 c2 r3 c9` >> qexists_tac `r3` >> simp[] >>
      conj_tac >- (`ext r c0 r2 c2` by (qspecl_then [`r`, `c0`, `r1`, `c1`, `r2`, `c2`] mp_tac ext_trans >> fs[]) >>
                   qspecl_then [`r`, `c0`, `r2`, `c2`, `r3`, `c9`] mp_tac ext_trans >> fs[]) >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s d0 a` >> simp[bind_def] >> rename1 `eval h s d0 a = Done wa na` >>
      Cases_on `eval h s d0 b` >> simp[bind_def] >> rename1 `eval h s d0 b = Done wb nb` >>
      Cases_on `compute h d0 f wa wb` >> simp[] >> strip_tac >>
      `svrel r1 va wa /\ svrel r2 vb wb` by fs[] >>
      `svrel r2 va wa` by (qspecl_then [`r1`, `c1`, `r2`, `c2`, `va`, `wa`] mp_tac svrel_ext >> fs[]) >>
      qpat_x_assum `!a b w n. _ ==> svrel r3 _ _` (qspecl_then [`wa`, `wb`] mp_tac) >> fs[])
  >~ [`Cast`]
  >- (rename [`seval c0 h env d0 (Cast dc db e) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env db e` >> fs[] >> rename1 `seval c0 h env db e = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env db e = SOME (va, c1)` >> fs[] >>
      Cases_on `sput c1 db va` >> fs[] >> Cases_on `sput c1 dc x` >> fs[] >> gvs[] >>
      imp_res_tac sput_same >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ ==> _` drule_all >> strip_tac >> qexists_tac `r'` >> simp[] >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s db e` >> simp[bind_def] >>
      rename1 `eval h s db e = Done wa na` >>
      Cases_on `put db wa` >> simp[bind_def] >> rename1 `put db wa = Done wb nb` >>
      Cases_on `put dc wb` >> simp[bind_def] >> strip_tac >> gvs[] >>
      `ctx_ok r' c1` by fs[ext_def] >> qpat_x_assum `put db _ = _` assume_tac >>
      drule_all sput_ok >> strip_tac >> drule_all sput_ok >> simp[])
  >~ [`BoolConst`]
  >- (fs[seval_def] >> gvs[] >> qexists_tac `r` >>
      fs[ext_refl, sv_below_def, bf_below_def, below_ops, eval_def, svrel_def, bval_def] >> rw[])
  >~ [`Compare`]
  >- (rename [`seval c0 h env d0 (Compare f dc a b) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env dc a` >> fs[] >> rename1 `seval c0 h env dc a = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env dc a = SOME (va, c1)` >> fs[] >>
      Cases_on `sput c1 dc va` >> fs[] >> rename1 `sput c1 dc va = SOME xa` >> Cases_on `xa` >> fs[] >>
      rename1 `sput c1 dc va = SOME (SInt x u)` >>
      Cases_on `seval c1 h env dc b` >> fs[] >> rename1 `seval c1 h env dc b = SOME pb` >> Cases_on `pb` >>
      rename1 `seval c1 h env dc b = SOME (vb, c2)` >> fs[] >>
      Cases_on `sput c2 dc vb` >> fs[] >> rename1 `sput c2 dc vb = SOME xb` >> Cases_on `xb` >> fs[] >>
      rename1 `sput c2 dc vb = SOME (SInt y u')` >> gvs[] >>
      imp_res_tac sput_same >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d a = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r c0 r1 c1` >>
      drule_all ext_env >> strip_tac >>
      `ctx_ok r1 c1 /\ ctx_wf c1` by fs[ext_def] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d b = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r1 c1 r2 c9` >>
      `below c9.next x /\ below c9.next y` by (fs[ext_def, sv_below_def] >> irule below_mono >> qexists_tac `c1.next` >> simp[]) >>
      qexists_tac `r2` >> rpt conj_tac
      >- (qspecl_then [`r`, `c0`, `r1`, `c1`, `r2`, `c9`] mp_tac ext_trans >> fs[])
      >- (Cases_on `f` >> fs[sv_below_def, bf_below_def, cmp_lit_def, lit_below_def, below_ops]) >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s dc a` >> simp[bind_def] >> rename1 `eval h s dc a = Done wa na` >>
      Cases_on `put dc wa` >> simp[bind_def] >> rename1 `put dc wa = Done wa' na'` >>
      Cases_on `eval h s dc b` >> simp[bind_def] >> rename1 `eval h s dc b = Done wb nb` >>
      Cases_on `put dc wb` >> simp[bind_def] >> rename1 `put dc wb = Done wb' nb'` >> strip_tac >>
      `svrel r1 (SInt x u) wa` by fs[] >>
      `svrel r2 (SInt y u') wb` by fs[] >>
      `ctx_ok r1 c1 /\ ctx_ok r2 c9` by fs[ext_def] >>
      `svrel r1 (SInt x u) wa'` by (qspecl_then [`c1`, `dc`, `SInt x u`, `SInt x u`, `r1`, `wa`, `wa'`, `na'`] mp_tac sput_ok >> fs[]) >>
      `svrel r2 (SInt y u') wb'` by (qspecl_then [`c9`, `dc`, `SInt y u'`, `SInt y u'`, `r2`, `wb`, `wb'`, `nb'`] mp_tac sput_ok >> fs[]) >>
      `svrel r2 (SInt x u) wa'` by (qspecl_then [`r1`, `c1`, `r2`, `c9`, `SInt x u`, `wa'`] mp_tac svrel_ext >> fs[sv_below_def]) >>
      `!i. wa' = Num i ==> i = lval r2 x` by (rpt strip_tac >> qpat_x_assum `svrel r2 (SInt x u) wa'` mp_tac >> simp[] >> strip_tac >> drule svrel_num >> simp[]) >>
      `!i. wb' = Num i ==> i = lval r2 y` by (rpt strip_tac >> qpat_x_assum `svrel r2 (SInt y u') wb'` mp_tac >> simp[] >> strip_tac >> drule svrel_num >> simp[]) >>
      Cases_on `wa'` >> Cases_on `wb'` >> TRY (fs[compare_def] >> NO_TAC) >>
      res_tac >> gvs[] >> fs[cmp_lit_ok] >> gvs[svrel_def, bval_def])
  >~ [`In`]
  >- (rename [`seval c0 h env d0 (In dc e lo hi) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env dc e` >> fs[] >> rename1 `seval c0 h env dc e = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env dc e = SOME (va, c1)` >> fs[] >>
      Cases_on `sput c1 dc va` >> fs[] >> rename1 `sput c1 dc va = SOME xa` >> Cases_on `xa` >> fs[] >>
      rename1 `sput c1 dc va = SOME (SInt x u)` >> gvs[] >> imp_res_tac sput_same >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ ==> _` drule_all >> strip_tac >> qexists_tac `r'` >>
      `below c1.next x` by fs[sv_below_def] >>
      rpt conj_tac >- (first_assum ACCEPT_TAC) >- fs[sv_below_def, bf_below_def, lit_below_def, below_ops] >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s dc e` >> simp[bind_def] >> rename1 `eval h s dc e = Done wa na` >>
      Cases_on `put dc wa` >> simp[bind_def] >> rename1 `put dc wa = Done wa' na'` >> strip_tac >>
      `svrel r' (SInt x u) wa` by fs[] >>
      `ctx_ok r' c1` by fs[ext_def] >>
      `svrel r' (SInt x u) wa'` by (drule_all sput_ok >> simp[]) >>
      `!i. wa' = Num i ==> i = lval r' x` by (rpt strip_tac >> qpat_x_assum `svrel r' (SInt x u) wa'` mp_tac >> simp[] >> strip_tac >> drule svrel_num >> simp[]) >>
      Cases_on `wa'` >> fs[] >> gvs[] >>
      simp[svrel_def, bval_def, fahrSymTheory.holds_def] >> intLib.ARITH_TAC)
  >~ [`IsUndefined`]
  >- (rename [`seval c0 h env d0 (IsUndefined dc e) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env dc e` >> fs[] >> rename1 `seval c0 h env dc e = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env dc e = SOME (va, c1)` >> fs[] >>
      Cases_on `sput c1 dc va` >> fs[] >> rename1 `sput c1 dc va = SOME xa` >> Cases_on `xa` >> fs[] >>
      rename1 `sput c1 dc va = SOME (SInt x u)` >> gvs[] >> imp_res_tac sput_same >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ ==> _` drule_all >> strip_tac >> qexists_tac `r'` >>
      fs[sv_below_def] >> conj_tac >- (rw[bf_below_def, lit_below_def, below_ops]) >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s dc e` >> simp[bind_def] >> rename1 `eval h s dc e = Done wa na` >>
      Cases_on `put dc wa` >> simp[bind_def] >> rename1 `put dc wa = Done wa' na'` >> strip_tac >>
      `ctx_ok r' c1` by fs[ext_def] >>
      `svrel r' (SInt x u) wa` by (fs[] >> NO_TAC ORELSE (first_x_assum (qspecl_then [`wa`, `na`] mp_tac) >> simp[])) >>
      `svrel r' (SInt x u) wa'` by (drule_all sput_ok >> simp[]) >>
      fs[svrel_def, vof_def] >> rw[] >> gvs[bval_def, fahrSymTheory.holds_def] >> intLib.ARITH_TAC)
  >~ [`Not`]
  >- (rename [`seval c0 h env d0 (Not a) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env d0 a` >> fs[] >> rename1 `seval c0 h env d0 a = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env d0 a = SOME (va, c1)` >> fs[] >> Cases_on `va` >> fs[] >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ ==> _` drule_all >> strip_tac >> qexists_tac `r'` >>
      fs[sv_below_def, bf_below_def] >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s d0 a` >> simp[bind_def] >> rename1 `eval h s d0 a = Done wa na` >>
      Cases_on `truth wa` >> simp[bind_def] >> strip_tac >> gvs[] >>
      `svrel r' (SBool b) wa` by (fs[] >> NO_TAC ORELSE (first_x_assum (qspecl_then [`wa`, `na`] mp_tac) >> simp[])) >>
      Cases_on `wa` >> fs[truth_def, svrel_def, bval_def] >> gvs[])
  >~ [`And`]
  >- (rename [`seval c0 h env d0 (And a b) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env d0 a` >> fs[] >> rename1 `seval c0 h env d0 a = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env d0 a = SOME (va, c1)` >> fs[] >> Cases_on `va` >> fs[] >> rename1 `SBool f` >>
      Cases_on `seval c1 h env d0 b` >> fs[] >> rename1 `seval c1 h env d0 b = SOME pb` >> Cases_on `pb` >>
      rename1 `seval c1 h env d0 b = SOME (vb, c2)` >> fs[] >> Cases_on `vb` >> fs[] >> rename1 `SBool g` >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d a = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r c0 r1 c1` >>
      drule_all ext_env >> strip_tac >>
      `ctx_ok r1 c1 /\ ctx_wf c1` by fs[ext_def] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d b = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r1 c1 r2 c9` >>
      `bf_below c9.next f /\ bf_below c9.next g` by
        (fs[ext_def, sv_below_def] >> irule bf_below_mono >> qexists_tac `c1.next` >> simp[]) >>
      `bval r2 f = bval r1 f` by (qspecl_then [`r1`, `c1`, `r2`, `c9`, `f`] mp_tac bval_ext >> fs[sv_below_def]) >>
      qexists_tac `r2` >> rpt conj_tac
      >- (qspecl_then [`r`, `c0`, `r1`, `c1`, `r2`, `c9`] mp_tac ext_trans >> fs[])
      >- simp[sv_below_def, bf_below_def] >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s d0 a` >> simp[bind_def] >> rename1 `eval h s d0 a = Done wa na` >>
      `svrel r1 (SBool f) wa` by fs[] >>
      `wa = Bool (bval r1 f)` by fs[svrel_def] >> pop_assum SUBST_ALL_TAC >> simp[truth_def, bind_def] >>
      Cases_on `bval r1 f` >> simp[]
      >- (Cases_on `eval h s d0 b` >> simp[] >> rename1 `eval h s d0 b = Done wb nb` >> strip_tac >>
          `svrel r2 (SBool g) wb` by fs[] >> gvs[svrel_def, bval_def]) >>
      strip_tac >> gvs[svrel_def, bval_def])
  >~ [`Or`]
  >- (rename [`seval c0 h env d0 (Or a b) = SOME (v, c9)`] >> fs[seval_def] >>
      Cases_on `seval c0 h env d0 a` >> fs[] >> rename1 `seval c0 h env d0 a = SOME pa` >> Cases_on `pa` >>
      rename1 `seval c0 h env d0 a = SOME (va, c1)` >> fs[] >> Cases_on `va` >> fs[] >> rename1 `SBool f` >>
      Cases_on `seval c1 h env d0 b` >> fs[] >> rename1 `seval c1 h env d0 b = SOME pb` >> Cases_on `pb` >>
      rename1 `seval c1 h env d0 b = SOME (vb, c2)` >> fs[] >> Cases_on `vb` >> fs[] >> rename1 `SBool g` >> gvs[] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d a = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r c0 r1 c1` >>
      drule_all ext_env >> strip_tac >>
      `ctx_ok r1 c1 /\ ctx_wf c1` by fs[ext_def] >>
      qpat_x_assum `!c h env d v c' r s. _ /\ _ /\ _ /\ _ /\ seval c h env d b = _ ==> _` drule_all >> strip_tac >>
      rename1 `ext r1 c1 r2 c9` >>
      `bf_below c9.next f /\ bf_below c9.next g` by
        (fs[ext_def, sv_below_def] >> irule bf_below_mono >> qexists_tac `c1.next` >> simp[]) >>
      `bval r2 f = bval r1 f` by (qspecl_then [`r1`, `c1`, `r2`, `c9`, `f`] mp_tac bval_ext >> fs[sv_below_def]) >>
      qexists_tac `r2` >> rpt conj_tac
      >- (qspecl_then [`r`, `c0`, `r1`, `c1`, `r2`, `c9`] mp_tac ext_trans >> fs[])
      >- simp[sv_below_def, bf_below_def] >>
      rpt gen_tac >> simp[eval_def] >> Cases_on `eval h s d0 a` >> simp[bind_def] >> rename1 `eval h s d0 a = Done wa na` >>
      `svrel r1 (SBool f) wa` by fs[] >>
      `wa = Bool (bval r1 f)` by fs[svrel_def] >> pop_assum SUBST_ALL_TAC >> simp[truth_def, bind_def] >>
      Cases_on `bval r1 f` >> simp[]
      >- (strip_tac >> gvs[svrel_def, bval_def]) >>
      Cases_on `eval h s d0 b` >> simp[] >> rename1 `eval h s d0 b = Done wb nb` >> strip_tac >>
      `svrel r2 (SBool g) wb` by fs[] >> gvs[svrel_def, bval_def]) >>
  fs[seval_def]
QED

Theorem canon_below[local]:
  !l b n. lit_below n l ==> lit_below n (FST (canon (l, b)))
Proof
  Cases >> rw[canon_def, lit_below_def, below_ops]
QED

Theorem narrow_below[local]:
  !rng l n. EVERY (\(a, lo, hi). a < n) rng /\ lit_below n l ==> !b. EVERY (\(a, lo, hi). a < n) (narrow rng (l, b))
Proof
  rpt gen_tac >> strip_tac >> gen_tac >> simp[narrow_def] >> rpt (CASE_TAC >> fs[]) >> gvs[lit_below_def, below_def]
QED

(* Two comparisons that hold, added to what is known. *)
Theorem assume_wf:
  !rng fs l b n rng' fs'. EVERY (\(a, lo, hi). a < n) rng /\ EVERY (\(l, b). lit_below n l) fs /\ lit_below n l /\
    assume rng fs (l, b) = (rng', fs') ==> EVERY (\(a, lo, hi). a < n) rng' /\ EVERY (\(l, b). lit_below n l) fs'
Proof
  rw[assume_def] >> Cases_on `canon (l, b)` >> rename1 `canon _ = (cl, cb)` >> gvs[] >>
  `lit_below n cl` by (drule canon_below >> disch_then (qspec_then `b` mp_tac) >> simp[]) >>
  irule narrow_below >> simp[]
QED

Theorem assume2_ok:
  !c l1 l2 rg ls rg2 ls2 r.
    ctx_ok r c /\ ctx_wf c /\ holds r l1 /\ holds r l2 /\ lit_below c.next l1 /\ lit_below c.next l2 /\
    assume c.rng c.lits (l1, T) = (rg, ls) /\ assume rg ls (l2, T) = (rg2, ls2) ==>
    ctx_ok r (c with <| rng := rg2 ; lits := ls2 |>) /\ ctx_wf (c with <| rng := rg2 ; lits := ls2 |>)
Proof
  rpt gen_tac >> strip_tac >> conj_tac
  >- (fs[ctx_ok_def] >>
      qspecl_then [`c.rng`, `c.lits`, `l1`, `T`, `r`, `rg`, `ls`] mp_tac assume_ok >> fs[] >> strip_tac >>
      qspecl_then [`rg`, `ls`, `l2`, `T`, `r`, `rg2`, `ls2`] mp_tac assume_ok >> fs[]) >>
  fs[ctx_wf_def] >> drule_all assume_wf >> strip_tac >>
  `lit_below c.next l2` by simp[] >> drule_all assume_wf >> simp[]
QED

(* ---- Writing to a variable ---- *)

(* write h s k e, worked out. A destination whose mode refuses a number that does not fit tells what the number is, when the write is
   done at all. *)
Definition swrite_def:
  swrite c h env k e =
    case k of
      Int d =>
        (case seval c h env d e of
           SOME (v, c1) =>
             (case sput c1 d v of
                SOME v' => SOME (v', c1)
              | NONE =>
                  case v of
                    SInt x F =>
                      if d.mode = NONE \/ (d.mode = SOME Panic /\ ~holds_undefined d) then
                        let (rg, ls) = assume c1.rng c1.lits (LLe (lsub x (lconst (to d - 1))), T) in
                        let (rg2, ls2) = assume rg ls (LLe (lsub (lconst (from d)) x), T) in
                          SOME (SInt x F, c1 with <| rng := rg2 ; lits := ls2 |>)
                      else NONE
                  | _ => NONE)
         | NONE => NONE)
    | Truth => (case seval c h env plain e of SOME (SBool f, c1) => SOME (SBool f, c1) | _ => NONE)
    | _ => NONE
End

Theorem put_refused[local]:
  !d i w n. (d.mode = NONE \/ (d.mode = SOME Panic /\ ~holds_undefined d)) /\ put d (Num i) = Done w n ==>
    from d <= i /\ i < to d /\ w = Num i
Proof
  rpt gen_tac >> strip_tac >> fs[put_def, fit_def] >> qpat_x_assum `_ = Done _ _` mp_tac >> rw[] >> gvs[]
QED

Theorem swrite_ok:
  !c h env k e v c' r s w n.
    ctx_ok r c /\ ctx_wf c /\ env_below c.next env /\ env_rel r env s /\ swrite c h env k e = SOME (v, c') /\
    write h s k e = Done w n ==>
    ?r'. ext r c r' c' /\ sv_below c'.next v /\ svrel r' v w
Proof
  rpt gen_tac >> strip_tac >> Cases_on `k` >> fs[swrite_def]
  >- (rename1 `Int d` >> Cases_on `seval c h env d e` >> fs[] >> rename1 `seval c h env d e = SOME pv` >> Cases_on `pv` >>
      rename1 `seval c h env d e = SOME (v0, c1)` >> fs[] >>
      drule_all seval_ok >> strip_tac >>
      qpat_x_assum `write _ _ _ _ = _` mp_tac >> simp[write_def] >>
      Cases_on `eval h s d e` >> simp[bind_def] >> rename1 `eval h s d e = Done a m` >>
      Cases_on `put d a` >> simp[] >> rename1 `put d a = Done a' m'` >> strip_tac >>
      `svrel r' v0 a` by fs[] >>
      `ctx_ok r' c1 /\ ctx_wf c1` by fs[ext_def] >>
      Cases_on `sput c1 d v0` >> fs[]
      >- (Cases_on `v0` >> fs[] >> rename1 `SInt x u0` >> Cases_on `u0` >> fs[] >>
          qpat_x_assum `_ = SOME (v, c')` mp_tac >>
          pairarg_tac >> simp[] >> pairarg_tac >> simp[] >> strip_tac >> gvs[] >>
          `a = Num (lval r' x)` by fs[svrel_def, vof_def] >> gvs[] >>
          qspecl_then [`d`, `lval r' x`, `a'`, `m'`] mp_tac put_refused >> (impl_tac THENL [fs[], ALL_TAC]) >> strip_tac >> gvs[] >>
          `holds r' (LLe (lsub x (lconst (to d - 1)))) /\ holds r' (LLe (lsub (lconst (from d)) x))` by
            (simp[fahrSymTheory.holds_def] >> intLib.ARITH_TAC) >>
          `below c1.next x` by fs[sv_below_def] >>
          qspecl_then [`c1`, `LLe (lsub x (lconst (to d - 1)))`, `LLe (lsub (lconst (from d)) x)`, `rg`, `ls`, `rg2`, `ls2`, `r'`]
            mp_tac assume2_ok >>
          (impl_tac THENL [fs[ext_def, below_ops, lit_below_def, sv_below_def], ALL_TAC]) >> strip_tac >>
          qexists_tac `r'` >> fs[ext_def, sv_below_def, svrel_def, vof_def]) >>
      qpat_x_assum `ctx_ok r c` kall_tac >> drule_all sput_ok >> strip_tac >> gvs[] >>
      qexists_tac `r'` >> fs[]) >>
  Cases_on `seval c h env plain e` >> fs[] >> rename1 `SOME p` >> PairCases_on `p` >> fs[] >>
  Cases_on `p0` >> fs[] >> gvs[] >>
  drule_all seval_ok >> strip_tac >> qexists_tac `r'` >> simp[] >>
  fs[write_def] >> Cases_on `eval h s plain e` >> fs[bind_def] >> res_tac >> fs[svrel_def, has_def] >>
  qpat_x_assum `_ = Done _ _` mp_tac >> rw[] >> gvs[]
QED

(* ---- Deciding a condition ---- *)

Definition bdecide_def:
  (bdecide c (BLin x) = OPTION_MAP (\b. ~b) (decide c.rng c.lits (LEq x))) /\
  (bdecide c (BLit l) = decide c.rng c.lits l) /\
  (bdecide c (BNot f) = OPTION_MAP (\b. ~b) (bdecide c f)) /\
  (bdecide c (BAnd f g) =
     case (bdecide c f, bdecide c g) of
       (SOME F, _) => SOME F | (_, SOME F) => SOME F | (SOME T, SOME T) => SOME T | _ => NONE) /\
  (bdecide c (BOr f g) =
     case (bdecide c f, bdecide c g) of
       (SOME T, _) => SOME T | (_, SOME T) => SOME T | (SOME F, SOME F) => SOME F | _ => NONE)
End

Theorem bdecide_ok:
  !f c b r. ctx_ok r c /\ bdecide c f = SOME b ==> bval r f = b
Proof
  Induct >> rw[bdecide_def, bval_def] >> fs[ctx_ok_def]
  >- (drule_all decide_ok >> simp[fahrSymTheory.holds_def])
  >- (drule_all decide_ok >> simp[])
  >> gvs[AllCaseEqs()] >> res_tac >> fs[]
QED
