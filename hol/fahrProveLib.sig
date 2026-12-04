signature fahrProveLib =
sig
  val decide : Term.term list -> Term.term -> Thm.thm
  val asked : Term.term ref
  val talk : bool ref
  val ARITH : Abbrev.tactic
  val COND : Abbrev.tactic
  val STEP : Abbrev.tactic
  val defs : Thm.thm list
  type one = {name : string, params : Term.term, asks : Term.term, gives : Term.term, result : Term.term, loops : (Term.term * Term.term) list, calls : string list, body : Term.term}
  val prove_program : int -> one list -> (string * Thm.thm * Term.term) list
end
