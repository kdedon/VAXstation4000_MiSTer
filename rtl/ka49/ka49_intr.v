// Interrupts of the KA49: INT_REQ, INT_MSK (25C00008, 25C0000C) and the
// vectors. A device's bit is set when its request rises and cleared by the
// acknowledge or by software; bit 1, SCSI, also when the chip withdraws its
// interrupt, or a poll after a chip reset would find the old one. Bit 3, the
// serial lines, has a request of its own for each direction, which counts only
// while the chip asserts it.
//
// The CPU names the level it takes (lvl), reads vec and sends the vector it
// got back with ack.
`default_nettype none
module ka49_intr (
	input  wire        clk, rst,
	input  wire        we_msk, we_clr,
	input  wire  [7:0] dat,
	output reg   [7:0] msk,
	output wire  [7:0] req,
	input  wire  [7:0] dev,                 // requests; [3] unused
	input  wire        dz_rx, dz_tx,
	input  wire        sc_gone,

	input  wire        harderr, timer, sgec,
	input  wire [15:0] sgec_vec,
	output reg   [4:0] ipl,                 // 0: no request
	output reg  [15:0] vec,
	input  wire  [4:0] lvl,
	input  wire        ack,
	input  wire [15:0] avec,
	output wire        harderr_ack, timer_ack, sgec_ack
);
	// <8> transmit, <3> receive
	reg   [8:0] r, dq;
	wire  [8:0] d = {dz_tx, dev[7:4], dz_rx, dev[2:0]};
	assign req = {r[7:4], r[3] || r[8], r[2:0]};
	wire  [8:0] on = r & {msk[3], msk} & {dz_tx, 4'hF, dz_rx, 3'h7};
	wire        a15 = ack && lvl == 5'h15;
	reg   [8:0] clr;
	reg  [15:0] v15;
	assign harderr_ack = ack && lvl == 5'h1D;
	assign timer_ack   = ack && lvl == 5'h16;
	assign sgec_ack    = ack && lvl == 5'h14;
	always @* begin
		// highest bit first; receive before transmit
		v15 = on[7] ? 16'h0164 : on[6] ? 16'h0160 : on[5] ? 16'h015C : on[4] ? 16'h0158 :
		      on[3] ? 16'h0150 : on[8] ? 16'h0154 : on[2] ? 16'h014C : on[1] ? 16'h0148 :
		      on[0] ? 16'h0144 : 16'h0000;
		clr = 9'd0;
		// the serial lines' handlers each clear bit 3, which both share: what the
		// chip still asks for stays, or the other direction's request is lost
		if (we_clr) clr = {dat[3] && !dz_tx, dat[7:4], dat[3] && !dz_rx, dat[2:0]};
		if (a15) case (avec)
			16'h0144: clr[0] = 1'b1;
			16'h0148: clr[1] = 1'b1;
			16'h014C: clr[2] = 1'b1;
			16'h0150: clr[3] = 1'b1;
			16'h0154: clr[8] = 1'b1;
			16'h0158: clr[4] = 1'b1;
			16'h015C: clr[5] = 1'b1;
			16'h0160: clr[6] = 1'b1;
			16'h0164: clr[7] = 1'b1;
			default: ;
		endcase
	end
	always @(posedge clk) begin
		dq <= d;
		r <= r & ~clr & ~{7'd0, sc_gone, 1'b0} | d & ~dq;
		if (we_msk) msk <= dat;
		ipl <= harderr ? 5'h1D : timer ? 5'h16 : on != 9'd0 ? 5'h15 : sgec ? 5'h14 : 5'd0;
		case (lvl)
		5'h1D:   vec <= 16'h0060;
		5'h16:   vec <= 16'h00C0;
		5'h15:   vec <= v15;
		5'h14:   vec <= sgec ? sgec_vec : 16'h0000;
		default: vec <= 16'h0000;
		endcase
		if (rst) begin r <= 9'd0; dq <= 9'h1FF; msk <= 8'd0; ipl <= 5'd0; end
	end
endmodule
`default_nettype wire
