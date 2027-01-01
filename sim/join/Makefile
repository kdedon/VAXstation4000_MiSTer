# The two CPUs joined, on the CPU bench: as an r-vax system on a chip (obj/soc), or
# with NVAX=1 as an NVAX (obj/nvax), each with its microcode in run/rtl.
# C: another copy of rtl/cpu
C = ../../rtl/cpu
S = $(C)/micro
F = $(C)/fast
M = ../micro
# NOMON=1: without the debug monitor, as the machine builds it
O = obj/$(if $(NVAX),nvax,soc)$(if $(NOMON),_nomon)
RV = div.v ucode.v intrpt.v intclk.v constx.v consrx.v cons86.v console.v argdecode.v alu.v vcache.v decunit.v fpunit.v cmdecode.v
SRC = $(addprefix $(S)/,$(RV)) $(addprefix $(C)/join/,cpu.v mmu.v code_pages.sv vax_join.sv) $(C)/cache/mcp.sv \
      $(addprefix $(F)/,fx_core.sv fe_fetch.sv fe_walk.sv fx_int.sv fx_load.sv fx_md.sv fx_pace.sv) \
      $(addprefix $(M)/cpu_tb/,vax_sbi.v vax_uba.v vax_mba.v vax_rp07.v vax_io.v ubdev.v) tb/tb_join.sv
UC = $(addprefix $(S)/,ucode.def ucode.v aluops.vh mkucode.awk)
V = verilator --cc --exe --build -j $(JOBS) -O3 -Wno-fatal -Wno-WIDTH -Wno-TIMESCALEMOD -DMISTER -DCLKPERBIT=16 -DCHECK \
    -I$(C)/join -I$(S) -I$(F) --top-module tb_join $(if $(NVAX),-GNVAX=1) $(if $(NOMON),-GMONITOR=0)
JOBS = 2
A = python3 ../../tools/vasm.py
# microcode that fails half way must not count as built
.DELETE_ON_ERROR:
bench: $(O)/Vtb_join $(O)/run/rtl/uc-insn.hex
$(O)/Vtb_join: $(SRC) $(C)/join/join_ops.vh tb/tb_join.cpp tb/pub.vlt $(O)/run/rtl/uc-insn.hex
	mkdir -p $(O)
	$(V) -I$(O)/run/rtl -Mdir $(O) tb/pub.vlt $(SRC) $(CURDIR)/tb/tb_join.cpp \
	  -CFLAGS "-O3 -w -fno-strict-aliasing -I$(abspath $(M))" -o Vtb_join > $(O)/build.log 2>&1 || { grep -m20 -i error $(O)/build.log; exit 1; }
$(O)/run/rtl/uc-insn.hex $(O)_sys/run/rtl/uc-insn.hex: $(UC)
	mkdir -p $(@D) && cp $(UC) $(@D)/ && cd $(@D) && awk $(if $(NVAX),-v NVAX=1) -f mkucode.awk > /dev/null
	python3 -I ../../tools/split_ucstep.py $(@D)/uc-step.hex $(@D)
# the same on the second-level cache and the SDRAM
sys: $(O)_sys/Vtb_join $(O)_sys/run/rtl/uc-insn.hex
SM = $(C)/join/cpu_top.sv $(addprefix $(C)/cache/,l2_cache.sv l2_slow.sv sdram_line.sv) ../models/sdram_chip.sv ../../rtl/ka49/ka49_timer.v
$(O)_sys/Vtb_join: $(SRC) $(SM) $(C)/join/join_ops.vh tb/tb_join.cpp tb/pub.vlt tb/pub_sys.vlt $(O)_sys/run/rtl/uc-insn.hex
	mkdir -p $(O)_sys
	$(V) -DSYS -I$(O)_sys/run/rtl -Mdir $(O)_sys tb/pub.vlt tb/pub_sys.vlt $(SRC) $(SM) $(CURDIR)/tb/tb_join.cpp \
	  -CFLAGS "-O3 -w -DSYS -fno-strict-aliasing -I$(abspath $(M))" -o Vtb_join > $(O)_sys/build.log 2>&1 || { grep -m20 -i error $(O)_sys/build.log; exit 1; }
$(C)/join/join_ops.vh: $(C)/join/gen_ops.py $(F)/gen_ctl.py
	python3 $<
# a device writes what the program reads, on both benches; the same above 32 MB;
# both write the same lines; a device reads what was just stored (NVAX=1)
dma: dmabox dmahigh dmaline $(if $(filter 1,$(NVAX)),dmabell)
dmabox: bench sys
	$(A) tb/dma.s -o $(O)/dma.bin > /dev/null
	for b in $(abspath $(O) $(O)_sys); do cd $$b/run || exit 1; for p in 1000 1800; do for s in 1 2 3; do \
	  BOX=1 DMA=$$((s * 60 - 60)) SEED=$$s ../Vtb_join $(abspath $(O))/dma.bin 1000 $$p 8000000 | grep -c "^R8 00000000\|^R9 0000012C\|^HALT 6\|FAIL" | grep -qx 3 && echo "PASS dma $$b $$p $$s" || { echo "FAIL dma $$b $$p $$s"; exit 1; }; done; done; done
