(* Programs run by the definition. Each is the meaning of a few lines of Fahr, worked out by EVAL, so a change to the definition that changes one of them fails here. *)
Theory fahrTest
Ancestors
  fahr fahrInt integer finite_map alist
Libs
  intLib

val _ = computeLib.add_funs [FLOOKUP_UPDATE, FLOOKUP_EMPTY, FUPDATE_LIST_THM];

Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``
Overload rg[local] = ``\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``
Overload i64[local] = ``<| mode := SOME Panic ; ity := I64 ; range := NONE |>``
Overload env0[local] = ``\l. FEMPTY |++ l``

fun example name tm =
  let val clock = Timer.startRealTimer ()
      val th = EVAL tm
      val _ = print ("example " ^ name ^ " " ^ Time.toString (Timer.checkRealTimer clock) ^ " s\n")
  in if aconv (rhs (concl th)) T then save_thm (name, EQT_ELIM th)
     else (print ("example " ^ name ^ " failed: it gives\n" ^ thm_to_string th ^ "\n"); raise Fail name)
  end;

(* ---- One number too many, in each mode ---- *)

val _ = example "modulo_u8" ``put (ty Modulo U8) (Num 256) = Done (Num 0) 0``;
val _ = example "modulo_i16" ``put (ty Modulo I16) (Num 60000) = Done (Num (-5536)) 0``;
val _ = example "clamp_i16" ``put (ty Clamp I16) (Num 60000) = Done (Num 32767) 0``;
val _ = example "clamp_low" ``put (ty Clamp I16) (Num (-60000)) = Done (Num (-32768)) 0``;
val _ = example "panic_i16" ``put (ty Panic I16) (Num 32768) = Done Undefined 0``;
val _ = example "panic_lowest" ``put (ty Panic I16) (Num (-32768)) = Done Undefined 0``;
val _ = example "panic_u8" ``put (ty Panic U8) (Num 256) = Refuse``;
val _ = example "assertive_i16" ``put (ty Assertive I16) (Num 32768) = Stop``;
val _ = example "wassertive_i16" ``put (ty Wassertive I16) (Num 32768) = Done (Num (-32768)) 1``;

(* ---- The same on a range ---- *)

val _ = example "range_none" ``put (rg NONE I64 0 100) (Num 100) = Refuse``;
val _ = example "range_panic" ``put (rg (SOME Panic) I64 0 100) (Num 100) = Refuse``;
val _ = example "range_clamp" ``put (rg (SOME Clamp) I64 0 100) (Num 130) = Done (Num 99) 0``;
val _ = example "range_modulo" ``put (rg (SOME Modulo) I64 10 20) (Num 20) = Done (Num 10) 0``;
val _ = example "range_modulo_below" ``put (rg (SOME Modulo) I64 10 20) (Num 9) = Done (Num 19) 0``;
val _ = example "range_assertive" ``put (rg (SOME Assertive) I64 0 100) (Num 100) = Stop``;
val _ = example "range_wassertive" ``put (rg (SOME Wassertive) I64 0 100) (Num 100) = Done (Num 0) 1``;

(* ---- The destination decides: clamp i16 c = a + b - b, after each operation and once at the end ---- *)

Overload two[local] = ``env0 [("a", Num 30000); ("b", Num 30000)]``
Overload aplusbminusb[local] = ``Bin Minus (Bin Plus (Var "a") (Var "b")) (Var "b")``

val _ = example "express_each" ``write Each two (Int (ty Clamp I16)) aplusbminusb = Done (Num 2767) 0``;
val _ = example "express_end" ``write End two (Int (ty Clamp I16)) aplusbminusb = Done (Num 30000) 0``;
val _ = example "modulo_each" ``write Each two (Int (ty Modulo I16)) aplusbminusb = Done (Num 30000) 0``;
val _ = example "panic_each" ``write Each two (Int (ty Panic I16)) aplusbminusb = Done Undefined 0``;
val _ = example "warns_twice" ``write Each two (Int (ty Wassertive I16)) aplusbminusb = Done (Num 30000) 2``;

