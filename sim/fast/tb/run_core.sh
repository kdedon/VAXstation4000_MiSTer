# seeds $1..$2 of fx_core, $3 clocks each, two at a time; fails if any does
B=${B:-obj/core/Vfx_core}; O=$(mktemp)
seq $1 $2 | xargs -P 2 -I{} sh -c "$B {} $3 >$O.{} 2>&1 || echo {} >>$O.bad"
cat $O.[0-9]* | awk '/^PASS core/ {c+=$3; n+=$5; h+=$7; p++} END {print p " seeds pass: " c " clocks, " n " completed, " h " handed over"}'
r=0; if [ -s $O.bad ]; then r=1; s=$(sort -n $O.bad | head -1); echo "FAIL seeds: $(sort -n $O.bad | tr '\n' ' ')"; echo "seed $s:"; head -12 $O.$s; fi
rm -f $O $O.*; exit $r
