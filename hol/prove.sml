(* What frc prove puts in front of the functions that frc prints. *)
load "fahrProveLib";
open HolKernel boolLib bossLib Parse fahrProveLib fahrProveTheory fahrTheory fahrIntTheory;
Overload ty[local] = ``\m t. <| mode := SOME m ; ity := t ; range := NONE |>``;
Overload rg[local] = ``\m t a b. <| mode := m ; ity := t ; range := SOME (a, b) |>``;
Overload block[local] = ``\l. FOLDR Seq Skip l``;
