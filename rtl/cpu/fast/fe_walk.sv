// Instruction walker: finds one instruction component a clock.
//
//   16-byte fetch lines -> ring of 2 lines, each byte tagged with the length
//   it would give as a specifier and with what it means as an opcode
//
//   clock 1  pick the tags at ptr, length, next ptr   (the loop)
//   clock 2  pull the component's bytes out of the ring
//
// When the output is held, clock 1 puts one more component aside and only then
// stops: the loop never waits for o_stall itself.
//
// A component is an opcode with its first specifier or branch displacement,
// a later specifier, an index prefix, immediate data or a displacement:
//
//   C1 A2 08 53 54   addl3 8(r2), r3, r4  ->  [C1 A2 08] [53] [54]
//
// An opcode the fast pipeline does not run is sent alone (o_slow) and the
// walk stops until the next redirect.
`default_nettype none
module fe_walk (
	input  wire         clk,
	input  wire         rst,

	input  wire         redir,       // start again at redir_pc
	input  wire  [31:0] redir_pc,

	input  wire         pause,       // take no line
	output wire         f_want,      // a line is there and could be taken, pause aside
	output wire         f_ready,     // a line can be taken
	input  wire         f_valid,     // the next line in order
	input  wire [127:0] f_data,
	input  wire         f_bad,       // its fetch faulted
	input  wire  [27:0] f_va,        // its address<31:4>
	input  wire         f_tk,        // a branch at byte f_bo goes on at f_to,
	input  wire   [3:0] f_bo,        // in the next line
	input  wire  [31:0] f_to,
	input  wire         f_cal,       // it is a call
	input  wire         f_bop,       // that byte is its opcode

	input  wire         o_stall,     // hold the output
	output reg          o_valid,
	output reg          o_first,     // begins an instruction
	output reg          o_last,      // ends it
	output reg          o_slow,
	output reg          o_bad,       // from a line whose fetch faulted
	output reg          o_tk,        // a branch or call that was followed
	output reg   [31:0] o_to,        // to here
	output reg          o_spec,      // has a specifier byte
	output reg          o_index,     // it is an index prefix
	output reg          o_imm,       // immediate data only
	output reg          o_disp,      // a branch displacement
	output reg    [1:0] o_immq,      // 1, 2: longword of a quadword immediate
	output reg    [2:0] o_num,       // which specifier
	output reg    [7:0] o_op,        // valid with o_first
	output reg    [7:0] o_cop,       // the opcode this component belongs to
	output reg    [7:0] o_sb,        // the specifier byte
	output reg   [31:0] o_data,      // bytes after it, not extended
	output reg   [31:0] o_pc,        // address of the component
	output reg    [2:0] o_len
);
	`include "fe_optags.svh"

	// specifier byte: extra bytes after it (0, 1, 2, 4), index, immediate
	function [4:0] sptag(input [7:0] b);
		casez (b)
		8'h8f:   sptag = 5'b1_0_000;            // immediate
		8'h9f:   sptag = 5'b0_0_100;            // absolute
		8'h4?:   sptag = 5'b0_1_000;            // index
		8'ha?, 8'hb?: sptag = 5'b0_0_001;
		8'hc?, 8'hd?: sptag = 5'b0_0_010;
		8'he?, 8'hf?: sptag = 5'b0_0_100;
		default: sptag = 5'b0_0_000;
		endcase
	endfunction

	// ---------------------------------------------------------- the ring
	reg [255:0] by_q;
	reg [159:0] st_q;
	reg [191:0] ot_q;
	wire  [7:0] by [0:31];
	wire  [4:0] st [0:31];
	wire  [5:0] ot [0:31];
	reg   [1:0] have;                       // line present
	reg   [1:0] left_q;                     // ... but a branch has left it
	reg   [1:0] bad;
	reg         wl;                         // line written next
	reg   [4:0] ptr;
	reg   [4:0] ptr2;                       // component in clock 2
	reg         v2;
	reg         go;                         // walking
	reg  [27:0] base [0:1];                 // address<31:4> of each line
	reg  [31:0] tk_q;                       // followed branches, by byte
	reg   [1:0] ltk;                        // the line has one
	(* ramstyle = "logic" *) reg [31:0] lto [0:1];
	reg   [1:0] lop, lcal;

	assign f_ready = go && !have[wl] && !pause;
	assign f_want = go && !have[wl] && f_valid;
	wire take = f_valid && f_ready;

	genvar g;
	generate for (g = 0; g < 32; g = g + 1) begin : g_ring
		wire [7:0] in = f_data[8*(g % 16) +: 8];
		assign by[g] = by_q[8*g +: 8];
		assign st[g] = st_q[5*g +: 5];
		assign ot[g] = ot_q[6*g +: 6];
		always @(posedge clk)
			if (take && wl == (g >= 16)) begin
				by_q[8*g +: 8] <= in;
				st_q[5*g +: 5] <= sptag(in);
				ot_q[6*g +: 6] <= optag(in);
				tk_q[g] <= f_tk && f_bo == g % 16;
			end
	end endgenerate

	// ------------------------------------------------- clock 1: the loop
	reg         inop;                       // the next byte is an opcode
	reg   [2:0] left;                       // specifiers still to come
	reg   [1:0] bdisp;
	reg         immwait;                    // the next bytes are an immediate
	reg   [1:0] immq;
	reg   [2:0] num;
	reg   [7:0] sizes;                      // this specifier's size in <1:0>
	reg   [7:0] op1;                        // opcode, for its sizes
	reg         newop;                      // op1 is new: sizes from the table
	reg         newskip;                    // ... its first specifier is done

	wire  [4:0] ptr1 = ptr + 5'd1;
	wire  [4:0] s0 = st[ptr], s1 = st[ptr1];
	wire  [5:0] t0 = ot[ptr];
	wire        t_fast = t0[5];
	wire  [2:0] t_n = t0[4:2];
	wire  [1:0] t_bd = t0[1:0];

	wire        hc = have[ptr[4]], hn = have[~ptr[4]] && !left_q[~ptr[4]];

	reg   [2:0] len;
	// the component ends within this line, or the next one is there
	reg         fits;
	always @*
		case (ptr[3:0])
		4'd11: fits = len <= 3'd5;
		4'd12: fits = len <= 3'd4;
		4'd13: fits = len <= 3'd3;
		4'd14: fits = len <= 3'd2;
		4'd15: fits = len <= 3'd1;
		default: fits = 1'b1;
		endcase
	wire        ok = go && hc && (hn || fits);
	reg         c_spec, c_index, c_imm, c_disp, c_last, c_slow;
	reg         n_inop, n_immwait;
	reg   [2:0] n_left, n_num;
	reg   [1:0] n_bdisp, n_immq;
	wire  [7:0] opsz = opsize(op1);
	wire  [7:0] cursz = !newop ? sizes : newskip ? {2'b00, opsz[7:2]} : opsz;
	wire  [4:0] sx = inop ? s1 : s0;        // the specifier byte's tags
	wire  [2:0] rem = inop ? t_n : left;    // specifiers, this one included
	wire  [1:0] bd = inop ? t_bd : bdisp;

	always @* begin
		len = 3'd1; c_spec = 1'b0; c_index = 1'b0; c_imm = 1'b0;
		c_disp = 1'b0; c_last = 1'b0; c_slow = 1'b0;
		n_inop = 1'b0; n_immwait = 1'b0; n_immq = 2'd0;
		n_left = rem; n_bdisp = bd; n_num = inop ? 3'd0 : num;
		if (inop && !t_fast) begin
			c_slow = 1'b1; c_last = 1'b1; n_inop = 1'b1;
		end else if (immwait) begin
			c_imm = 1'b1;
			case (cursz[1:0])
			2'd0: len = 3'd1;
			2'd1: len = 3'd2;
			default: len = 3'd4;
			endcase
			n_immq = immq;
			if (cursz[1:0] == 2'd3 && immq != 2'd2) begin
				n_immwait = 1'b1; n_immq = 2'd2;
			end else begin
				n_immq = 2'd0;
				n_left = left - 3'd1; n_num = num + 3'd1;
				c_last = left == 3'd1 && bdisp == 2'd0;
				n_inop = c_last;
			end
		end else if (rem != 3'd0) begin
			c_spec = 1'b1;
			c_index = sx[3];
			len = {2'b00, inop} + 3'd1 + sx[2:0];
			if (sx[4]) begin
				n_immwait = 1'b1; n_immq = 2'd1;
			end else if (!sx[3]) begin
				n_left = rem - 3'd1; n_num = (inop ? 3'd0 : num) + 3'd1;
				c_last = rem == 3'd1 && bd == 2'd0;
				n_inop = c_last;
			end
		end else if (bd != 2'd0) begin
			c_disp = 1'b1; c_last = 1'b1; n_inop = 1'b1;
			len = {2'b00, inop} + {1'b0, bd};
		end else begin
			c_last = 1'b1; n_inop = 1'b1;       // no operands
		end
	end

	wire        adv = !(v2 && o_stall && o_valid);  // clock 2 can take one
	reg         sv;                         // one is put aside
	wire        step = ok && !sv;
	wire        c_tk = tk_q[ptr] && c_last && (c_disp || c_spec) && inop == lop[ptr[4]];
	wire  [4:0] sptr = ptr + {2'b00, len};
	wire  [4:0] nptr = c_tk ? {~ptr[4], lto[ptr[4]][3:0]} : sptr;

	// clock 2's description of the component
	reg         r_first, r_last, r_slow, r_tk, r_spec, r_index, r_imm, r_disp;
	reg   [1:0] r_immq;
	reg   [2:0] r_num, r_len;
	wire [20:0] c = {ptr, inop, c_last, c_slow, c_tk, c_spec, c_index, c_imm, c_disp,
	                 (c_imm && cursz[1:0] == 2'd3) ? immq : 2'd0, inop ? 3'd0 : num, len};
	reg  [20:0] sc;                         // the one put aside

	always @(posedge clk) begin
		if (take) begin
			have[wl] <= 1'b1; left_q[wl] <= 1'b0; bad[wl] <= f_bad; base[wl] <= f_va;
			ltk[wl] <= f_tk; lto[wl] <= f_to; lop[wl] <= f_bop; lcal[wl] <= f_cal; wl <= ~wl;
		end
		if (step) begin
			ptr <= nptr;
			inop <= n_inop; left <= n_left; bdisp <= n_bdisp;
			immwait <= n_immwait; immq <= n_immq; num <= n_num;
			newop <= inop;
			newskip <= c_spec && !c_index && !n_immwait;
			sizes <= (inop || c_index || n_immwait) ? cursz : {2'b00, cursz[7:2]};
			if (c_tk) left_q[ptr[4]] <= 1'b1;
			if (c_slow) go <= 1'b0;
		end
		// a line is free once clock 2 has read past it
		if (v2 && adv && ptr2[4] != (sv ? sc[20] : ptr[4]))
			have[ptr2[4]] <= 1'b0;
		if (rst || redir) begin
			have <= 2'b00; wl <= redir_pc[4]; ptr <= redir_pc[4:0];
			go <= !rst;
			inop <= 1'b1; immwait <= 1'b0; immq <= 2'd0; newop <= 1'b0; newskip <= 1'b0;
			left <= 3'd0; bdisp <= 2'd0; num <= 3'd0;
		end
	end
	always @(posedge clk) if (step && inop) op1 <= by[ptr];

	always @(posedge clk) begin
		if (adv) begin v2 <= sv || step; sv <= 1'b0; end
		else if (step) sv <= 1'b1;
		if (rst || redir) begin v2 <= 1'b0; sv <= 1'b0; end
		if (!sv) sc <= c;
		if (adv) {ptr2, r_first, r_last, r_slow, r_tk, r_spec, r_index, r_imm, r_disp, r_immq, r_num, r_len} <= sv ? sc : c;
	end

	// ----------------------------------------------- clock 2: the bytes
	// The component lies in the six bytes from ptr2: one shifter by 8s, 2s
	// and 1 brings them out, cheaper than a 32-way choice for each byte.
	wire  [7:0] wa [0:12];
	wire  [7:0] wb [0:6];
	wire  [7:0] wc [0:5];
	generate
		for (g = 0; g < 13; g = g + 1) begin : g_wa
			assign wa[g] = ptr2[4] ? (ptr2[3] ? by[(g + 24) % 32] : by[g + 16]) : (ptr2[3] ? by[g + 8] : by[g]);
		end
		for (g = 0; g < 7; g = g + 1) begin : g_wb
			assign wb[g] = ptr2[2] ? (ptr2[1] ? wa[g + 6] : wa[g + 4]) : (ptr2[1] ? wa[g + 2] : wa[g]);
		end
		for (g = 0; g < 6; g = g + 1) begin : g_wc
			assign wc[g] = ptr2[0] ? wb[g + 1] : wb[g];
		end
	endgenerate
	// running past a followed branch: the next line is not the next
	wire  [4:0] e2 = {1'b0, ptr2[3:0]} + {2'b00, r_len};
	wire        r_bad = bad[ptr2[4]] || bad[~ptr2[4]] && e2[4] && e2[3:0] != 4'd0 && !r_tk ||
	                    ltk[ptr2[4]] && e2[4] && (!r_tk || e2[3:0] != 4'd0);
	wire  [1:0] a_d = {1'b0, r_first} + {1'b0, r_spec};
	always @(posedge clk)
		if (rst || redir) o_valid <= 1'b0;
		else if (!(o_stall && o_valid)) o_valid <= v2;
	always @(posedge clk)
		if (!(o_stall && o_valid)) begin
			o_first <= r_first; o_last <= r_last; o_slow <= r_slow; o_tk <= r_tk; o_to <= lto[ptr2[4]];
			// one byte may be a branch's displacement, and a call's specifier for
			// code that begins earlier: followed as the other one, it is bad
			o_bad <= r_bad || r_tk && r_spec != lcal[ptr2[4]];
			o_spec <= r_spec; o_index <= r_index; o_imm <= r_imm; o_disp <= r_disp;
			o_immq <= r_immq; o_num <= r_num; o_len <= r_len;
			o_op <= wc[0];
			o_sb <= r_first ? wc[1] : wc[0];
			o_data <= a_d[1] ? {wc[5], wc[4], wc[3], wc[2]} : a_d[0] ? {wc[4], wc[3], wc[2], wc[1]} : {wc[3], wc[2], wc[1], wc[0]};
			o_pc <= {base[ptr2[4]], ptr2[3:0]};
		end
	always @(posedge clk) if (!(o_stall && o_valid) && v2 && r_first) o_cop <= wc[0];
endmodule
`default_nettype wire
