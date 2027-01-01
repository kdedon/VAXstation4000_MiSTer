// The CPU side (cpu_mem) in a VAXstation 4000/90 class machine, below the
// MiSTer framework.
//
//    board_ka49   address map, registers, timer, interrupts, clock, serial
//                 lines
//    ka49_load    HPS download of the 512 KB console ROM (boot0.rom, or OSD
//                 index 1); the CPU runs once one is loaded. boot1.rom (index
//                 0x40) or OSD index 2: the graphics option ROM. boot2.rom
//                 (0x80) or OSD index 3: the 4 KB LK401 ROM
//    vxt_kbd401   line 0: an LK401, its 8051 running the LK401 ROM
//    vxt_dmouse   line 1: the USB mouse as a VSXXX mouse
//    net_line     line 2: vt-netd's ring in DDRAM
//    line 3       the MiSTer UART; ka49_trace borrows it to tell what happened last
`default_nettype none
module machine_ka49 #(
	parameter CLK_HZ = 50000000,
	parameter TRACE = 9600,                 // its bits per second; 0: left out
	parameter [28:0] DISK_DW = 29'h0620_0000 // the disks' blocks: byte 31000000, the address in CONF_STR
) (
	input  wire        clk,                 // 50 MHz
	input  wire        clk100,              // edges aligned with clk
	input  wire        rst_mem,             // power-up reset (PLL not locked)
	input  wire        rst_sys,             // user reset (OSD, button)

	// HPS download
	input  wire        ioctl_download,
	input  wire [15:0] ioctl_index,
	input  wire        ioctl_wr,
	input  wire [26:0] ioctl_addr,
	input  wire  [7:0] ioctl_dout,
	output wire        ioctl_wait,

	// options
	input  wire  [1:0] mem_opt,             // 16, 32, 64, 128 MB
	input  wire        con_ser,             // console on line 3
	input  wire        full_test,
	input  wire        halt_osd,            // one clock: halt button
	input  wire        fast_en,             // 0: the microcoded CPU alone
	input  wire  [1:0] slow,                // the model: 0 a 96, 1 a 90A, 2 a 90; changes in reset only
	input  wire        tb_off,              // no translation buffer
	input  wire        trace_send,          // rising edge: send the trace on uart_txd
	input  wire [47:0] niaddr,
	input  wire  [2:0] net_if,              // network: 0 off, 1 eth0, 2 eth1, 3 wlan0, 4 tap0, 5 macvlan
	input  wire        net_ok,              // niaddr is settled; the CPU waits for it
	output wire        main_mac_ok,
	output wire [47:0] main_mac,            // the address Main uses

	input  wire [10:0] ps2_key,
	input  wire [24:0] ps2_mouse,
	input  wire        osd_open,
	input  wire        uart_rxd,
	output wire        uart_txd,
	input  wire  [3:0] modem_mode,          // line 2: net_line's mode
	output wire        vtnetd,              // vt-netd answers

	// clock and NVRAM, host side
	input  wire        nv_we,
	input  wire  [5:0] nv_addr,
	input  wire  [7:0] nv_din,
	output wire  [7:0] nv_dout,
	input  wire        nv_seed,
	input  wire [54:0] nv_time,
	output wire        nv_ywe,
	output wire  [7:0] nv_ywd,
	output wire        nv_chg,

	// disks and CD-ROM: hps_io, lane = SCSI ID
	input  wire  [7:0] img_mounted,
	input  wire        img_readonly,
	input  wire [63:0] img_size,
	input  wire        disk_guard,          // stop the CPU when a used disk gets another image
	output wire        disk_held,
	output wire [31:0] sd_lba, cd_lba,      // cd_*: lane 4's, the CD's
	output wire  [5:0] sd_blk_cnt, cd_blk_cnt,
	output wire  [7:0] sd_rd, sd_wr,
	input  wire  [7:0] sd_ack,
	input  wire [13:0] sd_buff_addr,
	input  wire  [7:0] sd_buff_dout,
	output wire  [7:0] sd_buff_din,
	input  wire        sd_buff_wr,

	// SDRAM (split data bus)
	output wire [12:0] sd_a,
	output wire  [1:0] sd_ba,
	output wire        sd_ncs, sd_nras, sd_ncas, sd_nwe, sd_dqml, sd_dqmh,
	output wire [15:0] sd_dq_o,
	output wire        sd_dq_oe,
	input  wire [15:0] sd_dq_i,

	// DDRAM
	input  wire        ddr_busy,
	output wire  [7:0] ddr_burstcnt,
	output wire [28:0] ddr_addr,
	input  wire [63:0] ddr_dout,
	input  wire        ddr_dout_ready,
	output wire        ddr_rd, ddr_we,
	output wire [63:0] ddr_din,
	output wire  [7:0] ddr_be,

	// picture: CE_PIXEL = 1. direct: past the scaler; hz72: then 72 Hz
	input  wire        clk_pix, vid_direct, vid_hz72,
	output wire  [7:0] vid_r, vid_g, vid_b,
	output wire        vid_hs, vid_vs, vid_de,

	output wire [15:0] audio_l, audio_r,
	input  wire  [1:0] vol_bell, vol_cd,    // levels: ka49_mix
	input  wire [15:0] mic,                 // the sound chip's input, 0: none
	output wire  [7:0] leds,
	output wire  [3:0] kbd_leds
);
	wire        mem_ready;
	wire signed [15:0] cd_l, cd_r, bell, snd;

	// ------------------------------------------------------------ memory
	wire  [7:0] mem_mb = 8'd16 << mem_opt;
	wire  [3:0] sets = mem_opt == 2'd0 ? 4'h1 : mem_opt == 2'd1 ? 4'h5 : mem_opt == 2'd2 ? 4'h3 : 4'hF;
	wire [13:0] cfg = {4'd0, sets, 1'b0, 1'b0, con_ser, full_test, 1'b1, 1'b0};

	// ------------------------------------------------------------ ROM loader
	wire        ld_wait, ld_busy, rom_ok, lw_busy, lw_we;
	wire  [7:0] lw_be;
	wire [28:0] lw_addr;
	wire [63:0] lw_din;
	ka49_load load (.clk(clk), .ioctl_download(ioctl_download), .ioctl_index(ioctl_index), .ioctl_wr(ioctl_wr), .ioctl_addr(ioctl_addr),
		.ioctl_dout(ioctl_dout), .ioctl_wait(ld_wait),
		.ddr_busy(lw_busy), .ddr_we(lw_we), .ddr_addr(lw_addr), .ddr_din(lw_din), .ddr_be(lw_be),
		.busy(ld_busy), .rom_ok(rom_ok), .opt_ok());
	assign      ioctl_wait = ld_wait;

	reg         rst_cpu;
	initial rst_cpu = 1'b1;
	always @(posedge clk) rst_cpu <= rst_mem || rst_sys || !mem_ready || ld_busy || !rom_ok || !net_ok;

	// ------------------------------------------------------------ VAX
	wire        io_stb, io_we, io_ack, io_err, irq_ack, ipr_we;
	wire [29:0] io_adr;
	wire [31:0] io_dat, io_rdat, ipr_dat, icr;
	wire  [3:0] io_sel, rxd, txd;
	wire  [4:0] irq_ipl, irq_lvl;
	wire [15:0] irq_vec, irq_avec;
	wire  [6:0] ipr_adr;
	wire        d_stb, d_we, d_ack, d_err;
	wire [29:0] d_adr;
	wire [31:0] d_dat, d_rdat;
	wire  [3:0] d_sel;
	wire        ax_busy, ax_rdy, ax_rd, ax_we;
	wire [28:0] ax_addr;
	wire [63:0] ax_din;
	wire  [7:0] ax_be;
	wire        gd_rd, gd_we;
	wire [28:0] gd_addr;
	wire [63:0] gd_din;
	wire  [7:0] gd_bc, gd_be, nt_bc, nt_be;
	wire        nt_rd, nt_we;
	wire [28:0] nt_addr;
	wire [63:0] nt_din;
	wire        dk_rd, dk_we;
	wire [18:0] dk_addr;
	wire  [7:0] dk_bc;
	wire [63:0] dk_din;
	wire  [3:0] a_busy, a_rdy;

	wire        x_req, x_v, xr_rd;
	wire [19:3] x_a;
	wire [63:0] x_d;
	wire [28:0] xr_addr;
	wire  [7:0] xr_bc;

	wire [31:0] t_pc, t_psl;
	wire  [7:0] t_hc;
	wire        halted, t_mck, t_stb, halt_brk, fhit;
	cpu_mem #(.NVAX(1)) cm (
		.clk50(clk), .clk100(clk100), .rst_mem(rst_mem), .rst_cpu(rst_cpu), .mem_ready(mem_ready),
		.en(fast_en), .fhit(fhit), .slow(slow), .tb_off(tb_off), .halt_req(halt_osd || halt_brk), .halted(halted), .retire(),
		.t_pc(t_pc), .t_psl(t_psl), .t_hc(t_hc), .t_mck(t_mck), .t_stb(t_stb),
		.x_req(x_req), .x_a(x_a), .x_v(x_v), .x_d(x_d),
		.mem_mb(mem_mb), .io_stb(io_stb), .io_we(io_we), .io_adr(io_adr), .io_dat(io_dat), .io_sel(io_sel),
		.io_ack(io_ack), .io_err(io_err), .io_rdat(io_rdat),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel), .d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat),
		.irq_ipl(irq_ipl), .irq_vec(irq_vec), .irq_ack(irq_ack), .irq_lvl(irq_lvl), .irq_avec(irq_avec),
		.ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat), .icr(icr),
		.sd_a(sd_a), .sd_ba(sd_ba), .sd_ncs(sd_ncs), .sd_nras(sd_nras), .sd_ncas(sd_ncas), .sd_nwe(sd_nwe),
		.sd_dqml(sd_dqml), .sd_dqmh(sd_dqmh), .sd_dq_o(sd_dq_o), .sd_dq_oe(sd_dq_oe), .sd_dq_i(sd_dq_i));

	wire        md_on, md_txh, md_rxh, md_dtr, md_rts, md_dcd, md_dsr, md_cts, md_ri;
	wire [15:0] md_div;
	wire [31:0] md_rate;
	wire  [7:0] md_framing;
	board_ka49 #(.CLK_HZ(CLK_HZ)) board (
		.clk(clk), .rst_pwr(rst_mem), .rst(rst_cpu), .niaddr(niaddr),
		.io_stb(io_stb), .io_we(io_we), .io_adr(io_adr), .io_dat(io_dat), .io_sel(io_sel),
		.io_ack(io_ack), .io_err(io_err), .io_rdat(io_rdat),
		.irq_ipl(irq_ipl), .irq_vec(irq_vec), .irq_lvl(irq_lvl), .irq_ack(irq_ack), .irq_avec(irq_avec),
		.ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat), .icr(icr), .fhit(fhit),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel), .d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat),
		.cfg(cfg), .leds(leds), .halt_brk(halt_brk), .rxd(rxd), .txd(txd),
		.md_on(md_on), .md_tx_hold(md_txh), .md_dcd(md_dcd), .md_dsr(md_dsr), .md_cts(md_cts), .md_ri(md_ri),
		.md_div(md_div), .md_rate(md_rate), .md_framing(md_framing), .md_dtr(md_dtr), .md_rts(md_rts), .md_rx_hold(md_rxh),
		.nv_we(nv_we), .nv_addr(nv_addr), .nv_din(nv_din), .nv_dout(nv_dout), .nv_seed(nv_seed), .nv_time(nv_time), .nv_ywe(nv_ywe), .nv_ywd(nv_ywd), .nv_chg(nv_chg),
		.img_mounted(img_mounted), .img_readonly(img_readonly), .img_size(img_size), .disk_guard(disk_guard), .disk_held(disk_held), .sd_lba(sd_lba), .cd_lba(cd_lba), .sd_blk_cnt(sd_blk_cnt), .cd_blk_cnt(cd_blk_cnt),
		.sd_rd(sd_rd), .sd_wr(sd_wr), .sd_ack(sd_ack), .sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_din(sd_buff_din),
		.sd_buff_wr(sd_buff_wr), .dk_rd(dk_rd), .dk_we(dk_we), .dk_addr(dk_addr), .dk_burstcnt(dk_bc), .dk_din(dk_din),
		.dk_busy(a_busy[1]), .dk_dout_ready(a_rdy[1]), .snd(snd), .mic(mic),
		.cd_l(cd_l), .cd_r(cd_r),
		.gd_busy(a_busy[0]), .gd_burstcnt(gd_bc), .gd_addr(gd_addr), .gd_dout_ready(a_rdy[0]), .gd_rd(gd_rd), .gd_we(gd_we),
		.gd_din(gd_din), .gd_be(gd_be), .clk_pix(clk_pix), .vid_direct(vid_direct), .vid_hz72(vid_hz72),
		.vid_r(vid_r), .vid_g(vid_g), .vid_b(vid_b), .vid_hs(vid_hs), .vid_vs(vid_vs), .vid_de(vid_de),
		.net_if(net_if), .net_ok(net_ok), .main_mac_ok(main_mac_ok), .main_mac(main_mac),
		.nt_busy(n_busy[0]), .nt_burstcnt(nt_bc), .nt_addr(nt_addr), .nt_dout_ready(n_rdy[0]), .nt_rd(nt_rd), .nt_we(nt_we),
		.nt_din(nt_din), .nt_be(nt_be),
		.ddr_busy(ax_busy), .ddr_addr(ax_addr), .ddr_dout(ddr_dout), .ddr_dout_ready(ax_rdy),
		.ddr_rd(ax_rd), .ddr_we(ax_we), .ddr_din(ax_din), .ddr_be(ax_be));

	// ------------------------------------------------------------- DDRAM
	// 0 graphics, 1 the disks' blocks and the CD's ring, 2 the board's store, the loader while
	// the CPU is in reset and the boot ROM's lines, 3 network and,
	// after it, line 2's ring
	reg         xo;                         // port 2 is the ROM's, up to the last quadword
	reg         ap;                         // the board waits for a word
	reg   [1:0] xn;
	initial begin xo = 1'b0; ap = 1'b0; xn = 2'd0; end
	always @(posedge clk) begin
		if (ax_rd && !ax_busy) ap <= 1'b1; else if (ax_rdy) ap <= 1'b0;
		if (!xo) xo <= xr_rd && !ap && !ax_rd && !ax_we && !lw_we;
		else if (a_rdy[2]) begin xn <= xn + 2'd1; if (xn == 2'd3) xo <= 1'b0; end
		if (rst_mem) begin xo <= 1'b0; ap <= 1'b0; xn <= 2'd0; end
	end
	assign ax_busy = a_busy[2] || ld_busy || xo;
	assign lw_busy = a_busy[2] || !ld_busy || xo;
	assign ax_rdy = a_rdy[2] && !xo;
	ka49_xrom #(.LB(2)) xrom (.clk(clk), .clk100(clk100), .rst(rst_cpu), .x_req(x_req), .x_a(x_a), .x_v(x_v), .x_d(x_d),
		.ddr_busy(a_busy[2] || !xo), .ddr_rd(xr_rd), .ddr_addr(xr_addr), .ddr_burstcnt(xr_bc),
		.ddr_dout_ready(a_rdy[2] && xo), .ddr_dout(ddr_dout));
	wire        md_rd, md_we, n_rd, n_we;
	wire  [7:0] md_bc, md_be, n_bc, n_be;
	wire [28:0] md_addr, n_addr;
	wire [63:0] md_din, n_din;
	wire  [3:0] n_busy, n_rdy;
	vxt_ddr_arb net_arb (.clk(clk), .reset(rst_mem),
		.m_rd({2'b00, md_rd, nt_rd}), .m_we({2'b00, md_we, nt_we}), .m_addr({58'd0, md_addr, nt_addr}), .m_burstcnt({16'd0, md_bc, nt_bc}),
		.m_din({128'd0, md_din, nt_din}), .m_be({16'd0, md_be, nt_be}), .m_busy(n_busy), .m_dout_ready(n_rdy), .m_dout(),
		.ddr_busy(a_busy[3]), .ddr_burstcnt(n_bc), .ddr_addr(n_addr), .ddr_dout(ddr_dout), .ddr_dout_ready(a_rdy[3]),
		.ddr_rd(n_rd), .ddr_din(n_din), .ddr_be(n_be), .ddr_we(n_we));
	vxt_ddr_arb ddr_arb (.clk(clk), .reset(rst_mem),
		.m_rd({n_rd, xo ? xr_rd : ax_rd && !ld_busy, dk_rd, gd_rd}), .m_we({n_we, !xo && (ld_busy ? lw_we : ax_we), dk_we, gd_we}),
		.m_addr({n_addr, xo ? xr_addr : ld_busy ? lw_addr : ax_addr, DISK_DW + {10'd0, dk_addr}, gd_addr}), .m_burstcnt({n_bc, xo ? xr_bc : 8'd1, dk_bc, gd_bc}),
		.m_din({n_din, ld_busy ? lw_din : ax_din, dk_din, gd_din}), .m_be({n_be, ld_busy ? lw_be : ax_be, 8'hFF, gd_be}),
		.m_busy(a_busy), .m_dout_ready(a_rdy), .m_dout(),
		.ddr_busy(ddr_busy), .ddr_burstcnt(ddr_burstcnt), .ddr_addr(ddr_addr), .ddr_dout(ddr_dout), .ddr_dout_ready(ddr_dout_ready),
		.ddr_rd(ddr_rd), .ddr_din(ddr_din), .ddr_be(ddr_be), .ddr_we(ddr_we));

	// ------------------------------------------------------------- audio
	ka49_mix mix (.clk(clk), .vol_bell(vol_bell), .vol_cd(vol_cd), .bell(bell), .snd(snd), .cd_l(cd_l), .cd_r(cd_r), .l(audio_l), .r(audio_r));

	// ------------------------------------------------------ serial lines
	vxt_kbd401 #(.CLK_HZ(CLK_HZ)) lk401 (
		.clk(clk), .rst(rst_mem),
		.ioctl_download(ioctl_download), .ioctl_index(ioctl_index), .ioctl_wr(ioctl_wr), .ioctl_addr(ioctl_addr), .ioctl_dout(ioctl_dout),
		.ps2_key(ps2_key), .osd_open(osd_open), .rxd(txd[0]), .txd(rxd[0]), .leds(kbd_leds), .audio(bell));
	vxt_dmouse #(.CLK_HZ(CLK_HZ)) mouse (
		.clk(clk), .rst(rst_mem), .ps2_mouse(ps2_mouse), .rxd(txd[1]), .txd(rxd[1]));
	net_line #(.CLK_HZ(CLK_HZ), .LABEL(64'h3078_6176), .MODEL(64'h30_3031_5456), .TAG(32'h3458_4156)) modem ( // vax0, VT100, VAX4
		.clk(clk), .rst_n(!rst_mem), .hold(rst_cpu), .mode(modem_mode), .present(vtnetd), .on(md_on),
		.div(md_div), .rate(md_rate), .framing(md_framing), .txd(txd[2]), .rxd(rxd[2]), .tx_hold(md_txh), .rx_hold(md_rxh),
		.dtr(md_dtr), .rts(md_rts), .dcd(md_dcd), .dsr(md_dsr), .cts(md_cts), .ri(md_ri),
		.ddr_busy(n_busy[1]), .ddr_burstcnt(md_bc), .ddr_addr(md_addr), .ddr_dout(ddr_dout), .ddr_dout_ready(n_rdy[1]),
		.ddr_rd(md_rd), .ddr_din(md_din), .ddr_be(md_be), .ddr_we(md_we));
	assign rxd[3] = uart_rxd;

	// ------------------------------------------------------------- trace
	wire        tr_busy;
	generate if (TRACE != 0) begin : g_tr
		ka49_trace #(.CLK_HZ(CLK_HZ), .BAUD(TRACE)) tr (
			.clk(clk), .rst_pwr(rst_mem), .send(trace_send), .busy(tr_busy), .line(txd[3]), .txd(uart_txd), .rst_cpu(rst_cpu),
			.pc(t_pc), .psl(t_psl), .haltcode(t_hc), .leds(leds), .halted(halted), .mcheck(t_mck), .m_stb(t_stb),
			.io_stb(io_stb), .io_we(io_we), .io_ack(io_ack), .io_err(io_err), .io_adr(io_adr),
			.irq_ack(irq_ack), .irq_lvl(irq_lvl), .irq_avec(irq_avec),
			.d_stb(d_stb), .d_we(d_we), .d_ack(d_ack), .d_err(d_err), .d_adr(d_adr), .x_req(x_req));
	end else begin : g_notr
		assign tr_busy = 1'b0, uart_txd = txd[3];
	end endgenerate
endmodule
`default_nettype wire
