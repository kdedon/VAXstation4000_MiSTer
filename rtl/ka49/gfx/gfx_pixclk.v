// clk_pix for the graphics board, from 50 MHz.
//    direct = 0           95.00 MHz, what the scaler takes
//    direct = 1, hz72 = 0 118.98 MHz, 66.0 Hz in lines of 1696 clocks
//    direct = 1, hz72 = 1 130.81 MHz, 72.6 Hz
`default_nettype none
module gfx_pixclk (
	input  wire        clk_50,
	input  wire        direct, hz72,
	output wire        clk_pix, locked
);
	reg   [1:0] m;                          // each level goes into its own register first
	initial m = 2'd0;
	always @(posedge clk_50) m <= {direct, hz72};

	vxt_pixclk #(
		.MC0({8'd9, 8'd5}),  .K0(32'd2147483648), .M0I(9), .C0I(5), .F0("95.000000 MHz"), .VCO0("475.000000 MHz"), .K0S("2147483648"),
		.MC1({8'd9, 8'd4}),  .K1(32'd2226511046),
		.MC2({8'd10, 8'd4}), .K2(32'd1995785403)
	) u (.clk_50(clk_50), .sel(m[1] ? {m[0], !m[0]} : 2'd0), .clk_pix(clk_pix), .locked(locked));
endmodule
`default_nettype wire
