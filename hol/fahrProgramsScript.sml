(* Written by programs.py. Not to be changed by hand.

   Programs run by the definition. Each is Fahr source, printed by frc in the definition's form, so these examples test frc's checker as well as the definition. What Life,
   the fire and shared.fahr have to give is what microFahr's compiler makes of the same source. *)
Theory fahrPrograms
Ancestors
  fahr fahrInt integer alist list
Libs
  intLib

Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``
Overload rg[local] = ``\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``
Overload block[local] = ``\l. FOLDR Seq Skip l``

val count = ref 0;

(* Gives a name to each function, with its blocks already written out, so that running it does not repeat that. *)
fun define name (f, tm) =
  let val _ = count := !count + 1
      val v = mk_var (name ^ "_" ^ Int.toString (!count), type_of tm)
      val th = new_definition (name ^ "_" ^ Int.toString (!count) ^ "_def", mk_eq (v, rhs (concl (EVAL tm))))
  in computeLib.add_funs [th]; pairSyntax.mk_pair (stringSyntax.fromMLstring f, lhs (concl th)) end;

fun program name globals functions host =
  let val funcs = listSyntax.mk_list (map (define name) functions, ``:string # func``)
      val _ = count := 0
      val tm = ``<| decls := ^globals ; funcs := ^funcs ; host := ^host |>``
      val th = new_definition (name ^ "_def", mk_eq (mk_var (name, type_of tm), tm))
  in computeLib.add_funs [th] end;

fun example name tm =
  let val clock = Timer.startRealTimer ()
      val th = EVAL tm
      val _ = print ("example " ^ name ^ " " ^ Time.toString (Timer.checkRealTimer clock) ^ " s\n")
  in if aconv (rhs (concl th)) T then save_thm (name, EQT_ELIM th)
     else (print ("example " ^ name ^ " failed: it gives\n" ^ thm_to_string th ^ "\n"); raise Fail name)
  end;

(* main's result, and the host's world. *)
Definition outcome_def:
  outcome r = case r of Ended s Next => SOME (ALOOKUP s.vars "", s.world) | _ => NONE
End

(* A host with print, which keeps what was printed, the last of it first. *)
Definition print_host_def:
  print_host (w : int list) (cap : int) (sent : int list list) (room : num list) = (REVERSE (HD sent) ++ w, 0 : int, [] : int list list)
End

(* The fire's host. Its world is how many times it can be asked for an event before the window is closed, and the frames shown, the last one first. *)
Definition fire_host_def:
  fire_host w cap (sent : int list list) (room : num list) =
    if cap = 4 then ((FST w, HD sent::SND w), 0, [])
    else if cap = 5 then (if FST w = 0 then (w, 1, [[1; 0; 0; 0]]) else ((FST w - 1, SND w), 0, []))
    else (w, 0, []) : (num # int list list) # int # int list list
End

(* ---- tests/shared.fahr ---- *)

Overload struct_2[local] = ``Struct [("x", (Int (ty Panic I64))); ("small", (Array (SOME 2) (Int (ty Panic I8)))); ("seen", Truth)]``

Overload struct_3[local] = ``Struct [("first", struct_2); ("second", struct_2)]``

val globals = ``[("seed", (Int (ty Modulo U32)), SOME (Const 4294967280));
  ("grid", (Array (SOME 3) (Array (SOME 4) (Int (ty Panic I64)))), NONE);
  ("both", struct_3, NONE);
  ("done", Truth, NONE);
  ("digit", (Int (rg NONE I64 0 10)), SOME (Const 7))] : (string # kind # exp option) list``;

val functions = [("print", ``Host [("text", Read, (Array NONE (Int (ty Panic U8))))] 1 NONE``),

  ("show", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [Assign "text" (Array (SOME 21) (Int (ty Panic U8))) (Clear (Array (SOME 21) (Int (ty Panic U8))));
    Assign "one" (Array (SOME 1) (Int (ty Panic U8))) (Clear (Array (SOME 1) (Int (ty Panic U8))));
    If (IsUndefined (ty Panic I64) (Var (Local "n"))) (block [Call NONE "print" [Value (Text "Undefined ")];
    ReturnVoid]) Skip;
    Assign "left" (Int (ty Panic I64)) (Var (Local "n"));
    If (Compare Less (ty Panic I64) (Var (Local "n")) (Const 0)) (block [Call NONE "print" [Value (Text "-")];
    Assign "left" (Int (ty Panic I64)) (Bin Minus (Const 0) (Var (Local "n")))]) Skip;
    Assign "i" (Int (ty Panic I64)) (Const 20);
    Loop NONE (Compare AtMost (ty Panic I64) (Const 0) (Var (Local "i"))) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Minus (Var (Local "i")) (Const 1))]) (block [Assign "l" (Int (ty Panic I64)) (Var (Local "left"));
    If (IsUndefined (ty Panic I64) (Var (Local "l"))) (block [ReturnVoid]) Skip;
    If (Compare AtMost (ty Panic I64) (Const 0) (Var (Local "l"))) (block [Store (Local "text") [At (ty Panic I64) (Var (Local "i"))] (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic I64) (Bin Plus (Const 48) (Bin Remainder (Var (Local "l")) (Const 10))));
    Assign "left" (Int (ty Panic I64)) (Bin Divide (Var (Local "l")) (Const 10))]) Skip]);
    Assign "started" Truth (BoolConst F);
    Assign "i" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "i")) (Const 21)) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "i")) (Const 1))]) (block [If (Or (Not (Compare Equal (ty Panic U8) (Index (Var (Local "text")) (ty Panic I64) (Var (Local "i"))) (Const 48))) (Compare Equal (ty Panic I64) (Var (Local "i")) (Const 20))) (block [Assign "started" Truth (BoolConst T)]) Skip;
    If (Var (Local "started")) (block [Store (Local "one") [At (ty Panic I64) (Const 0)] (Int (ty Panic U8)) (Index (Var (Local "text")) (ty Panic I64) (Var (Local "i")));
    Call NONE "print" [Lend (Local "one") []]]) Skip]);
    Call NONE "print" [Value (Text " ")]])``),

  ("twice", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [Return (Int (ty Panic I64)) (Bin Times (Var (Local "n")) (Const 2))])``),

  ("next", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [Assign "m" (Int (ty Panic I64)) (Var (Local "n"));
    If (IsUndefined (ty Panic I64) (Var (Local "m"))) (block [Return (Int (ty Panic I64)) (Var (Local "m"))]) Skip;
    If (Compare Less (ty Panic I64) (Const 5) (Var (Local "m"))) (block [Return (Int (ty Panic I64)) (Bin Minus (Var (Local "m")) (Const 5))]) Skip;
    Return (Int (ty Panic I64)) (Bin Plus (Var (Local "m")) (Const 1))])``),

  ("mark", ``Fun [("s", Edit, struct_2); ("row", Read, (Array NONE (Int (ty Panic I64)))); ("by", Copy, (Int (ty Panic I8)))]
   (block [Assign "i" (Int (ty Panic I64)) (Const 1);
    If (And (Compare AtMost (ty Panic I64) (Const 0) (Var (Local "i"))) (Compare Less (ty Panic I64) (Var (Local "i")) (Length (Var (Local "row"))))) (block [Store (Local "s") [Dot "x"] (Int (ty Panic I64)) (Bin Plus (Bin Plus (Field (Var (Local "s")) "x") (Index (Var (Local "row")) (ty Panic I64) (Var (Local "i")))) (Length (Var (Local "row"))))]) Skip;
    Store (Local "s") [Dot "small"; At (ty Panic I64) (Const 1)] (Int (ty Panic I8)) (Bin Plus (Index (Field (Var (Local "s")) "small") (ty Panic I64) (Const 0)) (Var (Local "by")));
    Store (Local "s") [Dot "seen"] Truth (Not (Field (Var (Local "s")) "seen"))])``),

  ("count", ``Fun [("row", Edit, (Array (SOME 4) (Int (ty Panic I64))))]
   (block [Assign "i" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "i")) (Length (Var (Local "row")))) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "i")) (Const 1))]) (block [Store (Local "row") [At (ty Panic I64) (Var (Local "i"))] (Int (ty Panic I64)) (Bin Plus (Index (Var (Local "row")) (ty Panic I64) (Var (Local "i"))) (Bin Times (Var (Local "i")) (Var (Local "i"))))])])``),

  ("random", ``Fun []
   (block [Store (Global "seed") [] (Int (ty Modulo U32)) (Bin Plus (Bin Times (Var (Global "seed")) (Const 5)) (Const 3));
    Return (Int (ty Modulo U32)) (Var (Global "seed"))])``),

  ("or_five", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [Assign "known" (Int (ty Panic I64)) (Var (Local "n"));
    If (IsUndefined (ty Panic I64) (Var (Local "known"))) (block [Return (Int (ty Panic I64)) (Const 5)]) Skip;
    Return (Int (ty Panic I64)) (Bin Plus (Var (Local "known")) (Const 1))])``),

  ("loops", ``Fun []
   (block [Assign "n" (Int (ty Panic I64)) (Const 0);
    Assign "i" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "i")) (Const 10)) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "i")) (Const 1))]) (block [If (Compare Equal (ty Panic I64) (Var (Local "i")) (Const 2)) (block [Continue NONE]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "i")) (Const 7)) (block [Break NONE]) Skip;
    Assign "j" (Int (ty Panic I64)) (Const 3);
    Loop NONE (Compare AtMost (ty Panic I64) (Const 1) (Var (Local "j"))) (block [Store (Local "j") [] (Int (ty Panic I64)) (Bin Minus (Var (Local "j")) (Const 1))]) (block [If (Compare Equal (ty Panic I64) (Var (Local "j")) (Const 2)) (block [Continue NONE]) Skip;
    Assign "n" (Int (ty Panic I64)) (Bin Plus (Var (Local "n")) (Bin Times (Var (Local "i")) (Var (Local "j"))))])]);
    Assign "go" Truth (BoolConst T);
    Loop NONE (Var (Local "go")) (block []) (block [Assign "n" (Int (ty Panic I64)) (Bin Plus (Var (Local "n")) (Const 1));
    Assign "m" (Int (ty Panic I64)) (Var (Local "n"));
    If (IsUndefined (ty Panic I64) (Var (Local "m"))) (block [Return (Int (ty Panic I64)) (Const (-1))]) Skip;
    If (Compare Less (ty Panic I64) (Const 100) (Var (Local "m"))) (block [Assign "go" Truth (BoolConst F)]) (block [If (Compare Equal (ty Panic I64) (Var (Local "m")) (Const 50)) (block [Assign "n" (Int (ty Panic I64)) (Const 99)]) (block [Assign "n" (Int (ty Panic I64)) (Bin Plus (Var (Local "m")) (Const 1))])])]);
    Return (Int (ty Panic I64)) (Var (Local "n"))])``),

  ("last_digit", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [If (IsUndefined (ty Panic I64) (Var (Local "n"))) (block [Return (Int (rg NONE I64 0 10)) (Const 0)]) Skip;
    If (In (ty Panic I64) (Var (Local "n")) 0 1000) (block [Return (Int (rg NONE I64 0 10)) (Bin Remainder (Var (Local "n")) (Const 10))]) Skip;
    Return (Int (rg NONE I64 0 10)) (Const 9)])``),

  ("numbers", ``Fun []
   (block [Assign "a" (Int (ty Panic I64)) (Const (-7));
    Assign "b" (Int (ty Panic I64)) (Const 2);
    Call NONE "show" [Value (Const 3)];
    Call NONE "show" [Value (Const (-3))];
    Call NONE "show" [Value (Bin Divide (Var (Local "a")) (Const 2))];
    Call NONE "show" [Value (Bin Remainder (Var (Local "a")) (Const 2))];
    Call NONE "show" [Value (Bin Plus (Bin Minus (Bin Times (Var (Local "a")) (Var (Local "b"))) (Var (Local "b"))) (Const 1))];
    Call NONE "show" [Value (Bin Times (Bin Plus (Var (Local "a")) (Var (Local "b"))) (Bin Minus (Var (Local "a")) (Var (Local "b"))))];
    Call NONE "show" [Value (Bin Minus (Const 0) (Var (Local "a")))];
    Call NONE "show" [Value (Const 10)];
    Call NONE "show" [Value (Const 31)];
    Call NONE "show" [Value (Const 5)];
    Call NONE "show" [Value (Const 2)];
    Call NONE "show" [Value (Const 14)];
    Assign "s" (Int (ty Panic I8)) (Const 127);
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I8) (Var (Local "s")))];
    Store (Local "s") [] (Int (ty Panic I8)) (Bin Plus (Var (Local "s")) (Const 1));
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I8) (Var (Local "s")))];
    Assign "big" (Int (ty Panic I64)) (Const 9223372036854775807);
    Assign "big" (Int (ty Panic I64)) (Bin Plus (Var (Local "big")) (Const 1));
    Call NONE "show" [Value (Var (Local "big"))];
    Call (SOME ("call 3831", (Int (ty Panic I64)))) "next" [Value (Var (Local "big"))];
    Call NONE "show" [Value (Var (Local "call 3831"))];
    Call (SOME ("call 3882", (Int (ty Panic I64)))) "next" [Value (Const 3)];
    Call NONE "show" [Value (Var (Local "call 3882"))];
    Call (SOME ("call 3933", (Int (ty Panic I64)))) "next" [Value (Const 9)];
    Call NONE "show" [Value (Var (Local "call 3933"))];
    Call (SOME ("call 3984", (Int (ty Panic I64)))) "or_five" [Value (Var (Local "big"))];
    Call NONE "show" [Value (Var (Local "call 3984"))];
    Call (SOME ("call 4035", (Int (ty Panic I64)))) "or_five" [Value (Const 8)];
    Call NONE "show" [Value (Var (Local "call 4035"))];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Modulo U8) (Cast (ty Modulo U8) (ty Panic I64) (Const 300)))];
    Call (SOME ("call 4142", (Int (ty Modulo U32)))) "random" [];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Modulo U32) (Var (Local "call 4142")))];
    Call (SOME ("call 4176", (Int (ty Modulo U32)))) "random" [];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Modulo U32) (Var (Local "call 4176")))];
    Assign "low" (Int (ty Modulo U8)) (Const 250);
    Assign "low" (Int (ty Modulo U8)) (Bin Plus (Var (Local "low")) (Const 10));
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Modulo U8) (Var (Local "low")))];
    Assign "wide" (Int (ty Panic I32)) (Const 70000);
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I16) (Cast (ty Panic I16) (ty Panic I32) (Var (Local "wide"))))];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Modulo U16) (Cast (ty Modulo U16) (ty Panic I32) (Var (Local "wide"))))];
    Call (SOME ("call 4442", (Int (rg NONE I64 0 10)))) "last_digit" [Value (Const 123)];
    Call NONE "show" [Value (Var (Local "call 4442"))];
    Call (SOME ("call 4493", (Int (rg NONE I64 0 10)))) "last_digit" [Value (Const 5000)];
    Call NONE "show" [Value (Var (Local "call 4493"))];
    Call (SOME ("call 4544", (Int (rg NONE I64 0 10)))) "last_digit" [Value (Var (Local "big"))];
    Call NONE "show" [Value (Var (Local "call 4544"))];
    Call NONE "show" [Value (Var (Global "digit"))];
    Store (Global "digit") [] (Int (rg NONE I64 0 10)) (Const 3);
    Call NONE "show" [Value (Bin Plus (Var (Global "digit")) (Const 1))]])``),

  ("places", ``Fun []
   (block [Assign "alone" struct_2 (Clear struct_2);
    Assign "two" struct_3 (Var (Global "both"));
    Store (Local "alone") [Dot "x"] (Int (ty Panic I64)) (Const 5);
    Store (Local "alone") [Dot "small"; At (ty Panic I64) (Const 0)] (Int (ty Panic I8)) (Const (-3));
    Store (Local "two") [Dot "second"] struct_2 (Var (Local "alone"));
    Store (Local "two") [Dot "second"; Dot "small"; At (ty Panic I64) (Const 1)] (Int (ty Panic I8)) (Const 9);
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I8) (Index (Field (Var (Local "alone")) "small") (ty Panic I64) (Const 1)))];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I8) (Index (Field (Field (Var (Local "two")) "second") "small") (ty Panic I64) (Const 1)))];
    Call NONE "show" [Value (Field (Field (Var (Local "two")) "first") "x")];
    Call NONE "count" [Lend (Global "grid") [At (ty Panic I64) (Const 1)]];
    Call NONE "count" [Lend (Global "grid") [At (ty Panic I64) (Const 1)]];
    Call NONE "count" [Lend (Global "grid") [At (ty Panic I64) (Const 2)]];
    Call NONE "mark" [Lend (Global "both") [Dot "second"]; Lend (Global "grid") [At (ty Panic I64) (Const 1)]; Value (Const 4)];
    Call NONE "mark" [Lend (Global "both") [Dot "second"]; Lend (Global "grid") [At (ty Panic I64) (Const 2)]; Value (Const 4)];
    Call NONE "show" [Value (Field (Field (Var (Global "both")) "second") "x")];
    Call NONE "show" [Value (Cast (ty Panic I64) (ty Panic I8) (Index (Field (Field (Var (Global "both")) "second") "small") (ty Panic I64) (Const 1)))];
    If (Or (Field (Field (Var (Global "both")) "second") "seen") (Var (Global "done"))) (block [Call NONE "print" [Value (Text "seen ")]]) Skip;
    If (Or (And (Not (Field (Field (Var (Global "both")) "first") "seen")) (IsUndefined (ty Panic I64) (Index (Index (Var (Global "grid")) (ty Panic I64) (Const 1)) (ty Panic I64) (Const 1)))) (Compare Less (ty Panic I64) (Const 2) (Const 3))) (block [Call NONE "print" [Value (Text "not ")]]) Skip;
    Assign "y" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "y")) (Const 3)) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 4)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [Call NONE "show" [Value (Index (Index (Var (Global "grid")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Var (Local "x")))]])]);
    Store (Global "grid") [] (Array (SOME 3) (Array (SOME 4) (Int (ty Panic I64)))) (Clear (Array (SOME 3) (Array (SOME 4) (Int (ty Panic I64)))));
    Call NONE "show" [Value (Index (Index (Var (Global "grid")) (ty Panic I64) (Const 2)) (ty Panic I64) (Const 3))];
    Assign "two" struct_3 (Clear struct_3);
    Call NONE "show" [Value (Field (Field (Var (Local "two")) "second") "x")];
    Call NONE "print" [Value (Text "a\tb\"c\\ ")]])``),

  ("told", ``Fun [("n", Copy, (Int (rg NONE I64 0 100)))]
   (block [Call NONE "show" [Value (Var (Local "n"))];
    Store (Global "digit") [] (Int (rg NONE I64 0 10)) (Const 9);
    Return (Int (rg NONE I64 0 100)) (Var (Local "n"))])``),

  ("odd", ``Fun [("n", Copy, (Int (rg NONE I64 0 100)))]
   (block [Call (SOME ("call 6319", (Int (rg NONE I64 0 100)))) "told" [Value (Var (Local "n"))];
    Return Truth (Compare Equal (ty Panic I64) (Bin Remainder (Var (Local "call 6319")) (Const 2)) (Const 1))])``),

  ("up", ``Fun [("n", Edit, (Int (rg NONE I64 0 10)))]
   (block [If (Compare Less (ty Panic I64) (Var (Local "n")) (Const 9)) (block [Store (Local "n") [] (Int (rg NONE I64 0 10)) (Bin Plus (Var (Local "n")) (Const 1))]) Skip;
    Return (Int (rg NONE I64 0 10)) (Var (Local "n"))])``),

  ("orders", ``Fun []
   (block [Store (Global "digit") [] (Int (rg NONE I64 0 10)) (Const 1);
    Assign "read 6535" (Int (rg NONE I64 0 10)) (Var (Global "digit"));
    Call (SOME ("call 6541", (Int (rg NONE I64 0 100)))) "told" [Value (Const 20)];
    Call NONE "show" [Value (Bin Plus (Bin Plus (Var (Local "read 6535")) (Var (Local "call 6541"))) (Var (Global "digit")))];
    Store (Global "digit") [] (Int (rg NONE I64 0 10)) (Const 2);
    Store (Global "grid") [At (ty Panic I64) (Const 1); At (ty Panic I64) (Const 1)] (Int (ty Panic I64)) (Const 0);
    Store (Global "grid") [At (ty Panic I64) (Const 2); At (ty Panic I64) (Const 2)] (Int (ty Panic I64)) (Const 0);
    If (Compare Less (ty Panic I64) (Var (Global "digit")) (Const 3)) (block [Assign "read 6805" (Int (rg NONE I64 0 10)) (Var (Global "digit"));
    Assign "read 6827" (Int (rg NONE I64 0 10)) (Var (Global "digit"));
    Call (SOME ("call 6847", (Int (rg NONE I64 0 100)))) "told" [Value (Const 21)];
    Store (Global "grid") [At (ty Panic I64) (Var (Local "read 6805")); At (ty Panic I64) (Var (Local "read 6827"))] (Int (ty Panic I64)) (Var (Local "call 6847"))]) Skip;
    Call NONE "show" [Value (Index (Index (Var (Global "grid")) (ty Panic I64) (Const 2)) (ty Panic I64) (Const 2))];
    Call (SOME ("call 6967", Truth)) "odd" [Value (Const 1)];
    Assign "read 6955" Truth (Var (Local "call 6967"));
    If (Var (Local "read 6955")) (block [Call (SOME ("call 7004", Truth)) "odd" [Value (Const 2)];
    Assign "read 6955" Truth (Var (Local "call 7004"))]) Skip;
    If (Var (Local "read 6955")) (block [Call (SOME ("call 7041", Truth)) "odd" [Value (Const 3)];
    Assign "read 6955" Truth (Var (Local "call 7041"))]) Skip;
    If (Var (Local "read 6955")) (block [Call NONE "print" [Value (Text "a ")]]) (block [Call NONE "print" [Value (Text "b ")]]);
    Call (SOME ("call 7151", Truth)) "odd" [Value (Const 4)];
    Assign "read 7138" Truth (Var (Local "call 7151"));
    If (Not (Var (Local "read 7138"))) (block [Call (SOME ("call 7189", Truth)) "odd" [Value (Const 5)];
    Assign "read 7138" Truth (Var (Local "call 7189"))]) Skip;
    If (Not (Var (Local "read 7138"))) (block [Call (SOME ("call 7227", Truth)) "odd" [Value (Const 6)];
    Assign "read 7138" Truth (Var (Local "call 7227"))]) Skip;
    If (Var (Local "read 7138")) (block [Call NONE "print" [Value (Text "c ")]]) (block [Call NONE "print" [Value (Text "d ")]]);
    Call (SOME ("call 7358", Truth)) "odd" [Value (Const 7)];
    Assign "read 7346" Truth (Var (Local "call 7358"));
    If (Var (Local "read 7346")) (block [Call (SOME ("call 7414", Truth)) "odd" [Value (Const 8)];
    Assign "read 7401" Truth (Var (Local "call 7414"));
    If (Not (Var (Local "read 7401"))) (block [Call (SOME ("call 7452", Truth)) "odd" [Value (Const 9)];
    Assign "read 7401" Truth (Var (Local "call 7452"))]) Skip;
    Assign "read 7346" Truth (Var (Local "read 7401"))]) Skip;
    Assign "read 7324" Truth (Not (Var (Local "read 7346")));
    If (Not (Var (Local "read 7324"))) (block [Call (SOME ("call 7492", Truth)) "odd" [Value (Const 10)];
    Assign "read 7324" Truth (Var (Local "call 7492"))]) Skip;
    If (Var (Local "read 7324")) (block [Call NONE "print" [Value (Text "e ")]]) (block [Call NONE "print" [Value (Text "f ")]]);
    Assign "n" (Int (rg NONE I64 0 10)) (Const 0);
    Loop NONE (BoolConst T) (block []) (block [Call (SOME ("call 7636", (Int (rg NONE I64 0 10)))) "up" [Lend (Local "n") []];
    If (Not (Compare Less (ty Panic I64) (Var (Local "call 7636")) (Const 4))) (block [Break NONE]) Skip;
    Call NONE "show" [Value (Var (Local "n"))]]);
    Assign "i" (Int (ty Panic I64)) (Const 0);
    Loop NONE (BoolConst T) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "i")) (Const 1))]) (block [Call (SOME ("call 7756", (Int (rg NONE I64 0 10)))) "up" [Lend (Local "n") []];
    If (Not (Compare Less (ty Panic I64) (Var (Local "call 7756")) (Const 8))) (block [Break NONE]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "n")) (Const 6)) (block [Continue NONE]) Skip;
    Call NONE "show" [Value (Var (Local "n"))]]);
    Assign "read 7900" (Int (rg NONE I64 0 10)) (Var (Local "n"));
    Call (SOME ("call 7905", (Int (rg NONE I64 0 10)))) "up" [Lend (Local "n") []];
    Call NONE "show" [Value (Bin Plus (Bin Times (Var (Local "read 7900")) (Var (Local "call 7905"))) (Var (Local "n")))];
    Call (SOME ("call 8004", (Int (rg NONE I64 0 100)))) "told" [Value (Const 3)];
    Call (SOME ("call 8034", (Int (rg NONE I64 0 100)))) "told" [Value (Const 4)];
    Call (SOME ("call 7963", (Int (rg NONE I64 0 100)))) "told" [Value (Bin Divide (Bin Plus (Var (Local "call 8004")) (Var (Local "call 8034"))) (Const 2))];
    Call NONE "show" [Value (Var (Local "call 7963"))]])``),

  ("main", ``Fun []
   (block [Call NONE "orders" [];
    Call NONE "numbers" [];
    Call NONE "places" [];
    Call (SOME ("call 8134", (Int (ty Panic I64)))) "loops" [];
    Call NONE "show" [Value (Var (Local "call 8134"))];
    Return (Int (ty Panic I64)) (Const 7)])``)];

