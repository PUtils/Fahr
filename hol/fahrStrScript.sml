(* Fahr's str: what each of its operations gives.

   A str is its code points, in order. It is UTF-8 in memory, so its length in bytes is worked out from them, and putting two in order by their
   bytes is the same as by their code points. Positions count code points, as the methods do. *)
Theory fahrStr
Ancestors
  fahrUnicode integer list rich_list arithmetic alist
Libs
  intLib

(* ---- Code points ---- *)

Definition code_point_def:
  code_point (c:num) <=> c < 1114112 /\ ~(55296 <= c /\ c < 57344)
End

Definition utf8_len_def:
  utf8_len (c:num) = if c < 128 then 1n else if c < 2048 then 2 else if c < 65536 then 3 else 4
End

(* A code point's bytes in UTF-8 *)
Definition utf8_def:
  utf8 (c:num) =
    if c < 128 then [c]
    else if c < 2048 then [192 + c DIV 64; 128 + c MOD 64]
    else if c < 65536 then [224 + c DIV 4096; 128 + (c DIV 64) MOD 64; 128 + c MOD 64]
    else [240 + c DIV 262144; 128 + (c DIV 4096) MOD 64; 128 + (c DIV 64) MOD 64; 128 + c MOD 64]
End

(* s.len *)
Definition bytes_def:
  bytes (s : num list) = SUM (MAP utf8_len s)
End

Theorem utf8_len_utf8:
  !c. LENGTH (utf8 c) = utf8_len c
Proof
  rw[utf8_def, utf8_len_def]
QED

(* ---- Values as text: toStr() ---- *)

Definition digits_def:
  digits (n:num) = if n < 10 then [48 + n] else digits (n DIV 10) ++ [48 + n MOD 10]
End

Definition int_str_def:
  int_str (i:int) = if i < 0 then 45 :: digits (Num (-i)) else digits (Num i)
End

(* "true", "false" and "Undefined" *)
Definition bool_str_def:
  bool_str b : num list = if b then [116; 114; 117; 101] else [102; 97; 108; 115; 101]
End

Definition undefined_str_def:
  undefined_str : num list = [85; 110; 100; 101; 102; 105; 110; 101; 100]
End

(* ---- Order: by code point, and a str before any that goes on from it ---- *)

Definition str_less_def:
  (str_less [] [] <=> F) /\
  (str_less [] (y::ys) <=> T) /\
  (str_less (x::xs) [] <=> F) /\
  (str_less ((x:num)::xs) (y::ys) <=> x < y \/ x = y /\ str_less xs ys)
End

(* ---- Finding ---- *)

(* Where p is found in s, from the left, each match after the one before: every place if p is empty. *)
Definition scan_def:
  (scan p [] i = if p = [] then [i] else []) /\
  (scan p (c::cs) (i:num) =
     if p = [] then i :: scan p cs (i + 1)
     else if isPREFIX p (c::cs) then i :: scan p (DROP (LENGTH p) (c::cs)) (i + LENGTH p)
     else scan p cs (i + 1))
Termination
  WF_REL_TAC `measure (\(p, s, i). LENGTH s)` >> rw[LENGTH_DROP] >> Cases_on `p` >> fs[]
End

Definition matches_def:
  matches (p : num list) s = scan p s 0
End

(* indexOf: the first place, or -1 *)
Definition index_of_def:
  index_of p s = case matches p s of i::_ => (&i : int) | [] => -1
End

(* lastIndexOf: the last place p is at, matches that overlap it included *)
Definition last_index_def:
  last_index (p : num list) s =
    case FILTER (\i. isPREFIX p (DROP i s)) (COUNT_LIST (LENGTH s + 1)) of [] => (-1 : int) | is => &LAST is
End

Definition includes_def:
  includes p s <=> index_of p s <> -1
End

Definition starts_with_def:
  starts_with (p : num list) s <=> isPREFIX p s
End

Definition ends_with_def:
  ends_with (p : num list) s <=> isPREFIX (REVERSE p) (REVERSE s)
End

(* ---- Taking part ---- *)

(* A position as slice has it: from the end if below 0, and kept inside. *)
Definition clip_def:
  clip (i:int) (n:num) = if i < 0 then (if &n + i < 0 then 0 else Num (&n + i)) else MIN (Num i) n
End

Definition slice_def:
  slice a b (s : num list) =
    let x = clip a (LENGTH s) ; y = clip b (LENGTH s) in if x < y then TAKE (y - x) (DROP x s) else []
End

(* at(i): from the end if i is below 0. Past either end it is refused, as an index is: frc proves it inside. *)
Definition at_def:
  at (i:int) (s : num list) =
    let j = (if i < 0 then &LENGTH s + i else i) in
      if 0 <= j /\ j < &LENGTH s then SOME [EL (Num j) s] else NONE
End

(* ---- Making longer ---- *)

(* repeat(n): refused below 0 *)
Definition repeat_def:
  repeat (n:int) (s : num list) = if n < 0 then NONE else SOME (FLAT (REPLICATE (Num n) s))
End

(* padStart(n, p) and padEnd(n, p): p over and over, cut to fill s out to n code points *)
Definition filler_def:
  filler (n:int) (p : num list) (s : num list) =
    if n <= &LENGTH s \/ p = [] then [] else
      let k = Num n - LENGTH s in TAKE k (FLAT (REPLICATE k p))
End

Definition pad_start_def:
  pad_start n p s = filler n p s ++ s
End

Definition pad_end_def:
  pad_end n p s = s ++ filler n p s
End

(* ---- Replacing ---- *)

(* Each match of p, as matches finds them, becomes t if keep says so of its number. *)
Definition swap_def:
  (swap p t f [] (k:num) = if p = [] /\ f k then t else []) /\
  (swap p t f (c::cs) k =
     if p = [] then (if f k then t else []) ++ c :: swap p t f cs (k + 1)
     else if isPREFIX p (c::cs) then (if f k then t else p) ++ swap p t f (DROP (LENGTH p) (c::cs)) (k + 1)
     else c :: swap p t f cs k)
Termination
  WF_REL_TAC `measure (\(p, t, f, s, k). LENGTH s)` >> rw[LENGTH_DROP] >> Cases_on `p` >> fs[]
End

Definition replace_all_def:
  replace_all p t s = swap p t (\k. T) s 0
End

(* replaceIndex[n]: refused below 0, and nothing changes past the last match *)
Definition replace_index_def:
  replace_index (n:int) p t s = if n < 0 then NONE else SOME (swap p t (\k. k = Num n) s 0)
End

Definition replace_first_def:
  replace_first p t s = swap p t (\k. k = 0) s 0
End

Definition replace_last_def:
  replace_last p t s = swap p t (\k. k + 1 = LENGTH (matches p s)) s 0
End

(* ---- Unicode ---- *)

Definition in_ranges_def:
  in_ranges (c:num) rs <=> EXISTS (\(a, b). a <= c /\ c < b) rs
End

(* A code point mapped by runs, if one of them has it *)
Definition by_runs_def:
  (by_runs (c:num) [] = NONE) /\
  (by_runs c ((a, b, s, k)::rs) =
     if a <= c /\ c < b /\ (c - a) MOD s = 0 then SOME (Num (&c + k)) else by_runs c rs)
End

Definition map_char_def:
  map_char runs more (c:num) =
    case ALOOKUP more c of
      SOME cs => cs
    | NONE => (case by_runs c runs of SOME d => [d] | NONE => [c])
End

Definition upper_def:
  upper s = FLAT (MAP (map_char upper_runs upper_more) s)
End

(* Whether the nearest code point in cs that is not ignored next to a cased one is cased *)
Definition cased_near_def:
  cased_near cs = case FILTER (\c. ~in_ranges c ignorable_ranges) cs of c::_ => in_ranges c cased_ranges | [] => F
End

(* A capital sigma with a cased letter before it and none after it is the final sigma. before is what came before, the nearest first. *)
Definition lower_from_def:
  (lower_from before [] = []) /\
  (lower_from before (c::cs) =
     (if c = 931 /\ cased_near before /\ ~cased_near cs then [962] else map_char lower_runs lower_more c) ++ lower_from (c::before) cs)
End

Definition lower_def:
  lower s = lower_from [] s
End

Definition white_def:
  white c <=> in_ranges c white_ranges
End

Definition trim_start_def:
  trim_start s = dropWhile white s
End

Definition trim_end_def:
  trim_end s = REVERSE (dropWhile white (REVERSE s))
End

Definition trim_def:
  trim s = trim_end (trim_start s)
End
