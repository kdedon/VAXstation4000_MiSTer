# make test: the serial lines' controller against a host on each line
O = obj
SRC = ../../rtl/ka49/kmin/kmin_dz.sv
$(O)/Vtb_dz: $(SRC) tb_dz.sv
	mkdir -p $(O)
	verilator --binary -j 2 -Wno-fatal -Wno-WIDTH --top-module tb_dz -Mdir $(O) $^
test: $(O)/Vtb_dz
	$(O)/Vtb_dz
.PHONY: test
