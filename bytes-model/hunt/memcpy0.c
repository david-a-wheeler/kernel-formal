/* Struct assignment: the Bytes memcpy definition vs. its lemmas.
   d and s point at the start of their blocks. P_x is true with gcc;
   N_x is its negation. */
#include <stdint.h>

struct s { uint32_t a; uint32_t b; };

/*@ requires \valid(d + (0 .. 1)) && \valid_read(s + (0 .. 1));
    requires \offset(d) == 0 && \offset(s) == 0;
    requires \separated(d + (0 .. 1), s + (0 .. 1));
    requires d[1].a == 5 && s[1].a == 7;
    assigns d[0]; */
int copy0(struct s *d, const struct s *s)
{
	d[0] = s[0];
	//@ check P_keep0: d[1].a == 5;
	//@ check N_keep0: d[1].a == 7;
	return d[1].a == 5;
}
