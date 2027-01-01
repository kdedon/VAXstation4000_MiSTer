// The cache on the SDRAM controller and a model of the module. Checks that no RAM
// is read where it is being written: the chip gives no defined data then.
`default_nettype none
module l2_tb #(parameter SB = 11, LB = 2, AB = 22, ROMMB = 31, CHIPS = 1, COLS = 9, WAY = 0, QUICK = 0, XROM = 0, RAMMB = 18, EXTRA = 0,
              MHZ = 100, MOVE = 0) (
	input  wire clk, ph, rst, mrst,
	input  wire s_valid, input wire [26:0] s_qa, input wire [63:0] s_d, input wire [7:0] s_be, output wire s_ready, s_err,
	input  wire dm_req, input wire [29:0] dm_pa, output wire dm_done, dm_fail, f_we, f_clr, output wire [26:0] f_qa, output wire [63:0] f_d,
	input  wire im_req, input wire [29:4] im_pa, output wire im_ack, im_bad, output wire [127:0] im_d,
	input  wire o_stb, o_we, o_lock, input wire [29:0] o_adr, input wire [31:0] o_dat, input wire [3:0] o_sel, output wire o_ack, o_err, output wire [31:0] o_rdat, input wire o_unlk, input wire o_hold, output wire o_held,
	input  wire d_stb, d_we, input wire [29:0] d_adr, input wire [31:0] d_dat, input wire [3:0] d_sel, output wire d_ack, d_err, output wire [31:0] d_rdat,
	output wire io_stb, io_we, output wire [29:0] io_adr, output wire [31:0] io_dat, output wire [3:0] io_sel, input wire io_ack, io_err, input wire [31:0] io_rdat,
	input  wire fl_req, fl_all, input wire [29:4] fl_adr, output wire fl_ack,
	output wire ready,
	output reg  [31:0] bad,                // rules broken
	output reg  [31:0] n_miss, n_wb, n_hold,
	output wire quiet, lock_dma
);
	wire         r_go, r_v, w_go, w_free, x_req; wire [19:3] x_a;
	wire  [26:4] r_an, w_a;
	wire [LB-1:0] r_q, w_q;
	wire  [63:0] r_d, w_dat;
	reg          x_v; reg [63:0] x_d;
	wire        o_io = 1'b0;
	l2_cache #(.SB(SB), .LB(LB), .AB(AB), .ROMMB(ROMMB), .XROM(XROM)) dut (.mem_mb(8'(RAMMB)), .*);
	wire [12:0] a; wire [1:0] ba; wire ncs, nras, ncas, nwe, oe; wire [15:0] dqo, dqi;
	sdram_line #(.MHZ(MHZ), .LB(LB), .EXTRA(EXTRA)) sdram (.clk(clk), .rst(mrst), .clr(rst), .ready(ready), .late(late), .quick(1'(QUICK)), .w_d(w_dat),
		.sd_a(a), .sd_ba(ba), .sd_ncs(ncs), .sd_nras(nras), .sd_ncas(ncas), .sd_nwe(nwe), .sd_dq_o(dqo), .sd_dq_oe(oe), .sd_dq_i(dqi), .*);
	int cbad;
	// MOVE: late changes at any time; the module's way is that of the read
	reg [1:0] late = 2'(WAY);
	always @(posedge clk) if (MOVE != 0 && $urandom % 40 == 0) late <= 2'($urandom % 3);
	always @* if (MOVE != 0) chip.way = int'(sdram.lt);
	sdram_chip #(.CHIPS(CHIPS), .COLS(COLS), .WAY(WAY), .QUICK(QUICK), .NOW(2 * MHZ)) chip (.clk(clk), .a(a), .ba(ba), .ncs(ncs), .nras(nras), .ncas(ncas), .nwe(nwe),
		.oe(oe), .dq_i(dqo), .dq_o(dqi), .bad(cbad));
	// where a 16-bit word of memory is in the module
	function int loc(input int ad);
		automatic bit [25:0] w = 26'(ad); automatic bit [1:0] b = w[10:9] ^ w[17:16];
		automatic bit [26:0] z = COLS == 9 ? {3'd0, b, w[23:11], w[8:0]} : {1'b0, w[25], b, w[23:11], w[24], w[8:0]};
		return int'(z);
	endfunction
	// the ROM's own memory
	reg [15:0] xrom [0:XROM ? 262143 : 0];
	int xw = 0, xn = 0;
	always @(posedge clk) begin
		x_v <= 0; x_d <= {$urandom, $urandom};
		if (rst || !x_req) begin xn <= 0; xw <= 6 + int'($urandom % 60); end
		else if (xn < 1 << LB) begin
			xw <= xw - 1;
			if (xw <= 0) begin
				automatic bit [17:0] ad = 18'({x_a + 17'(xn), 2'b00} - 19'h20000);
				x_v <= 1; x_d <= {xrom[ad|3], xrom[ad|2], xrom[ad|1], xrom[ad]}; xn <= xn + 1; xw <= int'($urandom % 9);
			end
		end
	end
	assign quiet = dut.hp == dut.tp;
	assign lock_dma = dut.locked && dut.p_dn[0] && !dut.h_bad && dut.h_op == 3'd2;
	export "DPI-C" function poke;
	function void poke(input int ad, input int d); if (XROM && ad >= 32'h4000000) xrom[18'(ad - 32'h20000)] = d[15:0]; else chip.mem[loc(ad)] = d[15:0]; endfunction
	export "DPI-C" function peek;
	function int peek(input int ad); peek = {16'd0, chip.mem[loc(ad)]}; endfunction
	initial begin bad = 0; n_miss = 0; n_wb = 0; n_hold = 0; end
	wire rds = dut.a_op == 3'd1 || dut.a_op == 3'd3;
	always @(posedge clk) if (cbad != 0) bad <= bad + 1;
	always @(posedge clk) if (!rst && cbad == 0) begin
		n_miss <= n_miss + {31'd0, dut.start}; n_hold <= n_hold + {31'd0, dut.hold}; n_wb <= n_wb + {31'd0, dut.m_wgo};
		if (dut.a_v && dut.w_tw && !(dut.a_op == 3'd3 && !dut.a_1) && dut.w_ix[LB +: SB] == dut.a_qa[LB +: SB]) begin bad <= bad + 1; $display("tag RAM collision op %0d", dut.a_op); end
		if (dut.a_v && dut.w_dw && dut.a_op == 3'd3 && dut.w_ix[LB +: SB] == dut.a_qa[LB +: SB]) begin bad <= bad + 1; $display("dirty RAM collision"); end
		if (dut.a_v && rds && dut.w_we && dut.w_ix == dut.a_qa[SB+LB-1:0]) begin bad <= bad + 1; $display("data RAM collision op %0d", dut.a_op); end
		if (dut.look && dut.take && dut.lp[3:0] == dut.tp[3:0]) begin bad <= bad + 1; $display("ring collision"); end
		if (dut.t_v && dut.t_op == 3'd0 && !dut.t_nop && dut.take && dut.t_slot == dut.tp[3:0]) begin bad <= bad + 1; $display("ring data collision"); end
		if (dut.take && dut.cnt >= 5'd16) begin bad <= bad + 1; $display("ring full"); end
		if (dut.fv && dut.t_v) begin bad <= bad + 1; $display("a quadword from memory finds the pipeline in use"); end
		if (dut.h_vi && !w_free) begin bad <= bad + 1; $display("old line's buffer in use"); end
		if (dut.fv && dut.ms != 3'd5) begin bad <= bad + 1; $display("early"); end
		if (r_v && dut.ms != 3'd5) begin bad <= bad + 1; $display("data nobody waits for"); end
		if (dut.s0_v && dut.a_two) begin bad <= bad + 1; $display("two at A"); end
	end
endmodule
`default_nettype wire
