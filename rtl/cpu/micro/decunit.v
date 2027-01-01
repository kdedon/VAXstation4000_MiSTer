/*
 * decunit.v - the decimal unit: packed decimal arithmetic for the VAX
 * commercial instructions (MOVP, CMPPx, ADDPx, SUBPx, MULP, DIVP, CVTLP,
 * CVTPL, ASHP, CVTPS, CVTSP, CVTPT, CVTTP).
 *
 * The microcode reads the decimal strings from memory and writes them back;
 * this unit holds them and does the arithmetic. It is reached through
 * internal processor registers 60-6F, which MTPR and MFPR cannot reach
 * (cpu.v and the microcode).
 *
 * A decimal string is held as 32 BCD digits in 128 bits, as the bytes of
 * the packed string right-aligned: nibble 0 is where the sign goes (zero
 * while the value is worked on), nibble 1 is the least significant digit,
 * nibble 31 the most significant one. Registers A and B are the operands
 * and A the result; C and D are working registers of MUL and DIV.
 *
 * Writes:
 *	60	command: <4:0> operation, <15:8> count/length/position n,
 *		<19:16> digit; see below
 *	61	AIN: A <- A<119:0>'byte<7:0>; <9> first byte: A <- byte;
 *		<8> sign byte: its low nibble is taken as 0
 *	62	BIN: the same for B
 *	63	X: the binary operand of CVTLP
 *	64-67	U0-U3: four longwords the microcode keeps things in
 * Reads:
 *	60	status: <31> busy, <0> A = 0, <1> A > B, <2> A = B, <3> overflow,
 *		<4> CVTPL overflow, <5> B = 0, <12:8> the highest nonzero
 *		nibble of A (0 if none), <20:16> that of B
 *	61	A<127:120>, the top byte (the string is written out with ROL)
 *	62	nibble n of A (n set by SETIDX)
 *	63	X: the binary result of CVTPL
 *	64-67	U0-U3
 *
 * Operations (the CPU waits while busy is set; see the DUWAIT state):
 *	0  CLR		A, B, C, D, overflow <- 0
 *	1  SWAP		A <-> B
 *	2  COPY		B <- A
 *	3  ADD		A <- A + B; overflow if a digit is carried out
 *	4  SUB		A <- A - B (A >= B)
 *	5  RSUB		A <- B - A (B >= A)
 *	6  SHL n	A <- A shifted left n digits (n < 256); overflow if a
 *			nonzero digit is shifted out
 *	7  SHR n	A <- A shifted right n digits
 *	8  ROL n	A <- A rotated left n nibbles (n < 32)
 *	9  SETLEN n	the digits above n (n < 32) give overflow, and are
 *			cleared
 *	10 SETNIB n,d	nibble n of A <- d
 *	11 SETIDX n	the nibble read at 62 is n
 *	12 MUL		A <- A * B (MULP: A and B with digits in nibbles
 *			1-31); overflow if the product does not fit
 *	13 DIV		A <- B / A (DIVP: B the dividend, A the divisor, not
 *			zero); the remainder is lost
 *	14 CVTLP	A <- X, unsigned, in BCD (nibbles 1-10)
 *	15 CVTPL	X <- the digits of A in binary, modulo 2**32; the
 *			CVTPL overflow is set when their value passes 2**32 - 1
 *			(the microcode checks the signed range)
 *	16 CLROVF	overflow <- 0
 *	17 INC		A <- A + 1 (the digit in nibble 1: ASHP rounding)
 *
 * Arithmetic is done 8 digits (32 bits) per clock, on the binary carry
 * chain, the registers turning by 32 bits: ADD and SUB take four. Shifts
 * go a byte or a digit per clock. MUL keeps the multiplicand in D and the
 * high digits of the product in C; DIV keeps the divisor in A and the
 * quotient in C.
 */

`timescale 1ns / 1ps
`default_nettype none

module decunit(
	input		clk,
	input		rst,
	input		wr,		/* write to internal register 60 + wa */
	input [3:0]	wa,
	input [31:0]	wd,
	input [3:0]	ra,		/* read address 60 + ra */
	output reg [31:0] rd,
	output		busy
);

