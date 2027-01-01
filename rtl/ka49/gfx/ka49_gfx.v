// The LCSPX graphics board in the KA49's slot at 38000000, with its frame
// buffer and option ROM in DDRAM and its picture on clk_pix.
//
//    38000000  frame buffer, 4 MB          39B10000  Bt459
//    39000000  + 400000 k: writes go to    39B20000  FIFO memory
//              command FIFO k              39BC0000  option ROM, read in
//    39300000  drawing registers, also               <15:0>; <31:16> are
//              at 39700000                           the board's
//    39B00000  TBC: control, timing
//
// Bus: go for one clock, the rest standing until ack. none comes with ack
// where the board has nothing: other addresses, reads of a command FIFO.
//
// Monitor: 1280 x 1024. The option ROM takes <17> = 0 for the 72 Hz
// oscillator, which is told only when clk_pix runs at that rate (direct and
// hz72); on the scaled path a line lasts as with the 66 Hz one.
//
// ddr_*: a master of the DDRAM arbiter. The option ROM's image is at
// ROM_BASE, a longword for each 16-bit word.
`default_nettype none
module ka49_gfx #(
	parameter [28:0] FB_BASE  = 29'h0600_0000,      // 64-bit words
	parameter [28:0] ROM_BASE = 29'h061B_0000,
	parameter  [1:0] SPEED = 2'd2           // drawing: 1 as the board, 2 as fast as it goes
) (
	input  wire        clk,
	input  wire        rst_pwr,             // power-up
	input  wire        rst,                 // the board, with the machine

	input  wire        go, we,
	input  wire [24:2] a,
	input  wire  [3:0] be,
	input  wire [31:0] d,
	output reg         ack, none,
	output reg  [31:0] rdat,
	output wire        irq,                 // a level

	input  wire        ddr_busy,
	output wire  [7:0] ddr_burstcnt,
	output wire [28:0] ddr_addr,
	input  wire [63:0] ddr_dout,
	input  wire        ddr_dout_ready,
	output wire        ddr_rd, ddr_we,
	output wire [63:0] ddr_din,
	output wire  [7:0] ddr_be,

	input  wire        clk_pix,
	input  wire        direct, hz72,        // levels
	output wire  [7:0] r, g, b,
	output wire        hs, vs, de
);
	// ------------------------------------------------------------ decode
	wire        c_fb  = !a[24] && a[23:22] == 2'd0;
	wire        c_win = a[24] && a[21:20] != 2'd3;
	wire        c_scn = a[24] && !a[23] && a[21:20] == 2'd3;
	wire        c_b   = a[24] && a[23:20] == 4'hB;
	wire        c_tbc = c_b && a[19:10] == 10'd0;
	wire        c_bt  = c_b && a[19:16] == 4'h1;
	wire        c_fif = c_b && a[19:17] == 3'b001;
	wire        c_rom = c_b && a[19:18] == 2'b11;
	wire        c_reg = c_win && we || c_scn || c_tbc || c_fif || c_rom;

	reg         s_fb, s_bt, s_reg;          // the reference under way
	wire        fb_ack, bt_ack, sp_ack;
	wire [31:0] x_rdat, bt_rdat, sp_rdat;
	always @(posedge clk) begin
		if (go) begin s_fb <= c_fb; s_bt <= c_bt; s_reg <= c_reg; end
		if (fb_ack || bt_ack || sp_ack || rst) begin s_fb <= 1'b0; s_bt <= 1'b0; s_reg <= 1'b0; end
		none <= go && !(c_fb || c_bt || c_reg) && !rst;
		ack  <= (go && !(c_fb || c_bt || c_reg) || fb_ack || bt_ack || sp_ack) && !rst;
		rdat <= s_fb ? x_rdat : s_bt ? bt_rdat : sp_rdat;
	end

	// --------------------------------------------- registers, line counter
	wire        line, vbs, vbf, lego;
	wire [21:0] lg_adr;
	wire [10:0] lg_n;
	wire        e_sel, e_wr, e_ack;
	wire [23:2] e_a;
	wire  [3:0] e_be;
	wire [31:0] e_wd;
	wire        rom_stb;
	wire [15:0] rom_adr;
	reg  [15:0] rom_q;
	reg         rom_ack;
	vxt_spx #(.LCSPX(1)) spx (
		.clk(clk), .reset(rst), .stb(s_reg), .we(we), .adr(a[23:2]), .sel(be), .wdat(d), .rdat(sp_rdat), .ack(sp_ack),
		.mon({2'b00, !(direct && hz72)}), .rom_stb(rom_stb), .rom_adr(rom_adr), .rom_rdat(rom_q), .rom_ack(rom_ack),
		.eng_sel(e_sel), .eng_wr(e_wr), .eng_addr(e_a), .eng_be(e_be), .eng_wdata(e_wd), .eng_rdata(x_rdat), .eng_ack(e_ack && e_sel),
		.line(line), .vbs(vbs), .vbf(vbf), .lego(lego), .lg_adr(lg_adr), .lg_n(lg_n), .geom_ok(), .geom());

	// the write that starts the line counter
	reg         on, run;
	wire        w_tim = go && we && c_tbc && a[9:2] == 8'h40 && be[0];
	always @(posedge clk) begin
		run <= w_tim && d[5] && !on;
		if (w_tim) on <= d[5];
		if (rst) begin on <= 1'b0; run <= 1'b0; end
	end

	// ---------------------------------------------------- drawing engine
	wire        cm_we;
	wire [23:0] cm_adr;
	wire [31:0] cm_dat;
	wire        ef_busy, ef_rdy, ef_rd, ef_we;
	wire [21:0] ef_addr;
	wire  [7:0] ef_bc, ef_be;
	wire [63:0] ef_din;
	assign fb_ack = e_ack && s_fb;
	// status <11>, <15>, <19>, <23> are FIFO errors, not "empty"
	vxt_spx_engine #(.LCSPX(1), .FIFO_EMPTY_BITS(0)) engine (
		.clk(clk), .reset(rst), .sel(e_sel || s_fb), .wr(we), .addr(e_sel ? {1'b1, e_a} : {3'b000, a[21:2]}), .be(be), .wdata(d),
		.rdata(x_rdat), .ack(e_ack), .hcap(1'b0), .irq(irq), .tick(vbf), .vbs(vbs), .speed(SPEED),
		.fb_busy(ef_busy), .fb_burstcnt(ef_bc), .fb_addr(ef_addr), .fb_dout(ddr_dout), .fb_dout_ready(ef_rdy),
		.fb_rd(ef_rd), .fb_din(ef_din), .fb_be(ef_be), .fb_we(ef_we),
		.cmap_we(cm_we), .cmap_adr(cm_adr), .cmap_dat(cm_dat), .busy(), .dbg_unk_mpc(), .dbg_mpc(), .dbg_unk_reg(), .dbg_reg_addr());

	// ----------------------------------------------------------- picture
	wire        iw_req, iw_ack, v_hold, v_rd, v_busy, v_rdy, v_last;
	wire  [1:0] iw_port;
	wire  [7:0] iw_d, v_bc, pix;
	wire [18:0] v_addr;
	wire [11:0] px, py;
	wire        p_de, p_hs, p_vs, p_late;
	gfx_scan scan (
		.clk(clk), .rst(rst), .line(line), .vbf(vbf), .run(run), .lego(lego), .lg_adr(lg_adr), .lg_n(lg_n),
		.iw_req(iw_req), .iw_port(iw_port), .iw_d(iw_d), .iw_ack(iw_ack),
		.hold(v_hold), .rd(v_rd), .addr(v_addr), .bc(v_bc), .busy(v_busy), .rdy(v_rdy), .last(v_last), .dout(ddr_dout),
		.clk_pix(clk_pix), .direct(direct), .pix(pix), .px(px), .py(py), .de(p_de), .hs(p_hs), .vs(p_vs), .late(p_late));

	// vs beside the Bt459, which delays the rest by four clocks
	reg   [3:0] vs_d;
	initial vs_d = 4'd0;
	always @(posedge clk_pix) vs_d <= {vs_d[2:0], p_vs};
	assign vs = vs_d[3];

	// The X server's color store: red, green and blue in bytes 0 to 2, which
	// of them in <26:24>. Its address is the color's place in the LEGO
	// table: 48 pixels each, after two entries.
	reg         cm_we1, ip_we;
	reg  [23:0] cm_off;
	reg  [31:0] cm_d1;
	reg   [7:0] ip_idx;
	reg  [23:0] ip_rgb;
	reg   [2:0] ip_en;
	wire [12:0] cm_5 = {3'd0, cm_off[13:4]} + {1'b0, cm_off[13:4], 2'b00};
	wire [16:0] cm_85 = {4'd0, cm_5} + {cm_5, 4'b0000};
	wire [20:0] cm_q = {1'b0, cm_85, 3'b000} + {11'd0, cm_off[13:4]} + {10'd0, cm_off[13:4], 1'b0};      // times 683, >> 11: a third
	always @(posedge clk) begin
		cm_we1 <= cm_we && !rst;
		cm_off <= cm_adr - {2'b00, lg_adr} - 24'h20;
		cm_d1  <= cm_dat;
		ip_we  <= cm_we1 && cm_off < 24'h3000 && cm_off[3:0] == 4'd0 && !rst;
		ip_idx <= cm_q[18:11];
		ip_rgb <= {cm_d1[7:0], cm_d1[15:8], cm_d1[23:16]};
		ip_en  <= {cm_d1[24], cm_d1[25], cm_d1[26]};
	end

	// Cursor registers of 360, 38 are the first pixel.
	// It takes its registers at the end of the vertical blank, after the
	// LEGO table
	vxt_bt459 #(.SIG(1), .CUR_YBIAS(38)) dac (
		.clk(clk), .reset(rst), .sel(s_bt), .wr(we), .addr(a[15:2]), .be(be), .wdata(d), .rdata(bt_rdat), .ack(bt_ack), .irq(),
		.ip_we(ip_we), .ip_idx(ip_idx), .ip_rgb(ip_rgb), .ip_en(ip_en),
		.iw_req(iw_req), .iw_port(iw_port), .iw_d(iw_d), .iw_ack(iw_ack), .planes2(1'b0), .grey(1'b0),
		.clk_pix(clk_pix), .pix(pix), .px(px), .py(py), .de(p_de), .hs(p_hs), .vs(p_late),
		.r(r), .g(g), .b(b), .de_o(de), .hs_o(hs), .vs_o());

	// -------------------------------------------------- option ROM
	reg         ro_rd, ro_wait, ro_ok;
	wire        r_busy, r_rdy;
	initial begin ro_rd = 1'b0; ro_wait = 1'b0; ro_ok = 1'b0; rom_ack = 1'b0; end
	always @(posedge clk) begin
		rom_ack <= 1'b0;
		if (rom_stb && !ro_rd && !ro_wait && !rom_ack) begin ro_rd <= 1'b1; ro_ok <= 1'b1; end
		if (rst) ro_ok <= 1'b0;                 // its data is no longer wanted
		if (ro_rd && !r_busy) begin ro_rd <= 1'b0; ro_wait <= 1'b1; end
		if (ro_wait && r_rdy) begin
			ro_wait <= 1'b0; rom_ack <= rom_stb && ro_ok;
			rom_q <= rom_adr[0] ? ddr_dout[47:32] : ddr_dout[15:0];
		end
	end

	assign ddr_din = ef_din;
	gfx_mem #(.FB_BASE(FB_BASE), .ROM_BASE(ROM_BASE)) mem (
		.clk(clk), .rst(rst_pwr), .erst(rst),
		.v_hold(v_hold), .v_rd(v_rd), .v_addr(v_addr), .v_bc(v_bc), .v_busy(v_busy), .v_rdy(v_rdy), .v_last(v_last),
		.e_rd(ef_rd), .e_we(ef_we), .e_addr(ef_addr[18:0]), .e_bc(ef_bc), .e_be(ef_be), .e_busy(ef_busy), .e_rdy(ef_rdy),
		.r_rd(ro_rd), .r_addr(rom_adr[15:1]), .r_busy(r_busy), .r_rdy(r_rdy),
		.m_busy(ddr_busy), .m_rdy(ddr_dout_ready), .m_rd(ddr_rd), .m_we(ddr_we), .m_addr(ddr_addr), .m_bc(ddr_burstcnt), .m_be(ddr_be));
endmodule
`default_nettype wire
