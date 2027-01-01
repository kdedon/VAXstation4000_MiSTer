# make test: the clock chip's file and date
O = obj
R = ../../rtl
SRC = $(R)/mister/nvram_file.sv $(R)/ka49/kmin/kmin_rtc.sv
$(O)/Vtb_nvram: $(SRC) tb_nvram.sv
	mkdir -p $(O)
	verilator --binary -j 2 -Wno-fatal -Wno-WIDTH --top-module tb_nvram -Mdir $(O) $^
test: $(O)/Vtb_nvram
	$(O)/Vtb_nvram
.PHONY: test
