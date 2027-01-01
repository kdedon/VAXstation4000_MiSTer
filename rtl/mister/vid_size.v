// The size of the 1280 x 1024 picture on HDMI. V-Integer: one output pixel per
// pixel where the output has room for it (1080p does), else as Normal.
`default_nettype none
module vid_size
(
	input  wire  [1:0] ar,          // 0 original, 1 full screen, 2-3 custom
	input  wire        normal,      // 1: as large as fits
	input  wire [11:0] hdmi_width,
	input  wire [11:0] hdmi_height,
	output wire [12:0] arx,         // bit 12: a size in pixels, else a ratio
	output wire [12:0] ary
);
wire exact = !normal && hdmi_width >= 12'd1280 && hdmi_height >= 12'd1024;
assign arx = (ar != 2'd0) ? {11'd0, ar - 2'd1} : exact ? {1'b1, 12'd1280} : 13'd5;
assign ary = (ar != 2'd0) ? 13'd0              : exact ? {1'b1, 12'd1024} : 13'd4;
endmodule
`default_nettype wire
