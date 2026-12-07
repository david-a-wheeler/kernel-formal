/* With a custom machdep (odd-sizes.yaml: gcc_x86_64, but sizeof_void: 2
   and sizeof_fun: 4), Frama-C's own sizeof gives 2 and 4, so pointer
   arithmetic should step by 2 and 4 bytes. "ok_" checks are true and
   "ko_" checks false under that machdep. */
typedef void fn(void);

/*@ assigns \nothing; */
void sizes(void)
{
  unsigned long sv = sizeof(void), sf = sizeof(fn);
  //@ check ok_sizeof_void: sv == 2;
  //@ check ok_sizeof_fun: sf == 4;
}

/*@ assigns \nothing; */
void void_arith(void *p, long i)
{
  void *r = p + 1;
  void *s = p - i;
  void *q = (char *)p + 6;
  long d = q - p;
  //@ check ok_add: (char *)r == (char *)p + 2;
  //@ check ko_add: (char *)r != (char *)p + 2;
  //@ check ok_sub: (char *)s == (char *)p - 2 * i;
  //@ check ko_sub: (char *)s != (char *)p - 2 * i;
  //@ check ok_diff: d == 3;
  //@ check ko_diff: d != 3;
  //@ check ok_l_add: (char *)(p + 1) == (char *)p + 2;
  //@ check ko_l_add: (char *)(p + 1) != (char *)p + 2;
  //@ check ok_l_diff: q - p == 3;
  //@ check ko_l_diff: q - p != 3;
}

/*@ assigns \nothing; */
void fun_arith(fn *f, long i)
{
  fn *r = f + 1;
  fn *s = f - i;
  fn *q = (fn *)((char *)f + 12);
  long d = q - f;
  //@ check ok_add: (char *)r == (char *)f + 4;
  //@ check ko_add: (char *)r != (char *)f + 4;
  //@ check ok_sub: (char *)s == (char *)f - 4 * i;
  //@ check ko_sub: (char *)s != (char *)f - 4 * i;
  //@ check ok_diff: d == 3;
  //@ check ko_diff: d != 3;
  //@ check ok_l_add: (char *)(f + 1) == (char *)f + 4;
  //@ check ko_l_add: (char *)(f + 1) != (char *)f + 4;
  //@ check ok_l_diff: q - f == 3;
  //@ check ko_l_diff: q - f != 3;
}
