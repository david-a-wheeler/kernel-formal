/* Mixed-width and representation checks for the Bytes model.
   Each P_x is true with gcc on x86-64 (gcc -DRUN checks them); N_x is its
   negation. */
#include <stdint.h>

/*@ requires \valid(p);
    assigns *p; */
int le_bytes(uint32_t *p)
{
	*p = 0x11223344;
	//@ check P_b0: ((uint8_t *)p)[0] == 0x44;
	//@ check N_b0: ((uint8_t *)p)[0] != 0x44;
	//@ check P_b3: ((uint8_t *)p)[3] == 0x11;
	//@ check N_b3: ((uint8_t *)p)[3] != 0x11;
	//@ check P_h1: ((uint16_t *)p)[1] == 0x1122;
	//@ check N_h1: ((uint16_t *)p)[1] != 0x1122;
	return ((uint8_t *)p)[0] == 0x44 && ((uint16_t *)p)[1] == 0x1122;
}

/*@ requires \valid(p);
    assigns *p; */
int signs(int32_t *p)
{
	*p = -2;
	//@ check P_u8: ((uint8_t *)p)[0] == 254;
	//@ check N_u8: ((uint8_t *)p)[0] != 254;
	//@ check P_s8: ((int8_t *)p)[1] == -1;
	//@ check N_s8: ((int8_t *)p)[1] != -1;
	//@ check P_u32: *(uint32_t *)p == 0xfffffffe;
	//@ check N_u32: *(uint32_t *)p != 0xfffffffe;
	return ((int8_t *)p)[1] == -1 && *(uint32_t *)p == 0xfffffffe;
}

/*@ requires \valid(p + (0 .. 7));
    assigns p[0 .. 7]; */
int build(uint8_t *p)
{
	for (int i = 0; i < 8; i++)
		p[i] = 0;
	p[2] = 1;
	//@ check P_u64: *(uint64_t *)p == 0x10000;
	//@ check N_u64: *(uint64_t *)p != 0x10000;
	return *(uint64_t *)p == 0x10000;
}

/* A pointer in memory, then one byte of it changed. */
/*@ requires \valid(slot) && \valid(q) && \separated(slot, q);
    assigns *slot; */
int ptr_bytes(char **slot, char *q)
{
	*slot = q;
	//@ check P_ptr_same: *slot == q;
	//@ check N_ptr_same: *slot != q;
	((uint8_t *)slot)[0] ^= 1;
	//@ check P_ptr_changed: *slot != q;
	//@ check N_ptr_changed: *slot == q;
	return *slot != q;
}

/* Low-bit pointer tagging, as in rbtree's __rb_parent(). */
/*@ requires \valid(p) && (uintptr_t)p % 4 == 0;
    assigns \nothing; */
int tag(int *p)
{
	uintptr_t u = (uintptr_t)p | 1;
	int *q = (int *)(u & ~(uintptr_t)3);
	//@ check P_tag: q == p;
	//@ check N_tag: q != p;
	return q == p;
}

#ifdef RUN
#include <stdio.h>
int main(void)
{
	uint32_t a; int32_t b; uint64_t c; char *s; char t; int i;
	printf("%d %d %d %d %d\n", le_bytes(&a), signs(&b),
	       build((uint8_t *)&c), ptr_bytes(&s, &t), tag(&i));
	return 0;
}
#endif
