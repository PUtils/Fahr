(* Programs run by the definition. Each is the meaning of a few lines of Fahr, worked out by EVAL, so a change to the definition that changes one of them fails here. *)
Theory fahrTest
Ancestors
  fahr fahrInt integer alist list
Libs
  intLib

Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``
Overload rg[local] = ``\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``
Overload i64[local] = ``<| mode := SOME Panic ; ity := I64 ; range := NONE |>``
Overload env0[local] = ``\l. <| vars := l ; globals := [] ; fixed := [] ; warnings := 0 ; world := () |>``
Overload V[local] = ``\x. Var (Local x)``
Overload G[local] = ``\x. Var (Global x)``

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
Overload aplusbminusb[local] = ``Bin Minus (Bin Plus (V "a") (V "b")) (V "b")``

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
  ``write Each (env0 [("n", Num 50)]) (Int (rg NONE I64 0 100)) (Bin Divide (Bin Times (V "n") (Const 3)) (Const 10)) = Done (Num 15) 0``;
val _ = example "range_steps_clamp"
  ``write Each (env0 [("n", Num 50)]) (Int (rg (SOME Clamp) I64 0 100)) (Bin Divide (Bin Times (V "n") (Const 3)) (Const 10)) = Done (Num 9) 0``;

(* clamp u8 a = big as u8 and big as modulo u8, where big is 300. *)
val _ = example "cast_follows" ``write Each (env0 [("big", Num 300)]) (Int (ty Clamp U8)) (Cast (ty Clamp U8) i64 (V "big")) = Done (Num 255) 0``;
val _ = example "cast_written" ``write Each (env0 [("big", Num 300)]) (Int (ty Clamp U8)) (Cast (ty Modulo U8) i64 (V "big")) = Done (Num 44) 0``;

(* Division cuts towards zero, and dividing by zero is refused. *)
val _ = example "divide" ``write Each (env0 []) (Int i64) (Bin Divide (Const (-7)) (Const 2)) = Done (Num (-3)) 0``;

(* ---- Bits: a = 200 and b = 13 as modulo u8, s = -100 as modulo i8 ---- *)

Overload bits8[local] = ``env0 [("a", Num 200); ("b", Num 13); ("s", Num (-100))]``
Overload mu8[local] = ``Int (ty Modulo U8)``

val _ = example "bit_and" ``write Each bits8 mu8 (Bin BitAnd (V "a") (V "b")) = Done (Num 8) 0``;
val _ = example "bit_or" ``write Each bits8 mu8 (Bin BitOr (V "a") (V "b")) = Done (Num 205) 0``;
val _ = example "bit_xor" ``write Each bits8 mu8 (Bin BitXor (V "a") (V "b")) = Done (Num 197) 0``;
val _ = example "flip_u8" ``write Each bits8 mu8 (Flip (V "a")) = Done (Num 55) 0``;
val _ = example "flip_i4" ``write Each bits8 (Int (ty Modulo I4)) (Flip (Const 5)) = Done (Num (-6)) 0``;
val _ = example "shl_drops" ``write Each bits8 mu8 (Bin Shl (V "a") (Const 2)) = Done (Num 32) 0``;
val _ = example "shr_u8" ``write Each bits8 mu8 (Bin Shr (V "a") (Const 3)) = Done (Num 25) 0``;
val _ = example "shr_keeps_sign" ``write Each bits8 (Int (ty Modulo I8)) (Bin Shr (V "s") (Const 2)) = Done (Num (-25)) 0``;
val _ = example "rotl_u8" ``write Each bits8 mu8 (Bin Rotl (V "a") (Const 3)) = Done (Num 70) 0``;
val _ = example "rotr_u8" ``write Each bits8 mu8 (Bin Rotr (V "a") (Const 3)) = Done (Num 25) 0``;
val _ = example "shift_too_far" ``write Each bits8 mu8 (Bin Shl (V "a") (Const 8)) = Refuse``;
val _ = example "shl_i128" ``write Each bits8 (Int (ty Modulo I128)) (Bin Shl (Const 1) (Const 127)) = Done (Num (-(2 ** 127))) 0``;
val _ = example "bit_at" ``write Each bits8 Truth (Bit F (ty Modulo U8) (V "a") (Const 3)) = Done (Bool T) 0``;
val _ = example "bit_wraps" ``write Each bits8 Truth (Bit T (ty Modulo U8) (V "a") (Const 11)) = Done (Bool T) 0``;
val _ = example "bit_wraps_lowest" ``write Each bits8 Truth (Bit T (ty Modulo U8) (V "a") (Const (-(2 ** 63)))) = Done (Bool F) 0``;
val _ = example "bit_too_far" ``write Each bits8 Truth (Bit F (ty Modulo U8) (V "a") (Const 11)) = Refuse``;
val _ = example "with_bit" ``write Each bits8 mu8 (WithBit F (ty Modulo U8) (V "a") (Const 0) (BoolConst T)) = Done (Num 201) 0``;
val _ = example "implies" ``write Each bits8 Truth (Implies (BoolConst T) (BoolConst F)) = Done (Bool F) 0``;
val _ = example "implies_skips" ``write Each bits8 Truth (Implies (BoolConst F) (V "nowhere")) = Done (Bool T) 0``;
val _ = example "iff" ``write Each bits8 Truth (Iff (BoolConst F) (BoolConst F)) = Done (Bool T) 0``;
val _ = example "remainder" ``write Each (env0 []) (Int i64) (Bin Remainder (Const (-7)) (Const 2)) = Done (Num (-1)) 0``;
val _ = example "divide_by_zero" ``write Each (env0 []) (Int i64) (Bin Divide (Const 1) (Const 0)) = Refuse``;

