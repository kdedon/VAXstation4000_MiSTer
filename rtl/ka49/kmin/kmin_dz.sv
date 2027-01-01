// DC7085 (DZ) four-line serial controller. Registers, 16
// bits at 8-byte steps (addr 0-3), done in one clock:
//   0 CSR   15 TRDY, 14 TIE, 13 SA, 12 SAE, 9:8 TLINE, 7 RDONE, 6 RIE,
//           5 MSE, 4 CLR (master clear: clears the CSR but the bits
//           written with it, the line parameters, breaks and TCR 3:0;
//           empties the silo, drops the characters under way), 3 MAINT
//           (each line's transmitter loops to its receiver; the lines
//           outside idle)
//   1 RBUF  read: 15 DVAL, 14 OERR, 13 FERR, 12 PERR, 9:8 line, 7:0
//           character, the silo's oldest entry (taken off by the read)
//     LPR   write: 12 receiver on, 11:8 speed, 7 odd parity, 6 parity, 5
//           two stop bits, 4:3 character length - 5, 1:0 line
//   2 TCR   3:0 line transmit enables, 15:8 stored (modem controls)
//   3 MSR   read: msr, the modem signals
//     TDR   write: 7:0 the character for line TLINE, 11:8 break per line
// The transmit scanner offers (TRDY, TLINE) the next enabled line, after
// the last one offered, whose buffer is free; a TDR write fills it. TLINE
// reads 0 without TRDY (the PROM's silo test expects CSR 00A8 exactly). The
// silo holds 64 characters; SA is set with SAE and 16 or more in it.
// irq: TRDY & TIE, or RDONE (SA with SAE) & RIE.
//
// One shared UART serves the four lines in turn, a line every fourth
// clock: per line a speed divider to 16 ticks a bit, a transmitter with a
// one-character buffer and a receiver sampling the middle of each bit.
// Speeds 50-19200 baud by LPR (0-15); 15 is 38400 with baud38 (KN02 CSR
// BAUD38). txdis (KN02 CSR TXDIS) holds the lines outside idle.
`default_nettype none

module kmin_dz #(
  parameter int CLK_HZ = 100000000
) (
  input  logic        clk,
  input  logic        rst_n,

  input  logic        sel,          // an access, one clock
  input  logic        we,
  input  logic [1:0]  addr,
  input  logic [1:0]  be,
  input  logic [15:0] wd,
  output logic [15:0] rd,
  output logic        irq,
  output logic        irq_tx,    // vaxstation: the two halves of irq
  output logic        irq_rx,

  input  logic        baud38,
  input  logic        txdis,
  input  logic [3:0]  rxd,
  output logic [3:0]  txd,
  input  logic [3:0]  tx_hold,   // the line starts no character; not in loopback
  output logic [3:0]  rx_ok,     // the line's receiver is on and the silo less than half full
  input  logic [15:0] msr,
  output logic [3:0]  mdm_tcr,   // line 2: TCR 11:8
  output logic [8:0]  mdm_lpr,   // its LPR 11:3
  output logic [16:0] mdm_div,   // clocks in 1/16 of its bit, less one
  output logic        rx_ev,     // a character into the silo: rx_evd as RBUF 13:0 less OERR
  output logic [11:0] rx_evd
);

  // slots (4 clocks) per sixteenth of a bit, less one; b10: baud * 10
  function automatic logic [14:0] divc(input int b10);
    return 15'((longint'(CLK_HZ) * 10 + 32 * b10) / (64 * b10) - 1);
  endfunction

  function automatic logic [14:0] divisor(input logic [3:0] sp, input logic b38);
    unique case (sp)
      4'd0:    return divc(500);
      4'd1:    return divc(750);
      4'd2:    return divc(1100);
      4'd3:    return divc(1345);
      4'd4:    return divc(1500);
      4'd5:    return divc(3000);
      4'd6:    return divc(6000);
      4'd7:    return divc(12000);
      4'd8:    return divc(18000);
      4'd9:    return divc(20000);
      4'd10:   return divc(24000);
      4'd11:   return divc(36000);
      4'd12:   return divc(48000);
      4'd13:   return divc(72000);
      4'd14:   return divc(96000);
      default: return b38 ? divc(384000) : divc(192000);
    endcase
  endfunction

  // CSR, line parameters, TCR, breaks, the silo and
  // its pointers, the overrun flag.
  logic        trdy, tie, sae, rie, mse, maint;
  logic [1:0]  tline;
  logic [9:0]  lpr [4];     // LPR 12:3: 9 rx on, 8:5 speed, 4 odd, 3 parity, 2 stop2, 1:0 length
  logic [15:0] tcr;
  logic [3:0]  brk;
  logic [11:0] silo [64];   // 11 FERR, 10 PERR, 9:8 line, 7:0 character
  logic [6:0]  wp, rp;
  logic        oerr;

  // the per-line UART state, served in turn.
  logic [1:0]  sl;
  logic [14:0] bcnt  [4];
  logic [11:0] tx_sh [4];
  logic [3:0]  tx_n  [4];
  logic [3:0]  tx_ph [4];
  logic [7:0]  tbuf  [4];
  logic [3:0]  tfull;
  logic [3:0]  txo;
  logic [8:0]  rx_sh [4];
  logic [3:0]  rx_n  [4];
  logic [3:0]  rx_ph [4];
  logic [3:0]  rx_act;
  logic [3:0]  rx_mk;       // the line was high since the last character: a break is one

  // synchronizers for the receive lines.
  logic [3:0]  rx_s1, rx_s2;
  always_ff @(posedge clk) begin
    rx_s1 <= rxd;
    rx_s2 <= rx_s1;
  end

  logic [6:0] cnt;
  logic       avail, rdone, sa, wr, rbuf_rd, clr;
  assign cnt     = wp - rp;
  assign avail   = cnt != 7'd0;
  assign rdone   = avail && mse;
  assign sa      = sae && cnt >= 7'd16;
  assign wr      = sel && we;
  assign rbuf_rd = sel && !we && addr == 2'd1;
  assign clr     = wr && addr == 2'd0 && be[0] && wd[4];

  // ------------------------------------------------------------ the line served
  logic [9:0]  lp;
  logic [2:0]  nd;          // data bits - 5
  logic        tick, rxin, rx_push;
  logic [11:0] rx_ent;
  assign lp   = lpr[sl];
  assign nd   = {1'b0, lp[1:0]};
  assign tick = bcnt[sl] == 15'd0;
  assign rxin = maint ? txo[sl] : rx_s2[sl];

  // the frame of the buffered character: start, data, parity, stop bits
  logic [11:0] frame;
  logic [3:0]  fbits;
  always_comb begin
    logic [7:0] d;
    logic       p;
    d = tbuf[sl] & (8'hFF >> (3'd3 - nd[1:0]));
    p = ^d ^ lp[4];
    frame = '1;
    frame[0] = 1'b0;
    for (int i = 0; i < 8; i++) if (i < 32'(nd) + 5) frame[1 + i] = d[i];
    if (lp[3]) frame[4'd6 + 4'(nd)] = p;
    fbits = 4'd7 + 4'(nd) + {3'd0, lp[3]} + {3'd0, lp[2]};
  end

  // a received character: its bits are at the top of rx_sh
  always_comb begin
    logic [8:0] r;
    logic [7:0] d;
    logic       p;
    r = rx_sh[sl] >> (4'd4 - 4'(nd) - {3'd0, lp[3]});
    d = r[7:0] & (8'hFF >> (3'd3 - nd[1:0]));
    p = r[4'd5 + 4'(nd)];
    rx_ent = {!rxin, lp[3] && (p != (^d ^ lp[4])), sl, d};
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      sl     <= 2'd0;
      tfull  <= 4'd0;
      txo    <= 4'hF;
      rx_act <= 4'd0;
      rx_mk  <= 4'd0;
      for (int i = 0; i < 4; i++) begin
        bcnt[i]  <= '0;
        tx_n[i]  <= '0;
        tx_ph[i] <= '0;
      end
    end else begin
      sl <= sl + 2'd1;
      bcnt[sl] <= tick ? divisor(lp[8:5], baud38) : bcnt[sl] - 15'd1;
      if (tick) begin
        // transmitter
        if (tx_n[sl] != 4'd0) begin
          tx_ph[sl] <= tx_ph[sl] + 4'd1;
          if (tx_ph[sl] == 4'd15) begin
            tx_sh[sl] <= {1'b1, tx_sh[sl][11:1]};
            tx_n[sl]  <= tx_n[sl] - 4'd1;
            txo[sl]   <= tx_n[sl] == 4'd1 ? 1'b1 : tx_sh[sl][1];
          end
        end else if (tfull[sl] && (maint || !tx_hold[sl])) begin
          tx_sh[sl]  <= frame;
          tx_n[sl]   <= fbits;
          tx_ph[sl]  <= 4'd0;
          txo[sl]    <= 1'b0;
          tfull[sl]  <= 1'b0;
        end
        // receiver
        if (!rx_act[sl]) begin
          if (rxin) rx_mk[sl] <= 1'b1;
          else if (rx_mk[sl] && lp[9] && mse) begin
            rx_act[sl] <= 1'b1;
            rx_mk[sl]  <= 1'b0;
            rx_ph[sl]  <= 4'd0;
            rx_n[sl]   <= 4'd0;
          end
        end else begin
          rx_ph[sl] <= rx_ph[sl] + 4'd1;
          if (rx_ph[sl] == 4'd7) begin
            if (rx_n[sl] == 4'd0) begin
              if (rxin) begin rx_act[sl] <= 1'b0; rx_mk[sl] <= 1'b1; end
              else      rx_n[sl] <= 4'd1;
            end else if (rx_n[sl] <= 4'd5 + 4'(nd) + {3'd0, lp[3]}) begin
              rx_sh[sl] <= {rxin, rx_sh[sl][8:1]};
              rx_n[sl]  <= rx_n[sl] + 4'd1;
            end else begin
              rx_act[sl] <= 1'b0;
            end
          end
        end
      end
      if (wr && addr == 2'd3 && be[0] && trdy) begin
        tbuf[tline]  <= wd[7:0];
        tfull[tline] <= 1'b1;
      end
      if (clr) begin
        rx_act <= 4'd0;
        tfull  <= 4'd0;
        txo    <= 4'hF;
        for (int i = 0; i < 4; i++) tx_n[i] <= '0;
      end
      // a new speed starts at once
      if (wr && addr == 2'd1 && be[0]) bcnt[wd[1:0]] <= '0;
    end
  end

  assign rx_push = rst_n && tick && rx_act[sl] && rx_ph[sl] == 4'd7 && rx_n[sl] != 4'd0 &&
                   rx_n[sl] > 4'd5 + 4'(nd) + {3'd0, lp[3]};

  // ------------------------------------------------------------ silo
  always_ff @(posedge clk) if (rx_push && cnt != 7'd64) silo[wp[5:0]] <= rx_ent;
  assign rx_ev  = rx_push;
  assign rx_evd = rx_ent;

  always_ff @(posedge clk) begin
    if (!rst_n || clr) begin
      wp   <= 7'd0;
      rp   <= 7'd0;
      oerr <= 1'b0;
    end else begin
      if (rx_push) begin
        if (cnt != 7'd64) wp <= wp + 7'd1;
        else              oerr <= 1'b1;
      end
      if (rbuf_rd && avail) begin
        rp   <= rp + 7'd1;
        oerr <= 1'b0;
      end
    end
  end

  // ------------------------------------------------------------ registers
  // the next line to offer: enabled, buffer free, after tline
  logic       nx_v;
  logic [1:0] nx;
  always_comb begin
    nx_v = 1'b0;
    nx   = tline;
    for (int k = 4; k >= 1; k--) begin
      logic [1:0] l;
      l = tline + 2'(k);
      if (tcr[{2'b00, l}] && !tfull[l]) begin
        nx_v = 1'b1;
        nx   = l;
      end
    end
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      {trdy, tie, sae, rie, mse, maint} <= '0;
      tline <= 2'd0;
      tcr   <= 16'd0;
      brk   <= 4'd0;
      for (int i = 0; i < 4; i++) lpr[i] <= 10'd0;
    end else begin
      if (clr) begin
        {tie, sae} <= '0;
        tline      <= 2'd0;
        tcr[7:0]   <= 8'd0;
        brk        <= 4'd0;
        for (int i = 0; i < 4; i++) lpr[i] <= 10'd0;
      end
      if (wr && addr == 2'd0) begin
        if (be[0]) {rie, mse, maint} <= {wd[6], wd[5], wd[3]};
        if (be[1]) {tie, sae}        <= {wd[14], wd[12]};
      end
      if (wr && addr == 2'd1 && be[0]) lpr[wd[1:0]] <= wd[12:3];
      if (wr && addr == 2'd2) begin
        if (be[0]) tcr[7:0]  <= wd[7:0];
        if (be[1]) tcr[15:8] <= wd[15:8];
      end
      if (wr && addr == 2'd3 && be[1]) brk <= wd[11:8];
      // the scanner
      if ((wr && (addr == 2'd2 || (addr == 2'd3 && be[0]))) || !mse || clr ||
          (wr && addr == 2'd0 && be[0] && !wd[5])) begin
        trdy <= 1'b0;
      end else if (!trdy && nx_v) begin
        trdy  <= 1'b1;
        tline <= nx;
      end
    end
  end

  always_comb begin
    unique case (addr)
      2'd0:    rd = {trdy, tie, sa, sae, 2'b00, tline & {2{trdy}}, rdone, rie, mse, 1'b0, maint, 3'b000};
      2'd1:    rd = avail ? {1'b1, oerr, silo[rp[5:0]][11:10], 2'b00, silo[rp[5:0]][9:0]} : 16'd0;
      2'd2:    rd = {tcr[15:8], 4'd0, tcr[3:0]};
      default: rd = msr;
    endcase
  end

  assign irq_tx = trdy && tie;
  assign irq_rx = rie && (sae ? sa : rdone);
  assign irq    = irq_tx || irq_rx;

  always_comb
    for (int i = 0; i < 4; i++) txd[i] = maint || txdis || (txo[i] && !brk[i]);

  assign mdm_tcr = tcr[11:8];
  assign mdm_lpr = lpr[2][8:0];
  always_ff @(posedge clk) mdm_div <= {divisor(lpr[2][8:5], baud38), 2'b11};
  always_comb
    for (int i = 0; i < 4; i++) rx_ok[i] = lpr[i][9] && mse && !maint && cnt < 7'd32;

  logic unused;
  assign unused = ^{tcr[7:4]};

endmodule

`default_nettype wire