(* i64 in 0..100 n = 200 * 3 / 10: only the write has to be in range. *)
val _ = example "range_inside"
  ``write Each (env0 []) (Int (rg NONE I64 0 100)) (Bin Divide (Bin Times (Const 200) (Const 3)) (Const 10)) = Done (Num 60) 0``;

(* i64 in 0..100 n = n * 3 / 10 with n = 50 writes 15. With clamp, n * 3 is 99 first. *)
val _ = example "range_steps_plain"
  ``write Each (env0 [("n", Num 50)]) (Int (rg NONE I64 0 100)) (Bin Divide (Bin Times (Var "n") (Const 3)) (Const 10)) = Done (Num 15) 0``;
val _ = example "range_steps_clamp"
  ``write Each (env0 [("n", Num 50)]) (Int (rg (SOME Clamp) I64 0 100)) (Bin Divide (Bin Times (Var "n") (Const 3)) (Const 10)) = Done (Num 9) 0``;

(* clamp u8 a = big as u8 and big as modulo u8, where big is 300. *)
val _ = example "cast_follows" ``write Each (env0 [("big", Num 300)]) (Int (ty Clamp U8)) (Cast (ty Clamp U8) (Var "big")) = Done (Num 255) 0``;
val _ = example "cast_written" ``write Each (env0 [("big", Num 300)]) (Int (ty Clamp U8)) (Cast (ty Modulo U8) (Var "big")) = Done (Num 44) 0``;

(* Division cuts towards zero, and dividing by zero is refused. *)
val _ = example "divide" ``write Each (env0 []) (Int i64) (Bin Divide (Const (-7)) (Const 2)) = Done (Num (-3)) 0``;
val _ = example "remainder" ``write Each (env0 []) (Int i64) (Bin Remainder (Const (-7)) (Const 2)) = Done (Num (-1)) 0``;
val _ = example "divide_by_zero" ``write Each (env0 []) (Int i64) (Bin Divide (Const 1) (Const 0)) = Refuse``;

(* Undefined spreads, cannot be compared, and has no place in a clamp type. *)
val _ = example "spreads" ``write Each (env0 [("u", Undefined)]) (Int i64) (Bin Plus (Var "u") (Const 1)) = Done Undefined 0``;
val _ = example "not_compared" ``write Each (env0 [("u", Undefined)]) Whole (Compare Less i64 (Var "u") (Const 1)) = Refuse``;
val _ = example "no_place" ``write Each (env0 [("u", Undefined)]) (Int (ty Clamp I64)) (Var "u") = Refuse``;

(* and works out its second side only if the first holds: i in 0..2 and xs[i] == 5, where i is 7. *)
val _ = example "and_stops"
  ``write Each (env0 [("i", Num 7); ("xs", Arr [Num 5; Num 6])]) Whole
      (And (In i64 (Var "i") 0 2) (Compare Equal i64 (Index (Var "xs") i64 (Var "i")) (Const 5))) = Done (Bool F) 0``;

(* ---- Functions ---- *)

Definition result_of_def:
  result_of r = case r of Ended s (Returns v) => SOME (v, s.warnings) | _ => NONE
End

Definition call_def:
  call P f args =
    case ALOOKUP P f of
      SOME fn => result_of (run 2000 Each P <| vars := FEMPTY |++ ZIP (MAP FST fn.params, args) ; warnings := 0 |> fn.body)
    | NONE => NONE
End

(* sum_to and count_low, from examples/. *)
Definition sum_to_def:
  sum_to = <| params := [("n", Int (rg NONE I64 0 1000000))] ;
    body := Seq (Assign "total" (Int i64) (Const 0))
           (Seq (Assign "i" (Int (rg NONE I64 0 1000000)) (Const 0))
           (Seq (Loop NONE (Compare Less i64 (Var "i") (Var "n")) Skip
                  (Seq (Assign "i" (Int (rg NONE I64 0 1000000)) (Bin Plus (Var "i") (Const 1)))
                       (Assign "total" (Int i64) (Bin Plus (Var "total") (Var "i")))))
                (Return (Int i64) (Var "total")))) |>
