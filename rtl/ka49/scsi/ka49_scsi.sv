// SCSI of the KA49: a 53C94, its DMA through the board's map, and disks, a
// CD-ROM, a tape and a floppy drive behind MiSTer's block interface.
//
//    CPU ---- chip registers --+                     +-- sd_* --- images
//             (data RAM)       |                     |
//                          scsi_cpu --- buffer, 2 x 4 KB
//             (its program)    |            |
//    CPU ---- map, address -- scsi_dma -----+
//                              |                +-- kmin_cdda -- CD audio
//                            memory
//
// The program plays both the chip's sequencer and the targets, so there is no
// SCSI bus inside: a phase is a number in the data RAM. Data move between
// buffer and memory without it, up to 512 bytes at a go.
//
// The disks' blocks go through DDR3 (kmin_scsi_ddr) if Main knows how, all
// others, and with another Main theirs too, through sd_buff_*.
//
// CD audio: Main runs the commands and reads the disc. The program sends it
// the CDB through the CD's lane, hands its reply to kmin_cdda and sends the
// data on. kmin_cdda fetches the sectors through the same lane and plays them.
//
// Chip registers, sector counts and the FIFO are in the data RAM, where the
// CPU and a newly mounted image take their turns in the program's off clock.
// While a command written waits for the program, so does the CPU's next
// reference: what it reads is always the state after the command.
`default_nettype none
module ka49_scsi #(
	parameter PROG = "rtl/ka49/scsi/scsi-prog.hex",
	parameter DATA = "rtl/ka49/scsi/scsi-data.hex",
	parameter BL   = 3,                     // log2 blocks in each half of the buffer
	parameter CD_HZ = 50000000,             // clk, for the 44.1 kHz of CD audio
	parameter LATE = 27                     // log2 clocks a request may take: 2.7 s
) (
	input  wire        clk, rst,
	input  wire        rst_pwr,             // power-up: an image request under way ends with nothing else
	input  wire        iorst,               // the board's reset of its options

	// registers
	input  wire        go_chip,             // 26000080-260000BF
	input  wire        go_adr,              // 25C00000, 25C00004
	input  wire        go_map,              // 27000000-27007FFF
	input  wire        we,
	input  wire [14:2] a,
	input  wire  [3:0] be,
	input  wire [31:0] d,
	output wire        ack,
	output wire [31:0] rdat,
	output reg         irq,
	output reg         irq_gone,            // one clock: irq withdrawn, not read
	output wire        map_err,             // one clock

	output wire        d_stb, d_we,
	output wire [29:0] d_adr,
	output wire [31:0] d_dat,
	output wire  [3:0] d_sel,
	input  wire        d_ack, d_err,
	input  wire [31:0] d_rdat,

	// block devices, lane = SCSI ID
	input  wire  [7:0] img_mounted,
	input  wire        img_readonly,
	input  wire [63:0] img_size,
	input  wire        guard,               // hold a used disk (0-3) that gets another image
	output wire        disk_held,           // until rst
	output wire [31:0] sd_lba, cd_lba,      // cd_*: lane 4's, the CD's
	output wire  [5:0] sd_blk_cnt, cd_blk_cnt,
	output wire  [7:0] sd_rd, sd_wr,
	input  wire  [7:0] sd_ack,
	input  wire [13:0] sd_buff_addr,
	input  wire  [7:0] sd_buff_dout,
	output wire  [7:0] sd_buff_din,         // the same for all lanes
	input  wire        sd_buff_wr,

	// DDR3, 64-bit words, bursts: the disks' blocks from 0, the CD's ring from 40000
	output wire        dk_rd, dk_we,
	output wire [18:0] dk_addr,
	output wire  [7:0] dk_burst,
	output wire [63:0] dk_din,
	input  wire        dk_busy,
	input  wire [63:0] dk_dout,
	input  wire        dk_dout_ready,

	output wire signed [15:0] cd_l, cd_r
);
	localparam BW = BL + 10;                // buffer address
	wire        crst = rst || iorst;

	wire        ph, x_we, f_put, f_get, o_stb, i_stb;
	wire  [9:0] x_a, f_a;
	wire  [7:0] x_d, q, acc;
	wire        cy;
	wire  [4:0] o_port;
	wire  [2:0] i_port;
	reg   [7:0] i_d;
	wire [15:0] cond;
	// a reset starts the program anew; it then runs on, and is ready when the
	// reset ends
	reg         crst1, rst1, mrst;          // mrst: the machine was reset, the program does not know yet
	initial begin crst1 = 1'b0; rst1 = 1'b0; mrst = 1'b1; end
	always @(posedge clk) begin
		crst1 <= crst; rst1 <= rst;
		if (rst && !rst1) mrst <= 1'b1;
		else if (o_stb && o_port == 5'd14) mrst <= 1'b0;
	end
	scsi_cpu #(.PROG(PROG), .DATA(DATA)) cpu (.clk(clk), .rst(crst && !crst1), .ph(ph), .x_we(x_we), .x_a(x_a), .x_d(x_d), .q(q),
		.f_a(f_a), .f_put(f_put), .f_get(f_get), .o_stb(o_stb), .o_port(o_port), .acc(acc), .i_stb(i_stb), .i_port(i_port),
		.i_d(i_d), .cy(cy), .cond(cond));
	wire        o_tcl = o_stb && o_port == 5'd1,  o_tch = o_stb && o_port == 5'd2;
	wire        o_ctl = o_stb && o_port == 5'd3,  o_mis = o_stb && o_port == 5'd4;
	wire        o_bpl = o_stb && o_port == 5'd5,  o_bph = o_stb && o_port == 5'd6;
	wire        o_buf = o_stb && o_port == 5'd7,  o_dma = o_stb && o_port == 5'd8;
	wire        o_lb0 = o_stb && o_port == 5'd9,  o_lb1 = o_stb && o_port == 5'd10, o_lb2 = o_stb && o_port == 5'd11;
	wire        o_cnt = o_stb && o_port == 5'd12, o_sd  = o_stb && o_port == 5'd13;
	wire        i_buf = i_stb && i_port == 3'd1,  i_dma = i_stb && i_port == 3'd2;

	// control: DMA, pad (count only), run, to the CPU, flush, a byte wanted
	reg   [5:0] ctl;
	always @(posedge clk) begin
		if (o_ctl) ctl <= acc[5:0];
		if (crst) ctl <= 6'd0;
	end
	wire        c_dma = ctl[0], c_pad = ctl[1], c_run = ctl[2], c_in = ctl[3];

	// --------------------------------------------------- a mounted image
	// its size in blocks, at most FFFFFF, and {new, read-only, .., size<8>} go
	// to 40 + 4 ID, size<7:0> to F0 + ID. hps_io leaves size and flag standing
	reg         mnt;
	reg   [2:0] mid;
	reg   [2:0] mk;
	reg   [4:0] mt;                         // the program may have looked just before: a little longer
	wire        mnew = mt != 5'd0;
	initial begin mnt = 1'b0; mt = 5'd0; end
	always @(posedge clk) begin
		mt <= mnt ? 5'd31 : mt - {4'd0, mnew};
		if (mnt && ph) begin mk <= mk + 3'd1; if (mk == 3'd4) mnt <= 1'b0; end
		if (img_mounted != 8'd0) begin
			mnt <= 1'b1; mk <= 3'd0;
			mid <= {|img_mounted[7:4], |{img_mounted[7:6], img_mounted[3:2]}, img_mounted[7] | img_mounted[5] | img_mounted[3] | img_mounted[1]};
		end
	end
	wire  [7:0] md = mk == 3'd3 ? img_size[7:0] : mk == 3'd4 ? {1'b1, img_readonly, 5'd0, img_size[8]} : {8{|img_size[39:33]}} |
	                 (mk == 3'd0 ? img_size[16:9] : mk == 3'd1 ? img_size[24:17] : img_size[32:25]);
	wire  [9:0] ma = mk == 3'd3 ? {7'b0011110, mid} : {5'b00010, mid, mk[2] ? 2'd3 : mk[1:0]};

	// --------------------------------------------------- chip registers
	// 0-F as the CPU writes them, 14-17 as it reads 4-7, 13 a new command
	wire  [3:0] n = a[5:2];
	reg         cp, cv, cmd, ge, ci;
	reg         posted;                     // the last interrupt from the program went out
	reg         cack;
	reg   [7:0] cq;
	reg   [3:0] f_in, f_out;
	reg   [4:0] f_n;
	reg  [16:0] tc;
	wire        cgo = cp && ph && !cmd && !mnt;
	wire        cwr = cgo && we && be[0];
	wire        crd = cgo && !we;
	wire        fifo = n == 4'd2;
	wire        full = f_n[4], none = f_n == 5'd0;
	wire        put = f_put || cwr && fifo, get = f_get || crd && fifo;
	assign      f_a = {6'b000010, (ph ? we : f_put) ? f_in : f_out};
	assign      x_we = mnt || cwr && !(fifo && full);
	assign      x_a = mnt ? ma : fifo ? f_a : {5'd0, we ? n == 4'd3 : n[3:2] == 2'd1, n};
	assign      x_d = mnt ? md : d[7:0];
	always @(posedge clk) begin
		cv <= cgo;
		if (cgo) begin cp <= 1'b0; ci <= irq; end
		if (go_chip) cp <= 1'b1;
		cack <= cv;
		if (cv) case (n)
			4'd0:    cq <= tc[7:0];
			4'd1:    cq <= tc[15:8];
			4'd4:    cq <= {ci, ge, q[5:0]};
			4'd5, 4'd6: cq <= ci ? q : 8'd0;
			4'd7:    cq <= {ci ? q[7:5] : 3'd0, f_n};
			default: cq <= q;
		endcase
		if (cwr && n == 4'd3) cmd <= 1'b1;
		if (cwr && fifo && full) ge <= 1'b1;
		if (crd && n == 4'd5 && irq) begin irq <= 1'b0; ge <= 1'b0; end
		if (put && !full) begin f_in <= f_in + 4'd1; f_n <= f_n + 5'd1; end
		if (get && !none) begin f_out <= f_out + 4'd1; f_n <= f_n - 5'd1; end
		irq_gone <= o_mis && acc[3];
		if (o_mis) begin
			if (acc[0] && (!cmd || acc[1])) irq <= 1'b1;    // not after a select that ends it
			posted <= acc[0] && (!cmd || acc[1]);
			if (acc[1]) cmd <= 1'b0;
			if (acc[2]) begin f_in <= 4'd0; f_out <= 4'd0; f_n <= 5'd0; end
			if (acc[3]) begin irq <= 1'b0; ge <= 1'b0; end
			if (acc[4]) ge <= 1'b1;
		end
		if (crst) begin cmd <= 1'b0; irq <= 1'b0; ge <= 1'b0; end
		if (rst) begin cp <= 1'b0; cv <= 1'b0; cack <= 1'b0; end
	end

	// ----------------------------------------------------------- memory
	wire        w_rdy, r_v, idle, dack;
	wire  [7:0] r_d, bq;
	wire [31:0] map_rd, adr_rd;
	wire        s_end, tc0 = tc == 17'd0;
	reg         bv;
	wire        s_on  = c_run && !s_end;
	wire        s_pad = s_on && c_pad;
	wire        s_wr  = s_on && !c_pad && c_in && bv && w_rdy;
	wire        s_rd  = s_on && !c_pad && !c_in && r_v;
	scsi_dma dma (.clk(clk), .rst(rst), .go_map(go_map), .go_adr(go_adr), .we(we), .adr(a), .be(be), .dat(d), .ack(dack),
		.map_rd(map_rd), .adr_rd(adr_rd), .clr(!c_dma || c_pad), .w_v(s_on && !c_pad && c_in && bv || o_dma && !c_pad), .w_d(c_run ? bq : acc),
		.w_rdy(w_rdy), .flush(ctl[4]), .idle(idle), .r_req(s_on && !c_in && !c_pad || ctl[5] && !c_pad && !tc0), .r_v(r_v), .r_d(r_d),
		.r_take(s_rd || i_dma && !c_pad), .bad(map_err), .d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat));
	always @(posedge clk) begin
		if (o_tcl) tc[7:0] <= acc;
		if (o_tch) tc[16:8] <= {acc == 8'd0 && tc[7:0] == 8'd0, acc};
		if (s_pad || s_wr || s_rd || o_dma || i_dma) tc <= tc - 17'd1;
	end
	reg         rmap;
	always @(posedge clk) if (go_chip || go_map || go_adr) rmap <= go_map;
	assign ack  = cack || dack;
	assign rdat = cack ? {4{cq}} : rmap ? map_rd : adr_rd;

	// ----------------------------------------------------------- images
	// one request at a time:
	//
	//    PRE   a disk's: the request, and a write's data, to DDR3
	//    REQ   sd_rd or sd_wr stands until its ack
	//    ACT   until the ack falls and its last word is through; words may come
	//    POST  a disk's without words: the reply, and a read's data, from DDR3
	//
	// Too few words, or neither words nor the reply: Main went away. The request
	// is made again; a read's blocks that are here may be on their way to memory and
	// stay as they are. A new image in its lane withdraws one that Main has not taken,
	// and one that would be made again: they would be for the old image.
	//
	// Error replies are asked for until a disk's request for them comes back with
	// words. A flush then goes once more, without. Words again: this Main writes
	// straight to the card, so there is nothing to flush
	//
	// A long request (READ LONG, or as a flush WRITE LONG) has failed until Main
	// replies. Words are from a Main that does not know it, which says nothing
	// about error replies
	localparam [2:0] R_IDLE = 0, R_PRE = 1, R_REQ = 2, R_ACT = 3, R_POST = 4;
	reg   [2:0] rs;
	reg   [2:0] sid;
	reg         s_dir, s_ack, s_half, s_old, s_fl, s_lg;   // a flush, long
	reg   [3:0] fe;                         // Main told of a disk's failed write
	reg   [3:0] tk;                         // the initiator knows: Main may forget it
	reg   [3:0] nc;                         // a disk's Main has no error replies
	reg         bad;                        // the last request was not done
	reg  [23:0] lba;
	reg   [5:0] cnt;
	reg   [2:0] tail;                       // clocks after the ack
	reg   [3:0] have;                       // a read's blocks from a try before
	reg   [4:0] blks;                       // blocks in this try; Main's next command clears the address
	reg         some;                       // words came
	wire        cd_ack;                     // the CD's, of a request from here
	wire        sact = (sd_ack & 8'hEF) != 8'd0 || cd_ack;
	wire        pl_ack = sd_ack[4] && !cd_ack; // the player's
	wire        act = sact || tail != 3'd0 && !pl_ack;
	wire        s_req = rs == R_REQ;
	wire        s_busy = rs != R_IDLE || s_ack || sact;
	assign sd_lba = {8'd0, lba};
	assign sd_blk_cnt = cnt;
	wire  [7:0] rq_rd = {7'd0, s_req && !s_dir} << sid, rq_wr = {7'd0, s_req && s_dir} << sid;
	wire        cd_rd, cd_wr;
	assign sd_rd = {rq_rd[7:5], cd_rd, rq_rd[3:0]};
	assign sd_wr = {rq_wr[7:5], cd_wr, rq_wr[3:0]};
	wire        s_new = !(mnew && mid == acc[2:0]);
	wire        gone = s_old || img_mounted[sid];
	wire        got  = blks == cnt[4:0] + 5'd1;
	wire        k_done, k_again, k_err, k_bad, k_ask;
	wire        nocap = k_ask && !sid[2] && got && !gone && !s_lg;
	initial begin rs = R_IDLE; s_ack = 1'b0; tail = 3'd0; end
	always @(posedge clk) begin
		s_ack <= sact;
		tail <= sact ? 3'd7 : pl_ack ? 3'd0 : tail - {2'd0, tail != 3'd0};
		if (o_lb0) lba[7:0] <= acc;
		if (o_lb1) lba[15:8] <= acc;
		if (o_lb2) lba[23:16] <= acc;
		if (o_cnt) cnt <= acc[5:0];
		s_old <= gone;
		if (rs == R_REQ) begin blks <= 5'd0; some <= 1'b0; end
		else if (rs == R_ACT && sd_buff_addr[13:1] != 13'd0) begin blks <= sd_buff_addr[13:9]; some <= 1'b1; end
		case (rs)
		R_IDLE: if (o_sd && !acc[4]) begin
			if (s_new) rs <= acc[2] ? R_REQ : R_PRE;
			s_dir <= acc[7]; s_half <= acc[6]; s_fl <= acc[5]; s_lg <= acc[3]; sid <= acc[2:0]; s_old <= img_mounted[acc[2:0]]; have <= 4'd0;
		end
		R_PRE:  if (k_done) rs <= gone ? R_IDLE : R_REQ;
		R_REQ:  if (sact) rs <= R_ACT; else if (gone) rs <= R_IDLE;
		R_ACT:  if (!act) begin
			rs <= got ? (nocap && s_fl ? R_PRE : R_IDLE) : !sid[2] && !some ? R_POST : gone ? R_IDLE : sid[2] ? R_REQ : R_PRE;
			if (!s_dir && blks[3:0] > have) have <= blks[3:0];
			if (nocap) nc[sid[1:0]] <= 1'b1;
		end
		R_POST: if (k_done) rs <= R_IDLE; else if (k_again) rs <= gone ? R_IDLE : R_PRE;
		default: rs <= R_IDLE;
		endcase
		if (o_cnt) bad <= 1'b0;
		if (o_sd && acc[3]) bad <= 1'b1;
		if (rs == R_POST && k_done) begin
			bad <= k_bad; tk[sid[1:0]] <= 1'b0;
			if (k_err && !gone) fe[sid[1:0]] <= 1'b1;
		end
		if (o_sd && acc[4]) begin fe[acc[1:0]] <= 1'b0; tk[acc[1:0]] <= 1'b1; end
		if (rst) begin tk <= 4'd0; nc <= 4'd0; end
		for (int i = 0; i < 4; i++) if (img_mounted[i] || rst_pwr) begin fe[i] <= 1'b0; tk[i] <= 1'b0; nc[i] <= 1'b0; end
		if (rst_pwr) rs <= R_IDLE;
	end

	// its way to the buffer
	wire [11:0] kx_a;
	wire  [7:0] kx_d;
	wire        kx_we;
	reg  [11:0] kb_a;
	reg   [7:0] kb_d;
	reg         kb_we;
	always @(posedge clk) begin kb_a <= kx_a; kb_d <= kx_d; kb_we <= kx_we; end
	wire        b_act, b_rd, b_we, b_busy, b_rdy, cr_rd, cr_we, cr_busy, cr_rdy;
	wire  [9:0] b_addr, nc_a;
	wire [16:0] cr_addr;
	wire  [7:0] b_burst;
	wire [63:0] b_din, cr_din;
	kmin_scsi_ddr ddr (.clk(clk), .rst_n(!rst_pwr), .pre(rs == R_PRE), .post(rs == R_POST), .words(rs == R_ACT && !act && !sid[2] && some),
		.done(k_done), .again(k_again), .on(), .fl(s_fl), .lg(s_lg), .err(k_err), .bad(k_bad), .caps(!nc[sid[1:0]]), .ack(tk[sid[1:0]]), .asked(k_ask), .wr(s_dir), .slot(sid), .lba(sd_lba), .n(cnt[3:0] + 4'd1),
		.x_addr(kx_a), .x_we(kx_we), .x_d(kx_d), .x_q(bqr), .dk_act(b_act), .dk_rd(b_rd), .dk_we(b_we), .dk_addr(b_addr), .dk_burst(b_burst),
		.dk_din(b_din), .dk_busy(b_busy), .dk_dout(dk_dout), .dk_dout_ready(b_rdy));
	ddr_share share (.clk(clk), .rst_n(!rst_pwr), .a_rd(cr_rd), .a_we(cr_we), .a_addr({12'h002, cr_addr}), .a_din(cr_din), .a_busy(cr_busy), .a_dout_ready(cr_rdy),
		.b_act(b_act), .b_rd(b_rd), .b_we(b_we), .b_addr({19'd0, b_addr}), .b_burst(b_burst), .b_din(b_din), .b_busy(b_busy), .b_dout_ready(b_rdy),
		.busy(dk_busy), .dout_ready(dk_dout_ready), .rd(dk_rd), .we(dk_we), .addr({nc_a, dk_addr}), .burst(dk_burst), .din(dk_din));

	// a target does not wait for ever: the driver gives a command 4 s
	reg  [LATE:0] lt;
	wire        late = lt[LATE];
	always @(posedge clk)
		if (irq || !s_busy) lt <= {(LATE+1){1'b0}};
		else if (!late) lt <= lt + 1'b1;

	// used: read or written since the reset
	reg   [3:0] used, held;
	assign disk_held = held != 4'd0;
	always @(posedge clk) begin
		if (o_sd && s_new && !acc[2] && !acc[4]) used[acc[1:0]] <= 1'b1;
		if (guard) held <= held | img_mounted[3:0] & used;
		if (rst) begin used <= 4'd0; held <= 4'd0; end
	end

	// ---------------------------------------------------------- CD audio
	// ports 16 to 31 take bytes 0 to 15 of Main's reply
	wire        cd_rstd;
	wire  [2:0] cd_play;
	wire [19:0] cd_pos;
	kmin_cdda #(.CLK_HZ(CD_HZ)) cdda (.clk(clk), .rst_n(!rst_pwr), .img_mounted(img_mounted[4]), .cd_reset(rst || o_stb && o_port == 5'd14),
		.st_v(o_stb && o_port[4]), .st_i(o_port[3:0]), .st_d(acc), .cd_play(cd_play), .cd_pos(cd_pos), .cd_rstd(cd_rstd), .cd_vol(),
		.t_rd(rq_rd[4]), .t_wr(rq_wr[4]), .t_lba(sd_lba), .t_blk_cnt(cnt), .t_ack(cd_ack),
		.sd_lba(cd_lba), .sd_blk_cnt(cd_blk_cnt), .sd_rd(cd_rd), .sd_wr(cd_wr), .sd_ack(sd_ack[4]), .sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_wr(sd_buff_wr),
		.cr_rd(cr_rd), .cr_we(cr_we), .cr_addr(cr_addr), .cr_din(cr_din), .cr_busy(cr_busy), .cr_dout(dk_dout), .cr_dout_ready(cr_rdy),
		.audio_l(cd_l), .audio_r(cd_r), .dbg());

	// ----------------------------------------------------------- buffer
	// written by the image and read by the stream, or the other way round
	(* ramstyle = "M10K, no_rw_check" *) reg [7:0] buff [0:(1<<BW)-1];
	reg  [BW-1:0] bp;
	reg         wrap;                       // bp has passed the end of a block
	reg   [7:0] bqr;
	assign      bq = bqr;
	assign      sd_buff_din = bqr;
	assign      s_end = wrap || tc0;
	wire        step = s_pad || s_wr || s_rd || o_buf || i_buf;
	wire        kon  = rs == R_PRE || rs == R_POST;
	wire        sget = act && !s_dir && !s_fl || rs == R_POST && !s_dir, sput = act && s_dir || rs == R_PRE && (s_dir || s_lg);
	wire [BW-1:0] sa = {s_half, kon ? kb_a : sd_buff_addr[BW-2:0]};
	wire        bwe = sget ? (kon ? kb_we : sd_buff_wr) && {1'b0, sa[11:9]} >= have : s_rd || s_pad && !c_in || o_buf;
	wire [BW-1:0] bwa = sget ? sa : bp, bra = sput ? sa : bp;
	wire  [7:0] bwd = sget ? (kon ? kb_d : sd_buff_dout) : o_buf ? acc : r_d & {8{!c_pad}};
	always @(posedge clk) begin
		if (bwe) buff[bwa] <= bwd;
		bqr <= buff[bra];
`ifdef CHECK
		if (bwe && bwa == bra) bqr <= $random;
