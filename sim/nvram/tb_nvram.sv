// nvram_file with the clock chip: the date the chip gets from the MiSTer's clock.
// The reference counts days one by one.
`timescale 1ns/1ps
module tb_nvram;
  logic clk = 0, rst = 1;
  always #10 clk = ~clk;

  logic [64:0] rtc = 0;
  logic [4:0]  tz = 0;
  logic        img_mounted = 0, sd_rd, sd_wr, sd_ack = 0, sd_buff_wr = 0, h_we, h_seed, nv_chg;
  logic [63:0] img_size = 0;
  logic [13:0] sd_buff_addr = 0;
  logic [7:0]  sd_buff_dout = 0, sd_buff_din, h_wd, h_rd;
  logic [5:0]  h_addr;
  logic [54:0] h_time;
  logic        sel = 0, we = 0, busy, y_we;
  logic [5:0]  addr = 0;
  logic [7:0]  wd = 0, rd;

  nvram_file #(.QUIET(200)) dut (.*, .img_readonly(1'b0), .y_wd(wd));
  assign y_we = sel && we && !busy && addr == 6'd9;
  kmin_rtc #(.YEAR(7'd82)) chip (.clk, .rst_n(!rst), .reset_n(!rst), .tick(1'b0), .sel, .we, .addr, .wd, .busy, .rd, .irq(), .dbg(),
    .h_we, .h_addr, .h_wd, .h_rd, .h_seed, .h_time, .nv_chg);

  int bad = 0, tests = 0;

  function automatic int days(input int y, m);
    case (m)
      2:           return y % 4 == 0 ? 29 : 28;
      4, 6, 9, 11: return 30;
      default:     return 31;
    endcase
  endfunction
  function automatic void next(inout int y, m, d);
    if (++d > days(y, m)) begin d = 1; if (++m > 12) begin m = 1; y++; end end
  endfunction
  function automatic logic [7:0] bcd(input int v);
    return {4'(v / 10), 4'(v % 10)};
  endfunction

  task automatic reg_rd(input int a, output int v);
    @(negedge clk);
    while (busy) @(negedge clk);
    sel = 1; we = 0; addr = 6'(a);
    #1 v = int'(rd);
    @(negedge clk) sel = 0;
  endtask

  task automatic reg_wr(input int a, v);
    @(negedge clk);
    while (busy) @(negedge clk);
    sel = 1; we = 1; addr = 6'(a); wd = 8'(v);
    @(negedge clk) sel = 0; we = 0;
  endtask

  // the MiSTer's clock at 20yy-mo-d h:34:56, zone z hours from UTC; the chip has to show
  // the UTC date counted from 1 January of year base
  task automatic check(input int y, mo, d, h, z, base);
    int uy = y, um = mo, ud = d, uh = h - z, ry, rm, rd_, cy = 82, cm = 1, cd = 1, v[10];
    if (uh >= 24) begin uh -= 24; next(uy, um, ud); end
    if (uh < 0) begin
      uh += 24;
      if (--ud == 0) begin if (--um == 0) begin um = 12; uy--; end ud = days(uy, um); end
    end
    ry = base; rm = 1; rd_ = 1;
    while (ry != uy || rm != um || rd_ != ud) begin next(ry, rm, rd_); next(cy, cm, cd); end
    tz = z == 0 ? 5'd0 : z < 0 ? 5'(-z) : 5'(z + 12);
    rtc = {~rtc[64], 13'd0, 3'd4, bcd(y), bcd(mo), bcd(d), bcd(h), 8'h34, 8'h56};
    repeat (4) @(posedge clk);
    mount(f);                               // the time is set again after each file
    repeat (600) @(posedge clk);
    foreach (v[i]) reg_rd(i, v[i]);
    tests++;
    if (v[9] != cy || v[8] != cm || v[7] != cd || v[4] != uh || v[2] != 34 || v[0] != 56) begin
      bad++;
      $display("FAIL 20%02d-%02d-%02d %02d:34 zone %0d base %0d: chip %0d-%0d-%0d %0d:%0d:%0d, want %0d-%0d-%0d %0d",
               y, mo, d, h, z, base, v[9], v[8], v[7], v[4], v[2], v[0], cy, cm, cd, uh);
    end
  endtask
  // Main's answer to a mount
  task automatic mount(input logic [7:0] f[512]);
    if (dut.dirty || sd_wr) begin           // a write is due: take it first
      while (!sd_wr) @(negedge clk);
      sd_ack = 1; repeat (3) @(negedge clk); sd_ack = 0; repeat (3) @(negedge clk);
    end
    @(negedge clk) img_mounted = 1; img_size = 512;
    @(negedge clk) img_mounted = 0;
    while (!sd_rd) @(negedge clk);
    sd_ack = 1;
    for (int i = 0; i < 512; i++) begin
      sd_buff_addr = 14'(i); sd_buff_dout = f[i]; @(negedge clk) sd_buff_wr = 1; @(negedge clk) sd_buff_wr = 0;
      @(negedge clk);
    end
    sd_ack = 0; repeat (4) @(negedge clk);
  endtask

  logic [7:0] f [512];
  initial begin
    f = '{default: 0};
    f[0] = "D"; f[1] = "S"; f[2] = "1"; f[3] = "2"; f[4] = 1; f[64 + 11] = 6; f[64 + 30] = 8'hA7;
    repeat (4) @(negedge clk); rst = 0;
    repeat (100) @(negedge clk);
    for (int y = 26; y < 30; y++) begin
      check_all(y, 1, 1); check_all(y, 1, 31); check_all(y, 2, 28); check_all(y, 3, 1); check_all(y, 3, 31);
      check_all(y, 6, 30); check_all(y, 12, 30); check_all(y, 12, 31);
    end
    check_all(28, 2, 29);
    // the base year from the file
    for (int y = 26; y < 34; y++) for (int b = y < 29 ? 26 : y - 3; b <= y; b++) begin
      f[5] = 8'(b);
      check(y, 1, 1, 12, 0, b); check(y, 3, 1, 12, 0, b); check(y, 12, 31, 12, 0, b);
    end
    // none, or one that cannot be: the current year, which goes into the file
    f[5] = 0;     check(27, 5, 4, 12, 0, 27); saved(27);
    f[5] = 28;    check(27, 5, 4, 12, 0, 27); saved(27);
    f[5] = 8'hFF; check(27, 5, 4, 12, 0, 27); saved(27);
    // the CPU sets the year: 82 is the current one
    f[5] = 26; check(27, 1, 2, 12, 0, 26); reg_wr(9, 82);    saved(27);
    f[5] = 26; check(27, 1, 2, 12, 0, 26); reg_wr(9, 8'h82); saved(27);
    f[5] = 25; check(27, 1, 2, 12, 0, 25); reg_wr(9, 83);    saved(26);
    f[5] = 27; check(28, 12, 31, 12, 0, 27); reg_wr(9, 83);  saved(28);
    f[5] = 27; check(28, 12, 31, 12, 0, 27); reg_wr(9, 82);  saved(28);
    if (bad == 0) $display("PASS nvram: %0d dates", tests); else $display("FAIL nvram: %0d of %0d", bad, tests);
    $finish;
  end
  // the file is written, with this base year
  task automatic saved(input int y);
    int k = 0;
    tests++;
    while (!sd_wr && k < 2000) begin @(negedge clk); k++; end
    sd_ack = 1;
    sd_buff_addr = 5; repeat (3) @(negedge clk);
    if (k == 2000 || sd_buff_din != 8'(y)) begin bad++; $display("FAIL base year in the file %0d, want %0d%s", sd_buff_din, y, k == 2000 ? ", not written" : ""); end
    sd_ack = 0; repeat (4) @(negedge clk);
  endtask
  task automatic check_all(input int y, m, d);
    check(y, m, d, 12, 0, y);
    check(y, m, d, 23, -6, m == 12 && d == 31 ? y + 1 : y);
    check(y, m, d, 3, 9, m == 1 && d == 1 ? y - 1 : y);
  endtask
endmodule
