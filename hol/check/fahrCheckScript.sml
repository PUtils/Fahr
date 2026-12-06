(* Checking a whole function: main, which calls nothing.

   main starts with r11 0, r14 the stack's top and r15 the place it goes back to, which is known when it is checked. The walk starts from
   there, and each way main can return has to reach jr r15 with the value in r0, r11 still 0 and r15 unchanged. *)
Theory fahrCheck
Ancestors
  fahrWalk fahrFsym fahrMach fahrSym machine fahrInt fahr list alist option
Libs
  wordsLib intLib

Definition entry_def:
  entry f (ra:num) =
    <| m := <| rs := GENLIST (\i. if i = 11 then SOME (lconst 0) else if i = 14 then SOME (latom 0)
                                  else if i = 15 then SOME (lconst (&ra)) else NONE) 16 ;
               sl := [] ; at := f ; kn := <| tbl := [] ; rng := [] ; lits := [] ; next := 1 |> |> ;
       env := [] ; free := [] ; dirty := [] |>
End

Definition ret_ok_def:
  ret_ok w (ra:num) ((sv:sv), (b:cs)) <=>
    case sv of
      SInt x u =>
        (case srun w.fuel w.code w.data w.sp w.lo b.m of
           SOME b2 => below b.m.kn.next x /\ EL b2.at w.code = Jr 15 /\ EL 0 b2.rs = SOME x /\
                      EL 11 b2.rs = SOME (lconst 0) /\ EL 15 b2.rs = SOME (lconst (&ra))
         | NONE => F)
    | SBool _ => F
End

Definition wfun_def:
  wfun w f ra body <=>
    w.sp = 0 /\ case wstmt w w.fuel body [entry f ra] of SOME oo => EVERY (ret_ok w ra) oo.rt | NONE => F
End

Theorem entry_good:
  !w p r m s f ra.
    w.sp = 0 /\ code_ok p w.code /\ frame_ok p w.data 0 w.lo r /\ m.pc = f /\ m.stat = Running /\
    m.regs 11 = 0w /\ m.regs 14 = i2w (r 0) /\ m.regs 15 = i2w (&ra) /\ (!k. k < LENGTH w.data ==> m.mem k = EL k w.data) /\
    s.fixed = [] /\ s.globals = [] ==>
    good w p r (entry f ra) m s
Proof
  rpt strip_tac >>
  simp[good_def, crel_def, mrel_def, cs_wf_def, ast_wf_def, entry_def, env_rel_def, env_below_def, ctx_ok_def, ctx_wf_def,
       tbl_ok_def, rng_ok_def, lits_ok_def, EVERY_GENLIST] >>
  rpt conj_tac
  >- (rpt strip_tac >> `i = 0 \/ i = 1 \/ i = 2 \/ i = 3 \/ i = 4 \/ i = 5 \/ i = 6 \/ i = 7 \/ i = 8 \/ i = 9 \/ i = 10 \/ i = 11 \/ i = 12 \/ i = 13 \/ i = 14 \/ i = 15` by decide_tac >> gvs[lconst_def, latom_def, lval_def, tval_def, integer_wordTheory.i2w_0])
  >> rw[below_def, lconst_def, latom_def]
QED

Theorem fun_ok:
  !w f ra body P fo host p (r:num -> int) m s t v fu (wd:'b).
    wfun w f ra body /\ code_ok p w.code /\ frame_ok p w.data 0 w.lo r /\ m.pc = f /\ m.stat = Running /\
    m.regs 11 = 0w /\ m.regs 14 = i2w (r 0) /\ m.regs 15 = i2w (&ra) /\ (!k. k < LENGTH w.data ==> m.mem k = EL k w.data) /\
    s.fixed = [] /\ s.globals = [] /\ run fu w.ex P s body = Ended t (Returns (SOME v)) ==>
    ?k m' r' x u. nrun fo host p k (m, wd) = (m', wd) /\ m'.stat = Running /\ m'.pc < LENGTH w.code /\
      EL m'.pc w.code = Jr 15 /\ m'.regs 15 = i2w (&ra) /\ m'.regs 11 = 0w /\ m'.regs 0 = i2w (lval r' x) /\
      v = vof r' x u /\ (!k. k < LENGTH w.data ==> m'.mem k = EL k w.data)
Proof
  rpt gen_tac >> strip_tac >> qpat_x_assum `wfun _ _ _ _` mp_tac >> simp[wfun_def] >>
  Cases_on `wstmt w w.fuel body [entry f ra]` >> simp[] >> rename1 `wstmt _ _ _ _ = SOME oo` >> strip_tac >>
  drule_all entry_good >> strip_tac >>
  drule (CONJUNCT1 wstmt_ok) >> disch_then (qspecl_then [`P`, `fo`, `host`, `p`] mp_tac) >> simp[walks_def] >>
  disch_then (qspecl_then [`fu`, `s`, `t`, `Returns (SOME v)`, `r`, `m`, `wd`] mp_tac) >>
  simp[sig_out_def] >> strip_tac >>
  qpat_x_assum `EVERY _ oo.rt` mp_tac >> simp[EVERY_MEM] >> disch_then drule >> simp[ret_ok_def] >>
  Cases_on `sv` >> simp[] >> rename1 `SInt x u` >>
  Cases_on `srun w.fuel w.code w.data 0 w.lo b.m` >> simp[] >> rename1 `srun _ _ _ _ _ _ = SOME b2` >> strip_tac >>
  fs[svrel_def] >>
  qpat_x_assum `good _ _ _ b _ _` (strip_assume_tac o REWRITE_RULE [good_def, crel_def, cs_wf_def]) >>
  qpat_assum `w.sp = 0` (fn th => fs[th]) >>
  qspecl_then [`w.fuel`, `w.code`, `w.data`, `0`, `w.lo`, `b.m`, `b2`, `p`, `r'`, `m'`, `wd`, `fo`, `host`] mp_tac srun_ok >>
  simp[] >> strip_tac >>
  rename1 `nrun _ _ _ k2 (m', wd) = (m2, wd)` >> rename1 `mrel _ _ _ r2 b2 m2` >>
  qexistsl_tac [`k + k2`, `m2`, `r'`, `x`, `u`] >> asm_rewrite_tac[nrun_add] >> simp[] >>
  qpat_x_assum `mrel _ _ _ r2 b2 m2` (strip_assume_tac o REWRITE_RULE [mrel_def]) >>
  `lval r2 x = lval r' x` by (irule lval_same >> qexists_tac `b.m.kn.next` >> fs[ext_def]) >>
  `m2.regs 15 = i2w (lval r2 (lconst (&ra)))` by (first_assum irule >> simp[]) >>
  `m2.regs 11 = i2w (lval r2 (lconst 0))` by (first_assum irule >> simp[]) >>
  `m2.regs 0 = i2w (lval r2 x)` by (first_assum irule >> simp[]) >>
  fs[lconst_def, lval_def, tval_def, integer_wordTheory.i2w_0]
QED
