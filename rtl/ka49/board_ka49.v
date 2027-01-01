// The KA49 board of the VAXstation 4000/90 family: address map, NMC, NCA and
// NVAX registers, interval timer, interrupts, clock with NVRAM, serial lines,
// configuration, LEDs, SCSI, sound, Ethernet and its address ROM. RAM and the boot ROM
// are on the CPU side (cpu_top); what of them does not exist arrives here.
//
// I/O bus: strobe held until ack, then dropped for a clock or more; err comes
// with ack. A read nothing answers ends with err (machine check); a write is
// answered and reported by the hard error interrupt.
`default_nettype none
module board_ka49 #(
	parameter CLK_HZ = 50000000,
	parameter LED_NS = 1550                 // from one write to the LEDs to the next: software times it
) (
	input  wire        clk,
	input  wire        rst_pwr,             // power-up: clock and NVRAM
	input  wire        rst,
	input  wire [47:0] niaddr,              // Ethernet station address

	// I/O bus
	input  wire        io_stb, io_we,
	input  wire [29:0] io_adr,
	input  wire [31:0] io_dat,
	input  wire  [3:0] io_sel,
	output wire        io_ack, io_err,
	output wire [31:0] io_rdat,

	// interrupts and the CPU's processor registers
	output wire  [4:0] irq_ipl,
	output wire [15:0] irq_vec,
	input  wire  [4:0] irq_lvl,
	input  wire        irq_ack,
	input  wire [15:0] irq_avec,
	input  wire        ipr_we,
	input  wire  [6:0] ipr_adr,
	input  wire [31:0] ipr_dat,
	output wire [31:0] icr,                 // the interval timer's count
	output reg         fhit,                // cache with force hit: memory references come here

	// DMA, to the CPU side
	output wire        d_stb, d_we,
	output wire [29:0] d_adr,
	output wire [31:0] d_dat,
	output wire  [3:0] d_sel,
	input  wire        d_ack, d_err,
	input  wire [31:0] d_rdat,

	input  wire [13:0] cfg,                 // configuration register
	output wire  [7:0] leds,
	output reg         halt_brk,            // one clock: a break on the console line

	// serial lines: 0 keyboard, 1 mouse, 2 modem, 3 printer or console
	input  wire  [3:0] rxd,
	output wire  [3:0] txd,
	// line 2 for net_line
	input  wire        md_on, md_tx_hold, md_dcd, md_dsr, md_cts, md_ri,
	output wire [15:0] md_div,
	output wire [31:0] md_rate,
	output wire  [7:0] md_framing,
	output wire        md_dtr, md_rts, md_rx_hold,

	// clock and NVRAM, host side (kmin_rtc)
	input  wire        nv_we,
	input  wire  [5:0] nv_addr,
	input  wire  [7:0] nv_din,
	output wire  [7:0] nv_dout,
	input  wire        nv_seed,
	input  wire [54:0] nv_time,
	output wire        nv_ywe,              // a write of the clock's year
	output wire  [7:0] nv_ywd,
	output wire        nv_chg,

	// disks, CD-ROM, tape, floppy: hps_io, lane = SCSI ID
	input  wire  [7:0] img_mounted,
	input  wire        img_readonly,
	input  wire [63:0] img_size,
	input  wire        disk_guard,
	output wire        disk_held,           // the CPU waits at its next reference, until rst
	output wire [31:0] sd_lba, cd_lba,      // cd_*: lane 4's, the CD's
	output wire  [5:0] sd_blk_cnt, cd_blk_cnt,
	output wire  [7:0] sd_rd, sd_wr,
	input  wire  [7:0] sd_ack,
	input  wire [13:0] sd_buff_addr,
	input  wire  [7:0] sd_buff_dout,
	output wire  [7:0] sd_buff_din,
	input  wire        sd_buff_wr,
	// the disks' blocks and the CD's ring: DDRAM
	output wire        dk_rd, dk_we,
	output wire [18:0] dk_addr,
	output wire  [7:0] dk_burstcnt,
	output wire [63:0] dk_din,
	input  wire        dk_busy, dk_dout_ready,
	output wire signed [15:0] cd_l, cd_r,   // CD audio

	output wire [15:0] snd,                 // sound, 48 kHz, signed
	input  wire [15:0] mic,                 // its input, 0: none

	// graphics: DDRAM, picture
	input  wire        gd_busy,
	output wire  [7:0] gd_burstcnt,
	output wire [28:0] gd_addr,
	input  wire        gd_dout_ready,
	output wire        gd_rd, gd_we,
	output wire [63:0] gd_din,
	output wire  [7:0] gd_be,
	input  wire        clk_pix, vid_direct, vid_hz72,
	output wire  [7:0] vid_r, vid_g, vid_b,
	output wire        vid_hs, vid_vs, vid_de,

	// network: interface (0 off), the address Main uses, DDRAM
	input  wire  [2:0] net_if,
	input  wire        net_ok,              // niaddr is settled
	output wire        main_mac_ok,
	output wire [47:0] main_mac,
	input  wire        nt_busy,
	output wire  [7:0] nt_burstcnt,
	output wire [28:0] nt_addr,
	input  wire        nt_dout_ready,
	output wire        nt_rd, nt_we,
	output wire [63:0] nt_din,
	output wire  [7:0] nt_be,

	// DDRAM, for the O-bits and cache tags
	input  wire        ddr_busy,
	output wire [28:0] ddr_addr,
	input  wire [63:0] ddr_dout,
	input  wire        ddr_dout_ready,
	output wire        ddr_rd, ddr_we,
	output wire [63:0] ddr_din,
	output wire  [7:0] ddr_be
);
	// ------------------------------------------------------------ the bus
	// go: the first clock of a reference, its address standing since the
	// clock before
	reg         s0, s1, s2, done, stop;
	reg         we;
	reg  [29:0] a;
	reg  [31:0] d;
	reg   [3:0] be;
	always @(posedge clk) begin
		// one that has started ends first
		stop <= disk_held && (stop || !io_stb || done) && !rst;
		s0 <= io_stb && !done && !stop && !rst;
		s1 <= s0 && io_stb && !rst;
		s2 <= s1 && io_stb && !rst;
		we <= io_we; a <= io_adr; d <= io_dat; be <= io_sel;
	end
	wire        go = s1 && !s2 && !done;

	wire        x_mem  = !a[29];
	wire        x_ipr  = a[29:10] == 20'h84000;                 // 21000000
	wire        x_tmr  = x_ipr && (a[9:2] == 8'h18 || a[9:2] == 8'h19 || a[9:2] == 8'h1A);
	wire        x_obit = a[29:15] == 15'h4202;                  // 21010000
	wire        x_nmc  = a[29:15] == 15'h4203 && a[14:7] == 8'd0 && a[6:2] < 5'h14;
	wire        x_nca  = a[29:5] == 25'h1081000 && a[4:2] != 3'd7;
	wire        x_dz   = a[29:4] == 26'h2500000;
	wire        x_nvr  = a[29:8] == 22'h254000;
	wire        x_cfg  = a[29:3] == 27'h4B00000;                // 25800000
	wire        x_sgec = a[29:6] == 24'h800200;                 // 20008000
	wire        x_scsi = a[29:6] == 24'h980002;                 // 26000080
	wire        x_sca  = a[29:3] == 27'h4B80000;                // 25C00000
	wire        x_brd  = a[29:5] == 25'h12E0000 && a[4:2] < 3'd5 && !x_sca;
	wire        x_snd  = a[29:5] == 25'h1340000;                // 26800000
	wire        x_map  = a[29:15] == 15'h4E00;                  // 27000000
	wire        x_nar  = a[29:7] == 23'h4F0000;                 // 27800000
	// cache registers: Bcache tags, Bcache deallocate, Pcache tags, Pcache parity
	wire        x_btag = a[29:21] == 9'h168;                    // 2D000000
	wire        x_bfl  = a[29:21] == 9'h16A;                    // 2D400000
	wire        x_ptag = a[29:13] == 17'h16C00;                 // 2D800000
	wire        x_ppar = a[29:13] == 17'h16E00;                 // 2DC00000
	wire        x_grom = a[29:18] == 12'h805;                   // 20140000: the graphics option ROM again
	wire        x_gfx  = a[29:25] == 5'h1C || x_grom;            // 38000000
	wire        x_aux  = x_obit || x_btag || x_ptag || x_ppar;
	wire        x_nvax = x_ipr && !x_tmr;
	wire        x_led  = x_cfg && a[2] && we;
	wire        x_quick = x_tmr || x_brd || x_nar || x_bfl || x_sgec || x_cfg && !x_led;
	wire        x_none = !x_mem && !x_ipr && !x_nmc && !x_nca && !x_dz && !x_nvr && !x_cfg && !x_brd && !x_sca && !x_scsi && !x_snd && !x_map &&
	                     !x_nar && !x_bfl && !x_aux && !x_gfx && !x_sgec;

	reg         ack, err;
	reg  [31:0] rq;
	assign io_ack = ack;
	assign io_err = err;
	assign io_rdat = rq;

	// ---------------------------------------------------- failed references
	wire        nv_ack, nv_none, gx_ack, gx_none, gx_irq, ni_irq, sc_irq, sc_gone, sc_map, sn_irq;
	wire [15:0] ni_vec;
	wire [31:0] ni_rdat;
	wire [31:0] gx_rdat;
	reg         e_iord, e_iowr, e_mrd, e_mwr;
	reg  [29:0] e_adr;
	reg         w_v;                        // a failed I/O write, reported a little later
	reg   [5:0] w_n;
	reg  [29:0] w_a;
	wire        bad = go && (x_mem && !fhit || x_none) || nv_ack && nv_none || gx_ack && gx_none;
	always @(posedge clk) begin
		e_iord <= bad && !x_mem && !we;
		e_mrd  <= bad && x_mem && !we;
		e_mwr  <= bad && x_mem && we;
		e_iowr <= w_v && w_n == 6'd63;
		w_n <= w_v ? w_n + 6'd1 : 6'd0;
		if (w_v && w_n == 6'd63) w_v <= 1'b0;
		if (bad && we && !x_mem && !w_v) begin w_v <= 1'b1; w_a <= a; end
		e_adr <= bad ? a : w_a;
		if (rst) begin e_iord <= 1'b0; e_mrd <= 1'b0; e_mwr <= 1'b0; e_iowr <= 1'b0; w_v <= 1'b0; end
	end

	// ------------------------------------------------------------- timer
	wire [31:0] iccs, nicr;
	wire        t_irq, t_ack;
	ka49_timer #(.CLK_HZ(CLK_HZ)) timer (.clk(clk), .rst(rst), .we_iccs(go && we && x_tmr && a[3:2] == 2'd0),
		.we_nicr(go && we && x_tmr && a[3:2] == 2'd1), .dat(d), .iccs(iccs), .nicr(nicr), .icr(icr), .irq(t_irq), .iack(t_ack));

	// ------------------------------------------------- processor registers
	wire [31:0] nv_rdat, cctl, bcdecc;
	wire  [7:0] bc_syn;
	always @(posedge clk) fhit <= cctl[0] && cctl[6] && !rst;
	nvax_regs regs (.clk(clk), .rst(rst), .go(go && x_nvax), .we(we), .n(a[9:2]), .dat(d), .ack(nv_ack), .none(nv_none),
		.rdat(nv_rdat), .ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat), .iccs_ie(iccs[6]),
		.e_iord(e_iord), .e_mrd(e_mrd), .e_mwr(e_mwr), .e_adr(e_adr), .cctl_o(cctl), .bcdecc_o(bcdecc),
		.bcedecc({6'd0, bc_syn[7:4], 12'd0, bc_syn[3:0], 6'd0}));

	// ------------------------------------------------------------ NMC, NCA
	wire        mc_ack, harderr, harderr_ack;
	wire [31:0] mc_rdat;
	wire  [8:0] obit_seg;
	nmc_nca nmc (.clk(clk), .rst(rst), .go_nmc(go && x_nmc), .go_nca(go && x_nca), .we(we), .n(x_nca ? {2'd0, a[4:2]} : a[6:2]),
		.dat(d), .be(be), .ack(mc_ack), .rdat(mc_rdat), .e_iord(e_iord), .e_iowr(e_iowr), .e_mrd(e_mrd), .e_mwr(e_mwr),
		.e_adr(e_adr), .cache_on(cctl[0]), .harderr(harderr), .harderr_ack(harderr_ack), .obit_seg(obit_seg));

	// O-bits: 512 segments of 2048. Then the tags: 8192, 256, 1024; ka49_bcache's
	wire        ax_ack;
	wire [31:0] ax_rdat;
	wire [20:0] ax_adr = x_obit ? {1'b0, obit_seg, a[14:4]} : x_btag ? {8'h80, a[17:5]} :
	                     x_ptag ? {13'h1020, a[12:5]} : {11'h409, a[12:3]};
	// a tag's bits 28:18, 10 (owned), 9 (valid) and check bits 16:11, right ones or as written
	wire        tp = ^a[17:5];
	wire  [5:0] tc = {^(d & 32'h6CAE0400) ^ tp, ~^(d & 32'hDB780600) ^ tp, ^(d & 32'h95E60400) ^ tp,
	                  ^(d & 32'hE38A0600) ^ tp, ~^(d & 32'h111E0200) ^ tp, ^(d & 32'h2F5A0400)};
	wire [31:0] tag = {3'd0, d[28:18], 1'b0, cctl[8] ? d[16:11] : tc, d[10:9], 9'd0};
	// force hit: the cache's data
	wire        bc_busy, bc_chk, bc_go, bc_sh;
	wire [20:0] bc_adr;
	ka49_bcache bc (.clk(clk), .rst(rst), .go(go && x_mem && fhit), .we(we), .a(a[17:2]), .syn_on(cctl[7]), .syn(bc_syn),
		.busy(bc_busy), .chk(bc_chk), .s_go(bc_go), .s_adr(bc_adr), .s_ack(ax_ack), .s_sh(bc_sh), .s_rdat(ax_rdat[8:0]));
	ka49_aux store (.clk(clk), .rst(rst), .go(go && x_aux || bc_go), .we(we), .adr(x_mem ? bc_adr : ax_adr),
		.dat(x_obit ? {8'd0, d[23:0]} : x_btag ? tag : bc_chk ? {23'd0, !cctl[8], bcdecc[25:22], bcdecc[9:6]} : d),
		.be(x_mem && !bc_chk ? be : 4'hF), .sh(bc_sh), .ack(ax_ack), .rdat(ax_rdat), .ddr_busy(ddr_busy), .ddr_addr(ddr_addr), .ddr_dout(ddr_dout),
		.ddr_dout_ready(ddr_dout_ready), .ddr_rd(ddr_rd), .ddr_we(ddr_we), .ddr_din(ddr_din), .ddr_be(ddr_be));

	// ---------------------------------------------------------- interrupts
	wire  [7:0] msk, req;
	wire        dz_rx, dz_tx;
	wire        w_brd = go && we && x_brd && be[0];
	ka49_intr intr (.clk(clk), .rst(rst), .we_msk(w_brd && a[4:2] == 3'd2), .we_clr(w_brd && a[4:2] == 3'd3), .dat(d[7:0]),
		.msk(msk), .req(req), .dev({sc_map, 2'd0, sn_irq, 1'b0, gx_irq, sc_irq, 1'b0}), .dz_rx(dz_rx), .dz_tx(dz_tx), .sc_gone(sc_gone),
		.harderr(harderr), .timer(t_irq), .sgec(ni_irq), .sgec_vec(ni_vec), .ipl(irq_ipl), .vec(irq_vec), .lvl(irq_lvl),
		.ack(irq_ack), .avec(irq_avec), .harderr_ack(harderr_ack), .timer_ack(t_ack), .sgec_ack());

	// ------------------------------------------------- I/O reset, LEDs
	reg   [7:0] iorst, led;
	assign leds = ~led;
	always @(posedge clk) begin
		if (w_brd && a[4:2] == 3'd4) iorst <= d[7:0];
		if (go && x_led && be[0]) led <= d[7:0];
		if (rst) begin iorst <= 8'd0; led <= 8'hFF; end
	end

	// options: their reset, and the DMA port each has (0 SCSI, 1 SGEC)
	reg         rst_opt;
	always @(posedge clk) rst_opt <= rst || iorst[1:0] != 2'd0;
	ka49_gfx gfx (.clk(clk), .rst_pwr(rst_pwr), .rst(rst_opt), .go(go && x_gfx), .we(we), .a({x_grom ? 7'h6F : a[24:18], a[17:2]}), .be(be), .d(d),
		.ack(gx_ack), .none(gx_none), .rdat(gx_rdat), .irq(gx_irq),
		.ddr_busy(gd_busy), .ddr_burstcnt(gd_burstcnt), .ddr_addr(gd_addr), .ddr_dout(ddr_dout), .ddr_dout_ready(gd_dout_ready),
		.ddr_rd(gd_rd), .ddr_we(gd_we), .ddr_din(gd_din), .ddr_be(gd_be), .clk_pix(clk_pix), .direct(vid_direct), .hz72(vid_hz72),
		.r(vid_r), .g(vid_g), .b(vid_b), .hs(vid_hs), .vs(vid_vs), .de(vid_de));
	wire  [1:0] m_stb, m_we, m_ack;
	wire [59:0] m_adr;
	wire [63:0] m_dat;
	wire  [7:0] m_sel;
	wire        m_err;
	wire [31:0] m_rdat;
	ka49_dma #(.N(2)) dma (.clk(clk), .rst(rst), .m_stb(m_stb), .m_we(m_we), .m_adr(m_adr), .m_dat(m_dat), .m_sel(m_sel),
		.m_ack(m_ack), .m_err(m_err), .m_rdat(m_rdat), .d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat));

	// ---------------------------------------------------------------- SCSI
	wire        sc_ack;
	wire [31:0] sc_rdat;
	ka49_scsi scsi (.clk(clk), .rst(rst), .rst_pwr(rst_pwr), .iorst(rst_opt),
		.go_chip(go && x_scsi), .go_adr(go && x_sca), .go_map(go && x_map), .we(we), .a(a[14:2]), .be(be), .d(d), .ack(sc_ack), .rdat(sc_rdat),
		.irq(sc_irq), .irq_gone(sc_gone), .map_err(sc_map), .d_stb(m_stb[0]), .d_we(m_we[0]), .d_adr(m_adr[29:0]), .d_dat(m_dat[31:0]), .d_sel(m_sel[3:0]),
		.d_ack(m_ack[0]), .d_err(m_err), .d_rdat(m_rdat), .img_mounted(img_mounted), .img_readonly(img_readonly), .img_size(img_size), .guard(disk_guard), .disk_held(disk_held),
		.sd_lba(sd_lba), .cd_lba(cd_lba), .sd_blk_cnt(sd_blk_cnt), .cd_blk_cnt(cd_blk_cnt), .sd_rd(sd_rd), .sd_wr(sd_wr), .sd_ack(sd_ack), .sd_buff_addr(sd_buff_addr),
		.sd_buff_dout(sd_buff_dout), .sd_buff_din(sd_buff_din), .sd_buff_wr(sd_buff_wr),
		.dk_rd(dk_rd), .dk_we(dk_we), .dk_addr(dk_addr), .dk_burst(dk_burstcnt), .dk_din(dk_din), .dk_busy(dk_busy), .dk_dout(ddr_dout), .dk_dout_ready(dk_dout_ready),
		.cd_l(cd_l), .cd_r(cd_r));

	// ------------------------------------------------------------ Ethernet
	ka49_net net (.clk(clk), .rst_pwr(rst_pwr), .rst(rst), .iorst(rst_opt),
		.go(go && x_sgec), .we(we), .a(a[5:2]), .be(be), .d(d), .rdat(ni_rdat), .irq(ni_irq), .vec(ni_vec),
		.d_stb(m_stb[1]), .d_we(m_we[1]), .d_adr(m_adr[59:30]), .d_dat(m_dat[63:32]), .d_sel(m_sel[7:4]),
		.d_ack(m_ack[1]), .d_err(m_err), .d_rdat(m_rdat), .iface(net_if), .mac_ok(net_ok), .mac(niaddr),
		.main_mac_ok(main_mac_ok), .main_mac(main_mac), .nt_busy(nt_busy), .nt_burstcnt(nt_burstcnt), .nt_addr(nt_addr),
		.ddr_dout(ddr_dout), .nt_dout_ready(nt_dout_ready), .nt_rd(nt_rd), .nt_we(nt_we), .nt_din(nt_din), .nt_be(nt_be));

	// --------------------------------------------------------------- sound
	wire        sn_ack;
	wire [31:0] sn_rdat;
	ka49_snd #(.CLK_HZ(CLK_HZ)) sound (.clk(clk), .rst(rst), .iorst(rst_opt), .go(go && x_snd), .we(we), .a(a[4:2]), .be(be[0]), .d(d[7:0]),
		.ack(sn_ack), .rdat(sn_rdat), .irq(sn_irq), .tick48(), .ain(mic), .audio(snd));

	// ------------------------------------------- Ethernet address ROM
	// the address, its checksum, both backwards, both again, a pattern
	function [15:0] add1(input [15:0] x, y);
		reg [16:0] t;
		begin t = {1'b0, x} + {1'b0, y}; add1 = t[15:0] + {15'd0, t[16]}; end
	endfunction
	reg  [15:0] c1q, c2q, ck;               // rotate left and add, end-around carry
	always @(posedge clk) begin
		c1q <= {niaddr[46:32], niaddr[47]};
		c2q <= add1(c1q, niaddr[31:16]);
		ck  <= add1({c2q[14:0], c2q[15]}, niaddr[15:0]);
	end
	wire [63:0] nw = {niaddr, ck};
	wire  [2:0] ni = a[6:5] == 2'b01 ? ~a[4:2] : a[4:2];
	wire [31:0] npat = 32'hFF0055AA;
	wire  [7:0] nar = a[6:5] == 2'b11 ? npat[{~a[3:2], 3'd0} +: 8] : nw[{~ni, 3'd0} +: 8];

	// ------------------------------------------------------ serial lines
	wire [15:0] dz_rd;
	wire        rx_ev;                      // a character received, and RBUF 13, 12, 9:0
	wire [11:0] rx_evd;
	wire  [3:0] rx_ok, md_tcr;
	wire [15:0] msr;
	wire  [8:0] md_lpr;
	wire [16:0] md_dv;
	assign      md_rx_hold = !rx_ok[2];
	assign      md_div = md_dv[15:0];       // 50 baud: 62499 at 50 MHz
	dz_modem modem (.clk(clk), .lpr(md_lpr), .tcr(md_tcr), .msr(msr), .on(md_on), .rate(md_rate), .framing(md_framing),
		.dtr(md_dtr), .rts(md_rts), .dcd(md_dcd), .dsr(md_dsr), .cts(md_cts), .ri(md_ri));
	kmin_dz #(.CLK_HZ(CLK_HZ)) dz (.clk(clk), .rst_n(!rst), .sel(go && x_dz), .we(we), .addr(a[3:2]), .be(be[1:0]), .wd(d[15:0]), .rd(dz_rd),
		.irq(), .irq_tx(dz_tx), .irq_rx(dz_rx), .baud38(1'b0), .txdis(1'b0), .rxd(rxd), .txd(txd), .rx_ev(rx_ev), .rx_evd(rx_evd),
		.tx_hold({1'b0, md_tx_hold, 2'b00}), .rx_ok(rx_ok), .msr(msr), .mdm_tcr(md_tcr), .mdm_lpr(md_lpr), .mdm_div(md_dv));

	// a break on line 3, zeros without a stop bit, halts the CPU while the
	// console is there: once, until the line has been high again
	reg   [1:0] r3;
	reg         brk;                        // seen, or no high level yet
	always @(posedge clk) begin
		r3 <= {r3[0], rxd[3]};
		halt_brk <= 1'b0;
		if (rst) brk <= 1'b1;
		else if (r3[1]) brk <= 1'b0;
		else if (rx_ev && rx_evd[11] && rx_evd[9:0] == 10'h300 && !brk) begin
			brk <= 1'b1; halt_brk <= cfg[3];
		end
	end

	// ------------------------------------------------ clock and NVRAM
	// data in bits 9:2, the others read as ones, the word twice; a byte
	// write changes only the bits of its lane, so a write reads first
	localparam [24:0] INC32 = (64'd32768 << 25) / CLK_HZ;
	reg  [24:0] nco;
	reg         tick32;
	wire [25:0] nsum = {1'b0, nco} + {1'b0, INC32};
	initial nco = 25'd0;
	always @(posedge clk) begin nco <= nsum[24:0]; tick32 <= nsum[25]; end
	wire        rtc_busy;
	wire  [7:0] rtc_rd;
	reg         cw, cwr, c2;                // to read, to write, done
	reg   [7:0] cq;
	wire        rtc_get = (cw || go && x_nvr) && !rtc_busy;
	wire        rtc_put = cwr && !rtc_busy;
	wire        lo = be[0] || be[2], hi = be[1] || be[3];
	wire [15:0] cd = be[1:0] != 2'd0 ? d[15:0] : d[31:16];
	always @(posedge clk) begin
		cw  <= (cw || go && x_nvr) && rtc_busy && !rst;
		cwr <= (rtc_get && we || cwr && rtc_busy) && !rst;
		c2  <= (rtc_get && !we || rtc_put) && !rst;
		if (rtc_get) cq <= rtc_rd;
	end
	assign nv_ywd = {hi ? cd[9:8] : cq[7:6], lo ? cd[7:2] : cq[5:0]};
	assign nv_ywe = rtc_put && a[7:2] == 6'd9;
	kmin_rtc #(.YEAR(7'd82)) rtc (.clk(clk), .rst_n(!rst_pwr), .reset_n(!rst), .tick(tick32),
		.sel(rtc_get && !we || rtc_put), .we(cwr), .addr(a[7:2]), .wd(nv_ywd),
		.busy(rtc_busy), .rd(rtc_rd), .irq(), .dbg(), .h_we(nv_we), .h_addr(nv_addr), .h_wd(nv_din), .h_rd(nv_dout),
		.h_seed(nv_seed), .h_time(nv_time), .nv_chg(nv_chg));

	// ------------------------------------------------------------ answers
	// led_n: clocks until the LEDs take the next write
	localparam integer LED_N = (CLK_HZ / 1000000) * LED_NS / 1000;
	reg   [7:0] led_n;
	reg         led_on, qk;
	reg  [31:0] qd;
	wire [15:0] cfw = {2'b11, cfg};
	wire        led_end = led_on && led_n == 8'd0;
	always @(posedge clk) begin
		qk <= go && (x_quick || x_dz) && !rst;
		qd <= x_tmr ? (a[3:2] == 2'd0 ? iccs : a[3:2] == 2'd1 ? nicr : icr) :
		      x_dz  ? {dz_rd, dz_rd} :
		      x_nar ? {8'hFF, nar, 8'hFF, nar} :
		      x_sgec ? ni_rdat :
		      x_cfg ? (a[2] ? {24'd0, led} : {cfw, cfw}) :
		      x_brd ? (a[4:2] == 3'd2 ? {24'hFFFF00, msk} : a[4:2] == 3'd3 ? {24'hFFFFFF, req} : 32'd0) : 32'd0;
		led_on <= (led_on || go && x_led) && !led_end && !rst;
		led_n <= rst ? 8'd0 : led_end ? LED_N - 1 : led_n - {7'd0, led_n != 8'd0};
		ack <= !rst && (go && (x_mem && !fhit || x_none) || nv_ack || qk || sc_ack || sn_ack || mc_ack || ax_ack && !bc_busy || gx_ack || c2 || led_end);
		err <= !rst && bad && !we;
		rq  <= nv_ack ? nv_rdat : sc_ack ? sc_rdat : sn_ack ? sn_rdat : mc_ack ? mc_rdat : ax_ack ? ax_rdat : gx_ack ? gx_rdat :
		       c2 ? {2{6'h3F, cq, 2'b11}} : qd;
		done <= io_stb && !rst && (done || ack);
	end
endmodule
`default_nettype wire
