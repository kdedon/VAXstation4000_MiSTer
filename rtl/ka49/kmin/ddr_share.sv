// Two masters on one ddr_arb port, for traffic that can wait: a hands over
// single words, one command at a time; b asks for the port with b_act and
// holds it through a burst. The port is a's while b asks for nothing, and
// b gets it between a's commands. A command is held until busy is low.
`default_nettype none

module ddr_share (
  input  logic        clk,
  input  logic        rst_n,

  input  logic        a_rd,
  input  logic        a_we,
  input  logic [28:0] a_addr,
  input  logic [63:0] a_din,
  output logic        a_busy,
  output logic        a_dout_ready,

  input  logic        b_act,
  input  logic        b_rd,
  input  logic        b_we,
  input  logic [28:0] b_addr,
  input  logic [7:0]  b_burst,
  input  logic [63:0] b_din,
  output logic        b_busy,
  output logic        b_dout_ready,

  input  logic        busy,
  input  logic        dout_ready,
  output logic        rd,
  output logic        we,
  output logic [28:0] addr,
  output logic [7:0]  burst,
  output logic [63:0] din
);

  // the port's owner; a's read on its way.
  logic sel, a_wait;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      sel    <= 1'b0;
      a_wait <= 1'b0;
    end else begin
      if (sel)                                   sel <= b_act;
      else if (b_act && !a_rd && !a_we && !a_wait) sel <= 1'b1;
      if (!sel && a_rd && !busy) a_wait <= 1'b1;
      else if (a_dout_ready)     a_wait <= 1'b0;
    end
  end

  assign rd           = sel ? b_rd : a_rd;
  assign we           = sel ? b_we : a_we;
  assign addr         = sel ? b_addr : a_addr;
  assign burst        = sel ? b_burst : 8'd1;
  assign din          = sel ? b_din : a_din;
  assign a_busy       = sel || busy;
  assign b_busy       = !sel || busy;
  assign a_dout_ready = !sel && dout_ready;
  assign b_dout_ready = sel && dout_ready;

endmodule

`default_nettype wire
