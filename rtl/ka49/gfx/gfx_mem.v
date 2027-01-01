// Three users of the graphics board's DDRAM port, one transaction at a time.
//    v  the picture and the LEGO table, read bursts; first
//    e  the drawing engine, bursts both ways
//    r  the option ROM, single words
// A user holds its request and what goes with it until busy is low; read
// data goes to all, with a ready of their own.
//
// erst: the engine is in reset. The DDRAM knows the length of a burst it
// leaves behind: a write is finished with empty beats, read data is dropped.
`default_nettype none
module gfx_mem #(
	parameter [28:0] FB_BASE  = 29'h0600_0000,      // 64-bit words
	parameter [28:0] ROM_BASE = 29'h061B_0000
) (
	input  wire        clk, rst, erst,

	input  wire        v_hold,              // the engine waits
	input  wire        v_rd,
	input  wire [18:0] v_addr,
	input  wire  [7:0] v_bc,
	output wire        v_busy, v_rdy, v_last,

	input  wire        e_rd, e_we,
	input  wire [18:0] e_addr,
	input  wire  [7:0] e_bc,
	input  wire  [7:0] e_be,
	output wire        e_busy, e_rdy,

	input  wire        r_rd,
	input  wire [14:0] r_addr,
	output wire        r_busy, r_rdy,

	input  wire        m_busy, m_rdy,       // write data: straight from the engine
	output wire        m_rd, m_we,
	output wire [28:0] m_addr,
	output wire  [7:0] m_bc, m_be
);
	localparam [1:0] IDLE = 2'd0, ACT = 2'd1, READ = 2'd2;
	localparam [1:0] V = 2'd0, E = 2'd1, R = 2'd2;
	reg   [1:0] st, g;
	reg   [7:0] left;                       // beats to come
	reg         wmid, pad;                  // in a write burst; the engine's rest is void
	initial begin st = IDLE; g = V; wmid = 1'b0; pad = 1'b0; end

	wire        act = st == ACT;
	wire        cut = pad || erst && g == E;
	wire        rd  = g == V ? v_rd : g == E ? e_rd && !cut : r_rd;
	wire        we  = g == E && (cut ? wmid : e_we);
	wire        ok  = act && !m_busy;
	assign m_rd   = act && rd;
	assign m_we   = act && we;
	assign m_bc   = g == V ? v_bc : g == E ? e_bc : 8'd1;
	assign m_addr = g == R ? ROM_BASE | {14'd0, r_addr} : FB_BASE | {10'd0, g == V ? v_addr : e_addr};
	assign m_be   = cut ? 8'd0 : e_be;
	assign v_busy = !(ok && g == V);
	assign e_busy = !(ok && g == E && !cut);
	assign r_busy = !(ok && g == R);
	wire        rdy = st == READ && m_rdy;
	assign v_rdy  = rdy && g == V;
	assign e_rdy  = rdy && g == E && !cut;
	assign r_rdy  = rdy && g == R;
	assign v_last = v_rdy && left == 8'd1;

	always @(posedge clk) begin
		if (erst && g == E && (wmid || st == READ)) pad <= 1'b1;
		case (st)
		IDLE: begin
			g <= v_rd ? V : r_rd ? R : E;
			if (v_rd || r_rd || (e_rd || e_we) && !erst && !v_hold) st <= ACT;
		end
		ACT:
			if (!rd && !we) st <= IDLE;
			else if (!m_busy) begin
				if (rd) begin
					left <= m_bc;
					st   <= READ;
				end else begin
					left <= (wmid ? left : m_bc) - 8'd1;
					wmid <= wmid ? left != 8'd1 : m_bc != 8'd1;
					if (wmid ? left == 8'd1 : m_bc == 8'd1) begin st <= IDLE; pad <= 1'b0; end
				end
			end
		default:
			if (m_rdy) begin
				left <= left - 8'd1;
				if (left == 8'd1) begin st <= IDLE; pad <= 1'b0; end
			end
		endcase
		if (rst) begin st <= IDLE; wmid <= 1'b0; pad <= 1'b0; end
	end
endmodule
`default_nettype wire
