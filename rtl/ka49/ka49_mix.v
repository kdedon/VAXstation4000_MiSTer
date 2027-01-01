// The machine's sound: the keyboard's bell, the sound chip and the CD at the
// menu's levels, added and limited. Two clocks.
//
//   vol_bell   0 normal, 1 low (-12 dB), 2 off, 3 high (+6 dB)
//   vol_cd     0 -12 dB, 1 -6 dB, 2 0 dB, 3 -18 dB
`default_nettype none
module ka49_mix (
	input  wire        clk,
	input  wire  [1:0] vol_bell, vol_cd,
	input  wire signed [15:0] bell,        // at most a quarter of full scale
	input  wire signed [15:0] snd, cd_l, cd_r,
	output reg  signed [15:0] l, r
);
	wire  [1:0] sh = vol_cd == 2'd3 ? 2'd3 : 2'd2 - vol_cd;
	reg  signed [15:0] b, s, cl, cr;
	wire signed [17:0] ml = b + s + cl, mr = b + s + cr;
	always @(posedge clk) begin
		case (vol_bell)
			2'd0:    b <= bell;
			2'd1:    b <= bell >>> 2;
			2'd2:    b <= 16'sd0;
			default: b <= bell <<< 1;
		endcase
		s <= snd; cl <= cd_l >>> sh; cr <= cd_r >>> sh;
		l <= ml[17:15] == {3{ml[17]}} ? ml[15:0] : {ml[17], {15{!ml[17]}}};
		r <= mr[17:15] == {3{mr[17]}} ? mr[15:0] : {mr[17], {15{!mr[17]}}};
	end
endmodule
`default_nettype wire
