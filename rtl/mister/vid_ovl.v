// What the core draws over the picture, both in the lower right corner of 1280 x
// 1024: the keyboard's lights at the bottom (x 1118-1267, y 982-1015) and the
// board's LED code above them. The picture comes out ten clocks later, on or off.
`default_nettype none
module vid_ovl #(
	parameter CODE = 1                      // 0: without the LED code, four clocks earlier
) (
	input  wire        clk,
	input  wire        code_en, kbd_en,     // the enables, code and kbd: any clock
	input  wire  [7:0] code,
	input  wire  [3:0] kbd,                 // LK401: Hold, Lock, Compose, Wait
	input  wire  [7:0] r, g, b,
	input  wire        hs, vs, de,
	output wire  [7:0] r_o, g_o, b_o,
	output wire        hs_o, vs_o, de_o
);
	wire  [7:0] c_r, c_g, c_b;
	wire        c_hs, c_vs, c_de, l_hb;
	generate if (CODE != 0) begin : g_c
		led_code led_code
		(
			.clk(clk), .en(code_en), .v(code),
			.r(r), .g(g), .b(b), .hs(hs), .vs(vs), .de(de),
			.r_o(c_r), .g_o(c_g), .b_o(c_b), .hs_o(c_hs), .vs_o(c_vs), .de_o(c_de)
		);
	end else begin : g_nc
		assign {c_r, c_g, c_b, c_hs, c_vs, c_de} = {r, g, b, hs, vs, de};
	end endgenerate

	// each lamp by itself: they need not arrive together
	wire  [4:0] k;
	genvar i;
	generate for (i = 0; i < 5; i = i + 1) begin : g_k
		vxt_vid_sync u (.clk(clk), .d(i == 4 ? kbd_en : kbd[i & 3]), .q(k[i]));
	end endgenerate

	lk_led_ovl kbd_leds
	(
		.clk(clk), .ce_pix(1'b1), .en(k[4]), .pc(1'b0), .leds(k[3:0]),
		.r(c_r), .g(c_g), .b(c_b), .hs(c_hs), .vs(c_vs), .hblank(~c_de), .vblank(1'b0),
		.r_o(r_o), .g_o(g_o), .b_o(b_o), .hs_o(hs_o), .vs_o(vs_o), .hblank_o(l_hb), .vblank_o()
	);
	assign de_o = ~l_hb;
endmodule
`default_nettype wire
