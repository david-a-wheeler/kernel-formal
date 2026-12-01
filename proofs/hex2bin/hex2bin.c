/*
 * hex_to_bin() and hex2bin() from the Linux kernel's lib/hexdump.c,
 * copied unmodified (tools/check-unmodified.sh checks this). Their
 * specifications are in hex2bin.h.
 */
#include "hex2bin.h"

/*@ // Proof aid: combining two hex digit values (nibbles) with a shift and
  // an OR is the same as 16*hi + lo. SMT solvers can't prove this bit fact,
  // so it's proved in Rocq (wp-session/interactive/); they can then use it.
  lemma nibbles:
    \forall integer hi, lo; 0 <= hi < 16 && 0 <= lo < 16 ==>
      ((hi << 4) | lo) == 16*hi + lo;
*/

int hex_to_bin(unsigned char ch)
{
	unsigned char cu = ch & 0xdf;
	return -1 +
		((ch - '0' +  1) & (unsigned)((ch - '9' - 1) & ('0' - 1 - ch)) >> 8) +
		((cu - 'A' + 11) & (unsigned)((cu - 'F' - 1) & ('A' - 1 - cu)) >> 8);
}

int hex2bin(u8 *dst, const char *src, size_t count)
{
	/*@ // i = \at(count, Pre) - count is the number of pairs done so far.
	  loop invariant counts: 0 <= count <= \at(count, Pre);
	  loop invariant dst_pos: dst == \at(dst, Pre) + (\at(count, Pre) - count);
	  loop invariant src_pos:
	    src == \at(src, Pre) + 2*(\at(count, Pre) - count);
	  loop invariant hex_so_far:
	    all_hex_digits((char *)\at(src, Pre), 2*(\at(count, Pre) - count));
	  loop invariant converted_so_far:
	    converted(\at(dst, Pre), (char *)\at(src, Pre), \at(count, Pre) - count);
	  loop invariant rest_unchanged:
	    \forall integer j; \at(count, Pre) - count <= j < \at(count, Pre) ==>
	      \at(dst, Pre)[j] == \at(\at(dst, Pre)[j], Pre);
	  loop assigns count, src, dst, \at(dst, Pre)[0 .. \at(count, Pre) - 1];
	  loop variant count;
	*/
	while (count--) {
		int hi, lo;

		hi = hex_to_bin(*src++);
		if (unlikely(hi < 0))
			return -EINVAL;
		lo = hex_to_bin(*src++);
		if (unlikely(lo < 0))
			return -EINVAL;

		//@ assert digits: 0 <= hi < 16 && 0 <= lo < 16;
		//@ assert shifted: (hi << 4) == 16*hi;
		//@ assert byte: ((hi << 4) | lo) == 16*hi + lo;
		/*@ assert value: 16*hi + lo == 16*hex_value((unsigned char)src[-2])
		                       + hex_value((unsigned char)src[-1]); */
		*dst++ = (hi << 4) | lo;
	}
	return 0;
}