val _ = program "shared" globals functions ``print_host``;
val _ = example "shared_runs"
  ``outcome (start 600 Each shared []) = SOME (SOME (Num 7), REVERSE
  [50; 48; 32; 51; 48; 32; 50; 49; 32; 50; 49; 32; 49; 32; 50; 32; 98; 32; 52; 32; 53; 32; 99; 32; 55; 32; 56; 32; 57; 32; 49; 48; 32; 102; 32; 49; 32;
   50; 32; 51; 32; 53; 32; 55; 32; 56; 49; 32; 51; 32; 52; 32; 51; 32; 51; 32; 51; 32; 45; 51; 32; 45; 51; 32; 45; 49; 32; 45; 49; 53; 32; 52; 53; 32;
   55; 32; 49; 48; 32; 51; 49; 32; 53; 32; 50; 32; 49; 52; 32; 49; 50; 55; 32; 85; 110; 100; 101; 102; 105; 110; 101; 100; 32; 85; 110; 100; 101; 102;
   105; 110; 101; 100; 32; 85; 110; 100; 101; 102; 105; 110; 101; 100; 32; 52; 32; 52; 32; 53; 32; 57; 32; 52; 52; 32; 52; 50; 57; 52; 57; 54; 55; 50;
   49; 57; 32; 52; 50; 57; 52; 57; 54; 54; 57; 49; 52; 32; 52; 32; 85; 110; 100; 101; 102; 105; 110; 101; 100; 32; 52; 52; 54; 52; 32; 51; 32; 57; 32;
   48; 32; 57; 32; 52; 32; 48; 32; 57; 32; 48; 32; 49; 49; 32; 52; 32; 110; 111; 116; 32; 48; 32; 48; 32; 48; 32; 48; 32; 48; 32; 50; 32; 56; 32; 49; 56;
   32; 48; 32; 49; 32; 50; 53; 32; 57; 32; 48; 32; 48; 32; 97; 9; 98; 34; 99; 92; 32; 49; 48; 49; 32])``;

