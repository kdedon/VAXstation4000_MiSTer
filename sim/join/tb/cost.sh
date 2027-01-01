#!/bin/sh
# The cost of one hand-over: a loop with and without one instruction that the
# pipeline does not run, in clocks of 100 MHz, against the microcoded CPU's
# own time for it, in clocks of 50 MHz. Both with memory that always hits.
cd "$(dirname "$0")/.." || exit 2
B=$(realpath ${B:-obj/soc/Vtb_join}); T=$PWD/../../tools; D=$(mktemp -d) || exit 2; N=400
run() {
	cat > $D/a.s <<-X
		.org ^x1000
	start: movl #^x9000, sp
		movl #^x8000, r6
		clrl (r6)
		movl #$N, r10
	loop: addl2 #3, r7
		xorl2 r7, r8
		movl r8, 16(r6)
		addl3 16(r6), r7, r9
		incl r9
		$1
		addl2 #5, r7
		xorl2 r7, r9
		movl r9, 20(r6)
		addl2 20(r6), r8
		decl r8
		sobgtr r10, loop
		halt
	X
	python3 $T/vasm.py $D/a.s -o $D/a.bin > $D/log || { cat $D/log; exit 1; }
	for j in fast old; do cd "${B%/*}/run"; JOIN=$j MEMLAT=0 LAT=4 $B $D/a.bin 1000 1000 4000000 | awk '/^CLOCKS/ {print $2}'; done
}
set -- $(run ""); f0=$1; o0=$2
echo "instruction              microcode alone   with hand-over   less twice the first"
while read i; do
	set -- $(run "$i"); awk -v i="$i" -v a=$1 -v b=$2 -v f=$f0 -v o=$o0 -v n=$N 'BEGIN {p = 2 * (a - f) / n; q = (b - o) / n; printf "%-24s %10.1f %15.1f %18.1f\n", i, q, p, p - 2 * q}'
done <<X
emul r7, #3, #0, r2
ashq #3, r2, r4
ffs #0, #32, r7, r2
insv r7, #3, #5, r2
movpsl r2
addf3 #1, #2, r2
muld3 #1, #2, r2
pushr #^x3c
adwc r7, r2
index #1, #0, #9, #4, #0, r2
X
rm -rf "$D"
