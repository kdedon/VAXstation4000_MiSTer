# the benchmark programs on obj/core (make bench): clocks, and clocks per
# instruction without the hand-overs (console output)
cd "$(dirname "$0")/.." || exit 1
B=obj/core
for p in dhry40 dhry40a mix60; do
	python3 ../../tools/vasm.py perf/$p.s -o $B/$p.bin >/dev/null && echo "$p: $($B/Vfx_core -p $B/$p.bin 1000 | head -1)"
done
