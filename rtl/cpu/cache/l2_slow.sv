// A port for a master on the half-rate clock. Its signals are taken, and its
// answers change, only at the clock edges both clocks have.
//
// What is not memory goes to the I/O side (IO = 1), after all earlier stores,
// or ends with err. With all_h so does memory (PA<29> = 0).
`default_nettype none
module l2_slow #(parameter IO = 1) (
	input  wire         clk,
	input  wire         ph,
	input  wire         rst,

	input  wire         hold,              // takes no reference
	output reg          held,              // and one waits for that
	input  wire         all_h,
	input  wire         stb_h, we_h, lock_h,   // held until ack, then dropped for a clock
	input  wire  [29:0] adr_h,
	input  wire  [31:0] dat_h,
	input  wire   [3:0] sel_h,
	output reg          ack,
	output reg          err,               // with ack
	output reg   [31:0] rdat,

	output reg          q_req,             // to the cache, until done
	output reg          q_we, q_lock,
	output reg   [29:0] q_adr,
	output reg   [31:0] q_dat,
	output reg    [3:0] q_sel,
	input  wire         done, bad,         // bad: not memory
	input  wire  [63:0] d,
	input  wire         quiet,             // no stores wait

	output reg          io_stb,
	input  wire         io_ack_h, io_err_h,
	input  wire  [31:0] io_rdat_h
);
	// everything from the half rate has 20 ns: used only with ph
	wire        all, stb, we, lock, io_ack, io_err;
	wire [29:0] adr;
	wire [31:0] dat, io_rdat;
	wire  [3:0] sel;
	mcp_in #(104) hin (.clk(clk), .ph(ph), .d({all_h, stb_h, we_h, lock_h, adr_h, dat_h, sel_h, io_ack_h, io_err_h, io_rdat_h}),
		.q({all, stb, we, lock, adr, dat, sel, io_ack, io_err, io_rdat}));
	reg         busy, fin, io;
	initial held = 1'b0;
	always @(posedge clk) begin
		if (ph) held <= hold && stb && !ack && !busy;
		if (ph && stb && !ack && !busy && !hold) begin
			busy <= 1'b1;
			if (IO != 0 && all && !adr[29]) io <= 1'b1; else q_req <= 1'b1;
			q_we <= we; q_lock <= lock; q_adr <= adr; q_dat <= dat; q_sel <= sel;
		end
		if (done) begin
			q_req <= 1'b0; err <= bad && IO == 0;
			if (bad && IO != 0) io <= 1'b1; else fin <= 1'b1;
			rdat <= q_adr[2] ? d[63:32] : d[31:0];
		end
		if (IO != 0 && ph) begin
			if (io && !io_stb && !io_ack && quiet) io_stb <= 1'b1;
			if (io_stb && io_ack) begin io_stb <= 1'b0; io <= 1'b0; fin <= 1'b1; err <= io_err; rdat <= io_rdat; end
		end
		if (ph) begin
			if (fin || done && !(bad && IO != 0)) begin ack <= 1'b1; busy <= 1'b0; fin <= 1'b0; end
			else if (!stb) ack <= 1'b0;
		end
		if (rst) begin busy <= 1'b0; q_req <= 1'b0; fin <= 1'b0; io <= 1'b0; io_stb <= 1'b0; ack <= 1'b0; end
	end
`ifdef CHECK
	// a request stays as it is past the edge that takes it: the hold exception counts on it
	reg took;
	always @(posedge clk) begin
		took <= !rst && ph && stb && !ack && !busy && !hold;
		if (took && !rst && ({stb_h, we_h, lock_h, adr_h, sel_h} !== {1'b1, q_we, q_lock, q_adr, q_sel} ||
				q_we && dat_h !== q_dat)) begin
			$display("l2_slow: %m: request changed as it was taken, %h now %h", q_adr, adr_h);
			$fatal;
		end
		if (ph && busy && !rst && !stb_h) begin
			$display("l2_slow: %m: request given up before its answer, %h", q_adr);
			$fatal;
		end
	end
`endif
endmodule
`default_nettype wire
