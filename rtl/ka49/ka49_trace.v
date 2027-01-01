// What the machine did last, as text on a serial line, also when the CPU
// hangs or is held in reset. Each line has 10 hex digits: the kind, one of
// flags, and 8 of an address or of data. tools/trace.py puts it into words.
//
// Kept: the last 256 events. A reference repeated counts once, and so do those
// in a row to one 4 KB of O-bits, SCSI map, cache tags or graphics
//   0 read, 1 read not answered, 2 write, 3 write not answered: address
//   4 interrupt taken: level, vector    5 halt: PC     6 machine check: PC
//   7 the CPU's reset ends              8 DMA to no memory: address
// Sent before them
//   9 PC; flags 2 halted, 1 in reset    A PSL
//   B the first failed reference since the reset; flags 8 there is one,
//     4 a write, 2 DMA                  C PC then
//   D LEDs, halt code, failed references, and what has waited for more than
//     1 ms: 1 I/O, 2 DMA, 4 a line of the ROM, 8 the microcoded CPU's memory
// The line belongs to the machine (line) until it has been high for a whole
// character at 9600 baud, and goes back to it in the same way; a line that never
// rests is taken after 100 ms.
`default_nettype none
module ka49_trace #(
	parameter CLK_HZ = 50000000, BAUD = 9600
) (
	input  wire        clk, rst_pwr,
	input  wire        send,                // its rising edge starts it
	output wire        busy,                // asked for, or sending
	input  wire        line,
	output wire        txd,

	input  wire        rst_cpu,
	input  wire [31:0] pc, psl,
	input  wire  [7:0] haltcode, leds,
	input  wire        halted, mcheck, m_stb,
	input  wire        io_stb, io_we, io_ack, io_err,
	input  wire [29:0] io_adr,
	input  wire        irq_ack,
	input  wire  [4:0] irq_lvl,
	input  wire [15:0] irq_avec,
	input  wire        d_stb, d_we, d_ack, d_err,
	input  wire [29:0] d_adr,
	input  wire        x_req
);
	localparam integer MS = CLK_HZ / 1000, BIT = (CLK_HZ + BAUD / 2) / BAUD;

	// ------------------------------------------------------------ events
	reg         ackq, haltq, mckq, rstq, dq;
	reg         p_halt, p_mck, p_rst, p_dma; // wait for the ring's port
	reg         v_io, v_irq;
	reg  [31:0] io_w, last;                 // write, not answered, address
	reg  [20:0] irq_w;
	reg  [29:0] dma_a;
	reg         f_v, f_we, f_dma;           // the first failed one
	reg  [29:0] f_a;
	reg  [31:0] f_pc;
	reg   [7:0] n_fail;
	wire        io_end = io_stb && io_ack && !ackq;
	wire        d_bad  = d_stb && d_ack && d_err && !dq;
	wire        fail   = io_end && io_err || d_bad;
	wire        big    = io_w[29:16] == 14'h2101 || io_w[29:24] == 6'h27 || io_w[29:24] == 6'h2D || io_w[29:25] == 5'h1C;
	wire        rep    = io_w[31:12] == last[31:12] && (big || io_w[11:0] == last[11:0]);

	reg         we;
	reg  [39:0] wd;
	reg   [7:0] wp;
	reg         send_q;
	always @(posedge clk) begin
		ackq <= io_stb && io_ack; haltq <= halted; mckq <= mcheck; rstq <= rst_cpu; dq <= d_stb && d_ack;
		v_io <= io_end; io_w <= {io_we, io_err, io_adr};
		v_irq <= irq_ack || v_irq && v_io; if (irq_ack) irq_w <= {irq_lvl, irq_avec};
		if (d_bad) dma_a <= d_adr;
		if (fail && !f_v) begin
			f_v <= 1'b1; f_dma <= d_bad; f_we <= d_bad ? d_we : io_we; f_a <= d_bad ? d_adr : io_adr; f_pc <= pc;
		end
		if (fail && n_fail != 8'hFF) n_fail <= n_fail + 8'd1;

		we <= 1'b0; wd <= {4'd0, 4'd0, pc};
		if (v_io) begin
			we <= !rep; if (!run) last <= io_w; wd <= {2'b00, io_w[31:30], 6'd0, io_w[29:0]};
		end else if (v_irq) begin we <= 1'b1; wd <= {4'h4, 15'd0, irq_w}; end
		else if (p_dma)  begin we <= 1'b1; wd <= {4'h8, 6'd0, dma_a}; p_dma <= 1'b0; end
		else if (p_mck)  begin we <= 1'b1; wd[39:36] <= 4'h6; p_mck <= 1'b0; end
		else if (p_halt) begin we <= 1'b1; wd[39:36] <= 4'h5; p_halt <= 1'b0; end
		else if (p_rst)  begin we <= 1'b1; wd[39:36] <= 4'h7; p_rst <= 1'b0; end
		if (d_bad) p_dma <= 1'b1;
		if (mcheck && !mckq) p_mck <= 1'b1;
		if (halted && !haltq) p_halt <= 1'b1;
		if (rstq && !rst_cpu) begin p_rst <= 1'b1; f_v <= 1'b0; n_fail <= 8'd0; end
		if (we && !run) wp <= wp + 8'd1;
		if (rst_pwr) begin
			we <= 1'b0; wp <= 8'd0; last <= 32'd0; f_v <= 1'b0; n_fail <= 8'd0;
			v_io <= 1'b0; v_irq <= 1'b0; p_dma <= 1'b0; p_mck <= 1'b0; p_halt <= 1'b0; p_rst <= 1'b0;
		end
	end

	(* ramstyle = "M10K, no_rw_check" *) reg [39:0] ring [0:255];
	reg  [39:0] q;
	reg   [8:0] n;                          // the line: five of state, then the ring from the oldest
	wire  [7:0] ra = wp + n[7:0] - 8'd5;
	always @(posedge clk) begin
		if (we && !run) ring[wp] <= wd;    // it stands still while it is sent
		q <= ring[ra];
	end

	// -------------------------------------------- what waits, once a ms
	reg  [15:0] ms;
	reg   [3:0] idle, stuck;
	wire  [3:0] ask = {m_stb, x_req, d_stb, io_stb};
	always @(posedge clk) begin
		idle <= idle | ~ask;
		ms <= ms + 16'd1;
		if (ms == MS - 1) begin ms <= 16'd0; stuck <= ~idle & ask; idle <= ~ask; end
		if (rst_pwr) begin ms <= 16'd0; stuck <= 4'd0; idle <= 4'hF; end
	end

	// ------------------------------------------------------------ sending
	reg  [39:0] ln;
	reg   [3:0] ch;                         // character of the line, 12: load the next
	reg   [1:0] ld;
	reg   [8:0] sh;
	reg   [3:0] nb;                         // bits left
	reg  [12:0] bc;
	wire  [3:0] h = ln[39:36];
	wire  [7:0] hex = h < 4'd10 ? {4'h3, h} : {4'h4, h - 4'd9};
	reg         run, pend, mine;            // sending; asked for; txd is ours
	reg  [16:0] hi;                         // clocks line has been high, up to REST
	reg  [22:0] lt;                         // clocks waited, up to LATE
	localparam integer REST = CLK_HZ / 800, LATE = CLK_HZ / 10;
	wire        free = hi == REST || lt == LATE;
	assign busy = pend || run;
	assign txd  = mine ? sh[0] : line;
	always @(posedge clk) begin
		hi <= !line ? 17'd0 : hi == REST ? hi : hi + 17'd1;
		lt <= !(pend || mine && !run) ? 23'd0 : lt == LATE ? lt : lt + 23'd1;
		if (mine && !run && free) mine <= 1'b0;
		if (rst_pwr) begin hi <= 17'd0; lt <= 23'd0; mine <= 1'b0; end
		else if (pend && free) mine <= 1'b1;
	end
	always @(posedge clk) begin
		send_q <= send;
		if (send && !send_q && !run) pend <= 1'b1;
		if (!run) begin
			sh <= 9'h1FF; n <= 9'd0; ch <= 4'd12; ld <= 2'd0; nb <= 4'd0; bc <= 13'd0;
			if (pend && free) begin run <= 1'b1; pend <= 1'b0; end
		end else if (nb != 4'd0) begin
			bc <= bc + 13'd1;
			if (bc == BIT - 1) begin bc <= 13'd0; nb <= nb - 4'd1; sh <= {1'b1, sh[8:1]}; end
		end else if (ch != 4'd12) begin
			sh <= {ch == 4'd10 ? 8'h0D : ch == 4'd11 ? 8'h0A : hex, 1'b0};
			nb <= 4'd10; ch <= ch + 4'd1; ln <= {ln[35:0], 4'd0};
		end else if (n == 9'd261) run <= 1'b0;
		else begin
			ld <= ld + 2'd1;                // the ring's word needs two clocks
			if (ld == 2'd3) begin
				ch <= 4'd0; n <= n + 9'd1;
				case (n)
				9'd0: ln <= {4'h9, 2'd0, halted, rst_cpu, pc};
				9'd1: ln <= {4'hA, 4'd0, psl};
				9'd2: ln <= {4'hB, f_v, f_we, f_dma, 1'b0, 2'd0, f_a};
				9'd3: ln <= {4'hC, 4'd0, f_pc};
				9'd4: ln <= {4'hD, 4'd0, leds, haltcode, n_fail, 4'd0, stuck};
				default: ln <= q;
				endcase
			end
		end
		if (rst_pwr) begin run <= 1'b0; pend <= 1'b0; send_q <= 1'b1; end
	end
	initial begin run = 1'b0; pend = 1'b0; mine = 1'b0; hi = 17'd0; lt = 23'd0; send_q = 1'b1; sh = 9'h1FF; end
endmodule
`default_nettype wire
