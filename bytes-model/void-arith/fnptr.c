/* Unpatched, Bytes steps a function pointer by 8 bytes, so it proves
 * "eight", not "one". GCC and Clang step it by 1 byte (gnu-sizes.c). */
typedef void fn(void);
/*@ assigns \nothing; ensures one: (char *)\result == (char *)f + 1; */
fn *f1(fn *f) { return f + 1; }
/*@ assigns \nothing; ensures eight: (char *)\result == (char *)f + 8; */
fn *f8(fn *f) { return f + 1; }
