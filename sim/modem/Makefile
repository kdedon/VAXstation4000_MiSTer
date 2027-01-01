# make test: ring    the ring engine against a scripted vt-netd, one port of 4 KB
#            modem   the DZ's line 2 through dz_modem and net_line
#            arb     the DDRAM port shared as in machine_ka49: what the ring costs the others
O = obj
K = ../../rtl/ka49/kmin
S = ../../rtl/mister/serial
VF = --binary --timing -j 2 --timescale 1ns/1ps -O2 -Wno-fatal -Wno-lint -Wno-style
test: ring modem arb
build: $(O)/ring/Vtb_ring $(O)/modem/Vtb_modem $(O)/arb/Vtb_arb
ring: $(O)/ring/Vtb_ring
	$< | tee $(O)/ring.log; grep -q '^PASS' $(O)/ring.log
modem: $(O)/modem/Vtb_modem
	$< | tee $(O)/modem.log; grep -q '^PASS' $(O)/modem.log
arb: $(O)/arb/Vtb_arb
	$< | tee $(O)/arb.log; grep -q '^PASS' $(O)/arb.log
$(O)/ring/Vtb_ring: $(S)/mstr_serial_ring.sv tb_ring.sv
	mkdir -p $(@D); verilator $(VF) -Mdir $(@D) --top-module tb_ring -GN=1 -GSZ=2 $^
$(O)/modem/Vtb_modem: $(K)/kmin_dz.sv $(K)/dz_modem.sv $(S)/mstr_serial_ring.sv $(S)/mstr_pin_uart.sv $(S)/net_line.sv ../models/ddr_model.v tb_modem.sv
	mkdir -p $(@D); verilator $(VF) -Mdir $(@D) --top-module tb_modem $^
$(O)/arb/Vtb_arb: $(S)/mstr_serial_ring.sv ../../rtl/vxt/vxt_ddr_arb.v ../models/ddr_model.v tb_arb.sv
	mkdir -p $(@D); verilator $(VF) -Mdir $(@D) --top-module tb_arb $^
.PHONY: test build ring modem arb
