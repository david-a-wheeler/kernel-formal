# Submitting our Frama-C proposals

This is what I recommend we submit to Frama-C, where, in what order,
and exactly what you (David) do. The proposals themselves are in
`frama-c-issue-*.md`; their first line (an HTML comment) isn't part of
what you post.

## Your to-do list

Status on 2026-12-09: your account on `git.frama-c.com` is pending
approval; the issue 3 merge request branch is ready; nothing is filed.
All three drafts were rechecked on 34.0~beta and `master` b0bfb5b0fe
on 2026-12-09, and describe only current problems; issue 3 now also
covers the related MR !73.

1. Wait for the approval e-mail for your `git.frama-c.com` account
   (you created it with "Sign in with GitHub").
2. Add credentials for pushing: at <https://git.frama-c.com>, avatar,
   Edit profile, SSH Keys, and paste a public key from this VM (e.g.,
   `~/.ssh/id_ed25519.pub`; make one with `ssh-keygen -t ed25519` if
   you have none). Check it from your own terminal (not Claude's
   sandbox): `ssh -T git@git.frama-c.com` should say "Welcome to
   GitLab".
3. Before filing, ask Claude to check whether Frama-C's `master` has
   moved since b0bfb5b0fe (checked 2026-12-09). To let Claude see it,
   run this in your own terminal first:
   `git -C ~/projects/kernel-formal/.tmp/frama-c-master fetch origin master:master`
4. Do issue 3: the steps under "Issue 3" below (file the issue, comment
   on !73; a merge request only if they ask).
5. File issue 2 (see "Issues 2 and 1").
6. Issue 1: file it with `frama-c-issue-1-recipe.md` attached (see
   "Issues 2 and 1"). It links to our realization in this (public)
   repository, so push `main` to GitHub first.
7. Watch the issues and the merge request for replies, and bring them
   to Claude.
8. Later: decide which of the other Bytes-model problems in
   `bytes-model/hunt/README.md` to report (the float codec axioms,
   bit-fields, and the entry frame are still in `master`); Claude can
   draft them.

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

## Issue 3: an issue (no merge request unless asked), plus a comment on !73

