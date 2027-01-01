# make test: the benches; make mutants: planted bugs the bench must find;
# make board: on the KA49 board; make lint; make gen: the chip's program and tables
O = obj
R = $(abspath ../../rtl/ka49/snd)
SRC = $(addprefix $(R)/,ka49_snd.sv snd_map.sv snd_fir.sv)
HEX = $(addprefix $(R)/,snd-prog.hex snd-sin.hex snd-fir.hex)
SEEDS = 4
N = 4000
all: $(O)/Vka49_snd
gen:
	python3 $(R)/snd_gen.py
$(O)/Vka49_snd: $(SRC) tb_snd.cpp pub.vlt
	verilator --cc --exe --build -j 2 -O3 --x-initial unique -Wno-fatal -DCHECK '-GPROG="$(R)/snd-prog.hex"' '-GSINE="$(R)/snd-sin.hex"' \
		'-GCOEF="$(R)/snd-fir.hex"' --top-module ka49_snd -Mdir $(O) $(CURDIR)/pub.vlt $(SRC) $(CURDIR)/tb_snd.cpp -CFLAGS "-O2 -w" -o Vka49_snd
$(O)/mix/Vtb_mix: ../../rtl/ka49/ka49_mix.v tb_mix.sv
	mkdir -p $(O)/mix
	verilator --binary -j 2 -Wno-fatal --top-module tb_mix -Mdir $(O)/mix $^
test: $(O)/Vka49_snd $(O)/mix/Vtb_mix $(HEX)
	$(O)/mix/Vtb_mix
	$(O)/Vka49_snd +coef=$(R)/snd-fir.hex
	@for s in $$(seq 1 $(SEEDS)); do $(O)/Vka49_snd +coef=$(R)/snd-fir.hex +seed=$$s +n=$(N) || exit 1; done
K = $(abspath ../../rtl)
BRD = $(wildcard $(K)/ka49/*.v) $(wildcard $(K)/ka49/kmin/*.sv) $(wildcard $(K)/ka49/scsi/*.sv) $(wildcard $(K)/ka49/net/*.v) \
      $(addprefix $(K)/ka49/gfx/,ka49_gfx.v gfx_mem.v gfx_scan.v vxt_spx.v vxt_spx_engine.v vxt_bt459.v vxt_vid_sync.v) $(K)/ctl/vax_uart.v
# on the board, read from the top directory
board: $(O)/brd/Vtb_board
	cd ../.. && $(abspath $(O))/brd/Vtb_board
$(O)/brd/Vtb_board: $(BRD) $(SRC) tb_board.sv
	mkdir -p $(O)/brd
	verilator --binary -j 2 -Wno-fatal -Wno-WIDTH -Wno-PINMISSING -Wno-TIMESCALEMOD -DMISTER -DCLKPERBIT=16 -I$(K) -I$(K)/ka49 --top-module tb_board -Mdir $(O)/brd $(filter-out %/machine_ka49.v,$(BRD)) $(SRC) $(CURDIR)/tb_board.sv
mutants:
	python3 mutants.py $(O)
lint:
	verilator --lint-only -Wall --top-module ka49_snd $(SRC)
.PHONY: all gen test board mutants lint
