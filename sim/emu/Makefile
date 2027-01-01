# The MiSTer top as files.qip lists it, with the branches synthesis takes.
# make lint; make, then obj/Vtb_emu (options in tb_emu.cpp) from the top directory.
T = $(abspath ../..)
SRC = $(addprefix $(T)/,$(shell sed -n 's/.*VERILOG_FILE \(.*\)/\1/p' ../../files.qip) sys/hps_io.sv sys/ltc2308.sv sys/f2sdram_safe_terminator.sv rtl/pll.v rtl/pll/pll_0002.v)
MAC = $(patsubst "%",-D%,$(shell sed -n 's/.*VERILOG_MACRO \(.*\)/\1/p' ../../files.qip))
VF = -UVERILATOR $(MAC) -Wno-fatal -Wno-TIMESCALEMOD -Wno-PROCASSWIRE -Wno-BLKANDNBLK -I$(T) -Ibuild $(addprefix -I$(T)/,rtl rtl/cpu/join rtl/cpu/micro rtl/cpu/fast rtl/lk201)
all: build/build_id.v
	verilator --cc --exe --build -j 2 --output-split 20000 -O3 --x-assign fast --x-initial fast -Wno-WIDTH -Wno-PINMISSING -DSIM $(VF) --top-module tb_emu -Mdir obj vendor.v $(SRC) \
	    ../models/sdram_chip.sv ../models/ddr_model.v tb_emu.v $(CURDIR)/tb_emu.cpp -CFLAGS -w -MAKEFLAGS "OPT_FAST=-O2\ -march=native" -o Vtb_emu
lint: build/build_id.v
	verilator --lint-only -Wall $(VF) --top-module emu vendor.v $(SRC)
build/build_id.v:
	mkdir -p build && echo '`define BUILD_DATE "000000"' > $@
.PHONY: all lint
