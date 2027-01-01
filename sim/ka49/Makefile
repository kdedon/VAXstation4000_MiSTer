# The machine with the KA49 board. Run sim/ka49/obj/Vtb_ka49 from the top
# directory: the microcode is read from rtl/ (options in tb_ka49.cpp).
# make CHECK=1: with noise on the two-clock paths, in obj_chk; make BIG=1: with a
# module of 128 MB, for +mem=2 and 3, in obj/big; make ucode: rtl/uc-* again
C = $(abspath ../../rtl/cpu)
U = $(C)/micro
R = $(abspath ../../rtl)
K = $(R)/ka49
SLIM = $(addprefix $(U)/,$(addsuffix .v,div ucode intrpt intclk constx consrx cons86 console argdecode alu vcache decunit fpunit cmdecode))
CPU = $(SLIM) $(C)/join/cpu.v $(C)/join/mmu.v $(addprefix $(C)/join/,code_pages.sv vax_join.sv cpu_top.sv) \
      $(addprefix $(C)/fast/,fx_int.sv fx_load.sv fx_md.sv fx_pace.sv fe_walk.sv fe_fetch.sv fx_core.sv) \
      $(addprefix $(C)/cache/,mcp.sv l2_slow.sv sdram_line.sv l2_cache.sv)
