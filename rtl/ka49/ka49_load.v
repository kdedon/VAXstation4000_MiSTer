// ROM download to DDRAM: the boot ROM (index 0 or 1), and the option ROM (40 or
// 2). Both images go in as they are: the option ROM's has a longword for each
// of its 16-bit words.
`default_nettype none
module ka49_load #(
	parameter [28:0] ROM_DW = 29'h061A_0000, OPT_DW = 29'h061B_0000
) (
	input  wire        clk,
	input  wire        ioctl_download,
	input  wire [15:0] ioctl_index,
	input  wire        ioctl_wr,
	input  wire [26:0] ioctl_addr,
	input  wire  [7:0] ioctl_dout,
	output wire        ioctl_wait,
	input  wire        ddr_busy,
	output reg         ddr_we,
	output reg  [28:0] ddr_addr,
	output wire [63:0] ddr_din,
	output reg   [7:0] ddr_be,

	output wire        busy,
	output reg         rom_ok, opt_ok
);
	wire        s_rom = ioctl_index[7:0] == 8'h00 || ioctl_index[5:0] == 6'd1;
	wire        s_opt = ioctl_index[7:0] == 8'h40 || ioctl_index[5:0] == 6'd2;
	wire        rom = ioctl_download && s_rom, opt = ioctl_download && s_opt;
	reg         rom_d, opt_d;
	initial begin ddr_we = 1'b0; rom_ok = 1'b0; opt_ok = 1'b0; rom_d = 1'b0; opt_d = 1'b0; end
	reg   [7:0] d;
	assign ddr_din = {8{d}};
	assign busy = rom || opt || ddr_we;
	assign ioctl_wait = ddr_we;
	always @(posedge clk) begin
		rom_d <= rom; opt_d <= opt;
		if (rom_d && !rom) rom_ok <= 1'b1;
		if (opt_d && !opt) opt_ok <= 1'b1;
		if (!ddr_busy) ddr_we <= 1'b0;
		if (ioctl_wr && !ioctl_wait && (rom || opt)) begin
			d <= ioctl_dout;
			ddr_we <= 1'b1;
			ddr_addr <= opt ? OPT_DW + {14'd0, ioctl_addr[17:3]} : ROM_DW + {13'd0, ioctl_addr[18:3]};
			ddr_be <= 8'd1 << ioctl_addr[2:0];
		end
	end
endmodule
`default_nettype wire
