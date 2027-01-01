// DS1287 real-time clock and 50 bytes of NVRAM (MC146818 register set),
// one register per access (addr = register 0-63), rd valid on the sel clock.
// The once-a-second time update takes the clocks after the divider wraps
// (to binary, step, then the seven fields to the stored format and stored
// one a clock); busy is high for them and sel must stay low. Bytes 14-63
// are in MLAB, cleared in the 64 clocks after rst_n (busy meanwhile).
//
// tick is the 32.768 kHz time base, one clock per period. A 15-bit divider
// counts it while register A selects the time base (DV = 010); DV = 11x
// holds the divider so that the first update comes half a second after it
// is released; other DV values stop it. Once a second (divider wrap) the
// time advances in binary or BCD (B bit 2), 12 or 24 hours (B bit 1), with
// a leap year every fourth year. UIP (A bit 7) is high from 8 periods
// (244 us) before the update until 65 periods (1984 us) after it, when UF
// and AF (alarm, don't-care bytes C0-FF) are set. SET (B bit 7) stops
// updates and clears UIE. PF follows the rate select (A bits 3:0) from the
// same divider: 2^(RS-1) periods, RS 1 and 2 as 8 and 9. Reading C clears
// the flags; irq is IRQF. D reads 0x80 (battery good). reset_n low (the
// chip's /RESET) clears PIE, AIE, UIE, SQWE and the flags.
// Daylight saving (B bit 0) and the square-wave output are not modelled.
//
// rst_n is power-up: A = 0x20, B = 0x06 (binary, 24 hours), the time
// 00:00:00 on day 1 of month 1 of year 72 (DEC's PROM counts years from
// 1972), NVRAM cleared.
//
// Host side, for the battery: h_we writes A (bits 6:0), B (only its format
// bits 2:0; SET, the interrupt enables and SQWE clear) or a byte 14-63, and
// h_rd reads register h_addr (A without UIP), to keep them in a file.
// nv_chg pulses when a CPU write changes A, B or a byte 14-63. h_seed sets
// the time from h_time (binary: second, minute, hour 0-23, day of the week
// 1-7, date, month, years after YEAR) in the format B selects, and the alarm
// bytes are left alone. A seed waits for a running update and then wins; a CPU
// write to bytes 14-63 on the clock of a host write to another byte goes in
// a clock later.
`default_nettype none

module kmin_rtc #(
  parameter logic [6:0] YEAR = 7'd72    // vaxstation: at power-up and h_seed
) (
  input  logic       clk,
  input  logic       rst_n,
  input  logic       reset_n,
  input  logic       tick,
  input  logic       sel,
  input  logic       we,
  input  logic [5:0] addr,
  input  logic [7:0] wd,
  output logic       busy,
  output logic [7:0] rd,
  output logic       irq,
  output logic [31:0] dbg,         // A, B, C (now), periodic flags set (count)

  input  logic       h_we,
  input  logic [5:0] h_addr,
  input  logic [7:0] h_wd,
  output logic [7:0] h_rd,
  input  logic       h_seed,
  input  logic [54:0] h_time,    // vaxstation: 54:48, 0 for the year YEAR
  output logic       nv_chg
);

  // time, alarm and NVRAM bytes, registers A-C, the
  // divider and the update phase.
  logic [7:0]  ram [10];         // time and alarm
  logic [6:0]  ra;
  logic [7:0]  rb;
  logic [3:0]  rc;               // PF AF UF, IRQF derived: {pf, af, uf} in 2:0 plus unused 3
  logic [14:0] div;
  logic [6:0]  upd;              // periods since the update, 0..65 while it runs
  logic        uip;

  logic run, hold, wrap;
  assign run  = ra[6:4] == 3'b010;
  assign hold = ra[6:5] == 2'b11;
  assign wrap = run && tick && div == 15'h7FFF;

  // ------------------------------------------------------------ time step
  function automatic logic [6:0] to_bin(input logic [7:0] v, input logic bcd);
    return bcd ? 7'(v[7:4]) * 7'd10 + 7'(v[3:0]) : v[6:0];
  endfunction

  // {b / 10, b % 10} in 3 and 4 bits, as a table
  function automatic logic [6:0] dec7(input logic [6:0] b);
    logic [6:0] r;
    r = 7'd0;
    for (int k = 0; k < 128; k++) if (b == 7'(k)) r = {3'(k / 10), 4'(k % 10)};
    return r;
  endfunction

  function automatic logic [6:0] fmt7(input logic [6:0] b, input logic bcd);
    return bcd ? dec7(b) : b;
  endfunction

  // next value, in binary, of a counter from lo to hi, and the carry when
  // it wraps
  function automatic logic [7:0] step(input logic [6:0] b, input logic [6:0] lo,
                                      input logic [6:0] hi);
    if (b >= hi) return {1'b1, lo};
    return {1'b0, b + 7'd1};
  endfunction

  logic       bcd, h24;
  assign bcd = !rb[2];
  assign h24 = rb[1];

  // the update pipeline: u[0] the fields in binary,
  // u[1] the stepped fields and carries, then fk: one field a clock to the
  // stored format and stored; a seed or update waiting for it.
  logic [1:0] u;
  logic [2:0] fk;
  logic       f_run, u_pend, s_pend;
  logic [6:0] b_s, b_m, b_h24, b_h12, b_dw, b_d, b_mo, b_y;
  logic       b_pm;
  logic [6:0] n_s, n_m, n_h, n_dw, n_d, n_mo, n_y;
  logic       n_pm;
  logic [5:0] cy;                // carries: s, m, h, d, mo, (unused)
  logic       clr_run;

  assign busy = |u || f_run || u_pend || s_pend || clr_run;

  logic [6:0] mdays;
  always_comb begin
    case (b_mo)
      7'd2:                      mdays = b_y[1:0] == 2'd0 ? 7'd29 : 7'd28;
      7'd4, 7'd6, 7'd9, 7'd11:   mdays = 7'd30;
      default:                   mdays = 7'd31;
    endcase
  end

  // hours: 0-23, or 12, 1-11 with bit 7 PM; 11 PM -> 12 AM carries
  logic [7:0] h24_n;
  logic [6:0] h_nb;
  logic       h_pm, h_c;
  assign h24_n = step(b_h24, 7'd0, 7'd23);
  always_comb begin
    h_c  = 1'b0;
    h_pm = b_pm;
    if (h24) begin
      {h_c, h_nb} = h24_n;
      h_pm = 1'b0;
    end else if (b_h12 == 7'd12) begin
      h_nb = 7'd1;
    end else if (b_h12 == 7'd11) begin
      h_nb = 7'd12;
      h_pm = !b_pm;
      h_c  = b_pm;
    end else begin
      h_nb = b_h12 + 7'd1;
    end
  end

  // the seed in the stored format: 12-hour mode keeps 12, 1-11 and PM
  logic [6:0] sd_h12;
  logic       sd_pm;
  always_comb begin
    sd_pm  = h_time[23:16] >= 8'd12;
    if (h_time[22:16] == 7'd0)       sd_h12 = 7'd12;
    else if (h_time[22:16] > 7'd12)  sd_h12 = h_time[22:16] - 7'd12;
    else                             sd_h12 = h_time[22:16];
  end

  wire idle    = u == 2'd0 && !f_run;
  wire u_start = (wrap && !rb[7] || u_pend) && idle && !s_pend && !h_seed;
  wire s_start = (h_seed || s_pend) && idle;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      u <= 2'd0; u_pend <= 1'b0; s_pend <= 1'b0; f_run <= 1'b0; fk <= 3'd0;
    end else begin
      u <= {u[0], u_start};
      if (wrap && !rb[7] && !u_start) u_pend <= 1'b1;
      else if (u_start)               u_pend <= 1'b0;
      if (h_seed && !s_start) s_pend <= 1'b1;
      else if (s_start)       s_pend <= 1'b0;
      if (u[1] || s_start) begin
        f_run <= 1'b1;
        fk    <= 3'd0;
      end else if (f_run) begin
        fk <= fk + 3'd1;
        if (fk == 3'd6) f_run <= 1'b0;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (u[0]) begin
      b_s   <= to_bin(ram[0], bcd);
      b_m   <= to_bin(ram[2], bcd);
      b_h24 <= to_bin(ram[4], bcd);
      b_h12 <= to_bin({1'b0, ram[4][6:0]}, bcd);
      b_pm  <= ram[4][7];
      b_dw  <= to_bin(ram[6], bcd);
      b_d   <= to_bin(ram[7], bcd);
      b_mo  <= to_bin(ram[8], bcd);
      b_y   <= to_bin(ram[9], bcd);
    end
    if (s_start) begin
      n_s  <= h_time[6:0];
      n_m  <= h_time[14:8];
      n_h  <= h24 ? h_time[22:16] : sd_h12;
      n_pm <= !h24 && sd_pm;
      n_dw <= h_time[30:24];
      n_d  <= h_time[38:32];
      n_mo <= h_time[46:40];
      n_y  <= YEAR + h_time[54:48];
      cy   <= '1;
    end else if (u[1]) begin
      {cy[0], n_s}  <= step(b_s,  7'd0, 7'd59);
      {cy[1], n_m}  <= step(b_m,  7'd0, 7'd59);
      {cy[2], n_h}  <= {h_c, h_nb};
      n_pm          <= h_pm;
      {cy[5], n_dw} <= step(b_dw, 7'd1, 7'd7);
      {cy[3], n_d}  <= step(b_d,  7'd1, mdays);
      {cy[4], n_mo} <= step(b_mo, 7'd1, 7'd12);
      n_y           <= 7'(step(b_y, 7'd0, 7'd99));
    end
  end

  // the field fk in the stored format: register, value, written or not
  logic [3:0] f_a;
  logic [6:0] f_b;
  logic       f_pm, f_go;
  always_comb begin
    f_pm = 1'b0;
    unique case (fk)
      3'd0:    begin f_a = 4'd0; f_b = n_s;  f_go = 1'b1; end
      3'd1:    begin f_a = 4'd2; f_b = n_m;  f_go = cy[0]; end
      3'd2:    begin f_a = 4'd4; f_b = n_h;  f_go = &cy[1:0]; f_pm = n_pm; end
      3'd3:    begin f_a = 4'd6; f_b = n_dw; f_go = &cy[2:0]; end
      3'd4:    begin f_a = 4'd7; f_b = n_d;  f_go = &cy[2:0]; end
      3'd5:    begin f_a = 4'd8; f_b = n_mo; f_go = &cy[3:0]; end
      default: begin f_a = 4'd9; f_b = n_y;  f_go = &cy[4:0]; end
    endcase
  end
  wire [7:0] f_v = {f_pm, fmt7(f_b, bcd)};

  logic alarm;
  assign alarm = (ram[1][7:6] == 2'b11 || ram[1] == ram[0]) &&
                 (ram[3][7:6] == 2'b11 || ram[3] == ram[2]) &&
                 (ram[5][7:6] == 2'b11 || ram[5] == ram[4]);

  // ------------------------------------------------------------ periodic
  logic [14:0] pmask;
  always_comb begin
    case (ra[3:0])
      4'd0:    pmask = '1;
      4'd1:    pmask = 15'h007F;
      4'd2:    pmask = 15'h00FF;
      default: pmask = 15'((16'd1 << (ra[3:0] - 4'd1)) - 16'd1);
    endcase
  end

  logic pf_set;
  assign pf_set = run && tick && ra[3:0] != 4'd0 && ((div + 15'd1) & pmask) == 15'd0;

  // ------------------------------------------------------------ registers
  logic       upd_end, rd_c;
  assign upd_end = run && tick && upd == 7'd65;
  assign rd_c    = sel && !we && addr == 6'd12;

  always_ff @(posedge clk) begin
    if (!rst_n || hold) div <= 15'h3FFF;
    else if (run && tick) div <= div + 15'd1;
  end

  always_ff @(posedge clk) begin
    if (!rst_n || !run || rb[7]) begin
      upd <= 7'd0;
      uip <= 1'b0;
    end else if (tick) begin
      if (div == 15'h7FF7) uip <= 1'b1;
      if (wrap)                           upd <= 7'd1;
      else if (upd != 7'd0 && upd != 7'd65) upd <= upd + 7'd1;
      else if (upd == 7'd65) begin
        upd <= 7'd0;
        uip <= 1'b0;
      end
    end
  end

  // Bytes 14-63: one write port, a copy for each read port. Clearing first,
  // then the host, then a CPU write held back by either.
  (* ramstyle = "MLAB, no_rw_check" *) logic [7:0] nv_c [64];
  (* ramstyle = "MLAB, no_rw_check" *) logic [7:0] nv_h [64];
  // the clear's address, a CPU write held back.
  logic [5:0] clr_a;
  logic       p_v;
  logic [5:0] p_a;
  logic [7:0] p_d;
  logic       nv_we;
  logic [5:0] nv_wa;
  logic [7:0] nv_wd;

  wire c_nv = sel && we && addr >= 6'd14;
  wire h_nv = h_we && h_addr >= 6'd14;
  always_comb begin
    if (clr_run)   begin nv_we = 1'b1; nv_wa = clr_a;  nv_wd = 8'h00; end
    else if (h_nv) begin nv_we = 1'b1; nv_wa = h_addr; nv_wd = h_wd; end
    else if (p_v)  begin nv_we = 1'b1; nv_wa = p_a;    nv_wd = p_d; end
    else           begin nv_we = c_nv; nv_wa = addr;   nv_wd = wd; end
  end

  always_ff @(posedge clk) begin
    if (nv_we) begin
      nv_c[nv_wa] <= nv_wd;
      nv_h[nv_wa] <= nv_wd;
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      clr_run <= 1'b1; clr_a <= 6'd0; p_v <= 1'b0;
    end else begin
      if (clr_run) begin
        clr_a <= clr_a + 6'd1;
        if (clr_a == 6'd63) clr_run <= 1'b0;
      end
      if (c_nv && (h_nv || p_v) && !(h_nv && h_addr == addr)) begin
        p_v <= 1'b1; p_a <= addr; p_d <= wd;
      end else if (!h_nv) p_v <= 1'b0;
    end
  end

  logic nv_addr;
  assign nv_addr = addr == 6'd10 || addr == 6'd11 || addr >= 6'd14;

  always_ff @(posedge clk) begin
    if (!rst_n) nv_chg <= 1'b0;
    else nv_chg <= sel && we && nv_addr && wd != (addr == 6'd10 ? {1'b0, ra} :
                                                  addr == 6'd11 ? rb : nv_c[addr]);
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      ra <= 7'h20;
      rb <= 8'h06;
      rc <= 4'd0;
      for (int i = 0; i < 10; i++) ram[i] <= 8'h00;
      ram[6] <= 8'd1;
      ram[7] <= 8'd1;
      ram[8] <= 8'd1;
      ram[9] <= {1'b0, YEAR};
    end else begin
      if (f_run && f_go) ram[f_a] <= f_v;
      if (rd_c) rc <= 4'd0;
      if (pf_set)               rc[2] <= 1'b1;
      if (upd_end && alarm)     rc[1] <= 1'b1;
      if (upd_end)              rc[0] <= 1'b1;
      if (sel && we) begin
        unique case (addr)
          6'd10:   ra <= wd[6:0];
          6'd11:   rb <= wd[7] ? {wd[7:5], 1'b0, wd[3:0]} : wd;
          6'd0, 6'd1, 6'd2, 6'd3, 6'd4, 6'd5, 6'd6, 6'd7, 6'd8, 6'd9: ram[addr[3:0]] <= wd;
          default: ;
        endcase
      end
      if (!reset_n) begin
        rb[6:3] <= 4'd0;
        rc      <= 4'd0;
      end
      if (h_we) begin
        if (h_addr == 6'd10)      ra <= h_wd[6:0];
        else if (h_addr == 6'd11) rb <= {5'd0, h_wd[2:0]};
      end
    end
  end

  logic irqf;
  assign irqf = (rc[2] && rb[6]) || (rc[1] && rb[5]) || (rc[0] && rb[4]);
  assign irq  = irqf;

  // a count for the debug overlay.
  logic [7:0] n_pf;
  always_ff @(posedge clk) begin
    if (!rst_n)      n_pf <= 8'd0;
    else if (pf_set) n_pf <= n_pf + 8'd1;
    dbg <= {uip, ra, rb, irqf, rc[2:0], 4'd0, n_pf};
  end

  always_comb begin
    case (addr)
      6'd10:   rd = {uip, ra};
      6'd11:   rd = rb;
      6'd12:   rd = {irqf, rc[2:0], 4'd0};
      6'd13:   rd = 8'h80;
      default: rd = addr < 6'd10 ? ram[addr[3:0]] : nv_c[addr];
    endcase
  end

  always_comb begin
    case (h_addr)
      6'd10:   h_rd = {1'b0, ra};
      6'd11:   h_rd = rb;
      default: h_rd = h_addr < 6'd10 ? ram[h_addr[3:0]] : nv_h[h_addr];
    endcase
  end

  logic unused;
  assign unused = ^{rc[3], cy[5], h_time[7], h_time[15], h_time[31], h_time[39], h_time[47]};

endmodule
