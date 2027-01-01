// The byte ports of the core from hps_io's 16-bit ones (WIDE=1), low byte
// first.
//
// Downloads: each ioctl word is two b_wr strobes, at least three clocks
// apart and the second when b_wait is low. w_wait holds the loader until
// both bytes are taken, so the end of a download comes after its last
// byte. A file with an odd length ends with one more byte, 00h: its length
// is rounded up to a multiple of two.
//
// Blocks: each word to the core is two sd_wr strobes on successive clocks.
// For an image write the two bytes at sdw_addr are read in turn, over and
// over, two clocks each, from a source that answers one or two clocks after
// the address. A new address or slot starts the turn again, so its word is
// ready six clocks later. Main takes longer: three accesses over the HPS
// bridge for each word.
`default_nettype none

module hps_bytes (
  input  logic        clk,

  // hps_io
  input  logic        w_wr,           // ioctl_*
  input  logic [26:0] w_addr,         // even
  input  logic [15:0] w_data,
  output logic        w_wait,
  input  logic [7:0]  sd_ack,
  input  logic [12:0] sdw_addr,       // sd_buff_*, in words
  input  logic [15:0] sdw_dout,
  input  logic        sdw_wr,
  output logic [15:0] sdw_din,        // for the slot with sd_ack

  // the core
  output logic        b_wr,
  output logic [26:0] b_addr,
  output logic [7:0]  b_data,
  input  logic        b_wait,         // valid from the clock after b_wr
  output logic [13:0] sd_addr,
  output logic [7:0]  sd_dout,
  output logic        sd_wr,
  input  logic [7:0][7:0] sd_din
);

  // ------------------------------------------------------------ downloads
  // which byte is out, and the steps of a word; no
  // reset: any state runs to 0.
  logic       odd;
  logic [2:0] step;
  always_ff @(posedge clk) begin
    b_wr <= 1'b0;
    if (w_wr) begin
      b_wr   <= 1'b1;
      odd    <= 1'b0;
      b_data <= w_data[7:0];
      step   <= 3'd5;
    end else if (step == 3'd3) begin
      if (!b_wait) begin
        b_wr   <= 1'b1;
        odd    <= 1'b1;
        b_data <= w_data[15:8];
        step   <= 3'd2;
      end
    end else if (step != 3'd0) begin
      step <= step - 3'd1;
    end
  end
  assign b_addr = {w_addr[26:1], odd};
  assign w_wait = step != 3'd0 || b_wait;

  // ------------------------------------------------------------ blocks
  // hps_io's address moves on while the second byte
  // is written; the phase, free-running, its bit 1 the byte;
  // the acked slot's number and the word gathered.
  logic [12:0] wa;
  logic [1:0]  ph;
  logic        wr_hi;
  logic [2:0]  sel, sel_n;
  assign sel_n = {|sd_ack[7:4], |{sd_ack[7:6], sd_ack[3:2]}, sd_ack[7] | sd_ack[5] | sd_ack[3] | sd_ack[1]};
  always_ff @(posedge clk) begin
    wa    <= sdw_addr;
    wr_hi <= sdw_wr;
    sd_wr <= sdw_wr || wr_hi;
    if (sdw_wr)     ph <= 2'd0;
    else if (wr_hi) ph <= 2'd2;
    else if (wa != sdw_addr || sel != sel_n) ph <= 2'd0;
    else            ph <= ph + 2'd1;
    if (sdw_wr)     sd_dout <= sdw_dout[7:0];
    else if (wr_hi) sd_dout <= sdw_dout[15:8];
    sel <= sel_n;
    if (ph == 2'd2) sdw_din[7:0]  <= sd_din[sel];
    if (ph == 2'd0) sdw_din[15:8] <= sd_din[sel];
  end
  assign sd_addr = {wa, ph[1]};

  logic unused;
  assign unused = w_addr[0] ^ sd_ack[0];

endmodule

`default_nettype wire