(* ---- Life, on its own board of 8 rows of 16 ---- *)

val globals = ``[("a", (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8)))), NONE);
  ("b", (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8)))), NONE)] : (string # kind # exp option) list``;

val functions = [("print", ``Host [("text", Read, (Array NONE (Int (ty Panic U8))))] 1 NONE``),

  ("step", ``Fun [("from", Read, (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8))))); ("to", Edit, (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8)))))]
   (block [Assign "y" (Int (ty Panic I64)) (Const 1);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "y")) (Const 7)) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 1);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 15)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [Assign "n" (Int (ty Panic I64)) (Bin Plus (Bin Plus (Bin Plus (Bin Plus (Bin Plus (Bin Plus (Bin Plus (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Minus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Minus (Var (Local "x")) (Const 1)))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Minus (Var (Local "y")) (Const 1))) (ty Panic I64) (Var (Local "x"))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Minus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Plus (Var (Local "x")) (Const 1))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Bin Minus (Var (Local "x")) (Const 1))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Bin Plus (Var (Local "x")) (Const 1))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Minus (Var (Local "x")) (Const 1))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Var (Local "x"))))) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Plus (Var (Local "x")) (Const 1)))));
    Assign "alive" Truth (Not (Compare Equal (ty Panic U8) (Index (Index (Var (Local "from")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Var (Local "x"))) (Const 0)));
    If (Or (Compare Equal (ty Panic I64) (Var (Local "n")) (Const 3)) (And (Var (Local "alive")) (Compare Equal (ty Panic I64) (Var (Local "n")) (Const 2)))) (block [Store (Local "to") [At (ty Panic I64) (Var (Local "y")); At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Const 1)]) (block [Store (Local "to") [At (ty Panic I64) (Var (Local "y")); At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Const 0)])])])])``),

  ("show", ``Fun [("board", Read, (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8)))))]
   (block [Assign "line" (Array (SOME 17) (Int (ty Panic U8))) (Clear (Array (SOME 17) (Int (ty Panic U8))));
    Store (Local "line") [At (ty Panic I64) (Const 16)] (Int (ty Panic U8)) (Const 10);
    Assign "y" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "y")) (Const 8)) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 16)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [If (Not (Compare Equal (ty Panic U8) (Index (Index (Var (Local "board")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Var (Local "x"))) (Const 0))) (block [Store (Local "line") [At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Const 35)]) (block [Store (Local "line") [At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Const 46)])]);
    Call NONE "print" [Lend (Local "line") []]])])``),

  ("count", ``Fun [("board", Read, (Array (SOME 8) (Array (SOME 16) (Int (ty Panic U8)))))]
   (block [Assign "live" (Int (ty Panic I64)) (Const 0);
    Assign "y" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "y")) (Const 8)) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 16)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [If (Not (Compare Equal (ty Panic U8) (Index (Index (Var (Local "board")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Var (Local "x"))) (Const 0))) (block [Store (Local "live") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "live")) (Const 1))]) Skip])]);
    Return (Int (ty Panic I64)) (Var (Local "live"))])``),

  ("main", ``Fun []
   (block [Store (Global "a") [At (ty Panic I64) (Const 1); At (ty Panic I64) (Const 2)] (Int (ty Panic U8)) (Const 1);
    Store (Global "a") [At (ty Panic I64) (Const 2); At (ty Panic I64) (Const 3)] (Int (ty Panic U8)) (Const 1);
    Store (Global "a") [At (ty Panic I64) (Const 3); At (ty Panic I64) (Const 1)] (Int (ty Panic U8)) (Const 1);
    Store (Global "a") [At (ty Panic I64) (Const 3); At (ty Panic I64) (Const 2)] (Int (ty Panic U8)) (Const 1);
    Store (Global "a") [At (ty Panic I64) (Const 3); At (ty Panic I64) (Const 3)] (Int (ty Panic U8)) (Const 1);
    Assign "g" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "g")) (Const 4)) (block [Store (Local "g") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "g")) (Const 1))]) (block [If (Compare Equal (ty Panic I64) (Bin Remainder (Var (Local "g")) (Const 2)) (Const 0)) (block [Call NONE "show" [Lend (Global "a") []];
    Call NONE "step" [Lend (Global "a") []; Lend (Global "b") []]]) (block [Call NONE "show" [Lend (Global "b") []];
    Call NONE "step" [Lend (Global "b") []; Lend (Global "a") []]])]);
    Call (SOME ("live", (Int (ty Panic I64)))) "count" [Lend (Global "a") []];
    If (IsUndefined (ty Panic I64) (Var (Local "live"))) (block [Return (Int (ty Panic I64)) (Const (-1))]) Skip;
    Return (Int (ty Panic I64)) (Var (Local "live"))])``)];

