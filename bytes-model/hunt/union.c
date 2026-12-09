/* Unions in the Bytes model. Each P_x claim is true on x86-64 (little
   endian) and N_x is its negation; gcc -DRUN checks the P_ claims. */
#include <stdint.h>

union u { uint32_t i; uint8_t c[4]; };

/* Local union whose address is never taken (WP may use Hoare for it). */
/*@ assigns \nothing; */
int local_pun(void)
{
	union u x;
	x.i = 0x01020304;
	//@ check P_local_read: x.c[0] == 4;
	//@ check N_local_read: x.c[0] != 4;
	x.c[0] = 9;
	//@ check P_local_write: x.i == 0x01020309;
	//@ check N_local_write: x.i == 0x01020304;
	return x.c[0] == 9 && x.i == 0x01020309;
}

union u g;

/* Global union, never aliased. */
/*@ assigns g; */
int global_pun(void)
{
	g.i = 0x01020304;
	g.c[0] = 9;
	//@ check P_global_write: g.i == 0x01020309;
	//@ check N_global_write: g.i == 0x01020304;
	return g.i == 0x01020309;
}

/* Through a pointer. */
/*@ requires \valid(p);
    assigns *p; */
int ptr_pun(union u *p)
{
	p->i = 0x01020304;
	p->c[0] = 9;
	//@ check P_ptr_write: p->i == 0x01020309;
	//@ check N_ptr_write: p->i == 0x01020304;
	return p->i == 0x01020309;
}

#ifdef RUN
#include <stdio.h>
int main(void)
{
	union u v;
	printf("%d %d %d\n", local_pun(), global_pun(), ptr_pun(&v));
	return 0;
}
#endif
