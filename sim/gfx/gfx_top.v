// The graphics board on the machine's DDRAM arbiter, with a second user.
`default_nettype none
module gfx_top (
	input  wire        clk, rst_pwr, rst, go, we,
	input  wire [24:2] a,
	input  wire  [3:0] be,
	input  wire [31:0] d,
	output wire        ack, none,
	output wire [31:0] rdat,
	output wire        irq,
	input  wire        x_rd, x_we,
	input  wire [28:0] x_addr,
	input  wire [63:0] x_din,
	input  wire  [7:0] x_be,
	output wire        x_busy, x_rdy,
	output wire [63:0] x_dout,
	input  wire        ddr_busy,
	output wire  [7:0] ddr_burstcnt,
	output wire [28:0] ddr_addr,
	input  wire [63:0] ddr_dout,
	input  wire        ddr_dout_ready,
	output wire        ddr_rd, ddr_we,
	output wire [63:0] ddr_din,
	output wire  [7:0] ddr_be,
	input  wire        clk_pix, direct, hz72,
	output wire  [7:0] r, g, b,
	output wire        hs, vs, de,

	// a Bt459 of its own
	input  wire        u_rst, u_sel, u_wr, u_ip,
	input  wire [15:2] u_a,
	input  wire [31:0] u_d,
	input  wire [34:0] u_e,                 // index, color, enables
	output wire        u_ack,
	output wire [31:0] u_q
);
	vxt_bt459 u_dac (.clk(clk), .reset(u_rst), .sel(u_sel), .wr(u_wr), .addr(u_a), .be(4'hF), .wdata(u_d), .rdata(u_q), .ack(u_ack), .irq(),
		.ip_we(u_ip), .ip_idx(u_e[34:27]), .ip_rgb(u_e[26:3]), .ip_en(u_e[2:0]), .iw_req(1'b0), .iw_port(2'd0), .iw_d(8'd0), .iw_ack(),
		.planes2(1'b0), .grey(1'b0), .clk_pix(clk_pix), .pix(8'd0), .px(12'd0), .py(12'd0), .de(1'b0), .hs(1'b0), .vs(1'b0),
		.r(), .g(), .b(), .de_o(), .hs_o(), .vs_o());
`ifdef MUT
	integer mut;                            // the planted bug
	initial if (!$value$plusargs("mut=%d", mut)) mut = 0;
`endif
	wire        g_rd, g_we;
	wire [28:0] g_addr;
	wire  [7:0] g_bc, g_be;
	wire [63:0] g_din;
	wire  [3:0] m_busy, m_rdy;
	ka49_gfx dut (.clk(clk), .rst_pwr(rst_pwr), .rst(rst), .go(go), .we(we), .a(a), .be(be), .d(d), .ack(ack), .none(none), .rdat(rdat), .irq(irq),
		.ddr_busy(m_busy[0]), .ddr_burstcnt(g_bc), .ddr_addr(g_addr), .ddr_dout(x_dout), .ddr_dout_ready(m_rdy[0]), .ddr_rd(g_rd), .ddr_we(g_we),
		.ddr_din(g_din), .ddr_be(g_be), .clk_pix(clk_pix), .direct(direct), .hz72(hz72), .r(r), .g(g), .b(b), .hs(hs), .vs(vs), .de(de));
	assign x_busy = m_busy[2];
	assign x_rdy  = m_rdy[2];
	vxt_ddr_arb arb (.clk(clk), .reset(rst_pwr), .m_rd({1'b0, x_rd, 1'b0, g_rd}), .m_we({1'b0, x_we, 1'b0, g_we}),
		.m_addr({29'd0, x_addr, 29'd0, g_addr}), .m_burstcnt({24'h010101, g_bc}), .m_din({64'd0, x_din, 64'd0, g_din}), .m_be({8'd0, x_be, 8'd0, g_be}),
		.m_busy(m_busy), .m_dout_ready(m_rdy), .m_dout(x_dout), .ddr_busy(ddr_busy), .ddr_burstcnt(ddr_burstcnt), .ddr_addr(ddr_addr),
		.ddr_dout(ddr_dout), .ddr_dout_ready(ddr_dout_ready), .ddr_rd(ddr_rd), .ddr_din(ddr_din), .ddr_be(ddr_be), .ddr_we(ddr_we));
endmodule
`default_nettype wire
