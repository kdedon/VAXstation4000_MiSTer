// Which pages has code been fetched from since the instruction cache was last
// emptied, and has one of them been written? One bit for each 2^UG bytes of
// memory, in two banks: emptying the cache changes to the clean one, and the
// other is cleared meanwhile. If that has not ended, the bank stays: its bits
// may be too many, never too few.
//
// A page is marked before the line is read, so a store that the read misses
// finds the mark.
`default_nettype none
module code_pages #(
	parameter RX = 27,                      // log2 bytes of memory
	parameter UG = 11
) (
	input  wire         clk,
	input  wire         rst,
	input  wire         mark,               // a line is asked for
	input  wire  [29:4] m_pa,
	input  wire         s_we,               // stores, by quadword: the pipeline's
	input  wire  [26:0] s_qa,
	input  wire         o_we,               // everybody else's
	input  wire  [26:0] o_qa,
	input  wire         flush,              // the cache is emptied
	output reg          dirty               // code may have changed
);
	localparam W = RX - UG;
	(* ramstyle = "M10K, no_rw_check" *) reg m [0:(2<<W)-1];
	reg         q, now, bk, clr, boot, we, wd, la_v, q_v, la_b, o_v;
	reg   [W:0] wa;
	reg [W-1:0] cp, la, o_a;
	always @(posedge clk) begin
		if (we) m[wa] <= wd;
		q <= m[{la_b, la}]; now <= we && wd && wa == {la_b, la};   // marked at this very edge: q is not defined
`ifdef CHECK
		if (we && wa == {la_b, la}) q <= 1'($urandom);
`endif
	end
	always @(posedge clk) begin
		we <= mark || clr; wd <= mark; wa <= mark ? {bk, m_pa[RX-1:UG]} : {!bk, cp};
		if (clr && !mark) begin cp <= cp + 1'b1; if (&cp) clr <= 1'b0; end
		// one is looked up at a time, the pipeline's first
		la_v <= s_we || o_v; la_b <= bk; la <= s_we ? s_qa[RX-4:UG-3] : o_a; q_v <= la_v;
		if (o_we) o_a <= o_qa[RX-4:UG-3];
		o_v <= o_we || o_v && s_we;
		if (flush) begin
			dirty <= 1'b0;
			if (!clr) begin bk <= !bk; clr <= 1'b1; end
		end
		if (q_v && (q || now) || o_we && o_v && s_we || boot) dirty <= 1'b1;
		if (boot && !clr) boot <= 1'b0;
		if (rst) begin bk <= 1'b0; clr <= 1'b1; cp <= 0; boot <= 1'b1; dirty <= 1'b1; la_v <= 1'b0; q_v <= 1'b0; o_v <= 1'b0; end
	end
endmodule
`default_nettype wire
