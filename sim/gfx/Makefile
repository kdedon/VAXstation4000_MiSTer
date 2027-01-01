# make [T="raster lego"]   the board's own bench
# SLOT: a command to start each build and run with
# make mut                 the same with planted bugs: each must fail
SLOT ?=
T   ?= decode rom fb raster load limit lego start cmap irq reset level part half full stream ip cursor console
O   ?= obj
R   ?= ../../rtl/ka49/gfx
VF   = -O3 --x-assign unique --x-initial unique -Wno-fatal -Wno-lint -Wno-style --top-module gfx_top $(if $(MUT),-DMUT)
SRC  = $(addprefix $(R)/,ka49_gfx.v gfx_mem.v gfx_scan.v vxt_spx.v vxt_spx_engine.v vxt_bt459.v vxt_vid_sync.v) gfx_top.v $(abspath ../../rtl/vxt)/vxt_ddr_arb.v

all: $(O)/tb_gfx
	@r=0; for t in $(T); do $(SLOT) $(O)/tb_gfx $$t || r=1; done; exit $$r
$(O)/tb_gfx: tb_gfx.cpp gfxsim.h $(SRC)
	$(SLOT) verilator --cc --exe --build -j 1 $(VF) -CFLAGS "-O2 -std=c++17 -w" -Mdir $(O) -o tb_gfx $(abspath $(SRC)) $(abspath tb_gfx.cpp) > $(O).log 2>&1 || (tail -20 $(O).log; false)
mut:
	python3 mutants.py mut
clean:
	rm -rf obj obj.log mut
.PHONY: all mut clean
