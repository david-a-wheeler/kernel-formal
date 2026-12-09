/* Struct copies, string literals, and initialization in the Bytes model.
   P_x is true with gcc on x86-64; N_x is its negation. */
#include <stdint.h>

struct s { uint8_t a; uint32_t b; };	/* 3 padding bytes after a */

/*@ requires \valid(d) && \valid_read(s) && \separated(d, s);
    assigns *d; */
int copy(struct s *d, const struct s *s)
{
	*d = *s;
	//@ check P_copy_b: d->b == s->b;
	//@ check N_copy_b: d->b != s->b;
	//@ check P_copy_a: d->a == s->a;
	//@ check N_copy_a: d->a != s->a;
	return d->b == s->b;
}

/*@ assigns \nothing; */
int lit(void)
{
	const char *t = "ab";
	//@ check P_lit0: t[0] == 'a';
	//@ check N_lit0: t[0] != 'a';
	//@ check P_lit2: t[2] == 0;
	//@ check N_lit2: t[2] != 0;
	return t[0] == 'a' && t[2] == 0;
}

/* Initializing a 4-byte object one byte at a time. */
/*@ requires \valid(p);
    assigns *p; */
int init_bytes(uint32_t *p)
{
	uint8_t *c = (uint8_t *)p;
	c[0] = 1; c[1] = 0; c[2] = 0; c[3] = 0;
	//@ check P_init: \initialized(p);
	//@ check N_init: !\initialized(p);
	return *p == 1;
}

/* Initializing 3 of 4 bytes doesn't initialize the word. */
/*@ requires \valid(p) && !\initialized((uint8_t *)p + 3);
    assigns *p; */
void init_partial(uint32_t *p)
{
	uint8_t *c = (uint8_t *)p;
	c[0] = 1; c[1] = 0; c[2] = 0;
	//@ check P_partial: !\initialized(p);
	//@ check N_partial: \initialized(p);
}
