// 8 to 48 kHz: six outputs for each input, through a low-pass of 96 taps that
// keeps the images above 4.6 kHz 40 dB down. One multiplier, 16 clocks a sample.
`default_nettype none
module snd_fir #(
	parameter COEF = "rtl/ka49/snd/snd-fir.hex"
) (
	input  wire               clk,
	input  wire               rst,
	input  wire               tick,         // 48 kHz
	input  wire               first,        // with tick: the first of six, takes d
	input  wire signed [15:0] d,
	output reg  signed [15:0] q
);
	(* ramstyle = "logic" *) reg signed [14:0] coef [0:63];
	initial $readmemh(COEF, coef);
	(* ramstyle = "MLAB, no_rw_check" *) reg signed [15:0] hist [0:15];

	reg         [3:0] wp;                   // the newest
	reg         [2:0] ph;
	reg         [6:0] i;                    // tap: ph, ph + 6 ...
	reg         [3:0] rp;
	reg               go, run, v1, v2, done;
	wire        [5:0] ix = ~i[5:0] - 6'd32; // 95 - i
	wire              up = i >= 7'd48;
	reg signed [15:0] x1;
	reg signed [14:0] c1;
	reg signed [30:0] p;                    // expect: one DSP block
	reg signed [32:0] acc;
	wire signed [18:0] r = acc[32:14];
	always @(posedge clk) begin
		if (tick && first) hist[wp + 4'd1] <= d;
		go <= tick;
		if (tick) begin
			if (first) wp <= wp + 4'd1;
			ph <= first ? 3'd0 : ph + 3'd1;
		end
		if (go) begin run <= 1'b1; i <= {4'd0, ph}; rp <= wp; end
		else if (run) begin
			i <= i + 7'd6; rp <= rp - 4'd1;
			if (i >= 7'd90) run <= 1'b0;
		end
		x1 <= hist[rp]; c1 <= coef[up ? ix : i[5:0]]; v1 <= run;
		p <= x1 * c1; v2 <= v1;
		if (go) acc <= 33'sd8192; else if (v2) acc <= acc + {{2{p[30]}}, p};
		done <= v2 && !v1;
		if (done) q <= r[18:15] == {4{r[18]}} ? r[15:0] : {r[18], {15{!r[18]}}};
		if (rst) begin go <= 1'b0; run <= 1'b0; v1 <= 1'b0; v2 <= 1'b0; done <= 1'b0; q <= 16'sd0; end
	end
endmodule
`default_nettype wire
