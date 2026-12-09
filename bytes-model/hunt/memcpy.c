/* Struct assignment in the Bytes model: does *d = *s change bytes of d's
   block outside *d? P_x is true with gcc; N_x is its negation. */
#include <stdint.h>

struct s { uint32_t a; uint32_t b; };

/*@ requires \valid(d + (0 .. 1)) && \valid_read(s + (0 .. 1));
    requires \separated(d + (0 .. 1), s + (0 .. 1));
    requires d[1].a == 5 && s[1].a == 7;
    assigns d[0]; */
int copy(struct s *d, const struct s *s)
{
	d[0] = s[0];
	//@ check P_keep: d[1].a == 5;
	//@ check N_keep: d[1].a != 5;
	//@ check P_not_src: d[1].a != s[1].a;
	//@ check N_not_src: d[1].a == s[1].a;
	return d[1].a == 5;
}

#ifdef RUN
#include <stdio.h>
int main(void)
{
	struct s d[2] = { { 0, 0 }, { 5, 0 } }, s[2] = { { 1, 2 }, { 7, 0 } };
	printf("%d\n", copy(d, s));
	return 0;
}
#endif