(* Undefined spreads, cannot be compared, and has no place in a clamp type. *)
val _ = example "spreads" ``write Each (env0 [("u", Undefined)]) (Int i64) (Bin Plus (V "u") (Const 1)) = Done Undefined 0``;
val _ = example "not_compared" ``write Each (env0 [("u", Undefined)]) Truth (Compare Less i64 (V "u") (Const 1)) = Refuse``;
val _ = example "no_place" ``write Each (env0 [("u", Undefined)]) (Int (ty Clamp I64)) (V "u") = Refuse``;

(* and works out its second side only if the first holds: i in 0..2 and xs[i] == 5, where i is 7. *)
val _ = example "and_stops"
  ``write Each (env0 [("i", Num 7); ("xs", Arr [Num 5; Num 6])]) Truth
      (And (In i64 (V "i") 0 2) (Compare Equal i64 (Index (V "xs") i64 (V "i")) (Const 5))) = Done (Bool F) 0``;

(* ---- Functions ---- *)

Definition result_of_def:
  result_of r = case r of Ended s (Returns v) => SOME (v, s.warnings) | _ => NONE
End

Definition call_def:
  call P f args =
    case ALOOKUP P f of
      SOME (Fun ps body) =>
        result_of (run 2000 Each <| decls := [] ; funcs := P ; host := (\w c i r. (w, 0, [])) |> (env0 (ZIP (MAP FST ps, args))) body)
    | _ => NONE
End

(* sum_to and count_low, from examples/. *)
Definition sum_to_def:
  sum_to = Fun [("n", Copy, Int (rg NONE I64 0 1000000))]
          (Seq (Assign "total" (Int i64) (Const 0))
           (Seq (Assign "i" (Int (rg NONE I64 0 1000000)) (Const 0))
           (Seq (Loop NONE (Compare Less i64 (V "i") (V "n")) Skip
                  (Seq (Assign "i" (Int (rg NONE I64 0 1000000)) (Bin Plus (V "i") (Const 1)))
                       (Assign "total" (Int i64) (Bin Plus (V "total") (V "i")))))
                (Return (Int i64) (V "total")))))
End

val _ = example "sum_to_10" ``call [("sum_to", sum_to)] "sum_to" [Num 10] = SOME (SOME (Num 55), 0)``;

