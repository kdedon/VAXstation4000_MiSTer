/*
 * fpunit.v - the floating point unit: F_, D_, G_ and H_floating arithmetic
 * for the VAX floating point instructions (SRM chapter 3, "Floating-Point
 * Instructions"), with the results the SRM defines: the infinitely precise
 * result, normalized, then rounded by adding one at the first bit that is
 * not kept (the rounding bit) and chopping.
 *
 * The operand decoder loads the floating operands of an instruction into
 * slots S0-S2, unpacked; the microcode gives the commands and reads the
 * result, packed in the instruction's format, through internal processor
 * registers 50-5F, which MTPR and MFPR cannot reach (cpu.v and the
 * microcode).
 *
 * An unpacked number is a sign s, a true exponent e (signed, 18 bits) and a
 * 128-bit fraction f, normalized (bit 127 set) unless the number is zero:
 * the value is (-1)**s * f/2**128 * 2**e. Every format fits; H_floating,
 * with 113 fraction bits counting the hidden one, uses bits 127:15. Results
 * are developed on 128 bits and the rounding bit of each format (bit 103 F,
 * 71 D, 74 G, 14 H) comes out exact: a sum keeps the floor of the exact one
 * (the bits shifted out of a subtrahend count as a borrow), a product the
 * high half of the full product, a quotient its true bits.
 *
 * Writes:
 *	50	command (below)
 *	51-54	W0-W3: a floating operand for LD, the longwords in memory order
 *	55	IR: an integer operand (CVTIF; EMOD: the multiplier extension)
 *	58-5B	X0-X3: four longwords the microcode keeps things in
 * Reads:
 *	50	status: <0> reserved operand, <1> floating overflow, <2> floating
 *		underflow (only with PSL<FU> set), <3> divide by zero, <4>
 *		integer overflow, <5> N, <6> Z, <31> busy
 *	51-54	R packed in the format of the last command, longwords 0-3
 *	55	IR: the integer result of CVTFI and EMOD
 *	56	N and Z as a longword for the microcode's savnz: 80000000
 *		negative, 0 zero, 1 positive
 *	58-5B	X0-X3
 *
 * A command is 16 bits: <3:0> operation, <5:4> source a and <7:6> source b
 * (0-2 the slots, 3 R), <9:8> format (0 F, 1 D, 2 G, 3 H), <11:10> slot d,
 * <12> negate, <14:13> integer size (0 byte, 1 word, 2 longword), <15>
 * round (CVTFI).
 *	0  NOP
 *	1  LD	   slot d <- W0-W3 unpacked
 *	2  MOV	   R <- a, negated with <12> (MOV, MNEG)
 *	3  CMP	   N <- a < b, Z <- a = b
 *	4  ADD	   R <- a + b (a - b with <12>), rounded
 *	5  MUL	   R <- a * b, rounded
 *	6  DIV	   R <- a / b, rounded; divide by zero when b is 0
 *	7  CVTIF   R <- IR (signed), rounded
 *	8  CVTFI   IR <- a as an integer of the size given, chopped (rounded
 *		   with <15>); integer overflow if it does not fit
 *	9  RND	   R <- a rounded to the format (a conversion between formats)
 *	10 EMOD	   the product a * b, a extended by the low-order bits in IR,
 *		   chopped to 32 (F), 64 (D, G) or 128 (H) bits before it is
 *		   normalized: IR <- its integer part (low-order 32 bits,
 *		   integer overflow if it does not fit), R <- its fraction part
 *		   rounded
 *	11 POLY	   R <- R * a + b, the product chopped to 31 (F), 63 (D, G)
 *		   or 127 (H) bits before it is normalized, and the sum chopped
 *		   the same way before it is normalized and rounded: one step
 *		   of POLY's loop
 *	12 STO	   slot d <- R
 *	13 TST	   N, Z <- a
 *
 * The slots' exponents and fractions are in a block RAM with a copy of R's;
 * R itself is in A and eA while no command runs. One 130-bit adder and one
 * place shifts do all the work, a bit a clock: aligning, normalizing,
 * multiplying, dividing. Every command but LD, STO and TST keeps busy set
 * for some clocks.
 *
 * A command first checks the sources it uses for a reserved operand (sign 1,
 * exponent 0) and does nothing else if there is one. A rounded result is
 * checked for floating overflow and underflow, an exponent out of range
 * after rounding; on overflow, and on underflow with PSL<FU> set, R is left
 * as it was; on underflow with FU clear R is 0 and no exception is reported.
 */

`timescale 1ns / 1ps
`default_nettype none

