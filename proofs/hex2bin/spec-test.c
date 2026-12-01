/*
 * Spec test (not a proof): run the kernel code on many inputs and check
 * each clause of the ACSL contracts in hex2bin.h, restated in C below
 * (by hand: compare them with hex2bin.h). This catches a wrong
 * specification cheaply, before anyone tries to prove it.
 * (We'd rather use Frama-C's E-ACSL, which checks the ACSL text itself,
 * but its runtime doesn't work on arm64.)
 * Run with ./spec-test.sh.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "hex2bin.h"

static long failures;
#define CHECK(clause, cond, ...) do { if (!(cond)) { failures++; \
	if (failures <= 20) { printf("VIOLATED %s: ", clause); \
	printf(__VA_ARGS__); printf("\n"); } } } while (0)

/* ACSL is_hex_digit and hex_value, restated. */
static int is_hex_digit(long c)
{
	return ('0' <= c && c <= '9') || ('a' <= c && c <= 'f') ||
	       ('A' <= c && c <= 'F');
}
static long hex_value(long c)
{
	return ('0' <= c && c <= '9') ? c - '0' :
	       ('a' <= c && c <= 'f') ? c - 'a' + 10 :
	       ('A' <= c && c <= 'F') ? c - 'A' + 10 : -1;
}

static void test_hex_to_bin(unsigned char ch)
{
	int r = hex_to_bin(ch);
	int cases = 0;
	if ('0' <= ch && ch <= '9') { cases++;
		CHECK("hex_to_bin decimal_digit", r == ch - '0', "ch=%d r=%d", ch, r); }
	if ('a' <= ch && ch <= 'f') { cases++;
		CHECK("hex_to_bin lowercase_hex_digit", r == ch - 'a' + 10, "ch=%d r=%d", ch, r); }
	if ('A' <= ch && ch <= 'F') { cases++;
		CHECK("hex_to_bin uppercase_hex_digit", r == ch - 'A' + 10, "ch=%d r=%d", ch, r); }
	if (!is_hex_digit(ch)) { cases++;
		CHECK("hex_to_bin not_hex_digit", r == -1, "ch=%d r=%d", ch, r); }
	CHECK("hex_to_bin complete/disjoint", cases == 1, "ch=%d cases=%d", ch, cases);
}

static void test_hex2bin(const char *src, size_t count)
{
	u8 dst[16], old[16];
	memset(dst, 0xAA, sizeof dst);   /* so partial writes are visible */
	memcpy(old, dst, sizeof dst);
	int r = hex2bin(dst, src, count);
	CHECK("hex2bin assigns", memcmp(dst + count, old + count, sizeof dst - count) == 0,
	      "wrote past dst[count-1], count=%zu", count);
	long k = -1;  /* first non-hex character, if any */
	for (size_t i = 0; i < 2 * count && k < 0; i++)
		if (!is_hex_digit((unsigned char)src[i]))
			k = (long)i;
	if (k < 0) {  /* behavior all_hex_digits */
		CHECK("hex2bin success", r == 0, "r=%d", r);
		for (size_t i = 0; i < count; i++)
			CHECK("hex2bin converted",
			      dst[i] == 16 * hex_value((unsigned char)src[2*i])
					+ hex_value((unsigned char)src[2*i + 1]),
			      "i=%zu dst=%d", i, dst[i]);
	} else {      /* behavior bad_input */
		CHECK("hex2bin failure", r == -EINVAL, "r=%d", r);
		for (long i = 0; i < k / 2; i++)
			CHECK("hex2bin partly_converted (before k)",
			      dst[i] == 16 * hex_value((unsigned char)src[2*i])
					+ hex_value((unsigned char)src[2*i + 1]),
			      "k=%ld i=%ld", k, i);
		for (size_t i = (size_t)(k / 2); i < count; i++)
			CHECK("hex2bin partly_converted (unchanged)", dst[i] == old[i],
			      "k=%ld i=%zu", k, i);
	}
}

int main(void)
{
	for (int c = 0; c < 256; c++)
		test_hex_to_bin((unsigned char)c);

	test_hex2bin("", 0);
	test_hex2bin("00", 1);
	test_hex2bin("4aF0", 2);
	test_hex2bin("0123456789abcdefABCDEF", 11);
	const char *bad[] = { "g0", "0g", "4a/0", "4a:0", "4a@0", "4aG0",
			      "4a`0", "4ag0", "4a0 ", "\xc1" "0", "0\xe1",
			      "4a4a4a\x80", "123", "4a4a4a4a4a4a4ax0" };
	for (size_t i = 0; i < sizeof bad / sizeof bad[0]; i++)
		test_hex2bin(bad[i], strlen(bad[i]) / 2);
	for (int a = 0; a < 256; a++)
		for (int b = 0; b < 256; b++) {
			char s[2] = { (char)a, (char)b };
			test_hex2bin(s, 1);
		}
	printf("%ld violations\n", failures);
	return failures != 0;
}
