# The pipeline alone: unit benches, and fx_core against its model.
F = ../../rtl/cpu/fast
O = obj/
V = verilator --cc --exe --build -j 2 -O2 -Wno-fatal -I$(F)
CORE = $(addprefix $(F)/,fx_core.sv fe_fetch.sv fe_walk.sv fx_int.sv fx_load.sv fx_md.sv fx_pace.sv)
P = calls stores strings smc ports pops ipr quad field parse defer callfar callmove overlap pushm bits bitsm cmpc5
$(shell mkdir -p $(O))
gen:
	python3 $(F)/gen_optags.py && python3 $(F)/gen_ctl.py
walk: gen
	$(V) -Mdir $(O)walk --top-module fe_walk $(F)/fe_walk.sv $(CURDIR)/tb/tb_walk.cpp >/dev/null
	python3 tb/gen_walk.py 1 1500 $(O)walk/v1.txt && python3 tb/gen_walk.py 2 1500 $(O)walk/v2.txt
	$(O)walk/Vfe_walk $(O)walk/v1.txt 0 && $(O)walk/Vfe_walk $(O)walk/v2.txt 1
int:
	$(V) -Mdir $(O)int --top-module fx_int $(F)/fx_int.sv $(CURDIR)/tb/tb_int.cpp >/dev/null
	$(O)int/Vfx_int 1 && $(O)int/Vfx_int 2
load:
	$(V) -Mdir $(O)load -DCHECK --top-module fx_load $(F)/fx_load.sv $(CURDIR)/tb/tb_load.cpp >/dev/null
	$(O)load/Vfx_load 1 && $(O)load/Vfx_load 2
fetch:
	$(V) -GIX=4 -GG=2 -Mdir $(O)fetch -DCHECK --top-module fe_fetch $(F)/fe_fetch.sv $(CURDIR)/tb/tb_fetch.cpp >/dev/null
	$(O)fetch/Vfe_fetch 1 2000000 && $(O)fetch/Vfe_fetch 2 2000000
md:
	$(V) -Mdir $(O)md --top-module fx_md $(F)/fx_md.sv $(CURDIR)/tb/tb_md.cpp >/dev/null
	$(O)md/Vfx_md
bench: gen
	$(V) -DCHECK -Mdir $(O)core --top-module fx_core $(CORE) $(CURDIR)/tb/tb_core.cpp >/dev/null
seeds:
	B=$(O)core/Vfx_core sh tb/run_core.sh 1 40 100000
# sites that share entries, with changing procedures
callseeds:
	B=$(O)core/Vfx_core sh tb/run_calls.sh 30
progs:
	for p in $(P); do python3 ../../tools/vasm.py tb/$$p.s -o $(O)core/$$p.bin >/dev/null && for l in 4 0 20 -1; do LAT=$$l $(O)core/Vfx_core -p $(O)core/$$p.bin 1000 || exit 1; done; done
core:
	$(MAKE) bench && $(MAKE) seeds && $(MAKE) progs && $(MAKE) callseeds
.PHONY: gen walk fetch int load md bench seeds callseeds progs core
