/* \block_length of a genuine void * (a variable, so CIL can't simplify the
   cast away). Unpatched Typed proves ko_blen (it computes 32), not ok_blen. */
char buf8[8];
/*@ assigns \nothing; */
void blen(void)
{
  void *vp = buf8;
  //@ check ok_blen: \block_length(vp) == 8;
  //@ check ko_blen: \block_length(vp) != 8;
}
