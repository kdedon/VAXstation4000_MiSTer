// Small 8-bit accumulator machine that runs the SCSI chip's sequencer and the
// targets. Two clocks an instruction:
//
//   ph 0   ir decoded: data RAM addressed or written, port written, jump
//   ph 1   operand there: accumulator and flags; program RAM reads the next
//
// The data RAM is free in ph 1: the outside has it then (x_*), its data
// standing on q in the ph 0 after.
//
// Instruction, 20 bits:
//   00 fff ss n F a aaaaaaaaaa     A = A fff operand     (n: flags only)
//   01 0.. .i . F a aaaaaaaaaa     store A               (i: indexed)
//   01 1.............ppppp         A to port ppppp
//   10 v cccc . aaaaaaaaaaaa       jump if condition cccc differs from v
//   11 v cccc r aaaaaaaaaaaa       call, or with r return, on the same terms
//   fff  LD ADD ADC SUB SBC AND OR XOR; ss  RAM, constant, port, RAM + X
//   F    the chip's FIFO instead of the address
// Indexed, F is the address's top bit and the bit after it means that X
// counts up. X is ORed into the address. The carry is the borrow of a
// subtraction.
`default_nettype none
module scsi_cpu #(
	parameter PROG = "rtl/ka49/scsi/scsi-prog.hex",
	parameter DATA = "rtl/ka49/scsi/scsi-data.hex",
	parameter PN   = 4096                   // program words, at most 4096
) (
	input  wire        clk, rst,
	output reg         ph,

	input  wire        x_we,                // the outside's turn, in ph 1
	input  wire  [9:0] x_a,
	input  wire  [7:0] x_d,
	output wire  [7:0] q,

	input  wire  [9:0] f_a,                 // where the FIFO's next byte goes or stands
	output wire        f_put, f_get,

	output wire        o_stb,               // in ph 0
	output wire  [4:0] o_port,
	output reg   [7:0] acc,
	output wire        i_stb,               // in ph 1: the port's data are taken
	output wire  [2:0] i_port,
	input  wire  [7:0] i_d,
	output wire        cy,
	input  wire [15:0] cond                 // [2:0] unused: always, zero, carry
);
	localparam PA = $clog2(PN);
	(* ramstyle = "M10K, no_rw_check" *) reg [19:0] prog [0:PN-1];
	(* ramstyle = "M10K, no_rw_check" *) reg  [7:0] data [0:2047];
	initial begin $readmemh(PROG, prog); $readmemh(DATA, data); end

	reg  [19:0] ir;
	reg  [PA-1:0] pc;
	(* ramstyle = "MLAB, no_rw_check" *) reg [PA-1:0] stk [0:31];
	reg   [4:0] sp;                         // calls nest up to 32 deep
	reg   [7:0] x, mq;
	reg         zf, cf, run;                // run: ir holds an instruction
	assign q = mq;

	wire        alu = ir[19:18] == 2'b00, st = ir[19:17] == 3'b010, out = ir[19:17] == 3'b011;
	wire        ix  = ir[13] && (st || ir[14]);
	wire        ram = st || alu && (ir[14:13] == 2'b00 || ir[14:13] == 2'b11);
	wire        c0  = run && !ph, c1 = run && ph;
	assign      cy = cf;
	assign      f_put = c0 && st && !ix && ir[11];
	assign      f_get = c0 && alu && ir[14:13] == 2'b00 && ir[11];
	assign      o_stb = c0 && out;
	assign      o_port = ir[4:0];
	assign      i_stb = c1 && alu && ir[14:13] == 2'b10;
	assign      i_port = ir[2:0];

	// ------------------------------------------------------------ data RAM
	wire [10:0] ma = ph ? {1'b0, x_a} : ix ? {ir[11], ir[9:0] | {2'b00, x}} : ir[11] ? {1'b0, f_a} : ir[10:0];
	wire        mwe = ph ? x_we : run && st;
	always @(posedge clk) begin
		if (mwe) data[ma] <= ph ? x_d : acc;
		mq <= data[ma];
`ifdef CHECK
		if (mwe) mq <= $random;
`endif
	end

	// ------------------------------------------------------------ arithmetic
	wire  [2:0] fn = ir[17:15];
	wire  [7:0] b = ir[14:13] == 2'b01 ? ir[7:0] : ir[14:13] == 2'b10 ? i_d : mq;
	wire        sub = fn == 3'd3 || fn == 3'd4;
	wire        ci = fn == 3'd2 ? cf : fn == 3'd4 ? !cf : sub;
	wire  [8:0] sum = {1'b0, acc} + {1'b0, b ^ {8{sub}}} + {8'd0, ci};
	wire        arith = fn >= 3'd1 && fn <= 3'd4;
	reg   [7:0] r;
	always @* case (fn)
		3'd0:    r = b;
		3'd5:    r = acc & b;
		3'd6:    r = acc | b;
		3'd7:    r = acc ^ b;
		default: r = sum[7:0];
	endcase
	always @(posedge clk) begin
		if (c1 && alu) begin
			if (!ir[12]) acc <= r;
			zf <= r == 8'h00;
			if (arith) cf <= sum[8] ^ sub;
		end
		if (o_stb && o_port == 5'd0) x <= acc;
		else if (c0 && ram && ix && ir[10]) x <= x + 8'd1;
	end

	// ------------------------------------------------------------ sequence
	wire [15:0] cc = {cond[15:3], cf, zf, 1'b1};
	wire        take = ir[19] && cc[ir[16:13]] != ir[17];
	wire [PA-1:0] nx = pc + 1'b1;
	always @(posedge clk) begin
		ph <= !ph;
		if (ph) begin ir <= prog[pc]; run <= 1'b1; end
		if (c0) begin
			pc <= !take ? nx : ir[18] && ir[12] ? stk[sp - 5'd1] : ir[PA-1:0];
			if (take && ir[18]) sp <= ir[12] ? sp - 5'd1 : sp + 5'd1;
		end
		if (c0 && take && ir[18] && !ir[12]) stk[sp] <= nx;
		if (rst) begin pc <= {PA{1'b0}}; run <= 1'b0; end
	end
	initial begin ph = 1'b0; run = 1'b0; pc = {PA{1'b0}}; sp = 5'd0; end
endmodule
`default_nettype wire
