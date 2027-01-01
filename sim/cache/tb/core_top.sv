// The pipeline on the cache, the SDRAM controller and a model of the module.
// Mapping is off, so an instruction line's address needs no translation.
`default_nettype none
module core_top #(parameter SB = 11, LB = 2, WAY = 0) (
	input  wire clk, ph, rst, mrst, output wire ready,
	input  wire mapen, input wire [1:0] mode, pmode, input wire [3:0] psw, input wire irq, tb_clr, ic_flush,
	input  wire [4:0] irl, slow_ipl, output wire [4:0] ipl, input wire is, input wire [31:0] ksp, ssp, isp, icr,
	output wire slow_req, slow_fpd, output wire [3:0] slow_cc, output wire [31:0] slow_pc, input wire slow_done, input wire [31:0] slow_npc,
	input  wire [9:0] mem_mb, input wire [1:0] slow,
	input  wire h_we, input wire [3:0] h_rd, input wire [31:0] h_d, input wire h_ccwe, input wire [3:0] h_cc,
	output wire [511:0] regs, output wire [3:0] cc,
	output wire tm_req, dm_req, dm_wr, output wire [31:0] dm_va, output wire [29:0] dm_pa,
	output wire s_valid, output wire [26:0] s_qa, output wire [63:0] s_d, output wire [7:0] s_be, output wire s_ready,
	output wire retire, output wire [31:0] retire_pc,
	input  wire o_stb, o_we, input wire [29:0] o_adr, input wire [31:0] o_dat, input wire [3:0] o_sel, output wire o_ack,
	output reg  [31:0] n_miss, n_wb, n_dm, n_im, n_dmc, n_imc, n_full
);
	wire         im_req, im_ack, im_bad, dm_done, dm_fail, f_we, f_clr;
	wire  [27:0] im_va;
	wire [127:0] im_d;
	wire  [26:0] f_qa;
	wire  [63:0] f_d;
	wire         r_go, r_v, w_go, w_free;
	wire  [26:4] r_an, w_a;
	wire [LB-1:0] r_q, w_q;
	wire  [63:0] r_d, w_dat;
	wire       dev = 1'b0, slow_held = 1'b0, slow_hold;
	fx_core core (.clk(clk), .rst(rst), .tb_we(1'b0), .tb_vpn(23'd0), .tb_pte(26'd0), .r_wr(), .im_lim(2'd3), .*);
	l2_cache #(.SB(SB), .LB(LB)) l2 (.o_io(1'b0), .clk(clk), .ph(ph), .rst(rst), .mem_mb(8'd18), .im_pa(im_va[25:0]),
		.s_err(), .o_lock(1'b0), .o_err(), .o_rdat(), .o_unlk(1'b0), .o_hold(1'b0), .o_held(),
		.d_stb(1'b0), .d_we(1'b0), .d_adr(30'd0), .d_dat(32'd0), .d_sel(4'd0), .d_ack(), .d_err(), .d_rdat(),
		.io_stb(), .io_we(), .io_adr(), .io_dat(), .io_sel(), .io_ack(1'b0), .io_err(1'b0), .io_rdat(32'd0),
		.fl_req(1'b0), .fl_all(1'b0), .fl_adr(26'd0), .fl_ack(), .x_req(), .x_a(), .x_v(1'b0), .x_d(64'd0), .*);
	wire [12:0] a; wire [1:0] ba; wire ncs, nras, ncas, nwe, oe; wire [15:0] dqo, dqi; int cbad;
	sdram_line #(.LB(LB)) sdram (.clk(clk), .rst(mrst), .clr(rst), .ready(ready), .late(2'(WAY)), .quick(1'b0), .w_d(w_dat),
		.sd_a(a), .sd_ba(ba), .sd_ncs(ncs), .sd_nras(nras), .sd_ncas(ncas), .sd_nwe(nwe), .sd_dq_o(dqo), .sd_dq_oe(oe), .sd_dq_i(dqi), .*);
	sdram_chip #(.WAY(WAY)) chip (.clk(clk), .a(a), .ba(ba), .ncs(ncs), .nras(nras), .ncas(ncas), .nwe(nwe), .oe(oe), .dq_i(dqo), .dq_o(dqi), .bad(cbad));
	always @(posedge clk) if (cbad != 0) $fatal(1, "chip");
	export "DPI-C" function poke;
	function void poke(input int ad, input int d);
		automatic bit [23:0] w = 24'(ad); chip.mem[{w[10:9] ^ w[17:16], w[23:11], w[8:0]}] = d[15:0];
	endfunction
	initial begin n_miss = 0; n_wb = 0; n_dm = 0; n_im = 0; n_dmc = 0; n_imc = 0; n_full = 0; end
	always @(posedge clk) if (!rst && !l2.init) begin
		n_miss <= n_miss + 32'(l2.start); n_wb <= n_wb + 32'(l2.m_wgo);
		n_dm <= n_dm + 32'(dm_done); n_im <= n_im + 32'(im_ack); n_dmc <= n_dmc + 32'(dm_req); n_imc <= n_imc + 32'(im_req);
		n_full <= n_full + 32'(core.wn >= 5'd8);
	end
endmodule
`default_nettype wire
