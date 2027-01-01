# make test    the cache's tags, force hit and check bits on the KA49 board; SEEDS=, N=
# make all     every quadword, as the console ROM does it; about a minute
# make mutants planted bugs the bench must find
O = obj
K = $(abspath ../../rtl)
SRC = $(filter-out %/machine_ka49.v,$(wildcard $(K)/ka49/*.v)) $(wildcard $(K)/ka49/kmin/*.sv) $(wildcard $(K)/ka49/scsi/*.sv) $(wildcard $(K)/ka49/net/*.v) $(wildcard $(K)/ka49/snd/*.sv) \
      $(addprefix $(K)/ka49/gfx/,ka49_gfx.v gfx_mem.v gfx_scan.v vxt_spx.v vxt_spx_engine.v vxt_bt459.v vxt_vid_sync.v) $(K)/ctl/vax_uart.v ../models/ddr_model.v
SEEDS = 1 2 3 4
N = 60000
VF = --binary -j 2 -O3 --x-initial unique -Wno-fatal -Wno-lint -Wno-style -Wno-PINMISSING -Wno-TIMESCALEMOD -DMISTER -DCLKPERBIT=16 -I$(K) -I$(K)/ka49 --top-module tb_bcache
test: $(O)/Vtb_bcache
	@for s in $(SEEDS); do (cd ../.. && $(abspath $(O))/Vtb_bcache +seed=$$s +n=$(N)) > $(O)/log; grep -v '^- ' $(O)/log; grep -q '^PASS' $(O)/log || exit 1; done
all: $(O)/Vtb_bcache
	cd ../.. && $(abspath $(O))/Vtb_bcache +all=1 +n=$(N) > sim/bcache/$(O)/all.log; grep -v '^- ' sim/bcache/$(O)/all.log; grep -q '^PASS' sim/bcache/$(O)/all.log
$(O)/Vtb_bcache: $(SRC) tb_bcache.sv
	@mkdir -p $(O); verilator $(VF) -Mdir $(O) $^ > $(O)/build.log 2>&1 || { grep -m9 -i error $(O)/build.log; exit 1; }
mutants:
	python3 mutants.py
.PHONY: test all mutants
