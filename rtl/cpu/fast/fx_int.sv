// Integer execute: register file, forwarding, ALU, condition codes.
//
//   clock 1  operands: register file or a result still in flight, per byte
//   clock 2  ALU
//   clock 3  write the register; condition codes
//
// A result feeds the next instruction's clock 1 straight from the ALU, so
// dependent instructions run back to back. A byte or word result changes only
// those bytes of its register, so forwarding is chosen for each byte.
`default_nettype none
module fx_int (
	input  wire        clk,
	input  wire        rst,

	// clock 1: one operation, controls already decoded
	input  wire        i_valid,            // the operands are complete: execute
	input  wire        i_la, i_lb,         // load the a, b operand
	input  wire        i_za, i_zb,         // ... with 0 if not loaded
	input  wire        kill,               // drop what is in clocks 1 and 2
	input  wire  [4:0] i_ra, i_rb,         // 16-19: data of recent stores
	input  wire        i_aimm, i_bimm,     // use i_a / i_b, not the register
	input  wire [31:0] i_a, i_b,
	input  wire        i_we,
	input  wire  [4:0] i_rd,
	input  wire  [1:0] i_size,             // of the result: 0 b, 1 w, 2 l
	input  wire        i_nota, i_notb,     // invert into the adder
	input  wire  [1:0] i_cin,              // 0, 1, C, not C
	input  wire        i_logic,            // result from the logic unit
	input  wire  [1:0] i_lop,              // a, a|b, ~a&b, a^b
	input  wire        i_lnot,             // ~a for a
	input  wire  [2:0] i_ext,              // a extended first: <2> sign, <1:0> 1 b, 2 w
	input  wire        i_cc,               // sets the condition codes
	input  wire        i_borrow,           // C is a borrow
	input  wire        i_ckeep,            // C unchanged, V cleared
	input  wire        i_chold,            // C unchanged
	input  wire        i_cmp,              // compare: N signed less, V 0
	input  wire        i_q,                // N and Z of the quadword { b, result }
	input  wire        i_fd,               // with i_q: a D_floating number, N from a<15>
	input  wire        i_cset,             // the codes become i_cval
	input  wire  [3:0] i_cval,
	// autoincrement, with the operand it belongs to; written in clock 3
	input  wire        x_we,
	input  wire  [3:0] x_rd,
	input  wire [31:0] x_d,
	input  wire        x_h,                // ... from the other CPU
	// CALLS, RET: the frame registers with the last step; nothing may read
	// them as operands in the two clocks after
	input  wire        x_fc, x_fr,          // CALLS: FP = x_d, AP = x_fp; RET: FP = x_fp
	input  wire [31:0] x_fp,

	output reg         o_valid,            // clock 3
	output reg  [31:0] o_res,
	output wire  [3:0] o_be,               // register bytes written
	output wire  [4:0] o_rd,
	output wire        o_n, o_z, o_lt,     // of o_res: sign, zero, signed less
	output reg         o_ab,               // with o_res: the operands have a bit in common
	input  wire        cc_we,              // load the condition codes
	input  wire  [3:0] cc_d,
	output reg   [3:0] psl_cc,             // N Z V C
	output wire [31:0] o_a, o_b,           // the operands
	output wire [511:0] o_regs,
	output reg  [14:0] o_wr                // registers written now, not by the other CPU
);
	reg  [31:0] r [0:19];

	// ------------------------------------------------------- clock 1
	reg  [31:0] a, b;
	reg   [3:0] e_be;
	reg   [4:0] e_rd, w_rd;
	//                       // the operation in the ALU
	reg   [3:0] w_be;                       // ... in clock 3
	reg         xe_h, xw_h;
	reg         xe_we, xw_we, xe_fc, xw_fc, xe_fr, xw_fr;
	reg   [3:0] xe_rd, xw_rd;
	reg  [31:0] xe_d, xw_d;
	always @(posedge clk) begin
		xe_we <= x_we && !kill && !rst; xe_rd <= x_rd; xe_d <= x_d;
		xe_h <= x_h; xw_h <= xe_h;
		xe_fc <= x_fc && !kill && !rst; xw_fc <= xe_fc && !kill && !rst;
		xe_fr <= x_fr && !kill && !rst; xw_fr <= xe_fr && !kill && !rst;
		xw_we <= xe_we && !kill && !rst; xw_rd <= xe_rd; xw_d <= xe_d;
	end
	wire [31:0] res;
	wire  [3:0] ibe = !(i_we && i_valid) ? 4'b0000 :
	                  i_size == 2'd0 ? 4'b0001 : i_size == 2'd1 ? 4'b0011 : 4'b1111;
	wire [31:0] ra_v = r[i_ra], rb_v = r[i_rb];
	wire        ea = e_rd == i_ra, eb = e_rd == i_rb;
	wire        wa = w_rd == i_ra, wb = w_rd == i_rb;
	genvar g;
	generate for (g = 0; g < 4; g = g + 1) begin : g_lane
		wire [7:0] fa = (ea && e_be[g]) ? res[8*g +: 8] : (wa && w_be[g]) ? o_res[8*g +: 8] :
		                (xe_we && {1'b0, xe_rd} == i_ra) ? xe_d[8*g +: 8] : (xw_we && {1'b0, xw_rd} == i_ra) ? xw_d[8*g +: 8] : ra_v[8*g +: 8];
		wire [7:0] fb = (eb && e_be[g]) ? res[8*g +: 8] : (wb && w_be[g]) ? o_res[8*g +: 8] :
		                (xe_we && {1'b0, xe_rd} == i_rb) ? xe_d[8*g +: 8] : (xw_we && {1'b0, xw_rd} == i_rb) ? xw_d[8*g +: 8] : rb_v[8*g +: 8];
		always @(posedge clk) begin
			if (i_la) a[8*g +: 8] <= i_aimm ? i_a[8*g +: 8] : fa;
			else if (i_za) a[8*g +: 8] <= 8'd0;
			if (i_lb) b[8*g +: 8] <= i_bimm ? i_b[8*g +: 8] : fb;
			else if (i_zb) b[8*g +: 8] <= 8'd0;
		end
	end endgenerate

	reg         e_v, e_nota, e_notb, e_logic, e_lnot, e_cc, e_borrow, e_ckeep, e_chold, e_cmp;
	reg   [1:0] e_cin, e_lop, e_size;
	reg   [2:0] e_ext;
	always @(posedge clk) begin
		e_v <= i_valid && !rst && !kill; e_be <= (rst || kill) ? 4'b0 : ibe; e_rd <= i_rd; e_size <= i_size;
		e_nota <= i_nota; e_notb <= i_notb; e_cin <= i_cin;
		e_logic <= i_logic; e_lop <= i_lop; e_lnot <= i_lnot; e_ext <= i_ext;
		e_cc <= i_cc && i_valid && !rst && !kill; e_borrow <= i_borrow; e_ckeep <= i_ckeep; e_chold <= i_chold; e_cmp <= i_cmp;
	end

	// ------------------------------------------------------- clock 2
	wire  [3:0] cc_n;                       // codes the operation ahead leaves
	wire [31:0] x = a ^ {32{e_nota}};
	wire [31:0] y = b ^ {32{e_notb}};
	wire        ci = e_cin[1] ? cc_n[0] ^ e_cin[0] : e_cin[0];
	wire [32:0] sum = {1'b0, x} + {1'b0, y} + {32'b0, ci};
	wire [31:0] ax = {{16{!(|e_ext[1:0])}} & a[31:16] | {16{e_ext[2] && (e_ext[1] ? a[15] : a[7])}} & {16{|e_ext[1:0]}},
	                  e_ext[0] ? {8{e_ext[2] && a[7]}} : a[15:8], a[7:0]};
	wire [31:0] lg = e_lop == 2'd0 ? ax ^ {32{e_lnot}} : e_lop == 2'd1 ? a | b :
	                 e_lop == 2'd2 ? (a ^ {32{!e_lnot}}) & b : a ^ b;
	assign res = e_logic ? lg : sum[31:0];

	// ------------------------------------------------------- clock 3
	reg         w_cc, w_logic, w_borrow, w_ckeep, w_chold, w_cmp, w_c32;
	reg   [1:0] w_size;
	reg         e_cset, w_cset;
	reg   [3:0] e_cval, w_cval;
	always @(posedge clk) begin
		e_cset <= i_cset && i_valid && !kill && !rst; e_cval <= i_cval;
		w_cset <= e_cset && !kill && !rst; w_cval <= e_cval;
	end
	reg         e_fd, e_q, w_q, w_qn, w_qz;
	always @(posedge clk) begin e_q <= i_q; e_fd <= i_fd; w_q <= e_q; w_qn <= e_fd ? a[15] : b[31]; w_qz <= b == 32'd0; end
	reg   [5:0] w_x;                        // x ^ y at the size's top bit and above
	integer i;
	always @(posedge clk) begin
		o_valid <= e_v && !kill; o_res <= res; o_ab <= |(a & b); w_be <= kill ? 4'b0 : e_be; w_rd <= e_rd; w_size <= e_size;
		w_cc <= e_cc && !kill; w_logic <= e_logic; w_borrow <= e_borrow; w_ckeep <= e_ckeep; w_chold <= e_chold; w_cmp <= e_cmp;
		w_c32 <= sum[32];
		w_x <= {1'b0, x[31] ^ y[31], x[16] ^ y[16], x[15] ^ y[15], x[8] ^ y[8], x[7] ^ y[7]};
		for (i = 0; i < 4; i = i + 1) begin
			if (xw_we) r[xw_rd][8*i +: 8] <= xw_d[8*i +: 8];
			if (w_be[i]) r[w_rd][8*i +: 8] <= o_res[8*i +: 8];
			if (xw_fc) r[12][8*i +: 8] <= x_fp[8*i +: 8];
			if (xw_fc || xw_fr) r[13][8*i +: 8] <= xw_fc ? xw_d[8*i +: 8] : x_fp[8*i +: 8];
		end
		if (rst) w_be <= 4'b0;
	end
	// carries into and out of the top bit of the operand size
	wire ct = w_size == 2'd0 ? w_x[0] ^ o_res[7] : w_size == 2'd1 ? w_x[2] ^ o_res[15] : w_x[4] ^ o_res[31];
	wire co = w_size == 2'd0 ? w_x[1] ^ o_res[8] : w_size == 2'd1 ? w_x[3] ^ o_res[16] : w_c32;
	wire n0 = w_size == 2'd0 ? o_res[7] : w_size == 2'd1 ? o_res[15] : o_res[31];
	wire z0 = o_res[7:0] == 8'd0 && (w_size == 2'd0 || o_res[15:8] == 8'd0) && (!w_size[1] || o_res[31:16] == 16'd0);
	wire v0 = !w_logic && (ct ^ co);
	assign cc_n = w_cset ? w_cval : !w_cc ? psl_cc : {w_q ? w_qn : n0 ^ (w_cmp && v0), z0 && (!w_q || w_qz), v0 && !w_cmp && !w_ckeep,
	                                (w_ckeep || w_chold) ? psl_cc[0] : !w_logic && (co ^ w_borrow)};
	always @(posedge clk) psl_cc <= rst ? 4'b0 : cc_we ? cc_d : cc_n;
	assign o_a = a, o_b = b;
	assign o_be = w_be & {4{!w_rd[4]}}, o_rd = w_rd, o_n = n0, o_z = z0, o_lt = n0 ^ v0;
	integer n;
	always @* begin
		for (n = 0; n < 15; n = n + 1)
			o_wr[n] = xw_we && !xw_h && xw_rd == n[3:0] || w_be != 4'b0 && w_rd == n[4:0] || xw_fc && n == 12 || (xw_fc || xw_fr) && n == 13;
	end
	generate for (g = 0; g < 16; g = g + 1) begin : g_out assign o_regs[32*g +: 32] = r[g]; end endgenerate

endmodule
`default_nettype wire
