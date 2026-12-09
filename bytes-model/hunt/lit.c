/* String literal contents. P_x is true; N_x is its negation. */
/*@ assigns \nothing; */
void lit(void)
{
	const char *t = "abc";
	//@ check P_t0: t[0] == 'a';
	//@ check N_t0: t[0] != 'a';
	//@ check P_t1: t[1] == 'b';
	//@ check N_t1: t[1] != 'b';
	//@ check P_t2: t[2] == 'c';
	//@ check N_t2: t[2] != 'c';
	//@ check P_t3: t[3] == 0;
	//@ check N_t3: t[3] != 0;
}

/*@ assigns \nothing; */
void lit_ptr(void)
{
	const char *t = "abc";
	const char *u = t + 1;
	//@ check P_u0: u[0] == 'b';
	//@ check N_u0: u[0] != 'b';
}
