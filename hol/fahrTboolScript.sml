(* tbool, Fahr's three-valued bits, as frc lowers them: each position is true, false or unknown, held in two planes of a word, a
   known-zero plane and a known-one plane. An unknown position has neither bit set, and both set is the one state never made.

   Each operation on the planes is a few word operations. At every position it gives what Kleene's strong logic gives, and it never
   sets both planes where neither argument did. The word length is left open, so this holds for one word of 64 positions and for
   any other. *)
Theory fahrTbool
Ancestors
  words fcp
Libs
  wordsLib

(* One position. *)
Datatype: tv = Known bool | Unknown
End

(* Kleene's strong logic. *)
Definition knot_def:
  knot (Known a) = Known (~a) /\
  knot Unknown = Unknown
End

Definition kand_def:
  kand (Known a) (Known b) = Known (a /\ b) /\
  kand (Known a) Unknown = (if a then Unknown else Known F) /\
  kand Unknown (Known b) = (if b then Unknown else Known F) /\
  kand Unknown Unknown = Unknown
End

Definition kor_def:
  kor (Known a) (Known b) = Known (a \/ b) /\
  kor (Known a) Unknown = (if a then Known T else Unknown) /\
  kor Unknown (Known b) = (if b then Known T else Unknown) /\
  kor Unknown Unknown = Unknown
End

Definition kxor_def:
  kxor (Known a) (Known b) = Known (a <> b) /\
  kxor (Known a) Unknown = Unknown /\
  kxor Unknown y = Unknown
End

(* a ==> b is not a or b, and a <==> b is both ways. *)
Definition kimp_def:
  kimp x y = kor (knot x) y
End

Definition kiff_def:
  kiff x y = kand (kimp x y) (kimp y x)
End

(* Many positions: the known-zero plane, then the known-one plane. *)
Definition valid_def:
  valid ((z, t) : 'a word # 'a word) <=> (z && t = 0w)
End

Definition pos_def:
  pos ((z, t) : 'a word # 'a word) i = if t ' i then Known T else if z ' i then Known F else Unknown
End

(* What frc lowers each operation to. *)
Definition tnot_def:
  tnot ((z, t) : 'a word # 'a word) = (t, z)
End

Definition tand_def:
  tand ((z1, o1) : 'a word # 'a word) (z2, o2) = (z1 || z2, o1 && o2)
End

Definition tor_def:
  tor ((z1, o1) : 'a word # 'a word) (z2, o2) = (z1 && z2, o1 || o2)
End

Definition txor_def:
  txor ((z1, o1) : 'a word # 'a word) (z2, o2) = ((z1 && z2) || (o1 && o2), (o1 && z2) || (z1 && o2))
End

Definition timp_def:
  timp ((z1, o1) : 'a word # 'a word) (z2, o2) = (o1 && z2, z1 || o2)
End

Definition tiff_def:
  tiff ((z1, o1) : 'a word # 'a word) (z2, o2) = ((o1 && z2) || (z1 && o2), (o1 && o2) || (z1 && z2))
End

(* An ordinary word, every position known. *)
Definition tof_def:
  tof (w : 'a word) = (~w, w)
End

(* Every unknown position takes r's bit there, and every known one stays. The random cast and fill give r. *)
Definition tfill_def:
  tfill ((z, t) : 'a word # 'a word) (r : 'a word) = (z || (~t && ~r), t || (~z && r))
End

(* ---- Bits ---- *)

Theorem and_bit[local]:
  i < dimindex (:'a) ==> (((x : 'a word) && y) ' i <=> x ' i /\ y ' i)
Proof
  simp[word_and_def, fcpTheory.FCP_BETA]
QED

Theorem or_bit[local]:
  i < dimindex (:'a) ==> (((x : 'a word) || y) ' i <=> x ' i \/ y ' i)
Proof
  simp[word_or_def, fcpTheory.FCP_BETA]
QED

Theorem not_bit[local]:
  i < dimindex (:'a) ==> ((~(x : 'a word)) ' i <=> ~(x ' i))
Proof
  simp[word_1comp_def, fcpTheory.FCP_BETA]
QED

Theorem zero_bit[local]:
  i < dimindex (:'a) ==> ~((0w : 'a word) ' i)
Proof
  simp[word_0]
QED

Theorem max_bit[local]:
  i < dimindex (:'a) ==> (UINT_MAXw : 'a word) ' i
Proof
  simp[word_T]
QED

(* Valid is the same as: no position has both bits. *)
Theorem valid_bit:
  valid ((z, t) : 'a word # 'a word) <=> !i. i < dimindex (:'a) ==> ~(z ' i /\ t ' i)
Proof
  simp[valid_def, fcpTheory.CART_EQ, and_bit, zero_bit]
QED

(* ---- Each operation keeps the planes valid ---- *)

Theorem tnot_valid:
  valid x ==> valid (tnot x)
Proof
  PairCases_on `x` >> rw[valid_bit, tnot_def] >> metis_tac[]
QED

Theorem tand_valid:
  valid x /\ valid y ==> valid (tand x y)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit, tand_def, and_bit, or_bit] >> metis_tac[]
QED

Theorem tor_valid:
  valid x /\ valid y ==> valid (tor x y)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit, tor_def, and_bit, or_bit] >> metis_tac[]
QED

Theorem txor_valid:
  valid x /\ valid y ==> valid (txor x y)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit, txor_def, and_bit, or_bit] >> metis_tac[]
QED

Theorem timp_valid:
  valid x /\ valid y ==> valid (timp x y)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit, timp_def, and_bit, or_bit] >> metis_tac[]
