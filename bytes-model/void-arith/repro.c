/*@ assigns \nothing; ensures one: (char *)\result == (char *)p + 1; */
void *f(void *p) { return p + 1; }
/*@ assigns \nothing; ensures four: (char *)\result == (char *)p + 4; */
void *g(void *p) { return p + 1; }
