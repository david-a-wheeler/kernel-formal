/* Exercise the WP paths that call Ctypes.object_of on a function type
 * other than pointer arithmetic: pointer casts in code and logic, and
 * function globals. Every check here is true under GCC and Clang. */
typedef void fn(void);
typedef int fn2(int);
void g(void) {}
int h(int x) { return x; }
fn *const gp = g;

/*@ assigns \nothing; ensures \result == (void *)f; */
void *to_void(fn *f) { return (void *)f; }

/*@ assigns \nothing; ensures \result == (fn *)p; */
fn *from_void(void *p) { return (fn *)p; }

/*@ assigns \nothing; ensures \result == (char *)f; */
char *to_char(fn *f) { return (char *)f; }

/*@ assigns \nothing; ensures \result == (fn2 *)f; */
fn2 *to_fn2(fn *f) { return (fn2 *)f; }

/*@ assigns \nothing; ensures (fn *)\result == f; */
fn2 *round_trip(fn *f) { return (fn2 *)(void *)f; }

/*@ assigns \nothing; ensures \result == g; */
fn *global_g(void) { return gp; }

/*@ assigns \nothing; ensures \result == 1; */
int same(void) { return (void *)g == (void *)gp; }

/*@ assigns \nothing;
    ensures (char *)\result == (char *)f + 3;
    ensures (void *)\result == (void *)((char *)f + 3); */
fn *via_char(fn *f) { return (fn *)((char *)f + 3); }

/* How many bytes the model allocates for a function. Its real size is
 * unknown (an x86 "ret" is 1 byte), so only blen_one is safe. */
/*@ assigns \nothing; ensures blen_one: \block_length((char *)g) >= 1; */
void blen_g1(void) { (void)(char *)g; }
/*@ assigns \nothing; ensures blen_eight: \block_length((char *)g) >= 8; */
void blen_g8(void) { (void)(char *)g; }