QED

Theorem tiff_valid:
  valid x /\ valid y ==> valid (tiff x y)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit, tiff_def, and_bit, or_bit] >> metis_tac[]
QED

Theorem tof_valid:
  valid (tof w)
Proof
  rw[valid_bit, tof_def, not_bit]
QED

Theorem tfill_valid:
  valid x ==> valid (tfill x r)
Proof
  PairCases_on `x` >> rw[valid_bit, tfill_def, and_bit, or_bit, not_bit] >> metis_tac[]
QED

(* ---- Each operation gives Kleene's table at every position ---- *)

Theorem tnot_table:
  valid x /\ i < dimindex (:'a) ==> pos (tnot (x : 'a word # 'a word)) i = knot (pos x i)
Proof
  PairCases_on `x` >> rw[valid_bit] >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[tnot_def, pos_def] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> gvs[knot_def]
QED

Theorem tand_table:
  valid x /\ valid y /\ i < dimindex (:'a) ==>
  pos (tand (x : 'a word # 'a word) y) i = kand (pos x i) (pos y i)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit] >>
  first_x_assum (qspec_then `i` mp_tac) >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[tand_def, pos_def, and_bit, or_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `y0 ' i` >> Cases_on `y1 ' i` >>
  gvs[kand_def]
QED

Theorem tor_table:
  valid x /\ valid y /\ i < dimindex (:'a) ==>
  pos (tor (x : 'a word # 'a word) y) i = kor (pos x i) (pos y i)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit] >>
  first_x_assum (qspec_then `i` mp_tac) >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[tor_def, pos_def, and_bit, or_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `y0 ' i` >> Cases_on `y1 ' i` >>
  gvs[kor_def]
QED

Theorem txor_table:
  valid x /\ valid y /\ i < dimindex (:'a) ==>
  pos (txor (x : 'a word # 'a word) y) i = kxor (pos x i) (pos y i)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit] >>
  first_x_assum (qspec_then `i` mp_tac) >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[txor_def, pos_def, and_bit, or_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `y0 ' i` >> Cases_on `y1 ' i` >>
  gvs[kxor_def]
QED

Theorem timp_table:
  valid x /\ valid y /\ i < dimindex (:'a) ==>
  pos (timp (x : 'a word # 'a word) y) i = kimp (pos x i) (pos y i)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit] >>
  first_x_assum (qspec_then `i` mp_tac) >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[timp_def, pos_def, and_bit, or_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `y0 ' i` >> Cases_on `y1 ' i` >>
  gvs[kimp_def, knot_def, kor_def]
QED

Theorem tiff_table:
  valid x /\ valid y /\ i < dimindex (:'a) ==>
  pos (tiff (x : 'a word # 'a word) y) i = kiff (pos x i) (pos y i)
Proof
  PairCases_on `x` >> PairCases_on `y` >> rw[valid_bit] >>
  first_x_assum (qspec_then `i` mp_tac) >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[tiff_def, pos_def, and_bit, or_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `y0 ' i` >> Cases_on `y1 ' i` >>
  gvs[kiff_def, kimp_def, knot_def, kor_def, kand_def]
QED

(* ---- Casts and fill ---- *)

Theorem tof_table:
  i < dimindex (:'a) ==> pos (tof (w : 'a word)) i = Known (w ' i)
Proof
  rw[tof_def, pos_def, not_bit] >> Cases_on `w ' i` >> gvs[]
QED

(* Once every position is known, the known-one plane is the value, and the strict cast is that plane. *)
Theorem all_known:
  valid ((z, t) : 'a word # 'a word) /\ z || t = UINT_MAXw ==> (z, t) = tof t
Proof
  rpt strip_tac >> fs[valid_bit, tof_def, fcpTheory.CART_EQ, or_bit, not_bit, max_bit] >> metis_tac[]
QED

(* The fill leaves no position unknown, changes no known one, and gives each unknown one r's bit. *)
Theorem tfill_all_known:
  FST (tfill (x : 'a word # 'a word) r) || SND (tfill x r) = UINT_MAXw
Proof
  PairCases_on `x` >> rw[tfill_def, fcpTheory.CART_EQ, and_bit, or_bit, not_bit, max_bit] >> metis_tac[]
QED

Theorem tfill_known:
  valid x /\ i < dimindex (:'a) ==> pos (tfill (x : 'a word # 'a word) r) i <> Unknown
Proof
  PairCases_on `x` >> rw[valid_bit] >> first_x_assum (qspec_then `i` mp_tac) >>
  simp[tfill_def, pos_def, and_bit, or_bit, not_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `r ' i` >> gvs[]
QED

Theorem tfill_keeps:
  valid x /\ i < dimindex (:'a) /\ pos (x : 'a word # 'a word) i <> Unknown ==> pos (tfill x r) i = pos x i
Proof
  PairCases_on `x` >> rw[valid_bit] >> first_x_assum (qspec_then `i` mp_tac) >>
  qpat_x_assum `pos _ _ <> _` mp_tac >>
  simp[tfill_def, pos_def, and_bit, or_bit, not_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> gvs[]
QED

Theorem tfill_unknown:
  i < dimindex (:'a) /\ pos (x : 'a word # 'a word) i = Unknown ==> pos (tfill x r) i = Known (r ' i)
Proof
  PairCases_on `x` >> rw[] >> qpat_x_assum `pos _ _ = _` mp_tac >>
  simp[tfill_def, pos_def, and_bit, or_bit, not_bit] >>
  Cases_on `x0 ' i` >> Cases_on `x1 ' i` >> Cases_on `r ' i` >> gvs[]
QED