val _ = program "life" globals functions ``print_host``;
val _ = example "life_runs"
  ``outcome (start 600 Each life []) = SOME (SOME (Num 5), REVERSE
  [46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46;
   35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 35; 35; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 35; 46; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46;
   46; 10; 46; 46; 35; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 35; 46; 35; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 10; 46; 46; 35; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46;
   10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46;
   35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 35; 35; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 35; 35; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46;
   46; 46; 46; 46; 46; 46; 46; 46; 10; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 46; 10])``;

(* ---- The fire, in a window of 4 by 8 ---- *)

Overload struct_1[local] = ``Struct [("kind", (Int (ty Panic I64))); ("key", (Int (ty Panic I64))); ("x", (Int (ty Panic I64))); ("y", (Int (ty Panic I64)))]``

val globals = ``[("seed", (Int (ty Modulo U64)), SOME (Const 88172645463325252));
  ("heat", (Array (SOME 4) (Array (SOME 6) (Int (ty Panic U8)))), NONE);
  ("palette", (Array (SOME 1024) (Int (ty Panic U8))), NONE);
  ("frame", (Array (SOME 128) (Int (ty Panic U8))), NONE)] : (string # kind # exp option) list``;

val functions = [("window_open", ``Host [("w", Copy, (Int (ty Panic I64))); ("h", Copy, (Int (ty Panic I64)))] 3 (SOME (Int (ty Panic I64)))``),

  ("window_show", ``Host [("rgba", Read, (Array NONE (Int (ty Panic U8))))] 4 NONE``),

  ("poll_event", ``Host [("e", Edit, struct_1)] 5 (SOME (Int (ty Panic I64)))``),

  ("next_random", ``Fun []
   (block [Store (Global "seed") [] (Int (ty Modulo U64)) (Bin Plus (Bin Times (Var (Global "seed")) (Const 6364136223846793005)) (Const 1442695040888963407));
    Return (Int (ty Panic U64)) (Bin Divide (Var (Global "seed")) (Const 72057594037927936))])``),

  ("make_palette", ``Fun []
   (block [Assign "t" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "t")) (Const 256)) (block [Store (Local "t") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "t")) (Const 1))]) (block [Assign "h" (Int (ty Panic U64)) (Cast (ty Modulo U64) (ty Panic I64) (Var (Local "t")));
    Assign "r" (Int (ty Panic U8)) (Const 0);
    Assign "g" (Int (ty Panic U8)) (Const 0);
    Assign "b" (Int (ty Panic U8)) (Const 0);
    If (And (Compare AtMost (ty Panic U64) (Const 96) (Var (Local "h"))) (Compare Less (ty Panic U64) (Var (Local "h")) (Const 160))) (block [Assign "r" (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic U64) (Bin Divide (Bin Times (Bin Minus (Var (Local "h")) (Const 96)) (Const 255)) (Const 63)))]) (block [If (And (Compare AtMost (ty Panic U64) (Const 160) (Var (Local "h"))) (Compare Less (ty Panic U64) (Var (Local "h")) (Const 224))) (block [Assign "r" (Int (ty Panic U8)) (Const 255);
    Assign "g" (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic U64) (Bin Divide (Bin Times (Bin Minus (Var (Local "h")) (Const 160)) (Const 255)) (Const 63)))]) (block [If (Compare AtMost (ty Panic U64) (Const 224) (Var (Local "h"))) (block [Assign "r" (Int (ty Panic U8)) (Const 255);
    Assign "g" (Int (ty Panic U8)) (Const 255);
    Assign "b" (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic U64) (Bin Divide (Bin Times (Bin Minus (Var (Local "h")) (Const 224)) (Const 255)) (Const 63)))]) Skip])]);
    Store (Global "palette") [At (ty Panic I64) (Bin Times (Var (Local "t")) (Const 4))] (Int (ty Panic U8)) (Var (Local "r"));
    Store (Global "palette") [At (ty Panic I64) (Bin Plus (Bin Times (Var (Local "t")) (Const 4)) (Const 1))] (Int (ty Panic U8)) (Var (Local "g"));
    Store (Global "palette") [At (ty Panic I64) (Bin Plus (Bin Times (Var (Local "t")) (Const 4)) (Const 2))] (Int (ty Panic U8)) (Var (Local "b"));
    Store (Global "palette") [At (ty Panic I64) (Bin Plus (Bin Times (Var (Local "t")) (Const 4)) (Const 3))] (Int (ty Panic U8)) (Const 255)])])``),

  ("fill_bottom", ``Fun []
   (block [Assign "x" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 6)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [Call (SOME ("call 2335", (Int (ty Panic U64)))) "next_random" [];
    Store (Global "heat") [At (ty Panic I64) (Const 3); At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic U64) (Var (Local "call 2335")))])])``),

  ("spread", ``Fun []
   (block [Assign "y" (Int (ty Panic I64)) (Const 2);
    Loop NONE (Compare AtMost (ty Panic I64) (Const 1) (Var (Local "y"))) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Minus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 4);
    Loop NONE (Compare AtMost (ty Panic I64) (Const 1) (Var (Local "x"))) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Minus (Var (Local "x")) (Const 1))]) (block [Assign "sum" (Int (ty Panic U16)) (Bin Plus (Bin Plus (Bin Plus (Cast (ty Modulo U16) (ty Panic U8) (Index (Index (Var (Global "heat")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Var (Local "x")))) (Cast (ty Modulo U16) (ty Panic U8) (Index (Index (Var (Global "heat")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Var (Local "x"))))) (Cast (ty Modulo U16) (ty Panic U8) (Index (Index (Var (Global "heat")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Minus (Var (Local "x")) (Const 1))))) (Cast (ty Modulo U16) (ty Panic U8) (Index (Index (Var (Global "heat")) (ty Panic I64) (Bin Plus (Var (Local "y")) (Const 1))) (ty Panic I64) (Bin Plus (Var (Local "x")) (Const 1)))));
    Store (Global "heat") [At (ty Panic I64) (Var (Local "y")); At (ty Panic I64) (Var (Local "x"))] (Int (ty Panic U8)) (Cast (ty Modulo U8) (ty Panic U16) (Bin Divide (Var (Local "sum")) (Const 4)))])])])``),

  ("draw", ``Fun []
   (block [Assign "y" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "y")) (Const 3)) (block [Store (Local "y") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "y")) (Const 1))]) (block [Assign "x" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "x")) (Const 4)) (block [Store (Local "x") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "x")) (Const 1))]) (block [Assign "t" (Int (ty Panic I64)) (Cast (ty Panic I64) (ty Panic U8) (Index (Index (Var (Global "heat")) (ty Panic I64) (Var (Local "y"))) (ty Panic I64) (Bin Plus (Var (Local "x")) (Const 1))));
    Assign "row" (Int (ty Panic I64)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "row")) (Const 2)) (block [Store (Local "row") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "row")) (Const 1))]) (block [Assign "at" (Int (ty Panic I64)) (Bin Plus (Bin Times (Bin Times (Bin Minus (Bin Plus (Bin Times (Bin Plus (Var (Local "y")) (Const 1)) (Const 2)) (Var (Local "row"))) (Const 2)) (Const 4)) (Const 4)) (Bin Times (Var (Local "x")) (Const 4)));
    Store (Global "frame") [At (ty Panic I64) (Var (Local "at"))] (Int (ty Panic U8)) (Index (Var (Global "palette")) (ty Panic I64) (Bin Times (Var (Local "t")) (Const 4)));
    Store (Global "frame") [At (ty Panic I64) (Bin Plus (Var (Local "at")) (Const 1))] (Int (ty Panic U8)) (Index (Var (Global "palette")) (ty Panic I64) (Bin Plus (Bin Times (Var (Local "t")) (Const 4)) (Const 1)));
    Store (Global "frame") [At (ty Panic I64) (Bin Plus (Var (Local "at")) (Const 2))] (Int (ty Panic U8)) (Index (Var (Global "palette")) (ty Panic I64) (Bin Plus (Bin Times (Var (Local "t")) (Const 4)) (Const 2)));
    Store (Global "frame") [At (ty Panic I64) (Bin Plus (Var (Local "at")) (Const 3))] (Int (ty Panic U8)) (Const 255)])])])])``),

  ("main", ``Fun []
   (block [Call (SOME ("opened", (Int (ty Panic I64)))) "window_open" [Value (Const 4); Value (Const 8)];
    If (IsUndefined (ty Panic I64) (Var (Local "opened"))) (block [Return (Int (ty Panic I64)) (Const 1)]) Skip;
    If (Not (Compare Equal (ty Panic I64) (Var (Local "opened")) (Const 0))) (block [Return (Int (ty Panic I64)) (Const 1)]) Skip;
    Call NONE "make_palette" [];
    Assign "e" struct_1 (Clear struct_1);
    Loop NONE (BoolConst T) (block []) (block [Call (SOME ("got", (Int (ty Panic I64)))) "poll_event" [Lend (Local "e") []];
    If (IsUndefined (ty Panic I64) (Var (Local "got"))) (block [Return (Int (ty Panic I64)) (Const 1)]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "got")) (Const 1)) (block [Assign "kind" (Int (ty Panic I64)) (Field (Var (Local "e")) "kind");
    If (IsUndefined (ty Panic I64) (Var (Local "kind"))) (block [Return (Int (ty Panic I64)) (Const 1)]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "kind")) (Const 1)) (block [Return (Int (ty Panic I64)) (Const 0)]) Skip]) Skip;
    Call NONE "fill_bottom" [];
    Call NONE "spread" [];
    Call NONE "draw" [];
    Call NONE "window_show" [Lend (Global "frame") []]]);
    Return (Int (ty Panic I64)) (Const 0)])``)];