module fpunit(
	input		clk,
	input		rst,
	input		fu,		/* PSL<FU>: floating underflow faults */
	/* a floating operand from the operand decoder */
	input		ld,
	input [1:0]	ld_slot,
	input [1:0]	ld_fmt,
	input		ld_lit,		/* a short literal, in ld_data<5:0> */
	input [127:0]	ld_data,
	/* internal registers 50-5F */
	input		wr,
	input [3:0]	wa,
	input [31:0]	wd,
	input [3:0]	ra,
	output reg [31:0] rd,
	output		busy
);

	/* verilator lint_off UNUSEDPARAM */
	localparam	OP_NOP = 4'd0, OP_LD = 4'd1, OP_MOV = 4'd2,
			OP_CMP = 4'd3, OP_ADD = 4'd4, OP_MUL = 4'd5,
			OP_DIV = 4'd6, OP_CVTIF = 4'd7, OP_CVTFI = 4'd8,
			OP_RND = 4'd9, OP_EMOD = 4'd10, OP_POLY = 4'd11,
			OP_STO = 4'd12, OP_TST = 4'd13;
	/* verilator lint_on UNUSEDPARAM */

	localparam [5:0]
		S_IDLE = 6'd0, S_L1 = 6'd1, S_L2 = 6'd2, S_ZRES = 6'd3,
		S_SAVE = 6'd4, S_REST0 = 6'd5, S_REST = 6'd6, S_CMP1 = 6'd7,
		S_CMP2 = 6'd8, S_ADD0 = 6'd9, S_ADDZ = 6'd10, S_ADD0B = 6'd11,
		S_ALIGN = 6'd12, S_ADD1 = 6'd13, S_ADD2 = 6'd14, S_CHOP = 6'd15,
		S_NORM = 6'd16, S_RND0 = 6'd17, S_RND1 = 6'd18, S_RND2 = 6'd19,
		S_RND3 = 6'd20, S_RND4 = 6'd21, S_M0 = 6'd22, S_MLOOP = 6'd23,
		S_MUL3 = 6'd24, S_MSH = 6'd25, S_PLB = 6'd26, S_PZ0 = 6'd27,
		S_PZ1 = 6'd28, S_EM = 6'd29, S_SHI = 6'd30, S_EM3 = 6'd31,
		S_D0 = 6'd32, S_DLOOP = 6'd33, S_DEND = 6'd34, S_DN = 6'd35,
		S_CI = 6'd36, S_CV2 = 6'd37, S_CV3 = 6'd38;

	/*
	 * Format helpers.
	 */
	/* unpacked: { reserved, zero, sign, exponent, fraction } */
	function [148:0] unpack(input [127:0] w, input [1:0] fmt, input lit);
		reg [31:0]	l0, l1, l2, l3;
		reg		s, z, r;
		reg [14:0]	E;
		reg [17:0]	e;
		reg [127:0]	f;
		begin
			l0 = w[31:0];
			l1 = w[63:32];
			l2 = w[95:64];
			l3 = w[127:96];
			s = l0[15];
			case (fmt)
			2'd0: begin
				E = { 7'b0, l0[14:7] };
				e = { 3'b0, E } - 18'd128;
				f = { 1'b1, l0[6:0], l0[31:16], 104'b0 };
			end
			2'd1: begin
				E = { 7'b0, l0[14:7] };
				e = { 3'b0, E } - 18'd128;
				f = { 1'b1, l0[6:0], l0[31:16], l1[15:0],
				    l1[31:16], 72'b0 };
			end
			2'd2: begin
				E = { 4'b0, l0[14:4] };
				e = { 3'b0, E } - 18'd1024;
				f = { 1'b1, l0[3:0], l0[31:16], l1[15:0],
				    l1[31:16], 75'b0 };
			end
			default: begin
				E = l0[14:0];
				e = { 3'b0, E } - 18'd16384;
				f = { 1'b1, l0[31:16], l1[15:0], l1[31:16],
				    l2[15:0], l2[31:16], l3[15:0], l3[31:16],
				    15'b0 };
			end
			endcase
			/* exponent 0: zero (whatever the fraction), or with
			   the sign set the reserved operand */
			z = E == 15'd0 && !s;
			r = E == 15'd0 && s;
			if (E == 15'd0) begin
				e = 18'd0;
				f = 128'd0;
			end
			if (lit) begin
				/* short literal: 0.1fff (binary) * 2**exp, the
				   same value in every format (SRM 2, literal
				   mode) */
				s = 1'b0;
				z = 1'b0;
				r = 1'b0;
				e = { 15'b0, w[5:3] };
				f = { 1'b1, w[2:0], 124'b0 };
			end
			unpack = { r, z, s, e, f };
		end
	endfunction

	/* packed: the longwords in memory order, L0 in bits 31:0 */
	function [127:0] pack(input s, input [17:0] e, input [127:0] f,
	    input z, input [1:0] fmt);
		reg [17:0]	E;
		begin
			case (fmt)
			2'd0: begin
				E = e + 18'd128;
				pack = { 96'b0, f[119:104], s, E[7:0],
				    f[126:120] };
			end
			2'd1: begin
				E = e + 18'd128;
				pack = { 64'b0, f[87:72], f[103:88], f[119:104],
				    s, E[7:0], f[126:120] };
			end
			2'd2: begin
				E = e + 18'd1024;
				pack = { 64'b0, f[90:75], f[106:91], f[122:107],
				    s, E[10:0], f[126:123] };
			end
			default: begin
				E = e + 18'd16384;
				pack = { f[30:15], f[46:31], f[62:47], f[78:63],
				    f[94:79], f[110:95], f[126:111], s,
				    E[14:0] };
			end
			endcase
			if (z)
				pack = 128'd0;
		end
	endfunction

	/* the true exponents a format can hold: biased 1 to the largest */
	function signed [17:0] emax(input [1:0] fmt);
		case (fmt)
		2'd0, 2'd1: emax = 18'sd127;
		2'd2: emax = 18'sd1023;
		default: emax = 18'sd16383;
		endcase
	endfunction

	/* EMOD: the multiplier extension below the multiplier's fraction:
	   8 bits (F, D), <15:5> (G), <15:1> (H) */
	function [127:0] emodx(input [31:0] x, input [1:0] fmt);
		case (fmt)
		2'd0: emodx = { 24'b0, x[7:0], 96'b0 };
		2'd1: emodx = { 56'b0, x[7:0], 64'b0 };
		2'd2: emodx = { 53'b0, x[15:5], 64'b0 };
		default: emodx = { 113'b0, x[15:1] };
		endcase
	endfunction

	/* low fraction bits to clear: 0 below the rounding bit, 1 POLY's
	   chop, 2 EMOD's chop, 3 all */
	function [127:0] clrmask(input [1:0] kind, input [1:0] fmt);
		case ({ kind, fmt })
		4'b0000: clrmask = { 24'b0, { 104{1'b1} } };
		4'b0001: clrmask = { 56'b0, { 72{1'b1} } };
		4'b0010: clrmask = { 53'b0, { 75{1'b1} } };
		4'b0011: clrmask = { 113'b0, { 15{1'b1} } };
		4'b0100: clrmask = { 31'b0, { 97{1'b1} } };
		4'b0101, 4'b0110: clrmask = { 63'b0, { 65{1'b1} } };
		4'b0111: clrmask = { 127'b0, 1'b1 };
		4'b1000: clrmask = { 32'b0, { 96{1'b1} } };
		4'b1001, 4'b1010: clrmask = { 64'b0, { 64{1'b1} } };
		4'b1011: clrmask = 128'd0;
		default: clrmask = { 128{1'b1} };
		endcase
	endfunction

	/* one at the rounding bit, the first bit a format does not keep */
	function [127:0] rndbit(input [1:0] fmt);
		case (fmt)
		2'd0: rndbit = 128'd1 << 103;
		2'd1: rndbit = 128'd1 << 71;
		2'd2: rndbit = 128'd1 << 74;
		default: rndbit = 128'd1 << 14;
		endcase
	endfunction

	/*
	 * Registers.
	 */
	/* sign, zero and reserved of the slots S0-S2 and of R (3) */
	reg [3:0]	sg, zr, rv;

	/* exponent and fraction of the slots, and a copy of R's */
	(* ramstyle = "M10K, no_rw_check" *) reg [145:0] slot[0:3];
	reg [145:0]	sq;
	wire [17:0]	q_e = sq[145:128];
	wire [127:0]	q_f = sq[127:0];

	reg [5:0]	st;
	wire		idle = st == S_IDLE;
	assign busy = !idle;

	/* the command */
	reg [3:0]	c_op;
	reg [1:0]	c_fmt, c_isz, c_a, c_b;
	reg		c_rnd, c_neg;

	/* status */
	reg		f_rsv, f_ovf, f_unf, f_dvz, f_iov, f_n, f_z;

	reg [31:0]	W[0:3];
	(* ramstyle = "MLAB, no_rw_check" *) reg [31:0] X[0:3];
	reg [31:0]	IR;
	reg		maghi;		/* integer bits above IR */

	/* R's fraction A with its exponent eA while idle; the working
	   registers: A with two bits above and one below, B, C */
	reg [127:0]	A, B, C;
	reg [1:0]	x;
	reg		guard, cA;
	reg [17:0]	eA, eB;
	reg [7:0]	cnt;

	reg		ws, wsub, bigA, stk, ltf, elt, eeq, rok, dsub;
	reg		pa_s, pb_s, pa_z, pb_z;
	reg		chop_sum;	/* POLY: the sum chopped */

	/*
	 * Combinational views of the command being written.
	 */
	wire [3:0]	n_op = wd[3:0];
	wire [1:0]	n_a = wd[5:4];
	wire [1:0]	n_b = wd[7:6];
	wire [1:0]	n_fmt = wd[9:8];
	wire [1:0]	n_d = wd[11:10];
	wire		n_neg = wd[12];
	wire		use_a = n_op == OP_MOV || n_op == OP_CMP ||
			    n_op == OP_ADD || n_op == OP_MUL || n_op == OP_DIV ||
			    n_op == OP_CVTFI || n_op == OP_RND ||
			    n_op == OP_EMOD || n_op == OP_POLY || n_op == OP_TST;
	wire		use_b = n_op == OP_CMP || n_op == OP_ADD ||
			    n_op == OP_MUL || n_op == OP_DIV ||
			    n_op == OP_EMOD || n_op == OP_POLY;
	wire		bad = (use_a && rv[n_a]) || (use_b && rv[n_b]);
	wire		cmd = idle && wr && wa == 4'd0 && !ld;
	wire		as = sg[n_a], bs = sg[n_b];
	wire		az = zr[n_a], bz = zr[n_b];
	/* the same of the command running */
	wire		cas = sg[c_a], cbs = sg[c_b];
	wire		caz = zr[c_a], cbz = zr[c_b];
	wire		is_mul = c_op == OP_MUL || c_op == OP_EMOD ||
			    c_op == OP_POLY;

	/* an operand unpacked: from the operand decoder, or W0-W3 (LD) */
	wire [148:0]	u = unpack(ld ? ld_data : { W[3], W[2], W[1], W[0] },
			    ld ? ld_fmt : n_fmt, ld && ld_lit);

	/*
	 * The slot memory. Reset keeps the copy of R equal to A.
	 */
	wire		s_we = rst || (idle ? (ld || (cmd && !bad &&
			    (n_op == OP_LD || n_op == OP_STO))) : st == S_SAVE);
	wire		s_selr = rst || !idle || (!ld && n_op == OP_STO);
	wire [1:0]	s_wa = (rst || !idle) ? 2'd3 : ld ? ld_slot : n_d;
	wire [145:0]	s_wd = s_selr ? { eA, A } : u[145:0];
	wire [1:0]	s_ra = idle ? (n_op == OP_POLY ? 2'd3 : n_a) :
			    st == S_L1 ? (c_op == OP_POLY ? c_a : c_b) :
			    (st == S_CMP2 || st == S_CV3 || st == S_REST0) ?
			    2'd3 : c_b;
	integer		k;
	initial
		for (k = 0; k < 4; k = k + 1)
			slot[k] = 146'd0;
	always @(posedge clk) begin
		if (s_we)
			slot[s_wa] <= s_wd;
		sq <= slot[s_ra];
	end

	/*
	 * The adder: { x, A } (or its complement) plus B (or its complement,
	 * or nothing).
	 */
	wire		a_top = A[127];
	wire		a_zero = A == 128'd0;
	/* MUL: the multiplier bit, the lowest of the chunks used */
	wire		cbit = c_fmt == 2'd0 ? C[96] : c_fmt == 2'd3 ? C[0] : C[64];
	reg		ad_na, ad_gb, ad_nb, ad_ci;
	always @* begin
		ad_na = 1'b0;
		ad_gb = 1'b0;
		ad_nb = 1'b0;
		ad_ci = 1'b0;
		case (st)
		S_CMP1, S_ADD0: begin
			ad_gb = 1'b1;
			ad_nb = 1'b1;
			ad_ci = 1'b1;
		end
		/* the larger minus the smaller rounded up: the floor of the
		   exact difference */
		S_ADD1: begin
			ad_gb = 1'b1;
			if (wsub) begin
				ad_na = !bigA;
				ad_nb = bigA;
				ad_ci = !stk;
			end
		end
		S_RND1, S_RND2: ad_gb = 1'b1;
		S_MLOOP: ad_gb = cbit;
		S_DLOOP: begin
			ad_gb = 1'b1;
			ad_nb = dsub;
			ad_ci = dsub;
		end
		default: ;
		endcase
	end
	wire [129:0]	ad_x = ad_na ? ~{ x, A } : { x, A };
	wire [129:0]	ad_y = !ad_gb ? 130'd0 :
			    ad_nb ? ~{ 2'b00, B } : { 2'b00, B };
	wire [129:0]	S = ad_x + ad_y + { 129'b0, ad_ci };

	/*
	 * The exponent adder.
	 */
	wire		e_dec = st == S_ADD2 || st == S_NORM || st == S_MUL3 ||
			    st == S_MSH || st == S_DN;
	wire [17:0]	ey = st == S_M0 ? eB : st == S_D0 ? ~eB :
			    e_dec ? 18'h3FFFF : 18'd0;
	wire		eci = st == S_D0 || st == S_ADD1 || st == S_DEND ||
			    (st == S_RND2 && cA);
	wire [17:0]	eS = eA + ey + { 17'b0, eci };
	/* the rounded exponent (RND2) against the format's range */
	wire		r_ovf = $signed(eS) > emax(c_fmt);
	wire		r_unf = $signed(eS) < -emax(c_fmt);
	/* eA against eB */
	wire [18:0]	de = { eA[17], eA } - { eB[17], eB };
	wire		de_z = de == 19'd0;
	wire		big_a = (!de[18] && !de_z) || (de_z && !ltf);
	wire [17:0]	pd = big_a ? de[17:0] : eB - eA;
	wire [7:0]	pamt = ($signed(pd) > 18'sd127 || pd[7]) ? 8'd128 :
			    { 1'b0, pd[6:0] };

	/* the bits of an exponent that shift into IR: 0 to 160 */
	function [7:0] icnt(input [17:0] e);
		icnt = $signed(e) <= 18'sd0 ? 8'd0 :
		    $signed(e) < 18'sd160 ? e[7:0] : 8'd160;
	endfunction

	/*
	 * Orders to A, B, C and eA.
	 */
	localparam [2:0]	A_HOLD = 3'd0, A_SHL = 3'd1, A_SHR = 3'd2,
				A_LDQ = 3'd3, A_LDC = 3'd4, A_LDI = 3'd5,
				A_CLR = 3'd6;
	localparam [1:0]	B_HOLD = 2'd0, B_LDQ = 2'd1, B_SHR = 2'd2,
				B_RND = 2'd3;
	localparam [1:0]	C_HOLD = 2'd0, C_LDQ = 2'd1, C_SHR = 2'd2,
				C_CLR = 2'd3;
	localparam [2:0]	E_HOLD = 3'd0, E_LDQ = 3'd1, E_LDB = 3'd2,
				E_ADD = 3'd3, E_ZERO = 3'd4, E_32 = 3'd5;
	reg [2:0]	a_op, e_op;
	reg [1:0]	b_op, c_ord, clrk;
	reg		keepx, topin;
	always @* begin
		a_op = A_HOLD;
		b_op = B_HOLD;
		c_ord = C_HOLD;
		e_op = E_HOLD;
		clrk = 2'd3;
		keepx = 1'b0;
		topin = 1'b0;
		case (st)
		S_L1:
			case (c_op)
			OP_CVTFI: a_op = A_LDQ;
			OP_MUL, OP_EMOD: begin
				b_op = B_LDQ;
				e_op = E_LDQ;
			end
			OP_POLY: b_op = B_LDQ;
			default: begin
				a_op = A_LDQ;
				e_op = E_LDQ;
			end
			endcase
		S_L2:
			if (is_mul) begin
				c_ord = C_LDQ;
				a_op = A_CLR;
			end else begin
				b_op = B_LDQ;
				c_ord = C_CLR;
			end
		S_ZRES: begin
			a_op = A_CLR;
			e_op = E_ZERO;
		end
		S_REST, S_ADDZ, S_PZ1: begin
			a_op = A_LDQ;
			e_op = E_LDQ;
		end
		S_CMP1: begin
			a_op = A_SHL;
			keepx = 1'b1;
		end
		S_ADD0B:
			if (!big_a)
				e_op = E_LDB;
		S_ALIGN:
			if (cnt != 8'd0) begin
				if (bigA)
					b_op = B_SHR;
				else
					a_op = A_SHR;
			end
		S_ADD1: begin
			a_op = A_SHR;
			topin = !wsub && S[128];
			e_op = E_ADD;
		end
		S_ADD2, S_MSH, S_DN:
			if (!a_top) begin
				a_op = A_SHL;
				e_op = E_ADD;
			end
		S_MUL3:
			if (c_op == OP_MUL) begin
				if (!a_top) begin
					a_op = A_SHL;
					e_op = E_ADD;
				end
			end else begin
				a_op = A_CLR;
				clrk = c_op == OP_EMOD ? 2'd2 : 2'd1;
			end
		S_CHOP: begin
			a_op = A_CLR;
			clrk = 2'd1;
		end
		S_NORM:
			if (a_zero)
				e_op = E_ZERO;
			else if (!a_top) begin
				a_op = A_SHL;
				e_op = E_ADD;
			end
		S_RND0: b_op = B_RND;
		S_RND2:
			if (r_ovf)
				;
			else if (r_unf) begin
				if (!fu) begin
					a_op = A_CLR;
					e_op = E_ZERO;
				end
			end else begin
				a_op = A_SHR;
				topin = S[128];
				e_op = E_ADD;
			end
		S_RND3:
			if (!a_top)
				a_op = A_SHL;
		S_RND4: begin
			a_op = A_CLR;
			clrk = 2'd0;
		end
		S_M0: e_op = E_ADD;
		S_MLOOP: begin
			a_op = A_SHR;
			topin = S[128];
			c_ord = C_SHR;
		end
		S_D0: e_op = E_ADD;
		S_DLOOP: begin
			a_op = A_SHL;
			keepx = 1'b1;
			c_ord = C_SHR;
		end
		S_DEND: begin
			a_op = A_LDC;
			e_op = E_ADD;
		end
		S_CI: begin
			a_op = A_LDI;
			e_op = E_32;
		end
		S_EM:
			if ($signed(eA) > 18'sd0)
				e_op = E_ZERO;
		S_SHI:
			if (cnt != 8'd0)
				a_op = A_SHL;
		S_PLB: b_op = B_LDQ;
		default: ;
		endcase
	end

	/* CMP: the magnitudes, from the exponents and { x, A } = a - b */
	wire		c_mlt = caz ? !cbz : cbz ? 1'b0 : elt || (eeq && x[1]);
	wire		c_meq = (caz && cbz) || (!caz && !cbz && eeq && a_zero);

	/* IR's adder: IR + 1 (CVTFI rounding), -IR */
	reg		ir_neg, ir_ci;
	always @* begin
		ir_neg = 1'b1;
		ir_ci = 1'b1;
		if (st == S_CV2) begin
			ir_neg = 1'b0;
			ir_ci = c_rnd && rok && a_top;
		end
	end
	wire [32:0]	irs = { 1'b0, IR ^ { 32{ir_neg} } } + { 32'b0, ir_ci };
	wire		ir_zero = IR == 32'd0;

	/* the CVTFI and EMOD size check of the magnitude in maghi, IR */
	reg		iov;
	always @* begin
		case (c_isz)
		2'd0: iov = maghi || (ws ? IR > 32'd128 : IR > 32'd127);
		2'd1: iov = maghi || (ws ? IR > 32'd32768 : IR > 32'd32767);
		default: iov = maghi ||
		    (ws ? IR > 32'h80000000 : IR > 32'h7FFFFFFF);
		endcase
	end

	/* A, the larger operand or the sum, product, remainder */
	wire [127:0]	c_rev;
	genvar		gi;
	generate
		for (gi = 0; gi < 128; gi = gi + 1) begin : rev
			assign c_rev[gi] = C[127 - gi];
		end
	endgenerate
	initial begin
		A = 128'd0;
		x = 2'b00;
		guard = 1'b0;
	end
	always @(posedge clk) begin
		case (a_op)
		A_SHL: begin
			A <= { S[126:0], guard };
			x <= keepx ? S[128:127] : 2'b00;
		end
		A_SHR: begin
			A <= { topin, S[127:1] };
			x <= 2'b00;
		end
		A_LDQ: begin
			A <= q_f;
			x <= 2'b00;
		end
		A_LDC: begin
			A <= c_rev;
			x <= 2'b00;
		end
		A_LDI: A <= { IR[31] ? irs[31:0] : IR, 96'b0 };
		A_CLR: A <= A & ~clrmask(clrk, c_fmt);
		default: ;
		endcase
		if (a_op == A_SHR)
			guard <= S[0];
		else if (a_op == A_SHL || st == S_ADD2 || st == S_MUL3 ||
		    st == S_RND3)
			guard <= 1'b0;
		if (st == S_RND1)
			cA <= S[128];
		if (rst) begin
			x <= 2'b00;
			guard <= 1'b0;
		end
	end

	/* B, the other operand */
	always @(posedge clk)
		case (b_op)
		B_LDQ: B <= c_op == OP_EMOD ? q_f | emodx(IR, c_fmt) : q_f;
		B_SHR: B <= { 1'b0, B[127:1] };
		B_RND: B <= rndbit(c_fmt);
		default: ;
		endcase

	/* C: the multiplier, shifted out at the bottom; the quotient, from
	   bit 0 up to the last bit developed, which goes in at bit qbits - 1
	   (the precision plus two) */
	wire		qb = !S[129];
	always @(posedge clk)
		case (c_ord)
		C_LDQ: C <= q_f;
		C_SHR: begin
			C <= { 1'b0, C[127:1] };
			if (st == S_DLOOP)
				case (c_fmt)
				2'd0: C[25] <= qb;
				2'd1: C[57] <= qb;
				2'd2: C[54] <= qb;
				default: C[114] <= qb;
				endcase
		end
		C_CLR: C <= 128'd0;
		default: ;
		endcase

	/* the packed result */
	wire [127:0]	rpk = pack(sg[3], eA, A, zr[3], c_fmt);

	always @* begin
		case (ra)
		4'd0:	rd = { busy, 24'b0, f_z, f_n, f_iov, f_dvz, f_unf,
			    f_ovf, f_rsv };
		4'd1:	rd = rpk[31:0];
		4'd2:	rd = rpk[63:32];
		4'd3:	rd = rpk[95:64];
		4'd4:	rd = rpk[127:96];
		4'd5:	rd = IR;
		4'd6:	rd = f_n ? 32'h80000000 : f_z ? 32'd0 : 32'd1;
		4'd8, 4'd9, 4'd10, 4'd11:
			rd = X[ra[1:0]];
		default: rd = 32'd0;
		endcase
	end

	always @(posedge clk)
		if (wr && wa[3:2] == 2'b10)
			X[wa[1:0]] <= wd;

	initial begin
		sg = 4'b0000;
		zr = 4'b1111;
		rv = 4'b0000;
		eA = 18'd0;
		st = S_IDLE;
		f_rsv = 1'b0; f_ovf = 1'b0; f_unf = 1'b0; f_dvz = 1'b0;
		f_iov = 1'b0; f_n = 1'b0; f_z = 1'b0;
		c_fmt = 2'd0;
	end

	/* R <- 0 (A and eA by their orders) */
	task res_zero;
		begin
			sg[3] <= 1'b0;
			zr[3] <= 1'b1;
			rv[3] <= 1'b0;
		end
	endtask

	/* R <- (s, eA, A), not zero */
	task res_set(input s);
		begin
			sg[3] <= s;
			zr[3] <= 1'b0;
			rv[3] <= 1'b0;
		end
	endtask

	always @(posedge clk) begin
		case (e_op)
		E_LDQ: eA <= q_e;
		E_LDB: eA <= eB;
		E_ADD: eA <= eS;
		E_ZERO: eA <= 18'd0;
		E_32: eA <= 18'd32;
		default: ;
		endcase

		if (rst)
			st <= S_IDLE;
		else if (idle) begin
			if (ld) begin
				rv[ld_slot] <= u[148];
				zr[ld_slot] <= u[147];
				sg[ld_slot] <= u[146];
				if (ld_slot == 2'd3)
					st <= S_REST0;
			end
			if (wr && wa[3:2] == 2'b00 && wa[1:0] != 2'd0)
				W[wa[1:0] - 2'd1] <= wd;
			if (wr && wa == 4'd4)
				W[3] <= wd;
			if (wr && wa == 4'd5)
				IR <= wd;
			if (cmd) begin
				c_op <= n_op;
				c_fmt <= n_fmt;
				c_isz <= wd[14:13];
				c_rnd <= wd[15];
				c_a <= n_a;
				c_b <= n_b;
				c_neg <= n_neg;
				f_rsv <= 1'b0;
				f_ovf <= 1'b0;
				f_unf <= 1'b0;
				f_dvz <= 1'b0;
				f_iov <= 1'b0;
				chop_sum <= 1'b0;
				if (bad)
					f_rsv <= 1'b1;
				else
				case (n_op)
				OP_LD: begin
					rv[n_d] <= u[148];
					zr[n_d] <= u[147];
					sg[n_d] <= u[146];
					if (n_d == 2'd3)
						st <= S_REST0;
				end
				OP_TST: begin
					f_n <= !az && as;
					f_z <= az;
				end
				OP_STO: begin
					sg[n_d] <= sg[3];
					zr[n_d] <= zr[3];
					rv[n_d] <= 1'b0;
				end
				OP_MOV, OP_RND, OP_CMP:
					st <= S_L1;
				OP_ADD: begin
					pa_s <= as;
					pa_z <= az;
					pb_s <= bs ^ n_neg;
					pb_z <= bz;
					st <= S_L1;
				end
				OP_MUL, OP_EMOD: begin
					ws <= as ^ bs;
					if (az || bz) begin
						IR <= 32'd0;
						st <= S_ZRES;
					end else
						st <= S_L1;
				end
				OP_POLY: begin
					/* R * a + b */
					pb_s <= bs;
					pb_z <= bz;
					ws <= as ^ sg[3];
					/* the product is 0: the sum is b */
					st <= az || zr[3] ? S_PZ0 : S_L1;
				end
				OP_DIV: begin
					ws <= as ^ bs;
					if (bz)
						f_dvz <= 1'b1;
					else
						st <= az ? S_ZRES : S_L1;
				end
				OP_CVTIF:
					st <= ir_zero ? S_ZRES : S_CI;
				OP_CVTFI: begin
					ws <= as;
					if (az) begin
						IR <= 32'd0;
						f_n <= 1'b0;
						f_z <= 1'b1;
					end else
						st <= S_L1;
				end
				default: ;
				endcase
			end
		end else
		case (st)
		/* the first operand has been read */
		S_L1:
			case (c_op)
			OP_MOV: begin
				sg[3] <= caz ? 1'b0 : cas ^ c_neg;
				zr[3] <= caz;
				rv[3] <= 1'b0;
				f_n <= !caz && (cas ^ c_neg);
				f_z <= caz;
				st <= S_SAVE;
			end
			OP_RND: begin
				sg[3] <= cas;
				zr[3] <= caz;
				rv[3] <= 1'b0;
				st <= S_RND0;
			end
			OP_CVTFI: begin
				IR <= 32'd0;
				maghi <= 1'b0;
				cnt <= icnt(q_e);
				rok <= !q_e[17] && q_e[16:7] == 10'd0;
				st <= S_SHI;
			end
			default:
				st <= S_L2;
			endcase
		/* the second */
		S_L2: begin
			eB <= q_e;
			st <= c_op == OP_CMP ? S_CMP1 :
			    c_op == OP_ADD ? S_ADD0 :
			    c_op == OP_DIV ? S_D0 : S_M0;
		end
		S_ZRES: begin
			res_zero;
			f_n <= 1'b0;
			f_z <= 1'b1;
			st <= S_SAVE;
		end
		S_SAVE:
			st <= S_IDLE;
		/* A <- R */
		S_REST0:
			st <= S_REST;
		S_REST:
			st <= S_IDLE;
		/*
		 * CMP: the difference of the fractions in { x, A }.
		 */
		S_CMP1: begin
			elt <= de[18];
			eeq <= de_z;
			st <= S_CMP2;
		end
		S_CMP2: begin
			f_n <= cas != cbs ? cas :
			    cas ? !c_mlt && !c_meq : c_mlt;
			f_z <= c_meq && (caz || cas == cbs);
			st <= S_REST;
		end
		/*
		 * ADD: R <- a + b, a in A and b in B. The one smaller in
		 * magnitude is shifted right by the exponent difference.
		 */
		S_ADD0: begin
			ltf <= S[129];
			if (pa_z && pb_z)
				st <= S_ZRES;
			else if (pa_z)
				st <= S_ADDZ;
			else if (pb_z) begin
				res_set(pa_s);
				st <= S_RND0;
			end else
				st <= S_ADD0B;
		end
		S_ADDZ: begin
			res_set(pb_s);
			st <= S_RND0;
		end
		S_ADD0B: begin
			bigA <= big_a;
			ws <= big_a ? pa_s : pb_s;
			wsub <= pa_s != pb_s;
			cnt <= pamt;
			stk <= 1'b0;
			st <= S_ALIGN;
		end
		S_ALIGN:
			if (cnt != 8'd0) begin
				if (bigA ? B[0] : A[0])
					stk <= 1'b1;
				cnt <= cnt - 8'd1;
			end else
				st <= S_ADD1;
		/* the sum one place down: a carry out stays there */
		S_ADD1:
			st <= S_ADD2;
		S_ADD2:
			st <= chop_sum ? S_CHOP : S_NORM;
		S_CHOP:
			st <= S_NORM;
		/* normalize (ws, eA, A) into R */
		S_NORM:
			if (a_zero) begin
				res_zero;
				st <= S_RND0;
			end else if (a_top) begin
				res_set(ws);
				st <= S_RND0;
			end
		/*
		 * Round R to the format and check its exponent: the carry
		 * out first, then the sum one place down and back.
		 */
		S_RND0:
			if (zr[3]) begin
				f_n <= 1'b0;
				f_z <= 1'b1;
				st <= S_SAVE;
			end else
				st <= S_RND1;
		S_RND1:
			st <= S_RND2;
		S_RND2:
			if (r_ovf) begin
				f_ovf <= 1'b1;
				st <= S_SAVE;
			end else if (r_unf) begin
				if (fu)
					f_unf <= 1'b1;
				else begin
					res_zero;
					f_n <= 1'b0;
					f_z <= 1'b1;
				end
				st <= S_SAVE;
			end else begin
				f_n <= sg[3];
				f_z <= 1'b0;
				st <= S_RND3;
			end
		S_RND3:
			st <= S_RND4;
		S_RND4:
			st <= S_SAVE;
		/*
		 * MUL, EMOD, POLY: one multiplier bit a clock, from the first
		 * 32-bit chunk of C that can be nonzero.
		 */
		S_M0: begin
			cnt <= c_fmt == 2'd0 ? 8'd32 : c_fmt == 2'd3 ? 8'd128 :
			    8'd64;
			st <= S_MLOOP;
		end
		S_MLOOP: begin
			cnt <= cnt - 8'd1;
			if (cnt == 8'd1)
				st <= S_MUL3;
		end
		/* the product is 1/4 or more: one shift at most. EMOD and
		   POLY chop it first */
		S_MUL3:
			if (c_op == OP_MUL) begin
				res_set(ws);
				st <= S_RND0;
			end else
				st <= S_MSH;
		S_MSH:
			st <= c_op == OP_EMOD ? S_EM : S_PLB;
		/* POLY: the product plus b, the sum chopped */
		S_PLB: begin
			eB <= q_e;
			pa_s <= ws;
			pa_z <= 1'b0;
			chop_sum <= 1'b1;
			st <= S_ADD0;
		end
		S_PZ0:
			st <= S_PZ1;
		S_PZ1: begin
			sg[3] <= pb_s;
			zr[3] <= pb_z;
			rv[3] <= 1'b0;
			st <= S_RND0;
		end
		/*
		 * EMOD: the integer part of (ws, eA, A) shifts into IR, the
		 * fraction part is normalized and rounded into R.
		 */
		S_EM: begin
			IR <= 32'd0;
			maghi <= 1'b0;
			cnt <= icnt(eA);
			st <= S_SHI;
		end
		S_SHI:
			if (cnt != 8'd0) begin
				IR <= { IR[30:0], a_top };
				if (IR[31])
					maghi <= 1'b1;
				cnt <= cnt - 8'd1;
			end else
				st <= c_op == OP_EMOD ? S_EM3 : S_CV2;
		S_EM3: begin
			if (ws)
				IR <= irs[31:0];
			f_iov <= iov;
			st <= S_NORM;
		end
		/*
		 * DIV: one quotient bit a clock, non-restoring: the divisor
		 * is added when the last difference was negative.
		 */
		S_D0: begin
			cnt <= c_fmt == 2'd0 ? 8'd26 : c_fmt == 2'd1 ? 8'd58 :
			    c_fmt == 2'd2 ? 8'd55 : 8'd115;
			dsub <= 1'b1;
			st <= S_DLOOP;
		end
		S_DLOOP: begin
			dsub <= qb;
			cnt <= cnt - 8'd1;
			if (cnt == 8'd1)
				st <= S_DEND;
		end
		S_DEND:
			st <= S_DN;
		S_DN: begin
			res_set(ws);
			st <= S_RND0;
		end
		/* CVTIF */
		S_CI: begin
			ws <= IR[31];
			st <= S_NORM;
		end
		/* CVTFI: the integer part is in IR; the rounding bit */
		S_CV2: begin
			IR <= irs[31:0];
			if (irs[32])
				maghi <= 1'b1;
			st <= S_CV3;
		end
		S_CV3: begin
			if (ws)
				IR <= irs[31:0];
			f_iov <= iov;
			f_n <= ws && !ir_zero;
			f_z <= ir_zero;
			st <= S_REST;
		end
		default: st <= S_IDLE;
		endcase
	end

endmodule
