(* Numbers worked out without knowing them, for checking compiled code against the definition.

   A sum is a constant plus whole multiples of atoms. An atom is a number not known, or one defined from sums by an operation the machine
   has, such as a checked add or a comparison. A word in a register or in memory is always the low 64 bits of a sum. What is known about the
   atoms is a range for each and whether some comparisons hold. Nothing here says how the sums are found: that is the checker's. *)
Theory fahrSym
Ancestors
  machine integer_word words integer list rich_list alist
Libs
  wordsLib intLib

(* ---- Sums ---- *)

(* The atoms with their multiples, in increasing order of atom and none zero, and a constant. *)
Type lin = ``:(num # int) list # int``

Definition tval_def:
  (tval (r:num -> int) [] = 0) /\
  (tval r ((a:num, k:int)::ts) = k * r a + tval r ts)
End

Definition lval_def:
  lval r ((ts, c):lin) = tval r ts + c
End

Definition tadd_def:
  (tadd [] ys = ys) /\
  (tadd xs [] = xs) /\
  (tadd ((a:num, k:int)::xs) ((b, l)::ys) =
     if a < b then (a, k)::tadd xs ((b, l)::ys)
     else if b < a then (b, l)::tadd ((a, k)::xs) ys
     else if k + l = 0 then tadd xs ys else (a, k + l)::tadd xs ys)
Termination
  WF_REL_TAC `measure (\(xs, ys). LENGTH xs + LENGTH ys)` >> simp[]
End

Definition tscale_def:
  tscale (k:int) (ts:(num # int) list) = if k = 0 then [] else MAP (\(a, l). (a, k * l)) ts
End

Definition lconst_def:
  lconst (c:int) : lin = ([], c)
End

Definition latom_def:
  latom (a:num) : lin = ([(a, 1)], 0)
End

Definition ladd_def:
  ladd ((xs, c):lin) ((ys, d):lin) : lin = (tadd xs ys, c + d)
End

Definition lscale_def:
  lscale k ((xs, c):lin) : lin = (tscale k xs, k * c)
End

Definition lsub_def:
  lsub x y = ladd x (lscale (-1) y)
End

(* The number a sum is, if it has no atoms. *)
Definition lnum_def:
  lnum ((xs, c):lin) = if NULL xs then SOME c else NONE
End

Theorem cancel_mul[local]:
  !k l x:int. k + l = 0 ==> l * x = -(k * x)
Proof
  rpt strip_tac >> `l = -k` by intLib.ARITH_TAC >> simp[integerTheory.INT_MUL_LNEG]
QED

Theorem tval_tadd:
  !xs ys r. tval r (tadd xs ys) = tval r xs + tval r ys
Proof
  recInduct tadd_ind >> rw[tadd_def, tval_def, integerTheory.INT_RDISTRIB] >> gvs[] >>
  TRY (`a = b` by decide_tac) >> gvs[] >> imp_res_tac cancel_mul >> fs[] >> rpt (pop_assum kall_tac) >> intLib.ARITH_TAC
QED

Theorem tval_map_scale[local]:
  !ts k r. tval r (MAP (\(a, l). (a, k * l)) ts) = k * tval r ts
Proof
  Induct >> simp[tval_def] >> Cases >> simp[tval_def, integerTheory.INT_LDISTRIB, integerTheory.INT_MUL_ASSOC]
QED

Theorem tval_tscale:
  !ts k r. tval r (tscale k ts) = k * tval r ts
Proof
  rw[tscale_def, tval_map_scale, tval_def]
QED

Theorem lval_simps[simp]:
  (!r c. lval r (lconst c) = c) /\
  (!r a. lval r (latom a) = r a) /\
  (!r x y. lval r (ladd x y) = lval r x + lval r y) /\
  (!r k x. lval r (lscale k x) = k * lval r x) /\
  (!r x y. lval r (lsub x y) = lval r x - lval r y)
Proof
  rpt conj_tac >> rpt gen_tac >>
  TRY (PairCases_on `x`) >> TRY (PairCases_on `y`) >>
  simp[lval_def, lconst_def, latom_def, tval_def, ladd_def, lscale_def, lsub_def, tval_tadd, tval_tscale] >>
  simp[integerTheory.INT_LDISTRIB] >> intLib.ARITH_TAC
QED

Theorem lnum_some:
  !x c r. lnum x = SOME c ==> lval r x = c
Proof
  rpt gen_tac >> PairCases_on `x` >> Cases_on `x0` >> simp[lnum_def, lval_def, tval_def]
QED

(* ---- Atoms that are defined ---- *)

(* What an atom can be defined as. Alu is an operation of the machine on the low 64 bits of two sums, and gives the result as a signed
   number, so that its low 64 bits are the word the machine has. Mul is an exact product, Le whether a sum is at most 0 and Eq whether it is
   0, each as 1 or 0. *)
Datatype: op = OAlu alu | OExt ext | ODivs | ORems | OMul | OLe | OEq
End

Definition opval_def:
  (opval (OAlu f) [x; y] = w2i (alu_eval f (i2w x) (i2w y) : word64)) /\
  (opval (OExt f) [x] = w2i (ext_eval f (i2w x : word64))) /\
  (opval ODivs [x; y] = w2i (i2w (w2i (i2w x : word64) quot w2i (i2w y : word64)) : word64)) /\
  (opval ORems [x; y] = w2i (i2w (w2i (i2w x : word64) rem w2i (i2w y : word64)) : word64)) /\
  (opval OMul [x; y] = x * y) /\
  (opval OLe [x] = if x <= 0 then 1 else 0) /\
  (opval OEq [x] = if x = 0 then 1 else 0) /\
  (opval _ _ = 0)
End

(* Each defined atom is what its operation gives. *)
Definition tbl_ok_def:
  tbl_ok r (tbl : (num # op # lin list) list) <=> EVERY (\(a, q, xs). r a = opval q (MAP (lval r) xs)) tbl
End

(* An atom with the same definition as one already there is that one. *)
Definition find_def_def:
  (find_def q xs [] = NONE) /\
  (find_def q xs ((a, p, ys)::tbl) = if p = q /\ ys = xs then SOME a else find_def q xs tbl)
End

Theorem find_def_ok:
  !tbl q xs a r. find_def q xs tbl = SOME a /\ tbl_ok r tbl ==> r a = opval q (MAP (lval r) xs)
Proof
  Induct >> simp[find_def_def] >> rpt gen_tac >> PairCases_on `h` >> rw[find_def_def, tbl_ok_def] >>
  gvs[tbl_ok_def]
QED

(* ---- Ranges ---- *)

(* lo <= r a <= hi for each entry. The first entry for an atom is the narrowest. *)
Definition rng_ok_def:
  rng_ok r (rng : (num # int # int) list) <=> EVERY (\(a, lo, hi). lo <= r a /\ r a <= hi) rng
End

Theorem mul_bounds[local]:
  !k lo x hi:int. lo <= x /\ x <= hi ==>
    (if 0 <= k then k * lo else k * hi) <= k * x /\ k * x <= (if 0 <= k then k * hi else k * lo)
Proof
  rpt gen_tac >> strip_tac >> Cases_on `0 <= k` >> simp[]
  >- (`0 <= k * (x - lo) /\ 0 <= k * (hi - x)` by (conj_tac >> irule integerTheory.INT_LE_MUL >> intLib.ARITH_TAC) >>
      fs[integerTheory.INT_SUB_LDISTRIB] >> intLib.ARITH_TAC) >>
  `0 <= -k * (x - lo) /\ 0 <= -k * (hi - x)` by (conj_tac >> irule integerTheory.INT_LE_MUL >> intLib.ARITH_TAC) >>
  fs[integerTheory.INT_SUB_LDISTRIB, integerTheory.INT_MUL_LNEG] >> intLib.ARITH_TAC
QED

Definition trange_def:
  (trange rng [] = SOME (0i, 0i)) /\
  (trange rng ((a:num, k:int)::ts) =
     case (ALOOKUP rng a, trange rng ts) of
       (SOME (lo, hi), SOME (l2, h2)) =>
         SOME ((if 0 <= k then k * lo else k * hi) + l2, (if 0 <= k then k * hi else k * lo) + h2)
     | _ => NONE)
End

Definition lrange_def:
  lrange rng ((ts, c):lin) = case trange rng ts of SOME (lo, hi) => SOME (lo + c, hi + c) | NONE => NONE
End

Theorem alookup_rng[local]:
  !rng a lo hi r. rng_ok r rng /\ ALOOKUP rng a = SOME (lo, hi) ==> lo <= r a /\ r a <= hi
Proof
  rpt gen_tac >> strip_tac >> imp_res_tac ALOOKUP_MEM >> fs[rng_ok_def, EVERY_MEM] >> res_tac >> fs[]
QED

Theorem trange_ok:
  !ts rng lo hi r. rng_ok r rng /\ trange rng ts = SOME (lo, hi) ==> lo <= tval r ts /\ tval r ts <= hi
Proof
  Induct >- simp[trange_def, tval_def] >> rpt gen_tac >> PairCases_on `h` >> simp[trange_def, tval_def] >>
  Cases_on `ALOOKUP rng h0` >> simp[] >> rename1 `ALOOKUP rng h0 = SOME p` >> PairCases_on `p` >>
  Cases_on `trange rng ts` >> simp[] >> rename1 `trange rng ts = SOME q` >> PairCases_on `q` >> simp[] >>
  strip_tac >> drule_all alookup_rng >> strip_tac >> first_x_assum drule_all >> strip_tac >>
  qspecl_then [`h1`, `p0`, `r h0`, `p1`] mp_tac mul_bounds >> simp[] >> strip_tac >> gvs[] >> intLib.ARITH_TAC
QED

Theorem lrange_ok:
  !x rng lo hi r. rng_ok r rng /\ lrange rng x = SOME (lo, hi) ==> lo <= lval r x /\ lval r x <= hi
Proof
  rpt gen_tac >> PairCases_on `x` >> simp[lrange_def, lval_def] >> CASE_TAC >> PairCases_on `x` >> rw[] >>
  drule_all trange_ok >> intLib.ARITH_TAC
QED

(* Whether a sum certainly lies between lo and hi. *)
Definition within_def:
  within rng lo hi x <=> case lrange rng x of SOME (a, b) => lo <= a /\ b <= hi | NONE => F
End

Theorem within_ok:
  !rng lo hi x r. rng_ok r rng /\ within rng lo hi x ==> lo <= lval r x /\ lval r x <= hi
Proof
  rw[within_def] >> Cases_on `lrange rng x` >> fs[] >> rename1 `lrange rng x = SOME p` >> PairCases_on `p` >> fs[] >>
  drule_all lrange_ok >> intLib.ARITH_TAC
QED

(* ---- Comparisons ---- *)

(* A sum is at most 0, or is 0. *)
Datatype: lit = LLe lin | LEq lin
End

Definition holds_def:
  (holds r (LLe x) <=> lval r x <= 0) /\
  (holds r (LEq x) <=> lval r x = 0)
End

Definition lits_ok_def:
  lits_ok r (fs : (lit # bool) list) <=> EVERY (\(l, b). holds r l = b) fs
End

(* The same comparison in one form, so that two ways of writing it are the same: the first atom has a multiple above 0. A sum above 0 is one
   that is at least 1, since the atoms are whole numbers. *)
Definition lead_neg_def:
  lead_neg ((ts, c):lin) = case ts of [] => F | (a, k)::_ => k < 0
End

Definition canon_def:
  (canon (LLe x, b) = if lead_neg x then (LLe (ladd (lscale (-1) x) (lconst 1)), ~b) else (LLe x, b)) /\
  (canon (LEq x, b) = if lead_neg x then (LEq (lscale (-1) x), b) else (LEq x, b))
End

Theorem canon_ok:
  !l b r. holds r (FST (canon (l, b))) = SND (canon (l, b)) <=> holds r l = b
Proof
  Cases >> Cases_on `b` >> rw[canon_def, holds_def] >> intLib.ARITH_TAC
QED

(* Whether a comparison holds, from what is known, if that settles it. *)
Definition decide_def:
  decide rng fs l =
    let (c, p) = canon (l, T) in
    case ALOOKUP fs c of
      SOME b => SOME (b = p)
    | NONE =>
        case l of
          LLe x => (case lrange rng x of SOME (lo, hi) => if hi <= 0 then SOME T else if 0 < lo then SOME F else NONE | NONE => NONE)
        | LEq x => (case lrange rng x of SOME (lo, hi) => if lo = 0 /\ hi = 0 then SOME T else if 0 < lo \/ hi < 0 then SOME F else NONE
                                       | NONE => NONE)
End

Theorem decide_ok:
  !rng fs l b r. rng_ok r rng /\ lits_ok r fs /\ decide rng fs l = SOME b ==> holds r l = b
Proof
  rpt gen_tac >> strip_tac >> Cases_on `canon (l, T)` >> rename1 `canon (l, T) = (c, p)` >>
  fs[decide_def] >> Cases_on `ALOOKUP fs c` >> fs[]
  >- (Cases_on `l` >> fs[holds_def] >> rename1 `lrange rng x` >> Cases_on `lrange rng x` >> fs[] >>
      rename1 `lrange rng x = SOME q` >> PairCases_on `q` >> fs[] >> drule_all lrange_ok >> strip_tac >>
      qpat_x_assum `(if _ then _ else _) = _` mp_tac >> rw[] >> intLib.ARITH_TAC) >>
  imp_res_tac ALOOKUP_MEM >> fs[lits_ok_def, EVERY_MEM] >> res_tac >> fs[] >>
  qspecl_then [`l`, `T`, `r`] mp_tac canon_ok >> asm_simp_tac std_ss [] >> metis_tac[]
QED

(* What becomes known when a comparison is found to hold, or not: the comparison, and a narrower range when it is about one atom. *)
Definition narrow_def:
  narrow rng (l, b) =
    case l of
      LLe ([(a, 1)], c) =>
        (case ALOOKUP rng a of
           SOME (lo, hi) => if b then (a, lo, if -c < hi then -c else hi)::rng else (a, if lo < 1 - c then 1 - c else lo, hi)::rng
         | NONE => rng)
    | LEq ([(a, 1)], c) =>
        (case ALOOKUP rng a of SOME (lo, hi) => if b then (a, -c, -c)::rng else rng | NONE => rng)
    | _ => rng
End

Theorem narrow_ok:
  !rng l b r. rng_ok r rng /\ holds r l = b ==> rng_ok r (narrow rng (l, b))
Proof
  rpt gen_tac >> strip_tac >> simp[narrow_def] >> rpt (CASE_TAC >> fs[]) >> gvs[] >>
  imp_res_tac alookup_rng >> fs[rng_ok_def, holds_def, lval_def, tval_def] >> rw[] >> intLib.ARITH_TAC
QED

Definition assume_def:
  assume rng fs (l, b) = let c = canon (l, b) in (narrow rng c, c::fs)
End

Theorem assume_ok:
  !rng fs l b r rng' fs'. rng_ok r rng /\ lits_ok r fs /\ holds r l = b /\ assume rng fs (l, b) = (rng', fs') ==>
    rng_ok r rng' /\ lits_ok r fs'
Proof
  rpt gen_tac >> simp[assume_def] >> strip_tac >> gvs[] >>
  `holds r (FST (canon (l, holds r l))) = SND (canon (l, holds r l))` by metis_tac[canon_ok] >>
  Cases_on `canon (l, holds r l)` >> fs[lits_ok_def] >> irule narrow_ok >> simp[]
QED

(* ---- Words ---- *)

Definition imin_def:
  imin = -9223372036854775808i
End

Definition imax_def:
  imax = 9223372036854775807i
End

Theorem i2w_add:
  !x y. (i2w x : word64) + i2w y = i2w (x + y)
Proof
  simp[integer_wordTheory.word_i2w_add]
QED

Theorem i2w_mul:
  !x y. (i2w x : word64) * i2w y = i2w (x * y)
Proof
  simp[integer_wordTheory.word_i2w_mul]
QED

Theorem i2w_sub:
  !x y. (i2w x : word64) - i2w y = i2w (x - y)
Proof
  rpt gen_tac >> rewrite_tac[wordsTheory.word_sub_def, Once wordsTheory.WORD_NEG_MUL, integer_wordTheory.MULT_MINUS_ONE,
                             integer_wordTheory.word_i2w_add, integerTheory.int_sub]
QED

Theorem w2i_i2w64:
  !x. imin <= x /\ x <= imax ==> w2i (i2w x : word64) = x
Proof
  rw[imin_def, imax_def] >> irule integer_wordTheory.w2i_i2w >> simp[wordsTheory.INT_MIN_def, wordsTheory.INT_MAX_def]
QED

Theorem w2i_bounds:
  !w:word64. imin <= w2i w /\ w2i w <= imax
Proof
  gen_tac >> qspec_then `w` mp_tac integer_wordTheory.w2i_le >> qspec_then `w` mp_tac integer_wordTheory.w2i_ge >>
  simp[imin_def, imax_def, wordsTheory.INT_MIN_def, wordsTheory.INT_MAX_def]
QED

(* Two numbers whose difference is less than 2^64 either way have the same low 64 bits only if they are equal. *)
Theorem i2w_eq:
  !x y. -18446744073709551616 < x - y /\ x - y < 18446744073709551616 ==> ((i2w x : word64) = i2w y <=> x = y)
Proof
  rpt strip_tac >> eq_tac >> simp[] >> strip_tac >>
  `(i2w (x - y) : word64) = 0w` by metis_tac[i2w_sub, wordsTheory.WORD_SUB_REFL] >>
  `&w2n (i2w (x - y) : word64) = (x - y) % &dimword (:64)` by simp[integer_wordTheory.w2n_i2w] >>
  gvs[] >> pop_assum (mp_tac o GSYM) >> simp[] >>
  `&dimword (:64) <> 0 : int` by simp[] >> simp[integerTheory.INT_MOD_EQ0] >> strip_tac >>
  `?k. x - y = k * 18446744073709551616` by (fs[integerTheory.INT_DIVIDES] >> metis_tac[]) >>
  `k = 0` by intLib.ARITH_TAC >> gvs[] >> intLib.ARITH_TAC
QED
