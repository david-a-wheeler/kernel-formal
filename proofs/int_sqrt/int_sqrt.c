/*
 * int_sqrt() from the Linux kernel's lib/math/int_sqrt.c, copied
 * unmodified (tools/check-unmodified.sh checks this). Its specification
 * is in int_sqrt.h.
 */
#include "int_sqrt.h"

/*@ // Proof aids: small math facts about powers of 2, shifts, and bounds.
  // Each is proved once (in Rocq, wp-session/interactive/, if the SMT
  // solvers can't), and the solvers can then use them for the loop.
  lemma pow4_step: \forall integer k; 1 <= k ==>
    pow2(2*k) == 4 * pow2(2*(k-1));
  lemma pow4_range: \forall integer k; 0 <= k <= 31 ==>
    1 <= pow2(2*k) <= 4611686018427387904;  // 2^62
  // m >> 2 for m a power of 4: 0 for m == 1, else the next lower power.
  lemma shift_pow4: \forall integer k; 1 <= k <= 31 ==>
    (pow2(2*k) >> 2) == pow2(2*(k-1));
  // After m >>= 2: either m was 1 and is now 0, or m was divided by 4.
  // (WP states "m >> 2 == 0" as "(m & ~3) == 0", so these do too.)
  lemma quarter: \forall integer k; 0 <= k <= 31 ==>
    4 * (pow2(2*k) >> 2) == pow2(2*k) ||
    (pow2(2*k) == 1 && (pow2(2*k) & 18446744073709551612) == 0);
  lemma pow4_next: \forall integer k; 0 <= k <= 31 ==>
    (pow2(2*k) & 18446744073709551612) == 0 ||
    \exists integer j; 0 <= j <= 31 && (pow2(2*k) >> 2) == pow2(2*j);
  // b = y + m can't wrap around (here, m == pow2(2*k) and y == 4*s*m).
  lemma no_wrap: \forall integer k, s, X;
    0 <= k <= 31 && 0 <= s && 4*s*s*pow2(2*k) <= X < 18446744073709551616 ==>
      pow2(2*k) + 4*s*pow2(2*k) < 18446744073709551616;
  // The initial m, 1UL << (__fls(x) & ~1UL), is a power of 4, and 4*m is
  // more than x (as x < pow2(__fls(x) + 1)).
  lemma init_pow4: \forall integer f; 0 <= f <= 63 ==>
    \exists integer k; 0 <= k <= 31 &&
      (unsigned long)(1 << (f & 4294967294)) == pow2(2*k) &&
      pow2(f + 1) <= 4 * pow2(2*k);
  // The root so far is small, so the ghost s doesn't overflow.
  lemma root_small: \forall integer s, m, X;
    0 <= s && 1 <= m && 4*s*s*m <= X < 18446744073709551616 ==>
      s < 4294967296;
*/

unsigned long int_sqrt(unsigned long x)
{
	unsigned long b, m, y = 0;

	if (x <= 1)
		return x;

	m = 1UL << (__fls(x) & ~1UL);
	/*@ ghost unsigned long s = 0; */
	/*@ // s is a ghost variable: it's only for the proof, not part of the
	  // code. It's the root found so far, at scale 4*m. While m != 0,
	  // y == 4*s*m and s*s*(4*m) <= (original x) < (s+1)*(s+1)*(4*m), and
	  // x is what's left. When m == 0, y == s is the answer.
	  loop invariant m_power_of_4:
	    m == 0 || \exists integer k; 0 <= k <= 31 && m == pow2(2*k);
	  loop invariant s_nonneg: 0 <= s;
	  loop invariant scaled:
	    m != 0 ==> y == 4*s*m &&
	      \at(x, Pre) == x + 4*s*s*m && \at(x, Pre) < 4*(s+1)*(s+1)*m;
	  loop invariant finished:
	    m == 0 ==> y == s &&
	      \at(x, Pre) == x + s*s && \at(x, Pre) < (s+1)*(s+1);
	  loop assigns b, m, x, y, s;
	  loop variant m;
	*/
	while (m != 0) {
		//@ assert no_wrap: y + m < 18446744073709551616;
		b = y + m;
		y >>= 1;
		//@ assert s_small: s < 4294967296;
		/*@ ghost s = 2*s; */
		//@ assert halved: y == s*m;
		//@ assert halved_rest: \at(x, Pre) == x + s*s*m;

		if (x >= b) {
			x -= b;
			//@ assert y_fits: y + m <= b;
			y += m;
			/*@ ghost s = s + 1; */
			//@ assert taken_rest: \at(x, Pre) == x + s*s*m;
		}
		/*@ // The same facts as the loop invariant, but at scale m:
		  assert step_y: y == s*m; */
		//@ assert step_rest: \at(x, Pre) == x + s*s*m;
		//@ assert step_bound: \at(x, Pre) < (s+1)*(s+1)*m;
		m >>= 2;
		/*@ assert quartered: \at(m, LoopCurrent) == 4*m ||
		    (\at(m, LoopCurrent) == 1 && m == 0);
		*/
	}

	return y;
}
