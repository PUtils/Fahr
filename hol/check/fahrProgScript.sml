(* Checking a whole program whose main calls nothing.

   frc starts a program in one of two ways. Both set r11 to 0 and r14 to the top of memory, and call main. When main could give back
   Undefined, what it gives back is checked against the word that stands for it (the first word of the constants) before the machine halts
   with it. When it cannot, the machine halts with it straight away. *)
Theory fahrProg
Ancestors
  fahrCheck fahrWalk fahrFsym fahrMach fahrSym machine fahrInt fahr list alist option
Libs
  wordsLib intLib

Definition prologue_def:
  prologue code (mem:num) f <=>
    7 <= LENGTH code /\ f < LENGTH code /\
    EL 0 code = Li 11 0w /\ (?im. EL 1 code = Li 14 im /\ (sw2sw im : word64) = n2w mem) /\ EL 2 code = Jal 15 f /\
    EL 3 code = Load W64 6 11 0w /\ EL 4 code = Alu Eq 6 6 0 /\ (?t. EL 5 code = Bnz 6 t) /\ EL 6 code = Halt 0
End

Definition wctx_of_def:
  wctx_of code data (mem:num) ex fuel = <| code := code ; data := data ; sp := 0 ; lo := &LENGTH data - &mem ; ex := ex ; fuel := fuel |>
End

(* What is checked for each build: the start, the constants, and main against its body. *)
Definition wprog_def:
  wprog code data mem f ex fuel body <=>
    prologue code mem f /\ 8 <= LENGTH data /\ LENGTH data <= mem /\ mem < 2147483648 /\
    data_word data 0 = INT_MINw /\ wfun (wctx_of code data mem ex fuel) f 3 body
End

(* The start when main cannot give back Undefined. *)
Definition plain_start_def:
  plain_start code (mem:num) f <=>
    4 <= LENGTH code /\ f < LENGTH code /\
    EL 0 code = Li 11 0w /\ (?im. EL 1 code = Li 14 im /\ (sw2sw im : word64) = n2w mem) /\ EL 2 code = Jal 15 f /\ EL 3 code = Halt 0
End

Definition wprog_plain_def:
  wprog_plain code data mem f ex fuel body <=>
    plain_start code mem f /\ LENGTH data <= mem /\ mem < 2147483648 /\ wfun (wctx_of code data mem ex fuel) f 3 body
End

Theorem nstep_at:
  !p code s fo host (w:'w). code_ok p code /\ s.stat = Running /\ s.pc < LENGTH code ==>
    nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)
Proof
  rw[nstep_def, code_ok_def]
QED

Theorem load_le_cong:
  !n f g a. (!j. a <= j /\ j < a + n ==> f j = g j) ==> load_le f a n = load_le g a n
Proof
  Induct >> simp[load_le_def] >> rpt strip_tac >>
  `f a = g a` by simp[] >> simp[] >> AP_TERM_TAC >> first_x_assum irule >> rpt strip_tac >> first_x_assum irule >> simp[]
QED

Theorem i2w_not_min:
  !i. -9223372036854775808 < i /\ i < 9223372036854775808 ==> (i2w i : word64) <> INT_MINw
Proof
  rpt strip_tac >>
  `w2i (i2w i : word64) = i` by (irule integer_wordTheory.w2i_i2w >> simp[wordsTheory.dimindex_64] >> intLib.ARITH_TAC) >>
  `w2i (INT_MINw : word64) = -9223372036854775808` by EVAL_TAC >>
  rfs[] >> intLib.ARITH_TAC
QED

Theorem nrun_1:
  !fo host p x. nrun fo host p 1 x = nstep fo host p x
Proof
  rewrite_tac[arithmeticTheory.ONE, nrun_def]
QED

(* ---- One instruction at a time ---- *)