dmahigh: sys
	$(A) tb/dma.s -o $(O)_sys/dma.bin > /dev/null
	cd $(O)_sys/run && for s in 1 2 3; do MEM=128 BOXAT=0x5000000 BOX=1 DMA=$$((s * 60 - 60)) SEED=$$s ../Vtb_join ../dma.bin 1000 1900 8000000 | \
	  grep -c "^R8 00000000\|^R9 0000012C\|^HALT 6\|FAIL" | grep -qx 3 && echo "PASS dma above 32 MB $$s" || { echo "FAIL dma above 32 MB $$s"; exit 1; }; done
dmaline: sys
	$(A) tb/dmaline.s -o $(O)_sys/dmaline.bin > /dev/null
	cd $(O)_sys/run && for j in $(HOW); do for s in 1 2 3; do JOIN=$$j LINES=1 DMA=$$((s * 100)) SEED=$$s ../Vtb_join ../dmaline.bin 1000 1000 8000000 | \
	  grep -c "^R8 00000000\|^R11 00000000\|^HALT 6\|FAIL" | grep -qx 3 && echo "PASS dma shared lines $$j $$s" || { echo "FAIL dma shared lines $$j $$s"; exit 1; }; done; done
.PHONY: dmabell
dmabell: sys
	$(A) tb/dmabell.s -o $(O)_sys/dmabell.bin > /dev/null
	cd $(O)_sys/run && for j in $(HOW); do for s in 1 2 3; do for b in 1 2; do JOIN=$$j BELL=$$b SEED=$$s ../Vtb_join ../dmabell.bin 1000 1000 8000000 > bell.txt; \
	  grep FAIL bell.txt; grep -c "^400 blocks\|^HALT 6\|FAIL" bell.txt | grep -qx 2 && echo "PASS dma after a store $$j $$s $$b" || { echo "FAIL dma after a store $$j $$s $$b"; exit 1; }; done; done; done
HOW = fast old rand
# strings interrupted again after every number of clocks: each resume does a step; wants REFSIM
strstep: bench
	for j in $(HOW); do rm -f $(O)/step.txt; FPDIRQ=0:150 FPDOUT=$(CURDIR)/$(O)/step.txt B=$(O)/Vtb_join V=1 RUNBENCH=1 sh run.sh $$j -- ../../tests/mmu/t143_strstep.s || exit 1; \
	  cat $(O)/step.txt; ! grep -v "; 0 without" $(O)/step.txt || exit 1; done
pages:
	mkdir -p obj/pg
	verilator --cc --exe --build -j $(JOBS) -O2 -Wno-fatal -DCHECK -GRX=15 --top-module code_pages -Mdir obj/pg $(C)/join/code_pages.sv $(CURDIR)/tb/tb_pages.cpp > obj/pg/build.log 2>&1
	obj/pg/Vcode_pages 1 3000000 && obj/pg/Vcode_pages 2 3000000
# speed of ../fast/perf/nbmix.s, mapped, on the cache and the SDRAM: cold, then again
nbmix: sys
	sed 's/^done:.*halt/done:	jmp	@#^x300200/' ../fast/perf/nbmix.s > $(O)_sys/nb.s
	$(A) $(O)_sys/nb.s -o $(O)_sys/nb.bin > /dev/null && $(A) tb/nbmap.s -o $(O)_sys/map.bin > /dev/null
	python3 -c "a, m = (open('$(O)_sys/' + n, 'rb').read() for n in ('nb.bin', 'map.bin')); open('$(O)_sys/nbm.bin', 'wb').write(a.ljust(0x2FF000, b'\0') + m)"
	cd $(O)_sys/run && MARK=1000 ../Vtb_join ../nbm.bin 1000 300000 9000000 > nb.txt; grep "MARK\|CLOCKS\|FAIL" nb.txt; ! grep -q FAIL nb.txt
# the console ROM's measure of the CPU's speed, NVAX=1: passes in 1 ms, from 1,600 a 4000/96, from 1,300 a 90A
icrloop: sys
	$(A) tb/icrloop.s -o $(O)_sys/icrloop.bin > /dev/null
	python3 tb/icrloop.py $(O)_sys
mmu:
	mkdir -p obj/mmu
	verilator --cc --exe --build -j $(JOBS) -O2 -Wno-fatal -Wno-WIDTH -Wno-TIMESCALEMOD -I$(C)/join -I$(S) --top-module mmu -Mdir obj/mmu $(C)/join/mmu.v $(CURDIR)/tb/tb_mmu.cpp > obj/mmu/build.log 2>&1
	obj/mmu/Vmmu 1 300000 && obj/mmu/Vmmu 2 300000
mutants:
	python3 tb/mutants.py obj
.PHONY: strstep icrloop bench sys dma dmabox dmahigh dmaline pages nbmix mmu mutants
