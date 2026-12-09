/* WP's "framed" hypothesis at function entry: is it true of integers?
   P_x is true in the -DRUN demo (gcc -O0, x86-64), N_x is its negation. */
#include <stdint.h>

/*@ requires \valid(gp);
    assigns \nothing; */
int h(uintptr_t *gp, int x)
{
	int *px = &x;
	//@ check P_maybe_equal: *gp == (uintptr_t)px || *gp != (uintptr_t)px;
	//@ check N_never_equal: *gp != (uintptr_t)px;
	return *gp == (uintptr_t)px;
}

#ifdef RUN
#include <stdio.h>
uintptr_t g;
__attribute__((noinline)) int k(uintptr_t *gp, int y) { int *py = &y; *gp = (uintptr_t)py; return 0; }
int main(void)
{
	k(&g, 0);
	printf("h sees its own &x already in *gp: %d\n", h(&g, 0));
	return 0;
}
#endif
