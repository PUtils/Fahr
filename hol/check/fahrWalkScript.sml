(* Following a function's statements and its compiled code together.

   A state pairs an abstract machine state with what each local variable is, as a sum or a formula. Statements that only change variables
   change only that; the machine runs ahead on its own until it reaches a branch, a call, a return or a jump back. At an if, the machine's
   branches are followed until what they found settles the condition. At a loop, a list of states is given that covers where the loop starts
   and where each turn ends; how the list is found does not matter, since every state reached is checked to be one of the list's cases. *)
Theory fahrWalk
Ancestors
  fahrFsym fahrMach fahrSym machine fahrInt fahr list alist option
Libs
  wordsLib intLib

Datatype: cs = <| m : ast ; env : (string # sv) list ; free : num list ; dirty : num list |>
End

Datatype: outs = <| nx : cs list ; br : (string option # cs) list ; co : (string option # cs) list ; rt : (sv # cs) list |>
End

Definition no_outs_def:
  no_outs = <| nx := [] ; br := [] ; co := [] ; rt := [] |>
End

Definition join_outs_def:
  join_outs o1 o2 = <| nx := o1.nx ++ o2.nx ; br := o1.br ++ o2.br ; co := o1.co ++ o2.co ; rt := o1.rt ++ o2.rt |>
End

(* What stays the same for one function: its code, the constants, the atom that is the stack's top on entry, the lowest place in the frame,
   the express setting, and how far the machine may run on its own. *)
Datatype: wctx = <| code : instr list ; data : word8 list ; sp : num ; lo : int ; ex : express ; fuel : num |>
End

(* ---- Substituting sums for atoms ---- *)

Definition lsubst_def:
  lsubst (sg : (num # lin) list) ((ts, k):lin) =
    FOLDR (\(a, j) acc. ladd (lscale j (case ALOOKUP sg a of SOME y => y | NONE => latom a)) acc) (lconst k) ts
End

Definition litsubst_def:
  (litsubst sg (LLe x) = LLe (lsubst sg x)) /\ (litsubst sg (LEq x) = LEq (lsubst sg x))
End

Definition bsubst_def:
  (bsubst sg (BLin x) = BLin (lsubst sg x)) /\
  (bsubst sg (BLit l) = BLit (litsubst sg l)) /\
  (bsubst sg (BNot f) = BNot (bsubst sg f)) /\
  (bsubst sg (BAnd f g) = BAnd (bsubst sg f) (bsubst sg g)) /\
  (bsubst sg (BOr f g) = BOr (bsubst sg f) (bsubst sg g))
End

Definition svsubst_def:
  (svsubst sg (SInt x u) = SInt (lsubst sg x) u) /\ (svsubst sg (SBool f) = SBool (bsubst sg f))
End

(* The values the atoms of a state have, from those of a state it covers. *)
Definition rsub_def:
  rsub sg (r:num -> int) a = case ALOOKUP sg a of SOME y => lval r y | NONE => r a
End

(* ---- One state covers another ---- *)

Definition no_free_def:
  no_free fr ((ts, k):lin) <=> EVERY (\(a, j). ~MEM a fr) ts
End

Definition lit_no_free_def:
  (lit_no_free fr (LLe x) <=> no_free fr x) /\ (lit_no_free fr (LEq x) <=> no_free fr x)
End

(* The sum that matches each free atom of g, found where g has the atom alone. *)
Definition pairs_def:
  (pairs fr [] = []) /\
  (pairs fr ((SOME (x:lin), SOME (y:lin))::ps) =
     case x of
       ([(a, 1)], 0) => if MEM a fr then (a, y)::pairs fr ps else pairs fr ps
     | _ => pairs fr ps) /\
  (pairs fr (_::ps) = pairs fr ps)
End

Definition sv_lin_def:
  (sv_lin (SInt x u) = SOME x) /\ (sv_lin (SBool f) = NONE)
End

Definition find_sigma_def:
  find_sigma (g:cs) (b:cs) =
    pairs g.free (ZIP (g.m.rs, b.m.rs) ++
                  MAP (\(oo, x). (SOME x, ALOOKUP b.m.sl oo)) g.m.sl ++
                  MAP (\(v, s). (sv_lin s, case ALOOKUP b.env v of SOME t => sv_lin t | NONE => NONE)) g.env)
End

Definition cover_def:
  cover sp (g:cs) (b:cs) <=>
    let sg = FILTER (\(a, y). MEM a g.free) (find_sigma g b) ;
        img = \a. case ALOOKUP sg a of SOME y => y | NONE => latom a in
    g.m.at = b.m.at /\ ~MEM sp g.free /\ LENGTH g.m.rs = 16 /\ LENGTH b.m.rs = 16 /\
    EVERY (\(x, y). case x of SOME l => y = SOME (lsubst sg l) | NONE => T) (ZIP (g.m.rs, b.m.rs)) /\
    EVERY (\(oo, l). ALOOKUP b.m.sl oo = SOME (lsubst sg l)) g.m.sl /\
    EVERY (\(v, s). case ALOOKUP b.env v of
                      SOME t => t = svsubst sg s \/
                                (case (s, t) of
                                   (SInt x T, SInt y F) => y = lsubst sg x /\ within b.m.kn.rng (imin + 1) imax y
                                 | _ => F)
                    | NONE => F) g.env /\
    EVERY (\(a, q, xs). ~MEM a g.free /\ EVERY (no_free g.free) xs /\ MEM (a, q, xs) b.m.kn.tbl) g.m.kn.tbl /\
    EVERY (\(l, p). lit_no_free g.free l /\ decide b.m.kn.rng b.m.kn.lits l = SOME p) g.m.kn.lits /\
    EVERY (\(a, lo, hi). within b.m.kn.rng lo hi (img a)) g.m.kn.rng
End

Definition covered_def:
  covered sp (h : cs list) (bs : cs list) <=> EVERY (\b. EXISTS (\g. cover sp g b) h) bs
End

(* ---- The relation ---- *)

Definition crel_def:
  crel data sp lo r (a:cs) (m:machine$state) (s:'w fahr$state) <=>
    mrel data sp lo r a.m m /\ env_rel r a.env s /\ s.fixed = [] /\ s.globals = []
End

Definition cs_wf_def:
  cs_wf sp (a:cs) <=> ast_wf sp a.m /\ env_below a.m.kn.next a.env /\ ~MEM sp a.free
End

(* ---- Branches ---- *)

(* The registers that running on from pc writes, following the same path that srun does. Only the widening uses this. *)
Definition writes1_def:
  writes1 i =
    case i of
      Li d _ => [d] | Mov d _ => [d] | Ext _ d _ => [d] | Alu _ d _ _ => [d] | Divu d _ _ => [d] | Remu d _ _ => [d]
    | Divs d _ _ => [d] | Rems d _ _ => [d] | Load _ d _ _ => [d] | FBin _ d _ _ => [d] | FCmp _ d _ _ => [d]
    | FUn _ d _ => [d] | _ => []
End

Definition writes_from_def:
  (writes_from 0 code pc = []) /\
  (writes_from (SUC n) code pc =
     if pc < LENGTH code then
       if is_stop pc (EL pc code) then []
       else writes1 (EL pc code) ++ writes_from n code (case EL pc code of Jmp t => t | _ => pc + 1)
     else [])
End

(* Runs the machine on to where it stops, noting the registers written. *)
Definition advance_def:
  advance w (a:cs) =
    OPTION_MAP (\m. a with <| m := m ; dirty := writes_from w.fuel w.code a.m.at ++ a.dirty |>)
      (srun w.fuel w.code w.data w.sp w.lo a.m)
End

(* Runs the machine on until it is at a bnz, through the pauses before a test. *)
Definition to_bnz_def:
  (to_bnz w 0 (a:cs) = NONE) /\
  (to_bnz w (SUC k) a =
     if a.m.at < LENGTH w.code /\ (case EL a.m.at w.code of Bnz _ _ => T | _ => F) then SOME a
     else case advance w a of SOME a1 => to_bnz w k a1 | NONE => NONE)
End

(* Runs the machine on to the next pause or stop, unless it is already paused before a test. *)
Definition settle_def:
  settle w (a:cs) = if soft w.code a.m.at then SOME a else advance w a
End

Definition at_bnz_def:
  at_bnz w (a:cs) <=> a.m.at < LENGTH w.code /\ (case EL a.m.at w.code of Bnz _ _ => T | _ => F)
End

(* The machine's two ways at a bnz, not run on, leaving out a way that cannot happen. *)
Definition sbranch_def:
  sbranch w (a:cs) =
    if a.m.at + 1 < LENGTH w.code then
      case EL a.m.at w.code of
        Bnz q t =>
          (case getr a.m q of
             SOME x =>
               if t < LENGTH w.code then
                 let kt = branch a.m.kn x T ; kf = branch a.m.kn x F in
                 SOME ((if infeasible kt then [] else [a with m := a.m with <| at := t ; kn := kt |>]) ++
                       (if infeasible kf then [] else [a with m := a.m with <| at := a.m.at + 1 ; kn := kf |>]))
               else NONE
           | NONE => NONE)
      | _ => NONE
    else NONE
End

(* The machine's ways through a condition f, each with what f is on it. *)
Definition split_def:
  (split w 0 f (a:cs) = NONE) /\
  (split w (SUC n) f a =
     case bdecide a.m.kn f of
       SOME b => SOME [(a, b)]
     | NONE =>
         case to_bnz w 6 a of
           SOME a0 =>
             (case sbranch w a0 of
                SOME [] => SOME []
              | SOME [a1] => split w n f a1
              | SOME [a1; a2] => (case (split w n f a1, split w n f a2) of (SOME l1, SOME l2) => SOME (l1 ++ l2) | _ => NONE)
              | _ => NONE)
         | NONE => NONE)
End

(* A condition starts where the machine tests it: the machine runs on, and if it stops at a bnz, that goes first. *)
Definition wcond1_def:
  wcond1 w c (a:cs) =
    case swrite a.m.kn w.ex a.env Truth c of
      SOME (SBool f, k) =>
        (case to_bnz w 6 (a with m := a.m with kn := k) of
           SOME b =>
             (case sbranch w b of
                SOME [] => SOME []
              | SOME [a1] => split w w.fuel f a1
              | SOME [a1; a2] => (case (split w w.fuel f a1, split w w.fuel f a2) of (SOME l1, SOME l2) => SOME (l1 ++ l2) | _ => NONE)
              | _ => NONE)
         | NONE => split w w.fuel f (a with m := a.m with kn := k))
    | _ => NONE
End

Definition wcond_def:
  wcond w c as = OPTION_MAP FLAT (OPT_MMAP (wcond1 w c) as)
End

(* ---- Widening the cases of a loop (not trusted: what it gives is checked) ---- *)

Definition gen_pair_def:
  gen_pair (prs : ((lin # lin) # num) list) nxt x y =
    case ALOOKUP prs (x, y) of SOME a => (a, prs, nxt) | NONE => (nxt, ((x, y), nxt)::prs, nxt + 1)
End

Definition hull_def:
  hull g b x y =
    case (lrange g x, lrange b y) of
      (SOME (lg, hg), SOME (lb, hb)) => SOME (if lb < lg then imin else lg, if hg < hb then imax else hg)
    | _ => NONE
End

Definition jlin_def:
  jlin (g:cs) (b:cs) (st : ((lin # lin) # num) list # num # (num # int # int) list) fz x y =
    let (prs, nxt, rg) = st in
    if ~fz /\ x = y /\ no_free g.free x then (x, st)
    else
      let (a, prs', nxt') = gen_pair prs nxt x y in
      (latom a, (prs', nxt', if nxt' = nxt then rg else
                               case hull g.m.kn.rng b.m.kn.rng x y of SOME (lo, hi) => (a, lo, hi)::rg | NONE => rg))
End

Definition jregs_def:
  (jregs g b st k [] = ([], st)) /\
  (jregs g b st k ((SOME x, SOME y)::ps) =
     let (z, st1) = jlin g b st (MEM k b.dirty) x y ;
         (zs, st2) = jregs g b st1 (k + 1) ps in (SOME z::zs, st2)) /\
  (jregs g b st k (_::ps) = let (zs, st1) = jregs g b st (k + 1) ps in (NONE::zs, st1))
End

Definition jslots_def:
  (jslots g b st [] = ([], st)) /\
  (jslots g b st ((oo, x)::ps) =
     case ALOOKUP b.m.sl oo of
       SOME y => let (z, st1) = jlin g b st F x y ; (zs, st2) = jslots g b st1 ps in ((oo, z)::zs, st2)
     | NONE => jslots g b st ps)
End

Definition jenv_def:
  (jenv g b st [] = ([], st)) /\
  (jenv g b st ((v, s)::ps) =
     case (s, ALOOKUP b.env v) of
       (SInt x u, SOME (SInt y u')) =>
         let (z, st1) = jlin g b st F x y ; (zs, st2) = jenv g b st1 ps in ((v, SInt z (u \/ u'))::zs, st2)
     | (SBool f, SOME (SBool f')) => if f = f' then let (zs, st1) = jenv g b st ps in ((v, s)::zs, st1) else jenv g b st ps
     | _ => jenv g b st ps)
End

Definition lit_atoms_ok_def:
  lit_atoms_ok fr (l, p) <=> lit_no_free fr l
End

Definition join_def:
  join (g:cs) (b:cs) =
    let start = MAX g.m.kn.next b.m.kn.next in
    let (rs, st1) = jregs g b ([], start, []) 0 (ZIP (g.m.rs, b.m.rs)) in
    let (sl, st2) = jslots g b st1 g.m.sl in
    let (env, st3) = jenv g b st2 g.env in
    let (prs, nxt, rg) = st3 in
    let fr = MAP SND prs in
    let kn = <| tbl := FILTER (\(a, q, xs). ~MEM a g.free /\ EVERY (no_free g.free) xs /\ MEM (a, q, xs) b.m.kn.tbl) g.m.kn.tbl ;
                lits := FILTER (\(l, p). lit_no_free g.free l /\ MEM (l, p) b.m.kn.lits) g.m.kn.lits ;
                rng := rg ++ FILTER (\(a, lo, hi). ~MEM a g.free) g.m.kn.rng ;
                next := nxt |> in
      <| m := g.m with <| rs := rs ; sl := sl ; kn := kn |> ; env := env ; free := fr |>
End

Definition widen1_def:
  (widen1 sp [] b = [b]) /\
  (widen1 sp (g::h) b = if g.m.at = b.m.at then join g b::h else g::widen1 sp h b)
End

Definition widen_def:
  (widen sp h [] = h) /\
  (widen sp h (b::bs) = if EXISTS (\g. cover sp g b) h then widen sp h bs else widen sp (widen1 sp h b) bs)
End

(* ---- Statements ---- *)

Definition upd_def:
  upd x v (a:cs) k = a with <| m := a.m with kn := k ; env := (x, v)::drop_key x a.env |>
End

Definition wstmt_def:
  (wstmt w 0 st (as : cs list) = NONE) /\
  (wstmt w (SUC n) Skip as = SOME (no_outs with nx := as)) /\
  (wstmt w (SUC n) (Assign x k e) as =
     OPTION_MAP (\bs. no_outs with nx := bs)
       (OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (upd x v a c) | NONE => NONE) as)) /\
  (wstmt w (SUC n) (Store (Local x) [] k e) as =
     OPTION_MAP (\bs. no_outs with nx := bs)
       (OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (upd x v a c) | NONE => NONE) as)) /\
  (wstmt w (SUC n) (Seq p q) as =
     case wstmt w n p as of
       SOME o1 => (case wstmt w n q o1.nx of
                     SOME o2 => SOME (o2 with <| br := o1.br ++ o2.br ; co := o1.co ++ o2.co ; rt := o1.rt ++ o2.rt |>)
                   | NONE => NONE)
     | NONE => NONE) /\
  (wstmt w (SUC n) (If c p q) as =
     case wcond w c as of
       SOME l =>
         (case (wstmt w n p (MAP FST (FILTER SND l)), wstmt w n q (MAP FST (FILTER (\x. ~SND x) l))) of
            (SOME o1, SOME o2) => SOME (join_outs o1 o2)
          | _ => NONE)
     | NONE => NONE) /\
  (wstmt w (SUC n) (Break lab) as = SOME (no_outs with br := MAP (\a. (lab, a)) as)) /\
  (wstmt w (SUC n) (Continue lab) as = SOME (no_outs with co := MAP (\a. (lab, a)) as)) /\
  (wstmt w (SUC n) (Return k e) as =
     OPTION_MAP (\rs. no_outs with rt := rs)
       (OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (v, a with m := a.m with kn := c) | NONE => NONE) as)) /\
  (wstmt w (SUC n) (Loop name c step body) as =
     case OPT_MMAP (settle w) as of SOME as' => wloop w n name c step body as' as' | NONE => NONE) /\
  (wstmt w (SUC n) _ as = NONE) /\
  (wloop w 0 name c step body h as = NONE) /\
  (wloop w (SUC n) name c step body h as =
     case wcond w c (MAP (\g. g with dirty := []) h) of
       SOME l =>
         (case wstmt w n body (MAP FST (FILTER SND l)) of
            SOME ob =>
              (case wstmt w n step (ob.nx ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.co)) of
                 SOME os =>
                   (case OPT_MMAP (settle w) os.nx of
                      SOME bk =>
                        if covered w.sp h bk /\ covered w.sp h as /\ EVERY (cs_wf w.sp) h then
                          SOME <| nx := MAP FST (FILTER (\x. ~SND x) l) ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.br) ;
                                  br := FILTER (\(lab, a). ~mine name lab) ob.br ;
                                  co := FILTER (\(lab, a). ~mine name lab) ob.co ;
                                  rt := ob.rt |>
                        else wloop w n name c step body (widen w.sp h bk) as
                    | NONE => NONE)
               | NONE => NONE)
          | NONE => NONE)
     | NONE => NONE)
Termination
  WF_REL_TAC `measure (\x. case x of INL (_, n, _, _) => n | INR (_, n, _, _, _, _, _, _) => n)`
End

(* ---- The machine's moves, proved ---- *)

Theorem crel_mach:
  !data sp lo r a m s r' m' mm.
    crel data sp lo r a m s /\ cs_wf sp a /\ mrel data sp lo r' mm m' /\ ext r a.m.kn r' mm.kn ==>
    crel data sp lo r' (a with m := mm) m' s
Proof
  rw[crel_def, cs_wf_def, ext_def] >> irule env_rel_same >> qexistsl_tac [`a.m.kn.next`, `r`] >> fs[same_below_def]
QED

Theorem cs_wf_mach:
  !sp a mm. cs_wf sp a /\ ast_wf sp mm /\ a.m.kn.next <= mm.kn.next ==> cs_wf sp (a with m := mm)
Proof
  rw[cs_wf_def] >> irule env_below_mono >> qexists_tac `a.m.kn.next` >> simp[]
QED

Theorem advance_ok:
  !w a a' p r m s (wd:'w) fo host.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    advance w a = SOME a' ==>
    ?k r' m'. nrun fo host p k (m, wd) = (m', wd) /\ crel w.data w.sp w.lo r' a' m' s /\ cs_wf w.sp a' /\
              frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' a'.m.kn /\ a'.env = a.env
Proof
  rpt gen_tac >> strip_tac >> fs[advance_def] >> Cases_on `srun w.fuel w.code w.data w.sp w.lo a.m` >> fs[] >> gvs[] >>
  rename1 `srun _ _ _ _ _ _ = SOME mm` >>
  `mrel w.data w.sp w.lo r a.m m /\ ast_wf w.sp a.m` by fs[crel_def, cs_wf_def] >>
  qspecl_then [`w.fuel`, `w.code`, `w.data`, `w.sp`, `w.lo`, `a.m`, `mm`, `p`, `r`, `m`, `wd`, `fo`, `host`] mp_tac srun_ok >>
  simp[] >> strip_tac >> qexistsl_tac [`k`, `r'`, `m'`] >> simp[] >>
  `crel w.data w.sp w.lo r' (a with m := mm) m' s` by (irule crel_mach >> metis_tac[]) >>
  `cs_wf w.sp (a with m := mm)` by (irule cs_wf_mach >> fs[ext_def]) >>
  fs[crel_def, cs_wf_def]
QED

Theorem settle_ok:
  !w a a' p r m s (wd:'w) fo host.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    settle w a = SOME a' ==>
    ?k r' m'. nrun fo host p k (m, wd) = (m', wd) /\ crel w.data w.sp w.lo r' a' m' s /\ cs_wf w.sp a' /\
              frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' a'.m.kn
Proof
  rpt gen_tac >> strip_tac >> fs[settle_def] >> Cases_on `soft w.code a.m.at` >> fs[]
  >- (gvs[] >> qexistsl_tac [`0`, `r`, `m`] >> simp[nrun_def] >> irule ext_refl >> fs[crel_def, mrel_def, cs_wf_def, ast_wf_def]) >>
  drule_all advance_ok >> disch_then (qspecl_then [`wd`, `fo`, `host`] strip_assume_tac) >> metis_tac[]
QED

Theorem to_bnz_ok:
  !k w a a' p r m s (wd:'w) fo host.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    to_bnz w k a = SOME a' ==>
    ?j r' m'. nrun fo host p j (m, wd) = (m', wd) /\ crel w.data w.sp w.lo r' a' m' s /\ cs_wf w.sp a' /\
              frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' a'.m.kn
Proof
  Induct >> simp[to_bnz_def] >> rpt gen_tac >> strip_tac >>
  Cases_on `a.m.at < LENGTH w.code /\ (case EL a.m.at w.code of Bnz _ _ => T | _ => F)` >> fs[]
  >- (gvs[] >> qexistsl_tac [`0`, `r`, `m`] >> simp[nrun_def] >> irule ext_refl >> fs[crel_def, mrel_def, cs_wf_def, ast_wf_def]) >>
  Cases_on `advance w a` >> fs[] >> rename1 `advance w a = SOME a1` >>
  drule_all advance_ok >> disch_then (qspecl_then [`wd`, `fo`, `host`] strip_assume_tac) >>
  rename1 `nrun _ _ _ k1 _ = (m1, wd)` >> rename1 `ext r a.m.kn r1 a1.m.kn` >>
  first_x_assum (qspecl_then [`w`, `a1`, `a'`, `p`, `r1`, `m1`, `s`, `wd`, `fo`, `host`] mp_tac) >> simp[] >> strip_tac >>
  qexistsl_tac [`k1 + j`, `r'`, `m'`] >> simp[nrun_add] >> metis_tac[ext_trans]
QED

(* ---- Branches keep what is known well formed ---- *)

Theorem def_lits_below:
  !c x. ctx_wf c /\ below c.next x ==> EVERY (\(l, p). lit_below c.next l) (def_lits c x)
Proof
  rpt strip_tac >> simp[def_lits_def] >> rpt (CASE_TAC >> simp[]) >> gvs[lit_below_def] >>
  imp_res_tac ALOOKUP_MEM >> fs[ctx_wf_def, EVERY_MEM] >> res_tac >> fs[below_ops]
QED

Theorem assume_all_wf:
  !ls c nz. ctx_wf c /\ EVERY (\(l, p). lit_below c.next l) ls ==> ctx_wf (assume_all c ls nz)
Proof
  Induct >> simp[assume_all_def] >> rpt gen_tac >> PairCases_on `h` >> simp[assume_all_def] >> strip_tac >>
  Cases_on `assume c.rng c.lits (h0, h1 <=> nz)` >> simp[] >> first_x_assum irule >> fs[ctx_wf_def] >>
  drule_all assume_wf >> simp[]
QED

Theorem branch_wf:
  !c x b. ctx_wf c /\ below c.next x ==> ctx_wf (branch c x b)
Proof
  rw[branch_def] >> irule assume_all_wf >> simp[lit_below_def] >> irule def_lits_below >> simp[]
QED

(* ---- A branch, a condition, proved ---- *)

Theorem mrel_move:
  !data sp lo r a m k t m'. mrel data sp lo r a m /\ ctx_ok r k /\ m'.regs = m.regs /\ m'.mem = m.mem /\ m'.pc = t /\
    m'.stat = Running ==> mrel data sp lo r (a with <| at := t ; kn := k |>) m'
Proof
  rw[mrel_def] >> fs[]
QED

Theorem sbranch_ok:
  !w a l p r m s (wd:'w) fo host.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    sbranch w a = SOME l ==>
    ?m' b. nstep fo host p (m, wd) = (m', wd) /\ MEM b l /\ crel w.data w.sp w.lo r b m' s /\ cs_wf w.sp b /\
           ext r a.m.kn r b.m.kn
Proof
  rpt gen_tac >> strip_tac >> qpat_x_assum `sbranch _ _ = _` mp_tac >> simp[sbranch_def] >>
  Cases_on `a.m.at + 1 < LENGTH w.code` >> simp[] >>
  Cases_on `EL a.m.at w.code` >> simp[] >> rename1 `Bnz q t` >>
  Cases_on `getr a.m q` >> simp[] >> rename1 `getr a.m q = SOME x` >>
  Cases_on `t < LENGTH w.code` >> simp[] >> strip_tac >>
  `mrel w.data w.sp w.lo r a.m m /\ ast_wf w.sp a.m` by fs[crel_def, cs_wf_def] >>
  `m.pc = a.m.at /\ m.stat = Running` by fs[mrel_def] >>
  `m.regs q = i2w (lval r x)` by metis_tac[mrel_reg] >>
  `below a.m.kn.next x` by metis_tac[getr_below] >>
  `ctx_ok r a.m.kn /\ ctx_wf a.m.kn` by fs[mrel_def, ast_wf_def] >>
  `a.m.at < p.code_len /\ t < p.code_len /\ a.m.at + 1 < p.code_len` by fs[code_ok_def] >>
  `fetch p a.m.at = SOME (Bnz q t)` by (fs[code_ok_def] >> metis_tac[]) >>
  `nstep fo host p (m, wd) = exec fo host p m wd (Bnz q t)` by simp[nstep_def] >>
  qabbrev_tac `tk = ((i2w (lval r x) : word64) <> 0w)` >>
  qspecl_then [`a.m.kn`, `x`, `tk`, `r`] mp_tac branch_ok >> impl_tac >- simp[Abbr `tk`] >> strip_tac >>
  `ctx_wf (branch a.m.kn x tk)` by (irule branch_wf >> simp[]) >>
  `~infeasible (branch a.m.kn x tk)` by metis_tac[infeasible_ok] >>
  qabbrev_tac `pc' = if tk then t else a.m.at + 1` >>
  `mrel w.data w.sp w.lo r (a.m with <| at := pc' ; kn := branch a.m.kn x tk |>)
        (m with <| regs := m.regs ; mem := m.mem ; pc := pc' ; stat := Running |>)` by
    (qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `a.m`, `m`, `branch a.m.kn x tk`, `pc'`,
                  `m with <| regs := m.regs ; mem := m.mem ; pc := pc' ; stat := Running |>`] mp_tac mrel_move >> simp[]) >>
  qexists_tac `m with <| regs := m.regs ; mem := m.mem ; pc := pc' ; stat := Running |>` >>
  qexists_tac `a with m := a.m with <| at := pc' ; kn := branch a.m.kn x tk |>` >>
  rpt conj_tac
  >- (simp[exec_def, goto_def, Abbr `pc'`, Abbr `tk`] >> rw[] >> fs[])
  >- (qpat_x_assum `_ = l` (SUBST_ALL_TAC o SYM) >> Cases_on `tk` >> fs[Abbr `pc'`])
  >- (qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `a`, `m`, `s`, `r`,
                   `m with <| regs := m.regs ; mem := m.mem ; pc := pc' ; stat := Running |>`,
                   `a.m with <| at := pc' ; kn := branch a.m.kn x tk |>`] mp_tac crel_mach >>
      impl_tac >- (rpt conj_tac >> TRY (first_assum ACCEPT_TAC) >> 
                   fs[ext_def, same_below_def]) >>
      simp[])
  >- (irule cs_wf_mach >> fs[ast_wf_def])
  >> simp[ext_def, same_below_def]
QED

Theorem split_ok:
  !n w f a l p r m s (wd:'w) fo host.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    bf_below a.m.kn.next f /\ split w n f a = SOME l ==>
    ?k r' m' b. nrun fo host p k (m, wd) = (m', wd) /\ MEM (b, bval r f) l /\ crel w.data w.sp w.lo r' b m' s /\
                cs_wf w.sp b /\ frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' b.m.kn
Proof
  Induct >> simp[split_def] >> rpt gen_tac >> strip_tac >>
  Cases_on `bdecide a.m.kn f` >> fs[]
  >- (Cases_on `to_bnz w 6 a` >> fs[] >> rename1 `to_bnz w 6 a = SOME a0` >>
      drule_all to_bnz_ok >> disch_then (qspecl_then [`wd`, `fo`, `host`] strip_assume_tac) >>
      rename1 `nrun _ _ _ j0 _ = (m0, wd)` >> rename1 `ext r a.m.kn r0 a0.m.kn` >>
      Cases_on `sbranch w a0` >> fs[] >> rename1 `sbranch w a0 = SOME l0` >>
      qspecl_then [`w`, `a0`, `l0`, `p`, `r0`, `m0`, `s`, `wd`, `fo`, `host`] mp_tac sbranch_ok >> simp[] >> strip_tac >>
      rename1 `MEM b1 l0` >>
      `bf_below b1.m.kn.next f /\ bval r0 f = bval r f` by
        (fs[ext_def] >> conj_tac >- (irule bf_below_mono >> qexists_tac `a.m.kn.next` >> fs[]) >>
         irule bval_same >> qexists_tac `a.m.kn.next` >> fs[]) >>
      `?l1. split w n f b1 = SOME l1 /\ !y. MEM y l1 ==> MEM y l` by
        (qpat_x_assum `_ = SOME l` mp_tac >> qpat_x_assum `MEM b1 l0` mp_tac >>
         Cases_on `l0` >> simp[] >> Cases_on `t` >> simp[] >> TRY (Cases_on `t'` >> simp[]) >>
         rpt strip_tac >> gvs[AllCaseEqs()]) >>
      first_x_assum (qspecl_then [`w`, `f`, `b1`, `l1`, `p`, `r0`, `m'`, `s`, `wd`, `fo`, `host`] mp_tac) >>
      impl_tac >- fs[ext_def] >> strip_tac >>
      `MEM (b, bval r f) l` by (qpat_x_assum `bval r0 f <=> bval r f` (fn th => fs[GSYM th])) >>
      qexistsl_tac [`j0 + SUC k`, `r'`, `m''`, `b`] >>
      fs[nrun_add, nrun_def] >>
      `ext r a.m.kn r0 b1.m.kn` by (qspecl_then [`r`, `a.m.kn`, `r0`, `a0.m.kn`, `r0`, `b1.m.kn`] mp_tac ext_trans >> fs[]) >>
      qspecl_then [`r`, `a.m.kn`, `r0`, `b1.m.kn`, `r'`, `b.m.kn`] mp_tac ext_trans >> fs[]) >>
  `ctx_ok r a.m.kn /\ ctx_wf a.m.kn` by fs[crel_def, mrel_def, cs_wf_def, ast_wf_def] >>
  rename1 `bdecide a.m.kn f = SOME bb` >> `bval r f = bb` by (drule_all bdecide_ok >> simp[]) >>
  qpat_x_assum `_ = l` (SUBST_ALL_TAC o SYM) >>
  qexistsl_tac [`0`, `r`, `m`, `a`] >> simp[nrun_def] >> irule ext_refl >> simp[]
QED

Theorem mrel_kn:
  !data sp lo r r1 a m k. mrel data sp lo r a m /\ ast_wf sp a /\ same_below a.kn.next r r1 /\ ctx_ok r1 k ==>
    mrel data sp lo r1 (a with kn := k) m
Proof
  rpt strip_tac >>
  `ctx_ok r1 a.kn` by (irule ctx_ok_same >> fs[mrel_def, ast_wf_def] >> metis_tac[]) >>
  `mrel data sp lo r1 a m` by (irule mrel_same_below >> fs[] >> metis_tac[]) >>
  fs[mrel_def]
QED

Theorem opt_mmap_mem:
  !l f l' x. OPT_MMAP f l = SOME l' /\ MEM x l ==> ?y. f x = SOME y /\ MEM y l'
Proof
  Induct >> simp[] >> rpt gen_tac >> Cases_on `f h` >> simp[] >> Cases_on `OPT_MMAP f l` >> simp[] >>
  rw[] >> gvs[] >> metis_tac[]
QED

Theorem wcond1_ok:
  !w c a l p r m s (wd:'w) fo host t n.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    wcond1 w c a = SOME l /\ write w.ex s Truth c = Done (Bool t) n ==>
    ?k r' m' b. nrun fo host p k (m, wd) = (m', wd) /\ MEM (b, t) l /\ crel w.data w.sp w.lo r' b m' s /\
                cs_wf w.sp b /\ frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' b.m.kn
Proof
  rpt gen_tac >> strip_tac >> qpat_x_assum `wcond1 _ _ _ = _` mp_tac >> simp[wcond1_def] >>
  Cases_on `swrite a.m.kn w.ex a.env Truth c` >> simp[] >> rename1 `swrite _ _ _ _ _ = SOME pv` >> Cases_on `pv` >>
  rename1 `swrite _ _ _ _ _ = SOME (v, k)` >> Cases_on `v` >> simp[] >> rename1 `SBool f` >> strip_tac >>
  `ctx_ok r a.m.kn /\ ctx_wf a.m.kn /\ env_below a.m.kn.next a.env /\ env_rel r a.env s /\
   mrel w.data w.sp w.lo r a.m m /\ ast_wf w.sp a.m` by fs[crel_def, mrel_def, cs_wf_def, ast_wf_def] >>
  qspecl_then [`a.m.kn`, `w.ex`, `a.env`, `Truth`, `c`, `SBool f`, `k`, `r`, `s`, `Bool t`, `n`] mp_tac swrite_ok >>
  simp[] >> strip_tac >> rename1 `ext r a.m.kn r1 k` >>
  `bval r1 f = t /\ bf_below k.next f` by fs[svrel_def, sv_below_def] >>
  qabbrev_tac `a1 = a with m := a.m with kn := k` >>
  `mrel w.data w.sp w.lo r1 (a.m with kn := k) m` by
    (qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `r1`, `a.m`, `m`, `k`] mp_tac mrel_kn >> fs[ext_def]) >>
  `crel w.data w.sp w.lo r1 a1 m s` by
    (simp[Abbr `a1`] >> qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `a`, `m`, `s`, `r1`, `m`, `a.m with kn := k`] mp_tac crel_mach >>
     simp[]) >>
  `cs_wf w.sp a1` by (simp[Abbr `a1`] >> irule cs_wf_mach >> rpt conj_tac >> TRY (first_assum ACCEPT_TAC) >>
                      TRY (irule ast_wf_kn >> fs[ext_def] >> NO_TAC) >> fs[ext_def]) >>
  `frame_ok p w.data w.sp w.lo r1` by (fs[frame_ok_def, ext_def, same_below_def, cs_wf_def, ast_wf_def]) >>
  `a1.m.kn = k` by simp[Abbr `a1`] >>
  Cases_on `to_bnz w 6 a1` >> fs[]
  >- (qspecl_then [`w.fuel`, `w`, `f`, `a1`, `l`, `p`, `r1`, `m`, `s`, `wd`, `fo`, `host`] mp_tac split_ok >> simp[] >> strip_tac >>
      qexistsl_tac [`k'`, `r'`, `m'`, `b`] >> simp[] >>
      qspecl_then [`r`, `a.m.kn`, `r1`, `k`, `r'`, `b.m.kn`] mp_tac ext_trans >> simp[]) >>
  rename1 `to_bnz w 6 a1 = SOME a0` >>
  qspecl_then [`6`, `w`, `a1`, `a0`, `p`, `r1`, `m`, `s`, `wd`, `fo`, `host`] mp_tac to_bnz_ok >> simp[] >> strip_tac >>
  rename1 `nrun _ _ _ j0 _ = (m0, wd)` >> rename1 `ext r1 k r0 a0.m.kn` >>
  Cases_on `sbranch w a0` >> fs[] >> rename1 `sbranch w a0 = SOME l0` >>
  qspecl_then [`w`, `a0`, `l0`, `p`, `r0`, `m0`, `s`, `wd`, `fo`, `host`] mp_tac sbranch_ok >> simp[] >> strip_tac >>
  rename1 `MEM b1 l0` >>
  `bf_below b1.m.kn.next f /\ bval r0 f = t` by
    (fs[ext_def] >> conj_tac >- (irule bf_below_mono >> qexists_tac `k.next` >> fs[]) >>
     qpat_x_assum `bval r1 f = t` (SUBST1_TAC o SYM) >> irule bval_same >> qexists_tac `k.next` >> fs[]) >>
  `?l1. split w w.fuel f b1 = SOME l1 /\ !y. MEM y l1 ==> MEM y l` by
    (qpat_x_assum `_ = SOME l` mp_tac >> qpat_x_assum `MEM b1 l0` mp_tac >>
     Cases_on `l0` >> simp[] >> Cases_on `t'` >> simp[] >> TRY (Cases_on `t''` >> simp[]) >>
     rpt strip_tac >> gvs[AllCaseEqs()]) >>
  qspecl_then [`w.fuel`, `w`, `f`, `b1`, `l1`, `p`, `r0`, `m'`, `s`, `wd`, `fo`, `host`] mp_tac split_ok >> simp[] >> strip_tac >>
  `MEM (b, t) l` by (qpat_x_assum `bval r0 f = t` (fn th => fs[th])) >>
  qexistsl_tac [`j0 + SUC k'`, `r'`, `m''`, `b`] >> fs[nrun_add, nrun_def] >>
  `ext r a.m.kn r0 a0.m.kn` by (qspecl_then [`r`, `a.m.kn`, `r1`, `k`, `r0`, `a0.m.kn`] mp_tac ext_trans >> fs[]) >>
  `ext r a.m.kn r0 b1.m.kn` by (qspecl_then [`r`, `a.m.kn`, `r0`, `a0.m.kn`, `r0`, `b1.m.kn`] mp_tac ext_trans >> fs[]) >>
  qspecl_then [`r`, `a.m.kn`, `r0`, `b1.m.kn`, `r'`, `b.m.kn`] mp_tac ext_trans >> fs[]
QED

Theorem wcond_ok:
  !w c as l a p r m s (wd:'w) fo host t n.
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a /\
    MEM a as /\ wcond w c as = SOME l /\ write w.ex s Truth c = Done (Bool t) n ==>
    ?k r' m' b. nrun fo host p k (m, wd) = (m', wd) /\ MEM (b, t) l /\ crel w.data w.sp w.lo r' b m' s /\
                cs_wf w.sp b /\ frame_ok p w.data w.sp w.lo r' /\ ext r a.m.kn r' b.m.kn
Proof
  rpt gen_tac >> strip_tac >> fs[wcond_def] >> Cases_on `OPT_MMAP (wcond1 w c) as` >> fs[] >> rename1 `SOME ls` >>
  drule_all opt_mmap_mem >> strip_tac >> rename1 `wcond1 w c a = SOME la` >>
  drule_all wcond1_ok >> disch_then (qspecl_then [`wd`, `fo`, `host`] strip_assume_tac) >>
  qexistsl_tac [`k`, `r'`, `m'`, `b`] >> gvs[MEM_FLAT] >> metis_tac[]
QED

(* ---- Covering, proved ---- *)

Theorem lval_lsubst:
  !ts k sg r. lval r (lsubst sg (ts, k)) = tval (rsub sg r) ts + k
Proof
  Induct >> simp[lsubst_def, tval_def] >> rpt gen_tac >> PairCases_on `h` >>
  simp[tval_def] >> first_x_assum (qspecl_then [`k`, `sg`, `r`] mp_tac) >> simp[lsubst_def] >> strip_tac >>
  simp[rsub_def] >> CASE_TAC >> simp[] >> intLib.ARITH_TAC
QED

Theorem lval_subst:
  !x sg r. lval r (lsubst sg x) = lval (rsub sg r) x
Proof
  Cases >> simp[lval_lsubst, lval_def]
QED

Theorem holds_subst:
  !l sg r. holds r (litsubst sg l) = holds (rsub sg r) l
Proof
  Cases >> simp[litsubst_def, fahrSymTheory.holds_def, lval_subst]
QED

Theorem bval_subst:
  !f sg r. bval r (bsubst sg f) = bval (rsub sg r) f
Proof
  Induct >> simp[bsubst_def, bval_def, lval_subst, holds_subst]
QED

Theorem svrel_subst:
  !v sg r w. svrel r (svsubst sg v) w <=> svrel (rsub sg r) v w
Proof
  Cases >> simp[svsubst_def, svrel_def, vof_def, lval_subst, bval_subst]
QED

Theorem rsub_free:
  !fr l r a. ~MEM a fr ==> rsub (FILTER (\(a, y). MEM a fr) l) r a = r a
Proof
  rw[rsub_def] >> CASE_TAC >> imp_res_tac ALOOKUP_MEM >> fs[MEM_FILTER]
QED

Theorem tval_no_free[local]:
  !ts fr l r. EVERY (\(a, j). ~MEM a fr) ts ==> tval (rsub (FILTER (\(a, y). MEM a fr) l) r) ts = tval r ts
Proof
  Induct >> simp[tval_def] >> Cases >> rw[tval_def] >> simp[rsub_free]
QED

Theorem lval_no_free:
  !x fr l r. no_free fr x ==> lval (rsub (FILTER (\(a, y). MEM a fr) l) r) x = lval r x
Proof
  Cases >> rw[no_free_def, lval_def] >> simp[tval_no_free]
QED

Theorem holds_no_free:
  !l fr sl r. lit_no_free fr l ==> holds (rsub (FILTER (\(a, y). MEM a fr) sl) r) l = holds r l
Proof
  Cases >> rw[lit_no_free_def, fahrSymTheory.holds_def] >> simp[lval_no_free]
QED

Theorem cover_ok:
  !sp g b p data lo r m s.
    cover sp g b /\ crel data sp lo r b m s /\ frame_ok p data sp lo r ==>
    ?r'. crel data sp lo r' g m s /\ frame_ok p data sp lo r'
Proof
  rpt gen_tac >> strip_tac >>
  qabbrev_tac `sg = FILTER (\(a, y). MEM a g.free) (find_sigma g b)` >>
  qexists_tac `rsub sg r` >>
  `!a. ~MEM a g.free ==> rsub sg r a = r a` by (rpt strip_tac >> simp[Abbr `sg`, rsub_free]) >>
  `!x. no_free g.free x ==> lval (rsub sg r) x = lval r x` by (rpt strip_tac >> simp[Abbr `sg`, lval_no_free]) >>
  `!l. lit_no_free g.free l ==> holds (rsub sg r) l = holds r l` by (rpt strip_tac >> simp[Abbr `sg`, holds_no_free]) >>
  qpat_x_assum `cover _ _ _` mp_tac >> simp[cover_def, LET_THM] >> strip_tac >>
  `rsub sg r sp = r sp` by simp[] >>
  `mrel data sp lo r b.m m /\ env_rel r b.env s /\ s.fixed = [] /\ s.globals = []` by fs[crel_def] >>
  `ctx_ok r b.m.kn` by fs[mrel_def] >>
  simp[crel_def] >> rpt conj_tac
  (* the machine *)
  >- (qpat_x_assum `mrel _ _ _ _ b.m m` mp_tac >> simp[mrel_def] >> strip_tac >> rpt conj_tac >>
      FIRST [
        fs[] >> NO_TAC,
        (rpt strip_tac >>
         `EL i (ZIP (g.m.rs, b.m.rs)) = (EL i g.m.rs, EL i b.m.rs)` by (irule EL_ZIP >> fs[]) >>
         `LENGTH (ZIP (g.m.rs, b.m.rs)) = 16` by fs[LENGTH_ZIP] >>
         qpat_x_assum `EVERY _ (ZIP (g.m.rs, b.m.rs))` mp_tac >> simp[EVERY_EL] >>
         disch_then (qspec_then `i` mp_tac) >> asm_rewrite_tac[] >> simp[] >> strip_tac >>
         first_x_assum (qspecl_then [`i`, `lsubst sg x`] mp_tac) >> simp[lval_subst] >> NO_TAC),
        (qpat_x_assum `EVERY _ g.m.sl` mp_tac >> match_mp_tac EVERY_MONOTONIC >> Cases >> simp[] >> strip_tac >>
         imp_res_tac ALOOKUP_MEM >> qpat_x_assum `EVERY _ b.m.sl` mp_tac >> simp[EVERY_MEM] >>
         disch_then drule >> simp[lval_subst] >> NO_TAC),
        (simp[ctx_ok_def] >> rpt conj_tac >>
         FIRST [
           (simp[tbl_ok_def, EVERY_MEM] >> PairCases >> strip_tac >>
            qpat_x_assum `EVERY _ g.m.kn.tbl` mp_tac >> simp[EVERY_MEM] >> disch_then drule >> simp[] >> strip_tac >>
            `r e0 = opval e1 (MAP (lval r) e2)` by
              (qpat_x_assum `ctx_ok r b.m.kn` mp_tac >> simp[ctx_ok_def, tbl_ok_def, EVERY_MEM] >>
               disch_then (drule o CONJUNCT1) >> simp[]) >>
            `MAP (lval (rsub sg r)) e2 = MAP (lval r) e2` by (irule MAP_CONG >> simp[] >> rpt strip_tac >> fs[EVERY_MEM]) >>
            fs[] >> NO_TAC),
           (simp[rng_ok_def] >> qpat_x_assum `EVERY _ g.m.kn.rng` mp_tac >> match_mp_tac EVERY_MONOTONIC >>
            PairCases >> simp[] >> strip_tac >> fs[ctx_ok_def] >> drule_all within_ok >> simp[rsub_def] >>
            CASE_TAC >> simp[] >> NO_TAC),
           (simp[lits_ok_def] >> qpat_x_assum `EVERY _ g.m.kn.lits` mp_tac >> match_mp_tac EVERY_MONOTONIC >>
            PairCases >> simp[] >> strip_tac >> fs[ctx_ok_def] >> drule_all decide_ok >> simp[] >> NO_TAC)])])
  (* the variables *)
  >- (simp[env_rel_def] >> qpat_x_assum `EVERY _ g.env` mp_tac >> match_mp_tac EVERY_MONOTONIC >>
      PairCases >> simp[] >> rename1 `ALOOKUP b.env v` >> Cases_on `ALOOKUP b.env v` >> simp[] >>
      rename1 `ALOOKUP b.env v = SOME t` >> strip_tac >>
      imp_res_tac ALOOKUP_MEM >> qpat_x_assum `env_rel r b.env s` mp_tac >> simp[env_rel_def, EVERY_MEM] >>
      disch_then drule >> simp[] >> strip_tac >> qexists_tac `w` >> simp[]
      >- (gvs[svrel_subst]) >>
      Cases_on `x1` >> fs[] >> Cases_on `t` >> fs[] >> gvs[] >>
      rename1 `within b.m.kn.rng (imin + 1) imax (lsubst sg xx)` >>
      `rng_ok r b.m.kn.rng` by fs[ctx_ok_def] >>
      `imin + 1 <= lval r (lsubst sg xx) /\ lval r (lsubst sg xx) <= imax` by (drule_all within_ok >> simp[]) >>
      fs[svrel_def, vof_def, lval_subst] >> rw[] >> fs[imin_def] >> intLib.ARITH_TAC)
  >> fs[frame_ok_def]
QED

(* ---- The Fahr side of a state ---- *)

Theorem crel_warnings:
  !data sp lo r a m s n. crel data sp lo r a m (s with warnings := n) <=> crel data sp lo r a m s
Proof
  rw[crel_def, env_rel_def]
QED

Theorem crel_clean:
  !data sp lo r a m s. crel data sp lo r (a with dirty := []) m s <=> crel data sp lo r a m s
Proof
  rw[crel_def]
QED

Theorem cs_wf_clean:
  !sp a. cs_wf sp (a with dirty := []) <=> cs_wf sp a
Proof
  rw[cs_wf_def]
QED

Theorem mem_drop_key:
  !l x y v. MEM (y, v) (drop_key x l) ==> y <> x /\ MEM (y, v) l
Proof
  Induct >> simp[drop_key_def] >> Cases >> rw[drop_key_def] >> metis_tac[]
QED

Theorem env_rel_set:
  !r env s x v w. env_rel r env s /\ svrel r v w ==>
    env_rel r ((x, v)::drop_key x env) (s with vars := set_key x w s.vars)
Proof
  rw[env_rel_def, alookup_set_key, EVERY_MEM] >> PairCases_on `e` >> drule mem_drop_key >> strip_tac >>
  res_tac >> fs[]
QED

Theorem env_below_set:
  !n env x v. env_below n env /\ sv_below n v ==> env_below n ((x, v)::drop_key x env)
Proof
  rw[env_below_def, EVERY_MEM] >> PairCases_on `e` >> drule mem_drop_key >> strip_tac >> res_tac >> fs[]
QED

(* ---- Statements, proved ---- *)

Definition good_def:
  good w p r (a:cs) m (s:'a fahr$state) <=>
    code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a
End

(* How a statement ended, among the states the walk gave. *)
Definition sig_out_def:
  sig_out (rr:num -> int) (oo:outs) (b:cs) sig <=>
    case sig of
      Next => MEM b oo.nx
    | Breaks l => MEM (l, b) oo.br
    | Continues l => MEM (l, b) oo.co
    | Returns (SOME v) => ?sv. MEM (sv, b) oo.rt /\ svrel rr sv v
    | Returns NONE => F
End

Definition walks_def:
  walks w (P:'a program) fo host p st (as:cs list) oo <=>
    !f s t sig a r m (wd:'b).
      MEM a as /\ good w p r a m s /\ fahr$run f w.ex P s st = Ended t sig ==>
      ?k r' m' b. nrun fo host p k (m, wd) = (m', wd) /\ good w p r' b m' t /\ sig_out r' oo b sig
End

Theorem good_warnings:
  !w p r a m s n. good w p r a m (s with warnings := n) <=> good w p r a m s
Proof
  rw[good_def, crel_warnings]
QED

Theorem assign_step:
  !w x k e a c sv r m s v n p.
    good w p r a m s /\ swrite a.m.kn w.ex a.env k e = SOME (sv, c) /\ write w.ex s k e = Done v n ==>
    ?r'. good w p r' (upd x sv a c) m (s with vars := set_key x v s.vars) /\ svrel r' sv v
Proof
  rpt gen_tac >> strip_tac >>
  `ctx_ok r a.m.kn /\ ctx_wf a.m.kn /\ env_below a.m.kn.next a.env /\ env_rel r a.env s /\
   mrel w.data w.sp w.lo r a.m m /\ ast_wf w.sp a.m /\ s.fixed = [] /\ s.globals = []` by
    fs[good_def, crel_def, mrel_def, cs_wf_def, ast_wf_def] >>
  qspecl_then [`a.m.kn`, `w.ex`, `a.env`, `k`, `e`, `sv`, `c`, `r`, `s`, `v`, `n`] mp_tac swrite_ok >> simp[] >> strip_tac >>
  qexists_tac `r'` >> simp[good_def, upd_def] >> rpt conj_tac
  >- fs[good_def]
  >- fs[good_def, frame_ok_def, ext_def, same_below_def, ast_wf_def]
  >- (simp[crel_def] >> rpt conj_tac
      >- (qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `r'`, `a.m`, `m`, `c`] mp_tac mrel_kn >> fs[ext_def])
      >> irule env_rel_set >> simp[] >> irule env_rel_same >> qexistsl_tac [`a.m.kn.next`, `r`] >> fs[ext_def])
  >> simp[cs_wf_def] >> rpt conj_tac
  >- (irule ast_wf_kn >> fs[ext_def])
  >- (irule env_below_set >> simp[] >> irule env_below_mono >> qexists_tac `a.m.kn.next` >> fs[ext_def])
  >> fs[good_def, cs_wf_def]
QED

Theorem kn_step:
  !w a c r m s k e sv v n p.
    good w p r a m s /\ swrite a.m.kn w.ex a.env k e = SOME (sv, c) /\ write w.ex s k e = Done v n ==>
    ?r'. good w p r' (a with m := a.m with kn := c) m s /\ svrel r' sv v
Proof
  rpt gen_tac >> strip_tac >>
  `ctx_ok r a.m.kn /\ ctx_wf a.m.kn /\ env_below a.m.kn.next a.env /\ env_rel r a.env s /\
   mrel w.data w.sp w.lo r a.m m /\ ast_wf w.sp a.m` by fs[good_def, crel_def, mrel_def, cs_wf_def, ast_wf_def] >>
  qspecl_then [`a.m.kn`, `w.ex`, `a.env`, `k`, `e`, `sv`, `c`, `r`, `s`, `v`, `n`] mp_tac swrite_ok >> simp[] >> strip_tac >>
  qexists_tac `r'` >> simp[good_def] >> rpt conj_tac
  >- fs[good_def]
  >- fs[good_def, frame_ok_def, ext_def, same_below_def, ast_wf_def]
  >- (qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `a`, `m`, `s`, `r'`, `m`, `a.m with kn := c`] mp_tac crel_mach >>
      impl_tac >- (fs[good_def] >> qspecl_then [`w.data`, `w.sp`, `w.lo`, `r`, `r'`, `a.m`, `m`, `c`] mp_tac mrel_kn >> fs[ext_def]) >>
      simp[])
  >> irule cs_wf_mach >> fs[good_def] >> conj_tac >- fs[ext_def] >> irule ast_wf_kn >> fs[ext_def]
QED

Theorem bind_truth:
  !x tv n. bind x truth = Done tv n ==> ?n1. x = Done (Bool tv) n1
Proof
  Cases >> simp[bind_def] >> rename1 `truth a` >> Cases_on `a` >> simp[truth_def]
QED

Theorem sig_out_join:
  (!r o1 o2 b sig. sig_out r o1 b sig ==> sig_out r (join_outs o1 o2) b sig) /\
  (!r o1 o2 b sig. sig_out r o2 b sig ==> sig_out r (join_outs o1 o2) b sig)
Proof
  rw[sig_out_def, join_outs_def] >> Cases_on `sig` >> fs[] >> TRY (Cases_on `o'`) >> fs[] >> metis_tac[]
QED

Theorem good_ws:
  !w p r a m s n. good w p r a m (s with warnings := n) = good w p r a m s
Proof
  rw[good_warnings]
QED

Theorem walks_skip:
  !w P fo host p as. walks w P fo host p Skip as (no_outs with nx := as)
Proof
  rw[walks_def] >> Cases_on `f` >> fs[run_def] >> gvs[] >>
  qexistsl_tac [`0`, `r`, `m`, `a`] >> simp[nrun_def, sig_out_def, no_outs_def]
QED

Theorem walks_break:
  !w P fo host p lab as. walks w P fo host p (Break lab) as (no_outs with br := MAP (\a. (lab, a)) as)
Proof
  rw[walks_def] >> Cases_on `f` >> fs[run_def] >> gvs[] >>
  qexistsl_tac [`0`, `r`, `m`, `a`] >> simp[nrun_def, sig_out_def, no_outs_def, MEM_MAP]
QED

Theorem walks_continue:
  !w P fo host p lab as. walks w P fo host p (Continue lab) as (no_outs with co := MAP (\a. (lab, a)) as)
Proof
  rw[walks_def] >> Cases_on `f` >> fs[run_def] >> gvs[] >>
  qexistsl_tac [`0`, `r`, `m`, `a`] >> simp[nrun_def, sig_out_def, no_outs_def, MEM_MAP]
QED

Theorem walks_assign:
  !w P fo host p x k e as bs.
    OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (upd x v a c) | NONE => NONE) as = SOME bs ==>
    walks w P fo host p (Assign x k e) as (no_outs with nx := bs)
Proof
  simp[walks_def] >> rpt strip_tac >> Cases_on `f` >> fs[run_def] >>
  `s.fixed = []` by fs[good_def, crel_def] >>
  Cases_on `write w.ex s k e` >> fs[using_def, assign_def, set_name_def] >> rename1 `write w.ex s k e = Done vv nn` >> gvs[] >>
  drule_all opt_mmap_mem >> simp[] >>
  Cases_on `swrite a.m.kn w.ex a.env k e` >> simp[] >> rename1 `SOME vc` >> PairCases_on `vc` >> simp[] >> strip_tac >>
  qspecl_then [`w`, `x`, `k`, `e`, `a`, `vc1`, `vc0`, `r`, `m`, `s`, `vv`, `nn`, `p`] mp_tac assign_step >> simp[] >> strip_tac >>
  qexistsl_tac [`0`, `r'`, `m`, `upd x vc0 a vc1`] >> simp[nrun_def, sig_out_def, no_outs_def] >> fs[good_def, crel_def, env_rel_def]
QED

Theorem walks_store:
  !w P fo host p x k e as bs.
    OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (upd x v a c) | NONE => NONE) as = SOME bs ==>
    walks w P fo host p (Store (Local x) [] k e) as (no_outs with nx := bs)
Proof
  simp[walks_def] >> rpt strip_tac >> Cases_on `f` >> fs[run_def, locate_def, using_def] >>
  `s.fixed = []` by fs[good_def, crel_def] >>
  Cases_on `write w.ex s k e` >> fs[using_def, store_def, lookup_def, replace_def] >> rename1 `write w.ex s k e = Done vv nn` >>
  Cases_on `ALOOKUP s.vars x` >> fs[replace_def, assign_def, set_name_def] >> gvs[] >>
  drule_all opt_mmap_mem >> simp[] >>
  Cases_on `swrite a.m.kn w.ex a.env k e` >> simp[] >> rename1 `SOME vc` >> PairCases_on `vc` >> simp[] >> strip_tac >>
  qspecl_then [`w`, `x`, `k`, `e`, `a`, `vc1`, `vc0`, `r`, `m`, `s`, `vv`, `nn`, `p`] mp_tac assign_step >> simp[] >> strip_tac >>
  qexistsl_tac [`0`, `r'`, `m`, `upd x vc0 a vc1`] >> simp[nrun_def, sig_out_def, no_outs_def] >> fs[good_def, crel_def, env_rel_def]
QED

Theorem walks_return:
  !w P fo host p k e as rs.
    OPT_MMAP (\a. case swrite a.m.kn w.ex a.env k e of SOME (v, c) => SOME (v, a with m := a.m with kn := c) | NONE => NONE) as = SOME rs ==>
    walks w P fo host p (Return k e) as (no_outs with rt := rs)
Proof
  simp[walks_def] >> rpt strip_tac >> Cases_on `f` >> fs[run_def] >>
  Cases_on `write w.ex s k e` >> fs[using_def] >> rename1 `write w.ex s k e = Done vv nn` >> gvs[] >>
  drule_all opt_mmap_mem >> simp[] >>
  Cases_on `swrite a.m.kn w.ex a.env k e` >> simp[] >> rename1 `swrite _ _ _ _ _ = SOME vc` >> PairCases_on `vc` >> simp[] >> strip_tac >>
  qspecl_then [`w`, `a`, `vc1`, `r`, `m`, `s`, `k`, `e`, `vc0`, `vv`, `nn`, `p`] mp_tac kn_step >> simp[] >> strip_tac >>
  qexistsl_tac [`0`, `r'`, `m`, `a with m := a.m with kn := vc1`] >> simp[nrun_def, sig_out_def, no_outs_def, good_ws] >>
  qexists_tac `vc0` >> simp[]
QED

Theorem walks_seq:
  !w P fo host p q1 q2 as o1 o2.
    walks w P fo host p q1 as o1 /\ walks w P fo host p q2 o1.nx o2 ==>
    walks w P fo host p (Seq q1 q2) as (o2 with <| br := o1.br ++ o2.br ; co := o1.co ++ o2.co ; rt := o1.rt ++ o2.rt |>)
Proof
  rpt gen_tac >> strip_tac >> simp[Once walks_def] >> rpt strip_tac >> Cases_on `f` >> fs[run_def] >>
  Cases_on `run n w.ex P s q1` >> fs[ends_def] >> rename1 `run n w.ex P s q1 = Ended t1 sig1` >>
  qpat_x_assum `walks _ _ _ _ _ q1 _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
  disch_then (qspecl_then [`n`, `s`, `t1`, `sig1`, `a`, `r`, `m`, `wd`] mp_tac) >> simp[] >> strip_tac >>
  Cases_on `sig1 = Next` >> fs[]
  >- (qpat_x_assum `walks _ _ _ _ _ q2 _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
      disch_then (qspecl_then [`n`, `t1`, `t`, `sig`, `b`, `r'`, `m'`, `wd`] mp_tac) >> impl_tac >- fs[sig_out_def] >> strip_tac >>
      qexistsl_tac [`k + k'`, `r''`, `m''`, `b'`] >> asm_rewrite_tac[nrun_add] >> fs[sig_out_def] >>
      Cases_on `sig` >> fs[] >> TRY (Cases_on `o'`) >> fs[] >> metis_tac[])
  >> gvs[] >> qexistsl_tac [`k`, `r'`, `m'`, `b`] >> simp[] >> fs[sig_out_def] >>
  Cases_on `sig` >> fs[] >> TRY (Cases_on `o'`) >> fs[] >> metis_tac[]
QED

Theorem walks_if:
  !w P fo host p c q1 q2 as l o1 o2.
    wcond w c as = SOME l /\ walks w P fo host p q1 (MAP FST (FILTER SND l)) o1 /\
    walks w P fo host p q2 (MAP FST (FILTER (\x. ~SND x) l)) o2 ==>
    walks w P fo host p (If c q1 q2) as (join_outs o1 o2)
Proof
  rpt gen_tac >> strip_tac >> simp[Once walks_def] >> rpt strip_tac >> Cases_on `f` >> fs[run_def] >>
  Cases_on `bind (write w.ex s Truth c) truth` >> fs[using_def] >> rename1 `bind _ truth = Done tv nb` >>
  drule bind_truth >> strip_tac >>
  `code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a` by fs[good_def] >>
  qspecl_then [`w`, `c`, `as`, `l`, `a`, `p`, `r`, `m`, `s`, `wd`, `fo`, `host`, `tv`, `n1`] mp_tac wcond_ok >> simp[] >> strip_tac >>
  `good w p r' b m' (s with warnings := s.warnings + nb)` by simp[good_def, crel_warnings] >>
  Cases_on `tv` >> fs[]
  >- (qpat_x_assum `walks _ _ _ _ _ q1 _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
      disch_then (qspecl_then [`n`, `s with warnings := s.warnings + nb`, `t`, `sig`, `b`, `r'`, `m'`, `wd`] mp_tac) >>
      impl_tac >- (simp[MEM_MAP, MEM_FILTER] >> qexists_tac `(b, T)` >> simp[]) >> strip_tac >>
      qexistsl_tac [`k + k'`, `r''`, `m''`, `b'`] >> asm_rewrite_tac[nrun_add] >> simp[] >> metis_tac[sig_out_join])
  >> qpat_x_assum `walks _ _ _ _ _ q2 _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
  disch_then (qspecl_then [`n`, `s with warnings := s.warnings + nb`, `t`, `sig`, `b`, `r'`, `m'`, `wd`] mp_tac) >>
  impl_tac >- (simp[MEM_MAP, MEM_FILTER] >> qexists_tac `(b, F)` >> simp[]) >> strip_tac >>
  qexistsl_tac [`k + k'`, `r''`, `m''`, `b'`] >> asm_rewrite_tac[nrun_add] >> simp[] >> metis_tac[sig_out_join]
QED

Theorem walks_settle:
  !w P fo host p st as as' oo. OPT_MMAP (settle w) as = SOME as' /\ walks w P fo host p st as' oo ==> walks w P fo host p st as oo
Proof
  rpt gen_tac >> strip_tac >> simp[Once walks_def] >> rpt strip_tac >>
  drule_all opt_mmap_mem >> strip_tac >>
  `code_ok p w.code /\ frame_ok p w.data w.sp w.lo r /\ crel w.data w.sp w.lo r a m s /\ cs_wf w.sp a` by fs[good_def] >>
  qspecl_then [`w`, `a`, `y`, `p`, `r`, `m`, `s`, `wd`, `fo`, `host`] mp_tac settle_ok >> simp[] >> strip_tac >>
  qpat_x_assum `walks _ _ _ _ _ _ _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
  disch_then (qspecl_then [`f`, `s`, `t`, `sig`, `y`, `r'`, `m'`, `wd`] mp_tac) >> simp[good_def] >> strip_tac >>
  qexistsl_tac [`k + k'`, `r''`, `m''`, `b`] >> asm_rewrite_tac[nrun_add] >> simp[]
QED

Theorem loop_run:
  !w P fo host p name c step body h l ob os bk oo.
    wcond w c (MAP (\g. g with dirty := []) h) = SOME l /\
    walks w P fo host p body (MAP FST (FILTER SND l)) ob /\
    walks w P fo host p step (ob.nx ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.co)) os /\
    OPT_MMAP (settle w) os.nx = SOME bk /\ covered w.sp h bk /\ EVERY (cs_wf w.sp) h /\
    oo = <| nx := MAP FST (FILTER (\x. ~SND x) l) ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.br) ;
            br := FILTER (\(lab, a). ~mine name lab) ob.br ; co := FILTER (\(lab, a). ~mine name lab) ob.co ; rt := ob.rt |> ==>
    !f s t sig g r m wd. MEM g h /\ good w p r g m s /\ run f w.ex P s (Loop name c step body) = Ended t sig ==>
      ?k r' m' b. nrun fo host p k (m, wd) = (m', wd) /\ good w p r' b m' t /\ sig_out r' oo b sig
Proof
  rpt gen_tac >> strip_tac >> qpat_x_assum `oo = _` SUBST_ALL_TAC >> rename1 `Loop _ _ stp _` >>
  completeInduct_on `f` >> rpt strip_tac >>
  Cases_on `f` >- fs[run_def] >>
  qpat_x_assum `run _ _ _ _ _ = _` mp_tac >> simp[Once run_def] >>
  Cases_on `bind (write w.ex s Truth c) truth` >> simp[using_def] >> rename1 `bind _ truth = Done tv nb` >>
  drule bind_truth >> strip_tac >>
  qpat_x_assum `good _ _ _ g _ _` (strip_assume_tac o REWRITE_RULE [good_def]) >>
  `cs_wf w.sp g` by fs[EVERY_MEM] >>
  qspecl_then [`w`, `c`, `MAP (\g. g with dirty := []) h`, `l`, `g with dirty := []`, `p`, `r`, `m`, `s`, `wd`, `fo`, `host`, `tv`, `n1`]
    mp_tac wcond_ok >>
  impl_tac >- (simp[crel_clean, cs_wf_clean, MEM_MAP] >> metis_tac[]) >> strip_tac >>
  rename1 `MEM (b1, tv) l` >> rename1 `crel _ _ _ r1 b1 m1 s` >> rename1 `nrun _ _ _ k1 (m, wd) = (m1, wd)` >>
  `good w p r1 b1 m1 (s with warnings := nb + s.warnings)` by simp[good_def, crel_warnings] >>
  Cases_on `tv` >> simp[]
  >- (Cases_on `run n w.ex P (s with warnings := nb + s.warnings) body` >> simp[ends_def] >>
      rename1 `run n _ _ _ body = Ended v1 sig1` >>
      qpat_x_assum `walks _ _ _ _ _ body _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
      disch_then (qspecl_then [`n`, `s with warnings := nb + s.warnings`, `v1`, `sig1`, `b1`, `r1`, `m1`, `wd`] mp_tac) >>
      impl_tac >- (simp[MEM_MAP, MEM_FILTER] >> qexists_tac `(b1, T)` >> simp[]) >> strip_tac >>
      rename1 `nrun _ _ _ k2 (m1, wd) = (m2, wd)` >> rename1 `good w p r2 b2 m2 v1` >>
      Cases_on `turns name sig1` >> simp[]
      >- (Cases_on `run n w.ex P v1 stp` >> simp[ends_def] >> rename1 `run n _ _ v1 stp = Ended w2 out` >>
          Cases_on `out = Next` >> simp[] >> strip_tac >>
          qpat_x_assum `walks _ _ _ _ _ stp _ _` (mp_tac o REWRITE_RULE [walks_def]) >>
          disch_then (qspecl_then [`n`, `v1`, `w2`, `Next`, `b2`, `r2`, `m2`, `wd`] mp_tac) >>
          impl_tac
          >- (simp[] >> Cases_on `sig1` >> fs[turns_def, sig_out_def, MEM_MAP, MEM_FILTER] >>
              rename1 `MEM (lab, b2) ob.co` >> disj2_tac >> qexists_tac `(lab, b2)` >> simp[]) >>
          strip_tac >> rename1 `nrun _ _ _ k3 (m2, wd) = (m3, wd)` >> rename1 `good w p r3 b3 m3 w2` >>
          `MEM b3 os.nx` by fs[sig_out_def] >>
          drule_all opt_mmap_mem >> strip_tac >> rename1 `settle w b3 = SOME b4` >>
          qpat_x_assum `good w p r3 b3 m3 w2` (strip_assume_tac o REWRITE_RULE [good_def]) >>
          qspecl_then [`w`, `b3`, `b4`, `p`, `r3`, `m3`, `w2`, `wd`, `fo`, `host`] mp_tac settle_ok >> simp[] >> strip_tac >>
          rename1 `nrun _ _ _ k4 (m3, wd) = (m4, wd)` >> rename1 `crel _ _ _ r4 b4 m4 w2` >>
          `?g2. MEM g2 h /\ cover w.sp g2 b4` by
            (qpat_x_assum `covered _ _ bk` mp_tac >> simp[covered_def, EVERY_MEM, EXISTS_MEM] >> metis_tac[]) >>
          qspecl_then [`w.sp`, `g2`, `b4`, `p`, `w.data`, `w.lo`, `r4`, `m4`, `w2`] mp_tac cover_ok >> simp[] >> strip_tac >>
          rename1 `crel _ _ _ r5 g2 m4 w2` >>
          qpat_x_assum `!x. x < SUC n ==> _` (qspec_then `n` mp_tac) >> simp[] >>
          disch_then (qspecl_then [`w2`, `t`, `sig`, `g2`, `r5`, `m4`, `wd`] mp_tac) >>
          impl_tac >- (simp[good_def] >> fs[EVERY_MEM]) >> strip_tac >>
          qexistsl_tac [`k1 + k2 + k3 + k4 + k`, `r'`, `m'`, `b`] >> asm_rewrite_tac[nrun_add] >> simp[])
      >> rpt strip_tac >> qpat_x_assum `v1 = t` SUBST_ALL_TAC >> qpat_x_assum `_ = sig` (SUBST_ALL_TAC o SYM) >>
      qexistsl_tac [`k1 + k2`, `r2`, `m2`, `b2`] >> asm_rewrite_tac[nrun_add] >> simp[] >>
      Cases_on `sig1` >> fs[turns_def, broken_def, sig_out_def]
      >- (rename1 `MEM (lab, b2) ob.br` >> Cases_on `mine name lab` >> simp[sig_out_def, MEM_MAP, MEM_FILTER]
          >- (disj2_tac >> qexists_tac `(lab, b2)` >> simp[]))
      >- simp[MEM_FILTER]
      >> rename1 `Returns vo` >> Cases_on `vo` >> fs[sig_out_def] >> metis_tac[])
  >> rpt strip_tac >> qexistsl_tac [`k1`, `r1`, `m1`, `b1`] >> gvs[sig_out_def, MEM_MAP, MEM_FILTER] >>
  disj1_tac >> qexists_tac `(b1, F)` >> simp[]
QED

Theorem walks_loop:
  !w P fo host p name c step body h l ob os bk as oo.
    wcond w c (MAP (\g. g with dirty := []) h) = SOME l /\
    walks w P fo host p body (MAP FST (FILTER SND l)) ob /\
    walks w P fo host p step (ob.nx ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.co)) os /\
    OPT_MMAP (settle w) os.nx = SOME bk /\ covered w.sp h bk /\ covered w.sp h as /\ EVERY (cs_wf w.sp) h /\
    oo = <| nx := MAP FST (FILTER (\x. ~SND x) l) ++ MAP SND (FILTER (\(lab, a). mine name lab) ob.br) ;
            br := FILTER (\(lab, a). ~mine name lab) ob.br ; co := FILTER (\(lab, a). ~mine name lab) ob.co ; rt := ob.rt |> ==>
    walks w P fo host p (Loop name c step body) as oo
Proof
  rpt gen_tac >> strip_tac >> rename1 `Loop _ _ stp _` >>
  qspecl_then [`w`, `P`, `fo`, `host`, `p`, `name`, `c`, `stp`, `body`, `h`, `l`, `ob`, `os`, `bk`, `oo`] mp_tac loop_run >>
  impl_tac >- fs[] >> strip_tac >>
  simp[Once walks_def] >> rpt strip_tac >>
  `?g. MEM g h /\ cover w.sp g a` by (qpat_x_assum `covered _ _ as` mp_tac >> simp[covered_def, EVERY_MEM, EXISTS_MEM] >> metis_tac[]) >>
  qpat_x_assum `good _ _ _ a _ _` (strip_assume_tac o REWRITE_RULE [good_def]) >>
  qspecl_then [`w.sp`, `g`, `a`, `p`, `w.data`, `w.lo`, `r`, `m`, `s`] mp_tac cover_ok >> simp[] >> strip_tac >>
  first_x_assum (qspecl_then [`f`, `s`, `t`, `sig`, `g`, `r'`, `m`, `wd`] mp_tac) >>
  impl_tac >- (simp[good_def] >> fs[EVERY_MEM]) >> simp[]
QED

(* What the walk gives for a statement is how it can end, when it ends. *)
Theorem wstmt_ok:
  (!w n st as oo. wstmt w n st as = SOME oo ==> !(P:'a program) fo (host:'b hosts) p. walks w P fo host p st as oo) /\
  (!w n name c step body h as oo. wloop w n name c step body h as = SOME oo ==>
     !(P:'a program) fo (host:'b hosts) p. walks w P fo host p (Loop name c step body) as oo)
Proof
  ho_match_mp_tac wstmt_ind >> rpt conj_tac >> rpt gen_tac >> rpt strip_tac >>
  pop_assum mp_tac >> once_rewrite_tac[wstmt_def] >> simp[AllCaseEqs()] >> rpt strip_tac >> gvs[] >>
  FIRST (map (fn t => t >> NO_TAC) [
    MATCH_ACCEPT_TAC walks_skip, MATCH_ACCEPT_TAC walks_break, MATCH_ACCEPT_TAC walks_continue,
    irule walks_assign >> first_assum ACCEPT_TAC,
    irule walks_store >> first_assum ACCEPT_TAC,
    irule walks_return >> first_assum ACCEPT_TAC,
    irule walks_seq >> fs[],
    irule walks_if >> qexists_tac `l` >> fs[],
    irule walks_settle >> qpat_assum `OPT_MMAP (settle _) _ = SOME _` (irule_at Any) >> first_assum MATCH_ACCEPT_TAC,
    rename1 `Loop _ _ stp _` >> qmatch_goalsub_abbrev_tac `walks _ _ _ _ _ _ _ OO` >>
      qspecl_then [`w`, `P`, `fo`, `host`, `p`, `name`, `c`, `stp`, `body`, `h`, `l`, `ob`, `os`, `bk`, `as`, `OO`] mp_tac walks_loop >>
      impl_tac >- (rpt conj_tac >> TRY (first_assum MATCH_ACCEPT_TAC) >> simp[Abbr`OO`]) >> simp[]])
QED
