/* Does WP's Bytes model step void * arithmetic by 1 byte, as GNU C does?
 *
 * Each claim comes as a pair on identical code: ensures P (labeled
 * P_<id>) and ensures !P (labeled N_<id>). At most one of each pair can
 * hold, so if WP proves both, WP is inconsistent; you don't need to know
 * C to see that. Which one is true is checked by running this file:
 *   gcc -DRUN -fsanitize=address -g void-arith.c && ./a.out
 * (machdep gcc_x86_64: sizeof(void) == 1, i.e., void * steps by 1 byte.)
 *
 * The six WP code paths with the bug: C code and ACSL terms, each for
 * pointer + int, pointer - int, and pointer - pointer.
 */
#include <stddef.h>

/* 1. C code, pointer + int. */
/*@ assigns \nothing; ensures P_code_add: (char *)\result == (char *)p + 1; */
void *code_add_t(void *p) { return p + 1; }
/*@ assigns \nothing; ensures N_code_add: (char *)\result != (char *)p + 1; */
void *code_add_f(void *p) { return p + 1; }

/* 2. C code, pointer - int. */
/*@ assigns \nothing; ensures P_code_sub: (char *)\result == (char *)p - 1; */
void *code_sub_t(void *p) { return p - 1; }
/*@ assigns \nothing; ensures N_code_sub: (char *)\result != (char *)p - 1; */
void *code_sub_f(void *p) { return p - 1; }

/* 3. C code, pointer - pointer: the distance in bytes. */
/*@ requires \valid(b + (0 .. 7));
    assigns \nothing; ensures P_code_diff: \result == 8; */
long code_diff_t(char *b) { void *p = b, *q = b + 8; return q - p; }
/*@ requires \valid(b + (0 .. 7));
    assigns \nothing; ensures N_code_diff: \result != 8; */
long code_diff_f(char *b) { void *p = b, *q = b + 8; return q - p; }

/* 4. ACSL term, pointer + int (code does the arithmetic on char *). */
/*@ assigns \nothing; ensures P_logic_add: \result == p + 1; */
void *logic_add_t(void *p) { return (char *)p + 1; }
/*@ assigns \nothing; ensures N_logic_add: \result != p + 1; */
void *logic_add_f(void *p) { return (char *)p + 1; }

/* 5. ACSL term, pointer - int. */
/*@ assigns \nothing; ensures P_logic_sub: \result == p - 1; */
void *logic_sub_t(void *p) { return (char *)p - 1; }
/*@ assigns \nothing; ensures N_logic_sub: \result != p - 1; */
void *logic_sub_f(void *p) { return (char *)p - 1; }

/* 6. ACSL term, pointer - pointer. */
/*@ requires \valid(b + (0 .. 7));
    assigns \nothing; ensures P_logic_diff: \result == (void *)(b + 8) - (void *)b; */
long logic_diff_t(char *b) { return 8; }
/*@ requires \valid(b + (0 .. 7));
    assigns \nothing; ensures N_logic_diff: \result != (void *)(b + 8) - (void *)b; */
long logic_diff_f(char *b) { return 8; }

/* 7. Control: ACSL \block_length of a void * (it's in bytes). WP also
 * passes the pointed type's object here, but both models get this right
 * (Bytes ignores the object; the Typed result is correct too), so the
 * fix doesn't touch it. */
char buf8[8];
/*@ assigns \nothing; ensures P_block_length: \block_length((void *)buf8) == 8; */
void block_length_t(void) { }
/*@ assigns \nothing; ensures N_block_length: \block_length((void *)buf8) != 8; */
void block_length_f(void) { }

/* Consequence: WP proves an out-of-bounds read safe (the -wp-rte memory
 * access goal). q is really p + 1, so q[-3] is p[-2], before the buffer;
 * WP thinks q is p + 4, so it sees p[1], inside it. */
/*@ requires \valid_read((const char *)p + (0 .. 3));
    assigns \nothing; */
char oob_read(const void *p)
{
	const char *q = p + 1;
	return q[-3];
}

#ifdef RUN
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
int main(void)
{
	char b[16];
	void *p = b + 4;
	/* Which member of each pair is true (GNU C semantics). */
	assert((char *)code_add_t(p) == (char *)p + 1);
	assert((char *)code_sub_t(p) == (char *)p - 1);
	assert(code_diff_t(b) == 8);
	assert(logic_add_t(p) == p + 1);
	assert(logic_sub_t(p) == p - 1);
	assert((void *)(b + 8) - (void *)b == 8);
	assert(sizeof(buf8) == 8);
	fprintf(stderr, "P_* claims hold; N_* claims are false\n");
	/* oob_read on a 4-byte buffer that meets its precondition:
	 * ASan reports a heap-buffer-overflow read 2 bytes before it. */
	char *four = calloc(4, 1);
	printf("oob_read: %d\n", oob_read(four));
	free(four);
	return 0;
}
#endif
