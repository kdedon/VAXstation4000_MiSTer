// The interval timer of the NCA: ICCS, NICR, ICR. ICR counts microseconds up
// to zero, then takes NICR and sets ICCS<7>; the request (IPL 16) goes with
// the acknowledge, with ICCS<7> or with the enable.
`default_nettype none
module ka49_timer #(
	parameter CLK_HZ = 50000000
) (
	input  wire        clk, rst,
	input  wire        we_iccs, we_nicr,
	input  wire [31:0] dat,
	output wire [31:0] iccs,
	output reg  [31:0] nicr, icr,
	output reg         irq,
	input  wire        iack
);
	localparam integer US = CLK_HZ / 1000000;
	reg         err, done, ie, run;
	reg   [7:0] pre;
	reg         xfr, step;
	wire        tick = run && pre == US - 1;
	wire        inc  = tick || step;
	wire        ovf  = inc && &icr;
	assign iccs = {err, 23'd0, done, ie, 5'd0, run};
	always @(posedge clk) begin
		xfr  <= we_iccs && dat[4];
		step <= we_iccs && dat[5] && !dat[0];
		pre  <= !run || tick || xfr ? 8'd0 : pre + 8'd1;
		if (xfr || ovf) icr <= nicr;
		else if (inc)   icr <= icr + 32'd1;
		if (we_nicr) nicr <= dat;
		if (we_iccs) begin
			ie  <= dat[6];
			run <= dat[0];
			if (dat[31]) err  <= 1'b0;
			if (dat[7])  done <= 1'b0;
		end
		if (ovf) begin
			done <= 1'b1;
			if (done && !(we_iccs && dat[7])) err <= 1'b1;
		end
		if (iack || we_iccs && (dat[7] || !dat[6])) irq <= 1'b0;
		if (ovf && ie) irq <= 1'b1;
		if (rst) begin
			err <= 1'b0; done <= 1'b0; ie <= 1'b0; run <= 1'b0; irq <= 1'b0;
			xfr <= 1'b0; step <= 1'b0; pre <= 8'd0;
			icr <= 32'd0; nicr <= 32'hFFFFD8F0;
		end
	end
endmodule
`default_nettype wire
