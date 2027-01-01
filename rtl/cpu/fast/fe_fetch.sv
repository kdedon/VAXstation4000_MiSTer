// Instruction fetch: a virtually addressed cache of 16-byte lines, read ahead
// in order from the last redirect.
//
//   clock 1  line address into the RAMs
//   clock 2  tag compare; line registered for the walker
//
// Each line may have a branch target: a taken branch starting at byte bo goes
// to bt. The target's line is then sent next, not the one that follows.
//
// Every entry has the number of the flush before it. A flush counts up, and
// only every 2^G-th one goes through the entries.
`default_nettype none
module fe_fetch #(parameter IX = 9, G = 8) (      // log2 lines, bits of the flush number
	input  wire         clk,
	input  wire         rst,
	input  wire         flush,             // forget every line; a redirect must follow
	input  wire         redir,
	input  wire  [31:0] redir_pc,

	input  wire         f_ready,
	output reg          f_valid,
	output reg  [127:0] f_data,
	output reg          f_bad,
	output reg   [27:0] f_va,
	output reg          f_tk,              // follow the branch at byte f_bo
	output reg    [3:0] f_bo,
	output reg          f_bop,
	output reg   [31:0] f_to,              // to here: the next line, entered at byte <3:0>
	output reg          f_cal,             // it is a call

	input  wire         b_we,              // set or clear a line's target
	input  wire         b_set,
	input  wire  [31:0] b_pc,              // the branch
	input  wire  [31:0] b_tgt,
	input  wire         b_op,              // b_pc holds its opcode, not just its displacement
	input  wire         b_cal,             // a call, not a branch

	output reg          im_req,            // line wanted, held until im_ack
	output reg   [27:0] im_va,
	input  wire         im_ack,
	input  wire         im_bad,
	input  wire [127:0] im_d,
	input  wire   [1:0] im_lim,            // the outermost mode that may read it
	input  wire   [1:0] mode               // changes only before a redirect
);
	localparam TW = 28 - IX;
	(* ramstyle = "M10K, no_rw_check" *) reg [127:0] m [0:(1<<IX)-1];
	(* ramstyle = "M10K, no_rw_check" *) reg [TW+G+2:0] tg [0:(1<<IX)-1];   // { mode, valid, flush, line tag }
	(* ramstyle = "M10K, no_rw_check" *) reg [TW+G+38:0] bm [0:(1<<IX)-1];
	reg [TW+G+38:0] bq;                    // { call, valid, flush, line tag, opcode, byte, target }
	reg [G-1:0] gn;
	reg         hold;                      // flushed: nothing to fetch before the redirect
	reg         stop;                      // behind a bad line all are bad
	reg         bw;                        // written while it was read: not to be used
	reg   [3:0] so;                        // where the line is entered
	reg [127:0] q;
	reg  [TW+G+2:0] tq;
	reg  [27:0] pc, pc2;
	reg         v2, drop, clr;             // drop: the line awaited is not wanted now
	reg         nofill;                    // ... and must not be kept
	reg  [IX-1:0] cp;

	wire        en = !f_valid || f_ready;
	wire        hit = tq[TW+G:0] == {1'b1, gn, pc2[27:IX]} && mode <= tq[TW+G+1 +: 2];
	wire        tk = !bw && bq[37 +: TW+G+1] == {1'b1, gn, pc2[27:IX]} && bq[35:32] >= so;
	wire        miss = v2 && !hit && en;
	wire        fillw = im_ack && im_req && !im_bad && !nofill && !clr;
	wire [27:0] npc = redir ? redir_pc[31:4] : pc;
	wire [27:0] rpc = (en || redir) ? npc : pc2;

	always @(posedge clk) begin
		if (fillw) m[im_va[IX-1:0]] <= im_d;
		if (clr || fillw) tg[clr ? cp : im_va[IX-1:0]] <= clr ? {(TW+G+3){1'b0}} : {im_lim, 1'b1, gn, im_va[27:IX]};
		// flushed: what is decoded until the redirect may be old code
		if (clr || b_we && !hold) bm[clr ? cp : b_pc[4 +: IX]] <= {b_cal, b_set && !clr, gn, b_pc[31 -: TW], b_op, b_pc[3:0], b_tgt};
		bq <= bm[rpc[IX-1:0]];
		q <= m[rpc[IX-1:0]]; tq <= tg[rpc[IX-1:0]];
		bw <= b_we && b_pc[4 +: IX] == rpc[IX-1:0];
`ifdef CHECK
		// an entry read while it is written: anything, but the tag that fits
		if (b_we && b_pc[4 +: IX] == rpc[IX-1:0]) bq <= {1'($urandom), 1'b1, gn, rpc[27:IX], 5'($urandom), $urandom};
		if (fillw && im_va[IX-1:0] == rpc[IX-1:0]) begin q <= {4{$urandom}}; tq <= {2'd3, 1'b1, gn, rpc[27:IX]}; end
`endif
	end
	always @(posedge clk) begin
		if (en) begin
			f_valid <= v2 && hit && !im_req; f_data <= q; f_bad <= 1'b0;
			f_va <= pc2; f_tk <= tk; f_bo <= bq[35:32]; f_bop <= bq[36]; f_to <= bq[31:0]; f_cal <= bq[TW+G+38];
			pc2 <= pc; v2 <= !im_req && !clr;
			if (!im_req && !clr) pc <= pc + 28'd1;
			if (v2 && hit && !im_req) begin
				so <= tk ? bq[3:0] : 4'd0;
				if (tk) begin pc <= bq[31:4]; v2 <= 1'b0; end
			end
			if (miss && !im_req) begin
				im_req <= 1'b1; im_va <= pc2; v2 <= 1'b0; pc <= pc2;
			end
		end
		if (im_req && im_ack) begin
			im_req <= 1'b0;
			if (!drop) begin                 // hand the line straight on
				f_valid <= 1'b1; f_data <= im_d; f_bad <= im_bad; f_va <= im_va; f_tk <= 1'b0; so <= 4'd0; pc <= im_va + 28'd1; v2 <= 1'b0;
			end
			drop <= 1'b0;
		end
		if (redir) begin
			f_valid <= 1'b0; so <= redir_pc[3:0];
			// the RAMs read the new line in this clock already
			v2 <= !clr && !im_req; pc2 <= npc; pc <= npc + {27'd0, !clr && !im_req};
			if (im_req && !im_ack) drop <= 1'b1;
			else im_req <= 1'b0;
		end
		if (clr) cp <= cp + 1'b1;
		if (&cp) clr <= 1'b0;
		if (stop && !redir) begin
			v2 <= 1'b0;
			if (en) begin f_valid <= 1'b1; f_bad <= 1'b1; f_va <= f_va + 28'd1; f_tk <= 1'b0; end
		end
		if (redir) stop <= 1'b0;
		else if (im_req && im_ack && im_bad && !drop) stop <= 1'b1;
		if (redir) hold <= 1'b0;
		if (flush) begin gn <= gn + 1'b1; hold <= 1'b1; end
		if (rst || flush && &gn) begin clr <= 1'b1; cp <= 0; end
		if (rst || flush || hold && !redir) begin v2 <= 1'b0; f_valid <= 1'b0; end
		if (im_ack) nofill <= 1'b0;
		else if (flush && im_req) nofill <= 1'b1;
		if (rst) begin gn <= 0; hold <= 1'b0; stop <= 1'b0; nofill <= 1'b0; im_req <= 1'b0; drop <= 1'b0; end
	end
endmodule
`default_nettype wire
