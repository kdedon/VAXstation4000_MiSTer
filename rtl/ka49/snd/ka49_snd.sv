// The KA49's sound: an Am79C30A. Registers, the 8 kHz frame with its interrupt,
// the second tone ringer; snd_map.sv has the audio, snd_fir.sv the way to 48 kHz.
//
// The program moves every sample: at the interrupt it reads one byte and
// writes the next, within a frame of 125 us. A byte not replaced is sent
// again, one not read is lost.
//
// The board has no ISDN line and nothing on the chip's serial port: registers
// of those parts hold what is written, and their status stays as after a reset.
`default_nettype none
module ka49_snd #(
	parameter CLK_HZ = 50000000,
	parameter PROG = "rtl/ka49/snd/snd-prog.hex",
	parameter SINE = "rtl/ka49/snd/snd-sin.hex",
	parameter COEF = "rtl/ka49/snd/snd-fir.hex"
) (
	input  wire               clk,
	input  wire               rst,          // the CPU's
	input  wire               iorst,        // the chip's, a level
	input  wire               go, we,
	input  wire         [4:2] a,
	input  wire               be,           // of byte 0
	input  wire         [7:0] d,
	output reg                ack,
	output wire        [31:0] rdat,
	output wire               irq,
	output reg                tick48,       // for the input's converter
	input  wire signed [15:0] ain,          // 0: nothing connected
	output reg  signed [15:0] audio
);
	// --------------------------------------------------- 48 kHz, 8 kHz
	localparam [16:0] MOD = 17'(CLK_HZ / 1000);
	reg        [16:0] nco;
	reg         [2:0] ph;
	reg               t2;
	wire       [16:0] nx = nco + 17'd48;
	wire              first = ph == 3'd5;
	initial begin nco = 17'd0; ph = 3'd0; end
	always @(posedge clk) begin
		nco <= nx >= MOD ? nx - MOD : nx;
		tick48 <= nx >= MOD; t2 <= tick48;
		if (tick48) ph <= first ? 3'd0 : ph + 3'd1;
	end
	wire              frame = tick48 && first;

	// --------------------------------------------------- register file
	// 128 bytes, in words of two. Mode registers, coefficients, the bytes of
	// the channels and what never changes. After a reset a counter goes
	// through it. A word is read again two clocks after a write at the earliest.
	localparam [6:0] MMR3 = 7'd46, STRA = 7'd47, STRF = 7'd48, INIT = 7'd49, INIT2 = 7'd50, MCR4 = 7'd55, LPR = 7'd56, MF = 7'd59, PPCR2 = 7'd88,
	                 NONE = 7'd113;
	(* ramstyle = "MLAB, no_rw_check" *) reg [15:0] mem [0:63];
	reg         [6:0] wi;
	wire        [6:0] wk = {wi[5:0], wi[6]};    // every word's low byte first
	reg               walk, rq;
	reg         [7:0] wd;                   // values after a reset
	always @* case (wk)
		7'd78:   wd = 8'hFE;                // FRAR4, SRAR4
		7'd79:   wd = 8'hFF;
		7'd80:   wd = 8'h03;                // DMR3
		7'd86:   wd = 8'h01;                // PPCR1
		7'd87:   wd = 8'h80;                // PPIER
		PPCR2:   wd = 8'h20;                // revision E
		7'd90:   wd = 8'h40;                // MFSB
		7'd94:   wd = 8'h02;                // PPSR
		7'd119:  wd = 8'h10;                // DSR2
		default: wd = {8{wk[6:3] == 4'hF}}; // the channels: no signal
	endcase
	wire              wkeep = wk < 7'd40 || wk == 7'd42 || wk == 7'd43;    // only tone frequencies and modes are cleared

	// ------------------------------------------------------- CPU
	reg         [6:0] p;                    // the register DR is at
	reg         [5:0] n;                    // bytes left
	reg               ro, mid, arm;
	reg               pend, g1, g2;
	wire              dr = a == 3'd1;
	wire              bch = a == 3'd5 || a == 3'd6;
	wire        [6:0] ca = dr ? p : bch ? {4'hF, !we, 1'b1, a[3]} : {4'hE, a};
	wire              wr = g1 && we && be && !iorst;
	wire              cwe = wr && (bch || dr && n != 6'd0 && !ro && (p != INIT2 || arm));
	wire        [7:0] cd = !dr ? d : p == LPR ? {4'd0, d[3:0]} : p == MF ? {3'd0, d[4:0]} : p == PPCR2 ? {7'h10, d[0]} : d;

	// the registers behind a command: first, bytes, read only
	reg        [13:0] dec;
	always @* case (d)
		8'h20: dec = {INIT2, 6'd1, 1'b0};       8'h21: dec = {INIT, 6'd1, 1'b0};
		8'h41: dec = {7'd52, 6'd1, 1'b0};       8'h42: dec = {7'd53, 6'd1, 1'b0};
		8'h43: dec = {7'd54, 6'd1, 1'b0};       8'h44: dec = {MCR4, 6'd1, 1'b0};
		8'h45: dec = {7'd52, 6'd4, 1'b0};
		8'h61: dec = {7'd0, 6'd16, 1'b0};       8'h62: dec = {7'd16, 6'd16, 1'b0};
		8'h63: dec = {7'd32, 6'd2, 1'b0};       8'h64: dec = {7'd34, 6'd2, 1'b0};
		8'h65: dec = {7'd36, 6'd2, 1'b0};       8'h66: dec = {7'd38, 6'd2, 1'b0};
		8'h67: dec = {7'd40, 6'd2, 1'b0};       8'h68: dec = {7'd42, 6'd2, 1'b0};
		8'h69: dec = {7'd44, 6'd1, 1'b0};       8'h6A: dec = {7'd45, 6'd1, 1'b0};
		8'h6B: dec = {7'd0, 6'd46, 1'b0};       8'h6C: dec = {MMR3, 6'd1, 1'b0};
		8'h6D: dec = {STRA, 6'd1, 1'b0};        8'h6E: dec = {STRF, 6'd1, 1'b0};
		8'h81: dec = {7'd64, 6'd3, 1'b0};       8'h82: dec = {7'd67, 6'd3, 1'b0};
		8'h83: dec = {7'd70, 6'd2, 1'b0};       8'h84: dec = {7'd72, 6'd2, 1'b0};
		8'h85: dec = {7'd74, 6'd2, 1'b0};       8'h86: dec = {7'd76, 6'd1, 1'b0};
		8'h87: dec = {7'd77, 6'd1, 1'b0};       8'h88: dec = {7'd64, 6'd14, 1'b0};
		8'h89: dec = {7'd92, 6'd2, 1'b1};       8'h8A: dec = {7'd83, 6'd1, 1'b0};
		8'h8B: dec = {7'd84, 6'd1, 1'b0};       8'h8C: dec = {7'd78, 6'd1, 1'b0};
		8'h8D: dec = {7'd79, 6'd1, 1'b0};       8'h8E: dec = {7'd80, 6'd1, 1'b0};
		8'h8F: dec = {7'd81, 6'd1, 1'b0};       8'h90: dec = {7'd78, 6'd4, 1'b0};
		8'h91: dec = {7'd91, 6'd1, 1'b1};       8'h92: dec = {7'd82, 6'd1, 1'b0};
		8'hA1: dec = {7'd89, 6'd1, 1'b1};       8'hA2: dec = {LPR, 6'd1, 1'b0};
		8'hA3: dec = {7'd57, 6'd1, 1'b0};       8'hA4: dec = {7'd58, 6'd1, 1'b0};
		8'hA5: dec = {LPR, 6'd3, 1'b0};         8'hA6: dec = {MF, 6'd1, 1'b0};
		8'hA7: dec = {7'd90, 6'd1, 1'b1};
		8'hC0: dec = {7'd86, 6'd1, 1'b0};       8'hC1: dec = {7'd94, 6'd1, 1'b1};
		8'hC2: dec = {7'd87, 6'd1, 1'b0};       8'hC3: dec = {7'd95, 6'd1, 1'b1};
		8'hC4: dec = {7'd96, 6'd1, 1'b1};       8'hC5: dec = {7'd97, 6'd1, 1'b1};
		8'hC8: dec = {PPCR2, 6'd1, 1'b0};
		default: dec = {NONE, 6'd0, 1'b1};
	endcase

	reg         [1:0] pms;                  // copies of what is needed at once
	reg               nint, ie;
	reg         [1:0] swp;
	reg               ston;
	reg         [3:0] samp;
	reg         [7:0] sfrq;

	reg               ir4;
	reg         [7:0] rq8;
	wire        [6:0] ea, ma;
	wire              ewe, fin;
	wire        [7:0] ed;
	assign ma = walk ? wk : g1 ? ca : ea;
	wire              mwe = walk ? !wkeep : g1 ? cwe : ewe;
	wire        [7:0] mwd = walk ? wd : g1 ? cd : ed;
	wire       [15:0] mr = mem[ma[6:1]];
`ifdef CHECK
	reg               lw;                   // a word read too early after a write is noise
	reg         [6:1] la;
	always @(posedge clk) begin lw <= mwe; la <= ma[6:1]; end
	wire       [15:0] mw = lw && la == ma[6:1] ? ~mr : mr;
