#!/bin/sh
# ../fast's test programs through the joined CPUs in lockstep, with the pipeline
# wherever it can and with random hand-overs: progs.sh [COUNT]
cd "$(dirname "$0")" || exit 2
B=$(realpath ${B:-obj/soc/Vtb_join}); D=$(mktemp -d) || exit 2; r=0
for p in calls stores strings smc ports pops ipr quad field parse defer callfar callmove overlap pushm bits bitsm cmpc5; do
	python3 ../../tools/vasm.py ../fast/tb/$p.s -o $D/p.bin > $D/log || { cat $D/log; r=1; continue; }
	for j in fast rand; do
		printf '%-8s %s ' $p $j
		(cd "${B%/*}/run"; JOIN=$j SEED=7 LAT=4 MEMLAT=0 timeout 600 $B -l $D/p.bin 1000 1000 ${1:-30000}) > $D/out; tail -1 $D/out
		grep -q ^PASS $D/out || { r=1; head -8 $D/out; }
	done
done
rm -rf "$D"; exit $r
