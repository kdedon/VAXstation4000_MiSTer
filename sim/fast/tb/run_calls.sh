# programs 1..$1 of gen_calls.py on fx_core; fails if any does
B=${B:-obj/core/Vfx_core}; O=${B%/*}
for s in $(seq $1); do
	python3 tb/gen_calls.py $s > $O/c.s && python3 ../../tools/vasm.py $O/c.s -o $O/c.bin > $O/c.log || { cat $O/c.log; exit 1; }
	for l in 0 -1; do LAT=$l $B -p $O/c.bin 1000 > $O/c.log 2>&1 || { echo "FAIL calls, program $s:"; head -5 $O/c.log; exit 1; }; done
done
echo "PASS calls, $1 programs"
