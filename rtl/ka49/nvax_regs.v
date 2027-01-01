// The NVAX processor registers the CPU does not keep: longwords at
// 21000000 + 4n (microcode, mtpr_x). Most only remember what is written; the
// error registers take what the board reports. One clock from go to ack, more
// after a reset.
`default_nettype none
module nvax_regs (
	input  wire        clk, rst,
	input  wire        go, we,              // one clock; the rest stands from the clock before
	input  wire  [7:0] n,
	input  wire [31:0] dat,
	output reg         ack,
	output reg         none,                // with ack: no such register
	output reg  [31:0] rdat,

	// the CPU's own registers as they are written
	input  wire        ipr_we,
	input  wire  [6:0] ipr_adr,
	input  wire [31:0] ipr_dat,
	input  wire        iccs_ie,

	// failed references: I/O read, memory read, memory write
	input  wire        e_iord, e_mrd, e_mwr,
	input  wire [29:0] e_adr,
	output wire [31:0] cctl_o,
	output wire [31:0] bcdecc_o,
	input  wire [31:0] bcedecc
);
	// ---- what a register does: bits kept, bits cleared by writing a one,
	// value at reset (also of the bits that do not exist)
	reg         ex;
	reg  [31:0] rw, w1c, rv;
	always @* begin
		ex = 1'b1; rw = 32'd0; w1c = 32'd0; rv = 32'd0;
		casez (n)
		8'h0E: rw = 32'h000000FF;                       // CPUID
		8'h3E: ;                                        // SID
		8'h44: ;                                        // clear write buffers
		8'h7A: ;                                        // INTSYS
		8'h7B: rw = 32'hFFFFFFFF;                       // PMFCNT
		8'h7C: rw = 32'h1F801300;                       // PCSCR
		8'h7D: begin rw = 32'hFFFFFFEF; w1c = 32'h00000010; end // ECR
		8'h7E, 8'h7F: ;                                 // MTBTAG, MTBPTE
		8'hA0: ;                                        // CCTL, below
		8'hA2: ;                                        // BCDECC, below
		8'hA3, 8'hA6, 8'hAE: w1c = 32'hFFFFFFFF;        // BCETSTS, BCEDSTS, NESTS
		8'hA4, 8'hA5, 8'hA7, 8'hA8: ;                   // BCETIDX, BCETAG, BCEDIDX, BCEDECC
		8'hAB, 8'hAC: ;                                 // CEFADR, CEFSTS, below
		8'hB0, 8'hB4, 8'hB6, 8'hB8: ;                   // NEOADR, NEDATHI, NEDATLO, NEICMD
		8'hB2: rv = 32'h0000FF14;                       // NEOCMD
		8'hD0, 8'hD1, 8'hD2: rw = 32'hFFFFFFFF;         // VMAR, VTAG, VDATA
		8'hD3: rw = 32'h00000001;                       // ICSR
		8'hD4: begin rw = 32'hFFFFFFDF; rv = 32'hECC80004; end // BPCR
		8'hD6, 8'hD7: ;                                 // BPC, BPCUNW
		8'hE0, 8'hE1, 8'hE2, 8'hE3, 8'hE4, 8'hE5, 8'hE6: ; // copies of 8-D, 38
		8'hE7: rw = 32'h00000001;                       // PAMODE
		8'hE8, 8'hE9, 8'hEA, 8'hEC: ;                   // MMEADR, MMEPTE, MMESTS, TBADR
		8'hED: rv = 32'h800001D0;                       // TBSTS
		8'hF2: ;                                        // PCADR
		8'hF4: rv = 32'hFFFFF800;                       // PCSTS
		8'hF8: begin rw = 32'h000001FF; rv = 32'hFFFFFC00; end // PCCTL
		default: ex = 1'b0;
		endcase
	end

	// ---- the store, as the difference from the reset value
	(* ramstyle = "M10K, no_rw_check" *) reg [31:0] m [0:255];
	reg  [31:0] q;
	reg   [8:0] clr;                        // after a reset: the entry being cleared
	reg         pend;
	reg         s_we, s_sel;
	reg   [7:0] s_a;
	reg  [31:0] s_d;
	wire [31:0] v = q ^ rv;
	wire        run = (go || pend) && clr[8];
	reg         cp_v;                       // a copy waits for the store
	reg   [7:0] cp_a;
	reg  [31:0] cp_d;
	wire        cp = ipr_we && (ipr_adr[6:3] == 4'd1 && ipr_adr[2:0] < 3'd6 || ipr_adr == 7'h38);
	initial begin clr = 9'd0; cp_v = 1'b0; end
	always @(posedge clk) q <= m[n];
	always @(posedge clk) if (s_we) m[s_a] <= s_d;
	always @(posedge clk) begin
		pend <= (go || pend) && !clr[8] && !rst;
		s_we <= 1'b0;
		if (rst) begin clr <= 9'd0; cp_v <= 1'b0; end
		else if (!clr[8]) begin
			clr <= clr + 9'd1;
			s_we <= 1'b1; s_a <= clr[7:0]; s_d <= 32'd0;
		end else if (run && we && (rw != 0 || w1c != 0)) begin
			s_we <= 1'b1; s_a <= n;
			s_d <= (dat & rw | v & ~rw & ~(dat & w1c)) ^ rv;
		end else if (cp_v) begin
			s_we <= 1'b1; s_a <= cp_a; s_d <= cp_d;
			cp_v <= 1'b0;
		end
		if (cp) begin
			cp_v <= 1'b1; cp_a <= ipr_adr[5] ? 8'hE6 : {5'h1C, ipr_adr[2:0]}; cp_d <= ipr_dat;
		end
	end

	// ---- those the board writes or uses
	reg  [31:0] cctl, bcdecc, cefadr, cefsts;
	reg   [6:0] pcs;                        // PCSCR<28:24>, <23>, <9>
	reg  [14:0] sisr;
	always @(posedge clk) begin
		if (ipr_we && ipr_adr == 7'h15) sisr <= ipr_dat[15:1];
		if (run && we) case (n)
			8'h7C: pcs <= {dat[28:23], dat[9]};
			8'hA0: cctl <= {cctl[31] && !dat[31], dat[30:0]};
			8'hA2: bcdecc <= dat;
			8'hAC: cefsts[4:0] <= cefsts[4:0] & ~dat[4:0];
			default: ;
		endcase
		if (e_iord || e_mrd || e_mwr) begin
			cefadr <= {{2{e_iord}}, e_adr[29:5], 5'd0};
			cefsts <= e_iord ? 32'h0001920A : e_mrd ? 32'h0000020A : 32'h0000018A;
		end
		if (e_mwr) cctl[31] <= 1'b1;
		if (rst) begin
			cctl <= 32'd0; bcdecc <= 32'd0; cefadr <= 32'd0; cefsts <= 32'h00007FE0;
			pcs <= 7'd0; sisr <= 15'd0;
		end
	end
	assign cctl_o = cctl;
	assign bcdecc_o = bcdecc;

	always @(posedge clk) begin
		ack  <= run && !rst;
		none <= !ex;
		case (n)
		8'h3E: rdat <= {8'h13, 10'd0, pcs[0] ? {pcs[6:2], pcs[1]} : 6'd0, 8'h02};
		8'h7A: rdat <= {16'd0, sisr, iccs_ie};
		8'hA0: rdat <= cctl;
		8'hA8: rdat <= bcedecc;
		8'hAB: rdat <= cefadr;
		8'hAC: rdat <= cefsts;
		default: rdat <= v;
		endcase
	end
endmodule
`default_nettype wire
