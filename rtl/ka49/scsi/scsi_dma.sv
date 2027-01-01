// The board's side of SCSI DMA: address counter and direction (25C00000,
// 25C00004), the map (27000000) and the bytes' way to and from memory.
//
//   address <21:9> -> map entry -> page : <8:0> -> memory, a longword at a time
//
// To memory: bytes collect in w until a longword is full or flush. From
// memory: w holds the longword the address is in. An entry that is not valid,
// has bad parity or points beyond memory stops everything (bad pulses) until
// the address is written or clr.
`default_nettype none
module scsi_dma (
	input  wire        clk, rst,

	// registers: we, adr, be, dat stand from go to ack
	input  wire        go_map, go_adr,
	input  wire        we,
	input  wire [14:2] adr,
	input  wire  [3:0] be,
	input  wire [31:0] dat,
	output reg         ack,
	output wire [31:0] map_rd,
	output wire [31:0] adr_rd,

	input  wire        clr,                 // forget bytes under way and the error
	input  wire        w_v,                 // a byte to memory, taken when w_rdy
	input  wire  [7:0] w_d,
	output wire        w_rdy,
	input  wire        flush,               // until idle
	output wire        idle,                // every byte is in memory
	input  wire        r_req,               // bytes from memory wanted
	output wire        r_v,
	output wire  [7:0] r_d,
	input  wire        r_take,
	output reg         bad,

	// memory: strobe held until ack, then dropped
	output reg         d_stb,
	output wire        d_we,
	output wire [29:0] d_adr,
	output wire [31:0] d_dat,
	output wire  [3:0] d_sel,
	input  wire        d_ack, d_err,
	input  wire [31:0] d_rdat
);
	localparam [1:0] IDLE = 0, CHK = 1, BUS = 2, GAP = 3;
	reg   [1:0] st;
	reg  [21:0] a;
	reg         dir;
	reg  [31:0] w;
	reg   [3:0] wb;                         // bytes of w to write
	reg         full, have, stop;

	// ------------------------------------------------------------ the map
	// written 31 valid, 30 bad parity, 17:0 page; read 28 parity, 27 valid,
	// 26:9 page. A write reads first. The CPU's references, the address
	// register's too, wait for a DMA reference under way
	(* ramstyle = "M10K, no_rw_check" *) reg [19:0] map [0:8191];
	reg  [19:0] mq;
	reg         mp, ap, m1;
	wire        mgo = mp && st == IDLE;
	wire [12:0] ma = mp || m1 ? adr : a[21:9];
	always @(posedge clk) begin
		if (m1 && we) map[ma] <= {be[3] ? dat[31:30] : mq[19:18], be[2] ? dat[17:16] : mq[17:16],
		                          be[1] ? dat[15:8] : mq[15:8], be[0] ? dat[7:0] : mq[7:0]};
		if (st == IDLE || st == GAP) mq <= map[ma];
`ifdef CHECK
		if (m1 && we) mq <= $random;
`endif
	end
	assign map_rd = {3'd0, ~^{mq[19], mq[17:0]} ^ mq[18], mq[19], mq[17:0], 9'd0};
	assign adr_rd = {10'd0, a[21:1], adr[2] ? dir : a[0]};
	wire        ago = ap && st == IDLE;

	// ------------------------------------------------------------ longwords
	wire        wr   = full || flush && wb != 4'd0;
	wire        need = (wr || r_req && !have) && !stop && !clr && !mp && !m1 && !ap;
	wire        w_go = w_v && w_rdy;
	assign      w_rdy = !full && st == IDLE && !stop;
	assign      idle = !full && wb == 4'd0 && st == IDLE;
	assign      r_v = have;
	assign      r_d = w[{a[1:0], 3'd0} +: 8];
	reg         bwe;
	assign      d_we  = bwe;
	assign      d_adr = {3'd0, mq[17:0], a[8:2], 2'b00};
	assign      d_dat = w;
	assign      d_sel = bwe ? wb : 4'hF;
	always @(posedge clk) begin
		bad <= 1'b0;
		ack <= m1 || ago;
		if (go_adr) ap <= 1'b1;
		if (ago) ap <= 1'b0;
		if (go_map) mp <= 1'b1;
		if (mgo) mp <= 1'b0;
		m1 <= mgo;
		case (st)
		IDLE: if (need) begin st <= CHK; bwe <= wr; end
		CHK: begin
			if (clr) st <= IDLE;
			else if (mq[19] && !mq[18]) begin d_stb <= 1'b1; st <= BUS; end
			else                   begin stop <= 1'b1; bad <= 1'b1; st <= IDLE; end
		end
		BUS: if (d_ack) begin
			d_stb <= 1'b0; st <= GAP;
			if (d_err)    begin stop <= 1'b1; bad <= 1'b1; end
			else if (bwe) begin wb <= 4'd0; full <= 1'b0; if (full) a <= a + 22'd1; end
			else          begin w <= d_rdat; have <= 1'b1; end
		end
		default: st <= IDLE;
		endcase
		// the address stays in a full longword until it is written
		if (w_go) begin
			w[{a[1:0], 3'd0} +: 8] <= w_d;
			wb[a[1:0]] <= 1'b1;
			if (a[1:0] == 2'd3) full <= 1'b1; else a <= a + 22'd1;
		end
		if (r_take) begin a <= a + 22'd1; if (a[1:0] == 2'd3) have <= 1'b0; end
		if (ago && we) begin
			if (adr[2]) begin if (be[0]) dir <= dat[0]; end
			else begin
				if (be[0]) a[7:0]   <= dat[7:0];
				if (be[1]) a[15:8]  <= dat[15:8];
				if (be[2]) a[21:16] <= dat[21:16];
			end
		end
		if (clr && st != BUS || ago && we && !adr[2] || rst) begin
			stop <= 1'b0; full <= 1'b0; wb <= 4'd0; have <= 1'b0;
		end
		if (rst) begin st <= IDLE; d_stb <= 1'b0; mp <= 1'b0; ap <= 1'b0; m1 <= 1'b0; ack <= 1'b0; a <= 22'd0; dir <= 1'b0; end
	end
endmodule
`default_nettype wire
