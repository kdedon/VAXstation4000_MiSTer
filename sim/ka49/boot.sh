#!/bin/sh
# A long run of the machine in pieces, each from the last one's saved state:
#   boot.sh STATE PIECES OPTION...     options: tb_ka49.cpp; +rom=FILE is needed
# STATE.sav, and STATE.log with all output. WALL: seconds of real time a piece runs (110).
# SLOT: a command to run each piece through. Ends when a piece stops for another
# reason than its time. Without STATE.sav it starts from the reset; the state fits
# only the program that made it.
[ $# -ge 3 ] || { sed -n 2,7p "$0"; exit 2; }
case $1 in /*) n=$1 ;; *) n=$PWD/$1 ;; esac
c=$2; shift 2; cd "$(dirname "$0")/../.." || exit 2
i=0
while [ $i -lt $c ]; do
	r=; [ -f "$n.sav" ] && r="+restore=$n.sav"
	$SLOT sim/ka49/obj/Vtb_ka49 "$@" +wall=${WALL:-110} $r "+save=$n.new" > "$n.part" 2>&1 || { echo "piece $i failed"; tail -5 "$n.part"; exit 1; }
	mv "$n.new" "$n.sav"; cat "$n.part" >> "$n.log"; i=$((i + 1))
	grep -q "stopped: wall" "$n.part" || break
done
rm -f "$n.part"; grep "LED\|stopped\|no answer\|halt\|FAIL" "$n.log"
