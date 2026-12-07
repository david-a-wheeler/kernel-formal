# Submitting our Frama-C proposals

This is what I recommend we submit to Frama-C, where, in what order,
and exactly what you (David) do. The proposals themselves are in
`frama-c-issue-*.md`; their first line (an HTML comment) isn't part of
what you post.

## Your to-do list

Status on 2026-12-07: your account on `git.frama-c.com` is pending
approval; the issue 3 merge request branch is ready; nothing is filed.

1. Wait for the approval e-mail for your `git.frama-c.com` account
   (you created it with "Sign in with GitHub").
2. Add credentials for pushing: at <https://git.frama-c.com>, avatar,
   Edit profile, SSH Keys, and paste a public key from this VM (e.g.,
   `~/.ssh/id_ed25519.pub`; make one with `ssh-keygen -t ed25519` if
   you have none). Check it from your own terminal (not Claude's
   sandbox): `ssh -T git@git.frama-c.com` should say "Welcome to
   GitLab".
3. Ask Claude to check whether Frama-C's `master` has moved since
   438c6df4c2. If it has, Claude rebases the branch and reruns the
   tests (about 20 minutes). To let Claude see the new `master`, run
   this in your own terminal first:
   `git -C ~/projects/kernel-formal/.tmp/frama-c-master fetch origin master:master`
4. Do issue 3: the steps under "Issue 3" below (search for duplicates,
   file the issue, fork, push, open the merge request).
5. Ask Claude to recheck issue 2 on 34.0~beta, then file it (see
   "Issues 2 and 1").
6. Issue 1: file it with `frama-c-issue-1-recipe.md` attached (see
   "Issues 2 and 1"). It links to our realization in this (public)
   repository.
   Optionally, first have Claude carry out the recipe on `master`, to
   test the recipe and update its "What differs on `master`" part.
7. Watch the issues and the merge request for replies, and bring them
   to Claude.
8. Optional, any time: use the issue 3 fix locally until a Frama-C
   release has it (see "Future work: use the issue 3 fix locally").

