; Negative control: a false claim, (hi << 4) | lo == hi*16 + lo + 1.
; Expect "sat" (a counterexample exists).
(set-logic QF_BV)
(declare-const hi (_ BitVec 32))
(declare-const lo (_ BitVec 32))
(assert (bvult hi #x00000010))
(assert (bvult lo #x00000010))
(assert (not (= (bvor (bvshl hi #x00000004) lo)
                (bvadd (bvadd (bvmul hi #x00000010) lo) #x00000001))))
(check-sat)
(get-model)
