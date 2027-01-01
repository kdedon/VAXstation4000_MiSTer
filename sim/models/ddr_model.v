// ddr_model.v - MiSTer DDRAM port model: 2^AW 64-bit words (the low bits of
// the word address), busy while a read
// burst is pending and on every 8th clock, read data LAT clocks after the
// request, one beat a clock.
`default_nettype none

module ddr_model #(
	parameter LAT = 12,
	parameter AW  = 20
) (
	input  wire        clk,
	output wire        busy,
	input  wire  [7:0] burstcnt,
	input  wire [28:0] addr,
	output reg  [63:0] dout,
	output reg         dout_ready,
	input  wire        rd,
	input  wire [63:0] din,
	input  wire  [7:0] be,
	input  wire        we
);
	reg [63:0] mem [0:(1 << AW)-1];
	reg  [2:0] ph;
	reg        rpend;
	reg  [7:0] rleft;
	reg [AW-1:0] ra, wa;
	reg  [7:0] wleft;
	reg  [7:0] lat;
	integer i;
	initial begin
		for (i = 0; i < (1 << AW); i = i + 1) mem[i] = 64'd0;
		ph = 0; rpend = 0; wleft = 0; dout_ready = 0;
	end

	assign busy = rpend || ph == 3'd7;

	always @(posedge clk) begin
		ph <= ph + 3'd1;
		dout_ready <= 1'b0;
		if (we && !busy) begin
			if (wleft == 0) begin
				for (i = 0; i < 8; i = i + 1)
					if (be[i]) mem[addr[AW-1:0]][8*i +: 8] <= din[8*i +: 8];
				wa <= addr[AW-1:0] + 1'b1;
				wleft <= burstcnt - 8'd1;
			end else begin
				for (i = 0; i < 8; i = i + 1)
					if (be[i]) mem[wa][8*i +: 8] <= din[8*i +: 8];
				wa <= wa + 1'b1;
				wleft <= wleft - 8'd1;
			end
		end
		if (rd && !busy) begin
			rpend <= 1'b1;
			ra <= addr[AW-1:0];
			rleft <= burstcnt;
			lat <= LAT;
		end
		if (rpend) begin
			if (lat != 0)
				lat <= lat - 8'd1;
			else begin
				dout <= mem[ra];
				dout_ready <= 1'b1;
				ra <= ra + 1'b1;
				rleft <= rleft - 8'd1;
				if (rleft == 8'd1) rpend <= 1'b0;
			end
		end
	end
endmodule

`default_nettype wire