End

val _ = example "sum_to_10" ``call [("sum_to", sum_to)] "sum_to" [Num 10] = SOME (SOME (Num 55), 0)``;

Definition count_low_def:
  count_low = <| params := [("n", Int (rg NONE I64 0 1000))] ;
    body := Seq (Assign "i" (Int (rg NONE I64 0 1000)) (Const 0))
           (Seq (Assign "c" (Int i64) (Const 0))
           (Seq (Loop NONE (Compare Less i64 (Var "i") (Var "n")) Skip
                  (Seq (If (Compare Less i64 (Var "i") (Const 500)) (Assign "c" (Int i64) (Bin Plus (Var "c") (Const 1))) Skip)
                       (Assign "i" (Int (rg NONE I64 0 1000)) (Bin Plus (Var "i") (Const 1)))))
                (Return (Int i64) (Var "c")))) |>
End

val _ = example "count_low_600" ``call [("count_low", count_low)] "count_low" [Num 600] = SOME (SOME (Num 500), 0)``;

(* recursive ngc panic i64 fact(i64 in 0..21 n) { if (n == 0) { ret 1; } panic i64 r = fact(n - 1); ret n * r; } *)
Definition fact_def:
  fact = <| params := [("n", Int (rg NONE I64 0 21))] ;
    body := Seq (If (Compare Equal i64 (Var "n") (Const 0)) (Return (Int i64) (Const 1)) Skip)
           (Seq (Call "r" (Int i64) "fact" [Value (Bin Minus (Var "n") (Const 1))])
                (Return (Int i64) (Bin Times (Var "n") (Var "r")))) |>
End

val _ = example "fact_20" ``call [("fact", fact)] "fact" [Num 20] = SOME (SOME (Num 2432902008176640000), 0)``;

(* outer: for (i = 0; i < 5; i++) { for (j = 0; j < 5; j++) { if (j == 2) { continue outer; } if (i == 3) { break outer; } n++; } } *)
Definition named_def:
  named = <| params := [] ;
    body := Seq (Assign "n" (Int i64) (Const 0))
           (Seq (Assign "i" (Int i64) (Const 0))
           (Seq (Loop (SOME "outer") (Compare Less i64 (Var "i") (Const 5)) (Assign "i" (Int i64) (Bin Plus (Var "i") (Const 1)))
                  (Seq (Assign "j" (Int i64) (Const 0))
                       (Loop NONE (Compare Less i64 (Var "j") (Const 5)) (Assign "j" (Int i64) (Bin Plus (Var "j") (Const 1)))
                          (Seq (If (Compare Equal i64 (Var "j") (Const 2)) (Continue (SOME "outer")) Skip)
                          (Seq (If (Compare Equal i64 (Var "i") (Const 3)) (Break (SOME "outer")) Skip)
                               (Assign "n" (Int i64) (Bin Plus (Var "n") (Const 1))))))))
                (Return (Int i64) (Var "n")))) |>
End

val _ = example "named_loops" ``call [("named", named)] "named" [] = SOME (SOME (Num 6), 0)``;

(* ngc void mark(edit modulo u8[2][2] g) { g[1][0] = 300; } changes what the caller lent it. *)
Definition mark_def:
  mark = <| params := [("g", Whole)] ; body := Store "g" [(i64, Const 1); (i64, Const 0)] (Int (ty Modulo U8)) (Const 300) |>
End

Definition lend_def:
  lend = <| params := [("board", Whole)] ; body := Seq (Run "mark" [Edit "board"]) (Return Whole (Var "board")) |>
End

val _ = example "edit_comes_back"
  ``call [("mark", mark); ("lend", lend)] "lend" [Arr [Arr [Num 1; Num 2]; Arr [Num 3; Num 4]]] =
    SOME (SOME (Arr [Arr [Num 1; Num 2]; Arr [Num 44; Num 4]]), 0)``;
