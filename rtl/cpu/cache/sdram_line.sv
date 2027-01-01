// SDRAM controller for MiSTer modules: reads and writes lines of 16 or 32
// bytes, in bursts of eight words, at the clock of the cache (100 MHz, CAS latency 2).
//
//   address  <26> chip   <25> column 9   <24:12> row   <11:10> bank   <9:1> column 8:0
//
// 32 MB modules use address <24:0>, those with one 64 MB chip <25:0>, those
// with two <26:0>: nCS low is the first chip, high the second one, so an idle
// clock needs RAS, CAS and WE high. The bank is exclusive-ored with <18:17>:
// a line and the one it replaces in the cache are then seldom in one bank.
//
// Rows stay open, one in each bank. A read goes first; the write that waits
// opens its row behind the read's burst.
//
// Some modules have the chips' byte masks on A11 and A12. While data move,
// these two must be low: no row is opened during a burst.
//
// The chips' clock is the inverted clk. A word comes 16 to 22.5 ns after the
// falling edge in the READ's clock (tAC 6, tOH 2.5), plus the way out and back;
// it is taken at the third rising edge after the one that sends the READ. That
// fits 2.5 to 9 ns for the way. late adds one or two clocks; a change waits until no
// read is under way.
`default_nettype none
module sdram_line #(
	parameter MHZ = 100,
	parameter LB  = 2,                     // log2 quadwords in a line, 1 or 2
	parameter EXTRA = 0                    // 1: one more register before the pins, everything a clock later
) (
	input  wire         clk,
	input  wire         rst,               // starts the chips again
	input  wire         clr,               // forgets what was asked for
	output reg          ready,
	input  wire   [1:0] late,              // 0 to 2
	input  wire         quick,             // tRCD and tRP: 2 clocks, not 3

	input  wire         r_go,              // read; the address was there a clock before
	input  wire  [26:4] r_an,              // and stays until the data are in
	input  wire [LB-1:0] r_q,              // the quadword that comes first; then the other of its 16 bytes
	output wire         r_v,               // a quadword; those of 16 bytes four clocks apart
	output wire  [63:0] r_d,

	input  wire         w_go,              // write; the same
	input  wire  [26:4] w_a,
	output reg  [LB-1:0] w_q,              // quadword wanted: comes a clock later
	input  wire  [63:0] w_d,
	output reg          w_free,            // the data have been taken

	output reg   [12:0] sd_a,
	output reg    [1:0] sd_ba,
	output reg          sd_ncs, sd_nras, sd_ncas, sd_nwe,
	output reg   [15:0] sd_dq_o,
	output reg          sd_dq_oe,
	input  wire  [15:0] sd_dq_i
);
	// ------------------------------------------------ the rows that are open
	reg   [3:0] open;
	reg  [13:0] row [0:3];
	reg         r_hit, r_open, w_hit, w_open;
	reg   [1:0] r_b, w_b;
	reg  [26:4] r_a;
	wire  [1:0] r_bn = r_an[11:10] ^ r_an[18:17], w_bn = w_a[11:10] ^ w_a[18:17];
	always @(posedge clk) begin
		r_a <= r_an; r_b <= r_bn; w_b <= w_bn;
		r_open <= open[r_bn]; r_hit <= open[r_bn] && row[r_bn] == {r_an[26], r_an[24:12]};
		w_open <= open[w_bn]; w_hit <= open[w_bn] && row[w_bn] == {w_a[26], w_a[24:12]};
	end

	// ------------------------------------------------------- what may be sent
	// a bit for each clock to wait
	reg   [1:0] wt;                        // a row opens or closes
	reg   [3:0] tras;
	reg   [6:0] nr;                        // no READ and no ACTIVE yet
	reg  [12:0] nw;                        // no WRITE
	reg   [7:0] np;                        // no PRECHARGE of bank cb
	reg   [1:0] cb;
	reg         rp, wp;                    // asked for
	reg         r2, w2;                    // the first 16 of 32 bytes are done
	reg   [4:0] sq;                        // steps of a refresh; 0: none
	reg         must, some;                // refresh: now; if there is nothing else to do
	reg         wrdy;
	wire        rv = r_go || rp;
	wire        ok = !wt[0] && sq == 5'd0 && !must && ready;
	wire  [1:0] b = rv ? r_b : w_b;
	wire [26:4] a = rv ? r_a : w_a;
	wire        hit = rv ? r_hit : w_hit, opn = rv ? r_open : w_open;
	wire        any = rv || wp;
	wire        rd = ok && rv && r_hit && !nr[0];
	wire        wr = ok && !rv && wp && w_hit && !nw[0] && wrdy;
	wire        act = ok && any && !opn && !nr[0];
	wire        pre = ok && any && opn && !hit && !tras[0] && !(np[0] && cb == b);
	wire        ref_go = ready && sq == 5'd0 && !wt[0] && !tras[0] && !np[0] && !nw[0] && (must || some && !any);
	wire        rl_ = LB == 1 || r2, wl_ = LB == 1 || w2;    // the last burst
	wire        a4 = LB == 1 ? a[4] : rv ? r_q[LB-1] ^ r2 : w2;
	wire        a3 = rv && !r2 && r_q[0];

	reg   [3:0] ini;                       // refreshes to do before the mode is set
	reg  [14:0] wup;
	reg   [9:0] rc;
	wire        pall = sq == 5'd1 || sq == 5'd2, rfsh = sq == 5'd5 || sq == 5'd6, mrs = sq == 5'd14 || sq == 5'd15;
	always @(posedge clk) begin
		wt <= act || pre ? {!quick, 1'b1} : wt >> 1;
		tras <= act ? 4'hf : tras >> 1;
		nr <= rd || wr ? 7'h7f : nr >> 1;
		nw <= rd ? (EXTRA != 0 ? 13'h1fff : 13'h0fff) : wr ? 13'h007f : nw >> 1;
		np <= rd ? 8'h7f : wr ? 8'hff : np >> 1;
		if (rd || wr) cb <= b;
		if (act) begin open[b] <= 1'b1; row[b] <= {a[26], a[24:12]}; end
		if (pre) open[b] <= 1'b0;
		if (pall) open <= 4'd0;
		rp <= rv && !(rd && rl_); if (rd) r2 <= !rl_;
		if (w_go) wp <= 1'b1; else if (wr && wl_) wp <= 1'b0;
		if (wr) w2 <= !wl_;

		// both chips are refreshed each time
		rc <= sq == 5'd5 ? 10'd0 : rc + 10'd1;
		some <= rc >= 10'(MHZ * 5) && sq == 5'd0; must <= rc >= 10'(MHZ * 7) && sq == 5'd0;
		if (sq != 5'd0) sq <= sq + 5'd1;
		if (ref_go) sq <= 5'd1;
		if (sq == 5'd12) begin
			if (ready) sq <= 5'd0;
			else if (ini != 4'd0) begin ini <= ini - 4'd1; sq <= 5'd4; end
		end
		if (sq == 5'd17) begin sq <= 5'd0; ready <= 1'b1; end
		if (!ready && !(&wup)) begin wup <= wup + 15'd1; if (wup == 15'h7ffe) sq <= 5'd1; end
		if (clr || rst) begin rp <= 1'b0; wp <= 1'b0; r2 <= 1'b0; w2 <= 1'b0; end
		if (rst) begin
			ready <= 1'b0; wup <= 15'(32768 - 200 * MHZ); sq <= 5'd0; ini <= 4'd8; open <= 4'd0;
			wt <= 2'd0; tras <= 4'd0; nr <= 7'd0; nw <= 13'd0; np <= 8'd0; rc <= 10'd0;
		end
	end

	// the pins' next values
	reg  [12:0] c_a;
	reg   [1:0] c_ba;
	reg   [3:0] c_c;                       // nCS, nRAS, nCAS, nWE
	reg  [15:0] c_dq;
	reg         c_oe;
	generate
		if (EXTRA != 0) begin : g_x
			always @(posedge clk) begin
				sd_a <= c_a; sd_ba <= c_ba; {sd_ncs, sd_nras, sd_ncas, sd_nwe} <= c_c; sd_dq_o <= c_dq; sd_dq_oe <= c_oe;
			end
		end else begin : g_n
			always @* begin
				sd_a = c_a; sd_ba = c_ba; {sd_ncs, sd_nras, sd_ncas, sd_nwe} = c_c; sd_dq_o = c_dq; sd_dq_oe = c_oe;
			end
		end
	endgenerate
	always @(posedge clk) begin
		c_c[2] <= !(act || pre || pall || rfsh || mrs);
		c_c[1] <= !(rd || wr || rfsh || mrs);
		c_c[0] <= !(wr || pre || pall || mrs);
		c_c[3] <= sq != 5'd0 ? !(sq == 5'd1 || sq == 5'd5 || sq == 5'd14) : pre ? row[b][13] : a[26];
		c_ba <= mrs ? 2'd0 : b;
		// the mode: bursts of 8, latency 2
		c_a[9:0] <= sq != 5'd0 ? 10'h023 : opn ? {a[25], a[9:5], a4, a3, 2'b00} : a[21:12];
		c_a[10] <= sq != 5'd0 ? pall : !opn && a[22];
		c_a[12:11] <= act ? a[24:23] : 2'b00;
	end

	// ------------------------------------------------------------------- data
	// one shift register: words from the chip enter at the top, those for it
	// leave at the bottom
	reg  [15:0] dqr;
	reg  [63:0] sr;
	reg  [12:0] rl;                        // clocks since the READ
	reg   [7:0] wl;                        // and since the WRITE
	reg         v0, v1;
	reg   [1:0] lt;                        // late, for the reads under way
	wire  [8:0] r0 = rl[EXTRA+3 +: 9];
	wire  [6:0] rs = lt[1] ? r0[8:2] : lt[0] ? r0[7:1] : r0[6:0];
	wire        rbusy = rl != 13'd0;
	wire        shift = rbusy || wr || (wl[5:0] & 6'b111011) != 6'd0;
	assign      r_v = v0 || v1;
	assign      r_d = {dqr, sr[63:16]};
	always @(posedge clk) begin
		dqr <= sd_dq_i;
		sr <= shift ? {dqr, sr[63:16]} : w_d;
		c_dq <= sr[15:0];
		c_oe <= wr || wl[6:0] != 7'd0;
		if (!rbusy) lt <= late;
		rl <= {rl[11:0], rd}; wl <= {wl[6:0], wr};
		v0 <= rs[2]; v1 <= rs[6];
		// loaded, and nothing has come in since
		wrdy <= wp && !shift && !wl[4] && !clr;
		if (clr) w_q <= {LB{1'b0}}; else if (wr || wl[3]) w_q <= w_q + 1'b1;
		if (w_go) w_free <= 1'b0; else if (wl[2] && !wp) w_free <= 1'b1;
		if (clr) w_free <= 1'b1;
		if (rst) begin rl <= 13'd0; wl <= 8'd0; w_q <= {LB{1'b0}}; c_oe <= 1'b0; end
	end
endmodule
`default_nettype wire
