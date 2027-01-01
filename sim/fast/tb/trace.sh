# state of every clock: trace.sh ARGS-FOR-Vfx_core
cd "$(dirname "$0")/.." || exit 1; F=../../rtl/cpu/fast
verilator --cc --exe --build -j 2 -O2 -Wno-fatal -I$F -DTRACE -Mdir obj/trace --top-module fx_core $F/fx_core.sv $F/fe_fetch.sv $F/fe_walk.sv $F/fx_int.sv $F/fx_load.sv $F/fx_md.sv $PWD/tb/tb_core.cpp >/dev/null 2>&1 && DBG=1 obj/trace/Vfx_core "$@"
