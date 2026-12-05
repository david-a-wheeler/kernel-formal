<!-- DRAFT for David to review; not sent. Plain text, for email. -->

Subject: Re: ihex_validate_fw() challenge: found it, plus two small leftovers

Greg,

Short version: we found the bug you meant (the 16-bit truncation in
ihex_binrec_size(), which you've applied to usb-next as a874e67c09c4f),
and checking your fixed version found two more small problems in
ihex_validate_fw(). I don't think either is a security vulnerability:
both need a crafted firmware file, so whoever can trigger them can
already load arbitrary firmware into the device. They're robustness
bugs, not privilege-boundary crossings.

How we found them: Claude Code (Opus 5.5) wrote a specification of what
the ihex.h functions are meant to do, based on the header's comments and
how all nine in-tree callers use them, then tried to prove the unmodified
code meets it with Frama-C/WP. The proof of ihex_binrec_size() failed on
exactly `6 + len == (u16)(6 + len)`, which is the truncation. We didn't
look at your trees until afterward. On your fixed version everything about
ihex_binrec_size(), __ihex_next_binrec(), and ihex_next_binrec() proves,
so the truncation fix is right. What's left:

1. Images of 1 to 5 bytes. `&fw->data[fw->size - sizeof(*end)]`
   underflows. In practice `end` lands just below `fw->data`, the loop
   doesn't run, and you get -EINVAL, so the result is right; but the
   pointer arithmetic is undefined behavior. (The empty-image case,
   size 0 with data NULL, is the one syzbot reported as a NULL
   dereference; the pending "firmware_loader: Reject 0-size firmware in
   batched requests" patch handles that on the loader side.)

2. A 6-byte image that is only the zero-length end marker (6 zero bytes)
   passes validation. Every in-tree caller then uses the first record
   without checking its length and calls ihex_next_binrec() on it, which
   steps 8 bytes in and reads a header past the end of the image. ASan
   reports a 2-byte heap out-of-bounds read, 6 bytes past the end of the
   buffer. Nothing upstream of this prevents it: the firmware loader
   accepts any non-empty file, and no caller checks the size. It's the
   same threat model as the truncation fix, but a far smaller read.

A one-line fix seems to handle both, since a valid image of exactly 6
bytes can only be that lone end marker:

	if (fw->size <= sizeof(*end))
		return -EINVAL;

at the start of ihex_validate_fw(). With it, our ASan tests reject the
6-byte end marker, a 3-byte image, and the empty NULL-data image, and
still accept a normal one. Rejecting an "empty" firmware seems
safe, since every caller would mishandle it anyway; but you'd know better
than I would whether any device expects one.

I believe that after this, the callers' walk can't go out of bounds for
any image that passes validation. The argument is short (the next-record
step is deterministic, so the walk follows the same chain the validator
checked and stops before the end marker), but we haven't machine-checked
that last step yet, so take it as likely rather than proved.

The specs, proofs, and a log of every step are at
https://github.com/david-a-wheeler/kernel-formal (proofs/ihex/ for the
original code, proofs/ihex-fixed/ for yours).

Along the way we also hit a soundness bug in Frama-C's experimental
"Bytes" memory model (it treats void * arithmetic as stepping by 4
bytes), which I'll report to them.

Thanks for the challenge; it was a good test.

David
