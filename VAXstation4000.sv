//============================================================================
//  VAXstation 4000/96 (KA49) for MiSTer - emu top level.
//
//  This program is free software: you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the
//  Free Software Foundation, version 3. It is distributed WITHOUT ANY
//  WARRANTY; see the LICENSE file.
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

assign USER_OUT = '1;
assign {UART_RTS, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
assign ADC_BUS = 'Z;

assign VGA_SL = 0;
assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

assign AUDIO_S   = 1;
assign AUDIO_MIX = 0;

assign LED_POWER = 0;
assign BUTTONS   = 0;

// Status bits
//   0      reset
//   2:1    memory: 128, 64, 32, 16 MB; no more than the SDRAM module has
//   3      console: screen and keyboard, serial line 3 (the MiSTer's UART)
//   4      the tests after the console's start
//   5      LED code in the picture (5, 14:13, 17: debug builds only)
//   6      direct video: 72, 66 Hz
//   11:7   time zone of the MiSTer's clock
//   12     halt
//   14:13  fault finding: 1 pipeline off, 2 translation buffer off
//   17     send the trace on the serial line
//   19     floppy write-protected
//   22:20  network: off, eth0, eth1, wlan0, tap0, macvlan
//   23     disk swap guard: on, off
//   25:24  beeper volume: normal, low (-12 dB), off, high (+6 dB)
//   27:26  CD audio volume: -12, -6, 0, -18 dB
//   29:28  model: 96, 90A, 90
//   30     modem port: off, network
//   32:31  its lines: raw, raw and TCP, dial-out, answer
//   33     keyboard lights in the picture
//   34     scale: normal, V-integer
//   122:121 aspect ratio
`include "build_id.v"
// What needs a reset after a change: model, network, self-test, console, memory
localparam [127:0] RESET_MASK = 128'h3070_001E;
localparam CONF_STR = {
	"VAXstation4000;DSK31000000,CD4,UART9600;",
	"O[29:28],Model,96 (100 MHz),90A (83 MHz),90 (71 MHz);",
	"O[2:1],Memory,128 MB,64 MB,32 MB,16 MB;",
	"-;",
	"SC7,NVR,NVRAM;",
	"SC0,IMGHDARAW,SCSI 0 disk;",
	"SC1,IMGHDARAW,SCSI 1 disk;",
	"S4,ISOIMGBINCUECHD,SCSI 4 CD-ROM;",
	"SC5,TAP,SCSI 5 tape;",
	"O[22:20],Network interface,Off,eth0,eth1,wlan0,tap0,macvlan;",
	"-;",
	"P4,More SCSI devices;",
	"P1,System;",
	"P3,Audio & Video;",
	"P2,BIOS;",
	"HFR[0],Reset;",
	"hFR[0],Apply and reset;",

	"P4SC2,IMGHDARAW,SCSI 2 disk;",
	"P4SC3,IMGHDARAW,SCSI 3 disk;",
	"P4SC6,IMGDSKIMA,SCSI 7 floppy;",

	"P1O[3],Console,Display,Serial port;",
	"d2P1O[30],Modem port,Off,Network;",
	"d2P1O[32:31],Net lines,Raw,Raw+TCP,Dial-out,Answer;",
	"P1-;",
	"P1O[11:7],Time zone,As-is,UTC-1,UTC-2,UTC-3,UTC-4,UTC-5,UTC-6,UTC-7,UTC-8,UTC-9,UTC-10,UTC-11,UTC-12,UTC+1,UTC+2,UTC+3,UTC+4,UTC+5,UTC+6,UTC+7,UTC+8,UTC+9,UTC+10,UTC+11,UTC+12,UTC+13,UTC+14;",
	"P1O[23],Disk swap guard,On,Off;",
	"P1O[19],Floppy,Writable,Protected;",
	"P1-;",
	"P1O[4],Self-test,Short,Full;",
	"h1P1-,Short: VMS has no display;",
	"P1T[12],Halt;",
`ifdef DEBUG_ROWS
	"P1O[5],LED code,Off,On;",
	"P1O[14:13],Fault finding,Off,Pipeline off,TB off,Both off;",
	"P1T[17],Send trace;",
`endif
	"P3O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	"P3O[34],Scale,Normal,V-Integer;",
	"H0P3O[6],Direct video,72 Hz,66 Hz;",
	"P3O[33],Keyboard LEDs,Off,On;",
	"P3-;",
	"P3O[25:24],Beeper volume,Normal,Low,Off,High;",
	"P3O[27:26],CD audio volume,-12 dB,-6 dB,0 dB,-18 dB;",
	"P2FC1,ROMBIN,Console ROM;",
	"P2FC2,ROMBIN,Graphics ROM;",
	"P2FC3,ROMBIN,Keyboard ROM;",
	"v,1;",
	"I,Disk changed: Reset to continue;",
	"V,v",`BUILD_DATE
};

wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;
wire  [24:0] ps2_mouse;
wire   [3:0] kbd_leds;      // LK401: Wait, Compose, Lock, Hold
wire         direct_video, vtnetd, pending;
wire         ioctl_download, ioctl_wr, ioctl_wait;
wire  [15:0] ioctl_index;
wire  [26:0] ioctl_addr;
wire   [7:0] ioctl_dout;
wire         w_wr, w_wait;             // hps_io's 16-bit words
wire  [26:0] w_addr;
wire  [15:0] w_dout, w_sdout, w_sdin;
wire  [12:0] w_saddr;
wire         w_swr;
wire  [15:0] sdram_sz;
wire  [64:0] rtc;

// block devices: 0-5 the SCSI IDs, 6 the floppy, ID 7, and 7 the NVRAM. Bit 7
// also tells that a mount of another slot is read-only: alone, it is slot 7's,
// whose own flag is lost
wire   [7:0] img_mounted;
wire         img_readonly;
wire         m7 = img_mounted == 8'h80;
reg          fd_last = 0;              // the last mount was the floppy's
always @(posedge clk_sys) if (|img_mounted) fd_last <= img_mounted[6];
wire         disk_held;
wire  [63:0] img_size;
wire  [31:0] sc_lba, cd_lba;
wire   [5:0] sc_cnt, cd_cnt;
wire   [7:0] sc_din, nv_din;
wire   [7:0] sd_rd, sd_wr, sd_ack;
wire  [13:0] sd_buff_addr;
wire   [7:0] sd_buff_dout;
wire         sd_buff_wr;

hps_io #(.CONF_STR(CONF_STR), .WIDE(1), .VDNUM(8), .CONF_STR_BRAM(1)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(),

	.buttons(buttons),
	.status(status),
	// 1: the ROM leaves the graphics out with the serial console and the short test
	// 2: vt-netd answers
	// 15: a change waits for a reset
	.status_menumask({pending, 12'd0, vtnetd, status[3] & ~status[4], ~direct_video}),
	.direct_video(direct_video),
	.sdram_sz(sdram_sz),
	.RTC(rtc),
	// Main drops the message while the menu is open: again at each close
	.info_req(disk_held & ~OSD_STATUS),
	.info(8'd1),

	.ps2_key(ps2_key),
	.ps2_mouse(ps2_mouse),
	// Lock, Compose, Hold on Caps, Num, Scroll
	.ps2_kbd_led_use(3'b111),
	.ps2_kbd_led_status({kbd_leds[3], kbd_leds[1], kbd_leds[2]}),

	.ioctl_download(ioctl_download),
	.ioctl_index(ioctl_index),
	.ioctl_wr(w_wr),
	.ioctl_addr(w_addr),
	.ioctl_dout(w_dout),
	.ioctl_wait(w_wait),

	.img_mounted(img_mounted),
	.img_readonly(img_readonly),
	.img_size(img_size),
	.sd_lba('{sc_lba, sc_lba, sc_lba, sc_lba, cd_lba, sc_lba, sc_lba, 32'd0}),
	.sd_blk_cnt('{sc_cnt, sc_cnt, sc_cnt, sc_cnt, cd_cnt, sc_cnt, sc_cnt, 6'd0}),
	.sd_rd(sd_rd),
	.sd_wr(sd_wr),
	.sd_ack(sd_ack),
	.sd_buff_addr(w_saddr),
	.sd_buff_dout(w_sdout),
	.sd_buff_din('{w_sdin, w_sdin, w_sdin, w_sdin, w_sdin, w_sdin, w_sdin, w_sdin}),
	.sd_buff_wr(w_swr)
);

hps_bytes hps_bytes
(
	.clk(clk_sys),
	.w_wr(w_wr), .w_addr(w_addr), .w_data(w_dout), .w_wait(w_wait),
	.sd_ack(sd_ack), .sdw_addr(w_saddr), .sdw_dout(w_sdout), .sdw_wr(w_swr), .sdw_din(w_sdin),
	.b_wr(ioctl_wr), .b_addr(ioctl_addr), .b_data(ioctl_dout), .b_wait(ioctl_wait),
	.sd_addr(sd_buff_addr), .sd_dout(sd_buff_dout), .sd_wr(sd_buff_wr), .sd_din({nv_din, {7{sc_din}}})
);

///////////////////////   CLOCKS   ///////////////////////////////

wire clk_sys;      // 50 MHz
wire clk_100;      // its edges on those of clk_sys
wire pll_locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_sys),
	.outclk_1(clk_100),
	.locked(pll_locked)
);