Theorem nstep_li:
  !p code s fo host (w:'w) a im.
    code_ok p code /\ s.stat = Running /\ s.pc + 1 < LENGTH code /\ EL s.pc code = Li a im ==>
    nstep fo host p (s, w) = (s with <| regs := (a =+ sw2sw im) s.regs ; pc := s.pc + 1 |>, w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code /\ s.pc < LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, goto_def, set_reg_def, machineTheory.state_component_equality]
QED

Theorem nstep_jal:
  !p code s fo host (w:'w) a t.
    code_ok p code /\ s.stat = Running /\ s.pc < LENGTH code /\ t < LENGTH code /\ EL s.pc code = Jal a t ==>
    nstep fo host p (s, w) = (s with <| regs := (a =+ n2w (s.pc + 1)) s.regs ; pc := t |>, w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, goto_def, set_reg_def, machineTheory.state_component_equality]
QED

Theorem nstep_jr:
  !p code s fo host (w:'w) a.
    code_ok p code /\ s.stat = Running /\ s.pc < LENGTH code /\ w2n (s.regs a) < LENGTH code /\ EL s.pc code = Jr a ==>
    nstep fo host p (s, w) = (s with pc := w2n (s.regs a), w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, goto_def, machineTheory.state_component_equality]
QED

Theorem nstep_load64:
  !p code s fo host (w:'w) a b imm.
    code_ok p code /\ s.stat = Running /\ s.pc + 1 < LENGTH code /\ EL s.pc code = Load W64 a b imm /\
    w2n (s.regs b + sw2sw imm) + 8 <= p.mem_size ==>
    nstep fo host p (s, w) =
      (s with <| regs := (a =+ load_le s.mem (w2n (s.regs b + sw2sw imm)) 8) s.regs ; pc := s.pc + 1 |>, w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code /\ s.pc < LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  fs[LET_THM, wordsTheory.WORD_ADD_COMM, exec_def, goto_def, set_reg_def, in_bounds_def, width_bytes_def, machineTheory.state_component_equality]
QED

Theorem nstep_alu:
  !p code s fo host (w:'w) f a b c.
    code_ok p code /\ s.stat = Running /\ s.pc + 1 < LENGTH code /\ EL s.pc code = Alu f a b c ==>
    nstep fo host p (s, w) = (s with <| regs := (a =+ alu_eval f (s.regs b) (s.regs c)) s.regs ; pc := s.pc + 1 |>, w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code /\ s.pc < LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, goto_def, set_reg_def, machineTheory.state_component_equality]
QED

Theorem nstep_bnz0:
  !p code s fo host (w:'w) a t.
    code_ok p code /\ s.stat = Running /\ s.pc + 1 < LENGTH code /\ EL s.pc code = Bnz a t /\ s.regs a = 0w ==>
    nstep fo host p (s, w) = (s with pc := s.pc + 1, w)
Proof
  rpt strip_tac >> `p.code_len = LENGTH code /\ s.pc < LENGTH code` by fs[code_ok_def] >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, goto_def, machineTheory.state_component_equality]
QED

Theorem nstep_halt:
  !p code s fo host (w:'w) a.
    code_ok p code /\ s.stat = Running /\ s.pc < LENGTH code /\ EL s.pc code = Halt a ==>
    nstep fo host p (s, w) = (s with stat := Halted (s.regs a), w)
Proof
  rpt strip_tac >>
  `nstep fo host p (s, w) = exec fo host p s w (EL s.pc code)` by (irule nstep_at >> simp[]) >>
  asm_simp_tac (srw_ss()) [LET_THM, exec_def, machineTheory.state_component_equality]
QED

(* A main that returns a number makes the machine halt with it. *)
Theorem prog_ok:
  !code data mem f ex fuel body P fo host p m s t i fu (wd:'b).
    wprog code data mem f ex fuel body /\ code_ok p code /\ p.mem_size = mem /\
    m.pc = 0 /\ m.stat = Running /\ (!k. k < LENGTH data ==> m.mem k = EL k data) /\
    s.fixed = [] /\ s.globals = [] /\ run fu ex P s body = Ended t (Returns (SOME (Num i))) /\
    -9223372036854775808 < i /\ i < 9223372036854775808 ==>
    ?k m'. nrun fo host p k (m, wd) = (m', wd) /\ m'.stat = Halted (i2w i)
Proof
  rpt gen_tac >> strip_tac >>
  qpat_x_assum `wprog _ _ _ _ _ _ _` (strip_assume_tac o REWRITE_RULE [wprog_def, prologue_def]) >>
  `p.code_len = LENGTH code` by fs[code_ok_def] >>
  `1 < LENGTH code /\ 2 < LENGTH code /\ 3 < LENGTH code /\ 4 < LENGTH code /\ 5 < LENGTH code /\ 6 < LENGTH code /\
   0 + 8 <= p.mem_size` by fs[] >>
  (* li r11 0; li r14 mem; jal r15 main *)
  qabbrev_tac `m1 = m with <| regs := (11 =+ 0w) m.regs ; pc := 1 |>` >>
  qabbrev_tac `m2 = m1 with <| regs := (14 =+ n2w mem) m1.regs ; pc := 2 |>` >>
  qabbrev_tac `m3 = m2 with <| regs := (15 =+ n2w 3) m2.regs ; pc := f |>` >>
  `nstep fo host p (m, wd) = (m1, wd)` by
    (qspecl_then [`p`, `code`, `m`, `fo`, `host`, `wd`, `11`, `0w`] mp_tac nstep_li >>
     fs[Abbr `m1`, wordsTheory.sw2sw_0]) >>
  `nstep fo host p (m1, wd) = (m2, wd)` by
    (qspecl_then [`p`, `code`, `m1`, `fo`, `host`, `wd`, `14`, `im`] mp_tac nstep_li >>
     fs[Abbr `m1`, Abbr `m2`]) >>
  `nstep fo host p (m2, wd) = (m3, wd)` by
    (qspecl_then [`p`, `code`, `m2`, `fo`, `host`, `wd`, `15`, `f`] mp_tac nstep_jal >>
     fs[Abbr `m1`, Abbr `m2`, Abbr `m3`]) >>
  (* main *)
  qspecl_then [`wctx_of code data mem ex fuel`, `f`, `3`, `body`, `P`, `fo`, `host`, `p`, `\a. &mem`, `m3`, `s`, `t`, `Num i`, `fu`, `wd`]
    mp_tac fun_ok >>
  impl_tac
  >- (asm_simp_tac (srw_ss()) [wctx_of_def, frame_ok_def, Abbr `m1`, Abbr `m2`, Abbr `m3`, combinTheory.UPDATE_APPLY,
                               integer_wordTheory.i2w_def] >> intLib.ARITH_TAC) >>
  strip_tac >> fs[wctx_of_def] >>
  `lval r' x = i` by (qpat_x_assum `Num i = _` mp_tac >> rw[vof_def]) >>
  `load_le m'.mem 0 8 = INT_MINw` by
    (`load_le m'.mem 0 8 = data_word data 0` suffices_by (strip_tac >> fs[] >> EVAL_TAC) >>
     rewrite_tac[data_word_def] >> irule load_le_cong >> rpt strip_tac >> `j < LENGTH data` by decide_tac >> simp[]) >>
  `(i2w i : word64) <> INT_MINw` by (irule i2w_not_min >> simp[]) >>
  (* jr r15; load64 r6, r11, 0; eq r6, r6, r0; bnz r6; halt r0 *)
  qabbrev_tac `m4 = m' with pc := 3` >>
  qabbrev_tac `m5 = m4 with <| regs := (6 =+ INT_MINw) m4.regs ; pc := 4 |>` >>
  qabbrev_tac `m6 = m5 with <| regs := (6 =+ 0w) m5.regs ; pc := 5 |>` >>
  qabbrev_tac `m7 = m6 with pc := 6` >>
  `nstep fo host p (m', wd) = (m4, wd)` by
    (qspecl_then [`p`, `code`, `m'`, `fo`, `host`, `wd`, `15`] mp_tac nstep_jr >>
     fs[Abbr `m4`, integer_wordTheory.i2w_def]) >>
  `nstep fo host p (m4, wd) = (m5, wd)` by
    (qspecl_then [`p`, `code`, `m4`, `fo`, `host`, `wd`, `6`, `11`, `0w`] mp_tac nstep_load64 >>
     fs[Abbr `m4`, Abbr `m5`]) >>
  `nstep fo host p (m5, wd) = (m6, wd)` by
    (qspecl_then [`p`, `code`, `m5`, `fo`, `host`, `wd`, `Eq`, `6`, `6`, `0`] mp_tac nstep_alu >>
     fs[Abbr `m4`, Abbr `m5`, Abbr `m6`, alu_eval_def, combinTheory.UPDATE_APPLY] >>
     metis_tac[]) >>
  `nstep fo host p (m6, wd) = (m7, wd)` by
    (qspecl_then [`p`, `code`, `m6`, `fo`, `host`, `wd`, `6`, `t'`] mp_tac nstep_bnz0 >>
     fs[Abbr `m4`, Abbr `m5`, Abbr `m6`, Abbr `m7`, combinTheory.UPDATE_APPLY]) >>
  `nstep fo host p (m7, wd) = (m7 with stat := Halted (i2w i), wd)` by
    (qspecl_then [`p`, `code`, `m7`, `fo`, `host`, `wd`, `0`] mp_tac nstep_halt >>
     fs[Abbr `m4`, Abbr `m5`, Abbr `m6`, Abbr `m7`, combinTheory.UPDATE_APPLY]) >>
  qexistsl_tac [`1 + 1 + 1 + k + 1 + 1 + 1 + 1 + 1`, `m7 with stat := Halted (i2w i)`] >>
  rewrite_tac[nrun_add, nrun_1] >> asm_rewrite_tac[] >> simp[]
QED

Theorem prog_ok_plain:
  !code data mem f ex fuel body P fo host p m s t i fu (wd:'b).
    wprog_plain code data mem f ex fuel body /\ code_ok p code /\ p.mem_size = mem /\
    m.pc = 0 /\ m.stat = Running /\ (!k. k < LENGTH data ==> m.mem k = EL k data) /\
    s.fixed = [] /\ s.globals = [] /\ run fu ex P s body = Ended t (Returns (SOME (Num i))) ==>
    ?k m'. nrun fo host p k (m, wd) = (m', wd) /\ m'.stat = Halted (i2w i)
Proof
  rpt gen_tac >> strip_tac >>
  qpat_x_assum `wprog_plain _ _ _ _ _ _ _` (strip_assume_tac o REWRITE_RULE [wprog_plain_def, plain_start_def]) >>
  `p.code_len = LENGTH code` by fs[code_ok_def] >>
  `1 < LENGTH code /\ 2 < LENGTH code /\ 3 < LENGTH code` by fs[] >>
  (* li r11 0; li r14 mem; jal r15 main *)
  qabbrev_tac `m1 = m with <| regs := (11 =+ 0w) m.regs ; pc := 1 |>` >>
  qabbrev_tac `m2 = m1 with <| regs := (14 =+ n2w mem) m1.regs ; pc := 2 |>` >>
  qabbrev_tac `m3 = m2 with <| regs := (15 =+ n2w 3) m2.regs ; pc := f |>` >>
  `nstep fo host p (m, wd) = (m1, wd)` by
    (qspecl_then [`p`, `code`, `m`, `fo`, `host`, `wd`, `11`, `0w`] mp_tac nstep_li >>
     fs[Abbr `m1`, wordsTheory.sw2sw_0]) >>
  `nstep fo host p (m1, wd) = (m2, wd)` by
    (qspecl_then [`p`, `code`, `m1`, `fo`, `host`, `wd`, `14`, `im`] mp_tac nstep_li >>
     fs[Abbr `m1`, Abbr `m2`]) >>
  `nstep fo host p (m2, wd) = (m3, wd)` by
    (qspecl_then [`p`, `code`, `m2`, `fo`, `host`, `wd`, `15`, `f`] mp_tac nstep_jal >>
     fs[Abbr `m1`, Abbr `m2`, Abbr `m3`]) >>
  (* main *)
  qspecl_then [`wctx_of code data mem ex fuel`, `f`, `3`, `body`, `P`, `fo`, `host`, `p`, `\a. &mem`, `m3`, `s`, `t`, `Num i`, `fu`, `wd`]
    mp_tac fun_ok >>
  impl_tac
  >- (asm_simp_tac (srw_ss()) [wctx_of_def, frame_ok_def, Abbr `m1`, Abbr `m2`, Abbr `m3`, combinTheory.UPDATE_APPLY,
                               integer_wordTheory.i2w_def] >> intLib.ARITH_TAC) >>
  strip_tac >> fs[wctx_of_def] >>
  `lval r' x = i` by (qpat_x_assum `Num i = _` mp_tac >> rw[vof_def]) >>
  (* jr r15; halt r0 *)
  qabbrev_tac `m4 = m' with pc := 3` >>
  `nstep fo host p (m', wd) = (m4, wd)` by
    (qspecl_then [`p`, `code`, `m'`, `fo`, `host`, `wd`, `15`] mp_tac nstep_jr >>
     fs[Abbr `m4`, integer_wordTheory.i2w_def]) >>
  `nstep fo host p (m4, wd) = (m4 with stat := Halted (i2w i), wd)` by
    (qspecl_then [`p`, `code`, `m4`, `fo`, `host`, `wd`, `0`] mp_tac nstep_halt >>
     fs[Abbr `m4`]) >>
  qexistsl_tac [`1 + 1 + 1 + k + 1 + 1`, `m4 with stat := Halted (i2w i)`] >>
  rewrite_tac[nrun_add, nrun_1] >> asm_rewrite_tac[] >> simp[]
QED
