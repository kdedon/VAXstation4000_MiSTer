# make test    a RESET while the DDRAM port is in use; SEEDS=, N= rounds
# make old     the same without the guard: must fail
O = obj
R = ../../rtl
SEEDS = 1 2 3
N = 1500
SRC = ../../sys/f2sdram_safe_terminator.sv $(addprefix $(R)/,vxt/vxt_ddr_arb.v ka49/gfx/gfx_scan.v ka49/gfx/gfx_mem.v ka49/gfx/vxt_vid_sync.v \
	ka49/net/vxt_netring.v mister/serial/mstr_serial_ring.sv ka49/ka49_load.v ka49/ka49_aux.v ka49/ka49_bcache.v)
GRD = $(R)/mister/ddr_guard.sv
VF = --binary --timing -j 2 --timescale 1ns/1ps -O3 -Wno-fatal -Wno-lint -Wno-style -Wno-PROCASSWIRE -Wno-BLKANDNBLK --top-module tb_reset
test: $(O)/new/Vtb_reset
	@for s in $(SEEDS); do for l in "0" "1" "0 +store=1" "1 +store=1"; do $< +seed=$$s +lost=$$l +n=$(N) > $(O)/log; tail -4 $(O)/log | grep -v ^-; grep -q '^PASS' $(O)/log || exit 1; done; done
old: $(O)/old/Vtb_reset
	@for w in "+gfx=1 +net=0 +line=0 +rnd=0" "+gfx=0 +net=1 +line=0 +rnd=0" "+gfx=0 +net=0 +line=1 +rnd=0" "+gfx=0 +net=0 +line=0 +rnd=0" "+rnd=1"; do echo "== $$w"; $< $$w +n=200 | tail -4; done
$(O)/new/Vtb_reset: $(SRC) $(GRD) tb_reset.sv
	mkdir -p $(@D); verilator $(VF) -DGUARD -Mdir $(@D) $^
$(O)/old/Vtb_reset: $(SRC) tb_reset.sv
	mkdir -p $(@D); verilator $(VF) -Mdir $(@D) $^
.PHONY: test old
