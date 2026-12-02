(* Life and the fire, from examples/, run by the definition. What they show is compared with what microFahr's compiler makes of the same programs. *)
Theory fahrPrograms
Ancestors
  fahr fahrInt integer alist list
Libs
  intLib

Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``
Overload i64[local] = ``ty Panic I64``
Overload u8[local] = ``ty Panic U8``
Overload u16[local] = ``ty Panic U16``
Overload u64[local] = ``ty Panic U64``
Overload V[local] = ``\x. Var (Local x)``
Overload G[local] = ``\x. Var (Global x)``
Overload C[local] = ``\n. Const n``
Overload plus[local] = ``\a b. Bin Plus a b``
Overload minus[local] = ``\a b. Bin Minus a b``
Overload times[local] = ``\a b. Bin Times a b``
Overload over[local] = ``\a b. Bin Divide a b``
Overload at[local] = ``\a i. Index a i64 i``
Overload less[local] = ``\a b. Compare Less i64 a b``
Overload same[local] = ``\a b. Compare Equal i64 a b``
Overload do[local] = ``\l. FOLDR Seq Skip l``
Overload up[local] = ``\x lo hi body. Seq (Assign x (Int i64) lo) (Loop NONE (Compare Less i64 (V x) hi) (Assign x (Int i64) (plus (V x) (C 1))) (do body))``
Overload down[local] = ``\x hi lo body. Seq (Assign x (Int i64) hi) (Loop NONE (Compare AtMost i64 lo (V x)) (Assign x (Int i64) (minus (V x) (C 1))) (do body))``

(* A program with its blocks already written out, so that running it does not repeat that. *)
fun program name tm =
  let val v = mk_var (name, type_of tm)
      val th = new_definition (name ^ "_def", mk_eq (v, rhs (concl (EVAL tm))))
  in computeLib.add_funs [th] end;

fun example name tm =
  let val clock = Timer.startRealTimer ()
      val th = EVAL tm
      val _ = print ("example " ^ name ^ " " ^ Time.toString (Timer.checkRealTimer clock) ^ " s\n")
  in if aconv (rhs (concl th)) T then save_thm (name, EQT_ELIM th)
     else (print ("example " ^ name ^ " failed: it gives\n" ^ thm_to_string th ^ "\n"); raise Fail name)
  end;

(* ---- Life, on its own board of 8 rows of 16 ---- *)

Overload board[local] = ``Array (SOME 8) (Array (SOME 16) (Int u8))``
Overload cell[local] = ``\y x. Cast i64 u8 (at (at (V "from") y) x)``

val _ = program "life_step" ``Fun [("from", Read, board); ("to", Edit, board)]
  (up "y" (C 1) (C 7) [up "x" (C 1) (C 15) [
    Assign "n" (Int i64)
      (plus (plus (plus (plus (plus (plus (plus
        (cell (minus (V "y") (C 1)) (minus (V "x") (C 1))) (cell (minus (V "y") (C 1)) (V "x"))) (cell (minus (V "y") (C 1)) (plus (V "x") (C 1))))
        (cell (V "y") (minus (V "x") (C 1)))) (cell (V "y") (plus (V "x") (C 1))))
        (cell (plus (V "y") (C 1)) (minus (V "x") (C 1)))) (cell (plus (V "y") (C 1)) (V "x"))) (cell (plus (V "y") (C 1)) (plus (V "x") (C 1))));
    Assign "alive" Truth (Not (Compare Equal u8 (at (at (V "from") (V "y")) (V "x")) (C 0)));
    If (Or (same (V "n") (C 3)) (And (V "alive") (same (V "n") (C 2))))
      (Store (Local "to") [At i64 (V "y"); At i64 (V "x")] (Int u8) (C 1))
      (Store (Local "to") [At i64 (V "y"); At i64 (V "x")] (Int u8) (C 0))]])``;

val _ = program "life_show" ``Fun [("board", Read, board)]
  (do [Assign "line" (Array (SOME 17) (Int u8)) (Clear (Array (SOME 17) (Int u8)));
       Store (Local "line") [At i64 (C 16)] (Int u8) (C 10);
       up "y" (C 0) (C 8) [
         up "x" (C 0) (C 16) [
           If (Not (Compare Equal u8 (at (at (V "board") (V "y")) (V "x")) (C 0)))
             (Store (Local "line") [At i64 (V "x")] (Int u8) (C 35))
             (Store (Local "line") [At i64 (V "x")] (Int u8) (C 46))];
         Call NONE "print" [Lend (Local "line") []]]])``;

val _ = program "life_count" ``Fun [("board", Read, board)]
  (do [Assign "live" (Int i64) (C 0);
       up "y" (C 0) (C 8) [up "x" (C 0) (C 16) [
         If (Not (Compare Equal u8 (at (at (V "board") (V "y")) (V "x")) (C 0))) (Assign "live" (Int i64) (plus (V "live") (C 1))) Skip]];
       Return (Int i64) (V "live")])``;

Overload alive[local] = ``\y x. Store (Global "a") [At i64 (C y); At i64 (C x)] (Int u8) (C 1)``

val _ = program "life_main" ``Fun []
  (do [alive 1 2; alive 2 3; alive 3 1; alive 3 2; alive 3 3;
       up "g" (C 0) (C 4) [
         If (same (Bin Remainder (V "g") (C 2)) (C 0))
           (do [Call NONE "show" [Lend (Global "a") []]; Call NONE "step" [Lend (Global "a") []; Lend (Global "b") []]])
           (do [Call NONE "show" [Lend (Global "b") []]; Call NONE "step" [Lend (Global "b") []; Lend (Global "a") []]])];
       Call (SOME ("live", Int i64)) "count" [Lend (Global "a") []];
       If (IsUndefined i64 (V "live")) (Return (Int i64) (C (-1))) Skip;
       Return (Int i64) (V "live")])``;

(* The host's world is every line printed, the last one first. *)
Definition life_def:
  life = <| decls := [("a", board, NONE); ("b", board, NONE)] ;
            funcs := [("main", life_main); ("step", life_step); ("show", life_show); ("count", life_count);
                      ("print", Host [("text", Read, Array NONE (Int u8))] 1 NONE)] ;
            host := (\w c sent room. (HD sent::w, 0, [])) |>
End

(* main's result, and the host's world. *)
Definition outcome_def:
  outcome r = case r of Ended s Next => SOME (ALOOKUP s.vars "", s.world) | _ => NONE
End

(* Four generations of a glider, and the five cells still alive. *)
val _ = example "life_runs"
  ``outcome (start 400 Each life []) = SOME (SOME (Num 5), REVERSE (MAP (MAP (\c. &ORD c))
  ["................\n";
   "..#.............\n";
   "...#............\n";
   ".###............\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   ".#.#............\n";
   "..##............\n";
   "..#.............\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "...#............\n";
   ".#.#............\n";
   "..##............\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "................\n";
   "..#.............\n";
   "...##...........\n";
   "..##............\n";
   "................\n";
   "................\n";
   "................\n"]))``;

(* ---- The fire, in a window of 4 by 8 ---- *)

Overload heat[local] = ``\y x. at (at (G "heat") y) x``
Overload event[local] = ``Struct [("kind", Int i64); ("key", Int i64); ("x", Int i64); ("y", Int i64)]``
Overload frame[local] = ``Array (SOME 128) (Int u8)``

val _ = program "fire_random" ``Fun []
  (do [Store (Global "seed") [] (Int (ty Modulo U64)) (plus (times (G "seed") (C 6364136223846793005)) (C 1442695040888963407));
       Return (Int u64) (over (G "seed") (C 72057594037927936))])``;

Overload shade[local] = ``\lo. Cast (ty Modulo U8) u64 (over (times (minus (V "h") (C lo)) (C 255)) (C 63))``
Overload from_to[local] = ``\lo hi. And (Compare AtMost u64 (C lo) (V "h")) (Compare Less u64 (V "h") (C hi))``

val _ = program "fire_palette" ``Fun []
  (up "t" (C 0) (C 256) [
    Assign "h" (Int u64) (Cast (ty Modulo U64) i64 (V "t"));
    Assign "r" (Int u8) (C 0); Assign "g" (Int u8) (C 0); Assign "b" (Int u8) (C 0);
    If (from_to 96 160) (Assign "r" (Int u8) (shade 96))
      (If (from_to 160 224) (do [Assign "r" (Int u8) (C 255); Assign "g" (Int u8) (shade 160)])
        (If (Compare AtMost u64 (C 224) (V "h"))
          (do [Assign "r" (Int u8) (C 255); Assign "g" (Int u8) (C 255); Assign "b" (Int u8) (shade 224)]) Skip));
    Store (Global "palette") [At i64 (times (V "t") (C 4))] (Int u8) (V "r");
    Store (Global "palette") [At i64 (plus (times (V "t") (C 4)) (C 1))] (Int u8) (V "g");
    Store (Global "palette") [At i64 (plus (times (V "t") (C 4)) (C 2))] (Int u8) (V "b");
    Store (Global "palette") [At i64 (plus (times (V "t") (C 4)) (C 3))] (Int u8) (C 255)])``;

val _ = program "fire_bottom" ``Fun []
  (up "x" (C 0) (C 6) [
    Call (SOME ("r", Int u64)) "next_random" [];
    Store (Global "heat") [At i64 (C 3); At i64 (V "x")] (Int u8) (Cast (ty Modulo U8) u64 (V "r"))])``;

Overload warm[local] = ``\y x. Cast (ty Modulo U16) u8 (heat y x)``

val _ = program "fire_spread" ``Fun []
  (down "y" (C 2) (C 1) [down "x" (C 4) (C 1) [
    Assign "sum" (Int u16)
      (plus (plus (plus (warm (V "y") (V "x")) (warm (plus (V "y") (C 1)) (V "x")))
        (warm (plus (V "y") (C 1)) (minus (V "x") (C 1)))) (warm (plus (V "y") (C 1)) (plus (V "x") (C 1))));
    Store (Global "heat") [At i64 (V "y"); At i64 (V "x")] (Int u8) (Cast (ty Modulo U8) u16 (over (V "sum") (C 4)))]])``;

Overload colour[local] = ``\i. Store (Global "frame") [At i64 (plus (V "at") (C i))] (Int u8) (at (G "palette") (plus (times (V "t") (C 4)) (C i)))``

val _ = program "fire_draw" ``Fun []
  (up "y" (C 0) (C 3) [up "x" (C 0) (C 4) [
    Assign "t" (Int i64) (Cast i64 u8 (heat (V "y") (plus (V "x") (C 1))));
    up "row" (C 0) (C 2) [
      Assign "at" (Int i64)
        (plus (times (times (minus (plus (times (plus (V "y") (C 1)) (C 2)) (V "row")) (C 2)) (C 4)) (C 4)) (times (V "x") (C 4)));
      colour 0; colour 1; colour 2;
      Store (Global "frame") [At i64 (plus (V "at") (C 3))] (Int u8) (C 255)]]])``;

Overload give_up[local] = ``\x. If (IsUndefined i64 (V x)) (Return (Int i64) (C 1)) Skip``

val _ = program "fire_main" ``Fun []
  (do [Call (SOME ("opened", Int i64)) "window_open" [Value (C 4); Value (C 8)]; give_up "opened";
       If (Not (same (V "opened") (C 0))) (Return (Int i64) (C 1)) Skip;
       Call NONE "make_palette" [];
       Assign "e" event (Clear event);
       Loop NONE (BoolConst T) Skip (do [
         Call (SOME ("got", Int i64)) "poll_event" [Lend (Local "e") []]; give_up "got";
         If (same (V "got") (C 1))
           (do [Assign "kind" (Int i64) (Field (V "e") "kind"); give_up "kind"; If (same (V "kind") (C 1)) (Return (Int i64) (C 0)) Skip]) Skip;
         Call NONE "fill_bottom" []; Call NONE "spread" []; Call NONE "draw" [];
         Call NONE "window_show" [Lend (Global "frame") []]]);
       Return (Int i64) (C 0)])``;

(* The host's world is how many polls are left before the window is closed, and the frames shown, the last one first. *)
Definition fire_host_def:
  fire_host w cap (sent : int list list) (room : num list) =
    if cap = 4 then ((FST w, HD sent::SND w), 0, [])
    else if cap = 5 then (if FST w = 0 then (w, 1, [[1; 0; 0; 0]]) else ((FST w - 1, SND w), 0, []))
    else (w, 0, []) : (num # int list list) # int # int list list
End

Definition fire_def:
  fire = <| decls := [("seed", Int (ty Modulo U64), SOME (C 88172645463325252)); ("heat", Array (SOME 4) (Array (SOME 6) (Int u8)), NONE);
                      ("palette", Array (SOME 1024) (Int u8), NONE); ("frame", frame, NONE)] ;
            funcs := [("main", fire_main); ("next_random", fire_random); ("make_palette", fire_palette); ("fill_bottom", fire_bottom);
                      ("spread", fire_spread); ("draw", fire_draw);
                      ("window_open", Host [("w", Copy, Int i64); ("h", Copy, Int i64)] 3 (SOME (Int i64)));
                      ("window_show", Host [("rgba", Read, Array NONE (Int u8))] 4 NONE);
                      ("poll_event", Host [("e", Edit, event)] 5 (SOME (Int i64)))] ;
            host := fire_host |>
End

(* Three frames, and then the window is closed. *)
val _ = example "fire_runs"
  ``outcome (start 600 Each fire (3, [])) = SOME (SOME (Num 0), (0, REVERSE
  [[0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0;
   0; 0; 0; 0; 0; 0];
   [0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0;
   255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 105; 0;
   0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0;
   0; 0; 0; 0; 0; 0; 0];
   [0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 4; 0; 0;
   255; 85; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 4; 0; 0; 255; 85; 0; 0; 255; 0; 0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 109; 0; 0; 255;
   198; 0; 0; 255; 0; 0; 0; 255; 105; 0; 0; 255; 109; 0; 0; 255; 198; 0; 0; 255; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0;
   0; 0; 0; 0; 0; 0; 0; 0; 0; 0; 0]]))``;
