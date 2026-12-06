/*
 * The ihex record functions from include/linux/ihex.h as fixed in Greg
 * Kroah-Hartman's usb-next tree (commit a874e67c09c4f), PLUS our proposed
 * fix: ihex_validate_fw() first rejects images of 6 bytes or less. That
 * single added check is the only change from proofs/ihex-fixed/ihex.c's
 * code; it's marked "PROPOSED FIX" below.
 *
 * The intended specification is the same as in proofs/ihex-fixed/ (see
 * its header comment): ihex_validate_fw() must terminate and stay inside
 * the image for any image, and return 0 only if callers can walk the
 * records (use each record, then call ihex_next_binrec()) without going
 * outside the image. Here the chain of records is described directly, as
 * off(d, k), the offset of the k-th record, instead of by inductive
 * predicates; that says the same thing in a form automated provers can
 * use without induction.
 */
#include <stddef.h>
#include <stdint.h>

/* Kernel definitions this code needs. */
typedef unsigned char u8;
typedef uint16_t __be16;
typedef uint32_t __be32;
#define EINVAL 22
/* include/uapi/linux/const.h and include/linux/align.h: */
#define __ALIGN_KERNEL(x, a)		__ALIGN_KERNEL_MASK(x, (__typeof__(x))(a) - 1)
#define __ALIGN_KERNEL_MASK(x, mask)	(((x) + (mask)) & ~(mask))
#define ALIGN(x, a)		__ALIGN_KERNEL((x), (a))
/* include/linux/firmware.h: */
struct firmware {
	size_t size;
	const u8 *data;

	/* firmware loader private fields */
	void *priv;
};

/*@
  // be16_to_cpu on a little-endian machine: swap the two bytes.
  logic integer swab16(integer x) = (x % 256) * 256 + x / 256;
*/
/* TRUSTED: the kernel's be16_to_cpu() byte-swaps on little-endian CPUs. */
/*@ assigns \nothing;
    ensures \result == swab16(x); */
uint16_t kf_be16_to_cpu(uint16_t x);
#define be16_to_cpu(x) kf_be16_to_cpu(x)

/* From include/linux/ihex.h (usb-next a874e67c09c4f), unmodified: */
/* Intel HEX files actually limit the length to 256 bytes, but we have
   drivers which would benefit from using separate records which are
   longer than that, so we extend to 16 bits of length */
struct ihex_binrec {
	__be32 addr;
	__be16 len;
	uint8_t data[];
} __attribute__((packed));

/*@
  // The data length of the record at p (header field len, big-endian).
  logic integer rec_len(struct ihex_binrec *p) = swab16(p->len);
  // The same, for the record at byte offset o of image d.
  logic integer blen(u8 *d, integer o) =
    rec_len((struct ihex_binrec *)(d + o));
  // x rounded up to a multiple of 4.
  logic integer align4(integer x) = ((x + 3) / 4) * 4;
  // Records are 4-byte aligned; the next one starts here.
  logic integer next_off(u8 *d, integer o) = o + align4(6 + blen(d, o));

  // The offset of the k-th record (the first is at 0).
  logic integer off(u8 *d, integer k) =
    k <= 0 ? 0 : next_off(d, off(d, k - 1));

  // The record at offset o is complete: header and data inside n bytes.
  predicate complete(u8 *d, integer n, integer o) =
    0 <= o && o + 6 + blen(d, o) <= n;

  // Proof aid: swapping the bytes of a 16-bit value gives a 16-bit
  // value. (Stated about values, not memory: in WP's model, a lemma
  // about memory can't assume memory holds bytes.)
  lemma swab16_range: \forall integer x; 0 <= x <= 65535 ==>
    0 <= swab16(x) <= 65535;

  // Proof aid: the kernel's ALIGN(x, 4) mask is rounding up to a multiple
  // of 4. (x is a record size, 6 + len, so at most 65541; ALIGN on a
  // uint32_t masks with ~(uint32_t)3, i.e., 0xFFFFFFFC.)
  lemma align_mask: \forall integer x; 0 <= x <= 65541 ==>
    ((x + 3) & 0xFFFFFFFC) == align4(x);

  // What ihex_validate_fw() checks: records 0 .. K-1 are complete, and
  // record K is a zero-length record exactly at the end of the image.
  predicate chain_to_end(u8 *d, integer n, integer K) =
    0 <= K &&
    (\forall integer i; 0 <= i < K ==> complete(d, n, off(d, i))) &&
    off(d, K) + 6 == n && blen(d, off(d, K)) == 0;

  // Proof aid: one step along the chain.
  lemma off_succ: \forall u8 *d, integer k; 0 <= k ==>
    off(d, k + 1) == next_off(d, off(d, k));

  // What callers need. A caller visits record j (j >= 0) if records 1 .. j
  // all have nonzero length (ihex_next_binrec() stops at the first
  // zero-length one after record 0). For each visited record, the record
  // must be complete and the next header (read by ihex_next_binrec()) must
  // be inside the image.
  predicate walk_safe(u8 *d, integer n) =
    \forall integer j; 0 <= j ==>
      (\forall integer i; 1 <= i <= j ==> blen(d, off(d, i)) != 0) ==>
      complete(d, n, off(d, j)) && off(d, j + 1) + 6 <= n;
*/

