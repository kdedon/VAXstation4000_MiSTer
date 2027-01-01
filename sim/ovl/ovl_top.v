// The core's raster, a test picture and the overlays
module ovl_top (
	input  wire        clk, direct, code_en, kbd_en,
	input  wire  [7:0] code,
	input  wire  [3:0] kbd,
	input  wire  [7:0] r, g, b,
	output wire        hs, vs, de,
	output wire  [7:0] r_o, g_o, b_o,
	output wire        hs_o, vs_o, de_o
);
	gfx_scan scan (.clk(clk), .rst(1'b0), .vbf(1'b0), .run(1'b0), .lego(1'b0), .iw_ack(1'b0), .busy(1'b1), .rdy(1'b0), .last(1'b0),
		.clk_pix(clk), .direct(direct), .de(de), .hs(hs), .vs(vs));
	vid_ovl ovl (.*);
endmodule
