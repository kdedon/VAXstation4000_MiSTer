// The DZ's line 2 on the ring, with a program at the DZ's registers and
// vt-netd's side scripted. In turn: vt-netd absent, the port off, vt-netd
// coming; modem signals; characters both ways at several speeds and formats;
// a full transmit ring; a program that does not read; breaks; a receiver
// that is off; the machine's reset; vt-netd going and coming back.
// 5 MHz and 1 KB rings, to be short.
`default_nettype none
module tb_modem;
  localparam int CLK_HZ = 5000000;
  localparam int S = 1024, W = 'h0A0000;       // ring bytes; the window in the model
  localparam logic [63:0] MAGIC = 64'h4C52_4553_5254_534D;

  logic clk = 1'b0, pwr_n = 1'b0, rst_n = 1'b0;
  always #100 clk = ~clk;

  logic        sel = 1'b0, we = 1'b0;
  logic [1:0]  addr = '0, be = 2'b11;
  logic [15:0] wd = '0, rd, msr;
  logic [3:0]  txd, rx_ok, mdm_tcr, mode = 4'd3;
  logic [8:0]  mdm_lpr;
  logic [16:0] mdm_div;
  logic        rxd2, tx_hold, present, on, dtr, rts, dcd, dsr, cts, ri;
  logic [31:0] rate;
  logic [7:0]  framing;
  logic        d_busy, d_rdy, d_rd, d_we;
  logic [7:0]  d_bc, d_be;
  logic [28:0] d_a;
  logic [63:0] d_q, d_d;

  kmin_dz #(.CLK_HZ(CLK_HZ)) dz (.clk, .rst_n, .sel, .we, .addr, .be, .wd, .rd, .irq(), .irq_tx(), .irq_rx(), .baud38(1'b0), .txdis(1'b0),
    .rxd({1'b1, rxd2, 2'b11}), .txd, .tx_hold({1'b0, tx_hold, 2'b00}), .rx_ok, .msr, .mdm_tcr, .mdm_lpr, .mdm_div, .rx_ev(), .rx_evd());
  dz_modem map (.clk, .lpr(mdm_lpr), .tcr(mdm_tcr), .msr, .on, .rate, .framing, .dtr, .rts, .dcd, .dsr, .cts, .ri);
  net_line #(.CLK_HZ(CLK_HZ), .LABEL(64'h3078_6176), .MODEL(64'h30_3031_5456), .TAG(32'h3458_4156), .SZ(0)) dut (
    .clk, .rst_n(pwr_n), .hold(!rst_n), .mode, .present, .on, .div(mdm_div[15:0]), .rate, .framing, .txd(txd[2]), .rxd(rxd2), .tx_hold, .rx_hold(!rx_ok[2]),
    .dtr, .rts, .dcd, .dsr, .cts, .ri, .ddr_busy(d_busy), .ddr_burstcnt(d_bc), .ddr_addr(d_a), .ddr_dout(d_q), .ddr_dout_ready(d_rdy),
    .ddr_rd(d_rd), .ddr_din(d_d), .ddr_be(d_be), .ddr_we(d_we));
  ddr_model #(.AW(20)) ddr (.clk, .busy(d_busy), .burstcnt(d_bc), .addr(d_a), .dout(d_q), .dout_ready(d_rdy), .rd(d_rd), .din(d_d), .be(d_be), .we(d_we));

  int errors = 0;
  task automatic err(input string s);
    errors++; $display("FAIL %0t: %s", $time, s);
    if (errors > 10) $finish;
  endtask
  always @(posedge clk) if ((d_rd || d_we) && (d_a < 29'h060A_0000 || d_a >= 29'h060A_2000)) err($sformatf("access at %h", d_a));

  // ------------------------------------------------------ vt-netd, a pass each 1 ms
  bit   host = 1'b0, drain = 1'b1, count_only = 1'b0;
  int   epoch = -1, n_tx = 0, n_full = 0;
  byte  txq [$], sendq [$], rxq [$];
  logic [3:0] h_mdm = 4'hC;                     // DSR, CTS, RI, DCD
  logic [7:0] h_brk = 8'd0;
  function automatic byte rb(input int b); return ddr.mem[W + (b >> 3)][8 * (b & 7) +: 8]; endfunction
  task automatic pass();
    logic [31:0] tw, tr, rw, rr;
    if (!host || ddr.mem[W + 7] != MAGIC) return;
    if (ddr.mem[W + 6] != 64'h001) err($sformatf("word 6 %h", ddr.mem[W + 6]));
    if (int'(ddr.mem[W + 0][7:0]) != epoch) begin
      epoch = int'(ddr.mem[W + 0][7:0]);
      h_brk = 8'd0;
      ddr.mem[W + 'h21] = {32'd0, ddr.mem[W + 'h20][31:0]};
      ddr.mem[W + 'h22] = {32'd0, ddr.mem[W + 'h23][31:0]};
      ddr.mem[W + 'h25] = 64'd0;
      ddr.mem[W + 5] = {32'h444E_5456, 24'd0, 8'(epoch)};
      return;
    end
    if (ddr.mem[W + 'h26][2:0] == 3'd0) return;
    ddr.mem[W + 'h25] = {48'd0, h_brk, 4'd0, h_mdm};
    tw = ddr.mem[W + 'h20][31:0]; tr = ddr.mem[W + 'h21][31:0];
    if (tw - tr > S) err($sformatf("TX distance %0d", tw - tr));
    if (tw - tr == S) n_full++;
    if (drain) begin
      while (tr != tw) begin
        byte b = rb('h1000 + int'(tr % S));
        if (txq.size() == 0) err($sformatf("byte %h came, none sent", b));
        else begin byte e = txq.pop_front(); if (b != e) err($sformatf("byte %h came, %h sent", b, e)); end
        tr++; n_tx++;
      end
      ddr.mem[W + 'h21] = {32'd0, tr};
    end
    rw = ddr.mem[W + 'h22][31:0]; rr = ddr.mem[W + 'h23][31:0];
    if (rw - rr > S) err($sformatf("RX distance %0d", rw - rr));
    while (rw - rr < S && sendq.size() != 0) begin
      int  o = 'h1000 + S + int'(rw % S);
      ddr.mem[W + (o >> 3)][8 * (o & 7) +: 8] = sendq.pop_front();
      rw++;
    end
    ddr.mem[W + 'h22] = {32'd0, rw};
  endtask
  always begin repeat (CLK_HZ / 1000) @(negedge clk); pass(); end

  // ------------------------------------------------------ the program: polls
  bit   reads = 1'b1, brk_ok = 1'b0;
  int   to_send = 0, n_sent = 0, n_rx = 0, n_brk = 0;
  logic [7:0] mask = 8'hFF;
  semaphore bus = new(1);
  task automatic acc(input bit w, input logic [1:0] a, input logic [15:0] v, output logic [15:0] q, input logic [1:0] b = 2'b11);
    bus.get();
    @(negedge clk); sel = 1'b1; we = w; addr = a; wd = v; be = b;
    #1 q = rd;
    @(posedge clk); #1 sel = 1'b0;
    bus.put();
  endtask
  task automatic wreg(input logic [1:0] a, input logic [15:0] v, input logic [1:0] b = 2'b11);
    logic [15:0] q; acc(1'b1, a, v, q, b);
  endtask
  task automatic is(input logic [1:0] a, input logic [15:0] want, input string what);
    logic [15:0] q; acc(1'b0, a, 16'd0, q);
    if (q != want) err($sformatf("%s: %h, want %h", what, q, want));
  endtask
  bit poll = 1'b0;
  always begin
    logic [15:0] c, v;
    repeat (20) @(posedge clk);
    if (poll) begin
      acc(1'b0, 2'd0, 16'd0, c);
      if (c[7] && reads) begin
        acc(1'b0, 2'd1, 16'd0, v);
        if (v[14]) err("silo overrun");
        else if (v[13] && v[7:0] == 8'd0 && brk_ok) n_brk++;
        else if (v[13:12] != 2'd0 || v[9:8] != 2'd2) err($sformatf("RBUF %h", v));
        else if (rxq.size() == 0) err($sformatf("character %h, none sent", v[7:0]));
        else begin byte e = rxq.pop_front(); if (v[7:0] != (e & mask)) err($sformatf("character %h, %h sent", v[7:0], e & mask)); n_rx++; end
      end
      if (c[15] && to_send != 0) begin
        byte b = byte'($urandom);
        if (c[9:8] != 2'd2) err($sformatf("line %0d offered", c[9:8]));
        if (on) txq.push_back(b & mask);
        wreg(2'd3, {8'd0, b}, 2'b01);
        to_send--; n_sent++;
      end
    end
  end
  // frames on the way in: no closer than their length
  int   cyc = 0, last = -1000000, gap = 1000000;
  logic rq = 1'b1, busy = 1'b0;
  int   flen = 1;
  always @(posedge clk) begin
    cyc++; rq <= rxd2;
    if (cyc - last >= flen - 32) busy <= 1'b0;
    if (rq && !rxd2 && !busy) begin if (cyc - last < gap) gap = cyc - last; last = cyc; busy <= 1'b1; end
  end

  task automatic ms(input int n); repeat (n * (CLK_HZ / 1000)) @(posedge clk); endtask
  task automatic line(input logic [3:0] sp, input logic [4:0] f, input int baud, input logic [7:0] fr, input int bits);
    ms(3);
    wreg(2'd1, {3'd0, 1'b1, sp, f, 3'd2});
    mask = 8'hFF >> (3 - int'(f[1:0]));
    flen = bits * 16 * 4 * ((CLK_HZ + 32 * baud) / (64 * baud)); ms(3);
    gap = 1000000; last = -1000000;
    if (on && ddr.mem[W + 'h27] != {24'd0, fr, 32'(baud)}) err($sformatf("descriptor +7 %h", ddr.mem[W + 'h27]));
  endtask
  task automatic give(input int n);
    repeat (n) begin byte b = byte'($urandom); sendq.push_back(b); rxq.push_back(b); end
  endtask
  task automatic settle(input int lim);
    int t = 0;
    while ((txq.size() != 0 || rxq.size() != 0 || to_send != 0) && t < lim) begin ms(1); t++; end
    if (t == lim) begin err($sformatf("left over: TX %0d RX %0d", txq.size(), rxq.size())); txq.delete(); rxq.delete(); end
  endtask
  task automatic setup();
    wreg(2'd0, 16'h0020); wreg(2'd2, 16'h0004); line(4'd15, 5'b00011, 19200, 8'h48, 10); poll = 1'b1;
  endtask

  initial begin
    logic [15:0] v;
    repeat (10) @(posedge clk); pwr_n = 1'b1;
    repeat (50) @(posedge clk); rst_n = 1'b1;

    // vt-netd absent, the port chosen: as without a modem port
    setup(); to_send = 50; ms(40);
    is(2'd3, 16'h0707, "MSR without vt-netd");
    if (on || tx_hold || !rxd2 || n_sent != 50 || ddr.mem[W + 'h20] != 0) err("absent: ring or hold used");
    if (ddr.mem[W + 7] != MAGIC || ddr.mem[W + 0][15:8] != 8'd1 || ddr.mem[W + 0][63:32] != 32'h3458_4156 || ddr.mem[W + 'h29] != 64'h3078_6176) err($sformatf("header %h %h", ddr.mem[W + 0], ddr.mem[W + 'h29]));
    // vt-netd there, the port off
    mode = 4'd0; host = 1'b1; ms(5);
    to_send = 20; ms(20);
    is(2'd3, 16'h0707, "MSR with the port off");
    if (!present || on || tx_hold || !rxd2 || ddr.mem[W + 'h20] != 0 || ddr.mem[W + 'h26] != 0) err("off: ring or hold used");
    $display("absent, off: MSR 0707, no hold");

    // on; modem signals
    mode = 4'd2; ms(5);
    if (!on || ddr.mem[W + 'h26] != 64'd2) err("not on");
    for (int i = 0; i < 16; i++) begin
      h_mdm = 4'(i); ms(3);
      is(2'd3, {5'd0, h_mdm[0], h_mdm[3], h_mdm[2], 5'd0, h_mdm[1], 2'd0}, "MSR");
    end
    h_mdm = 4'hD;
    for (int i = 0; i < 16; i++) begin
      wreg(2'd2, {4'd0, 4'(i), 8'h04}); ms(2);
      if (ddr.mem[W + 'h24][0] != i[2] || ddr.mem[W + 'h24][1] != i[0]) err($sformatf("TCR %h: +4 %h", i, ddr.mem[W + 'h24]));
    end
    $display("modem signals: DTR and RTS out, carrier, DSR, CTS and ring in");

    // speeds and formats, both ways at once
    n_tx = 0; n_rx = 0;
    begin
      static int sp [7] = '{15, 14, 12, 10, 7, 5, 11}, bd [7] = '{19200, 9600, 4800, 2400, 1200, 300, 3600}, n [7] = '{1500, 500, 200, 100, 60, 20, 100};
      static logic [4:0] f [7] = '{5'b00011, 5'b01010, 5'b11111, 5'b00000, 5'b00011, 5'b11010, 5'b01101};    // odd, parity, stop, length
      static logic [7:0] fr [7] = '{8'h48, 8'h67, 8'h98, 8'h45, 8'h48, 8'h57, 8'hA6};
      static int bits [7] = '{10, 10, 12, 7, 10, 10, 10};
      for (int i = 0; i < 7; i++) begin
        line(4'(sp[i]), f[i], bd[i], fr[i], bits[i]);
        to_send = n[i]; give(n[i]);
        settle(5000);
        if (gap < flen) err($sformatf("%0d baud: frames %0d clocks apart, a frame has %0d", bd[i], gap, flen));
        $display("%0d baud, %0d bits: %0d characters each way, frames %0d clocks apart of %0d", bd[i], bits[i], n[i], gap, flen);
      end
    end
    line(4'd15, 5'b00011, 19200, 8'h48, 10);

    // vt-netd takes nothing: the transmitter waits, loopback does not
    drain = 1'b0; to_send = 1500; n_full = 0; ms(700);
    if (!tx_hold || n_full == 0 || to_send == 0) err("full ring: no hold");
    begin int left = to_send; ms(50); if (to_send != left) err("sends into a full ring"); end
    poll = 1'b0; ms(1); wreg(2'd2, 16'h0004); wreg(2'd0, 16'h0028);
    ms(5);
    // what the DZ's buffer held is looped back, and is lost to the line
    acc(1'b0, 2'd1, 16'd0, v);
    if (v[15:8] != 8'h82) err($sformatf("loopback while held: %h", v));
    begin byte e = txq.pop_back(); if (v[7:0] != e) err($sformatf("loopback %h, want %h", v[7:0], e)); end
    wreg(2'd0, 16'h0020); poll = 1'b1;
    drain = 1'b1; settle(2000);
    $display("full transmit ring: held with %0d bytes to go, none lost", 1500 - n_sent % 1500);

    // the program does not read: the silo stays half full
    reads = 1'b0; give(300); ms(400);
    if (dz.cnt < 32 || dz.cnt > 34 || dz.oerr) err($sformatf("silo %0d overrun %b", dz.cnt, dz.oerr));
    begin int c0 = dz.cnt; reads = 1'b1; settle(2000); $display("no reader: silo stopped at %0d, none lost", c0); end

    // breaks
    brk_ok = 1'b1; h_brk = 8'd1; ms(300); give(5); settle(200); h_brk = 8'd2; ms(300);
    if (n_brk != 2) err($sformatf("%0d breaks came, 2 sent", n_brk));
    brk_ok = 1'b0;
    v = 16'(ddr.mem[W + 'h24][15:8]);
    poll = 1'b0; wreg(2'd3, 16'h0400, 2'b10); ms(20); wreg(2'd3, 16'h0000, 2'b10); ms(3); poll = 1'b1;
    if (ddr.mem[W + 'h24][15:8] != v[7:0] + 8'd1) err($sformatf("break count %h", ddr.mem[W + 'h24]));
    to_send = 5; settle(100);
    $display("breaks: 2 in, 1 out, characters after them whole");

    // receiver off: what comes waits
    ms(3); wreg(2'd1, 16'h0F1A); give(20); ms(50);
    if (rxq.size() != 20) err("sent to a receiver that is off");
    wreg(2'd1, 16'h1F1A); settle(100);
    $display("receiver off: 20 characters waited");

    // the machine's reset
    v = 16'(ddr.mem[W + 0][7:0]);
    poll = 1'b0; rst_n = 1'b0; repeat (300) @(posedge clk);
    if (present || on) err("on in reset");
    rst_n = 1'b1; is(2'd3, 16'h0707, "MSR after the reset"); ms(5);
    if (!on || ddr.mem[W + 0][7:0] == v[7:0] || ddr.mem[W + 0][7:0] == 8'd0) err($sformatf("epoch %h after %h", ddr.mem[W + 0][7:0], v));
    setup(); to_send = 100; give(100); settle(1000);
    $display("reset: epoch %0d, then %0d, characters again", v, ddr.mem[W + 0][7:0]);

    // vt-netd ends, starts again
    host = 1'b0; ddr.mem[W + 5] = 64'd0; ms(3);
    if (present || on || tx_hold) err("on without vt-netd");
    is(2'd3, 16'h0707, "MSR after vt-netd's end");
    n_sent = 0; to_send = 50; ms(40); if (n_sent != 50) err("held without vt-netd");
    ddr.mem[W + 7] = 64'd0; epoch = -1; host = 1'b1; ms(300);
    if (!on) err("not on again");
    to_send = 100; give(100); settle(1000);
    $display("vt-netd gone and back: characters again");

    if (errors == 0) $display("PASS modem"); else $display("%0d errors", errors);
    $finish;
  end
  initial begin #60s $display("FAIL timeout"); $finish; end
endmodule
`default_nettype wire
