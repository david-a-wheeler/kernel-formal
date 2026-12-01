/*@ requires 0 <= hi < 16 && 0 <= lo < 16;
    ensures \result == hi * 16 + lo;
    assigns \nothing;
*/
int pack(int hi, int lo) { return (hi << 4) | lo; }