Definition count_low_def:
  count_low = Fun [("n", Copy, Int (rg NONE I64 0 1000))]
          (Seq (Assign "i" (Int (rg NONE I64 0 1000)) (Const 0))
           (Seq (Assign "c" (Int i64) (Const 0))
           (Seq (Loop NONE (Compare Less i64 (V "i") (V "n")) Skip
                  (Seq (If (Compare Less i64 (V "i") (Const 500)) (Assign "c" (Int i64) (Bin Plus (V "c") (Const 1))) Skip)
                       (Assign "i" (Int (rg NONE I64 0 1000)) (Bin Plus (V "i") (Const 1)))))
                (Return (Int i64) (V "c")))))
End

val _ = example "count_low_600" ``call [("count_low", count_low)] "count_low" [Num 600] = SOME (SOME (Num 500), 0)``;

(* recursive ngc panic i64 fact(i64 in 0..21 n) { if (n == 0) { ret 1; } panic i64 r = fact(n - 1); ret n * r; } *)
Definition fact_def:
  fact = Fun [("n", Copy, Int (rg NONE I64 0 21))]
          (Seq (If (Compare Equal i64 (V "n") (Const 0)) (Return (Int i64) (Const 1)) Skip)
           (Seq (Call (SOME ("r", Int i64)) "fact" [Value (Bin Minus (V "n") (Const 1))])
                (Return (Int i64) (Bin Times (V "n") (V "r")))))
End

val _ = example "fact_20" ``call [("fact", fact)] "fact" [Num 20] = SOME (SOME (Num 2432902008176640000), 0)``;

(* outer: for (i = 0; i < 5; i++) { for (j = 0; j < 5; j++) { if (j == 2) { continue outer; } if (i == 3) { break outer; } n++; } } *)
Definition named_def:
  named = Fun []
          (Seq (Assign "n" (Int i64) (Const 0))
           (Seq (Assign "i" (Int i64) (Const 0))
           (Seq (Loop (SOME "outer") (Compare Less i64 (V "i") (Const 5)) (Assign "i" (Int i64) (Bin Plus (V "i") (Const 1)))
                  (Seq (Assign "j" (Int i64) (Const 0))
                       (Loop NONE (Compare Less i64 (V "j") (Const 5)) (Assign "j" (Int i64) (Bin Plus (V "j") (Const 1)))
                          (Seq (If (Compare Equal i64 (V "j") (Const 2)) (Continue (SOME "outer")) Skip)
                          (Seq (If (Compare Equal i64 (V "i") (Const 3)) (Break (SOME "outer")) Skip)
                               (Assign "n" (Int i64) (Bin Plus (V "n") (Const 1))))))))
                (Return (Int i64) (V "n")))))
End

val _ = example "named_loops" ``call [("named", named)] "named" [] = SOME (SOME (Num 6), 0)``;

Overload grid[local] = ``Array (SOME 2) (Array (SOME 2) (Int (ty Modulo U8)))``

(* ngc void mark(edit modulo u8[2][2] g) { g[1][0] = 300; } changes what the caller lent it. *)
Definition mark_def:
  mark = Fun [("g", Edit, grid)]
          (Store (Local "g") [At i64 (Const 1); At i64 (Const 0)] (Int (ty Modulo U8)) (Const 300))
End

Definition lend_def:
  lend = Fun [("board", Copy, grid)]
          (Seq (Call NONE "mark" [Lend (Local "board") []]) (Return grid (V "board")))
End

val _ = example "edit_comes_back"
  ``call [("mark", mark); ("lend", lend)] "lend" [Arr [Arr [Num 1; Num 2]; Arr [Num 3; Num 4]]] =
    SOME (SOME (Arr [Arr [Num 1; Num 2]; Arr [Num 44; Num 4]]), 0)``;

