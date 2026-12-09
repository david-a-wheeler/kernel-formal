/* Bit-fields in the Bytes model. P_ claims are true with gcc on x86-64. */
struct bf { unsigned a : 3; unsigned b : 5; unsigned char c; };

/*@ requires \valid(p);
    assigns *p; */
int bits(struct bf *p)
{
	p->c = 7;
	p->a = 1;
	p->b = 2;
	//@ check P_c: p->c == 7;
	//@ check N_c: p->c != 7;
	//@ check P_a: p->a == 1;
	//@ check N_a: p->a != 1;
	//@ check P_byte0: *(unsigned char *)p == 17;
	//@ check N_byte0: *(unsigned char *)p != 17;
	return p->c == 7 && p->a == 1 && *(unsigned char *)p == 17;
}

#ifdef RUN
#include <stdio.h>
int main(void) { struct bf v; printf("%d\n", bits(&v)); return 0; }
#endif
