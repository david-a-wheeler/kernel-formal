/*
 * ACSL contract for the Linux kernel's generic memchr() (lib/string.c).
 * The kernel doc comment says it "returns the address of the first
 * occurrence of @c, or %NULL if @c is not found"; this contract says
 * exactly that, plus memory safety and termination.
 */
#ifndef MEMCHR_H
#define MEMCHR_H

#include <stddef.h>

/*@ requires valid: \valid_read((unsigned char *)s + (0 .. n - 1));
    terminates \true;
    exits \false;
    // memchr writes no memory. The \from part says what the returned
    // pointer depends on: it's derived from s, and c, n, and the bytes
    // searched only decide which offset (or NULL) we return. Without it,
    // WP warns that callers' assumptions about a returned pointer might be
    // imprecise. Note: WP proves that nothing else is assigned, but it
    // doesn't check \from dependencies (we tested: a wrong
    // \from still "proves"), so treat them as trusted documentation.
    assigns \result \from s, indirect: c, indirect: n,
                          indirect: ((unsigned char *)s)[0 .. n - 1];

    behavior found:
      assumes \exists integer i;
        0 <= i < n && ((unsigned char *)s)[i] == (unsigned char)c;
      ensures in_range: \exists integer k; 0 <= k < n &&
        \result == (unsigned char *)s + k;
      ensures match: *(unsigned char *)\result == (unsigned char)c;
      ensures first: \forall integer i;
        0 <= i < (unsigned char *)\result - (unsigned char *)s ==>
        ((unsigned char *)s)[i] != (unsigned char)c;

    behavior not_found:
      assumes \forall integer i;
        0 <= i < n ==> ((unsigned char *)s)[i] != (unsigned char)c;
      ensures \result == \null;

    complete behaviors;
    disjoint behaviors;
*/
void *memchr(const void *s, int c, size_t n);

#endif
