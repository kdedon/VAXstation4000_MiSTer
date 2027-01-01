// The second-level cache as software tests it with force hit: 256 KB of data and
// 8 check bits a quadword, in the board's store. Main memory has no part in it.
//
// Store, in longwords:
//   110000  data
//   120000  a quadword's check bits, or <8>: they were made right, whatever they are
//
// write: the check bits, then the longword
// read:  the check bits of the last quadword of the block, which is read in
//        wraparound order; unless right, that quadword, for the syndrome; then
//        the longword asked for
`default_nettype none
module ka49_bcache (
	input  wire        clk, rst,
	input  wire        go, we,              // go: one clock; the rest stands until the answer
	input  wire [17:2] a,
	input  wire        syn_on,              // reads load the syndrome
	output reg   [7:0] syn,
	output wire        busy,                // the store's answer is not the CPU's
	output wire        chk,                 // the store's data is the check bits

	output reg         s_go,
	output wire [20:0] s_adr,
	input  wire        s_ack,
	output reg         s_sh,                // shift the data read right
	input  wire  [8:0] s_rdat
);
	localparam [1:0] DATA = 2'd0, CHK = 2'd1, QUAD = 2'd2;
	reg   [1:0] st;
	reg   [5:0] n;                          // bit of the quadword
	wire [17:3] qa = {a[17:5], we ? a[4:3] : a[4:3] - 2'd1};
	assign busy = st != DATA;
	assign chk = st == CHK;
	assign s_adr = chk ? {6'h24, qa} : busy ? {5'h11, qa, n[5]} : {5'h11, a};

	// which check bits a data bit counts in; 3 and 7 have odd parity
	localparam [63:0] H0 = 64'h0757B44C3BB7C88B, H1 = 64'h1BBDD222D55D2445, H2 = 64'h0CEA6991EEEA133E, H3 = 64'h3F8F888888848FF2,
	                  H4 = 64'h46164BBE1228E9AF, H5 = 64'h89292DDB4112B65F, H6 = 64'hF0BFEE1D24B120FD, H7 = 64'hEFF0F0F000F0F0F0;
	localparam [7:0] ODD = 8'h88, ADR = 8'h37;   // ADR: those the address's parity counts in
	wire  [7:0] col = {H7[n], H6[n], H5[n], H4[n], H3[n], H2[n], H1[n], H0[n]};
	always @(posedge clk) begin
		s_go <= 1'b0;
		if (go) begin s_go <= 1'b1; st <= we || syn_on ? CHK : DATA; end
		if (s_ack) case (st)
			CHK: begin
				s_go <= 1'b1; st <= we || s_rdat[8] ? DATA : QUAD;
				if (!we) syn <= s_rdat[8] ? 8'd0 : s_rdat[7:0] ^ ODD ^ (ADR & {8{^qa}});
			end
			QUAD: s_sh <= 1'b1;
			default: ;
		endcase
		if (s_sh) begin
			syn <= syn ^ (col & {8{s_rdat[0]}});
			n <= n + 6'd1;
			if (&n[4:0]) begin s_sh <= 1'b0; s_go <= 1'b1; if (n[5]) st <= DATA; end
		end
		if (rst) begin s_go <= 1'b0; s_sh <= 1'b0; st <= DATA; n <= 6'd0; end
	end
endmodule
`default_nettype wire
