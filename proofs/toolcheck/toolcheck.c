/*
 * Tool check for the Frama-C/WP -> Why3 -> Rocq (Coq) path. These goals are
 * deliberately NOT related to the planned experiments (hex2bin, int_sqrt):
 * xor isn't used by either.
 */
#include <limits.h>

/* Plain integer arithmetic: any prover can do it; we force Rocq. */
/*@ requires x < INT_MAX;
    ensures \result == x + 1;
    assigns \nothing;
*/
int succ(int x) { return x + 1; }

/* Uses WP's bit-operation library (lxor). */
/*@ requires x <= 255;
    ensures \result == 255 - x;
    assigns \nothing;
*/
unsigned flip(unsigned x) { return x ^ 255u; }
