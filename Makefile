# Rerun everything with the recorded tools: "make all" (or a single target).
# Each proof script also checks the tools itself (tools/setup.sh), so running
# a script directly is just as safe; this file records what to run and in
# what order. Targets always rerun (no WP cache), since a proof result
# depends on the tools, not just on file timestamps. The recipes are POSIX
# sh and make; the generated rocq/wpreal/Makefile.coq needs GNU make.
.PHONY: all check-tools realization memchr toolcheck clean-rocq help

all: check-tools memchr toolcheck

help:
	@echo "make all          check tools, then run every proof"
	@echo "make check-tools  verify tool versions and WP/Why3 configuration"
	@echo "make realization  build rocq/wpreal (our Rocq realization of WP's theories)"
	@echo "make memchr       prove memchr (SMT only)"
	@echo "make toolcheck    Rocq path tool check (needs realization)"

check-tools:
	. ./,env.sh && tools/check-tools.sh

realization: check-tools
	. ./,env.sh && cd rocq/wpreal && coq_makefile -f _CoqProject -o Makefile.coq && $(MAKE) -f Makefile.coq

memchr: check-tools
	proofs/memchr/prove.sh

toolcheck: realization
	proofs/toolcheck/prove.sh

clean-rocq:
	if [ -f rocq/wpreal/Makefile.coq ]; then cd rocq/wpreal && $(MAKE) -f Makefile.coq clean; fi
