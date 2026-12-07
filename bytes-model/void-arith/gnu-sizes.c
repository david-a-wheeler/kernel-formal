/* What GCC and Clang do with GNU void * and function pointer arithmetic.
 * Both print: fn: 1 void: 1 sizeof(fn)=1 sizeof(void)=1 fn diff=3
 * gcc -w gnu-sizes.c && ./a.out; clang -w gnu-sizes.c && ./a.out */
#include <stdio.h>
typedef void fn(void);
void h(void) {}
int main(void) { fn *f = h; void *v = (void *)16; fn *g = f + 3;
  printf("fn: %td void: %td sizeof(fn)=%zu sizeof(void)=%zu fn diff=%td\n",
    (char *)(f + 1) - (char *)f, (char *)(v + 1) - (char *)v, sizeof(fn), sizeof(void), g - f); return 0; }
