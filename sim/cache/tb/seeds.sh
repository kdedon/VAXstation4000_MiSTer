# seeds $2..$3 of bench $1, $4 clocks each
B=$1; O=$(mktemp); r=0; s=$2
while [ $s -le $3 ]; do $B $s $4 +verilator+rand+reset+2 +verilator+seed+$s > $O.$s 2>&1 || echo $s >> $O.bad; grep -q "chip,\|collision" $O.$s && echo $s >> $O.bad; s=$((s + 1)); done
cat $O.[0-9]* | awk '/^PASS/ {n++; c+=$5; st+=$7; l+=$9; i+=$14; o+=$16; d+=$18; io+=$20; k+=$22; m+=$26; w+=$28} END {print n+0, "seeds pass:", c, "clocks,", st, "stores,", l, "loads,", i, "lines,", o, "microcoded CPU,", d, "DMA,", io, "I/O,", k, "locks,", m, "misses,", w, "written back"}'
if [ -s $O.bad ]; then r=1; echo "FAIL seeds: $(sort -nu $O.bad | tr '\n' ' ')"; head -12 $O.$(sort -n $O.bad | head -1); fi
rm -f $O $O.*; exit $r
