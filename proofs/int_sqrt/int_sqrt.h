/*
 * Formal specification (ACSL contract) for the Linux kernel's int_sqrt()
 * in lib/math/int_sqrt.c. The code itself is copied, unmodified, into
 * int_sqrt.c.
 *
 * How to read this: a function's specification is a special comment,
 * written in ACSL (the ANSI/ISO C Specification Language), placed just
 * before its declaration. "requires" is what the caller must guarantee,
 * "assigns" is what memory the function may change, and "ensures" is what
 * the function guarantees when it returns (\result is the return value).
 * ACSL arithmetic is mathematical: an "integer" in a specification is
 * unbounded and never overflows, unlike C's unsigned long.
 *
 * Assumption: unsigned long is 64 bits (as on x86_64 and arm64). The
 * kernel's int_sqrt64(), only compiled when long is 32 bits, isn't covered.
 */
#ifndef INT_SQRT_H
#define INT_SQRT_H

/*@
  // 2 to the power n, for n >= 0.
  logic integer pow2(integer n) = n <= 0 ? 1 : 2 * pow2(n - 1);
*/

/*
 * __fls(): find the last (most significant) set bit in a word. The kernel
 * defines it per architecture, often with a compiler builtin or assembly;
 * this is the generic definition, used by arm64
 * (include/asm-generic/bitops/builtin-__fls.h):
 *
 *   static __always_inline __attribute_const__ unsigned int
 *   __fls(unsigned long word)
 *   { return (sizeof(word) * 8) - 1 - __builtin_clzl(word); }
 *
 * We don't verify __fls; this contract is a TRUSTED ASSUMPTION about it.
 * It returns the position of the highest 1 bit: for example,
 * __fls(1) == 0, __fls(12) == 3 (12 is binary 1100), and
 * __fls(ULONG_MAX) == 63. The kernel says it's undefined for 0.
 */
/*@
  requires word != 0;
  terminates \true;
  exits \false;
  assigns \nothing;
  ensures in_range: 0 <= \result <= 63;
  ensures highest_bit: pow2(\result) <= word < pow2(\result + 1);
*/
unsigned int __fls(unsigned long word);

/*
 * int_sqrt(): integer square root, the largest y with y*y <= x, i.e.,
 * floor(sqrt(x)). For example, int_sqrt(15) == 3 and int_sqrt(16) == 4.
 *
 * Note for readers: the code changes its parameter x as it runs
 * (x -= b), but in an ACSL "ensures", a parameter always means its value
 * when the function was called. So x below is the caller's x.
 */
/*@
  terminates \true;
  exits \false;
  assigns \nothing;
  // y*y <= x < (y+1)*(y+1), computed without overflow (ACSL integers).
  ensures floor_sqrt:
    \result * \result <= x < (\result + 1) * (\result + 1);
*/
unsigned long int_sqrt(unsigned long x);

#endif
