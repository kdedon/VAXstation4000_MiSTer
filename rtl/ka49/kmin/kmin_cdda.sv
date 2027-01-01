// CD audio of the CD-ROM target (ID 4): the sectors Main reads, buffered in
// DDR3 and played at 44.1 kHz. Main opens the disc, runs the audio commands
// and keeps the play's state and position.
//
//   CD slot --> wbuf --> ring in DDR3 --> 32 words --> channels, volume
//
// st_v hands over a byte of Main's reply: byte 10 starts,
// stops or pauses the play, bytes 12-15 are the volumes. The next command
// tells Main cd_play, the play here (7: none), and cd_pos, its sectors
// played. A reset or a new disc ends the play; cd_rstd then holds until a
// reply.
//
// The slot is shared with the target. The player goes first, and asks again
// only once its sector is in the ring: with both waiting they take turns.
//
// Ring: 1 MB, sector n of the play in the 4 KB at n mod 256, 294 words of 8
// bytes. cr_rd or cr_we is held with cr_addr and cr_din until a clock with
// cr_busy low; a read's word comes with cr_dout_ready. One command at a
// time, reads first. What is under way when a play ends is dropped.
`default_nettype none

module kmin_cdda #(
  parameter int CLK_HZ = 100000000
) (
  input  logic        clk,
  input  logic        rst_n,

  input  logic        img_mounted,      // the CD slot's mount pulse
  input  logic        cd_reset,         // SCSI bus reset

  // the target
  input  logic        st_v,
  input  logic [3:0]  st_i,
  input  logic [7:0]  st_d,
  output logic [2:0]  cd_play,
  output logic [19:0] cd_pos,
  output logic        cd_rstd,
  output logic [31:0] cd_vol,           // left channel, volume, right channel, volume

  // CD slot: the target's request in, the shared request out
  input  logic        t_rd,
  input  logic        t_wr,
  input  logic [31:0] t_lba,
  input  logic [5:0]  t_blk_cnt,
  output logic        t_ack,
  output logic [31:0] sd_lba,
  output logic [5:0]  sd_blk_cnt,
  output logic        sd_rd,
  output logic        sd_wr,
  input  logic        sd_ack,
  input  logic [13:0] sd_buff_addr,
  input  logic [7:0]  sd_buff_dout,
  input  logic        sd_buff_wr,

  // the ring in DDR3
  output logic        cr_rd,
  output logic        cr_we,
  output logic [16:0] cr_addr,
  output logic [63:0] cr_din,
  input  logic        cr_busy,
  input  logic [63:0] cr_dout,
  input  logic        cr_dout_ready,

  output logic [15:0] audio_l,
  output logic [15:0] audio_r,
  // overlay: 0 play, pause, data, slot; channels; play number; sectors
  // ahead; 1 sectors played; 2 output left, times the ring ran dry, the
  // longest wait for a sector (ms); 3 ticks without data, volumes
  output logic [3:0][31:0] dbg
);

  localparam logic [2:0]  NO_PLAY = 3'd7;
  localparam logic [8:0]  LAST_W  = 9'd293;
  localparam logic [11:0] TRAILER = 12'd2352;

  // ------------------------------------------------------------ play
  // the play: on, paused, its number; the next
  // sector to fetch, the last one fetched; the sector, word and half being
  // played; the next word to read back; the volumes.
  logic        on, pause, f_end;
  logic [2:0]  play;
  logic [19:0] f_n, p_n;
  logic [8:0]  p_w, r_w;
  logic [8:0]  r_n;
  logic        p_h;
  logic [31:0] vol;

  assign cd_play = play;
  assign cd_pos  = p_n;
  assign cd_vol  = vol;

  wire st_play = st_v && st_i == 4'd10;
  wire start   = st_play && st_d[7] && st_d[2:0] != play;
  wire over    = cd_reset || img_mounted;
  wire kill    = start || over || (st_play && !st_d[7]);

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      vol     <= {8'd1, 8'hFF, 8'd2, 8'hFF};
      cd_rstd <= 1'b1;
    end else begin
      if (st_v && st_i[3:2] == 2'd3) vol <= {vol[23:0], st_d};
      if (cd_reset)     cd_rstd <= 1'b1;
      else if (st_play) cd_rstd <= 1'b0;
    end
  end

  // ------------------------------------------------------------ CD slot
  typedef enum logic [1:0] {A_IDLE, A_TGT, A_PLR} as_e;
  // the slot's owner, its ack seen;
  // the player's block; its data still wanted, valid, the play's last.
  as_e         ao;
  logic        a_seen, c_fin;
  logic [22:0] c_blk;
  logic        c_ok, c_valid, c_last;
  logic        fl_on;                   // a sector on its way to the ring
  logic [8:0]  ahead;

  assign ahead = f_n[8:0] - p_n[8:0];
  wire t_req   = t_rd || t_wr;
  wire c_req   = on && !f_end && !ahead[8] && !fl_on && !kill;
  wire a_free  = ao == A_IDLE && !c_fin;
  wire a_grant = a_free && c_req;

  always_ff @(posedge clk) begin
    c_fin <= 1'b0;
    if (!rst_n) begin
      ao <= A_IDLE; a_seen <= 1'b0;
    end else begin
      unique case (ao)
        A_IDLE: begin
          a_seen <= 1'b0;
          if (a_grant)              begin ao <= A_PLR; c_blk <= {play, f_n}; end
          else if (a_free && t_req) ao <= A_TGT;
        end
        default: begin
          if (sd_ack) a_seen <= 1'b1;
          if (a_seen && !sd_ack) begin
            ao    <= A_IDLE;
            c_fin <= ao == A_PLR;
          end else if (ao == A_TGT && !a_seen && !sd_ack && !t_req) ao <= A_IDLE;   // withdrawn
        end
      endcase
    end
  end

  assign sd_rd      = !a_seen && (ao == A_PLR || (ao == A_TGT && t_rd));
  assign sd_wr      = !a_seen && ao == A_TGT && t_wr;
  assign sd_lba     = ao == A_PLR ? {8'd0, 1'b1, c_blk} : t_lba;
  assign sd_blk_cnt = ao == A_PLR ? 6'd4 : t_blk_cnt;
  assign t_ack      = ao == A_TGT && sd_ack;

  // the sector, gathered into words, and its trailer
  // a word's first seven bytes.
  (* ramstyle = "M10K, no_rw_check" *) logic [63:0] wbuf [512];
  logic [55:0] wsh;
  logic [63:0] wb_q;
  logic [8:0]  fl_i;
  wire         c_we = ao == A_PLR && sd_ack && sd_buff_wr;
  always_ff @(posedge clk) begin
    if (c_we) begin
      for (int i = 0; i < 7; i++) if (sd_buff_addr[2:0] == 3'(i)) wsh[8 * i +: 8] <= sd_buff_dout;
      if (sd_buff_addr[2:0] == 3'd7) wbuf[sd_buff_addr[11:3]] <= {sd_buff_dout, wsh};
    end
    wb_q <= wbuf[fl_i];
  end
  always_ff @(posedge clk) begin
    if (a_grant) c_valid <= 1'b0;
    else if (c_we && sd_buff_addr[11:0] == TRAILER) c_valid <= sd_buff_dout == 8'h5A;
    if (c_we && sd_buff_addr[11:0] == TRAILER + 12'd1) c_last <= sd_buff_dout[0];
  end
  wire unused_ba = ^sd_buff_addr[13:12];

  // ------------------------------------------------------------ ring port
  // 32 words (1.4 ms) wait behind w0, the one being played: the port can be
  // busy with others for longer than a few samples.
  typedef enum logic [2:0] {D_IDLE, D_RD, D_RDW, D_WF, D_WR} ds_e;
  // the port's state, the read still wanted, the
  // word played, the queue's pointers; a read's word and its strobe, from the DDR3 port.
  ds_e         ds;
  logic        r_ok, w0_v, w_take, cr_dv;
  logic [63:0] w0, cr_dq;
  logic [5:0]  q_w, q_r;
  logic        q_in;        // a word went in: a LUT RAM may not show it yet
  (* ramstyle = "MLAB, no_rw_check" *) logic [63:0] rq [32];
  wire q_v    = q_w != q_r;
  wire q_full = q_w == {!q_r[5], q_r[4:0]};
  wire q_take = q_v && !q_in && (!w0_v || w_take);
  wire rd_want = on && !q_full && r_n != f_n[8:0];
  wire rd_in   = ds == D_RDW && cr_dv && r_ok && !kill;
  wire fl_last = ds == D_WR && !cr_busy && (fl_i == LAST_W || !c_ok);
  wire fl_done = fl_last && c_ok && !kill;

  assign cr_rd   = ds == D_RD;
  assign cr_we   = ds == D_WR;
  assign cr_addr = ds == D_WR ? {c_blk[7:0], fl_i} : {r_n[7:0], r_w};
  assign cr_din  = wb_q;

  always_ff @(posedge clk) begin
    cr_dq <= cr_dout;
    cr_dv <= cr_dout_ready && rst_n;
    if (!rst_n) begin
      ds <= D_IDLE; fl_on <= 1'b0; fl_i <= 9'd0; c_ok <= 1'b0; r_ok <= 1'b0;
    end else begin
      if (a_grant)   c_ok <= 1'b1;
      else if (kill) c_ok <= 1'b0;
      if (c_fin && c_ok && c_valid) begin fl_on <= 1'b1; fl_i <= 9'd0; end
      if (kill) r_ok <= 1'b0;
      unique case (ds)
        D_IDLE:
          if (rd_want && !kill) begin ds <= D_RD; r_ok <= 1'b1; end
          else if (fl_on)       ds <= D_WF;
        D_RD:  if (!cr_busy) ds <= D_RDW;
        D_RDW: if (cr_dv) ds <= D_IDLE;
        D_WF:  ds <= D_WR;              // wb_q is word fl_i
        D_WR:
          if (!cr_busy) begin
            fl_i <= fl_i + 9'd1;
            if (fl_last) fl_on <= 1'b0;
            ds <= D_IDLE;
          end
        default: ds <= D_IDLE;
      endcase
    end
  end

  // ------------------------------------------------------------ 44.1 kHz
  localparam logic [31:0] NCO_INC = 32'((64'd44100 << 32) / 64'(CLK_HZ));
  // sample clock phase.
  logic [31:0] nco;
  logic        tick;
  always_ff @(posedge clk) begin
    {tick, nco} <= {1'b0, nco} + {1'b0, NCO_INC};
    if (!rst_n) begin nco <= 32'd0; tick <= 1'b0; end
  end

  wire        smp_v  = on && !pause && w0_v;
  wire [31:0] smp    = p_h ? w0[63:32] : w0[31:0];
  wire        s_end  = p_w == LAST_W;
  assign      w_take = tick && smp_v && p_h;

  always_ff @(posedge clk) begin
    if (rd_in)  rq[q_w[4:0]] <= cr_dq;
    q_in <= rd_in;
    if (q_take) w0 <= rq[q_r[4:0]];
  end

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      on <= 1'b0; pause <= 1'b0; play <= NO_PLAY; f_end <= 1'b0;
      f_n <= 20'd0; p_n <= 20'd0; r_n <= 9'd0; p_w <= 9'd0; r_w <= 9'd0; p_h <= 1'b0;
      w0_v <= 1'b0; q_w <= 6'd0; q_r <= 6'd0;
    end else begin
      if (fl_done) begin
        f_n   <= f_n + 20'd1;
        f_end <= c_last;
      end

      if (rd_in) begin
        r_w <= r_w == LAST_W ? 9'd0 : r_w + 9'd1;
        if (r_w == LAST_W) r_n <= r_n + 9'd1;
      end
      if (rd_in)  q_w <= q_w + 6'd1;
      if (q_take) q_r <= q_r + 6'd1;
      if (q_take || w_take) w0_v <= q_take;

      if (tick && smp_v) begin
        p_h <= !p_h;
        if (p_h) begin
          p_w <= s_end ? 9'd0 : p_w + 9'd1;
          if (s_end) begin
            p_n <= p_n + 20'd1;
            if (f_end && p_n + 20'd1 == f_n) on <= 1'b0;
          end
        end
      end

      // no such play
      if (c_fin && c_ok && !c_valid) begin on <= 1'b0; play <= NO_PLAY; end

      if (st_play) pause <= st_d[6];
      if (kill) begin
        on <= 1'b0; w0_v <= 1'b0; q_w <= 6'd0; q_r <= 6'd0;
      end
      if (over) play <= NO_PLAY;
      if (start && !over) begin
        on <= 1'b1; play <= st_d[2:0]; f_end <= 1'b0;
        f_n <= 20'd0; p_n <= 20'd0; r_n <= 9'd0; p_w <= 9'd0; r_w <= 9'd0; p_h <= 1'b0;
      end
    end
  end

  // ------------------------------------------------------------ output
  // channel select, then volume (a clock each)
  function automatic logic [16:0] port(input logic [1:0] sel, input logic [15:0] l,
                                       input logic [15:0] r);
    logic signed [16:0] sum;
    sum = {l[15], l} + {r[15], r};
    unique case (sel)
      2'd1:    return {l[15], l};
      2'd2:    return {r[15], r};
      2'd3:    return sum >>> 1;
      default: return 17'd0;
    endcase
  endfunction

  // Fade: once a play has had its first sample, a tick without one (the
  // ring empty, pause, stop) moves the applied volume (ov) a step (of
  // 255) toward 0, the last sample held, and samples after that move it a
  // step a tick back up to the drive's volume; otherwise ov is the drive's
  // volume. A full fade is 255 ticks (5.8 ms) and moves the output at most
  // |sample| / 256 a tick.
  // the selected samples (held without data) and
  // the applied volumes, then the output samples; a play's first
  // sample seen, a fade under way.
  logic [16:0] src_l, src_r;
  logic [7:0]  ov_l, ov_r;
  logic        f_on, f_run;
  // one multiplier: the left channel in the clock after a tick, then the right
  logic [1:0]  pr_t;
  logic [16:0] pr_s;
  logic [7:0]  pr_v;
  logic [24:0] pr;
  logic [15:0] hold_l;
  wire  [7:0]  vol0 = vol[23:16], vol1 = vol[7:0];
  wire  [7:0]  tg_l = smp_v ? vol0 : 8'd0;
  wire  [7:0]  tg_r = smp_v ? vol1 : 8'd0;
  always_ff @(posedge clk) begin
    if (!rst_n || start) begin
      f_on <= 1'b0; f_run <= 1'b0;
    end else if (tick) begin
      if (smp_v) begin
        f_on <= 1'b1;
        if (ov_l == vol0 && ov_r == vol1) f_run <= 1'b0;
      end else if (f_on) f_run <= 1'b1;
    end
  end
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      ov_l <= 8'd0; ov_r <= 8'd0;
    end else if (tick) begin
      if (smp_v && !f_run) begin
        ov_l <= vol0; ov_r <= vol1;
      end else begin
        if (ov_l < tg_l) ov_l <= ov_l + 8'd1;
        else if (ov_l > tg_l) ov_l <= ov_l - 8'd1;
        if (ov_r < tg_r) ov_r <= ov_r + 8'd1;
        else if (ov_r > tg_r) ov_r <= ov_r - 8'd1;
      end
    end
  end
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      src_l <= 17'd0; src_r <= 17'd0; pr_t <= 2'd0;
      hold_l <= 16'd0; audio_l <= 16'd0; audio_r <= 16'd0;
    end else begin
      if (tick && smp_v) begin
        src_l <= port(vol[25:24], smp[15:0], smp[31:16]);
        src_r <= port(vol[9:8], smp[15:0], smp[31:16]);
      end
      pr_t <= {pr_t[0], tick};
      if (pr_t[0]) hold_l <= pr[23:8];
      if (pr_t[1]) begin audio_l <= hold_l; audio_r <= pr[23:8]; end
    end
  end
  assign pr_s = pr_t[0] ? src_l : src_r;
  assign pr_v = pr_t[0] ? ov_l : ov_r;
  assign pr = 25'($signed(pr_s) * $signed({1'b0, pr_v}));
  wire unused_pr = &{1'b0, pr[24], pr[7:0]};

`ifdef DEC_NO_DEBUG
  wire unused_ahead = ^ahead[7:0];
  assign dbg = '0;
