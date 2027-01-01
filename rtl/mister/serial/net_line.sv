// One serial line on vt-netd's ring in DDRAM (mstr_serial_ring), for a serial
// chip's own pins. The line is on the ring while a mode is set and vt-netd
// answers; else rxd idles and nothing holds the chip.
//
//   txd -> mstr_pin_uart -> ring     tx_hold: start no further character
//   rxd <- mstr_pin_uart <- ring     at the line's rate; rx_hold: likewise
//
// div and framing are the chip's own setting for both directions. Everything
// is synchronous to clk, which is also the DDRAM port's clock.
`default_nettype none

module net_line #(
	parameter int          CLK_HZ = 50000000,
	parameter logic [63:0] LABEL = 64'd0,         // port name, ASCII, byte 0 first
	parameter logic [63:0] MODEL = 64'd0,         // terminal type for telnet, likewise
	parameter logic [31:0] TAG   = 32'd0,         // core tag, likewise
	parameter logic [28:0] BASE  = 29'h060A_0000, // 64 KB window, 64-bit words
	parameter int          SZ    = 2              // 1 KB << SZ a direction
) (
	input  logic        clk,
	input  logic        rst_n,        // power-up
	input  logic        hold,         // the machine's reset: ends every call
	input  logic [3:0]  mode,         // 0 off, 1 dial-out, 2 answer, 3 raw, 11 raw and TCP
	output logic        present,      // vt-netd answers
	output logic        on,           // the line is on the ring

	input  logic [15:0] div,          // clocks in 1/16 bit, less one
	input  logic [31:0] rate,         // bit/s, for display
	input  logic [7:0]  framing,      // 7:6 stop bits, 5:4 parity (0 none, 1 odd, 2 even), 3:0 data bits
	input  logic        txd,          // from the chip
	output logic        rxd,          // to the chip
	output logic        tx_hold,
	input  logic        rx_hold,
	input  logic        dtr, rts,     // 1: on
	output logic        dcd, dsr, cts, ri,

	input  logic        ddr_busy,
	output logic [7:0]  ddr_burstcnt,
	output logic [28:0] ddr_addr,
	input  logic [63:0] ddr_dout,
	input  logic        ddr_dout_ready,
	output logic        ddr_rd,
	output logic [63:0] ddr_din,
	output logic [7:0]  ddr_be,
	output logic        ddr_we
);

	logic       tx_valid, tx_ready, tx_space, tx_brk, rx_valid, rx_ready, rx_brk;
	logic [7:0] tx_data, rx_data;

	assign on      = present && mode[2:0] != 3'd0;
	assign tx_hold = on && !tx_space;

	mstr_pin_uart #(.BRK_CLKS(CLK_HZ / 4)) uart (
		.clk(clk), .rst_n(rst_n), .rsrc(2'd1), .bclk(1'b0), .div(div), .fmt(framing), .ab_lock(), .ab_div(),
		.txd(txd || !on), .rxd(rxd), .dtr_n(1'b1), .rts_n(1'b1), .dcd_n(), .cts_n(), .dsr_n(), .ri_n(),
		.tx_valid(tx_valid), .tx_data(tx_data), .tx_ready(tx_ready), .tx_brk(tx_brk), .tx_ovr(), .tx_space(tx_space),
		.rx_valid(rx_valid && !rx_hold), .rx_data(rx_data), .rx_ready(rx_ready), .rx_brk(rx_brk),
		.dtr(), .rts(), .dcd(1'b0), .cts(1'b0), .dsr(1'b0), .ri(1'b0));

	mstr_serial_ring #(.N(1), .SZ(SZ), .PASS_CLKS(CLK_HZ / 4000), .TAG(TAG), .BASE(BASE)) ring (
		.clk(clk), .rst_n(rst_n), .hold(hold), .present(present), .epoch(), .model(MODEL), .nports(5'd1),
		.dtr(dtr), .rts(rts), .tx_brk(tx_brk), .mode(mode), .rate(rate), .framing(framing),
		.geom(32'd0), .noscr(1'b0), .sgeom(128'd0), .label(LABEL),
		.tx_valid(tx_valid), .tx_data(tx_data), .tx_ready(tx_ready), .tx_space(tx_space),
		.rx_valid(rx_valid), .rx_data(rx_data), .rx_ready(rx_ready && !rx_hold), .rx_brk(rx_brk),
		.dcd(dcd), .ri(ri), .cts(cts), .dsr(dsr), .state(), .listen_port(),
		.ddr_busy(ddr_busy), .ddr_burstcnt(ddr_burstcnt), .ddr_addr(ddr_addr), .ddr_dout(ddr_dout),
		.ddr_dout_ready(ddr_dout_ready), .ddr_rd(ddr_rd), .ddr_din(ddr_din), .ddr_be(ddr_be), .ddr_we(ddr_we));

endmodule

`default_nettype wire
