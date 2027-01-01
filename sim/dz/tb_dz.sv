// kmin_dz (DC7085) against a host model on its lines: the transmit
// scanner's order, frames out (8N1, 7E1, 5O2) decoded on the lines,
// characters in with their line numbers, a parity and a framing error,
// maintenance loopback on all four lines at once, silo overrun, master
// clear, the interrupt. One 100 MHz clock.
`timescale 1ns/1ps
`default_nettype none
module tb_dz;
  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic        sel = 1'b0, we = 1'b0, irq, irq_tx, irq_rx, baud38 = 1'b1, txdis = 1'b0;
  logic [1:0]  addr = '0, be = 2'b11;
  logic [15:0] wd = '0, rd;
  logic [3:0]  rxd = 4'hF, txd;
  logic        rx_ev;
  logic [11:0] rx_evd;
  logic [3:0]  tx_hold = '0, rx_ok, mdm_tcr;
  logic [15:0] msr = 16'h0707;
  logic [8:0]  mdm_lpr;
  logic [16:0] mdm_div;

  kmin_dz dut (.*);

  int errors = 0;

  // the port driven between clock edges
  task automatic wreg(input logic [1:0] a, input logic [15:0] v, input logic [1:0] b = 2'b11);
    @(negedge clk);
    sel = 1'b1; we = 1'b1; addr = a; wd = v; be = b;
    @(posedge clk);
    #1 sel = 1'b0;
  endtask
  task automatic rreg(input logic [1:0] a, output logic [15:0] v);
    @(negedge clk);
    sel = 1'b1; we = 1'b0; addr = a;
    #1 v = rd;
    @(posedge clk);
    #1 sel = 1'b0;
  endtask

  // a host on each line: clocks per bit by speed
  function automatic int bitclk(input int baud);
    return 100000000 / baud;
  endfunction

  // frame sent to line l: nb data bits, parity (0 none, 1 even, 2 odd), stop bits
  task automatic send(input int l, input int baud, input logic [7:0] c, input int nb,
                      input int par, input int stops, input bit bad_par = 0, input bit bad_stop = 0);
    int t;
    logic p;
    t = bitclk(baud);
    p = ^(c & 8'((1 << nb) - 1)) ^ (par == 2) ^ bad_par;
    rxd[l] = 1'b0; repeat (t) @(posedge clk);
    for (int i = 0; i < nb; i++) begin rxd[l] = c[i]; repeat (t) @(posedge clk); end
    if (par != 0) begin rxd[l] = p; repeat (t) @(posedge clk); end
    rxd[l] = !bad_stop; repeat (t * stops) @(posedge clk);
    rxd[l] = 1'b1; repeat (t) @(posedge clk);
  endtask

  // receive a frame on line l, sampling mid-bit
  task automatic recv(input int l, input int baud, input int nb, input int par,
                      output logic [7:0] c, output bit perr, output bit ferr);
    int t;
    logic p;
    t = bitclk(baud);
    c = '0;
    begin
      int n = 0;
      while (txd[l] && n < 40 * t) begin @(posedge clk); n++; end
      if (txd[l]) begin $display("FAIL no start bit on line %0d", l); $finish; end
    end
    repeat (t / 2) @(posedge clk);
    if (txd[l]) begin $display("FAIL start bit too short on line %0d", l); errors++; end
    for (int i = 0; i < nb; i++) begin repeat (t) @(posedge clk); c[i] = txd[l]; end
    perr = 0;
    if (par != 0) begin
      repeat (t) @(posedge clk);
      p = ^c ^ (par == 2);
      perr = p != txd[l];
    end
    repeat (t) @(posedge clk);
    ferr = !txd[l];
  endtask

  // wait for TRDY, return TLINE
  task automatic wait_trdy(output int l);
    logic [15:0] v;
    int n = 0;
    do begin rreg(2'd0, v); n++; end while (!v[15] && n < 100000);
    if (!v[15]) begin $display("FAIL TRDY never came"); $finish; end
    l = v[9:8];
  endtask

  task automatic expect_rbuf(input logic [15:0] want, input string what);
    logic [15:0] v;
    rreg(2'd1, v);
    if (v !== want) begin $display("FAIL %s: RBUF %h, want %h", what, v, want); errors++; end
  endtask

  initial begin
    logic [15:0] v;
    logic [7:0]  c;
    bit          pe, fe;
    int          l, seen [$];
    repeat (4) @(posedge clk);
    rst_n = 1'b1;

    // line parameters: 0 8N1 38400, 1 7E1 38400, 2 5O2 38400, 3 8N1 9600
    wreg(2'd1, 16'h1F18 | 0);
    wreg(2'd1, 16'h1F50 | 1);
    wreg(2'd1, 16'h1FE0 | 2);
    wreg(2'd1, 16'h1E18 | 3);
    wreg(2'd0, 16'h0020);                    // MSE
    rreg(2'd0, v);
    if (v[15]) begin $display("FAIL TRDY without a line enabled"); errors++; end

    // the scanner offers each enabled line in turn
    wreg(2'd2, 16'h000B);                    // lines 0, 1, 3
    for (int i = 0; i < 3; i++) begin
      wait_trdy(l);
      seen.push_back(l);
      wreg(2'd3, 16'h0041 + 16'(i));
    end
    if (seen.size() != 3 || seen[0] == seen[1] || seen[1] == seen[2] || seen[0] == seen[2] ||
        seen[0] == 2 || seen[1] == 2 || seen[2] == 2) begin
      $display("FAIL scanner order %p", seen); errors++;
    end
    wreg(2'd2, 16'h0000);
    repeat (bitclk(9600) * 12) @(posedge clk);
    // frames: line 0 8N1, line 1 7E1, line 3 8N1 at 9600
    for (int i = 0; i < 3; i++) begin
      int ln = i == 2 ? 3 : i;
      wreg(2'd2, 16'(1 << ln));
      wait_trdy(l);
      if (l != ln) begin $display("FAIL TLINE %0d, want %0d", l, ln); errors++; end
      wreg(2'd3, 16'h0050 + 16'(ln));
      wreg(2'd2, 16'h0000);
      recv(ln, ln == 3 ? 9600 : 38400, ln == 1 ? 7 : 8, ln == 1 ? 1 : 0, c, pe, fe);
      if (c != 8'h50 + 8'(ln) || pe || fe) begin
        $display("FAIL line %0d frame %h perr %b ferr %b", ln, c, pe, fe); errors++;
      end
    end

    // 5O2 on line 2
    wreg(2'd2, 16'h0004);
    wait_trdy(l);
    if (l != 2) begin $display("FAIL TLINE %0d, want 2", l); errors++; end
    wreg(2'd3, 16'h0015);
    wreg(2'd2, 16'h0000);
    recv(2, 38400, 5, 2, c, pe, fe);
    if (c != 8'h15 || pe || fe) begin $display("FAIL line 2 5O2 frame %h perr %b ferr %b", c, pe, fe); errors++; end

    // characters in: line numbers, parity and framing errors, RDONE
    rreg(2'd0, v);
    if (v[7]) begin $display("FAIL RDONE with the silo empty"); errors++; end
    if (v[15] || v[9:8] != 2'd0) begin $display("FAIL CSR %h: TLINE without TRDY", v); errors++; end
    send(3, 9600, 8'h5A, 8, 0, 1);
    send(1, 38400, 8'h33, 7, 1, 1);
    send(1, 38400, 8'h34, 7, 1, 1, 1);       // bad parity
    send(0, 38400, 8'hA5, 8, 0, 1, 0, 1);    // bad stop bit
    send(2, 38400, 8'h1E, 5, 2, 2);
    repeat (4000) @(posedge clk);
    rreg(2'd0, v);
    if (!v[7]) begin $display("FAIL RDONE not set"); errors++; end
    expect_rbuf(16'h835A, "line 3 8N1");
    expect_rbuf(16'h8133, "line 1 7E1");
    expect_rbuf(16'h9134, "line 1 parity error");
    expect_rbuf(16'hA0A5, "line 0 framing error");
    expect_rbuf(16'h821E, "line 2 5O2");
    expect_rbuf(16'h0000, "empty silo");

    // a break of five characters is one, and the next character is whole
    rxd[0] = 1'b0; repeat (bitclk(38400) * 50) @(posedge clk);
    rxd[0] = 1'b1; repeat (bitclk(38400) * 3) @(posedge clk);
    send(0, 38400, 8'h3C, 8, 0, 1);
    repeat (4000) @(posedge clk);
    expect_rbuf(16'hA000, "break");
    expect_rbuf(16'h803C, "character after the break");
    expect_rbuf(16'h0000, "after the break");

    // receiver off: nothing taken
    wreg(2'd1, 16'h0F18 | 0);
    send(0, 38400, 8'h11, 8, 0, 1);
    repeat (4000) @(posedge clk);
    expect_rbuf(16'h0000, "receiver off");
    wreg(2'd1, 16'h1F18 | 0);

    // maintenance: all four lines loop back, the lines outside idle
    wreg(2'd0, 16'h0028);
    wreg(2'd2, 16'h000F);
    for (int i = 0; i < 4; i++) begin
      wait_trdy(l);
      wreg(2'd3, 16'h0060 + 16'(l));
    end
    wreg(2'd2, 16'h0000);
    begin
      bit moved = 0;
      for (int i = 0; i < bitclk(9600) * 12; i++) begin @(posedge clk); if (txd != 4'hF) moved = 1; end
      if (moved) begin $display("FAIL a line outside moved in maintenance"); errors++; end
    end
    begin
      int got [4] = '{0, 0, 0, 0};
      for (int i = 0; i < 4; i++) begin
        rreg(2'd1, v);
        if (!v[15] || v[14:12] != 3'd0) begin $display("FAIL loopback entry %h", v); errors++; end
        else begin
          int ln = v[9:8];
          logic [7:0] want = ln == 2 ? 8'h02 : 8'h60 + 8'(ln);
          if (v[7:0] != want) begin $display("FAIL loopback line %0d: %h, want %h", ln, v[7:0], want); errors++; end
          got[ln]++;
        end
      end
      if (got[0] != 1 || got[1] != 1 || got[2] != 1 || got[3] != 1) begin $display("FAIL loopback lines %p", got); errors++; end
    end

    // the interrupt: RIE with a character, TIE with TRDY
    wreg(2'd0, 16'h0020);
    send(0, 38400, 8'h77, 8, 0, 1);
    repeat (2000) @(posedge clk);
    if (irq) begin $display("FAIL irq without RIE"); errors++; end
    wreg(2'd0, 16'h0060);
    @(posedge clk);
    if (!irq) begin $display("FAIL no receive interrupt"); errors++; end
    expect_rbuf(16'h8077, "interrupt character");
    @(posedge clk);
    if (irq) begin $display("FAIL receive interrupt after the silo emptied"); errors++; end
    wreg(2'd0, 16'h4020);
    wreg(2'd2, 16'h0001);
    repeat (4) @(posedge clk);
    if (!irq) begin $display("FAIL no transmit interrupt"); errors++; end
    wreg(2'd2, 16'h0000);

    // overrun: 70 characters in loopback, then master clear
    wreg(2'd0, 16'h0028);
    for (int i = 0; i < 70; i++) begin
      wreg(2'd2, 16'h0001);
      wait_trdy(l);
      wreg(2'd3, 16'(i));
      wreg(2'd2, 16'h0000);
      repeat (bitclk(38400) * 11) @(posedge clk);
    end
    repeat (bitclk(38400) * 12) @(posedge clk);
    rreg(2'd1, v);
    if (v != 16'hC000) begin $display("FAIL overrun: first entry %h, want c000", v); errors++; end
    rreg(2'd1, v);
    if (v != 16'h8001) begin $display("FAIL after overrun: %h, want 8001", v); errors++; end
    wreg(2'd0, 16'h0010);
    expect_rbuf(16'h0000, "master clear");

    // master clear with line 1 offered, a character under way on it and line 0 in break:
    // only TCR 15:8 and the bits written with it stay, and the line is not offered again
    wreg(2'd1, 16'h1F18 | 1);
    wreg(2'd2, 16'h0F02);
    wreg(2'd3, 16'h0100, 2'b10);
    wreg(2'd0, 16'h5060);
    wait_trdy(l);
    wreg(2'd3, 16'h0000, 2'b01);
    repeat (bitclk(38400) * 3) @(posedge clk);
    wait_trdy(l);
    if (l != 1 || txd[1] || txd[0]) begin $display("FAIL before the clear: line %0d, lines %b", l, txd); errors++; end
    wreg(2'd0, 16'h0070, 2'b01);
    rreg(2'd0, v);
    if (v != 16'h0060) begin $display("FAIL CSR %h after a master clear", v); errors++; end
    rreg(2'd2, v);
    if (v != 16'h0F00) begin $display("FAIL TCR %h after a master clear, want 0f00", v); errors++; end
    if (txd != 4'hF) begin $display("FAIL lines %b after a master clear", txd); errors++; end
    wreg(2'd0, 16'h4060);
    repeat (400) @(posedge clk);
    rreg(2'd0, v);
    if (v != 16'h4060 || irq) begin $display("FAIL CSR %h: a line offered that nobody enabled", v); errors++; end
    send(1, 38400, 8'h42, 8, 0, 1);
    repeat (4000) @(posedge clk);
    expect_rbuf(16'h0000, "receiver on after a master clear");

    if (errors == 0) $display("PASS DZ (scanner, frames, errors, loopback, interrupts, overrun, clear)");
    else             $display("FAIL DZ: %0d errors", errors);
    $finish;
  end

  initial begin
    #500ms $display("FAIL DZ bench timeout");
    $finish;
  end
endmodule
`default_nettype wire