`else
  // the overlay's counts: ticks with the ring empty
  // while playing, times it ran dry; the longest wait for a sector in ms
  // (from the request to the block's end), this play.
  localparam int MS_CLKS = CLK_HZ / 1000;
  logic [15:0] n_und;
  logic [7:0]  n_dry, w_ms, w_max;
  logic [16:0] w_div;
  logic        u_dry;
  always_ff @(posedge clk) begin
    if (!rst_n) begin
      n_und <= 16'd0; n_dry <= 8'd0; u_dry <= 1'b0;
    end else if (tick && on && !pause) begin
      u_dry <= !w0_v;
      if (!w0_v) begin
        if (n_und != 16'hFFFF) n_und <= n_und + 16'd1;
        if (!u_dry && n_dry != 8'hFF) n_dry <= n_dry + 8'd1;
      end
    end
  end
  always_ff @(posedge clk) begin
    if (!rst_n || start) begin
      w_max <= 8'd0; w_ms <= 8'd0; w_div <= 17'd0;
    end else if (ao == A_PLR) begin
      w_div <= w_div == 17'(MS_CLKS - 1) ? 17'd0 : w_div + 17'd1;
      if (w_div == 17'(MS_CLKS - 1) && w_ms != 8'hFF) w_ms <= w_ms + 8'd1;
      if (w_ms > w_max) w_max <= w_ms;
    end else begin
      w_ms <= 8'd0; w_div <= 17'd0;
    end
  end
  assign dbg = {{n_und, vol0, vol1}, {audio_l, n_dry, w_max}, {12'd0, p_n},
                {on, pause, w0_v, ao == A_PLR, vol[25:24], vol[9:8], 5'd0, play, 7'd0, ahead}};
`endif

endmodule

`default_nettype wire