`define DU_CLR		5'd0
`define DU_SWAP		5'd1
`define DU_COPY		5'd2
`define DU_ADD		5'd3
`define DU_SUB		5'd4
`define DU_RSUB		5'd5
`define DU_SHL		5'd6
`define DU_SHR		5'd7
`define DU_ROL		5'd8
`define DU_SETLEN	5'd9
`define DU_SETNIB	5'd10
`define DU_SETIDX	5'd11
`define DU_MUL		5'd12
`define DU_DIV		5'd13
`define DU_CVTLP	5'd14
`define DU_CVTPL	5'd15
`define DU_CLROVF	5'd16
`define DU_INC		5'd17

	reg [127:0]	A, B, C, D;
	reg [31:0]	X;
	(* ramstyle = "MLAB, no_rw_check" *) reg [31:0] U[0:3];
	reg		ovf, xv;
	reg [4:0]	idx;

	/* sequencer */
	localparam	S_IDLE = 4'd0, S_ROT = 4'd1, S_MULD = 4'd2,
			S_MULA = 4'd3, S_MULS = 4'd4, S_DIVC = 4'd5,
			S_DIVN = 4'd6, S_DIVE = 4'd7, S_DIVZ = 4'd8,
			S_CVLP = 4'd9, S_CVPL = 4'd10, S_SH = 4'd11,
			S_SHR = 4'd12, S_MID = 4'd13;
	reg [3:0]	st;
	assign busy = st != S_IDLE;

	/*
	 * S_ROT: four clocks in which the registers turn right by 32 bits,
	 * the low chunks through the adder or into another register.
	 */
	reg [1:0]	k;		/* the chunk */
	reg		cy;		/* carry into it */
	reg [3:0]	rop;
	localparam	R_ADD = 4'd0,	/* A <- A + B */
			R_SUB = 4'd1,	/* A <- A - B */
			R_RSUB = 4'd2,	/* A <- B - A */
			R_MUL = 4'd3,	/* C <- C + D */
			R_DIV = 4'd4,	/* B <- B - A */
			R_SWAP = 4'd5,	/* A <-> B */
			R_COPY = 4'd6,	/* B <- A */
			R_A2D = 4'd7,	/* D <- A, A <- 0 */
			R_C2A = 4'd8;	/* A <- C */
	reg [3:0]	aret;		/* where the sequencer goes after it */

	/*
	 * 8-digit BCD addition on the binary carry chain: a + b + 66666666 +
	 * carry, then 6 taken back from every digit that did not carry out
	 * (which cannot borrow). The carries out of the digits are those into
	 * bits 4, 8, ..., 32 of the binary sum.
	 */
	function [32:0] bcdadd8(input [31:0] a, input [31:0] b, input ci);
		reg [32:0] s1, cv;
		integer i;
		begin
			s1 = { 1'b0, a } + { 1'b0, b } + 33'h066666666 + { 32'b0, ci };
			cv = s1 ^ { 1'b0, a } ^ { 1'b0, b } ^ 33'h066666666;
			for (i = 0; i < 8; i = i + 1)
				bcdadd8[i*4 +: 4] = s1[i*4 +: 4] -
				    (cv[i*4 + 4] ? 4'd0 : 4'd6);
			bcdadd8[32] = s1[32];
		end
	endfunction

	function [31:0] nines(input [31:0] v);
		integer i;
		begin
			for (i = 0; i < 8; i = i + 1)
				nines[i*4 +: 4] = 4'd9 - v[i*4 +: 4];
		end
	endfunction

	reg [31:0]	ax, ay;
	wire [32:0]	asum = bcdadd8(ax, ay, cy);
	always @* begin
		case (rop)
		R_ADD:	begin ax = A[31:0]; ay = B[31:0]; end
		R_SUB:	begin ax = A[31:0]; ay = nines(B[31:0]); end
		R_MUL:	begin ax = C[31:0]; ay = D[31:0]; end
		default: begin ax = B[31:0]; ay = nines(A[31:0]); end
		endcase
	end

	/* which nibbles are not zero, and the highest of them */
	function [31:0] nznib(input [127:0] v);
		integer i;
		begin
			for (i = 0; i < 32; i = i + 1)
				nznib[i] = v[i*4 +: 4] != 4'd0;
		end
	endfunction

	function [4:0] topbit(input [31:0] v);
		integer i;
		begin
			topbit = 5'd0;
			for (i = 0; i < 32; i = i + 1)
				if (v[i])
					topbit = i[4:0];
		end
	endfunction

	wire [31:0]	anz = nznib(A);
	wire [31:0]	bnz = nznib(B);
	wire [4:0]	alen = topbit(anz);
	wire [4:0]	blen = topbit(bnz);
	wire		az = anz == 32'b0;
	wire		bz = bnz == 32'b0;
	wire		agtb = A > B;

	always @* begin
		case (ra)
		4'd0:	rd = { busy, 10'b0, blen, 3'b0, alen, 2'b0, bz, xv,
			    ovf, A == B, agtb, az };
		4'd1:	rd = { 24'b0, A[127:120] };
		4'd2:	rd = { 28'b0, A[idx*4 +: 4] };
		4'd3:	rd = X;
		4'd4, 4'd5, 4'd6, 4'd7:
			rd = U[ra[1:0]];
		default: rd = 32'b0;
		endcase
	end

	/* MUL and DIV */
	reg [4:0]	mi;		/* MUL: multiplier digit; DIV: digits left */
	reg [3:0]	md;		/* MUL: adds left; DIV: the quotient digit */
	reg [5:0]	ci;		/* CVTLP, CVTPL: steps */

	wire [4:0]	dshift = blen - alen;	/* DIV: alignment */

	/* CVTPL step: X <- X * 10 + digit; xv when it passes 2**32 - 1 */
	wire [3:0]	pd = A[127:124];
	wire [35:0]	x10 = { 4'b0, X } * 36'd10;
	wire [31:0]	xn = x10[31:0] + { 28'b0, pd };
	wire		xstep = pd != 4'd0 || X != 32'b0 || xv;

	/* CVTLP step: double dabble, in A<43:4> */
	function [39:0] dabble(input [39:0] v);
		integer i;
		begin
			for (i = 0; i < 10; i = i + 1)
				dabble[i*4 +: 4] = v[i*4 +: 4] >= 4'd5 ?
				    v[i*4 +: 4] + 4'd3 : v[i*4 +: 4];
		end
	endfunction
	wire [39:0]	bcdd = dabble(A[43:4]);

	/* shifts of A: cnt digits left, then (S_MID) cnt2 more as a rotation */
	localparam	SH_OVF = 2'd0,	/* zeros in, overflow on what leaves */
			SH_ROL = 2'd1,
			SH_Z = 2'd2;	/* zeros in */
	reg [1:0]	shm;
	reg [5:0]	cnt;
	reg [4:0]	cnt2;
	reg [3:0]	sret;
	reg		do_nib;		/* S_MID: nibble 0 <- dnib */
	reg [3:0]	dnib;

	wire [4:0]	op = wd[4:0];
	wire [7:0]	n = wd[15:8];
	wire		cmd = st == S_IDLE && wr && wa == 4'd0;
	wire [7:0]	wbyte = { wd[7:4], wd[8] ? 4'b0 : wd[3:0] };

	/*
	 * What the registers do in this clock.
	 */
	localparam	M_SHL8 = 2'd0, M_SHL4 = 2'd1, M_SHR4 = 2'd2,
			M_ROT = 2'd3;
	reg		a_en, a_clr, a_clrhi, a_nib0, a_dab;
	reg [1:0]	a_m;
	reg [7:0]	a_in8;
	reg [3:0]	a_in4, a_in4t;
	reg [31:0]	a_top;
	reg		b_en, b_clr, b_clrhi, b_set10;
	reg [1:0]	b_m;
	reg [3:0]	b_in4t;
	reg [31:0]	b_top;
	reg		c_en, c_clr;
	reg [1:0]	c_m;
	reg [3:0]	c_in4;
	reg		d_en;

	always @* begin
		a_en = 1'b0; a_clr = 1'b0; a_clrhi = 1'b0; a_nib0 = 1'b0;
		a_dab = 1'b0; a_m = M_ROT; a_in8 = 8'b0; a_in4 = 4'b0;
		a_in4t = 4'b0;
		b_en = 1'b0; b_clr = 1'b0; b_clrhi = 1'b0; b_set10 = 1'b0;
		b_m = M_ROT; b_in4t = 4'b0;
		c_en = 1'b0; c_clr = 1'b0; c_m = M_ROT; c_in4 = 4'b0;
		d_en = 1'b0;
		case (st)
		S_IDLE: begin
			if (wr && wa == 4'd1) begin
				a_en = 1'b1; a_m = M_SHL8; a_in8 = wbyte;
				a_clrhi = wd[9];
			end
			if (wr && wa == 4'd2) begin
				b_en = 1'b1; b_m = M_SHL8;
				b_clrhi = wd[9];
			end
			if (wr && wa == 4'd0)
			case (op)
			`DU_CLR: begin
				a_clr = 1'b1; b_clr = 1'b1; c_clr = 1'b1;
			end
			`DU_SHL, `DU_SHR: a_clr = n >= 8'd32;
			`DU_ROL: if (n[4:0] == 5'd2) begin
				a_en = 1'b1; a_m = M_SHL8; a_in8 = A[127:120];
			end
			`DU_MUL: begin
				/* the multiplicand right-justified; B turns so
				   that its digits pass nibble 0 */
				a_en = 1'b1; a_m = M_SHR4;
				b_en = 1'b1; b_m = M_SHR4; b_in4t = B[3:0];
				c_clr = 1'b1;
			end
			`DU_DIV: begin
				/* both right-justified */
				a_en = 1'b1; a_m = M_SHR4;
				b_en = 1'b1; b_m = M_SHR4;
				c_clr = 1'b1;
			end
			`DU_CVTLP: a_clr = 1'b1;
			`DU_INC: begin b_clr = 1'b1; b_set10 = 1'b1; end
			default: ;
			endcase
		end
		S_ROT: begin
			a_en = rop != R_MUL;
			b_en = rop == R_ADD || rop == R_SUB || rop == R_RSUB ||
			    rop == R_DIV || rop == R_SWAP || rop == R_COPY;
			c_en = rop == R_MUL || rop == R_C2A;
			d_en = rop == R_MUL || rop == R_A2D;
		end
		S_SH: begin
			a_en = cnt != 6'd0;
			a_m = cnt == 6'd1 ? M_SHL4 : M_SHL8;
			if (shm == SH_ROL) begin
				a_in8 = A[127:120];
				a_in4 = A[127:124];
			end
		end
		S_SHR: begin
			a_en = cnt != 6'd0; a_m = M_SHR4;
		end
		S_MID: a_nib0 = do_nib;
		S_MULA: if (md == 4'd0) begin
			/* the product moves down a digit into A */
			a_en = 1'b1; a_m = M_SHR4; a_in4t = C[3:0];
			c_en = 1'b1; c_m = M_SHR4;
			b_en = 1'b1; b_m = M_SHR4; b_in4t = B[3:0];
		end
		S_DIVN: begin
			/* the quotient digit in, the dividend up a digit */
			c_en = 1'b1; c_m = M_SHL4; c_in4 = md;
			b_en = 1'b1; b_m = M_SHL4;
		end
		S_DIVE: begin
			c_en = 1'b1; c_m = M_SHL4;
		end
		S_DIVZ: a_clr = 1'b1;
		S_CVLP: a_dab = ci != 6'd0;
		S_CVPL: begin
			/* the digits pass the top nibble */
			a_en = 1'b1; a_m = M_SHL4; a_in4 = A[127:124];
		end
		default: ;
		endcase
	end

	always @* begin
		case (rop)
		R_SWAP:	a_top = B[31:0];
		R_DIV, R_COPY: a_top = A[31:0];
		R_A2D:	a_top = 32'b0;
		R_C2A:	a_top = C[31:0];
		default: a_top = asum[31:0];
		endcase
		case (rop)
		R_DIV:	b_top = asum[31:0];
		R_SWAP, R_COPY: b_top = A[31:0];
		default: b_top = B[31:0];
		endcase
	end

	always @(posedge clk) begin
		if (a_clr || a_clrhi)
			A[127:8] <= 120'b0;
		else if (a_en)
			case (a_m)
			M_SHL8:	A[127:8] <= A[119:0];
			M_SHL4:	A[127:8] <= A[123:4];
			M_SHR4:	A[127:8] <= { a_in4t, A[127:12] };
			default: A[127:8] <= { a_top, A[127:40] };
			endcase
		if (a_clr)
			A[7:0] <= 8'b0;
		else if (a_en)
			case (a_m)
			M_SHL8:	A[7:0] <= a_in8;
			M_SHL4:	A[7:0] <= { A[3:0], a_in4 };
			M_SHR4:	A[7:0] <= A[11:4];
			default: A[7:0] <= A[39:32];
			endcase
		if (a_dab)
			A[43:4] <= { bcdd[38:0], X[31] };
		if (a_nib0)
			A[3:0] <= dnib;
	end

	always @(posedge clk) begin
		if (b_clr || b_clrhi)
			B[127:8] <= 120'b0;
		else if (b_en)
			case (b_m)
			M_SHL8:	B[127:8] <= B[119:0];
			M_SHL4:	B[127:8] <= B[123:4];
			M_SHR4:	B[127:8] <= { b_in4t, B[127:12] };
			default: B[127:8] <= { b_top, B[127:40] };
			endcase
		if (b_clr)
			B[7:0] <= 8'b0;
		else if (b_en)
			case (b_m)
			M_SHL8:	B[7:0] <= wbyte;
			M_SHL4:	B[7:0] <= { B[3:0], 4'b0 };
			M_SHR4:	B[7:0] <= B[11:4];
			default: B[7:0] <= B[39:32];
			endcase
		if (b_set10)
			B[4] <= 1'b1;
	end

	always @(posedge clk) begin
		if (c_clr)
			C <= 128'b0;
		else if (c_en)
			case (c_m)
			M_SHL4:	C <= { C[123:0], c_in4 };
			M_SHR4:	C <= { 4'b0, C[127:4] };
			default: C <= { asum[31:0], C[127:32] };
			endcase
	end

	always @(posedge clk)
		if (d_en)
			D <= { rop == R_A2D ? A[31:0] : D[31:0], D[127:32] };

	always @(posedge clk) begin
		if (st == S_IDLE) begin
			if (wr && wa == 4'd3)
				X <= wd;
			if (cmd && op == `DU_CVTPL)
				X <= 32'b0;
		end else if (st == S_CVLP) begin
			if (ci != 6'd0)
				X <= { X[30:0], 1'b0 };
		end else if (st == S_CVPL) begin
			if (ci != 6'd0 && xstep)
				X <= xn;
		end
	end

	always @(posedge clk)
		if (wr && wa[3:2] == 2'b01)
			U[wa[1:0]] <= wd;

	always @(posedge clk) begin
		if (rst) begin
			st <= S_IDLE;
			ovf <= 1'b0;
		end else if (st == S_IDLE) begin
			if (wr && wa == 4'd0)
			case (op)
			`DU_CLR: ovf <= 1'b0;
			`DU_SWAP: begin rop <= R_SWAP; k <= 0;
				aret <= S_IDLE; st <= S_ROT; end
			`DU_COPY: begin rop <= R_COPY; k <= 0;
				aret <= S_IDLE; st <= S_ROT; end
			`DU_ADD: begin rop <= R_ADD; k <= 0; cy <= 0;
				aret <= S_IDLE; st <= S_ROT; end
			`DU_SUB: begin rop <= R_SUB; k <= 0; cy <= 1;
				aret <= S_IDLE; st <= S_ROT; end
			`DU_RSUB: begin rop <= R_RSUB; k <= 0; cy <= 1;
				aret <= S_IDLE; st <= S_ROT; end
			`DU_SHL: begin
				if (n >= 8'd32) begin
					if (!az) ovf <= 1'b1;
				end else begin
					shm <= SH_OVF; cnt <= n[5:0];
					sret <= S_IDLE; st <= S_SH;
				end
			end
			`DU_SHR: if (n < 8'd32) begin
				cnt <= n[5:0]; st <= S_SHR;
			end
			`DU_ROL: if (n[4:0] != 5'd2) begin
				shm <= SH_ROL; cnt <= { 1'b0, n[4:0] };
				sret <= S_IDLE; st <= S_SH;
			end
			`DU_SETLEN: if (alen > n[4:0]) begin
				/* the digits above n out at the top, the rest
				   turned back */
				ovf <= 1'b1;
				shm <= SH_Z; cnt <= { 1'b0, 5'd31 - n[4:0] };
				cnt2 <= n[4:0] + 5'd1; do_nib <= 1'b0;
				sret <= S_MID; st <= S_SH;
			end
			`DU_SETNIB: begin
				/* nibble n turned to nibble 0 and back */
				shm <= SH_ROL; cnt <= { 1'b0, 5'd0 - n[4:0] };
				cnt2 <= n[4:0]; do_nib <= 1'b1;
				dnib <= wd[19:16];
				sret <= S_MID; st <= S_SH;
			end
			`DU_SETIDX: idx <= n[4:0];
			`DU_MUL: begin
				mi <= 5'd1;
				rop <= R_A2D; k <= 0;
				aret <= S_MULD; st <= S_ROT;
			end
			`DU_DIV: begin
				mi <= dshift;
				md <= 4'd0;
				/* the divisor aligned with the dividend's
				   highest digit, or no quotient digit */
				shm <= SH_Z; cnt <= { 1'b0, dshift };
				sret <= S_DIVC;
				st <= blen >= alen ? S_SH : S_DIVZ;
			end
			`DU_CVTLP: begin
				ci <= 6'd32;
				st <= S_CVLP;
			end
			`DU_CVTPL: begin
				xv <= 1'b0;
				ci <= 6'd31;
				st <= S_CVPL;
			end
			`DU_CLROVF: ovf <= 1'b0;
			`DU_INC: begin rop <= R_ADD; k <= 0; cy <= 0;
				aret <= S_IDLE; st <= S_ROT; end
			default: ;
			endcase
		end else
		case (st)
		/* one chunk */
		S_ROT: begin
			cy <= asum[32];
			k <= k + 2'd1;
			if (k == 2'd3) begin
				if (rop == R_ADD && asum[32])
					ovf <= 1'b1;
				st <= aret;
			end
		end
		/* two digits per clock, then an odd one */
		S_SH: begin
			if (shm == SH_OVF && cnt != 6'd0 &&
			    (anz[31] || (anz[30] && cnt != 6'd1)))
				ovf <= 1'b1;
			cnt <= cnt - 6'd2;
			if (cnt <= 6'd2)
				st <= sret;
		end
		S_SHR: begin
			cnt <= cnt - 6'd1;
			if (cnt <= 6'd1)
				st <= S_IDLE;
		end
		S_MID: begin
			shm <= SH_ROL; cnt <= { 1'b0, cnt2 };
			sret <= S_IDLE; st <= S_SH;
		end
		/* MUL: the next digit of the multiplier */
		S_MULD: begin
			md <= B[3:0];
			st <= S_MULA;
		end
		/* add the multiplicand md times */
		S_MULA: begin
			if (md == 4'd0)
				st <= S_MULS;
			else begin
				md <= md - 4'd1;
				rop <= R_MUL; k <= 0; cy <= 0;
				aret <= S_MULA; st <= S_ROT;
			end
		end
		S_MULS: begin
			if (mi == 5'd31) begin
				if (C != 128'b0)
					ovf <= 1'b1;
				st <= S_IDLE;
			end else begin
				mi <= mi + 5'd1;
				st <= S_MULD;
			end
		end
		/* DIV: subtract the divisor while it fits, at most 9 times:
		   with invalid digits it could fit forever */
		S_DIVC: begin
			if (md != 4'd9 && !agtb) begin
				md <= md + 4'd1;
				rop <= R_DIV; k <= 0; cy <= 1;
				aret <= S_DIVC; st <= S_ROT;
			end else
				st <= S_DIVN;
		end
		S_DIVN: begin
			md <= 4'd0;
			if (mi == 5'd0)
				st <= S_DIVE;
			else begin
				mi <= mi - 5'd1;
				st <= S_DIVC;
			end
		end
		/* the quotient above the sign nibble into A */
		S_DIVE: begin
			rop <= R_C2A; k <= 0;
			aret <= S_IDLE; st <= S_ROT;
		end
		/* CVTLP: 32 steps of double dabble */
		S_CVLP: begin
			if (ci == 6'd0)
				st <= S_IDLE;
			else
				ci <= ci - 6'd1;
		end
		/* CVTPL: digits 31 down to 1 */
		S_CVPL: begin
			if (ci == 6'd0)
				st <= S_IDLE;
			else begin
				if (xstep) begin
					if (X >= 32'd429496730)
						xv <= 1'b1;
					if (xn < { 28'b0, pd })
						xv <= 1'b1;
				end
				ci <= ci - 6'd1;
			end
		end
		default: st <= S_IDLE;
		endcase
	end

endmodule
