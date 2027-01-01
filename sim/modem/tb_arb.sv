// The DDRAM port shared as in machine_ka49: 0 graphics, 1 disks and CD audio,
// 2 the CPU side, 3 the network and after it the serial ring. The first four
// ask at random with their bursts; the longest wait of each and the clocks the
// ring holds the port, first with the ring still, then with it moving bytes.
`default_nettype none
module tb_arb;
  logic clk = 1'b0, rst = 1'b1, quiet = 1'b1;
  always #10 clk = ~clk;

  logic [3:0]        rd = '0, we = '0, busy, rdy;       // graphics, disks, CPU side, network
  logic [3:0][7:0]   bc = '0;
  logic [3:0][28:0]  a;
  logic              r_rd, r_we, n_rd, n_we, d_busy, d_rdy, d_rd, d_we;
  logic [7:0]        r_bc, r_be, n_bc, n_be, d_bc, d_be;
  logic [28:0]       r_a, n_a, d_a;
  logic [63:0]       r_d, n_d, d_q, d_d;
  logic [3:0]        t_busy, t_rdy, l_busy, l_rdy;
  assign busy = {l_busy[0], t_busy[2:0]};
  assign rdy  = {l_rdy[0], t_rdy[2:0]};
  vxt_ddr_arb low (.clk, .reset(rst), .m_rd({2'b00, r_rd, rd[3]}), .m_we({2'b00, r_we, we[3]}), .m_addr({58'd0, r_a, a[3]}),
    .m_burstcnt({16'd0, r_bc, bc[3]}), .m_din({128'd0, r_d, 64'd3}), .m_be({16'd0, r_be, 8'hFF}), .m_busy(l_busy), .m_dout_ready(l_rdy), .m_dout(),
    .ddr_busy(t_busy[3]), .ddr_burstcnt(n_bc), .ddr_addr(n_a), .ddr_dout(d_q), .ddr_dout_ready(t_rdy[3]), .ddr_rd(n_rd), .ddr_din(n_d), .ddr_be(n_be), .ddr_we(n_we));
  vxt_ddr_arb top (.clk, .reset(rst), .m_rd({n_rd, rd[2:0]}), .m_we({n_we, we[2:0]}), .m_addr({n_a, a[2], a[1], a[0]}),
    .m_burstcnt({n_bc, bc[2], bc[1], bc[0]}), .m_din({n_d, 64'd2, 64'd1, 64'd0}), .m_be({n_be, 24'hFFFFFF}), .m_busy(t_busy), .m_dout_ready(t_rdy), .m_dout(),
    .ddr_busy(d_busy), .ddr_burstcnt(d_bc), .ddr_addr(d_a), .ddr_dout(d_q), .ddr_dout_ready(d_rdy), .ddr_rd(d_rd), .ddr_din(d_d), .ddr_be(d_be), .ddr_we(d_we));
  ddr_model #(.LAT(20), .AW(20)) ddr (.clk, .busy(d_busy), .burstcnt(d_bc), .addr(d_a), .dout(d_q), .dout_ready(d_rdy), .rd(d_rd), .din(d_d), .be(d_be), .we(d_we));

  logic       present;
  logic       tv = 1'b0, tr, rv;
  logic [7:0] td = '0, rq;
  int         n_out = 0, n_in = 0, errors = 0;
  mstr_serial_ring #(.N(1), .SZ(2), .PASS_CLKS(12500)) ring (.clk, .rst_n(!rst), .hold(quiet), .present, .epoch(), .model(64'd0), .nports(5'd1),
    .dtr(1'b1), .rts(1'b1), .tx_brk(1'b0), .mode(4'd3), .rate(32'd19200), .framing(8'h48), .geom(32'd0), .noscr(1'b0), .sgeom(128'd0), .label(64'd0),
    .tx_valid(tv), .tx_data(td), .tx_ready(tr), .tx_space(), .rx_valid(rv), .rx_data(rq), .rx_ready(1'b1), .rx_brk(), .dcd(), .ri(), .cts(), .dsr(), .state(), .listen_port(),
    .ddr_busy(l_busy[1]), .ddr_burstcnt(r_bc), .ddr_addr(r_a), .ddr_dout(d_q), .ddr_dout_ready(l_rdy[1]), .ddr_rd(r_rd), .ddr_din(r_d), .ddr_be(r_be), .ddr_we(r_we));

  // a byte each way per 26000 clocks, 19200 baud; vt-netd sends back what comes
  int bt = 0;
  always @(posedge clk) begin
    bt <= bt == 25999 ? 0 : bt + 1;
    tv <= present && bt == 0;
    if (tv && tr) begin td <= td + 8'd1; n_out++; end
    if (rv) begin if (rq != 8'(n_in)) begin errors++; $display("FAIL byte %h, want %h", rq, 8'(n_in)); end n_in++; end
  end
  always begin
    logic [31:0] w, r;
    repeat (50000) @(negedge clk);
    if (!quiet) begin
      ddr.mem['hA0005] = {32'h444E_5456, 24'd0, ddr.mem['hA0000][7:0]};
      w = ddr.mem['hA0020][31:0]; r = ddr.mem['hA0021][31:0];
      while (r != w) begin
        ddr.mem['hA0400 + ((r % 4096) >> 3)][8 * (r % 8) +: 8] = ddr.mem['hA0200 + ((r % 4096) >> 3)][8 * (r % 8) +: 8];
        r++;
      end
      ddr.mem['hA0021] = 64'(r); ddr.mem['hA0022] = 64'(r);
    end
  end

  // masters: idle, ask, burst
  int  worst [4] = '{0, 0, 0, 0}, n [4] = '{0, 0, 0, 0}, sum [4] = '{0, 0, 0, 0};
  bit  go = 1'b0;
  genvar g;
  generate for (g = 0; g < 4; g++) begin : m
    assign a[g] = 29'h0600_0000 + 29'(g) * 29'h2_0000;
    initial forever begin
      int t, len, k;
      static int most [4] = '{32, 64, 4, 193}, rest [4] = '{120, 900, 400, 4000};
      repeat ($urandom_range(1, rest[g])) @(posedge clk);
      if (go) begin
        #1 len = g == 2 ? ($urandom_range(0, 1) != 0 ? 4 : 1) : $urandom_range(1, most[g]);
        bc[g] = 8'(len); if ($urandom_range(0, 1) != 0) rd[g] = 1'b1; else we[g] = 1'b1;
        t = 0;
        do begin @(negedge clk); t++; end while (busy[g]);
        if (t > worst[g]) worst[g] = t;
        n[g]++; sum[g] += t;
        if (rd[g]) begin
          @(posedge clk) #1 rd[g] = 1'b0;
          k = 0; while (k < len) begin @(negedge clk); if (rdy[g]) k++; end
        end else begin
          k = 1;
          while (k < len) begin @(posedge clk); @(negedge clk); if (!busy[g]) k++; end
          @(posedge clk) #1 we[g] = 1'b0;
        end
      end
    end
  end endgenerate

  // clocks the ring holds the port, in all and in one piece
  int own = 0, own_most = 0, own_all = 0, cyc = 0;
  always @(posedge clk) if (go) begin
    cyc++;
    if (top.g == 2'd3 && top.st != 2'd0 && low.g == 2'd1 && low.st != 2'd0) begin own++; own_all++; if (own > own_most) own_most = own; end
    else own = 0;
  end

  int w0 [4]; real a0 [4];
  initial begin
    repeat (20) @(posedge clk); rst = 1'b0;
    go = 1'b1; repeat (4000000) @(posedge clk); go = 1'b0; repeat (5000) @(posedge clk);
    if (own_all != 0) begin errors++; $display("FAIL the ring moves while held"); end
    for (int i = 0; i < 4; i++) begin w0[i] = worst[i]; a0[i] = real'(sum[i]) / n[i]; worst[i] = 0; n[i] = 0; sum[i] = 0; end
    quiet = 1'b0; cyc = 0; repeat (200000) @(posedge clk);
    if (!present) begin errors++; $display("FAIL vt-netd not seen"); end
    go = 1'b1; repeat (4000000) @(posedge clk); go = 1'b0; repeat (5000) @(posedge clk);
    for (int i = 0; i < 4; i++) $display("master %0d: wait at most %0d clocks, mean %0.1f; with the ring %0d, %0.1f", i, w0[i], a0[i], worst[i], real'(sum[i]) / n[i]);
    $display("the ring: %0d bytes out, %0d in; %0.2f %% of the port, at most %0d clocks in one piece", n_out, n_in, 100.0 * own_all / cyc, own_most);
    if (n_in < 100 || own_most > 60) begin errors++; $display("FAIL"); end
    if (errors == 0) $display("PASS arb");
    $finish;
  end
endmodule
`default_nettype wire
