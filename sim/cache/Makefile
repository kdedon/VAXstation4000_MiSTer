# make seeds N=12: random references, 10 configurations; more targets below
# O=/some/dir/obj: build there. SLOT=command: goes before each build and run
O = $(CURDIR)/build/obj
$(shell mkdir -p $(dir $(O)))
C = $(abspath ../../rtl/cpu)
FT = $(abspath ../fast)
SRC = $(addprefix $(C)/cache/,l2_cache.sv l2_slow.sv mcp.sv sdram_line.sv)
MEM = ../models/sdram_chip.sv
JOBS = 2
VF = --cc --exe --build -j $(JOBS) -O3 --x-assign unique --x-initial unique -Wno-fatal -Wno-WIDTH -Wno-TIMESCALEMOD -DCHECK
N = 10
CLK = 200000
all: seeds
# name: log2 lines, log2 quadwords a line, more
V = 11_2 5_2 12_1 5_1 late2 move m64 m128 xrom often
X_11_2 = -GSB=11 -GLB=2
X_5_2  = -GSB=5 -GLB=2 -GWAY=1
X_12_1 = -GSB=12 -GLB=1 -GEXTRA=1
X_5_1  = -GSB=5 -GLB=1 -GQUICK=1
X_late2 = -GSB=5 -GLB=2 -GWAY=2
X_move = -GSB=5 -GLB=2 -GMOVE=1
X_m64  = -GSB=11 -GLB=2 -GAB=23 -GCOLS=10 $(call R,60,63)
X_m128 = -GSB=11 -GLB=2 -GAB=24 -GCOLS=10 -GCHIPS=2 $(call R,120,127)
X_xrom = -GSB=11 -GLB=2 -GAB=25 -GCOLS=10 -GCHIPS=2 -GXROM=1 $(call R,128,128)
# told of a slower clock: refreshes five times as often
X_often = $(X_m128) -GMHZ=20
R = -GRAMMB=$(1) -GROMMB=$(2) -CFLAGS "-DRAMMB=$(1) -DROMMB=$(2)"
$(addprefix b,$(V)): b%: $(SRC) $(MEM) tb/l2_tb.sv tb/tb_cache.cpp
	$(SLOT) verilator $(VF) $(X_$*) -Mdir $(O)$* --top-module l2_tb tb/l2_tb.sv $(SRC) $(MEM) $(CURDIR)/tb/tb_cache.cpp > $(O)$*.log 2>&1 || { tail -30 $(O)$*.log; exit 1; }
$(addprefix s,$(V)): s%: b%
	$(SLOT) sh tb/seeds.sh $(O)$*/Vl2_tb 1 $(N) $(CLK)
seeds: $(addprefix s,$(V))
.PHONY: all seeds $(addprefix b,$(V)) $(addprefix s,$(V))
# what l2_slow copies holds still as it is taken; heldmut: with bugs planted. RT: another copy of rtl
RT = $(abspath ../../rtl)
HSRC = tb/held.vlt $(RT)/ka49/ka49_dma.v $(RT)/ka49/ka49_xrom.v $(RT)/cpu/micro/vcache.v $(RT)/cpu/join/mmu.v $(RT)/cpu/cache/l2_slow.sv $(RT)/cpu/cache/mcp.sv
HCLK = 1000000
held:
	$(SLOT) verilator $(VF) -I$(RT)/cpu/join -I$(RT)/cpu/micro -Mdir $(O)held --top-module held_tb $(HSRC) tb/held_tb.sv $(CURDIR)/tb/tb_held.cpp > $(O)held.log 2>&1 || { tail -30 $(O)held.log; exit 1; }
	for s in $$(seq 1 $(N)); do $(O)held/Vheld_tb $$s $(HCLK) +verilator+rand+reset+2 || exit 1; done
heldmut:
	python3 tb/mutants_held.py $(dir $(O)) $(M)
.PHONY: held heldmut
# latencies
lat:
	$(SLOT) verilator $(VF) $(X) -Mdir $(O)lat --top-module l2_tb tb/l2_tb.sv $(SRC) $(MEM) $(CURDIR)/tb/tb_lat.cpp > $(O)lat.log 2>&1 || { tail -30 $(O)lat.log; exit 1; }
	$(SLOT) $(O)lat/Vl2_tb
# plant bugs one at a time
mutants:
	SLOT='$(SLOT)' python3 tb/mutants.py $(dir $(O)) $(M)
# the pipeline's programs, on copies; W=1: the program is in the cache already
# P: which; X="-GSB=13 -GLB=1": another cache
P = perf/dhry40 perf/dhry40a perf/mix60 perf/nbmix tb/calls tb/stores tb/strings tb/smc tb/ports tb/pops tb/ipr tb/quad tb/field tb/parse
F = $(dir $(O))fast
core:
	rm -rf $(F) && cp -r $(C)/fast $(F) && cp -r $(FT)/tb $(FT)/perf $(F)/ && python3 tb/core_patch.py $(F)
	$(SLOT) verilator $(subst --x-assign unique --x-initial unique,,$(VF)) -I$(F) $(X) -Mdir $(O)core --top-module core_top tb/core_top.sv $(addprefix $(F)/,fx_core.sv fe_fetch.sv fe_walk.sv fx_int.sv fx_load.sv fx_md.sv fx_pace.sv) $(SRC) $(MEM) $(F)/tb/tb_core.cpp > $(O)core.log 2>&1 || { tail -30 $(O)core.log; exit 1; }
	for p in $(P); do python3 ../../tools/vasm.py $(FT)/$$p.s -o $(F)/p.bin > /dev/null && echo $$p && { $(if $(W),WARM=1) $(SLOT) $(O)core/Vcore_top -p $(F)/p.bin 1000 > $(F)/p.log; r=$$?; head -3 $(F)/p.log; python3 $(FT)/perf/speed.py $(F)/p.log; [ $$r = 0 ]; } || exit 1; done
# clocks per instruction of recorded programs T="x_0.zst ..." (tb/tb_trace.cpp)
# LS="2 11": log2 quadwords in a line, log2 lines
LS = 2 11
trace:
	$(SLOT) verilator $(VF) -GSB=$(word 2,$(LS)) -GLB=$(word 1,$(LS)) -GAB=23 -GCOLS=10 -GRAMMB=64 $(X) -Mdir $(O)trace --top-module l2_tb tb/l2_tb.sv $(SRC) $(MEM) $(CURDIR)/tb/tb_trace.cpp > $(O)trace.log 2>&1 || { tail -30 $(O)trace.log; exit 1; }
	$(SLOT) $(O)trace/Vl2_tb $(T)
.PHONY: lat mutants core trace
