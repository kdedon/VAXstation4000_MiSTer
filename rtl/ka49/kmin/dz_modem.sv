// The DZ's line 2 as a plain serial line with modem signals.
//   TCR  10 DTR, 8 RTS; 11 local loopback and 9 rate selector go nowhere
//   MSR  10 carrier, 9 DSR, 8 CTS, 2 ring; 11 speed and 0 test mode off
// Without a modem (on low) MSR reads 0707.
`default_nettype none

module dz_modem (
  input  logic        clk,
  input  logic [8:0]  lpr,        // kmin_dz mdm_lpr
  input  logic [3:0]  tcr,        // TCR 11:8
  output logic [15:0] msr,

  input  logic        on,
  output logic [31:0] rate,       // bit/s
  output logic [7:0]  framing,    // 7:6 stop bits, 5:4 parity (0 none, 1 odd, 2 even), 3:0 data bits
  output logic        dtr, rts,
  input  logic        dcd, dsr, cts, ri
);

  assign dtr     = tcr[2];
  assign rts     = tcr[0];
  assign framing = {lpr[2] ? 2'd2 : 2'd1, lpr[3] ? {!lpr[4], lpr[4]} : 2'd0, 4'd5 + {2'd0, lpr[1:0]}};

  always_comb begin
    unique case (lpr[8:5])
      4'd0:    rate = 32'd50;
      4'd1:    rate = 32'd75;
      4'd2:    rate = 32'd110;
      4'd3:    rate = 32'd134;
      4'd4:    rate = 32'd150;
      4'd5:    rate = 32'd300;
      4'd6:    rate = 32'd600;
      4'd7:    rate = 32'd1200;
      4'd8:    rate = 32'd1800;
      4'd9:    rate = 32'd2000;
      4'd10:   rate = 32'd2400;
      4'd11:   rate = 32'd3600;
      4'd12:   rate = 32'd4800;
      4'd13:   rate = 32'd7200;
      4'd14:   rate = 32'd9600;
      default: rate = 32'd19200;
    endcase
  end

  // the status register, taken from the ring's flags.
  always_ff @(posedge clk) msr <= on ? {5'd0, dcd, dsr, cts, 5'd0, ri, 2'd0} : 16'h0707;

  logic unused;
  assign unused = ^{tcr[3], tcr[1]};

endmodule

`default_nettype wire
