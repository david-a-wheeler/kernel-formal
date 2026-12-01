# Rerun everything with the recorded tools: "make all" (or a single target).
# Each proof script also checks the tools itself (tools/setup.sh), so running
# a script directly is just as safe; this file records what to run and in
# what order. Targets always rerun (no WP cache), since a proof result
# depends on the tools, not just on file timestamps. The recipes are POSIX
# sh and make; the generated $(COQWP)/Makefile.coq needs GNU make.
.PHONY: all check-tools realization memchr toolcheck upstream-check clean-rocq help

all: check-tools memchr toolcheck

help:
	@echo "make all          check tools, then run every proof"
	@echo "make check-tools  verify tool versions and WP/Why3 configuration"
	@echo "make realization  build our Rocq realization of WP's theories ($(COQWP))"
	@echo "make memchr       prove memchr (SMT only)"
	@echo "make toolcheck    Rocq path tool check (needs realization)"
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

upstream-check:
	rocq/tools/check-upstream-series.sh

clean-rocq:
	if [ -f $(COQWP)/Makefile.coq ]; then cd $(COQWP) && $(MAKE) -f Makefile.coq clean; fi