`else
	wire       [15:0] mw = mr;
`endif
	wire        [7:0] mq = ma[0] ? mw[15:8] : mw[7:0];
	always @(posedge clk) if (mwe) mem[ma[6:1]] <= ma[0] ? {mwd, mw[7:0]} : {mw[15:8], mwd};
	assign rdat = {4{rq8}};
	assign irq = ir4 && !nint;
	initial begin rq = 1'b0; walk = 1'b1; wi = 7'd0; end

	always @(posedge clk) begin
		rq <= iorst;
		if (iorst && !rq) begin walk <= 1'b1; wi <= 7'd0; end
		else if (walk) begin wi <= wi + 7'd1; if (wi == 7'd127) walk <= 1'b0; end

		if (go) pend <= 1'b1;
		g1 <= (go || pend) && !walk && !g1 && !(iorst && !rq);
		g2 <= g1; ack <= g1;
		if (g1) begin
			pend <= 1'b0;
			rq8 <= a == 3'd0 ? {3'd0, ir4, 4'd0} : mq;
		end
		if (rst) begin pend <= 1'b0; g1 <= 1'b0; g2 <= 1'b0; ack <= 1'b0; end

		if (g1 && !we && be && a == 3'd0) ir4 <= 1'b0;
		if (fin && ie && pms[0] != pms[1]) ir4 <= 1'b1;
		if (wr && a == 3'd0) begin
			{p, n, ro} <= dec; mid <= 1'b0;
			if (d != 8'h20) arm <= 1'b0;
		end
		if (g1 && be && dr && n != 6'd0) begin
			n <= n - 6'd1;
			if (n != 6'd1) p <= p + 7'd1;
			mid <= we && n != 6'd1 && p < STRF;     // the audio processor's
			arm <= we && p == INIT2 && !arm;        // INIT2 takes the second write
		end
		if (cwe && dr) case (p)
			INIT: begin pms <= d[1:0]; nint <= d[2]; end
			MCR4: begin ie <= d[3]; swp <= d[5:4]; end
			MMR3: ston <= d[0];
			STRA: samp <= d[7:4];
			STRF: sfrq <= d;
			default: ;
		endcase
		if (iorst) begin
			p <= NONE; n <= 6'd0; ro <= 1'b1; mid <= 1'b0; arm <= 1'b0; ir4 <= 1'b0;
			pms <= 2'd0; nint <= 1'b0; ie <= 1'b0; swp <= 2'd0; ston <= 1'b0; samp <= 4'd0; sfrq <= 8'd0;
		end
	end

	// ------------------------------------------------------------ audio
	wire signed [15:0] s8, s48;
	reg               fr;                   // the frame starts once the CPU lets go
	always @(posedge clk) fr <= frame || fr && (go || pend || g1 || g2 || walk);
	// so the interrupt never comes in the clock IR is read: the line always falls
	wire              hold = go || pend || g1 || g2 || walk;
	snd_map #(.PROG(PROG), .SINE(SINE)) map (.clk(clk), .rst(iorst), .start(fr), .hold(hold), .wt(mid && ph < 3'd3), .mcr4(swp),
		.ma(ea), .mwe(ewe), .md(ed), .mq(mq), .irq(fin), .ain(ain), .out(s8));
	snd_fir #(.COEF(COEF)) fir (.clk(clk), .rst(iorst), .tick(tick48), .first(first), .d(s8), .q(s48));

	// The second ringer: a square wave. Its half period is counted at 96 kHz
	// by a shift register, from STRF back to 7F;
	// 00 is not in its sequence.
	reg         [7:0] sr;
	reg               sq, sv;
	reg         [1:0] sn;
	wire              st = tick48 || t2;
	wire              str = ston && pms[0] != pms[1];
	wire              s0 = sr[7] ^ sr[1] ^ sr[2] ^ sr[3];
	wire       [14:0] lev = (samp[0] ? 15'd32124 : 15'd22715) >> ~samp[3:1];
	wire signed [16:0] sadd = !str || samp == 4'd0 || sn[0] ^ sn[1] ? 17'sd0 : sn[0] ? {2'd0, lev} : -{2'd0, lev};
	wire signed [16:0] mix = {s48[15], s48} + sadd;
	always @(posedge clk) begin
		if (st) begin
			if (sr == 8'h7F || sr == 8'h00) begin sr <= sfrq; sq <= !sq; end
			else sr <= {sr[6:0], s0};
			sv <= sq;
		end
		if (!str) begin sr <= sfrq; sq <= 1'b0; end
		if (tick48) begin
			sn <= {sq, sv};
			audio <= mix[16] == mix[15] ? mix[15:0] : {mix[16], {15{!mix[16]}}};
		end
		if (iorst) begin sr <= 8'h7F; sq <= 1'b0; sn <= 2'd0; audio <= 16'sd0; end
	end
endmodule
`default_nettype wire
