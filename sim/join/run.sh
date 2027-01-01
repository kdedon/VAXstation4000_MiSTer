#!/bin/sh
# tests/mmu against the reference simulator (REFSIM), three ways: run.sh [way...] -- [test...]
#   old: the microcoded CPU alone; fast; rand: control also changes hands at random
# B: the bench, with its microcode in run/ next to it. V=1: also the tests that pass.
# An NVAX has its interval timer on the bench of make sys only: t15, t38, t39, t93 need it.
# No tests given: all, and those in tb; PART=K/N: every Nth of them, from the Kth.
# iccs is t85_iccs with a longer wait: the pipeline ends the short one in under 10 ms
cd "$(dirname "$0")" || exit 2
case ${B:-soc} in *_sys*) ;; *) MEMS=32; export MEMS ;; esac       # others need the cache and its SDRAM
RTLBIN=$(realpath "${B:-obj/soc/Vtb_join}"); export RTLBIN
case ${B:-soc} in *nvax*) CPU=nvax; export CPU ;; esac
W=; while [ $# -gt 0 ] && [ "$1" != -- ]; do W="$W $1"; shift; done; [ $# -gt 0 ] && shift
[ $# -gt 0 ] || set -- $(ls ../../tests/mmu/t*.s tb/*.s | grep -v 't85_iccs\|t86_strlen\|tb/dma\|tb/halt\|tb/nbmap\|tb/icrloop' | awk -v p=${PART:-1/1} 'BEGIN {split(p, a, "/")} NR % a[2] == a[1] % a[2]')
r=0
for w in ${W:-old fast rand}; do
	echo "== $w"
	o=$(JOIN=$w python3 ../../tests/mmu/run.py "$@")
	if [ -n "$V" ]; then echo "$o"; else echo "$o" | grep -v ' PASS '; fi
	case "$o" in *", 0 failed") ;; *) r=1 ;; esac
done
exit $r
