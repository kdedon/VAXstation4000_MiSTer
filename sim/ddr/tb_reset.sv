// RESET while the DDRAM port is in use: the framework's terminator, the
// arbiters and the clients as in machine_ka49, and a port that checks.
// Per round: some time of traffic, RESET, then a ROM download that must end;
// all the clients must go on, with the right data.
//   +gfx=0 +net=1 +line=1 +rnd=1   who uses the port beside the loader
//   +store=1  the CPU side's port is the board's store with the cache's data, never at rest
//   +lost=1   the port loses a read under way at some RESETs
//   +n= rounds, +seed=
`default_nettype none

// a client with random bursts, which checks what it reads
module mst #(parameter [28:0] BASE = 0, parameter MAX = 16, SPAN = 256, REST = 60, CUT = 0) (
  input  logic clk, on, cut, busy, rdy, input logic [63:0] q,
  output logic rd, we, output logic [28:0] a, output logic [7:0] bc, be, output logic [63:0] d,
  output int n, bad);
  logic [63:0] sh [int];
  int t = 5, k = 0; logic wt = 0; logic [34:0] gen = 0;
  initial begin rd = 0; we = 0; a = BASE; bc = 1; n = 0; bad = 0; end
  assign be = 8'hFF;
  assign d  = {a + 29'(k), gen};
  always @(posedge clk) begin
    int len;
    if (cut && CUT != 0) begin rd <= 0; we <= 0; wt <= 0; k <= 0; t <= 20; end
    else if (wt) begin
      if (rdy) begin
        logic [28:0] x; x = a + 29'(k);
        if (q !== (sh.exists(int'(x)) ? sh[int'(x)] : {x, 35'h5_5AA5_0FF0}) && CUT == 0) begin
          bad++; if (bad < 5) $display("FAIL %m read %h: %h at %0t", x, q, $time);
        end
        k <= k + 1;
        if (k == int'(bc) - 1) begin wt <= 0; k <= 0; n++; t <= $urandom_range(0, REST); end
      end
    end else if (rd) begin
      if (!busy) begin rd <= 0; wt <= 1; k <= 0; end
    end else if (we) begin
      if (!busy) begin
        sh[int'(a) + k] = d; k <= k + 1;
        if (k == int'(bc) - 1) begin we <= 0; k <= 0; n++; t <= $urandom_range(0, REST); end
      end
    end else if (t != 0) t <= t - 1;
    else if (on) begin
      len = $urandom_range(0, 2) == 0 ? 1 : $urandom_range(1, MAX);
      a <= BASE + 29'($urandom_range(0, SPAN - len)); bc <= 8'(len); gen <= {$urandom, 3'd2}; k <= 0;
      if ($urandom_range(0, 1) != 0) rd <= 1; else we <= 1;
    end
  end
endmodule

// the board's store as references with force hit use it, one after the other
module bst (
  input  logic clk, rst, on, busy, rdy, input logic [63:0] q,
  output logic rd, we, output logic [28:0] a, output logic [7:0] be, output logic [63:0] d,
  output int n, bad, forgot);
  bit rom = 1;        // after a reset the boot ROM's lines come first: from the same port, once the store is done
  logic go = 0, w = 0, sw = 0, act = 0, xb, xc, xg, xs, xk; logic [17:2] x = 0; logic [31:0] v = 0, xr; logic [3:0] m = 0; logic [7:0] ck = 0, syn; logic [20:0] xa;
  logic [35:0] sh [int]; bit right [int];     // bytes known, longword; a quadword's check bits made right
  initial begin n = 0; bad = 0; forgot = 0; end
  ka49_bcache bc (.clk, .rst, .go, .we(w), .a(x), .syn_on(1'b1), .syn, .busy(xb), .chk(xc), .s_go(xg), .s_adr(xa), .s_ack(xk), .s_sh(xs), .s_rdat(xr[8:0]));
  ka49_aux aux (.clk, .rst, .go(xg), .we(w), .adr(xa), .dat(xc ? {23'd0, !sw, ck} : v), .be(xc ? 4'hF : m), .sh(xs), .ack(xk), .rdat(xr),
    .ddr_busy(busy), .ddr_addr(a), .ddr_dout(q), .ddr_dout_ready(rdy), .ddr_rd(rd), .ddr_we(we), .ddr_din(d), .ddr_be(be));
  always @(posedge clk) begin
    logic [35:0] k; int l;
    go <= 0; l = int'({x[17:5], x[4:3] - 2'd1});
    if (rst) begin
      if (act && w) begin sh.delete(int'(x)); right.delete(int'(x[17:3])); forgot++; end   // perhaps done
      act <= 0; rom <= 1;
    end else if (rom) rom <= rd || we || aux.wait_rd || xk;
    else if (act && xk && !xb) begin
      k = sh.exists(int'(x)) ? sh[int'(x)] : 36'd0; n++; act <= 0;
      if (w) begin
        for (int i = 0; i < 4; i++) if (m[i]) begin k[8*i +: 8] = v[8*i +: 8]; k[32 + i] = 1; end
        sh[int'(x)] = k; right[int'(x[17:3])] = !sw;
      end else begin
        for (int i = 0; i < 4; i++) if (k[32 + i] && xr[8*i +: 8] !== k[8*i +: 8]) begin bad++; if (bad < 5) $display("FAIL %m read %h: %h, not %h, at %0t", x, xr, k[31:0], $time); end
        if (right.exists(l) && right[l] && syn != 0) begin bad++; if (bad < 5) $display("FAIL %m syndrome %h at %h, %0t", syn, x, $time); end
      end
    end else if (!act && on) begin
      act <= 1; go <= 1; w <= 1'($urandom); sw <= $urandom_range(0, 3) == 0; ck <= 8'($urandom); m <= 4'($urandom_range(1, 15)); v <= $urandom;
      x <= {{8{1'($urandom)}}, 8'($urandom)};
    end
  end
endmodule

module tb_reset;
  localparam [28:0] FB = 29'h0600_0000, RD = 29'h0601_0000, RC = 29'h0602_0000, NET = 29'h0608_0000, SER = 29'h060A_0000, ROM = 29'h061A_0000;
  logic clk = 0, clk_pix = 0, RESET = 1, rst_mem = 1, rst_cpu = 1;
  always #10 clk = ~clk;
  always #5.76 clk_pix = ~clk_pix;
  bit gfx = 1, net = 1, line = 1, rnd = 1, lost = 0, store = 0;
  int errors = 0;
  bit stuck = 0;

  // ------------------------------------------------------------ the clients
  logic v_hold, v_rd, v_busy, v_rdy, v_last; logic [18:0] v_addr; logic [7:0] v_bc;
  logic g_rd, g_we, e_rd, e_we, e_busy, e_rdy; logic [28:0] g_a, e_a; logic [7:0] g_bc, g_be, e_bc, e_be; logic [63:0] e_d, q;
  logic [3:0] tb, tr, lb, lr;
  gfx_scan scan (.clk, .rst(rst_cpu), .line(), .vbf(1'b0), .run(1'b0), .lego(1'b0), .lg_adr(22'd0), .lg_n(11'd0), .iw_req(), .iw_port(), .iw_d(), .iw_ack(1'b0),
    .hold(v_hold), .rd(v_rd), .addr(v_addr), .bc(v_bc), .busy(v_busy || !gfx), .rdy(v_rdy), .last(v_last), .dout(q),
    .clk_pix, .direct(1'b0), .pix(), .px(), .py(), .de(), .hs(), .vs(), .late());
  mst #(.BASE(29'h40000), .MAX(64), .SPAN(4096), .REST(300), .CUT(1)) eng (.clk, .on(rnd && !rst_cpu), .cut(rst_cpu), .busy(e_busy), .rdy(e_rdy), .q, .rd(e_rd), .we(e_we), .a(e_a), .bc(e_bc), .be(e_be), .d(e_d), .n(), .bad());
  gfx_mem gmem (.clk, .rst(rst_mem), .erst(rst_cpu), .v_hold(v_hold && gfx), .v_rd(v_rd && gfx), .v_addr, .v_bc, .v_busy, .v_rdy, .v_last,
    .e_rd, .e_we, .e_addr(e_a[18:0]), .e_bc, .e_be, .e_busy, .e_rdy, .r_rd(1'b0), .r_addr(15'd0), .r_busy(), .r_rdy(),
    .m_busy(tb[0]), .m_rdy(tr[0]), .m_rd(g_rd), .m_we(g_we), .m_addr(g_a), .m_bc(g_bc), .m_be(g_be));
  initial #1 scan.vc = 11'd1058;        // the first frame is nearly over
  int n_v = 0;
  always @(posedge clk) if (v_rdy) begin n_v++; if (q[63:35] !== (FB | 29'(v_addr))) begin errors++; $display("FAIL picture %h: %h at %0t", v_addr, q, $time); end end

  logic d_rd, d_we; logic [28:0] d_a; logic [7:0] d_bc, d_be; logic [63:0] d_d; int n_d, x_d;
  mst #(.BASE(RD), .MAX(16), .REST(400)) dsk (.clk, .on(rnd), .cut(1'b0), .busy(tb[1]), .rdy(tr[1]), .q, .rd(d_rd), .we(d_we), .a(d_a), .bc(d_bc), .be(d_be), .d(d_d), .n(n_d), .bad(x_d));

  logic c_rd, c_we; logic [28:0] c_a; logic [7:0] c_bc, c_be; logic [63:0] c_d; int n_c, x_c;
  logic dl = 0, iow = 0, iowait, l_we, l_busy, rom_ok; logic [26:0] ioa = 0; logic [7:0] iod = 0, l_be; logic [28:0] l_a; logic [63:0] l_d;
  logic mine1 = 0;                      // the loader has the CPU side's port
  wire  mine = store ? l_busy : mine1;  // the board's store waits for it like that
  logic r_rd, r_we, b_rd, b_we; logic [28:0] r_a, b_a; logic [7:0] r_bc, r_be, b_be; logic [63:0] r_d, b_d; int n_r, x_r, n_b, x_b, n_f;
  assign c_rd = store ? b_rd : r_rd, c_we = store ? b_we : r_we, c_a = store ? b_a : r_a, c_bc = store ? 8'd1 : r_bc, c_be = store ? b_be : r_be, c_d = store ? b_d : r_d;
  assign n_c = store ? n_b : n_r, x_c = x_r + x_b;
  always @(posedge clk) mine1 <= l_busy && (mine1 || !r_rd && !r_we && !cpu.wt);
  mst #(.BASE(RC), .MAX(4), .REST(200)) cpu (.clk, .on(rnd && !l_busy && !store), .cut(1'b0), .busy(tb[2] || mine1), .rdy(tr[2]), .q, .rd(r_rd), .we(r_we), .a(r_a), .bc(r_bc), .be(r_be), .d(r_d), .n(n_r), .bad(x_r));
  bst brd (.clk, .rst(rst_cpu), .on(rnd && store), .busy(tb[2] || mine), .rdy(tr[2]), .q, .rd(b_rd), .we(b_we), .a(b_a), .be(b_be), .d(b_d), .n(n_b), .bad(x_b), .forgot(n_f));
  ka49_load load (.clk, .ioctl_download(dl), .ioctl_index(16'd0), .ioctl_wr(iow), .ioctl_addr(ioa), .ioctl_dout(iod), .ioctl_wait(iowait),
    .ddr_busy(tb[2] || !mine), .ddr_we(l_we), .ddr_addr(l_a), .ddr_din(l_d), .ddr_be(l_be), .busy(l_busy), .rom_ok, .opt_ok());

  // network ring: frames out and in
  logic n_rd, n_we; logic [28:0] n_a; logic [7:0] n_bc, n_be; logic [63:0] n_d2;
  logic tv = 0, tl, tx_r, rv, rl; logic [7:0] td, rq;
  vxt_netring #(.BASE(NET)) nring (.clk, .reset(rst_mem), .enable(net), .iface(3'd4), .mac_ok(1'b1), .mac(48'h08002B123456), .main_mac_ok(), .main_mac(),
    .tx_valid(tv), .tx_data(td), .tx_last(tl), .tx_abort(1'b0), .tx_ready(tx_r), .rx_valid(rv), .rx_data(rq), .rx_last(rl), .rx_room(1'b1),
    .ddr_busy(lb[0]), .ddr_burstcnt(n_bc), .ddr_addr(n_a), .ddr_dout(q), .ddr_dout_ready(lr[0]), .ddr_rd(n_rd), .ddr_din(n_d2), .ddr_be(n_be), .ddr_we(n_we));
  logic s_rd, s_we; logic [28:0] s_a; logic [7:0] s_bc, s_be; logic [63:0] s_d;
  mstr_serial_ring #(.N(1), .SZ(2), .PASS_CLKS(700)) sring (.clk, .rst_n(!rst_mem), .hold(!line || rst_cpu), .present(), .epoch(), .model(64'd0), .nports(5'd1),
    .dtr(1'b1), .rts(1'b1), .tx_brk(1'b0), .mode(4'd3), .rate(32'd19200), .framing(8'h48), .geom(32'd0), .noscr(1'b0), .sgeom(128'd0), .label(64'd0),
    .tx_valid(1'b0), .tx_data(8'd0), .tx_ready(), .tx_space(), .rx_valid(), .rx_data(), .rx_ready(1'b1), .rx_brk(), .dcd(), .ri(), .cts(), .dsr(), .state(), .listen_port(),
    .ddr_busy(lb[1]), .ddr_burstcnt(s_bc), .ddr_addr(s_a), .ddr_dout(q), .ddr_dout_ready(lr[1]), .ddr_rd(s_rd), .ddr_din(s_d), .ddr_be(s_be), .ddr_we(s_we));

  // ------------------------------------------------------------ the arbiters
  logic w_rd, w_we; logic [28:0] w_a; logic [7:0] w_bc, w_be; logic [63:0] w_d;
  vxt_ddr_arb net_arb (.clk, .reset(rst_mem), .m_rd({2'b00, s_rd, n_rd}), .m_we({2'b00, s_we, n_we}), .m_addr({58'd0, s_a, n_a}), .m_burstcnt({16'd0, s_bc, n_bc}),
    .m_din({128'd0, s_d, n_d2}), .m_be({16'd0, s_be, n_be}), .m_busy(lb), .m_dout_ready(lr), .m_dout(),
    .ddr_busy(tb[3]), .ddr_burstcnt(w_bc), .ddr_addr(w_a), .ddr_dout(q), .ddr_dout_ready(tr[3]), .ddr_rd(w_rd), .ddr_din(w_d), .ddr_be(w_be), .ddr_we(w_we));
  logic u_rd, u_we, u_busy, u_rdy; logic [28:0] u_a; logic [7:0] u_bc, u_be; logic [63:0] u_d;
  vxt_ddr_arb ddr_arb (.clk, .reset(rst_mem), .m_rd({w_rd, c_rd && !mine, d_rd, g_rd}), .m_we({w_we, mine ? l_we : c_we, d_we, g_we}),
    .m_addr({w_a, mine ? l_a : c_a, d_a, g_a}), .m_burstcnt({w_bc, mine ? 8'd1 : c_bc, d_bc, g_bc}), .m_din({w_d, mine ? l_d : c_d, d_d, {FB[28:19], e_d[53:0]}}),
    .m_be({w_be, mine ? l_be : c_be, d_be, g_be}), .m_busy(tb), .m_dout_ready(tr), .m_dout(),
    .ddr_busy(u_busy), .ddr_burstcnt(u_bc), .ddr_addr(u_a), .ddr_dout(q), .ddr_dout_ready(u_rdy), .ddr_rd(u_rd), .ddr_din(u_d), .ddr_be(u_be), .ddr_we(u_we));

  // each side sees RESET at its own clock, up to one apart
  logic p_rd, p_we, p_busy, p_rdy; logic [28:0] p_a; logic [7:0] p_bc, p_be; logic [63:0] p_d;
  bit j0 = 0, j1 = 0; logic RESET_d = 1;
  always @(posedge clk) RESET_d <= RESET;
  wire r_term = j0 ? RESET_d : RESET, r_core = j1 ? RESET_d : RESET;
`ifdef GUARD
  ddr_guard guard (.clk, .rst(rst_mem), .reset_in(r_core), .u_busy, .u_burstcnt(u_bc), .u_addr(u_a), .u_dout_ready(u_rdy), .u_rd, .u_be, .u_we,
    .ddr_busy(p_busy), .ddr_burstcnt(p_bc), .ddr_addr(p_a), .ddr_dout_ready(p_rdy), .ddr_rd(p_rd), .ddr_be(p_be), .ddr_we(p_we));
