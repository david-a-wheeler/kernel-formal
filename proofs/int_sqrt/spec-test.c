/*
 * Spec test (not a proof): run the kernel code on many inputs and check
 * the ACSL contracts in int_sqrt.h, restated in C below (by hand: compare
 * them with int_sqrt.h; unsigned __int128 stands in for ACSL's unbounded
 * integers, which is enough since y*y < 2^128). This also checks our
 * trusted __fls contract against the kernel's generic __fls.
 * (We'd rather use Frama-C's E-ACSL, but its runtime doesn't work on
 * arm64.) Run with ./spec-test.sh.
 */
#include <limits.h>
#include <stdio.h>
#include "int_sqrt.h"

typedef unsigned __int128 u128;
static long failures;
#define CHECK(clause, cond, ...) do { if (!(cond)) { failures++; \
	if (failures <= 20) { printf("VIOLATED %s: ", clause); \
	printf(__VA_ARGS__); printf("\n"); } } } while (0)

/* The kernel's generic __fls (include/asm-generic/bitops/builtin-__fls.h). */
unsigned int __fls(unsigned long word)
{
	return (sizeof(word) * 8) - 1 - __builtin_clzl(word);
}

static u128 pow2(unsigned n) { return (u128)1 << n; }

static void test_fls(unsigned long w)
{
	if (w == 0)
		return;  /* requires word != 0 */
	unsigned r = __fls(w);
	CHECK("__fls in_range", r <= 63, "w=%lu r=%u", w, r);
	CHECK("__fls highest_bit", pow2(r) <= w && w < pow2(r + 1), "w=%lu r=%u", w, r);
}

static void test(unsigned long x)
{
	test_fls(x);
	unsigned long y = int_sqrt(x);
	CHECK("int_sqrt floor_sqrt",
	      (u128)y * y <= x && x < ((u128)y + 1) * ((u128)y + 1),
	      "x=%lu y=%lu", x, y);
}

int main(void)
{
	unsigned long x, r;

	for (x = 0; x <= 1000000; x++)
		test(x);
	for (int i = 0; i < 64; i++) {
		x = 1UL << i;
		test(x - 1); test(x); test(x + 1);
	}
	for (r = 4294967295UL; r > 4294967295UL - 100000; r--) {
		x = r * r;
		test(x - 1); test(x); test(x + 1);
	}
	test(ULONG_MAX);
	x = 12345;
	for (int i = 0; i < 1000000; i++) {
		x = x * 6364136223846793005UL + 1442695040888963407UL;
		test(x);
		test(x >> (i % 64));
	}
	printf("%ld violations\n", failures);
	return failures != 0;
}