If `.tmp/frama-c-master` is ever lost (`.tmp/` isn't in git), recreate
the branch from the saved patch, in your own terminal:

```sh
cd ~/projects/kernel-formal
git clone --single-branch --branch master https://git.frama-c.com/pub/frama-c.git .tmp/frama-c-master
cd .tmp/frama-c-master
git checkout -b fix/wp-void-fun-size
git am -k ../../bytes-model/void-arith/frama-c-master.patch
```

(`-k` keeps the `[wp]` prefix in the commit subject. `git am` warns
about trailing whitespace in the oracles; that's normal for Frama-C's
oracles.) Then have Claude rerun the tests before you push.

## Where

Frama-C takes bug reports as issues and changes as merge requests on
its GitLab, not GitHub (`Frama-C/Frama-C-snapshot` there is an old
archive). See `CONTRIBUTING.md` in the Frama-C source.

- Issues: <https://git.frama-c.com/pub/frama-c/-/issues/new>
- Merge requests: fork <https://git.frama-c.com/pub/frama-c>, push a
  branch named `fix/short-description`, and open a merge request with
  target `pub/frama-c` branch `master`.
- Account: `git.frama-c.com` is Frama-C's own GitLab server, not
  gitlab.com, so a gitlab.com account doesn't help. Its sign-in page
  (<https://git.frama-c.com/users/sign_in>) offers only "Sign in with
  GitHub", with no registration form; signing in that way the first
  time creates your account there. `CONTRIBUTING.md` says to e-mail
  them if you don't have a GitHub account. New accounts need an
  administrator's approval: David's was pending as of 2026-12-07.
- Anyone can clone it anonymously
  (`git clone https://git.frama-c.com/pub/frama-c.git`), but the web
  pages for commits and files redirect to a notice that they're closed
  to block crawlers. Claude's sandbox can't clone (its proxy refuses
  the POST requests git needs), so you clone and fetch outside the
  sandbox.
- Questions (not bugs) go to the frama-c-discuss mailing list. We don't
  need it.

## Order

1. Issue 3 (`void *` and function sizes): a soundness bug with a small,
   tested fix. It's the most useful and the easiest to accept, and it
   shows them we test carefully before they see the bigger requests.
2. Issue 2 (`Admitted` counted as proved): a small bug report with no
   patch.
3. Issue 1 (Rocq realizations): a report of stale, unbuildable files,
   with a text recipe for the fix instead of code. A large change, so
   `CONTRIBUTING.md` asks us to discuss it in an issue first anyway.

## Issue 3: the issue, then a merge request

The merge request is ready: branch `fix/wp-void-fun-size` in
`.tmp/frama-c-master`, one commit on `master` 438c6df4c2 (2026-12-04),
also saved as `bytes-model/void-arith/frama-c-master.patch`. It has:

- `plugins/wp/src/ctypes.ml`: the 5-line fix;
- `plugins/wp/tests/wp_bytes/void_arith.c`: the regression test;
- `plugins/wp/tests/wp_bytes/oracle/void_arith.{0,1}.res.oracle`: its
  default-configuration oracles, generated on `master`;
- `plugins/wp/Changelog`: `-* WP [2026-12-07] Fixed size of void and
  functions on gcc machdeps` (`-*` means a user-visible bug fix).

On `master`, with and without the fix, `make default-tests` and `dune
runtest tests` give the same results, WP's tests on `gcc_x86_64` differ
only in the dropped "void object" warning, and the new test passes with
the fix and fails without it. It has no `qualif` oracles: those need
Frama-C's `wp-cache` repository and its provers.

What you do (to-do item 4), all in your own terminal or browser:

1. Search the issues for duplicates (e.g., "void object", "void *",
   "Bytes"), and decide whether to keep the AI disclosure and the
   trivial claim under "Context" (see "CLA" below).
2. File the issue at <https://git.frama-c.com/pub/frama-c/-/issues/new>:
   - Title: the `#` line of `frama-c-issue-3-bytes-void-arith.md`.
   - Body: everything after the title.
   - Attach `bytes-model/void-arith/frama-c-master.patch` and
     `bytes-model/void-arith/frama-c-33.0.patch`.
   - Note its number (N below).
   - Don't attach the rest of `bytes-model/`. The issue describes the
     differential and caller audit; if they ask, we can send the
     scripts.
3. Fork: <https://git.frama-c.com/pub/frama-c/-/forks/new>, into your
   own namespace.
4. Push the branch to your fork. Pushing needs credentials: an SSH key
   in your GitLab profile, or a personal access token with
   `write_repository` as the password over HTTPS.

   ```sh
   cd ~/projects/kernel-formal/.tmp/frama-c-master
   git log --stat -1 fix/wp-void-fun-size   # review it first
   git remote add fork git@git.frama-c.com:YOURNAME/frama-c.git
   git push fork fix/wp-void-fun-size
   ```
5. Open the merge request: source `YOURNAME/frama-c` branch
   `fix/wp-void-fun-size`, target `pub/frama-c` branch `master`. Check
   "Allow commits from members who can merge to the target branch", so
   they can add the `qualif` oracles themselves.
   - Title: `[wp] give void and function types the machdep's size`
   - Description:

     ```
     Fixes #N. On gcc machdeps, WP steps a void * by 4 bytes and a
     function pointer by 8, so it proves false goals; the issue has the
     details and the evidence.

     Tested on master (438c6df4c2): make default-tests and dune runtest
     tests give the same results with and without the fix, and the new
     wp_bytes/void_arith.c passes with it and fails without it. I
     couldn't generate qualif oracles, since they need your wp-cache.
     ```

If they'd rather apply the fix themselves, the MR costs them nothing;
they can close it. If `master` moves before you push, tell Claude, who
can rebase the branch and rerun the tests.

## Issues 2 and 1

Issue 2: file it as is, with no attachments, after rechecking it on
34.0~beta (34 redesigned WP's Why3 drivers, so the result may differ).

Issue 1: file it as an issue (the problem first, then the fix), with
the text recipe `frama-c-issue-1-recipe.md` attached and no code. The
recipe describes every change in enough detail for a developer or an
AI system to carry it out, so Frama-C doesn't need our files. The
issue links to our complete LGPL-2.1 copy in this repository.

## CLA

`CONTRIBUTING.md` asks for a signed CLA (`CLA.pdf`, sent to
`cla AT frama-c DOT com`) for a first non-trivial contribution, and
`TCA.md` defines trivial:

- Issue 3's fix is a bug fix under 10 lines. `TCA.md` calls that
  "probably trivial" unless the code is creative or it "comprises a
  creative comment". I think a one-line factual comment isn't creative;
  the issue says so and offers to sign if they disagree. Dropping the
  comment would make the claim stronger, but the comment helps the
  reviewer, so I'd keep it.
- Issue 1's realizations aren't trivial, so contributing them would
  need a CLA. See "Avoiding a CLA".
- Issue 2 is a bug report with no code, so it doesn't involve the CLA.
- If you sign, decide whether you sign for yourself or for your employer
  (the CLA's "Entity" covers contributions made as part of your job).
- AI provenance: Claude wrote most of the patch, test, and proofs. The
  CLA assumes you own the copyright in what you submit, and the
  copyright status of AI-generated material is unsettled. Issues 1 and
  3 disclose this, and the commit has a `Co-Authored-By` trailer. Keep
  or remove these as you see fit, but I recommend disclosing.

## Avoiding a CLA

David wants to avoid signing a CLA, since that means asking his
employer's lawyers. This is my reading, not legal advice:

- Issue 3: if Frama-C accepts it as trivial, no CLA. If they don't, the
  fallback is to withdraw the merge request and let them write their
  own fix from the issue's description (5 lines; they'd likely do it
  their own way anyway).
- Issue 2: no code, no CLA.
- Issue 1: the CLA covers what you "Submit" to them, including through
  their issue tracker, unless you mark it "Not a Contribution". So
  don't attach or paste the realizations. Instead:
  - Publish them ourselves. They're modified versions of Frama-C's
    files, which are LGPL-2.1 (each file's header says so), and the
    LGPL lets us distribute modified versions under the LGPL. They
    already work outside Frama-C: users enable them with
    `-wp-why3-extra-config`.
  - File issue 1 as a report: the shipped realizations are stale and
    don't build, and here's where to find working ones under the
    LGPL-2.1. If Frama-C wants them in their tree, they'd decide how,
    e.g., by asking for a CLA then, or by doing the work themselves.
  - Give them a text recipe instead of code
    (`frama-c-issue-1-recipe.md`): what to delete, rename, run, and
    prove, with the key step of each hand proof. The issue 1 draft now
    does this. Writing down facts and methods is far from handing over
    code, but whether a detailed recipe counts as a "Contribution" is
    a question for them (or your lawyers), not me.
  - The issue links to the published copy in this (public) repository.
    Each modified file carries a change notice, as LGPL-2.1 §2(b)
    requires.
- Ask your employer whether you need approval to publish LGPL code at
  all. Many employers have a quicker process for that than for a CLA.

## Future work: use the issue 3 fix locally

Not done yet; this records the plan, why, and hints.

**Why.** The fix can't be in a Frama-C release before 35.0, since it
targets `master` (35~dev), and that may be a long time away. Until then,
any proof of code that does `void *` or function pointer arithmetic
(much of the kernel, including the original `include/linux/ihex.h`) can
prove false goals on gcc machdeps. Today our proofs avoid it with copies
that use `char *`, and they run the *stock* Frama-C 33.0 in the opam
switch; the patched build in `.tmp/frama-c-33.0` was only used to test
the fix. Frama-C is LGPL-2.1, so running a locally patched copy is fine.
On 33.0 the patch gave identical results on Frama-C's own tests and on
all our proofs, apart from the intended fixes (see the issue 3 draft's
"Testing").

**Plan.**

1. **Pin the switch's Frama-C to a patched source and rebuild it.**
   Only `frama-c` gets rebuilt: on 2026-12-07 nothing installed
   depended on it, and this dry run planned exactly "recompile 1
   package: frama-c 33.0 (pinned)", with no OCaml, Alt-Ergo, or Why3
   changes:

   ```sh
   opam pin add --dry-run -y frama-c.33.0 "git+file://$PWD/SRC#main"
   ```

   Hints:
   - Give the version (`frama-c.33.0`). Without it opam calls the pin
     version "0", which conflicts with the switch's invariant (it
     requires exactly `frama-c = 33.0`).
   - `git+file://` pins only committed files, so build artifacts and
     scratch files in the source tree don't matter.
   - Always run the dry run first and read the plan: installing
     ocp-indent once downgraded OCaml and Alt-Ergo (lab notebook,
     "2026-12-07 about 10:00 to 11:10: 34.0~beta test suite, and an opam
     mishap").
   - To undo: `opam pin remove frama-c`, which reinstalls stock 33.0.
   - The build takes about 10 minutes.
2. **Make it reproducible.** Don't pin to `.tmp/frama-c-33.0`: `.tmp/`
   isn't in git, and a pin whose source disappears breaks later opam
   operations. Instead, have `install.sh` (its step 4 creates the
   switch) recreate the source and pin to it, e.g.:
   - `opam source frama-c.33.0 --dir=.tmp/frama-c-33.0-patched`;
   - `git init`, commit, then
     `git apply bytes-model/void-arith/frama-c-33.0.patch` (or `git am
     -k`) and commit;
   - pin to that directory as above, unless it's already pinned.
3. **Make it detectable.** `frama-c -version` still says "33.0
   (Arsenic)" after the pin, so add a check to `tools/check-tools.sh`
   that fails if the bug is present: run the issue's two-function
   reproducer (`bytes-model/void-arith/repro.c`) with `-machdep
   gcc_x86_64 -wp -wp-model Bytes`. Stock 33.0 prints "void object"
   warnings and proves `g`'s false `four` with Qed alone; patched, there
   are no warnings and `four` isn't proved. Qed alone decides this, so
   `-wp-prover none` should keep the check to a second or two (verify
   that).
4. **Record it.** Say in `README.md` (Tools) and the lab notebook that
   results from that date on use Frama-C 33.0 plus this patch, and which
   proofs depend on it (e.g., any proof of the original `void *` code).

**When to undo.** When a Frama-C release includes the fix (or an
equivalent), move to that release and drop the pin and the patch step.
If we move to another version first, e.g., 34.0, use the matching patch
(`frama-c-34.0-beta.patch`, or `frama-c-master.patch` for the code
change) and rerun the tests.