`else
  assign u_busy = p_busy, u_rdy = p_rdy, p_bc = u_bc, p_a = u_a, p_rd = u_rd, p_be = u_be, p_we = u_we;
`endif
  assign p_d = u_d;

  // -------------------------------------------- the framework's end of it
  logic r0 = 1, r1 = 1;
  always @(posedge clk) begin r0 <= r_term; r1 <= r0; end
  logic f_busy, f_rd, f_we, f_rdy = 0; logic [7:0] f_bc, f_be; logic [28:0] f_a; logic [63:0] f_d, f_q = 0;
  f2sdram_safe_terminator #(64, 8) term (.clk, .rst_req_sync(r1),
    .waitrequest_master(f_busy), .burstcount_master(f_bc), .address_master(f_a), .readdata_master(f_q), .readdatavalid_master(f_rdy), .read_master(f_rd),
    .writedata_master(f_d), .byteenable_master(f_be), .write_master(f_we),
    .waitrequest_slave(p_busy), .burstcount_slave(p_bc), .address_slave(p_a), .readdata_slave(q), .readdatavalid_slave(p_rdy), .read_slave(p_rd),
    .writedata_slave(p_d), .byteenable_slave(p_be), .write_slave(p_we));

  // ------------------------------------------------------------ the port
  logic [63:0] mem [int];
  int rq_a [$], rq_n [$], lat = 0, owe = 0, wa = 0, slow = 0, n_lost = 0, n_swal = 0, n_void = 0, n_bad = 0;
  bit lose = 0, w_c1 = 0;
  function automatic logic [63:0] get(int x); return mem.exists(x) ? mem[x] : {29'(x), 35'h5_5AA5_0FF0}; endfunction
  initial f_busy = 0;
  always @(posedge clk) begin
    f_busy <= slow != 0 ? 1'b1 : $urandom_range(0, 3) == 0;
    slow <= slow != 0 ? slow - 1 : $urandom_range(0, 200) == 0 ? $urandom_range(1, 40) : 0;
    f_rdy <= 0;
    if (f_we && !f_busy) begin
      logic [63:0] w; int x;
      x = owe != 0 ? wa : int'(f_a);
      w = get(x);
      for (int i = 0; i < 8; i++) if (f_be[i]) w[8*i +: 8] = f_d[8*i +: 8];
      if (f_be != 0) mem[x] = w; else n_void++;
      if (f_be != 0 && (x >= int'(FB) && x < int'(NET)) && f_d[63:35] !== 29'(x)) begin n_bad++; if (n_bad < 5) $display("FAIL write at %h has %h, %0t", x, f_d, $time); end
      wa = x + 1; owe = (owe != 0 ? owe : int'(f_bc)) - 1;
    end
    if (f_rd && !f_busy) begin
      if (owe != 0) begin n_bad++; if (n_bad < 5) $display("FAIL read in an open write burst, %0t", $time); end
      rq_a.push_back(int'(f_a)); rq_n.push_back(int'(f_bc));
      if (rq_a.size() == 1) lat = $urandom_range(0, 40) == 0 ? $urandom_range(0, 1500) : $urandom_range(6, 40);
    end
    if (lose && rq_a.size() != 0) begin rq_a.delete(); rq_n.delete(); n_lost++; end
    if (rq_a.size() != 0) begin
      if (lat != 0) lat--;
      else if ($urandom_range(0, 7) != 0) begin
        f_rdy <= 1; f_q <= get(rq_a[0]); rq_a[0]++; rq_n[0]--;
        if (rq_n[0] == 0) begin void'(rq_a.pop_front()); void'(rq_n.pop_front()); lat = $urandom_range(6, 40); end
      end
    end
    // a waiting command stays, unless its own master was reset
    if (w_c1 && !(p_rd || p_we) && !term.terminating && !rst_cpu) begin n_bad++; if (n_bad < 5) $display("FAIL a waiting command is withdrawn, %0t", $time); end
    w_c1 = (p_rd || p_we) && p_busy;
    if ((p_rd || p_we && p_be != 0) && !p_busy && !(p_rd ? f_rd : f_we)) n_swal++;
  end

  // ------------------------------------- Main's end of the network ring
  function automatic logic [63:0] fw(int s, int i); return {29'(s), 3'd5, 32'(i)}; endfunction
  int f_out = 0, f_in = 0, f_chk = 0, tn = 0, ti = 0, rxi = 0, txl = 0; logic [63:0] m_len;
  function automatic logic [7:0] by(logic [63:0] w, int i); return w[8 * (i % 8) +: 8]; endfunction
  function automatic logic [31:0] lo(logic [63:0] w); return w[31:0]; endfunction
  assign td = by(fw(tn, ti / 8), ti), tl = ti == txl - 1;
  always @(posedge clk) begin
    if (!tv) begin
      if (net && rnd && nring.live) begin tv <= 1; ti <= 0; txl <= 8 * $urandom_range(8, 192); end
    end else if (tx_r) begin
      ti <= ti + 1; if (tl) begin tv <= 0; tn <= tn + 1; end
    end
    if (rv) begin
      if (rq !== by(fw(f_in, rxi / 8), rxi)) begin errors++; if (errors < 9) $display("FAIL frame in %0d byte %0d: %h at %0t", f_in, rxi, rq, $time); end
      rxi++; if (rl) begin f_in++; rxi = 0; end
    end
  end
  int rx_sent = 0;
  always begin
    repeat (300) @(negedge clk);
    if (net && rnd && nring.live) begin
      logic [31:0] w, r;
      w = lo(get(int'(NET) + 1)); r = lo(get(int'(NET) + 2));
      if (get(int'(NET) + 2) === {NET + 29'd2, 35'h5_5AA5_0FF0}) r = 0;
      while (r != w) begin
        int s; s = int'(NET) + 'h200 + 256 * int'(r[2:0]);
        for (int i = 0; i < int'(mem[s][11:0]) / 8; i++) if (get(s + 1 + i) !== fw(f_out, i)) begin errors++; if (errors < 9) $display("FAIL frame out %0d word %0d: %h at %0t", f_out, i, get(s + 1 + i), $time); end
        r++; f_out++;
      end
      mem[int'(NET) + 2] = 64'(r);
      if (32'(rx_sent) - lo(get(int'(NET) + 4)) < 4 || rx_sent == 0) begin
        int s, l; s = int'(NET) + 'hA00 + 256 * (rx_sent % 8); l = $urandom_range(8, 192);
        mem[s] = 64'(8 * l); for (int i = 0; i < l; i++) mem[s + 1 + i] = fw(rx_sent, i);
        rx_sent++;
      end
      mem[int'(NET) + 3] = 64'(rx_sent);
    end
  end

  // ------------------------------------------------------------ the rounds
  int N = 200, seed = 1, m0, m1, m2, m3;
  task clocks(int k); repeat (k) @(negedge clk); endtask
  initial begin
    void'($value$plusargs("n=%d", N)); void'($value$plusargs("seed=%d", seed)); void'($urandom(seed));
    void'($value$plusargs("gfx=%d", gfx)); void'($value$plusargs("net=%d", net)); void'($value$plusargs("line=%d", line));
    void'($value$plusargs("rnd=%d", rnd)); void'($value$plusargs("lost=%d", lost)); void'($value$plusargs("store=%d", store));
    mem[int'(NET) + 2] = 0; mem[int'(NET) + 3] = 0; mem[int'(NET) + 4] = 0;
    clocks(300); rst_mem = 0; clocks(500);
    RESET = 0; clocks(5000); if (!rnd) rst_cpu = !line; else rst_cpu = 0;
    for (int r = 0; r < N && !stuck; r++) begin
      int b [4], t;
      clocks($urandom_range(0, 7) == 0 ? 20000 : $urandom_range(5000, 7000)); clocks($urandom_range(0, 50));
      j0 = bit'($urandom_range(0, 1)); j1 = bit'($urandom_range(0, 1));
      RESET = 1; lose = lost && $urandom_range(0, 1) != 0;
      clocks(6); if (rnd) rst_cpu = 1;
      if (lose) begin clocks($urandom_range(1, 30)); lose = 0; end
      clocks($urandom_range(0, 3) == 0 ? $urandom_range(4, 60) : $urandom_range(60, 9000));
      RESET = 0; clocks($urandom_range(0, 1) != 0 ? 3 : 6000);
      // the download
      dl = 1; clocks(2);
      for (int i = 0; i < 24 && !stuck; i++) begin
        ioa = 27'(i); iod = 8'(i * 7 + r); iow = 1; clocks(1); iow = 0; t = 0;
        do begin clocks(1); t++; end while (iowait && t < 60000);
        if (iowait) begin stuck = 1; errors++; $display("FAIL round %0d: the download stops at byte %0d; top arbiter state %0d for port %0d", r, i, ddr_arb.st, ddr_arb.g); end
        clocks(2);
      end
      dl = 0; clocks(5);
      if (!stuck) for (int i = 0; i < 24; i++) if (by(get(int'(ROM) + i / 8), i) !== 8'(i * 7 + r)) begin errors++; $display("FAIL round %0d ROM byte %0d", r, i); end
      if (rnd) rst_cpu = 0;
      b = '{n_v, n_d, n_c, f_out}; t = 0;
      do begin clocks(500); t++; end while (t < 100 && !stuck && (gfx && n_v == b[0] || rnd && (n_d == b[1] || n_c == b[2]) || rnd && net && f_out == b[3]));
      if (!stuck && (gfx && n_v == b[0] || rnd && (n_d == b[1] || n_c == b[2]) || rnd && net && f_out == b[3])) begin
        stuck = 1; errors++; $display("FAIL round %0d: a client stands still: %0d %0d %0d %0d", r, n_v - b[0], n_d - b[1], n_c - b[2], f_out - b[3]); $display("  network ring: state %0d live %0d frames %0d taken %0d buffer full %0d, sender %0d at %0d of %0d; arbiters %0d.%0d %0d.%0d", nring.state, nring.live, nring.tx_wr, nring.m_tx_rd, nring.cap_full, tv, ti, txl, ddr_arb.st, ddr_arb.g, net_arb.st, net_arb.g);
      end
      if (errors + x_d + x_c + n_bad > 8) stuck = 1;
    end
    foreach (dsk.sh[x]) if (!stuck && !dsk.we && get(x) !== dsk.sh[x]) begin errors++; $display("FAIL lost write %h", x); end
    foreach (cpu.sh[x]) if (!stuck && !cpu.we && get(x) !== cpu.sh[x]) begin errors++; $display("FAIL lost write %h", x); end
    if (net && !stuck && get(int'(NET) + 7) !== 64'h3154_454E_5254_534D) begin errors++; $display("FAIL the ring is not declared"); end
    $display("%0d picture words, %0d and %0d transfers, frames %0d out %0d in; swallowed %0d, lost by the port %0d, empty beats %0d", n_v, n_d, n_c, f_out, f_in, n_swal, n_lost, n_void);
    if (store) $display("the board's store: %0d references, %0d writes cut off by a reset", n_b, n_f);
    if (store && n_f == 0) begin errors++; $display("FAIL no write was cut off"); end
    if (errors + x_d + x_c + n_bad == 0) $display("PASS reset"); else $display("FAILED");
    $finish;
  end
endmodule
`default_nettype wire
