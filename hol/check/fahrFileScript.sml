(* Checking the file frc wrote against the program it compiled.

   The code is read back from the file's own bytes, as the machine decodes them, so nothing between frc's output and the machine is
   trusted. main is found from the call in the start, and its body from the program. *)
Theory fahrFile
Ancestors
  fahrProg fahrCheck fahrWalk fahrFsym fahrMach fahrSym file machine fahrInt fahr list alist option rich_list
Libs
  wordsLib intLib

Definition main_at_def:
  main_at code = case EL 2 code of Jal _ f => f | _ => 0
End

Definition file_code_def:
  file_code file i = GENLIST (\k. case fetch (loaded_prog file i) k of SOME x => x | NONE => Halt 0) i.i_code_len
End

Definition file_data_def:
  file_data file i = GENLIST (\k. byte_at file (data_off i + k)) i.i_data_len
End

(* What the header says, whatever limits the host loads it with. *)
Definition image_of_def:
  image_of f =
    <| i_code_len := le64 f 8 ; i_mem_size := le64 f 16 ; i_io_cap := le64 f 24 ; i_cap_count := le64 f 32 ;
       i_data_len := le64 f 40 ; i_modules := n2w (le64 f 48) |>
End

Theorem parse_image:
  !l f i. parse l f = Accepted i ==> i = image_of f
Proof
  rw[parse_def, image_of_def] >> gvs[AllCaseEqs()]
QED

(* What is checked for each build. *)
Definition wfile_def:
  wfile file (P:'a program) ex fuel <=>
    let i = image_of file in
      P.decls = [] /\
      (case ALOOKUP P.funcs "main" of
         SOME (Fun [] body) =>
           EVERY (\k. IS_SOME (fetch (loaded_prog file i) k)) (COUNT_LIST i.i_code_len) /\
           (wprog (file_code file i) (file_data file i) i.i_mem_size (main_at (file_code file i)) ex fuel body \/
            wprog_plain (file_code file i) (file_data file i) i.i_mem_size (main_at (file_code file i)) ex fuel body)
       | _ => F)
End

Theorem file_code_ok:
  !file i. EVERY (\k. IS_SOME (fetch (loaded_prog file i) k)) (COUNT_LIST i.i_code_len) ==>
    code_ok (loaded_prog file i) (file_code file i)
Proof
  rw[code_ok_def, file_code_def, loaded_prog_def, EVERY_MEM, MEM_COUNT_LIST] >>
  first_x_assum drule >> Cases_on `fetch (loaded_prog file i) i'` >> fs[loaded_prog_def]
QED

(* What main's result has to be for start to keep it as a number. *)
Theorem put_plain_num:
  !v j w. put plain v = Done (Num j) w ==> v = Num j /\ -9223372036854775808 < j /\ j < 9223372036854775808
Proof
  Cases >> rw[put_def, fit_def, from_def, to_def, holds_undefined_def, low_def, high_def, signed_def, size_def, half_def, plain_def] >>
  gvs[AllCaseEqs()] >> intLib.ARITH_TAC
QED

(* main called with nothing, from the start, returning v, leaves the number it fits to. *)
Theorem start_main:
  !fu ex P w0 s' j body.
    P.decls = [] /\ ALOOKUP P.funcs "main" = SOME (Fun [] body) /\
    start fu ex P w0 = Ended s' Next /\ ALOOKUP s'.vars "" = SOME (Num j) ==>
    ?n s t. run n ex P s body = Ended t (Returns (SOME (Num j))) /\ s.fixed = [] /\ s.globals = [] /\
            -9223372036854775808 < j /\ j < 9223372036854775808
Proof
  rpt gen_tac >> strip_tac >>
  qpat_x_assum `start _ _ _ _ = _` mp_tac >> simp[start_def, first_def, using_def] >>
  Cases_on `fu` >> simp[run_def] >> simp[enter_def, using_def, clash_def] >>
  qmatch_goalsub_abbrev_tac `run n ex P S0 body` >>
  `S0.fixed = [] /\ S0.globals = []` by simp[Abbr `S0`, begin_def, fixes_def, take_def] >>
  Cases_on `run n ex P S0 body` >> simp[ends_def] >>
  rename1 `run n ex P S0 body = Ended u0 sg` >>
  Cases_on `sg` >> simp[deliver_def] >>
  rename1 `run n ex P S0 body = Ended u0 (Returns vo)` >> Cases_on `vo` >> simp[] >>
  rename1 `put plain v` >>
  Cases_on `put plain v` >> simp[using_def, assign_def, back_def, return_def] >>
  rename1 `put plain v = Done a wn` >> strip_tac >> gvs[set_name_def, alookup_set_key] >>
  drule put_plain_num >> strip_tac >> gvs[] >>
  qexistsl_tac [`n`, `S0`, `u0`] >> simp[]
QED

(* A file that passes the check halts with main's number, when the program ends with one. *)
Theorem file_ok:
  !l file (P:'a program) ex fuel i fo host fu w0 s' j mf (wd:'b).
    wfile file P ex fuel /\ parse l file = Accepted i /\
    start fu ex P w0 = Ended s' Next /\ ALOOKUP s'.vars "" = SOME (Num j) ==>
    ?k m'. nrun fo host (loaded_prog file i) k (loaded_state file i mf, wd) = (m', wd) /\ m'.stat = Halted (i2w j)
Proof
  rpt gen_tac >> strip_tac >> drule parse_image >> strip_tac >> gvs[] >>
  qpat_x_assum `wfile _ _ _ _` mp_tac >> simp[wfile_def] >>
  Cases_on `ALOOKUP P.funcs "main"` >> simp[] >> rename1 `SOME fn` >> Cases_on `fn` >> simp[] >>
  rename1 `Fun ps body` >> Cases_on `ps` >> simp[] >> strip_tac >>
  qspecl_then [`fu`, `ex`, `P`, `w0`, `s'`, `j`, `body`] mp_tac start_main >> simp[] >> strip_tac >>
  FIRST (map (fn th => irule th >> simp[] >> simp[loaded_state_def] >>
    qexistsl_tac [`P`, `body`, `file_code file (image_of file)`, `file_data file (image_of file)`, `ex`,
                  `main_at (file_code file (image_of file))`, `n`, `fuel`, `s`, `t`] >>
    simp[file_code_ok] >> fs[loaded_prog_def] >>
    simp[load_mem_def, file_data_def, EL_GENLIST] >> NO_TAC) [prog_ok, prog_ok_plain])
QED
