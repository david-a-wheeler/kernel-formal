/*
 * Formal specifications (ACSL contracts) for two Linux kernel functions in
 * lib/hexdump.c: hex_to_bin() and hex2bin(). The code itself is copied,
 * unmodified, into hex2bin.c.
 *
 * How to read this: each function's specification is a special comment,
 * written in ACSL (the ANSI/ISO C Specification Language), placed just
 * before its declaration. Its main parts are:
 *   requires  what the caller must guarantee (preconditions);
 *   assigns   which memory the function may change (everything else is
 *             guaranteed unchanged);
 *   ensures   what the function guarantees when it returns
 *             (postconditions); \result is the return value;
 *   behavior  a named case: "assumes" says when the case applies, and its
 *             "ensures" say what happens in that case.
 * ACSL arithmetic is mathematical: an "integer" in a specification is
 * unbounded and never overflows, unlike C's int.
 *
 * Tools such as Frama-C's WP plugin can then prove that the C code always
 * meets its specification, for every possible input.
 */
#ifndef HEX2BIN_H
#define HEX2BIN_H

#include <stddef.h>

/* Kernel definitions this code needs, as the kernel defines them (Linux
 * 7.3.7; check-unmodified.sh compares EINVAL with the kernel's value). */
typedef unsigned char u8;                 /* include/asm-generic/int-ll64.h */
#define EINVAL 22               /* include/uapi/asm-generic/errno-base.h */
/* In the kernel, unlikely(x) is __builtin_expect(!!(x), 0): only a hint to
 * the compiler about which branch is common. It doesn't change the value
 * of a condition, so we define it as the condition itself. */
#define unlikely(x) (x)

/*@
  // A character is a hexadecimal digit if it's 0-9, a-f, or A-F (ASCII).
  predicate is_hex_digit(integer c) =
    ('0' <= c <= '9') || ('a' <= c <= 'f') || ('A' <= c <= 'F');

  // The value of a hexadecimal digit (0 to 15); -1 if it isn't one.
  logic integer hex_value(integer c) =
    ('0' <= c <= '9') ? c - '0' :
    ('a' <= c <= 'f') ? c - 'a' + 10 :
    ('A' <= c <= 'F') ? c - 'A' + 10 :
    -1;

  // The first n characters of src are all hex digits. (Characters are
  // compared as unsigned char; see hex2bin below.)
  predicate all_hex_digits(char *src, integer n) =
    \forall integer i; 0 <= i < n ==> is_hex_digit((unsigned char)src[i]);

  // src[k] is the first character of src that isn't a hex digit.
  predicate first_non_hex(char *src, integer k) =
    all_hex_digits(src, k) && !is_hex_digit((unsigned char)src[k]);

  // The first n bytes of dst hold the first n pairs of hex digits of src,
  // converted: e.g., "4a" becomes 16*4 + 10 = 0x4a.
  predicate converted(u8 *dst, char *src, integer n) =
    \forall integer i; 0 <= i < n ==>
      dst[i] == 16 * hex_value((unsigned char)src[2*i])
                   + hex_value((unsigned char)src[2*i + 1]);
*/

/*
 * hex_to_bin(): convert a hex digit to its value, or -1 if it isn't one.
 * (The kernel implements this without any branches, so its timing doesn't
 * depend on the data; the specification only says what it computes.)
 */
/*@
  terminates \true;     // always returns ...
  exits \false;         // ... and never exits the program
  assigns \nothing;     // no side effects

  behavior decimal_digit:
    assumes '0' <= ch <= '9';
    ensures \result == ch - '0';            // '0' -> 0, ..., '9' -> 9

  behavior lowercase_hex_digit:
    assumes 'a' <= ch <= 'f';
    ensures \result == ch - 'a' + 10;       // 'a' -> 10, ..., 'f' -> 15

  behavior uppercase_hex_digit:
    assumes 'A' <= ch <= 'F';
    ensures \result == ch - 'A' + 10;       // 'A' -> 10, ..., 'F' -> 15

  behavior not_hex_digit:
    assumes !is_hex_digit(ch);
    ensures \result == -1;

  // Every character falls in exactly one of these cases.
  complete behaviors;
  disjoint behaviors;
*/
int hex_to_bin(unsigned char ch);

/*
 * hex2bin(): convert a string of 2*count hex digits into count bytes.
 * Each pair of digits becomes one byte, most significant digit first:
 * "4a" becomes 0x4a. Returns 0 on success, or -EINVAL if any of the
 * 2*count characters isn't a hex digit.
 *
 * Characters are compared as unsigned char: that's what hex_to_bin()
 * receives, and the kernel is built with -funsigned-char anyway.
 */
/*@
  // The caller must provide 2*count readable characters and count
  // writable bytes, in memory that doesn't overlap.
  requires src_readable: \valid_read(src + (0 .. 2*count - 1));
  requires dst_writable: \valid(dst + (0 .. count - 1));
  requires no_overlap:
    \separated(dst + (0 .. count - 1), src + (0 .. 2*count - 1));

  terminates \true;
  exits \false;
  assigns dst[0 .. count - 1];  // only the output bytes may change

  behavior all_hex_digits:
    assumes all_hex_digits(src, 2*count);
    ensures success: \result == 0;
    ensures converted: converted(dst, src, count);

  behavior bad_input:
    assumes !all_hex_digits(src, 2*count);
    ensures failure: \result == -EINVAL;
    // On failure, dst may be partly written: if src[k] is the first
    // character that isn't a hex digit, the k/2 complete pairs before it
    // are converted, and the rest of dst is unchanged.
    ensures partly_converted: \forall integer k;
      0 <= k < 2*count && first_non_hex(src, k) ==>
        converted(dst, src, k/2) &&
        (\forall integer i; k/2 <= i < count ==> dst[i] == \old(dst[i]));

  complete behaviors;
  disjoint behaviors;
*/
int hex2bin(u8 *dst, const char *src, size_t count);

#endif
