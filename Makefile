# Rerun everything with the recorded tools: "make all" (or a single target).
# Each proof script also checks the tools itself (tools/setup.sh), so running
# a script directly is just as safe; this file records what to run and in
# what order. Targets always rerun (no WP cache), since a proof result
# depends on the tools, not just on file timestamps. The recipes are POSIX
# sh and make; the generated $(COQWP)/Makefile.coq needs GNU make.
.PHONY: all check-tools realization memchr toolcheck spec-tests hex2bin \
  int_sqrt baseline fresh-check upstream-check clean-rocq survey help

all: check-tools memchr toolcheck spec-tests hex2bin int_sqrt

help:
	@echo "make all          check tools, then run every proof"
	@echo "make check-tools  verify tool versions and WP/Why3 configuration"
	@echo "make realization  build our Rocq realization of WP's theories ($(COQWP))"
	@echo "make memchr       prove memchr (SMT only)"
	@echo "make toolcheck    Rocq path tool check (needs realization)"
	@echo "make spec-tests   test the specs against the code by running it (no proofs)"
	@echo "make hex2bin      prove hex_to_bin and hex2bin (experiment A)"
	@echo "make int_sqrt     prove int_sqrt (experiment B)"
	@echo "make baseline     automatic-only baselines for A and B (slow, ~1 hour)"
	@echo "make fresh-check  clone the last commit into ,fresh/ and run make all there"
#	@echo "make article      convert linkedin-article.md to HTML with pandoc"
	@echo "make survey       convert formal-methods-tools.md to HTML with pandoc"
	@echo "make upstream-check  check contrib/frama-c applies to Frama-C as a patch series"

check-tools:
	. ./,env.sh && tools/check-tools.sh

COQWP = contrib/frama-c/plugins/wp/share/coqwp
COQWP_FILES = int/ComputerOfEuclideanDivision.v Qed.v Qedlib.v Bits.v Zbits.v Cint.v Cbits.v

realization: check-tools
	. ./,env.sh && cd $(COQWP) && \
	  coq_makefile -R "$$(why3 --print-libdir)/coq" Why3 -R . "" $(COQWP_FILES) -o Makefile.coq && \
	  $(MAKE) -f Makefile.coq

memchr: check-tools
	proofs/memchr/prove.sh

toolcheck: realization
	proofs/toolcheck/prove.sh

spec-tests: check-tools
	proofs/hex2bin/spec-test.sh
	proofs/int_sqrt/spec-test.sh

hex2bin: realization
	proofs/hex2bin/prove.sh

int_sqrt: realization
	proofs/int_sqrt/prove.sh

# What WP proves with only automatic tools, from the specs alone (noinv)
# and with the AI's loop invariants (inv). Not part of "all": it's slow,
# and it measures the tools, rather than checking our proofs.
baseline: check-tools
	tools/baseline.sh proofs/hex2bin hex2bin.c noinv
	tools/baseline.sh proofs/hex2bin hex2bin.c inv
	tools/baseline.sh proofs/int_sqrt int_sqrt.c noinv
	tools/baseline.sh proofs/int_sqrt int_sqrt.c inv

# Check that the last commit, alone, reproduces every result: clone it
# into ,fresh/ (uncommitted changes aren't included) and run "make all"
# there, logging to ,fresh/,make-all.log. To save hours of installing, the
# clone reuses this checkout's tools (,env.sh, which points to .opam/ and
# .why3.conf here) and kernel tree (linux/). For a fully independent
# check, clone the repository elsewhere, run ./install.sh, then make all.
fresh-check:
	@if [ -n "$$(git status --porcelain --untracked-files=no)" ]; then \
	  echo "fresh-check: note: uncommitted changes aren't included"; fi
	rm -rf ,fresh
	git clone -q . ,fresh
	cp ,env.sh ,fresh/
	ln -s "$$(pwd)/linux" ,fresh/linux
	cd ,fresh && git log -1 --format='fresh-check: commit %h %s' && \
	  ( date; $(MAKE) all; s=$$?; date; exit $$s ) > ,make-all.log 2>&1; \
	  s=$$?; grep -E '^(check-tools|OK|MISMATCH|spec-test|proof-times|[a-z0-9_]+): ' ,make-all.log; \
	  grep -E 'Proved goals' ,make-all.log; exit $$s

# Obsolete: the article now lives in Google Docs (see linkedin-article.md).
# The draft article as HTML (e.g., to preview it or paste it into
# LinkedIn). The page title comes from the article's first heading.
#article: linkedin-article.html
#
#linkedin-article.html: linkedin-article.md
#	pandoc --standalone --from markdown --to html5 \
#	  --metadata pagetitle="$$(sed -n 's/^# //p' linkedin-article.md | head -n 1)" \
#	  --output $@ linkedin-article.md

# The tool survey as a standalone HTML page. It's read as GitHub-flavored
# Markdown, so section links (e.g., #atlas) get the same IDs as on GitHub.
# maxwidth widens pandoc's default 36em column for the survey's tables.
survey: formal-methods-tools.html

formal-methods-tools.html: formal-methods-tools.md
	pandoc --standalone --from gfm --to html5 \
	  --metadata pagetitle="$$(sed -n 's/^# //p' formal-methods-tools.md | head -n 1)" \
	  --variable maxwidth=52em \
	  --output $@ formal-methods-tools.md

upstream-check:
	rocq/tools/check-upstream-series.sh

clean-rocq:
	if [ -f $(COQWP)/Makefile.coq ]; then cd $(COQWP) && $(MAKE) -f Makefile.coq clean; fi
