/*
 * int_sqrt() from the Linux kernel's lib/math/int_sqrt.c, copied
 * unmodified (tools/check-unmodified.sh checks this). Its specification
 * is in int_sqrt.h.
 */
#include "int_sqrt.h"

unsigned long int_sqrt(unsigned long x)
{
	unsigned long b, m, y = 0;

	if (x <= 1)
		return x;

	m = 1UL << (__fls(x) & ~1UL);
	while (m != 0) {
		b = y + m;
		y >>= 1;

		if (x >= b) {
			x -= b;
			y += m;
		}
		m >>= 2;
	}

	return y;
}