/* The size of a record: its 6-byte header plus its data. */
/*@ requires \valid_read(p);
    assigns \nothing;
    ensures len16: 0 <= rec_len(p) <= 65535;
    ensures \result == sizeof(struct ihex_binrec) + rec_len(p); */
static inline uint32_t ihex_binrec_size(const struct ihex_binrec *p)
{
	return be16_to_cpu(p->len) + sizeof(*p);
}

/* Find the next record, taking into account the 4-byte alignment */
/*@ requires \valid_read(rec);
    assigns \nothing;
    ensures len16: 0 <= rec_len(rec) <= 65535;
    ensures (u8 *)\result ==
      (u8 *)rec + align4(sizeof(struct ihex_binrec) + rec_len(rec)); */
static inline const struct ihex_binrec *
__ihex_next_binrec(const struct ihex_binrec *rec)
{
	const void *p = rec;

	return p + ALIGN(ihex_binrec_size(rec), 4);
}

/* The next record, or NULL if it's the zero-length end marker. The
 * caller must know the next header is inside the image (that's what
 * validation is for). */
/*@ requires \valid_read(rec);
    requires \valid_read((struct ihex_binrec *)((u8 *)rec +
               align4(sizeof(struct ihex_binrec) + rec_len(rec))));
    assigns \nothing;
    behavior more:
      assumes rec_len((struct ihex_binrec *)((u8 *)rec +
                align4(sizeof(struct ihex_binrec) + rec_len(rec)))) != 0;
      ensures (u8 *)\result ==
        (u8 *)rec + align4(sizeof(struct ihex_binrec) + rec_len(rec));
    behavior done:
      assumes rec_len((struct ihex_binrec *)((u8 *)rec +
                align4(sizeof(struct ihex_binrec) + rec_len(rec)))) == 0;
      ensures \result == NULL;
    complete behaviors;
    disjoint behaviors; */
static inline const struct ihex_binrec *
ihex_next_binrec(const struct ihex_binrec *rec)
{
	rec = __ihex_next_binrec(rec);

	return be16_to_cpu(rec->len) ? rec : NULL;
}

/* Check that ihex_next_binrec() won't take us off the end of the image:
 * for *any* image (even empty with NULL data), terminate without reading
 * outside it, and return 0 only if the callers' walk is safe. */
/*@ requires \valid_read(fw);
    requires \valid_read(fw->data + (0 .. fw->size - 1));
    assigns \nothing;
    ensures result: \result == 0 || \result == -EINVAL;
    ensures checks: \result == 0 ==>
      \exists integer K; chain_to_end(fw->data, fw->size, K);
    ensures callers_safe: \result == 0 ==>
      walk_safe(fw->data, fw->size); */
static inline int ihex_validate_fw(const struct firmware *fw)
{
	const struct ihex_binrec *end, *rec;

	/* PROPOSED FIX: */
	if (fw->size <= sizeof(*end))
		return -EINVAL;

	rec = (const void *)fw->data;
	end = (const void *)&fw->data[fw->size - sizeof(*end)];

	/*@ ghost unsigned long k = 0; */
	/*@ loop invariant same_block:
	      \base_addr((u8 *)rec) == \base_addr(fw->data);
	    loop invariant kth: (u8 *)rec == fw->data + off(fw->data, k);
	    loop invariant k_small: 0 <= k <= (u8 *)rec - fw->data;
	    loop invariant increasing: \forall integer i; 0 <= i <= k ==>
	      off(fw->data, i) <= off(fw->data, k);
	    loop invariant earlier_complete:
	      off(fw->data, k) <= fw->size - 6 ==>
	        \forall integer i; 0 <= i < k ==>
	          complete(fw->data, fw->size, off(fw->data, i));
	    loop assigns rec, k;
	    loop variant (u8 *)end - (u8 *)rec; */
	for (; rec <= end; rec = __ihex_next_binrec(rec)) {
		/* Zero length marks end of records */
		if (rec == end && !be16_to_cpu(rec->len))
			/*@ assert witness: chain_to_end(fw->data, fw->size, k); */
			return 0;
		/*@ assert k_fits: k < fw->size; */
		/*@ ghost k++; */
	}
	return -EINVAL;
}

/* Give WP non-static entry points. */
int kf_validate(const struct firmware *fw) { return ihex_validate_fw(fw); }
const struct ihex_binrec *kf_next(const struct ihex_binrec *r)
{ return ihex_next_binrec(r); }