`endif
	end
	always @(posedge clk) begin
		bv <= !step && !o_bpl && !o_bph && !sput;
		if (step) begin bp <= bp + 1'b1; if (&bp[8:0]) wrap <= 1'b1; end
		if (o_bpl) begin bp[7:0] <= acc; wrap <= 1'b0; end
		if (o_bph) bp[BW-1:8] <= acc[BW-9:0];
	end

	always @* case (i_port)
		3'd0:    i_d = {4'd0, rs == R_POST ? {1'b0, kb_a[11:9]} : s_ack || act ? sd_buff_addr[12:9] : 4'd0};
		3'd1:    i_d = bqr;
		3'd3:    i_d = {late, fe[sid[1:0]], bad, mrst, cd_rstd, cd_play};
		3'd4:    i_d = cd_pos[7:0];
		3'd5:    i_d = {cy, acc[7:1]};      // A shifted right, the carry above it
		3'd6:    i_d = cd_pos[15:8];
		3'd7:    i_d = {4'd0, cd_pos[19:16]};
		default: i_d = r_d & {8{!c_pad}};
	endcase
	assign cond = {1'b0, posted, full, c_dma ? tc0 : none, s_busy || mnt || mnew, idle, w_rdy || c_pad, r_v || c_pad, wrap, tc0, s_end, irq, cmd, 3'b000};
endmodule
`default_nettype wire
