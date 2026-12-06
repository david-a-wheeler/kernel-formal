/*
 * The ihex record functions from include/linux/ihex.h as *fixed* in Greg
 * Kroah-Hartman's usb-next tree (commit a874e67c09c4f, "ihex: Fix 16 bit
 * truncation in ihex_binrec_size()"), copied unmodified, with ACSL
 * specifications of what they're meant to do. (proofs/ihex/ has the
 * original 7.3.7 code, where proving found the truncation bug.)
 *
 * The intended specification comes from the header's own comments and
 * from how all nine in-tree callers use these functions:
 *   - ihex_validate_fw(): "Check that ihex_next_binrec() won't take us off
 *     the end of the image", and request_ihex_firmware(): "validate it so
 *     that we can trust we won't run off the end while reading records".
 *   - Every caller walks records the same way: start at fw->data, use the
 *     record (its addr, len, and data[0 .. len-1]), then call
 *     ihex_next_binrec(), which reads the next record's header and
 *     returns NULL if its len is 0.
 * So validation must accept only images where that walk stays inside the
 * image, and validation itself must be safe and terminate on any image.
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

  // Proof aid: swapping the bytes of a 16-bit value gives a 16-bit
  // value. (Stated about values, not memory: in WP's model, a lemma
  // about memory can't assume memory holds bytes.)
  lemma swab16_range: \forall integer x; 0 <= x <= 65535 ==>
    0 <= swab16(x) <= 65535;

  // Proof aid: the kernel's ALIGN(x, 4) mask is rounding up to a multiple
  // of 4. (x is a record size, 6 + len, so at most 65541.)
  // (ALIGN on a uint32_t masks with ~(uint32_t)3, i.e., 0xFFFFFFFC.)
  lemma align_mask: \forall integer x; 0 <= x <= 65541 ==>
    ((x + 3) & 0xFFFFFFFC) == align4(x);

  // What ihex_validate_fw() checks: a chain of complete records (header
  // *and* data inside the n-byte image) from offset 0 to offset o.
  inductive reach(u8 *d, integer n, integer o) {
    case start: \forall u8 *d, integer n; reach(d, n, 0);
    case step: \forall u8 *d, integer n, o;
      reach(d, n, o) && 0 <= o && o + 6 + blen(d, o) <= n ==>
      reach(d, n, next_off(d, o));
  }

  // What callers do: visit the record at 0, then each next record until
  // ihex_next_binrec() finds one whose len is 0.
  inductive walk(u8 *d, integer n, integer o) {
    case first: \forall u8 *d, integer n; walk(d, n, 0);
    case next: \forall u8 *d, integer n, o;
      walk(d, n, o) && blen(d, next_off(d, o)) != 0 ==>
      walk(d, n, next_off(d, o));
  }
  // The callers' walk stays inside the image: every visited record is
  // complete, and the next header that ihex_next_binrec() reads is too.
  predicate walk_safe(u8 *d, integer n) =
    \forall integer o; walk(d, n, o) ==>
      o + 6 + blen(d, o) <= n && next_off(d, o) + 6 <= n;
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
 * for *any* image, terminate without reading outside it, and return 0
 * only if the callers' walk is safe. */
/* We require a non-empty image: the firmware loader is responsible for
 * that (kernel_read_file() rejects empty files; a pending loader patch,
 * "firmware_loader: Reject 0-size firmware in batched requests", closes
 * the one path syzbot found). Images of 1 to 5 bytes are allowed, since
 * nothing prevents them. */
/*@ requires \valid_read(fw);
    requires nonempty: fw->size > 0;
    requires \valid_read(fw->data + (0 .. fw->size - 1));
    assigns \nothing;
    ensures result: \result == 0 || \result == -EINVAL;
    ensures checks: \result == 0 ==>
      \exists integer o; reach(fw->data, fw->size, o) &&
        o + 6 == fw->size && blen(fw->data, o) == 0;
    ensures callers_safe: \result == 0 ==>
      walk_safe(fw->data, fw->size); */
static inline int ihex_validate_fw(const struct firmware *fw)
{
	const struct ihex_binrec *end, *rec;

	rec = (const void *)fw->data;
	end = (const void *)&fw->data[fw->size - sizeof(*end)];

	/*@ loop invariant same_block:
	      \base_addr((u8 *)rec) == \base_addr(fw->data);
	    loop invariant at_or_after_start: (u8 *)rec - fw->data >= 0;
	    loop invariant chain:
	      (u8 *)rec - fw->data <= fw->size - 6 ==>
	        reach(fw->data, fw->size, (u8 *)rec - fw->data);
	    loop assigns rec;
	    loop variant (u8 *)end - (u8 *)rec; */
	for (; rec <= end; rec = __ihex_next_binrec(rec)) {
		/* Zero length marks end of records */
		if (rec == end && !be16_to_cpu(rec->len))
			return 0;
	}
	return -EINVAL;
}

/* Give WP non-static entry points. */
int kf_validate(const struct firmware *fw) { return ihex_validate_fw(fw); }
const struct ihex_binrec *kf_next(const struct ihex_binrec *r)
{ return ihex_next_binrec(r); }
