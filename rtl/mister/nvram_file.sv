// The clock chip's battery: its NVRAM in a one-block file, its time from the
// MiSTer's clock.
//
// The file: bytes 0-4 "DS12" and version 1, byte 5 the base year (20xx, 0: not
// known), bytes 64-127 the chip's registers 0-63 as kmin_rtc's host side reads
// them, the rest 0. It is read once when it
// is mounted: with the header, registers A, B and 14-63 go into the chip. A
// write by the CPU that changes one of these (nv_chg) makes the block dirty; it
// is written back once QUIET clocks pass without another.
//
// The time is set when hps_io's RTC first arrives, after a file is read (its B
// may change the format) and when tz changes. tz is the MiSTer's zone, taken off
// to give UTC: 0 as it is, 1-12 UTC-1 to UTC-12, 13-26 UTC+1 to UTC+14. A clock
// before 2020 was never set and is not used.
//
// OpenVMS counts the days from 1 January 1982 in the chip as days from
// 1 January of its base year. The chip gets the date as many days after the
// first as the date is after the second: with base 2028, 1 March 2028 is 2 March
// 82, 31 December 2028 is 1 January 83. OpenVMS moves its base to the current
// year when it boots, which shows as a write of the chip's year (y_we).
`default_nettype none

module nvram_file #(
  parameter int QUIET = 1 << 22           // 84 ms at 50 MHz
) (
  input  logic        clk,
  input  logic        rst,

  input  logic [64:0] rtc,                // BCD s, m, h, date, month, year; weekday 0-6
  input  logic [4:0]  tz,

  input  logic        img_mounted,
  input  logic        img_readonly,
  input  logic [63:0] img_size,
  output logic        sd_rd, sd_wr,       // block 0
  input  logic        sd_ack,
  input  logic [13:0] sd_buff_addr,
  input  logic [7:0]  sd_buff_dout,
  input  logic        sd_buff_wr,
  output logic [7:0]  sd_buff_din,

  output logic        h_we,
  output logic [5:0]  h_addr,
  output logic [7:0]  h_wd,
  input  logic [7:0]  h_rd,
  output logic        h_seed,
  output logic [54:0] h_time,
  input  logic        nv_chg,
  input  logic        y_we,               // the CPU writes the chip's year
  input  logic [7:0]  y_wd                // 82-99, binary or BCD
);
  localparam logic [39:0] MAGIC = {8'd1, "21SD"};   // bytes 0-4

  // ------------------------------------------------------------ the file
  typedef enum logic [1:0] { S_IDLE, S_LOAD, S_SAVE } st_t;
  st_t         st;
  logic        mounted, ro, dirty, bad, acked, loaded, base_chg;
  logic [6:0]  base;                      // 0: not known
  logic [22:0] quiet;
  logic [8:0]  a_q;

  wire [6:0] rel = sd_buff_addr[6:0];     // a byte in 64-127: register rel[5:0]
  wire       rel_nv = rel[6] && (rel[5:0] == 6'd10 || rel[5:0] == 6'd11 || rel[5:0] >= 6'd14);

  always_ff @(posedge clk) begin
    h_we   <= 1'b0;
    loaded <= 1'b0;
    if (nv_chg || base_chg) begin
      dirty <= 1'b1;
      quiet <= '0;
    end else if (quiet != 23'(QUIET)) quiet <= quiet + 23'd1;
    if (img_mounted) begin
      mounted <= img_size == 64'd512;     // nothing else is ever written
      ro      <= img_readonly;
    end

    unique case (st)
      S_IDLE: begin
        acked <= 1'b0;
        bad   <= 1'b0;
        if (img_mounted) begin
          if (img_size == 64'd512) begin st <= S_LOAD; sd_rd <= 1'b1; end
        end else if (mounted && !ro && dirty && quiet == 23'(QUIET)) begin
          st    <= S_SAVE;
          sd_wr <= 1'b1;
          dirty <= nv_chg || base_chg;
        end
      end
      S_LOAD:
        if (sd_ack) begin
          sd_rd <= 1'b0;
          acked <= 1'b1;
          if (sd_buff_wr && sd_buff_addr < 14'd5 && sd_buff_dout != MAGIC[8 * sd_buff_addr[2:0] +: 8]) bad <= 1'b1;
          if (sd_buff_wr && sd_buff_addr[13:7] == 7'd0 && rel_nv && !bad) begin
            h_we <= 1'b1;
            h_wd <= sd_buff_dout;
          end
        end else if (acked) begin
          st     <= S_IDLE;
          loaded <= 1'b1;
        end
      default:
        if (sd_ack) begin
          sd_wr <= 1'b0;
          acked <= 1'b1;
        end else if (acked) st <= S_IDLE;
    endcase

    if (rst) begin
      st <= S_IDLE; mounted <= 1'b0; ro <= 1'b1; dirty <= 1'b0; bad <= 1'b0; acked <= 1'b0;
      loaded <= 1'b0; quiet <= '0; sd_rd <= 1'b0; sd_wr <= 1'b0; h_we <= 1'b0;
    end
  end

  // the chip's port follows the buffer address, a clock later
  always_ff @(posedge clk) begin
    a_q <= sd_buff_addr[8:0];
    if (a_q < 9'd5)            sd_buff_din <= MAGIC[8 * a_q[2:0] +: 8];
    else if (a_q == 9'd5)      sd_buff_din <= {1'b0, base};
    else if (a_q[8:6] == 3'd1) sd_buff_din <= h_rd;
    else                       sd_buff_din <= 8'd0;
  end
  assign h_addr = a_q[5:0];

  // ------------------------------------------------------------ the time
  function automatic logic [6:0] bin(input logic [7:0] v);
    return 7'(v[7:4]) * 7'd10 + 7'(v[3:0]);
  endfunction
  function automatic logic [6:0] mdays(input logic [6:0] mo, input logic leap);
    case (mo)
      7'd2:                    return leap ? 7'd29 : 7'd28;
      7'd4, 7'd6, 7'd9, 7'd11: return 7'd30;
      default:                 return 7'd31;
    endcase
  endfunction

  logic [6:0] t_s, t_m, t_d, t_mo, t_dw, t_y;
  logic [5:0] t_hs;                       // hour + 12 - zone offset: 0-49
  logic       t_ok;
  logic [6:0] u_h, u_d, u_mo, u_dw, u_y;
  logic       t_tg, seeded, go;
  logic [3:0] got;
  logic [4:0] tz_q;

  wire t_leap = t_y[1:0] == 2'd0;         // 2000-2099
  wire u_leap = u_y[1:0] == 2'd0;

  always_ff @(posedge clk) begin
    t_s    <= bin(rtc[7:0]);
    t_m    <= bin(rtc[15:8]);
    t_d    <= bin(rtc[31:24]);
    t_mo   <= bin(rtc[39:32]);
    t_y    <= bin(rtc[47:40]);
    t_dw   <= 7'(rtc[50:48]) + 7'd1;
    t_ok   <= rtc[47:40] >= 8'h20 && rtc[47:40] < 8'h70;
    if (tz == 5'd0 || tz > 5'd26) t_hs <= 6'(bin(rtc[23:16])) + 6'd12;
    else if (tz <= 5'd12)         t_hs <= 6'(bin(rtc[23:16])) + 6'd12 + 6'(tz);
    else                          t_hs <= 6'(bin(rtc[23:16])) + 6'd12 - 6'(tz - 5'd12);
    // a day back or on where the hour crosses midnight
    u_dw <= t_dw; u_d <= t_d; u_mo <= t_mo; u_y <= t_y;
    if (t_hs < 6'd12) begin
      u_h  <= 7'(t_hs + 6'd12);
      u_dw <= t_dw == 7'd1 ? 7'd7 : t_dw - 7'd1;
      if (t_d > 7'd1) u_d <= t_d - 7'd1;
      else begin
        u_d  <= t_mo == 7'd1 ? 7'd31 : mdays(t_mo - 7'd1, t_leap);
        u_mo <= t_mo == 7'd1 ? 7'd12 : t_mo - 7'd1;
        if (t_mo == 7'd1) u_y <= t_y - 7'd1;
      end
    end else if (t_hs >= 6'd36) begin
      u_h  <= 7'(t_hs - 6'd36);
      u_dw <= t_dw == 7'd7 ? 7'd1 : t_dw + 7'd1;
      if (t_d < mdays(t_mo, t_leap)) u_d <= t_d + 7'd1;
      else begin
        u_d  <= 7'd1;
        u_mo <= t_mo == 7'd12 ? 7'd1 : t_mo + 7'd1;
        if (t_mo == 7'd12) u_y <= t_y + 7'd1;
      end
    end else u_h <= 7'(t_hs - 6'd12);
  end

  always_ff @(posedge clk) begin
    t_tg   <= rtc[64];
    tz_q   <= tz;
    go     <= 1'b0;
    if (rtc[64] != t_tg) got[0] <= 1'b1;
    got[3:1] <= tz != tz_q ? 3'd0 : got[2:0];  // the date is in u_* two clocks on
    if (loaded || tz != tz_q) seeded <= 1'b0;
    else if (got[3] && got[0] && !seeded && st == S_IDLE && !img_mounted) begin
      go     <= t_ok;
      seeded <= 1'b1;
    end
    if (rst) begin got <= '0; seeded <= 1'b0; go <= 1'b0; end
  end

  // The chip's date: the days since 1 January of the base year, one month or
  // year a clock, then taken apart into the chip's years and months
  typedef enum logic [2:0] { C_IDLE, C_YEARS, C_MONTHS, C_CHIP_Y, C_CHIP_M } cal_t;
  cal_t        cs;
  logic [6:0]  yr;
  wire  [6:0]  back    = u_y - base;                        // years since the base year
  wire         base_ok = base != 7'd0 && back < 7'd16;
  wire  [7:0]  y_bin   = y_wd[7] ? {1'b0, bin(y_wd)} : y_wd;
  wire  [7:0]  y_n     = y_bin - 8'd82;
  // 31 December of a leap year is already the chip's next year
  wire         y_last  = u_leap && u_mo == 7'd12 && u_d == 7'd31;
  wire  [6:0]  y_base  = u_y - (y_last && y_n != 8'd0 ? y_n[6:0] - 7'd1 : y_n[6:0]);
  logic [15:0] n;                         // days
  logic [6:0]  cy, cm;                    // chip's year less 82, month
  wire         c_leap = cy[1:0] == 2'd2;  // 84, 88
  wire  [15:0] c_len  = c_leap ? 16'd366 : 16'd365;
  wire  [15:0] c_mon  = 16'(mdays(cm, c_leap));

  always_ff @(posedge clk) begin
    h_seed   <= 1'b0;
    base_chg <= 1'b0;
    unique case (cs)
      C_IDLE: if (go) begin
        n  <= 16'(u_d) - 16'd1;
        cm <= 7'd1;
        yr <= base_ok ? base : u_y;
        if (!base_ok) begin base <= u_y; base_chg <= 1'b1; end
        cs <= C_YEARS;
      end
      C_YEARS: if (yr != u_y) begin
        n  <= n + (yr[1:0] == 2'd0 ? 16'd366 : 16'd365);
        yr <= yr + 7'd1;
      end else cs <= C_MONTHS;
      C_MONTHS: if (cm < u_mo) begin
        n  <= n + 16'(mdays(cm, u_leap));
        cm <= cm + 7'd1;
      end else begin
        cy <= 7'd0;
        cs <= C_CHIP_Y;
      end
      C_CHIP_Y: if (n >= c_len) begin
        n  <= n - c_len;
        cy <= cy + 7'd1;
      end else begin
        cm <= 7'd1;
        cs <= C_CHIP_M;
      end
      C_CHIP_M: if (n >= c_mon) begin
        n  <= n - c_mon;
        cm <= cm + 7'd1;
      end else begin
        h_time <= {cy, 1'b0, cm, 1'b0, 7'(n + 16'd1), 1'b0, u_dw, 1'b0, u_h, 1'b0, t_m, 1'b0, t_s};
        h_seed <= 1'b1;
        cs     <= C_IDLE;
      end
      default: cs <= C_IDLE;
    endcase
    if (y_we && got[3] && t_ok && y_n < 8'd16 && y_base != base) begin
      base     <= y_base;
      base_chg <= 1'b1;
    end
    if (img_mounted) base <= 7'd0;
    if (st == S_LOAD && sd_ack && sd_buff_wr && sd_buff_addr == 14'd5 && !bad && !sd_buff_dout[7]) base <= sd_buff_dout[6:0];
    if (rst) begin cs <= C_IDLE; h_seed <= 1'b0; base <= 7'd0; base_chg <= 1'b0; end
  end

  logic unused;
  assign unused = ^rtc[63:51];
endmodule

`default_nettype wire