val _ = program "fire" globals functions ``fire_host``;
val _ = example "fire_runs"
  ``outcome (start 900 Each fire (3, [])) = SOME (SOME (Num 0), (0, REVERSE
  [[0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0;
   0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0]; 
   [0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 0; 0; 0; 255; 0;
   0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0]; 
   [0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 4; 0; 0; 255; 85; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 4; 0; 0; 255; 85; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 109; 0; 0; 255; 198; 0; 0; 255; 0; 0; 0;
   255; 105; 0; 0; 255; 109; 0; 0; 255; 198; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0]]))``;

(* ---- examples/sum_to.fahr ---- *)

val globals = ``[] : (string # kind # exp option) list``;

val functions = [("sum_to", ``Fun [("n", Copy, (Int (rg NONE I64 0 1000000)))]
   (block [Assign "total" (Int (ty Panic I64)) (Const 0);
    Assign "i" (Int (rg NONE I64 0 1000000)) (Const 0);
    Loop NONE (Compare Less (ty Panic I64) (Var (Local "i")) (Var (Local "n"))) (block []) (block [Assign "i" (Int (rg NONE I64 0 1000000)) (Bin Plus (Var (Local "i")) (Const 1));
    Assign "total" (Int (ty Panic I64)) (Bin Plus (Var (Local "total")) (Var (Local "i")))]);
    Return (Int (ty Panic I64)) (Var (Local "total"))])``),

  ("main", ``Fun []
   (block [Call (SOME ("s", (Int (ty Panic I64)))) "sum_to" [Value (Const 10)];
    If (IsUndefined (ty Panic I64) (Var (Local "s"))) (block [Return (Int (ty Panic I64)) (Const (-1))]) Skip;
    Return (Int (ty Panic I64)) (Var (Local "s"))])``)];

val _ = program "sum_to" globals functions ``print_host``;
val _ = example "sum_to_runs" ``outcome (start 600 Each sum_to []) = SOME (SOME (Num 55), [])``;

(* ---- tests/own.fahr, which checks itself ---- *)

val globals = ``[("low", (Int (ty Clamp I16)), SOME (Const (-32000)));
  ("turn", (Int (rg (SOME Modulo) I64 10 20)), SOME (Const 19))] : (string # kind # exp option) list``;

val functions = [("add", ``Fun [("a", Copy, (Int (ty Clamp I16))); ("b", Copy, (Int (ty Clamp I16)))]
   (block [Return (Int (ty Clamp I16)) (Bin Plus (Var (Local "a")) (Var (Local "b")))])``),

  ("sign", ``Fun [("n", Copy, (Int (ty Panic I64)))]
   (block [Assign "m" (Int (ty Panic I64)) (Var (Local "n"));
    If (IsUndefined (ty Panic I64) (Var (Local "m"))) (block [Return (Int (ty Panic I64)) (Const 2)]) Skip;
    If (Compare Less (ty Panic I64) (Const 0) (Var (Local "m"))) (block [Return (Int (ty Panic I64)) (Const 1)]) (block [If (Compare Less (ty Panic I64) (Var (Local "m")) (Const 0)) (block [Return (Int (ty Panic I64)) (Const (-1))]) (block [Return (Int (ty Panic I64)) (Const 0)])])])``),

  ("named", ``Fun []
   (block [Assign "n" (Int (ty Panic I64)) (Const 0);
    Assign "i" (Int (ty Panic I64)) (Const 0);
    Loop (SOME "outer") (Compare Less (ty Panic I64) (Var (Local "i")) (Const 5)) (block [Store (Local "i") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "i")) (Const 1))]) (block [Assign "j" (Int (ty Panic I64)) (Const 0);
    Loop (SOME "inner") (Compare Less (ty Panic I64) (Var (Local "j")) (Const 5)) (block [Store (Local "j") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "j")) (Const 1))]) (block [If (Compare Equal (ty Panic I64) (Var (Local "j")) (Const 2)) (block [Continue (SOME "outer")]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "i")) (Const 3)) (block [Break (SOME "outer")]) Skip;
    If (Compare Equal (ty Panic I64) (Var (Local "j")) (Const 4)) (block [Break (SOME "inner")]) Skip;
    Store (Local "n") [] (Int (ty Panic I64)) (Bin Plus (Var (Local "n")) (Const 1))])]);
    Return (Int (ty Panic I64)) (Var (Local "n"))])``),

  ("main", ``Fun []
   (block [Assign "a" (Int (ty Clamp I16)) (Const 30000);
    Assign "b" (Int (ty Clamp I16)) (Const 30000);
    Assign "c" (Int (ty Clamp I16)) (Bin Minus (Bin Plus (Var (Local "a")) (Var (Local "b"))) (Var (Local "b")));
    If (Not (Compare Equal (ty Clamp I16) (Var (Local "c")) (Const 2767))) (block [Return (Int (ty Panic I64)) (Const 1)]) Skip;
    Assign "m" (Int (ty Modulo I16)) (Bin Minus (Bin Plus (Var (Local "a")) (Var (Local "b"))) (Var (Local "b")));
    If (Not (Compare Equal (ty Modulo I16) (Var (Local "m")) (Const 30000))) (block [Return (Int (ty Panic I64)) (Const 2)]) Skip;
    Call (SOME ("call 1029", (Int (ty Clamp I16)))) "add" [Value (Var (Local "a")); Value (Var (Local "b"))];
    If (Not (Compare Equal (ty Clamp I16) (Var (Local "call 1029")) (Const 32767))) (block [Return (Int (ty Panic I64)) (Const 3)]) Skip;
    Store (Global "low") [] (Int (ty Clamp I16)) (Bin Minus (Var (Global "low")) (Const 5000));
    If (Not (Compare Equal (ty Clamp I16) (Var (Global "low")) (Const (-32768)))) (block [Return (Int (ty Panic I64)) (Const 4)]) Skip;
    Store (Global "turn") [] (Int (rg (SOME Modulo) I64 10 20)) (Bin Plus (Var (Global "turn")) (Const 1));
    If (Not (Compare Equal (ty Modulo I64) (Var (Global "turn")) (Const 10))) (block [Return (Int (ty Panic I64)) (Const 5)]) Skip;
    Assign "hp" (Int (rg (SOME Clamp) I64 0 100)) (Const 50);
    Assign "hp" (Int (rg (SOME Clamp) I64 0 100)) (Bin Plus (Var (Local "hp")) (Const 80));
    If (Not (Compare Equal (ty Clamp I64) (Var (Local "hp")) (Const 99))) (block [Return (Int (ty Panic I64)) (Const 6)]) Skip;
    Assign "hp" (Int (rg (SOME Clamp) I64 0 100)) (Bin Divide (Bin Times (Var (Local "hp")) (Const 3)) (Const 10));
    If (Not (Compare Equal (ty Clamp I64) (Var (Local "hp")) (Const 9))) (block [Return (Int (ty Panic I64)) (Const 7)]) Skip;
    Assign "n" (Int (rg NONE I64 0 100)) (Const 50);
    Assign "n" (Int (rg NONE I64 0 100)) (Bin Divide (Bin Times (Var (Local "n")) (Const 3)) (Const 10));
    If (Not (Compare Equal (ty Panic I64) (Var (Local "n")) (Const 15))) (block [Return (Int (ty Panic I64)) (Const 8)]) Skip;
    Assign "w" (Int (ty Wassertive I8)) (Const 127);
    Assign "w" (Int (ty Wassertive I8)) (Bin Plus (Var (Local "w")) (Const 1));
    If (Not (Compare Equal (ty Wassertive I8) (Var (Local "w")) (Const (-128)))) (block [Return (Int (ty Panic I64)) (Const 9)]) Skip;
    Assign "s" (Int (ty Assertive I8)) (Const 127);
    Assign "s" (Int (ty Assertive I8)) (Bin Minus (Var (Local "s")) (Const 1));
    If (Not (Compare Equal (ty Assertive I8) (Var (Local "s")) (Const 126))) (block [Return (Int (ty Panic I64)) (Const 10)]) Skip;
    Call (SOME ("loops", (Int (ty Panic I64)))) "named" [];
    If (IsUndefined (ty Panic I64) (Var (Local "loops"))) (block [Return (Int (ty Panic I64)) (Const 11)]) Skip;
    Call (SOME ("minus", (Int (ty Panic I64)))) "sign" [Value (Const (-5))];
    If (IsUndefined (ty Panic I64) (Var (Local "minus"))) (block [Return (Int (ty Panic I64)) (Const 12)]) Skip;
    Call (SOME ("none", (Int (ty Panic I64)))) "sign" [Value (Const 0)];
    If (IsUndefined (ty Panic I64) (Var (Local "none"))) (block [Return (Int (ty Panic I64)) (Const 13)]) Skip;
    If (Not (Compare Equal (ty Panic I64) (Var (Local "loops")) (Const 6))) (block [Return (Int (ty Panic I64)) (Const 11)]) Skip;
    If (Not (Compare Equal (ty Panic I64) (Var (Local "minus")) (Const (-1)))) (block [Return (Int (ty Panic I64)) (Const 12)]) Skip;
    If (Not (Compare Equal (ty Panic I64) (Var (Local "none")) (Const 0))) (block [Return (Int (ty Panic I64)) (Const 13)]) Skip;
    Assign "x" (Int (ty Panic I64)) (Choose (Compare Less (ty Clamp I16) (Var (Local "b")) (Var (Local "a"))) (Const 1) (Choose (Compare Equal (ty Clamp I16) (Var (Local "a")) (Var (Local "b"))) (Const 2) (Const 3)));
    If (Not (Compare Equal (ty Panic I64) (Var (Local "x")) (Const 2))) (block [Return (Int (ty Panic I64)) (Const 14)]) Skip;
    Assign "big" (Int (ty Panic I64)) (Const 300);
    Assign "cut" (Int (ty Clamp U8)) (Cast (ty Clamp U8) (ty Panic I64) (Var (Local "big")));
    Assign "wrapped" (Int (ty Modulo U8)) (Cast (ty Modulo U8) (ty Panic I64) (Var (Local "big")));
    If (Or (Not (Compare Equal (ty Clamp U8) (Var (Local "cut")) (Const 255))) (Not (Compare Equal (ty Modulo U8) (Var (Local "wrapped")) (Const 44)))) (block [Return (Int (ty Panic I64)) (Const 15)]) Skip;
    Assign "both" (Int (ty Clamp U8)) (Cast (ty Modulo U8) (ty Panic I64) (Var (Local "big")));
    If (Not (Compare Equal (ty Clamp U8) (Var (Local "both")) (Const 44))) (block [Return (Int (ty Panic I64)) (Const 16)]) Skip;
    Assign "steps" (Int (ty Modulo U8)) (Cast (ty Modulo U8) (ty Panic I64) (Bin Divide (Bin Times (Bin Minus (Bin Plus (Var (Local "x")) (Const 198)) (Const 96)) (Const 255)) (Const 63)));
    If (Not (Compare Equal (ty Modulo U8) (Var (Local "steps")) (Const 164))) (block [Return (Int (ty Panic I64)) (Const 17)]) Skip;
    Assign "far" (Int (ty Modulo I64)) (Const 9223372036854775807);
    Store (Local "far") [] (Int (ty Modulo I64)) (Bin Plus (Var (Local "far")) (Const 1));
    If (Compare AtMost (ty Modulo I64) (Const 0) (Var (Local "far"))) (block [Return (Int (ty Panic I64)) (Const 18)]) Skip;
    Return (Int (ty Panic I64)) (Const 0)])``)];

val _ = program "own" globals functions ``print_host``;
val _ = example "own_runs" ``outcome (start 600 Each own []) = SOME (SOME (Num 0), [])``;
