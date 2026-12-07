(* Fahr's integers: the types, the overflow modes, and what each mode does with a number that does not fit.

   Numbers are HOL's integers, with no size. A destination says which of them it can hold, and fit puts one into it. *)
Theory fahrInt
Ancestors
  integer arithmetic
Libs
  intLib

(* i4 and u4 are packed two to a byte in an array; i128 to u256 take several words. Here each is only the numbers it holds. *)
Datatype: ity = I8 | I16 | I32 | I64 | U8 | U16 | U32 | U64 | I4 | U4 | I128 | I256 | U128 | U256
End

Datatype: mode = Modulo | Clamp | Panic | Assertive | Wassertive
End

(* A destination: modulo u8, clamp i64 in 0..100, or i64 in 0..100, which is the only one with no mode. A range is from its first number up to,
   and not including, its second. *)
Datatype: dest = <| mode : mode option ; ity : ity ; range : (int # int) option |>
End

Definition signed_def:
  signed t <=> t = I8 \/ t = I16 \/ t = I32 \/ t = I64 \/ t = I4 \/ t = I128 \/ t = I256
End

(* How many numbers a type has. *)
Definition size_def:
  (size I8 = 256) /\ (size U8 = 256) /\
  (size I16 = 65536) /\ (size U16 = 65536) /\
  (size I32 = 4294967296) /\ (size U32 = 4294967296) /\
  (size I64 = 18446744073709551616) /\ (size U64 = 18446744073709551616:int) /\
  (size I4 = 16) /\ (size U4 = 16) /\
  (size I128 = 340282366920938463463374607431768211456) /\ (size U128 = 340282366920938463463374607431768211456) /\
  (size I256 = 115792089237316195423570985008687907853269984665640564039457584007913129639936) /\
  (size U256 = 115792089237316195423570985008687907853269984665640564039457584007913129639936)
End

(* How many bits a type has. *)
Definition width_def:
  (width I4 = 4n) /\ (width U4 = 4) /\ (width I8 = 8) /\ (width U8 = 8) /\ (width I16 = 16) /\ (width U16 = 16) /\
  (width I32 = 32) /\ (width U32 = 32) /\ (width I64 = 64) /\ (width U64 = 64) /\
  (width I128 = 128) /\ (width U128 = 128) /\ (width I256 = 256) /\ (width U256 = 256)
End

Definition half_def:
  (half I8 = 128) /\ (half U8 = 128) /\
  (half I16 = 32768) /\ (half U16 = 32768) /\
  (half I32 = 2147483648) /\ (half U32 = 2147483648) /\
  (half I64 = 9223372036854775808) /\ (half U64 = 9223372036854775808:int) /\
  (half I4 = 8) /\ (half U4 = 8) /\
  (half I128 = 170141183460469231731687303715884105728) /\ (half U128 = 170141183460469231731687303715884105728) /\
  (half I256 = 57896044618658097711785492504343953926634992332820282019728792003956564819968) /\
  (half U256 = 57896044618658097711785492504343953926634992332820282019728792003956564819968)
End

Definition low_def:
  low t = if signed t then - half t else 0
End

Definition high_def:
  high t = low t + size t
End

(* Only panic on a signed type with no range has Undefined, and keeps the type's lowest value for it. *)
Definition holds_undefined_def:
  holds_undefined d <=> d.mode = SOME Panic /\ signed d.ity /\ d.range = NONE
End

Definition from_def:
  from d = case d.range of SOME (a, b) => a | NONE => if holds_undefined d then low d.ity + 1 else low d.ity
End

Definition to_def:
  to d = case d.range of SOME (a, b) => b | NONE => high d.ity
End

(* A destination a program can declare: a range is not empty and is inside its type, and only a range can leave the mode out. *)
Definition dest_ok_def:
  dest_ok d <=>
    (case d.range of SOME (a, b) => low d.ity <= a /\ a < b /\ b <= high d.ity | NONE => d.mode <> NONE)
End

(* What comes of putting a number in a destination. Refused is a program the compiler does not accept: it has to prove this does not happen. *)
Datatype: fitted = Fits int | Warns int | Undef | Stops | Refused
End

Definition wrap_into_def:
  wrap_into a b (i:int) = a + (i - a) % (b - a)
End

Definition fit_def:
  fit d i =
    if from d <= i /\ i < to d then Fits i
    else case d.mode of
      SOME Modulo => Fits (wrap_into (from d) (to d) i)
    | SOME Clamp => Fits (if i < from d then from d else to d - 1)
    | SOME Assertive => Stops
    | SOME Wassertive => Warns (wrap_into (from d) (to d) i)
    | SOME Panic => if holds_undefined d then Undef else Refused
    | NONE => Refused
End

(* ---- What fit promises ---- *)

Theorem size_half:
  !t. size t = 2 * half t /\ 0 < half t
Proof
  Cases >> EVAL_TAC
QED

Theorem size_large[local]:
  !t. 16 <= size t
Proof
  Cases >> EVAL_TAC
QED

Theorem from_less_to:
  !d. dest_ok d ==> from d < to d
Proof
  gen_tac >> simp[dest_ok_def, from_def, to_def] >> Cases_on `d.range` >> simp[]
  >- (strip_tac >> mp_tac (Q.SPEC `d.ity` size_large) >> simp[high_def] >> IF_CASES_TAC >> ARITH_TAC)
  >> Cases_on `x` >> simp[]
QED

Theorem wrap_into_bounds:
  !a b i. a < b ==> a <= wrap_into a b i /\ wrap_into a b i < b
Proof
  rpt gen_tac >> strip_tac >> simp[wrap_into_def] >>
  `b - a <> 0 /\ ~(b - a < 0)` by ARITH_TAC >>
  mp_tac (Q.SPECL [`i - a`, `b - a`] INT_MOD_BOUNDS) >> simp[] >> ARITH_TAC
QED

(* A number that is put somewhere is in what the destination holds, in every mode. *)
Theorem fit_bounds:
  !d i j. dest_ok d /\ (fit d i = Fits j \/ fit d i = Warns j) ==> from d <= j /\ j < to d
Proof
  rpt gen_tac >> strip_tac >> imp_res_tac from_less_to >>
  gvs[fit_def, AllCaseEqs(), wrap_into_bounds] >> ARITH_TAC
QED

(* A number that fits is kept, in every mode. *)
Theorem fit_inside:
  !d i. from d <= i /\ i < to d ==> fit d i = Fits i
Proof
  simp[fit_def]
QED

(* Fitting twice is fitting once, so fitting a value that came from the same destination does nothing. *)
Theorem fit_twice:
  !d i j. dest_ok d /\ (fit d i = Fits j \/ fit d i = Warns j) ==> fit d j = Fits j
Proof
  metis_tac[fit_bounds, fit_inside]
QED

(* Only a panic type or a range with no mode can need a proof, and only an assertive one can stop. *)
Theorem fit_refused:
  !d i. fit d i = Refused ==> d.mode = NONE \/ d.mode = SOME Panic
Proof
  rw[fit_def, AllCaseEqs()] >> fs[]
QED

Theorem fit_stops:
  !d i. fit d i = Stops ==> d.mode = SOME Assertive
Proof
  rw[fit_def, AllCaseEqs()] >> fs[]
QED

Theorem fit_undef:
  !d i. fit d i = Undef ==> holds_undefined d
Proof
  rw[fit_def, AllCaseEqs()] >> fs[]
QED

(* modulo is the same wherever it is applied: after each +, - or *, or once at the end. *)
Theorem wrap_into_plus_multiple:
  !a b i k. a < b ==> wrap_into a b (i + k * (b - a)) = wrap_into a b i
Proof
  rpt strip_tac >> simp[wrap_into_def] >>
  `i + k * (b - a) - a = k * (b - a) + (i - a)` by ARITH_TAC >>
  `b - a <> 0` by ARITH_TAC >> simp[INT_MOD_ADD_MULTIPLES]
QED

Theorem wrap_into_multiple:
  !a b i. a < b ==> ?k. wrap_into a b i = i + k * (b - a)
Proof
  rpt strip_tac >> `b - a <> 0` by ARITH_TAC >>
  qexists `- ((i - a) / (b - a))` >> simp[wrap_into_def] >>
  mp_tac (Q.SPEC `b - a` INT_DIVISION) >> simp[] >>
  disch_then (qspec_then `i - a` strip_assume_tac) >>
  qabbrev_tac `q = (i - a) / (b - a)` >> qabbrev_tac `r = (i - a) % (b - a)` >>
  simp[INT_MUL_LNEG] >> ARITH_TAC
QED

Theorem wrap_into_add:
  !a b i j. a < b ==> wrap_into a b (wrap_into a b i + j) = wrap_into a b (i + j)
Proof
  rpt strip_tac >> drule wrap_into_multiple >> disch_then (qspec_then `i` strip_assume_tac) >>
  simp[] >> `i + k * (b - a) + j = (i + j) + k * (b - a)` by ARITH_TAC >>
  simp[wrap_into_plus_multiple]
QED

Theorem wrap_into_mul:
  !a b i j. a < b ==> wrap_into a b (wrap_into a b i * j) = wrap_into a b (i * j)
Proof
  rpt strip_tac >> drule wrap_into_multiple >> disch_then (qspec_then `i` strip_assume_tac) >>
  simp[] >> `(i + k * (b - a)) * j = i * j + (k * j) * (b - a)` by
    (simp[INT_RDISTRIB] >> metis_tac[INT_MUL_ASSOC, INT_MUL_COMM]) >>
  simp[wrap_into_plus_multiple]
QED

(* panic i64 is microFahr's i64. *)
Theorem fit_panic_i64:
  !i. fit <| mode := SOME Panic ; ity := I64 ; range := NONE |> i =
      if - 9223372036854775808 < i /\ i < 9223372036854775808 then Fits i else Undef
Proof
  rw[fit_def, from_def, to_def, holds_undefined_def, signed_def, low_def, high_def, half_def, size_def] >>
  ARITH_TAC
QED