wire clk_pix;
gfx_pixclk pixclk
(
	.clk_50(CLK_50M),
	.direct(direct_video),
	.hz72(~status[6]),
	.clk_pix(clk_pix),
	.locked()
);

///////////////////////   RESET, OPTIONS   ///////////////////////

reg [1:0] lock_s = 0;
reg [7:0] rst_cnt = 0;
reg       rst_mem = 1;
always @(posedge clk_sys) begin
	lock_s <= {lock_s[0], pll_locked};
	if (!lock_s[1]) begin
		rst_cnt <= 0;
		rst_mem <= 1;
	end else if (rst_cnt != 8'hFF)
		rst_cnt <= rst_cnt + 1'd1;
	else
		rst_mem <= 0;
end

// boot0-2.rom arrive after the picks of the BIOS page: a picked ROM stays.
// A pick resets the machine
wire       pick   = ioctl_index[5:0] >= 6'd1 && ioctl_index[5:0] <= 6'd3;
reg  [3:0] picked = 0;
wire       rom_on = ioctl_download && !(ioctl_index[5:0] == 0 && picked[ioctl_index[7:6]]);
always @(posedge clk_sys)
	if (ioctl_download && ioctl_wr && pick) picked[ioctl_index[1:0] - 2'd1] <= 1;

reg [1:0] reset_s = 2'b11;
reg       rst_sys = 1;
reg       halt_d = 0, halt = 0;
always @(posedge clk_sys) begin
	reset_s <= {reset_s[0], RESET};
	rst_sys <= reset_s[1] | status[0] | buttons[1] | (ioctl_download & pick);
	halt_d  <= status[12];
	halt    <= status[12] & ~halt_d;
end

// The machine takes these options only in reset: at a user reset, up to the
// first console ROM, and while one of the two board ROMs loads
wire       rom_dl = ioctl_download && (ioctl_index[5:0] == 6'd1 || ioctl_index[5:0] == 6'd2 ||
                    ioctl_index[7:0] == 8'h00 || ioctl_index[7:0] == 8'h40);
reg        rom_d = 0, ran = 0;
wire [1:0] mem_want = ~status[2:1];                            // 16 MB << n
wire [1:0] mem_max  = sdram_sz[1:0] == 0 ? 2'd1 : sdram_sz[1:0]; // size unknown: 32 MB, the smallest module
reg  [1:0] mem_opt = 0;
reg        con_ser = 0, full_test = 0;
reg  [1:0] slow = 0;
reg [127:0] applied = 0;
assign pending = (status & RESET_MASK) != applied;
always @(posedge clk_sys) begin
	rom_d <= rom_dl;
	if (rom_d && !rom_dl) ran <= 1;
	if (rst_sys || rom_dl || !ran) begin
		mem_opt   <= mem_want > mem_max ? mem_max : mem_want;
		con_ser   <= status[3];
		full_test <= status[4];
		slow      <= status[29:28];
		applied   <= status & RESET_MASK;
	end
end

///////////////////////   SDRAM   ///////////////////////////////

wire [15:0] sd_dq_o;
wire        sd_dq_oe;
assign SDRAM_DQ  = sd_dq_oe ? sd_dq_o : 16'hZZZZ;
assign SDRAM_CKE = 1'b1;

// the chip's clock: clk_100 inverted
altddio_out
#(
	.extend_oe_disable("OFF"),
	.intended_device_family("Cyclone V"),
	.invert_output("OFF"),
	.lpm_hint("UNUSED"),
	.lpm_type("altddio_out"),
	.oe_reg("UNREGISTERED"),
	.power_up_high("OFF"),
	.width(1)
)
sdramclk_ddr
(
	.datain_h(1'b0),
	.datain_l(1'b1),
	.outclock(clk_100),
	.dataout(SDRAM_CLK),
	.aclr(1'b0),
	.aset(1'b0),
	.oe(1'b1),
	.outclocken(1'b1),
	.sclr(1'b0),
	.sset(1'b0)
);

///////////////////////   MACHINE   //////////////////////////////

`ifdef DEBUG_ROWS
localparam DEBUG = 1;
`else
localparam DEBUG = 0;
`endif

wire        h_we, h_seed, h_chg, h_ywe;
wire  [5:0] h_addr;
wire  [7:0] h_wd, h_rd, h_ywd;
wire [54:0] h_time;
nvram_file nvram
(
	.clk(clk_sys), .rst(rst_mem), .rtc(rtc), .tz(status[11:7]),
	.img_mounted(m7), .img_readonly(1'b0), .img_size(img_size),
	.sd_rd(sd_rd[7]), .sd_wr(sd_wr[7]), .sd_ack(sd_ack[7]), .sd_buff_addr(sd_buff_addr),
	.sd_buff_dout(sd_buff_dout), .sd_buff_wr(sd_buff_wr), .sd_buff_din(nv_din),
	.h_we(h_we), .h_addr(h_addr), .h_wd(h_wd), .h_rd(h_rd), .h_seed(h_seed), .h_time(h_time), .nv_chg(h_chg), .y_we(h_ywe), .y_wd(h_ywd)
);

wire  [7:0] leds, r, g, b;
wire        de, hs, vs;
wire [15:0] audio_l, audio_r;
wire        nc_rd, nc_wr;

wire [47:0] niaddr, main_mac;
wire        net_ok, main_mac_ok;
net_mac net_mac
(
	.clk(clk_sys), .rst(rst_mem), .run(ran & ~rst_sys & ~rom_dl), .hold(rst_sys), .iface(status[22:20]),
	.main_mac_ok(main_mac_ok), .main_mac(main_mac), .mac(niaddr), .ok(net_ok)
);

// line 2: off, raw, raw and TCP, dial-out, answer
reg   [3:0] modem_mode;
always @(posedge clk_sys) modem_mode <= !status[30] ? 4'd0 : status[32] ? {3'd0, status[31]} + 4'd1 : {status[31], 3'd3};

assign DDRAM_CLK = clk_sys;

wire        ddr_busy, ddr_rdy, ddr_rd, ddr_we;
wire  [7:0] ddr_bc, ddr_be;
wire [28:0] ddr_addr;
ddr_guard ddr_guard
(
	.clk(clk_sys), .rst(rst_mem), .reset_in(RESET),
	.u_busy(ddr_busy), .u_burstcnt(ddr_bc), .u_addr(ddr_addr), .u_dout_ready(ddr_rdy), .u_rd(ddr_rd), .u_be(ddr_be), .u_we(ddr_we),
	.ddr_busy(DDRAM_BUSY), .ddr_burstcnt(DDRAM_BURSTCNT), .ddr_addr(DDRAM_ADDR), .ddr_dout_ready(DDRAM_DOUT_READY),
	.ddr_rd(DDRAM_RD), .ddr_be(DDRAM_BE), .ddr_we(DDRAM_WE)
);

machine_ka49 #(.TRACE(DEBUG ? 9600 : 0)) machine
(
	.clk(clk_sys), .clk100(clk_100), .rst_mem(rst_mem), .rst_sys(rst_sys),

	.ioctl_download(rom_on), .ioctl_index(ioctl_index), .ioctl_wr(ioctl_wr), .ioctl_addr(ioctl_addr),
	.ioctl_dout(ioctl_dout), .ioctl_wait(ioctl_wait),

	.mem_opt(mem_opt), .con_ser(con_ser), .full_test(full_test), .halt_osd(halt),
	.fast_en(!DEBUG || !status[13]), .slow(slow), .tb_off(DEBUG && status[14]), .trace_send(DEBUG && status[17]),
	.niaddr(niaddr), .net_if(status[22:20]), .net_ok(net_ok), .main_mac_ok(main_mac_ok), .main_mac(main_mac),

	.ps2_key(ps2_key), .ps2_mouse(ps2_mouse), .osd_open(OSD_STATUS),
	.uart_rxd(UART_RXD), .uart_txd(UART_TXD), .modem_mode(modem_mode), .vtnetd(vtnetd),

	.nv_we(h_we), .nv_addr(h_addr), .nv_din(h_wd), .nv_dout(h_rd), .nv_seed(h_seed), .nv_time(h_time), .nv_ywe(h_ywe), .nv_ywd(h_ywd), .nv_chg(h_chg),

	.img_mounted({img_mounted[6], 1'b0, img_mounted[5:0]}), .img_readonly(img_readonly | fd_last & status[19]), .img_size(img_size),
	.disk_guard(~status[23]), .disk_held(disk_held),
	.sd_lba(sc_lba), .cd_lba(cd_lba), .sd_blk_cnt(sc_cnt), .cd_blk_cnt(cd_cnt), .sd_rd({sd_rd[6], nc_rd, sd_rd[5:0]}), .sd_wr({sd_wr[6], nc_wr, sd_wr[5:0]}), .sd_ack({sd_ack[6], 1'b0, sd_ack[5:0]}),
	.sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_din(sc_din), .sd_buff_wr(sd_buff_wr),

	.sd_a(SDRAM_A), .sd_ba(SDRAM_BA), .sd_ncs(SDRAM_nCS), .sd_nras(SDRAM_nRAS), .sd_ncas(SDRAM_nCAS), .sd_nwe(SDRAM_nWE),
	.sd_dqml(SDRAM_DQML), .sd_dqmh(SDRAM_DQMH), .sd_dq_o(sd_dq_o), .sd_dq_oe(sd_dq_oe), .sd_dq_i(SDRAM_DQ),

	.ddr_busy(ddr_busy), .ddr_burstcnt(ddr_bc), .ddr_addr(ddr_addr), .ddr_dout(DDRAM_DOUT),
	.ddr_dout_ready(ddr_rdy), .ddr_rd(ddr_rd), .ddr_we(ddr_we), .ddr_din(DDRAM_DIN), .ddr_be(ddr_be),

	.clk_pix(clk_pix), .vid_direct(direct_video), .vid_hz72(~status[6]),
	.vid_r(r), .vid_g(g), .vid_b(b), .vid_hs(hs), .vid_vs(vs), .vid_de(de),

	.audio_l(audio_l), .audio_r(audio_r), .vol_bell(status[25:24]), .vol_cd(status[27:26]), .mic(16'd0), .leds(leds), .kbd_leds(kbd_leds)
);

vid_size vid_size
(
	.ar(status[122:121]), .normal(~status[34]), .hdmi_width(HDMI_WIDTH), .hdmi_height(HDMI_HEIGHT),
	.arx(VIDEO_ARX), .ary(VIDEO_ARY)
);

assign CLK_VIDEO = clk_pix;
assign CE_PIXEL  = 1'b1;
vid_ovl #(.CODE(DEBUG)) vid_ovl
(
	.clk(clk_pix), .code_en(status[5]), .code(leds), .kbd_en(status[33]), .kbd(kbd_leds),
	.r(r), .g(g), .b(b), .hs(hs), .vs(vs), .de(de),
	.r_o(VGA_R), .g_o(VGA_G), .b_o(VGA_B), .hs_o(VGA_HS), .vs_o(VGA_VS), .de_o(VGA_DE)
);

assign AUDIO_L = audio_l;
assign AUDIO_R = audio_r;

// USER: one of the board's LEDs is lit; DISK: a transfer
assign LED_USER = |leds;
assign LED_DISK = {1'b0, |sd_ack | ioctl_download};

endmodule
