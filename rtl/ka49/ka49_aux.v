// Longwords kept in DDRAM for the board: O-bits, cache tags, cache data. A write is
// answered at once and done later; the next request waits for it.
`default_nettype none
module ka49_aux #(
	parameter [28:0] BASE = 29'h0610_0000   // 64-bit words
) (
	input  wire        clk, rst,
	input  wire        go, we,              // go: one clock; the rest stands until ack
	input  wire [20:0] adr,                 // longword
	input  wire [31:0] dat,
	input  wire  [3:0] be,
	input  wire        sh,                  // shift rdat right
	output reg         ack,
	output reg  [31:0] rdat,

	input  wire        ddr_busy,
	output wire [28:0] ddr_addr,
	input  wire [63:0] ddr_dout,
	input  wire        ddr_dout_ready,
	output reg         ddr_rd, ddr_we,
	output wire [63:0] ddr_din,
	output wire  [7:0] ddr_be
);
	reg  [20:0] a;
	reg  [31:0] d;
	reg   [3:0] b;
	reg         want, wait_rd;
	wire        idle = !ddr_rd && !ddr_we && !wait_rd;
	assign ddr_addr = BASE + {9'd0, a[20:1]};
	assign ddr_din  = {2{d}};
	assign ddr_be   = a[0] ? {b, 4'h0} : {4'h0, b};
	always @(posedge clk) begin
		ack  <= 1'b0;
		want <= (want || go) && !idle;
		if ((want || go) && idle) begin
			a <= adr; d <= dat; b <= be;
			ddr_we <= we; ddr_rd <= !we;
			ack <= we;
		end
		if (ddr_we && !ddr_busy) ddr_we <= 1'b0;
		if (ddr_rd && !ddr_busy) begin ddr_rd <= 1'b0; wait_rd <= 1'b1; end
		if (wait_rd && ddr_dout_ready) begin
			wait_rd <= 1'b0; ack <= 1'b1;
			rdat <= a[0] ? ddr_dout[63:32] : ddr_dout[31:0];
		end
		if (sh) rdat <= {1'b0, rdat[31:1]};
		if (rst) begin want <= 1'b0; ack <= 1'b0; end
		// a transfer the DDRAM has taken ends as usual
		if (rst && !ddr_we && !ddr_rd && !wait_rd) begin ddr_we <= 1'b0; ddr_rd <= 1'b0; end
	end
	initial begin ddr_we = 1'b0; ddr_rd = 1'b0; wait_rd = 1'b0; want = 1'b0; ack = 1'b0; end
endmodule
`default_nettype wire
