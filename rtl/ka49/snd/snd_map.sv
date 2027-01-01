// The sound chip's audio processor and multiplexer: a small program, run once a
// frame, on one adder and a shifter of one place a clock. Gains are sums of
// shifted copies of the signal, as their coefficients describe them, so no
// multiplier. snd_gen.py has the program and explains the registers.
`default_nettype none
module snd_map #(
	parameter PROG = "rtl/ka49/snd/snd-prog.hex",
	parameter SINE = "rtl/ka49/snd/snd-sin.hex"
) (
	input  wire               clk,
	input  wire               rst,
	input  wire               start,        // a new frame
	input  wire               hold,         // the CPU has the registers
	input  wire               wt,           // the CPU is between two bytes of a register
	input  wire         [5:4] mcr4,         // reversed bits for Bb, Bc
	output wire         [6:0] ma,           // chip registers
	output wire               mwe,
	output wire         [7:0] md,
	input  wire         [7:0] mq,
	output wire               irq,          // the frame's bytes are there
	input  wire signed [15:0] ain,
	output reg  signed [15:0] out
);
	// opcodes and the small instructions as in snd_gen.py
	localparam [3:0] MSC = 4'd0, LDM = 4'd1, STM = 4'd2, BZ = 4'd3, JMP = 4'd4, SETC = 4'd5, LD = 4'd6, ST = 4'd7, HD = 4'd8, HA = 4'd9, HZ = 4'd10;
	localparam [4:0] HLT = 5'd0, SCAN = 5'd1, MASK = 5'd2, REVA = 5'd3, REVB = 5'd4, REVC = 5'd5, IRQ = 5'd6, NEXT = 5'd7, SAT = 5'd8, ONE = 5'd9,
	                 W9 = 5'd10, W13 = 5'd11, OUT = 5'd12, WAIT = 5'd13, LAW = 5'd14, ZERO = 5'd15, AIN = 5'd16, S9 = 5'd17, S13 = 5'd18, EXP = 5'd19,
	                 ADM = 5'd20, UNSH = 5'd21, SGN = 5'd22, ABS = 5'd23, CMP = 5'd24;

	(* ramstyle = "logic" *) reg [14:0] prog [0:255];
	(* ramstyle = "logic" *) reg [14:0] sine [0:63];
	initial begin $readmemh(PROG, prog); $readmemh(SINE, sine); end

	reg         [7:0] pc;
	reg               bub;                  // the clock after a write: the word is not readable yet
	reg         [1:0] h;                    // 1: shifting for a gain, 2: for the compressor
	wire       [14:0] ir = prog[pc];
	wire        [3:0] op = ir[14:11];
	wire       [10:0] f = ir[10:0];
	wire              x = !hold && !bub && h == 2'd0;
	wire              msc = op == MSC;

	reg         [7:0] m;
	reg signed [19:0] a, t;
	reg         [2:0] sh, n, head;
	reg               neg, alaw;
	reg         [6:0] cp;                   // next nibble of a coefficient
	reg         [1:0] sa, sb, sc;           // sources of Ba, Bb, Bc: 0 none, 1 Ba, 2 Bb, 3 Bc

	// ------------------------------------------------------------ registers
	wire        [1:0] sel = f[8:7] == 2'd1 ? sa : f[8:7] == 2'd2 ? sb : f[8:7] == 2'd3 ? sc : 2'd0;
	wire              hop = op == HD || op == HA || op == HZ;
	assign ma  = hop ? {1'b0, cp[6:1]} : {f[6:2], f[1:0] | sel};
	assign mwe = x && op == STM;
	assign md  = m;
	assign irq = x && msc && f[4:0] == IRQ;

	// a source or destination code: only the program's bytes and the audio
	// processor have anything behind them
	function [1:0] src(input [3:0] c);
		src = c == 4'd3 ? 2'd1 : c == 4'd4 ? 2'd2 : c == 4'd5 ? 2'd3 : 2'd0;
	endfunction
	wire              link = m[7:4] != 4'd0 && m[3:0] != 4'd0;
	function rv(input [1:0] s, input [5:4] r); rv = s == 2'd2 && r[4] || s == 2'd3 && r[5]; endfunction
	wire              rev = f[2:0] == REVA[2:0] ? rv(sa, mcr4) : f[2:0] == REVB[2:0] ? rv(sb, mcr4) ^ mcr4[4] : rv(sc, mcr4) ^ mcr4[5];
	wire        [7:0] mask = alaw ? 8'hD5 : 8'hFF;      // then: sign, segment, step

	// -------------------------------------------------------------- signals
	(* ramstyle = "MLAB, no_rw_check" *) reg [19:0] dm [0:31];
	wire              dwe = x && op == ST;
	wire        [4:0] da = f[4] ? {f[4:3], f[2:0] + n + head} : f[4:0];
`ifdef CHECK
	reg               lw;                   // a word read too early after a write is noise
	reg         [4:0] la;
	always @(posedge clk) begin lw <= dwe; la <= da; end
	wire signed [19:0] dq = lw && la == da ? ~dm[da] : dm[da];