**What we learned on 2026-12-09.** Duplicate search (GitLab API, issues
and merge requests, terms "void object", "function pointer", "sizeof",
"object_of", "Bytes"): no issue reports this bug, but MR !73 "[wp] size
void objects as char instead of int" (opened 2026-12-04 by Harvester57,
indexed in issue #2832) fixes part of it: it maps `void` to `char`
always and doesn't touch function types. Tested on `master` b0bfb5b0fe
(see the issue's "Testing"), !73 fixes `void *` on the shipped
machdeps but leaves function pointers, function sizes, Typed's
function pointer casts, and machdeps with `sizeof_void` other than 1.
So our issue is still useful, as a superset of !73. `master` moved 20
commits since 438c6df4c2 (E-ACSL only, plus a reverted feature); none
touches WP, and our branch rebased cleanly onto b0bfb5b0fe, where the
full test runs give the same results as before.

**Why an issue rather than a merge request.** `CONTRIBUTING.md` invites
bug fixes as merge requests, asks for an issue first only for
"significant" contributions, and says you can instead give a test case
in an issue "and we will integrate it". In practice:

- Of the 130 merge requests ever opened on `pub/frama-c`, 4 show as
  merged, all from insiders; outside ones end up closed, usually after
  one comment (comments need a login, so I couldn't read them). It
  looks like the team applies fixes in its own repository and closes
  the public merge request, so a merge request mostly serves as a
  convenient patch.
- One contributor opened over 100 AI-assisted merge requests from
  2026-11-15 to 12-08; 103 are open and none merged. In #2836 they
  paused "so as not to overload the review queue" and say the team
  told them E-ACSL bandwidth is limited. A second merge request for the
  same `object_of` lines would compete with !73 and add to that queue.

So: file an issue that references !73, attach the patch, and offer a
merge request if they want one. That gives them everything a merge
request would, lets them fold our change into !73, and costs them the
least. The branch stays ready (`fix/wp-void-fun-size` in
`.tmp/frama-c-master`, one commit on b0bfb5b0fe, also saved as
`bytes-model/void-arith/frama-c-master.patch`) with: the fix in
`plugins/wp/src/ctypes.ml`; the regression test
`plugins/wp/tests/wp_bytes/void_arith.c`; its default-configuration
oracles; and a Changelog line (`-* WP [2026-12-07] Fixed size of void
and functions on gcc machdeps`; update the date if you like). The old
base is kept as branch `fix/wp-void-fun-size-438c6d`.

What you do (to-do item 4), in your own browser:

1. Decide whether to keep the AI disclosure and the trivial claim
   under "Context" (see "CLA" below). Given the recent wave of
   AI-assisted reports, I'd keep the disclosure: being upfront, and
   showing that a human reviewed it, should help.
2. File the issue at <https://git.frama-c.com/pub/frama-c/-/issues/new>:
   - Title: the `#` line of `frama-c-issue-3-bytes-void-arith.md`.
   - Body: everything after the title. GitLab turns `!73` and `#2832`
     into links.
   - Attach `bytes-model/void-arith/frama-c-master.patch`.
   - Note its number (N below).
   - Don't attach the rest of `bytes-model/`. The issue describes the
     differential test and caller audit; if they ask, we can send the
     scripts.
3. Add a short comment on !73
   (<https://git.frama-c.com/pub/frama-c/-/merge_requests/73>), so its
   author and reviewers see it:

   ```
   Function types have the same problem (object_of maps them to a
   pointer, so f + 1 steps by 8 bytes on gcc machdeps), and machdeps
   can define sizeof_void other than 1. #N has details, tests of this
   MR on master b0bfb5b0fe, and a fix that covers both by using the
   machdep's size; it could replace the one-line change here.
   ```
4. If they ask for a merge request: fork
   (<https://git.frama-c.com/pub/frama-c/-/forks/new>), push the branch
   (needs an SSH key or a token with `write_repository`), and open it
   with source `YOURNAME/frama-c` branch `fix/wp-void-fun-size`, target
   `pub/frama-c` branch `master`, title `[wp] give void and function
   types the machdep's size`, "Allow commits from members who can merge
   to the target branch" checked, and description:

   ```
   Fixes #N (and covers !73). On gcc machdeps, WP steps a void * by 4
   bytes and a function pointer by 8, so it proves false goals; the
   issue has the details and the evidence.

   Tested on master (b0bfb5b0fe): make default-tests and dune runtest
   tests give the same results with and without the fix, and the new
   wp_bytes/void_arith.c passes with it and fails without it. I
   couldn't generate qualif oracles, since they need your wp-cache.
   ```

   ```sh
   cd ~/projects/kernel-formal/.tmp/frama-c-master
   git log --stat -1 fix/wp-void-fun-size   # review it first
   git remote add fork git@git.frama-c.com:YOURNAME/frama-c.git
   git push fork fix/wp-void-fun-size
   ```

If `master` moves before you file, tell Claude, who can rebase and
rerun the tests (about 15 minutes, plus 10 for the !73 comparison).

## Issues 2 and 1

Issue 2: file it as is, with no attachments. Rechecked on 34.0~beta
(2026-12-09): same result. The cause is Why3's Coq driver, which counts
exit status 0 as valid; the issue says so and suggests they pass it on
to Why3. You could also file it with Why3
(<https://gitlab.inria.fr/why3/why3/-/issues>), but I'd let Frama-C
decide.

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

## We use the issue 3 fix locally

Since 2026-12-09 our proofs run Frama-C 34.0~beta with
`bytes-model/void-arith/frama-c-34.0-beta.patch`: `install.sh` fetches
the release tarball, checks its checksum, applies the patch, and pins
`frama-c` to the result (lab notebook, 2026-12-09 entries). When a
Frama-C release includes the fix (or an equivalent), move to it and
drop the patch step. `frama-c -version` doesn't show the patch, so
`tools/check-tools.sh` can't tell a patched build from a stock one;
`bytes-model/void-arith/repro.c` can (stock proves `g`'s false `four`
by Qed alone; patched doesn't).
