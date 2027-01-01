# make test: what is drawn over the picture; make mut: the same with planted bugs, each must fail
O    ?= obj
RTL  ?= ../../rtl
SLOT ?=
SRC = $(addprefix $(RTL)/,mister/vid_ovl.v mister/led_code.v lk201/lk_led_ovl.sv ka49/gfx/gfx_scan.v ka49/gfx/vxt_vid_sync.v) ovl_top.v
test: $(O)/tb_ovl size
	$(SLOT) $(O)/tb_ovl $(PPM)
$(O)/tb_ovl: $(SRC) tb_ovl.cpp
	mkdir -p $(O)
	$(SLOT) verilator --cc --exe --build -j 2 -O3 -Wno-fatal -Wno-lint -Wno-style -CFLAGS "-O2 -w" --top-module ovl_top -Mdir $(O) -o tb_ovl $(abspath $(SRC) tb_ovl.cpp) > $(O)/log 2>&1 || (tail -20 $(O)/log; false)
size:               # the picture's size on HDMI
	mkdir -p $(O)/size
	$(SLOT) verilator --cc --exe --build -Wall --Mdir $(O)/size -o tb_size $(abspath $(RTL)/mister/vid_size.v tb_size.cpp) > $(O)/size/log 2>&1 || (tail -20 $(O)/size/log; false)
	$(O)/size/tb_size
define bug
	rm -rf obj_$(1); mkdir -p obj_$(1); cp -r ../../rtl/mister ../../rtl/lk201 obj_$(1); mkdir -p obj_$(1)/ka49; cp -r ../../rtl/ka49/gfx obj_$(1)/ka49
	sed -i '$(3)' obj_$(1)/mister/$(2); ! cmp -s obj_$(1)/mister/$(2) ../../rtl/mister/$(2)
	$(MAKE) O=obj_$(1)/o RTL=obj_$(1) obj_$(1)/o/tb_ovl
	! $(SLOT) obj_$(1)/o/tb_ovl > obj_$(1)/out; grep -q FAIL obj_$(1)/out && tail -3 obj_$(1)/out
endef
mut: mut_lamp mut_place mut_de mut_size
mut_lamp:           # Hold and Wait changed over
	$(call bug,lamp,vid_ovl.v,s/kbd\[i & 3\]/kbd[3 - (i \& 3)]/)
mut_place:          # the code where the lights are
	$(call bug,place,led_code.v,s/BY = H - 11.d128/BY = H - 11'"'"'d64/)
mut_de:             # DE past the lights
	$(call bug,de,vid_ovl.v,s/de_o = ~l_hb/de_o = c_de/)
mut_size:           # pixel for pixel on 720 lines too
	rm -rf obj_size; mkdir -p obj_size/mister; sed "s/hdmi_height >= 12'd1024/hdmi_height >= 12'd720/" ../../rtl/mister/vid_size.v > obj_size/mister/vid_size.v
	! cmp -s obj_size/mister/vid_size.v ../../rtl/mister/vid_size.v
	! $(MAKE) O=obj_size/o RTL=obj_size size > obj_size/out 2>&1; grep FAIL obj_size/out
clean:
	rm -rf obj obj_*
.PHONY: test size mut mut_size mut_lamp mut_place mut_de
