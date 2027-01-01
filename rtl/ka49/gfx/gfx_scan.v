// The picture of the LCSPX: raster, frame buffer fetch, and the player of
// the LEGO table.
//
// 1280 x 1024 in 1063 lines. A line is 1696 clocks of clk_pix (direct), as
// on the board, or 1360: a slower clock then gives the same line rate, for
// a display path that cannot take the board's 120 to 130 MHz.
//
// The board's line counter and the raster keep step both ways: line tells
// the counter that a line has ended, vbf tells the raster that the counter
// has started over, run that it was started. Without either the raster
// repeats every 1064 lines by itself.
//
//    hc    0        648        1280 1288      1336      end
//          |--------- pixels ----|              |
//          |          p rises       p falls: line, vc + 1
//          |                                    pre: next frame's fetch
//
// Fetch: the frame is one run of 163,840 words of 8 pixels, read half a
// line (80 words) at a time into a ring of 512 words. fh counts the halves
// asked for, {dl, p} the halves shown; six may be ahead, and below three the
// engine waits (hold). From line 1060 on the ring fills for the next frame.
// A late half shows old pixels and the fetch catches up; up to four lines
// behind it finds its place again.
//
// LEGO table: from pixel lg_adr on, an entry is bit 0 of 16 pixels, the
// first in bit 0: <9:8> port and <7:0> data of a Bt459 write. It is played
// in the vertical blank, in bursts of 16 entries through a queue of 32.
`default_nettype none
module gfx_scan (
	input  wire        clk, rst,

	output wire        line,                // a line has ended
	input  wire        vbf,                 // the line counter has started over
	input  wire        run,                 // the line counter was started
	input  wire        lego,                // play the table
	input  wire [21:0] lg_adr,
	input  wire [10:0] lg_n,
	output reg         iw_req,              // Bt459 write, held until iw_ack
	output wire  [1:0] iw_port,
	output wire  [7:0] iw_d,
	input  wire        iw_ack,

	output reg         hold,                // more is wanted at once
	output reg         rd,                  // memory: held until !busy
	output reg  [18:0] addr,
	output wire  [7:0] bc,
	input  wire        busy, rdy, last,
	input  wire [63:0] dout,

	input  wire        clk_pix,
	input  wire        direct,              // a level
	output reg   [7:0] pix,
	output reg  [11:0] px,
	output wire [11:0] py,
	output wire        de,
	output reg         hs, vs,
	output wire        late                 // the last lines of the vertical blank
);
	// ------------------------------------------------------------- fetch
	(* ramstyle = "M10K, no_rw_check" *) reg [63:0] ring [0:511];
	reg         p, pre;                     // clk_pix
	wire        p_s, pre_s;
	reg         p_q, pre_q, ft;
	vxt_vid_sync u_p   (.clk(clk), .d(p),   .q(p_s));
	vxt_vid_sync u_pre (.clk(clk), .d(pre), .q(pre_s));
	initial ft = 1'b0;
	assign line = p_q && !p_s;

	reg         top, rs, wrd;               // before line 0; start over; data to come
	reg   [2:0] dl;
	reg   [3:0] fh;
	reg         lg, lgq, full;              // the table: being read, asked for
	reg  [10:0] lg_left;
	reg   [2:0] sh;
	wire        room;
	wire  [3:0] ahead = fh - (top ? 4'd0 : {dl, p_s});
	wire        start = run || vbf && !top;         // in mid-frame
	wire        idle  = !rd && !wrd;
	wire        whole = addr[17] && addr[15];               // 163,840
	assign bc = lg ? 8'd32 : 8'd80;
	initial begin rd = 1'b0; wrd = 1'b0; hold = 1'b0; top = 1'b1; rs = 1'b1; lg = 1'b0; lgq = 1'b0; end
	always @(posedge clk) begin
		p_q <= p_s; pre_q <= pre_s;
		if (vbf || run) ft <= !ft;
		if (line) dl <= dl + 3'd1;
		if (pre_s) top <= 1'b1;
		if (pre_q && !pre_s || start) begin top <= 1'b0; dl <= 3'd0; end
		if (pre_s && !pre_q || start) rs <= 1'b1;
		hold <= lg ? room && lg_left != 11'd0 : !full && !whole && (ahead < 4'd3 || ahead > 4'd6);
		if (whole && !lg) full <= 1'b1;

		if (rd && !busy) begin rd <= 1'b0; wrd <= 1'b1; end
		if (rdy) addr <= addr + 19'd1;
		if (last) wrd <= 1'b0;
		if (idle) begin
			if (lg) begin
				if (lg_left == 11'd0) lg <= 1'b0;
				else if (room) rd <= 1'b1;
			end else if (lgq) begin
				lgq <= 1'b0; lg <= 1'b1; full <= 1'b1;
				addr <= lg_adr[21:3]; sh <= lg_adr[2:0];
			end else if (rs) begin
				rs <= 1'b0; addr <= 19'd0; fh <= 4'd0; full <= 1'b0;
			end else if (!full && !whole && ahead != 4'd6) begin
				rd <= 1'b1; fh <= fh + 4'd1;
			end
		end
		if (lego) lgq <= 1'b1;
		if (rst) lgq <= 1'b0;
	end
	always @(posedge clk) if (rdy && !lg) ring[addr[8:0]] <= dout;

	// -------------------------------------------------------- LEGO table
	(* ramstyle = "MLAB, no_rw_check" *) reg [9:0] lq [0:31];
	reg   [9:0] q;
	reg   [4:0] wp, wp1, wp2, rp;
	reg   [7:0] prev, lo;
	reg         have, odd, qk;
	wire  [7:0] b = {dout[56], dout[48], dout[40], dout[32], dout[24], dout[16], dout[8], dout[0]};
	wire [14:0] two = {b[6:0], prev} >> sh;
	wire        put = rdy && lg && have && odd && lg_left != 11'd0;
	wire  [4:0] used = wp - rp;
	assign room = used < 5'd15;
	assign {iw_port, iw_d} = q;
	always @(posedge clk) begin
		if (put) lq[wp] <= {two[1:0], lo};
		q <= lq[rp];
	end
	always @(posedge clk) begin
		if (rdy && lg) begin
			prev <= b;
			have <= 1'b1;
			odd  <= have && !odd;
			lo   <= two[7:0];
		end
		if (put) begin wp <= wp + 5'd1; lg_left <= lg_left - 11'd1; end
		if (idle && !lg) begin have <= 1'b0; odd <= 1'b0; lg_left <= lg_n; end
		// an entry is taken from the queue two clocks after it went in
		wp1 <= wp; wp2 <= wp1;
		qk  <= wp2 != rp && !iw_ack;
		if (qk && !iw_req && !iw_ack) iw_req <= 1'b1;
		if (iw_ack) begin iw_req <= 1'b0; rp <= rp + 5'd1; qk <= 1'b0; end
		if (rst) begin wp <= 5'd0; wp1 <= 5'd0; wp2 <= 5'd0; rp <= 5'd0; qk <= 1'b0; iw_req <= 1'b0; lg_left <= 11'd0; end
	end

	// ------------------------------------------------------------ raster
	reg  [10:0] hc, vc;
	wire        dir, ft_s;
	reg         ft_q;
	vxt_vid_sync u_dir (.clk(clk_pix), .d(direct), .q(dir));
	vxt_vid_sync u_ft  (.clk(clk_pix), .d(ft),     .q(ft_s));
	initial begin hc = 11'd0; vc = 11'd0; p = 1'b0; pre = 1'b0; ft_q = 1'b0; end
	wire        h_end = hc == (dir ? 11'd1695 : 11'd1359);
	wire        v_end = vc[10] && vc[5] && (&vc[2:0] || vc[3]);     // 1063
	always @(posedge clk_pix) begin
		ft_q <= ft_s;
		hc <= h_end ? 11'd0 : hc + 11'd1;
		if (hc == 11'd648)  p <= 1'b1;
		if (hc == 11'd1288) begin p <= 1'b0; vc <= v_end ? 11'd0 : vc + 11'd1; end
		if (ft_s != ft_q) vc <= 11'd0;
		if (hc == 11'd1336) pre <= late && vc[2];
		hs <= dir ? hc >= 11'd1312 && hc < 11'd1472 : hc >= 11'd1296 && hc < 11'd1328;
		vs <= vc[10] && !vc[5] && !vc[4] && !vc[3] && (vc[2:0] == 3'd2 || vc[2:0] == 3'd3 || vc[2:0] == 3'd4);
	end
	assign late = vc[10] && vc[5];
	assign py   = {1'b0, vc};

	// ring address, RAM, its output register, pixel
	reg   [8:0] ra;
	wire  [1:0] vq = vc[3:2] + vc[1:0];     // {vq, vc[1:0]}: 5 vc mod 16
	reg  [63:0] rq, rr;
	reg   [3:0] den;
	reg  [10:0] pc;
	assign de = den[3];
	always @(posedge clk_pix) begin
		ra  <= {vq, vc[1:0], 5'd0} + {1'b0, hc[10:3]};
		rq  <= ring[ra];
		rr  <= rq;
		den <= {den[2:0], !vc[10] && (!hc[10] || hc[9:8] == 2'b00)};
		pc  <= den[2] ? pc + 11'd1 : 11'd0;
		pix <= rr[{pc[2:0], 3'b000} +: 8];
		px  <= {1'b0, pc};
	end
endmodule
`default_nettype wire
