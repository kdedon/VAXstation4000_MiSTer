// The board's eight LEDs as two hexadecimal digits in the picture's lower right
// corner, 64 lines up. The picture comes out four clocks later.
`default_nettype none
module led_code #(
	parameter [10:0] W = 11'd1280, H = 11'd1024
) (
	input  wire        clk,
	input  wire        en,                  // en, v: any clock
	input  wire  [7:0] v,
	input  wire  [7:0] r, g, b,
	input  wire        hs, vs, de,
	output reg   [7:0] r_o, g_o, b_o,
	output reg         hs_o, vs_o, de_o
);
	// a box of 64 x 64: digits of 3 x 5 dots of 8 x 8 pixels
	localparam [10:0] BX = W - 11'd64, BY = H - 11'd128;
	function [14:0] font(input [3:0] n);        // rows from the top, left dot first
		case (n)
			4'h0: font = 15'b111_101_101_101_111;
			4'h1: font = 15'b010_110_010_010_111;
			4'h2: font = 15'b111_001_111_100_111;
			4'h3: font = 15'b111_001_111_001_111;
			4'h4: font = 15'b101_101_111_001_001;
			4'h5: font = 15'b111_100_111_001_111;
			4'h6: font = 15'b111_100_111_101_111;
			4'h7: font = 15'b111_001_001_001_001;
			4'h8: font = 15'b111_101_111_101_111;
			4'h9: font = 15'b111_101_111_001_111;
			4'hA: font = 15'b111_101_111_101_101;
			4'hB: font = 15'b100_100_111_101_111;
			4'hC: font = 15'b111_100_100_100_111;
			4'hD: font = 15'b001_001_111_101_111;
			4'hE: font = 15'b111_100_111_100_111;
			default: font = 15'b111_100_111_100_100;
		endcase
	endfunction

	reg  [8:0] s1, s2, s3, q;
	reg [10:0] x, y;
	reg        de_q, box, box2, on, hs1, hs2, hs3, vs1, vs2, vs3, de1, de2, de3;
	reg [14:0] f;
	reg  [3:0] dot;                         // 0 to 14, 15: none
	reg [23:0] c1, c2, c3;
	wire [2:0] col = x[5:3], row = y[5:3];
	initial begin s1 = 9'd0; s2 = 9'd0; s3 = 9'd0; q = 9'd0; x = 11'd0; y = 11'd0; de_q = 1'b0; end
	always @(posedge clk) begin
		s1 <= {en, v}; s2 <= s1; s3 <= s2;
		if (vs && s2 == s3) q <= s2;        // a change may arrive bit by bit
		de_q <= de;
		x <= de ? x + 11'd1 : 11'd0;
		if (vs) y <= 11'd0; else if (de_q && !de) y <= y + 11'd1;
		// 1
		box <= q[8] && x[10:6] == BX[10:6] && y[10:6] == BY[10:6];
		f   <= font(col[2] ? q[3:0] : q[7:4]);
		dot <= col[1:0] == 2'd3 || row == 3'd0 || row > 3'd5 ? 4'd15 : 4'd14 - ({1'b0, row - 3'd1} * 4'd3 + {2'd0, col[1:0]});
		{c1, hs1, vs1, de1} <= {r, g, b, hs, vs, de};
		// 2
		box2 <= box;
		on   <= dot != 4'd15 && f[dot];
		{c2, hs2, vs2, de2} <= {c1, hs1, vs1, de1};
		// 3
		c3 <= box2 && de2 ? (on ? 24'hFF6000 : 24'h181818) : c2;
		{hs3, vs3, de3} <= {hs2, vs2, de2};
		{r_o, g_o, b_o, hs_o, vs_o, de_o} <= {c3, hs3, vs3, de3};
	end
endmodule
`default_nettype wire
