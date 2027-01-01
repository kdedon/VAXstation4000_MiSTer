# The bench plays CD audio 32 times as fast. The discs go through Main's own CD
# module: MAIN=<Main_MiSTer with support/dec/dec_cd.cpp>. Without it only a
# Main that lacks it is tested.
# make: program and bench; make test SEEDS=20 N=300; make fw: the program alone
O = obj
BL = 3
R = $(abspath ../../rtl/ka49/scsi)
SRC = $(addprefix $(R)/,ka49_scsi.sv scsi_cpu.sv scsi_dma.sv) $(addprefix $(abspath ../../rtl/ka49/kmin)/,kmin_scsi_ddr.sv kmin_cdda.sv ddr_share.sv)
MAIN ?= $(abspath ../../../../Main_MiSTer)
CD_MAIN := $(wildcard $(MAIN)/support/dec/dec_cd.cpp)
CHD_INC = $(addprefix -I$(MAIN),/ /lib/libchdr/include /lib/lzma /lib/zstd/lib /lib/miniz)
CHD_SRC = $(wildcard $(addprefix $(MAIN)/lib/,libchdr/*.c lzma/*.c miniz/*.c zstd/lib/common/*.c zstd/lib/decompress/*.c))
CDM = $(if $(CD_MAIN),$(O)/cdm.a)
SEEDS = 8
N = 300
all: $(O)/Vka49_scsi
fw: $(R)/scsi-prog.hex
$(R)/scsi-prog.hex: $(R)/scsi.s $(R)/asm.py
	python3 $(R)/asm.py $(R)/scsi.s -DBLKS=$$((1 << $(BL))) -DHALF=$$((2 << $(BL))) -p $(R)/scsi-prog.hex -d $(R)/scsi-data.hex
$(O)/cdm.a: cd_main.cpp $(CD_MAIN) $(MAIN)/support/dec/dec_cd_play.cpp
	mkdir -p $(O)/cdm && cd $(O)/cdm && $(CC1) -O1 -w -c -D_7ZIP_ST -DZSTD_DISABLE_ASM -DHAVE_LROUND $(CHD_INC) $(CHD_SRC)
	cd $(O)/cdm && $(CXX) -O1 -w -c -D_FILE_OFFSET_BITS=64 -D_LARGEFILE64_SOURCE $(CHD_INC) $(CURDIR)/cd_main.cpp $(CD_MAIN) $(MAIN)/support/dec/dec_cd_play.cpp $(MAIN)/support/chd/mister_chd.cpp
	ar rcs $@ $(O)/cdm/*.o
CC1 = cc
$(O)/Vka49_scsi: $(SRC) tb_scsi.cpp bootdrv.h drives.h swaps.h errors.h longs.h senses.h pub.vlt $(CDM) | $(R)/scsi-prog.hex
	verilator --cc --exe --build -j 2 -O3 --x-initial unique -Wno-fatal -Wno-WIDTH -DCHECK '-GPROG="$(R)/scsi-prog.hex"' '-GDATA="$(R)/scsi-data.hex"' -GBL=$(BL) -GCD_HZ=1562500 -GLATE=20 \
		--top-module ka49_scsi -Mdir $(O) $(CURDIR)/pub.vlt $(SRC) $(CURDIR)/tb_scsi.cpp $(abspath $(CDM)) -CFLAGS "-O2 -w $(if $(CDM),-DCD_MAIN)" -o Vka49_scsi
test: $(O)/Vka49_scsi $(R)/scsi-prog.hex
	@for s in $$(seq 1 $(SEEDS)); do $(O)/Vka49_scsi +seed=$$s +n=$(N) || exit 1; done
# the whole way: hps_io and a model of Main, the DMA arbiter, the second-level cache, SDRAM
CC = $(abspath ../../rtl/cpu/cache)
FSRC = $(SRC) $(abspath ../../rtl/ka49/ka49_dma.v ../../rtl/ka49/ka49_intr.v) $(addprefix $(CC)/,mcp.sv l2_slow.sv l2_cache.sv sdram_line.sv) $(abspath ../models/sdram_chip.sv) $(addprefix $(abspath ../..)/,sys/hps_io.sv rtl/mister/hps_bytes.sv rtl/vxt/vxt_ddr_arb.v)
# Main's own disk code for +real=1, if MAIN has it
DK_MAIN := $(wildcard $(MAIN)/support/dec/dec_disk.cpp)
DKM = $(if $(DK_MAIN),$(O)/full/dkm.o)
$(O)/full/dkm.o: disk_main.cpp $(DK_MAIN)
	mkdir -p $(O)/full
	$(CXX) -O1 -w -c -D_FILE_OFFSET_BITS=64 -D_LARGEFILE64_SOURCE $(CHD_INC) $(CURDIR)/disk_main.cpp -o $@
$(O)/full/Vfull_tb: $(FSRC) full_tb.sv tb_full.cpp bootdrv.h $(DKM) | $(R)/scsi-prog.hex
	mkdir -p $(O)/full
	verilator --cc --exe --build -j 2 -O3 --x-initial unique -Wno-fatal -Wno-WIDTH -Wno-TIMESCALEMOD -Wno-PINMISSING -Wno-PROCASSWIRE -Wno-BLKANDNBLK -DCHECK \
		--top-module full_tb -Mdir $(O)/full $(FSRC) $(CURDIR)/full_tb.sv $(CURDIR)/tb_full.cpp $(abspath $(DKM)) -CFLAGS "-O2 -w $(if $(DKM),-DDISK_MAIN)" -LDFLAGS "-lpthread" -o Vfull_tb > $(O)/full/build.log 2>&1 || { grep -m9 -i error $(O)/full/build.log; exit 1; }
FN = 60
full: $(O)/full/Vfull_tb
	@cd ../.. && for s in $$(seq 1 $(SEEDS)); do $(abspath $(O))/full/Vfull_tb +seed=$$s +n=$(FN) || exit 1; done
# the same with Main's own disk code, on a card that fails
fullmain: $(O)/full/Vfull_tb
	@cd ../.. && for s in $$(seq 1 $(SEEDS)); do $(abspath $(O))/full/Vfull_tb +seed=$$s +n=$(FN) +real=1 +main=1 || exit 1; done
# kmin_cdda gives what an earlier copy of it gave: make cdda OLD=file LATE=clocks
LATE = 1
cdda:
	mkdir -p $(O)/cdda && sed 's/^module kmin_cdda/module cdda_old/' $(OLD) > $(O)/cdda/old.sv
	verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-WIDTH -GLATE=$(LATE) --top-module cdda_tb -Mdir $(O)/cdda cdda_tb.sv $(O)/cdda/old.sv ../../rtl/ka49/kmin/kmin_cdda.sv $(CURDIR)/tb_cdda.cpp > $(O)/cdda/build.log 2>&1 || { grep -m9 -i error $(O)/cdda/build.log; exit 1; }
	for s in 1 2 3 4; do $(O)/cdda/Vcdda_tb $$s 2000000 || exit 1; done
lint:
	verilator --lint-only -Wall -Wno-fatal --top-module ka49_scsi $(SRC)
.PHONY: all fw test full fullmain lint cdda
