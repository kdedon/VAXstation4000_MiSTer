// Lines of the boot ROM from DDRAM for the cache's ROM port. clk100 and clk are
// from one PLL, edges aligned.
`default_nettype none
module ka49_xrom #(
	parameter        LB = 2,                // quadwords in a line: 1 << LB
	parameter [28:0] ROM_DW = 29'h061A_0000 // byte 0 of the image, 20040000
) (
	input  wire        clk, clk100, rst,    // rst: of the CPU, clk
	input  wire        x_req,               // clk100, up to x_v
	input  wire [19:3] x_a,
	output reg         x_v,
	output reg  [63:0] x_d,

	input  wire        ddr_busy,            // clk
	output reg         ddr_rd,
	output wire [28:0] ddr_addr,
	output wire  [7:0] ddr_burstcnt,
	input  wire        ddr_dout_ready,
	input  wire [63:0] ddr_dout
);
	assign ddr_burstcnt = 8'd1 << LB;
	reg  [16:0] a;
	assign ddr_addr = ROM_DW + {12'd0, a} - 29'h8000;   // x_a = 40000 is byte 0
	reg         req_q, done, busy, drop;
	reg  [LB:0] left;
	reg         tog;                        // changes with each quadword
	reg  [63:0] q;
	initial begin ddr_rd = 1'b0; req_q = 1'b0; done = 1'b0; busy = 1'b0; drop = 1'b0; tog = 1'b0; left = 0; end
	always @(posedge clk) begin
		req_q <= x_req;
		if (!req_q) done <= 1'b0;
		if (!busy) begin
			if (req_q && x_req && !done && !rst) begin
				busy <= 1'b1; ddr_rd <= 1'b1; a <= x_a; left <= (1 << LB); drop <= 1'b0;
			end
		end else begin
			if (rst) drop <= 1'b1;
			if (ddr_rd && !ddr_busy) ddr_rd <= 1'b0;
			if (ddr_dout_ready) begin
				q <= ddr_dout;
				if (!drop && !rst) tog <= !tog;
				left <= left - 1'b1;
				if (left == 1) begin busy <= 1'b0; done <= !drop && !rst; end
			end
		end
		if (rst) done <= 1'b0;
	end
	reg         tog_q, rst_q;
	wire        x_ld = tog != tog_q;        // not at the edge that changes q
	initial begin tog_q = 1'b0; x_v = 1'b0; rst_q = 1'b1; end
	always @(posedge clk100) begin
		rst_q <= rst;
		tog_q <= tog;
		x_v <= x_ld && !rst_q && !rst;
		if (x_ld) x_d <= q;
	end
endmodule
`default_nettype wire
