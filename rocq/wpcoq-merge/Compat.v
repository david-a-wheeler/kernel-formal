(* Compatibility shims for WP's coqwp library, which predates Coq 8.20.
   Each lemma re-proves a standard-library lemma that Coq has removed,
   under its old name and with its old statement, so WP's proofs don't
   need to change. Nothing here is assumed: everything is proved. *)
Require Import Arith ZArith Lia.

Lemma le_plus_minus : forall n m : nat, n <= m -> m = n + (m - n).
Proof. intros; lia. Qed.

Notation beq_nat := Nat.eqb (only parsing).

Lemma beq_nat_refl : forall n : nat, true = Nat.eqb n n.
Proof. intro n; symmetry; apply Nat.eqb_refl. Qed.

Lemma beq_nat_false_iff : forall n m : nat, Nat.eqb n m = false <-> n <> m.
Proof. intros; apply Nat.eqb_neq. Qed.

Lemma minus_n_n : forall n : nat, 0 = n - n.
Proof. intros; lia. Qed.

Lemma le_n_S : forall n m : nat, n <= m -> S n <= S m.
Proof. intros; lia. Qed.

Lemma Z_div_mod_eq : forall a b : Z, (b > 0)%Z -> a = (b * (a / b) + a mod b)%Z.
Proof. intros; apply Z.div_mod; lia. Qed.

Notation Zabs_nat := Z.abs_nat (only parsing).

Lemma minus_n_O : forall n : nat, n = n - 0.
Proof. intros; lia. Qed.

Lemma minus_Sn_m : forall n m : nat, m <= n -> S (n - m) = S n - m.
Proof. intros; lia. Qed.

Lemma plus_0_r : forall n : nat, n + 0 = n.
Proof. intros; lia. Qed.

Lemma plus_Snm_nSm : forall n m : nat, S n + m = n + S m.
Proof. intros; lia. Qed.

Notation Zabs_N := Z.abs_N (only parsing).

(* The old Max module was removed; its lemmas live on as Nat.max_*. *)
Module Max.
  Definition max_case_strong := Nat.max_case_strong.
  Definition max_l := Nat.max_l.
  Definition max_r := Nat.max_r.
  Definition max_lub_l := Nat.max_lub_l.
  Definition max_lub_r := Nat.max_lub_r.
End Max.
