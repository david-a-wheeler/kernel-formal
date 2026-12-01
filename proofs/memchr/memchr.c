/*
 * memchr() copied verbatim from the Linux kernel's lib/string.c, with
 * ACSL annotations added as comments. check-unmodified.sh verifies that
 * removing the annotations gives back the kernel's text byte-for-byte.
 */
#include "memchr.h"

void *memchr(const void *s, int c, size_t n)
{
	const unsigned char *p = s;
	/*@ loop invariant bound:   0 <= n <= \at(n, Pre);
	    loop invariant offset:  p == (unsigned char *)s + (\at(n, Pre) - n);
	    loop invariant nomatch: \forall integer i; 0 <= i < \at(n, Pre) - n ==>
	                            ((unsigned char *)s)[i] != (unsigned char)c;
	    loop assigns n, p;
	    loop variant n;
	*/
	while (n-- != 0) {
        	if ((unsigned char)c == *p++) {
			return (void *)(p - 1);
		}
	}
	return NULL;
}
