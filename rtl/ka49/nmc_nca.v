// Registers of the memory controller (NMC, 21018000) and of the I/O adapter
// (NCA, 21020000), and the hard error request. One clock from go to ack.
`default_nettype none
module nmc_nca (
	input  wire        clk, rst,
	input  wire        go_nmc, go_nca, we,
	input  wire  [4:0] n,                   // longword
	input  wire [31:0] dat,
	input  wire  [3:0] be,
	output reg         ack,
	output reg  [31:0] rdat,

	// failed references: I/O read, I/O write, memory read, memory write
	input  wire        e_iord, e_iowr, e_mrd, e_mwr,
	input  wire [29:0] e_adr,
	input  wire        cache_on,            // CCTL<0>
	output reg         harderr,
	input  wire        harderr_ack,
	output wire  [8:0] obit_seg             // MOAMR<14:6>
);
	reg  [31:0] memcon [0:7];
	reg  [31:0] mear, mesr, mmcdsr, cesr;
	reg  [16:0] moamr;
	reg  [15:0] cmcdsr;
	reg  [29:0] cioear2;
	assign obit_seg = moamr[14:6];
	wire [31:0] m = {{8{be[3]}}, {8{be[2]}}, {8{be[1]}}, {8{be[0]}}};
	wire [31:0] w1 = dat & m;
	// refresh and MEMCON are only kept: the memory is the SDRAM controller's
	localparam [31:0] MMC_RW = 32'hFFFE01E2; // not the check bits read, nor what clears itself
	integer i;
	always @(posedge clk) begin
		ack <= (go_nmc || go_nca) && !rst;
		if (go_nmc) begin
			casez (n)
			5'b00???: rdat <= memcon[n[2:0]];
			5'b01???: rdat <= 32'hFFFFFFFF;           // MEMSIG: no signature
			// no error: the last access, which is this one
			5'h10:    rdat <= mesr[20] ? mear : 32'h18406010;
			5'h11:    rdat <= mesr;
			5'h12:    rdat <= mmcdsr;
			5'h13:    rdat <= {15'd0, moamr};
			default:  rdat <= 32'd0;
			endcase
			if (we) casez (n)
			5'b00???: memcon[n[2:0]] <= memcon[n[2:0]] & ~m | w1;
			5'h11:    mesr <= mesr & ~(w1 & 32'hFFF00FFF);
			5'h12:    mmcdsr <= mmcdsr & ~(m & MMC_RW) | w1 & MMC_RW;
			5'h13:    moamr <= moamr & ~m[16:0] | w1[16:0];
			default: ;
			endcase
		end
		if (go_nca) begin
			case (n)
			5'd0:    rdat <= cesr;
			5'd1:    rdat <= {16'd0, cmcdsr};
			5'd5:    rdat <= {2'd0, cioear2};
			default: rdat <= 32'd0;
			endcase
			if (we) case (n)
			5'd0:    cesr <= cesr & ~w1;
			5'd1:    cmcdsr <= cmcdsr & ~m[15:0] | w1[15:0];
			default: ;
			endcase
		end
		if (harderr_ack || !cesr[31] && !mesr[31]) harderr <= 1'b0;
		if (e_iord || e_iowr) begin
			cesr <= cesr | 32'h80008000;
			cioear2 <= {e_iowr && cache_on, e_adr[28:0]};
		end
		if (e_mrd || e_mwr) begin
			mesr <= mesr | (e_mwr ? 32'hC0100000 : 32'h80100000);
			mear <= {4'd0, e_adr[29:2] + (e_mwr ? 28'd6 : 28'd1)};
		end
		if (e_iowr || e_mwr) harderr <= 1'b1;
		if (rst) begin
			for (i = 0; i < 8; i = i + 1) memcon[i] <= 32'd0;
			mesr <= 32'd0; mear <= 32'd0; mmcdsr <= 32'h08942E00; moamr <= 17'd0;
			cesr <= 32'd0; cmcdsr <= 16'hF00B; cioear2 <= 30'd0; harderr <= 1'b0;
		end
	end
endmodule
`default_nettype wire
