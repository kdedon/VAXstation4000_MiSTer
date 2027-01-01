// Keeps the DDRAM port whole over a RESET of the framework.
//
// From its second RESET on, the framework takes commands and drops them:
// reads get no data, writes are lost. A write burst under way is ended with
// empty beats, and may end short.
//
// So nothing new goes out while RESET is on. After it, once the port has
// been silent for 2^QB clocks, 256 writes with no byte enabled fill a burst
// left open. Then a read's missing words are read again, the rest of a write
// burst goes as single writes, and a command that was waiting starts anew.
// The user sees only a long busy or late data.
//
// One transaction at a time: a write burst to its last beat, a read to its
// last word. A command is held until busy is low. Data goes past this module.
// reset_in is RESET itself: two flops here, as in the framework, stop us no
// later than it starts to drop commands.
`default_nettype none
module ddr_guard #(
	parameter QB = 12
) (
	input  wire        clk,                 // DDRAM_CLK
	input  wire        rst,                 // power-up
	input  wire        reset_in,

	output wire        u_busy,
	input  wire  [7:0] u_burstcnt,
	input  wire [28:0] u_addr,
	output wire        u_dout_ready,
	input  wire        u_rd,
	input  wire  [7:0] u_be,
	input  wire        u_we,

	input  wire        ddr_busy,
	output wire  [7:0] ddr_burstcnt,
	output wire [28:0] ddr_addr,
	input  wire        ddr_dout_ready,
	output wire        ddr_rd,
	output wire  [7:0] ddr_be,
	output wire        ddr_we
);
	localparam [1:0] RUN = 2'd0, HOLD = 2'd1, FILL = 2'd2, AGAIN = 2'd3;
	reg   [1:0] st;
	reg   [1:0] rs;
	reg  [28:0] a;
	reg   [7:0] left, n;                    // beats to come, beats done
	reg  [QB-1:0] t;
	reg         rw, wm;                     // the user waits for words; is in a write burst
	reg         one;                        // single writes
	reg         kr, kw;                     // our own command
	initial begin
		st = HOLD; rs = 2'b11; a = 29'h0600_0000; left = 8'd1; n = 8'd0; t = '0;
		rw = 1'b0; wm = 1'b0; one = 1'b0; kr = 1'b0; kw = 1'b0;
	end

	wire        r    = rs[1];
	wire        run  = st == RUN;
	wire        took = !ddr_busy;
	wire        last = left == 8'd1;
	assign ddr_rd       = run ? u_rd : kr;
	assign ddr_we       = run ? u_we || r && wm && !one : kw;
	assign ddr_be       = run && !r ? u_be : 8'd0;
	assign ddr_addr     = run && !one ? u_addr : a;
	assign ddr_burstcnt = one ? 8'd1 : run ? u_burstcnt : left;
	assign u_busy       = ddr_busy || r || !run;
	assign u_dout_ready = ddr_dout_ready && rw;

	wire [28:0] a_n = a + {21'd0, one ? 8'd1 : n};
	always @(posedge clk) begin
		rs   <= {rs[0], reset_in};
		if (u_dout_ready) begin
			left <= left - 8'd1; n <= n + 8'd1;
			if (last) rw <= 1'b0;
		end
		case (st)
		RUN:
			if (r) begin
				st <= HOLD; t <= '0;
				kr <= ddr_rd && ddr_busy;
				// the port's burst, to its end
				kw <= ddr_we && !(took && (one || last));
				if (!rw) n <= !ddr_we ? 8'd0 : one ? 8'd1 : left - {7'd0, took};
				if (!rw && !one) a <= a_n;
			end else if (!rw && !wm) begin
				a <= u_addr; left <= u_burstcnt; n <= 8'd0;
				if (took) begin
					rw <= u_rd;
					if (u_we && u_burstcnt != 8'd1) begin
						wm <= 1'b1; left <= u_burstcnt - 8'd1; n <= 8'd1;
					end
				end
			end else if (u_we && took) begin
				left <= left - 8'd1;
				if (one) a <= a_n; else n <= n + 8'd1;
				if (last) begin wm <= 1'b0; one <= 1'b0; end
			end
		HOLD: begin
			if (took) kr <= 1'b0;
			if (took && kw) begin
				n <= n - 8'd1;
				if (n == 8'd1) kw <= 1'b0;
			end
			t <= r || kr || kw || ddr_dout_ready ? '0 : t + 1'b1;
			if (&t && !r) begin
				st <= FILL; t <= '0; kw <= 1'b1; one <= 1'b1; n <= 8'd0;
				if (rw && !one) a <= a_n;
			end
		end
		FILL:
			if (r) begin
				st <= HOLD; t <= '0; kw <= ddr_busy; n <= {7'd0, ddr_busy};
			end else if (took) begin
				t <= t + 1'b1;
				if (&t[7:0]) begin
					st <= rw ? AGAIN : RUN;
					kw <= 1'b0; kr <= rw; one <= wm;
				end
			end
		default: begin
			kr <= ddr_busy; t <= '0;
			if (r) st <= HOLD; else if (took) st <= RUN;
		end
		endcase
		if (rst) begin
			st <= HOLD; rs <= 2'b11; t <= '0; n <= 8'd0;
			rw <= 1'b0; wm <= 1'b0; one <= 1'b0; kr <= 1'b0; kw <= 1'b0;
		end
	end
endmodule
`default_nettype wire