(* u64 h = 200; modulo u8 r = ((h - 96) * 255 / 63) as modulo u8: the steps are in h's type, and only 420 is cut down to a byte. *)
val _ = example "cast_steps"
  ``write Each (env0 [("h", Num 200)]) (Int (ty Modulo U8))
      (Cast (ty Modulo U8) (ty Panic U64) (Bin Divide (Bin Times (Bin Minus (V "h") (Const 96)) (Const 255)) (Const 63))) = Done (Num 164) 0``;

(* ---- Structs ---- *)

Overload spot[local] = ``Struct [("x", Int i64); ("seen", Array (SOME 3) Truth)]``

val _ = example "clear_struct"
  ``write Each (env0 []) spot (Clear spot) = Done (Rec [("x", Num 0); ("seen", Arr [Bool F; Bool F; Bool F])]) 0``;

(* i64 in 5..9[2] xs = 0; has no 0 to clear to. *)
val _ = example "clear_refused" ``write Each (env0 []) (Array (SOME 2) (Int (rg NONE I64 5 9))) (Clear (Array (SOME 2) (Int (rg NONE I64 5 9)))) = Refuse``;

(* Spot p = 0; p.x = 4; p.seen[2] = true; Spot q = p; q.x = p.x + 1; ret q; A struct is a value, so q is a copy. *)
val _ = example "struct_fields"
  ``call [("f", Fun [] (Seq (Assign "p" spot (Clear spot))
                       (Seq (Store (Local "p") [Dot "x"] (Int i64) (Const 4))
                       (Seq (Store (Local "p") [Dot "seen"; At i64 (Const 2)] Truth (BoolConst T))
                       (Seq (Assign "q" spot (V "p"))
                       (Seq (Store (Local "q") [Dot "x"] (Int i64) (Bin Plus (Field (V "p") "x") (Const 1)))
                       (If (Compare Equal i64 (Field (V "p") "x") (Const 4)) (Return spot (V "q")) Skip)))))))] "f" [] =
    SOME (SOME (Rec [("x", Num 5); ("seen", Arr [Bool F; Bool F; Bool T])]), 0)``;

(* ---- Globals, and what may be done while one is lent ---- *)

Definition outcome_def:
  outcome r = case r of Ended s Next => SOME (ALOOKUP s.vars "", s.world) | _ => NONE
End

(* Runs main with a global panic i64[4] g. *)
Definition with_g_def:
  with_g fs main =
    outcome (start 100 Each <| decls := [("g", Array (SOME 4) (Int i64), NONE)] ; funcs := ("main", Fun [] main)::fs ;
                               host := (\w c i r. (w, 0, [])) |> ())
End

Overload xs[local] = ``Array NONE (Int i64)``
Overload put_g[local] = ``\i v. Store (Global "g") [At i64 (Const i)] (Int i64) (Const v)``
Overload get_g[local] = ``\i. Return (Int i64) (Index (G "g") i64 (Const i))``
Overload lend_g[local] = ``Seq (Call (SOME ("r", Int i64)) "f" [Lend (Global "g") []]) (Return (Int i64) (V "r"))``
Overload p0[local] = ``Return (Int i64) (Index (V "p") i64 (Const 0))``

(* f changes g by its own name, and main sees it. *)
val _ = example "global_by_name"
  ``with_g [("f", Fun [] (put_g 1 7))] (Seq (Call NONE "f" []) (get_g 1)) = SOME (SOME (Num 7), ())``;

(* f(edit panic i64[] p) { p[0] = 7; } called as f(g) changes g. *)
val _ = example "global_lent"
  ``with_g [("f", Fun [("p", Edit, xs)] (Store (Local "p") [At i64 (Const 0)] (Int i64) (Const 7)))]
      (Seq (Call NONE "f" [Lend (Global "g") []]) (get_g 0)) = SOME (SOME (Num 7), ())``;

(* While g is lent with edit, its own name is refused, to read or to write. *)
val _ = example "edit_then_write" ``with_g [("f", Fun [("p", Edit, xs)] (Seq (put_g 0 1) p0))] lend_g = NONE``;
val _ = example "edit_then_read" ``with_g [("f", Fun [("p", Edit, xs)] (get_g 0))] lend_g = NONE``;

(* While it is lent with read, it can be read and not written. *)
val _ = example "read_then_read" ``with_g [("f", Fun [("p", Read, xs)] (get_g 0))] lend_g = SOME (SOME (Num 0), ())``;
val _ = example "read_then_write" ``with_g [("f", Fun [("p", Read, xs)] (Seq (put_g 0 1) p0))] lend_g = NONE``;

(* The same holds in what f calls. *)
val _ = example "read_then_call"
  ``with_g [("f", Fun [("p", Read, xs)] (Seq (Call NONE "h" []) p0)); ("h", Fun [] (put_g 0 1))] lend_g = NONE``;

(* A read parameter cannot be written, or lent to edit. *)
val _ = example "read_not_written"
  ``with_g [("f", Fun [("p", Read, xs)] (Seq (Store (Local "p") [At i64 (Const 0)] (Int i64) (Const 1)) p0))] lend_g = NONE``;

(* Lent twice: fine to read, refused if one can write. *)
Overload twice[local] = ``\q. with_g [("f", Fun [("p", Read, xs); ("q", q, xs)] p0)]
  (Seq (Call (SOME ("r", Int i64)) "f" [Lend (Global "g") []; Lend (Global "g") []]) (Return (Int i64) (V "r")))``
val _ = example "read_twice" ``twice Read = SOME (SOME (Num 0), ())``;
val _ = example "read_and_edit" ``twice Edit = NONE``;

(* ---- Hosts ---- *)

(* A host that keeps what it was sent, and answers with the numbers it was made with. *)
Definition ask_host_def:
  ask_host ps res n outs main =
    case start 100 Each <| decls := [] ; funcs := [("main", Fun [] main); ("h", Host ps 9 res)] ;
                           host := (\w c i r. ((c, i, r)::w, n, outs)) |> [] of
      Ended s Next => SOME (ALOOKUP s.vars "", s.world)
    | _ => NONE
End

Overload ret_r[local] = ``Return (Int i64) (V "r")``

(* host panic i64 h(read panic u8[] text, panic i64 n) = 9; h("hi", 5) sends the bytes and the number. *)
val _ = example "host_sent"
  ``ask_host [("text", Read, Array NONE (Int (ty Panic U8))); ("n", Copy, Int i64)] (SOME (Int i64)) 3 []
      (Seq (Call (SOME ("r", Int i64)) "h" [Value (Text "hi"); Value (Const 5)]) ret_r) = SOME (SOME (Num 3), [(9, [[104; 105]; [5]], [])])``;

(* What a host answers is cut down to the type: 300 for a u8 is 44. *)
val _ = example "host_answer_wraps"
  ``ask_host [] (SOME (Int (ty Panic U8))) 300 [] (Seq (Call (SOME ("r", Int (ty Panic U8))) "h" []) ret_r) = SOME (SOME (Num 44), [(9, [], [])])``;

(* An Undefined is not sent by value. *)
val _ = example "host_no_undefined"
  ``ask_host [("n", Copy, Int (ty Panic I8))] NONE 0 []
      (Seq (Assign "a" (Int (ty Panic I8)) (Const 127)) (Seq (Call NONE "h" [Value (Bin Plus (V "a") (Const 1))]) (Return (Int i64) (Const 0)))) = NONE``;

(* A host that writes two of three numbers leaves the third, and one that writes four ends the program. *)
Overload host_writes[local] = ``\outs. ask_host [("b", Edit, Array NONE (Int i64))] NONE 0 outs
  (Seq (Assign "b" (Array (SOME 3) (Int i64)) (Clear (Array (SOME 3) (Int i64))))
  (Seq (Store (Local "b") [At i64 (Const 2)] (Int i64) (Const 5))
  (Seq (Call NONE "h" [Lend (Local "b") []])
       (Return (Int i64) (Bin Plus (Bin Times (Index (V "b") i64 (Const 0)) (Const 100))
                                   (Bin Plus (Bin Times (Index (V "b") i64 (Const 1)) (Const 10)) (Index (V "b") i64 (Const 2))))))))``
val _ = example "host_writes_two" ``host_writes [[1; 2]] = SOME (SOME (Num 125), [(9, [], [3])])``;
val _ = example "host_writes_four" ``host_writes [[1; 2; 3; 4]] = NONE``;
