/* Bytes model float codec: are its axioms consistent?
   Every check here is false (1.0f is 0x3f800000), so none may be proved. */

/*@ requires \valid(p);
    assigns *p; */
void store_float(float *p)
{
	*p = 1.0f;
	//@ check ko_bits_f32: *(unsigned *)p == 5;
}

/*@ requires \valid(p);
    assigns *p; */
void store_double(double *p)
{
	*p = 1.0;
	//@ check ko_bits_f64: *(unsigned long *)p == 5;
}

/*@ requires \valid(p) && *(unsigned *)p == 0x3f800000;
    assigns \nothing; */
void load_float(float *p)
{
	float f = *p;
	//@ check ko_load_f32: f == 2.0;
}
