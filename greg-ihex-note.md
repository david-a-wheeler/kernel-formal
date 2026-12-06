Greg, here's more info about ihex_validate_fw(),
after further analysis from Claude Code using Why3.

I'm pretty sure the bug you meant was the 16-bit truncation in
ihex_binrec_size(), which you've applied to usb-next as a874e67c09c4f.
That said, I'd love confirmation from you!

Below is the Claude Code output. It identified 2 more really minor bugs
that are NOT security vulnerabilities. If you want to fix them
you could add this to ihex_validate_fw():

    if (fw->size <= sizeof(*end))
        return -EINVAL;

We considered also checking for `fw == NULL`, but all callers already
guarantee it's non-NULL: request_ihex_firmware() calls it only after
request_firmware() succeeds, and ims-pcu checks `!fw` first.

--- David A. Wheeler

================================================

Checking your fixed version found two more small problems in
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
ihex_binrec_size(), `__ihex_next_binrec()`, and ihex_next_binrec() proves,
so the truncation fix is right. What's left is in ihex_validate_fw()
itself:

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

Proposed change: one `if` statement at the start of ihex_validate_fw(),
before `end` is computed:

    --- a/include/linux/ihex.h
    +++ b/include/linux/ihex.h
    @@ static inline int ihex_validate_fw(const struct firmware *fw)
     {
     	const struct ihex_binrec *end, *rec;
     
    +	if (fw->size <= sizeof(*end))
    +		return -EINVAL;
    +
     	rec = (const void *)fw->data;
     	end = (const void *)&fw->data[fw->size - sizeof(*end)];

Why this handles both problems:

- Sizes 0 to 5 (problem 1, and syzbot's size-0 NULL-data case): it
  returns before `fw->size - sizeof(*end)` can underflow, and before
  anything dereferences `fw->data`.
- Size exactly 6 (problem 2): a valid image of 6 bytes can only be the
  lone end marker, and that's the image callers mishandle. So the
  check rejects only images that are malformed or hold no data records.
- Images of 7 bytes or more behave exactly as before.

With it, our ASan tests reject the 6-byte end marker, a 3-byte image,
and the empty NULL-data image, and still accept a normal one. Rejecting
an "empty" firmware (just the end marker) seems safe, since every
caller would mishandle it anyway; but you'd know better than I would
whether any device expects one.

With that check added, we proved (Frama-C/WP, with SMT solvers and one
Rocq proof) that for any image, even empty with NULL data,
ihex_validate_fw() terminates without reading outside the image, and
returns 0 only if the callers' walk (use each record, then call
ihex_next_binrec()) stays inside the image. That proof is only as good
as its specification and tools (WP's byte-level memory model is
experimental, and we trust be16_to_cpu() to be a byte swap), so it's
worth a look at the spec.

The code with that fix added, and its specification, is here:
https://github.com/david-a-wheeler/kernel-formal/blob/main/proofs/ihex-fixed2/ihex.c
For comparison, your usb-next version and the original are at
https://github.com/david-a-wheeler/kernel-formal/blob/main/proofs/ihex-fixed/ihex.c
https://github.com/david-a-wheeler/kernel-formal/blob/main/proofs/ihex/ihex.c
Each file has the kernel code unchanged except as noted, with the
specification in ACSL comments; the lab notebook in that repository logs
every step.

The tools have rough edges, but the AI could work around them. Two
examples from this one header:

- Frama-C rejects GNU C's `void *` arithmetic by default. Telling it the
  target is GCC (`-machdep gcc_x86_64`) fixes that.

- More interesting: ihex.h reinterprets a byte buffer as a packed struct,
  so we used WP's experimental byte-level memory model. That model has a
  soundness bug: it treats each step of `void *` arithmetic as 4 bytes
  instead of 1. For example, given `const void *p`, it "proves" that
  `p + 1` is the same address as `(const char *)p + 4`. Claude noticed because a proof goal for
  __ihex_next_binrec() had a stray factor of 4 in it. It wrote a
  four-line test that isolated the bug, then worked around it by proving
  a copy with that one `const void *p` changed to `const char *p` (the
  same meaning in GNU C), plus a script that fails if anything else
  differs. It also drafted a bug report for the Frama-C developers.

Earlier in the same experiment, it found that WP's Rocq definitions of
C's bit operations no longer built with current Rocq, and repaired them.
So immature tools aren't a blocker when the AI can diagnose the problem,
work around it, and help get it fixed upstream.