`else
	wire signed [19:0] dq = dm[da];
`endif
	always @(posedge clk) if (dwe) dm[da] <= a;

	wire        [7:0] si = f[0] ? a[8:1] : a[12:5];     // S9: odd, S13: even
	wire        [5:0] sq = si[6] ? -si[5:0] : si[5:0];
	wire       [14:0] sv = si[6] && si[5:0] == 6'd0 ? 15'd32124 : sine[sq];

	// a gain step: the sign and the shift
	wire              e0 = m[6:4] == 3'd0;
	reg         [3:0] k;
	always @* begin
		if (hop)     k = f[9] ? f[8:5] : cp[0] ? mq[7:4] : mq[3:0];
		else case (f[4:0])
			UNSH:    k = {1'b0, alaw && e0 ? 3'd6 : ~m[6:4]};
			SGN:     k = {m[7], 3'd0};
			ABS:     k = {a[19], 3'd0};
			default: k = 4'd0;
		endcase
	end
	reg signed [19:0] l;
	always @* case (op)
		HD:      l = dq;
		HA:      l = a;
		HZ:      l = 20'sd0;
		default: case (f[4:0])
			ADM:     l = a;
			UNSH:    l = !alaw ? -20'sd132 : e0 ? -20'sd256 : 20'sd0;
			ABS:     l = alaw ? 20'sd0 : 20'sd132;
			default: l = 20'sd0;
		endcase
	endcase
	wire              hms = msc && (f[4:0] == ADM || f[4:0] == UNSH || f[4:0] == SGN || f[4:0] == ABS);
	wire signed [19:0] sum = l + (t ^ {20{neg}}) + {19'd0, neg};
	wire              big = t[14:8] != 7'd0;

	always @(posedge clk) begin
		bub <= 1'b0;
		if (h == 2'd1) begin
			if (sh != 3'd0) begin t <= t >>> 1; sh <= sh - 3'd1; end
			else begin a <= sum; h <= 2'd0; pc <= pc + 8'd1; end
		end else if (h == 2'd2) begin
			if (big) begin t <= t >>> 1; sh <= sh - 3'd1; end
			else begin
				m <= {neg, ~sh, alaw && sh == 3'd7 ? t[7:4] : t[6:3]} ^ mask;
				h <= 2'd0; pc <= pc + 8'd1;
			end
		end else if (x) begin
			pc <= pc + 8'd1;
			case (op)
			LDM:  m <= mq;
			STM, ST: bub <= 1'b1;
			BZ:   if (!m[f[10:8]]) pc <= f[7:0];
			JMP:  begin
				if (f[8]) n <= n + 3'd1;
				if (!f[8] || n != 3'd7) pc <= f[7:0];
			end
			SETC: cp <= f[6:0];
			LD:   a <= dq;
			MSC:  case (f[4:0])
				HLT:  if (!start) pc <= pc;
				      else begin pc <= 8'd0; sa <= 2'd0; sb <= 2'd0; sc <= 2'd0; end
				SCAN: if (link) begin
					if (m[7:4] == 4'd3) sa <= src(m[3:0]); else if (m[3:0] == 4'd3) sa <= src(m[7:4]);
					if (m[7:4] == 4'd4) sb <= src(m[3:0]); else if (m[3:0] == 4'd4) sb <= src(m[7:4]);
					if (m[7:4] == 4'd5) sc <= src(m[3:0]); else if (m[3:0] == 4'd5) sc <= src(m[7:4]);
				end
				MASK: m <= m ^ mask;
				REVA, REVB, REVC: if (rev) m <= {m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7]};
				NEXT: head <= head - 3'd1;
				SAT:  if (a[19:15] != {5{a[19]}}) a <= {{5{a[19]}}, {15{!a[19]}}};
				// one generator only
				ONE:  if (m[4] && m[3] || m[4] && m[2] || m[3] && m[2]) m[4:2] <= 3'd0;
				W9:   if (m == 8'd0 || a[19:10] != 10'd0 || a[9] && a[8:0] != 9'd0) a <= 20'sd0;
				W13:  if (m == 8'd0 || a[19:14] != 6'd0 || a[13] && a[12:0] != 13'd0) a <= 20'sd0;
				OUT:  out <= a[15:0];
				WAIT: if (wt) pc <= pc;
				LAW:  alaw <= m[0];
				ZERO: a <= 20'sd0;
				AIN:  a <= {{4{ain[15]}}, ain};
				S9, S13: a <= si[7] ? -{5'd0, sv} : {5'd0, sv};
				EXP:  a <= {5'd0, 1'b1, m[3:0], 1'b1, 9'd0};
				default: ;
			endcase
			default: ;
			endcase
			if (hop || hms) begin
				t <= msc && f[4:0] == ADM ? {12'd0, m} : a;
				{neg, sh} <= k; h <= 2'd1; pc <= pc;
				if (hop && !f[9]) cp <= cp + 7'd1;
			end
			if (msc && f[4:0] == CMP) begin t <= a; sh <= 3'd7; h <= 2'd2; pc <= pc; end
		end
		if (rst) begin
			pc <= 8'd255; bub <= 1'b0; h <= 2'd0; out <= 16'sd0; n <= 3'd0; head <= 3'd0;
		end
	end
endmodule
`default_nettype wire
