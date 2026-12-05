/*
 * ihex_validate_fw() and the functions it calls, from the Linux kernel's
 * include/linux/ihex.h (7.3.7), copied unmodified, with ACSL
 * specifications of what they're *meant* to do. GregKH says this code
 * has a bug; the goal is to see whether proving it finds the bug.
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

/* From include/linux/ihex.h, unmodified: */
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
  // The same, for the record at byte offset o of d.
  logic integer blen(u8 *d, integer o) =
    rec_len((struct ihex_binrec *)(d + o));
  // x rounded up to a multiple of 4 (x >= 0).
  logic integer align4(integer x) = ((x + 3) / 4) * 4;
  // Records are 4-byte aligned: the next one starts here.
  logic integer next_off(u8 *d, integer o) = o + align4(6 + blen(d, o));

  // There's a chain of complete records from offset 0 to a record at
  // offset o: each earlier record's header *and data* fit in size bytes.
  inductive reach(u8 *d, integer size, integer o) {
    case start: \forall u8 *d, integer size; reach(d, size, 0);
    case step: \forall u8 *d, integer size, o;
      reach(d, size, o) && 0 <= o && o + 6 + blen(d, o) <= size ==>
      reach(d, size, next_off(d, o));
  }
*/

/* The size of a record: its 6-byte header plus its data. */
/*@ requires \valid_read(p);
    assigns \nothing;
    ensures \result == sizeof(struct ihex_binrec) + rec_len(p); */
static inline uint16_t ihex_binrec_size(const struct ihex_binrec *p)
{
	return be16_to_cpu(p->len) + sizeof(*p);
}

/* Find the next record, taking into account the 4-byte alignment */
/*@ requires \valid_read(rec);
    assigns \nothing;
    ensures (u8 *)\result ==
      (u8 *)rec + align4(sizeof(struct ihex_binrec) + rec_len(rec)); */
static inline const struct ihex_binrec *
__ihex_next_binrec(const struct ihex_binrec *rec)
{
	const void *p = rec;

	return p + ALIGN(ihex_binrec_size(rec), 4);
}

/* Validate: return 0 only if the image is a chain of complete records
 * ending with a zero-length record exactly at the end. Must not read
 * outside the image, and must terminate, for *any* image. */
/*@ requires \valid_read(fw);
    requires \valid_read(fw->data + (0 .. fw->size - 1));
    assigns \nothing;
    ensures \result == 0 || \result == -EINVAL;
    ensures \result == 0 ==>
      \exists integer o; reach(fw->data, fw->size, o) &&
        o + 6 == fw->size && blen(fw->data, o) == 0; */
static inline int ihex_validate_fw(const struct firmware *fw)
{
	const struct ihex_binrec *end, *rec;

	rec = (const void *)fw->data;
	end = (const void *)&fw->data[fw->size - sizeof(*end)];

	for (; rec <= end; rec = __ihex_next_binrec(rec)) {
		/* Zero length marks end of records */
		if (rec == end && !be16_to_cpu(rec->len))
			return 0;
	}
	return -EINVAL;
}

/* Give WP a non-static entry point. */
int kf_validate(const struct firmware *fw) { return ihex_validate_fw(fw); }