SRC = $(CPU) $(R)/cpu_mem.v $(wildcard $(K)/*.v) $(wildcard $(K)/kmin/*.sv) $(wildcard $(R)/mister/serial/*.sv) $(addprefix $(K)/gfx/,ka49_gfx.v gfx_mem.v gfx_scan.v vxt_spx.v vxt_spx_engine.v vxt_bt459.v vxt_vid_sync.v) $(addprefix $(K)/scsi/,ka49_scsi.sv scsi_cpu.sv scsi_dma.sv) $(addprefix $(K)/net/,ka49_net.v vxt_sgec.v vxt_netring.v) $(addprefix $(K)/snd/,ka49_snd.sv snd_map.sv snd_fir.sv) $(R)/ctl/vax_uart.v \
      $(addprefix $(R)/vxt/,vxt_kbd401.v vxt_dmouse.v vxt_ser.v vxt_ddr_arb.v) $(addprefix $(R)/mcs51/,mcs51_tmr.sv mcs51_uart.sv mcs51.sv) \
      $(R)/lk201/lk201.sv $(R)/lk201/ps2_lk201.sv
SIM = $(abspath ../models)/sdram_chip.sv $(abspath ../models)/ddr_model.v tb_ka49.v
JOBS = 2
O = obj$(if $(CHECK),_chk)$(if $(BIG),/big)
VF = -O3 --savable --x-assign fast --x-initial fast -Wno-fatal -Wno-WIDTH -Wno-TIMESCALEMOD -DMISTER -DCLKPERBIT=16 $(if $(CHECK),-DCHECK)
INC = -I$(C)/join -I$(U) -I$(C)/fast -I$(R)/lk201 -I$(R)
$(O)/Vtb_ka49: $(SRC) $(SIM) tb_ka49.cpp pub.vlt $(R)/uc-step-hi.hex | $(R)/uc-insn.hex
	mkdir -p $(O)
	verilator --cc --exe --build -j $(JOBS) $(VF) $(INC) --top-module tb_ka49 $(if $(BIG),-GBIG=1) -Mdir $(O) pub.vlt $(SRC) $(SIM) $(CURDIR)/tb_ka49.cpp -CFLAGS "-w" -MAKEFLAGS "OPT_FAST=-O2\ -march=native" -o Vtb_ka49
ucode:
	$(MAKE) -B $(R)/uc-insn.hex
# microcode with the NVAX parts, read from rtl/ under the directory the program runs in
$(R)/uc-insn.hex: $(addprefix $(U)/,ucode.def ucode.v aluops.vh mkucode.awk)
	mkdir -p uc && cp $^ uc/ && cd uc && awk -v NVAX=1 -f mkucode.awk > /dev/null && python3 -I $(CURDIR)/../../tools/split_ucstep.py uc-step.hex . && cp uc-*.hex uc-*.mif $(R)/
	rm -f uc/* && rmdir uc
$(R)/uc-step-hi.hex: $(R)/uc-insn.hex ;
lint: $(R)/uc-insn.hex
	verilator --lint-only -Wall -Wno-fatal -DMISTER -DCLKPERBIT=16 $(INC) --top-module machine_ka49 $(SRC)
# the board as the ROM's self-tests use it: tests/ka49/board.s, with an option ROM of its own
board: $(O)/Vtb_ka49
	python3 -I ../../tools/vasm.py ../../tests/ka49/board.s -o $(O)/board.bin
	python3 -c "import struct; open('$(O)/board.opt','wb').write(b''.join(struct.pack('<I', 0xC0000000 | (n ^ 0x5AA5) & 0xFFFF) for n in range(65536)))"
	cd ../.. && sim/ka49/$(O)/Vtb_ka49 +rom=sim/ka49/$(O)/board.bin +optrom=sim/ka49/$(O)/board.opt +noterm +max_ms=30 > sim/ka49/$(O)/board.log
	@grep LED $(O)/board.log; ! grep -q 'LED e' $(O)/board.log && grep -q 'LED aa' $(O)/board.log && echo PASS board
# what the slower models' pauses must leave alone: tests/ka49/pace.s at the three speeds
pace: board
	python3 -I ../../tools/vasm.py ../../tests/ka49/pace.s -o $(O)/pace.bin
	cd ../.. && for m in 0 1 2; do sim/ka49/$(O)/Vtb_ka49 +rom=sim/ka49/$(O)/pace.bin +optrom=sim/ka49/$(O)/board.opt +noterm +max_ms=60 +slow=$$m > sim/ka49/$(O)/pace$$m.log & done; wait
	@python3 -I ../../tools/pace_check.py $(O)/pace0.log $(O)/pace1.log $(O)/pace2.log
# breaks on line 3: each halts once with the console there, none with it on the screen
brk: $(O)/Vtb_ka49
	python3 -I ../../tools/vasm.py ../../tests/ka49/brk.s -o $(O)/brk.bin
	cd ../.. && sim/ka49/$(O)/Vtb_ka49 +rom=sim/ka49/$(O)/brk.bin +brk=2 +noterm +max_ms=24 > sim/ka49/$(O)/brk-ser.log
	cd ../.. && sim/ka49/$(O)/Vtb_ka49 +rom=sim/ka49/$(O)/brk.bin +brk=2 +gfxcon +noterm +max_ms=24 > sim/ka49/$(O)/brk-gfx.log
	@grep LED $(O)/brk-ser.log; echo screen; grep LED $(O)/brk-gfx.log
	@grep -c 'LED b' $(O)/brk-ser.log | grep -qx 2 && ! grep -q 'LED [be]' $(O)/brk-gfx.log && ! grep -q 'LED ee' $(O)/brk-ser.log \
	 && grep -q 'LED c1' $(O)/brk-ser.log && grep -q 'LED c1' $(O)/brk-gfx.log && echo PASS brk
# the second-level cache with force hit: tests/ka49/bcache.s
bcache: $(O)/Vtb_ka49
	python3 -I ../../tools/vasm.py ../../tests/ka49/bcache.s -o $(O)/bcache.bin
	cd ../.. && $(SLOT) sim/ka49/$(O)/Vtb_ka49 +rom=sim/ka49/$(O)/bcache.bin +noterm +nopix +mem=1 +max_ms=90 +leds=aa > sim/ka49/$(O)/bcache.log
	@grep 'LED [1ea]' $(O)/bcache.log; ! grep -q 'LED e' $(O)/bcache.log && grep -q 'LED aa' $(O)/bcache.log && echo PASS bcache
# the trace module alone
trace: obj/tr/Vka49_trace
	obj/tr/Vka49_trace
obj/tr/Vka49_trace: $(K)/ka49_trace.v tb_trace.cpp
	mkdir -p obj/tr
	verilator --cc --exe --build -j $(JOBS) -Wno-fatal -Wno-WIDTH -GBAUD=5000000 --top-module ka49_trace -Mdir obj/tr $(K)/ka49_trace.v $(CURDIR)/tb_trace.cpp > obj/tr/build.log 2>&1 || { grep -m9 -i error obj/tr/build.log; exit 1; }
.PHONY: lint trace board pace brk ucode bcache
