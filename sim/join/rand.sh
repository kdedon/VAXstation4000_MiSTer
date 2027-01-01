#!/bin/sh
# random programs FROM..TO through the joined CPUs, compared with the
# microcoded one alone: rand.sh FROM TO [JOBS]; every third with random hand-overs,
# MAPS (default 3) of 5 with translation
# GEN: another generator, as gen_half.py: instructions stopped half way
# B: the bench, with its microcode in run/ next to it
cd "$(dirname "$0")" || exit 2
B=$(realpath ${B:-obj/soc/Vtb_join}); G=$PWD/tb/${GEN:-gen_rand.py}; export B G
one() {
	s=$1; mp=; h=11000; [ $((s % 5)) -lt ${MAPS:-3} ] && { mp=map; h=80011000; }; python3 "$G" $s $D/$s.bin $mp || { echo "generator failed" > $D/$s.bad; return; }
	j=fast; [ $((s % 3)) = 0 ] && j=rand; lat=$(( (s % 4) * 3 - 1 )); m=$(( s % 5 == 0 ? 2 : 0 ))
	q=$(( s % 2 ? 60 + s % 7 * 40 : 0 ))
	(cd "${B%/*}/run"; HALT=$(( s / 2 % 2 )) IRQ=$q SEED=$s JOIN=$j LAT=$lat MEMLAT=$m NOCODE=10000-60000 RESUME=$h $B -l $D/$s.bin 0 10000 ${COUNT:-$(( s % 7 < 3 ? 4000 : s % 7 < 5 ? 1200 : 300 ))}) > $D/$s.out 2>&1
	grep -q '^PASS' $D/$s.out && mv $D/$s.out $D/$s.ok || mv $D/$s.out $D/$s.bad; rm -f $D/$s.bin
}
if [ "$1" = one ]; then D=$3; one $2; exit; fi
D=$(mktemp -d) || exit 2
seq $1 $2 | xargs -P ${3:-1} -I{} sh "$PWD/rand.sh" one {} "$D"
[ -n "$V" ] && cat $D/*.ok; cat $D/*.ok 2>/dev/null | awk '/^PASS/ {n++; i+=$3; p+=$5; h+=$9; q+=$11} END {print n+0 " seeds pass: " i " instructions, " p " in the pipeline, " h " hand-overs, " q " interrupts"}'
r=0; for f in $(ls $D/*.bad 2>/dev/null | sort -V | head -${SHOW:-3}); do r=1; echo "seed $(basename $f .bad)"; head -14 $f; done
n=$(ls $D/*.bad 2>/dev/null | wc -l); [ $n = 0 ] || echo "$n FAIL:" $(ls $D/*.bad | xargs -n1 basename | sort -n | sed 's/.bad//' | head -40)
rm -rf "$D"; exit $r
