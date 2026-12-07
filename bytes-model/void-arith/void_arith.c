/* run.config
   STDOPT:+"-machdep gcc_x86_64"
   STDOPT:+"-machdep gcc_x86_64 -wp-model typed"
*/
/* run.config_qualif
   STDOPT:+"-machdep gcc_x86_64"
   STDOPT:+"-machdep gcc_x86_64 -wp-model typed"
*/

/* GNU C arithmetic on void * steps by 1 byte (machdep: sizeof_void = 1).
   Each "ok_" check is true and each "ko_" check is false. */

/*@ requires \valid(b + (0 .. 15));
    assigns \nothing; */
void code(char *b)
{
  void *p = b + 4;
  void *q = b + 12;
  void *r = p + 1;
  void *s = p - 1;
  long d = q - p;
  //@ check ok_add: (char *)r == b + 5;
  //@ check ko_add: (char *)r == b + 8;
  //@ check ok_sub: (char *)s == b + 3;
  //@ check ko_sub: (char *)s == b;
  //@ check ok_diff: d == 8;
  //@ check ko_diff: d == 2;
}

/*@ requires \valid(b + (0 .. 15));
    assigns \nothing; */
void logic(char *b)
{
  void *p = b + 4;
  void *q = b + 12;
  //@ check ok_add: (char *)(p + 1) == b + 5;
  //@ check ko_add: (char *)(p + 1) == b + 8;
  //@ check ok_sub: (char *)(p - 1) == b + 3;
  //@ check ko_sub: (char *)(p - 1) == b;
  //@ check ok_diff: q - p == 8;
  //@ check ko_diff: q - p == 2;
}

/* GNU C also steps function pointers by 1 byte (sizeof of a function
   type is 1). */
typedef void fn(void);

/*@ assigns \nothing; */
void code_fun(fn *f)
{
  fn *g = f + 1;
  fn *h = f - 1;
  fn *k = (fn *)((char *)f + 3);
  long d = k - f;
  //@ check ok_add: (char *)g == (char *)f + 1;
  //@ check ko_add: (char *)g == (char *)f + 8;
  //@ check ok_sub: (char *)h == (char *)f - 1;
  //@ check ko_sub: (char *)h == (char *)f - 8;
  //@ check ok_diff: d == 3;
  //@ check ko_diff: d == 0;
}

/*@ assigns \nothing; */
void logic_fun(fn *f)
{
  //@ check ok_add: (char *)(f + 1) == (char *)f + 1;
  //@ check ko_add: (char *)(f + 1) == (char *)f + 8;
  //@ check ok_sub: (char *)(f - 1) == (char *)f - 1;
  //@ check ko_sub: (char *)(f - 1) == (char *)f - 8;
  //@ check ok_diff: (fn *)((char *)f + 3) - f == 3;
  //@ check ko_diff: (fn *)((char *)f + 3) - f == 0;
}

/* \block_length of a void * counts bytes. A variable, so CIL can't
   simplify the cast away. */
char buf8[8];

/*@ assigns \nothing; */
void blen(void)
{
  void *vp = buf8;
  //@ check ok_blen: \block_length(vp) == 8;
  //@ check ko_blen: \block_length(vp) == 32;
}

/* A function's real size is unknown (an x86 "ret" is 1 byte), so a
   claim that it's at least 8 bytes mustn't be proved. */
void g(void) {}

/*@ assigns \nothing; */
void blen_fun(void)
{
  char *c = (char *)g;
  //@ check ko_blen_fun: \block_length(c) >= 8;
}

/*@ assigns \nothing; */
void cast_fun(fn *f)
{
  void *v = (void *)f;
  char *c = (char *)v;
  //@ check ok_cast: c == (char *)f;
}
