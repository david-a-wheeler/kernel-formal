; Is (hi << 4) | lo == hi*16 + lo for 0 <= hi, lo < 16, as 32-bit C ints?
; Encoded directly with SMT-LIB bit-vectors (not via WP). We assert the
; negation; "unsat" means the fact holds for all such hi, lo.
(set-logic QF_BV)
(declare-const hi (_ BitVec 32))
(declare-const lo (_ BitVec 32))
(assert (bvult hi #x00000010))
(assert (bvult lo #x00000010))
(assert (not (= (bvor (bvshl hi #x00000004) lo)
                (bvadd (bvmul hi #x00000010) lo))))
(check-sat)
