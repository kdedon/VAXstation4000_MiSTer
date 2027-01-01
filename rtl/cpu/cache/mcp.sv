// Paths that have two clocks of clk to settle. ph is high in the second clock
// of each half-rate clock. For synthesis these are wires; with CHECK they
// carry noise whenever the path may not have settled yet.
`default_nettype none
// from the half rate: may only be used at the end of the second clock
module mcp_in #(parameter W = 1) (
	input  wire         clk, ph,
	input  wire [W-1:0] d,
	output wire [W-1:0] q
);
`ifdef CHECK
	reg [W-1:0] r;
	always @(posedge clk) r <= W'({$urandom, $urandom, $urandom, $urandom});
	assign q = ph ? d : r;
`else
	assign q = d;
`endif
endmodule
// to the half rate: what changes in the middle of its clock may not be used at the end
module mcp_out #(parameter W = 1) (
	input  wire         clk, ph,
	input  wire [W-1:0] d,
	output wire [W-1:0] q
);
`ifdef CHECK
	reg [W-1:0] r, dq;
	always @(posedge clk) begin r <= W'({$urandom, $urandom, $urandom, $urandom}); dq <= d; end
	assign q = ph ? d ^ (r & (d ^ dq)) : d;
`else
	assign q = d;
`endif
endmodule
`default_nettype wire
