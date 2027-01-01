// Second-level cache: write-back, direct mapped, 64-bit data, lines of 16 or 32
// bytes. The first level's lines have 16.
// One view of memory for the fast pipeline, the microcoded CPU and DMA.
//
//   stores -> ring --+
//   data fills ------+--> A ----> T ------> H -------> W
//   line fills ------+  address  RAMs,    act on     RAM
//   microcode, DMA --+           compare  the hit    write
//
// A store stays in its ring slot until it is done. One that misses is left
// there and later ones go on, so hits pass it. Order still holds: a line with
// a waiting store is not in the cache, so everything else for that line misses
// and waits too. When a line comes in, all lookups stop and the ring is gone
// through again from its oldest store, before anybody else sees the line.
//
// One line is fetched at a time. What is behind the miss in the pipeline is
// dropped and tried again later; the old line goes to a buffer (V ops) while the
// memory is read. A load or an instruction line gets its data as they come in,
// the quadword asked for first, if no store waits. The old line is written after that.
`default_nettype none
module l2_cache #(
	parameter AB    = 22,                  // log2 quadwords of memory (22: 32 MB)
	parameter LB    = 2,                   // log2 quadwords in a line, 1 or 2
	parameter SB    = 11,                  // log2 lines
	parameter ROMMB = 31,                  // megabyte of memory that holds the ROM image
	parameter ROM512 = 1,                  // 0: only DMA sees its upper half, 20080000-200BFFFF
	parameter XROM  = 0                    // 1: ROM lines come from the x port, ROMMB's top bit is set
) (
	input  wire         clk,
	input  wire         ph,                // last clock of each half-rate clock
	input  wire         rst,
	input  wire   [7:0] mem_mb,            // megabytes of RAM

	// the pipeline's stores
	input  wire         s_valid,
	input  wire  [26:0] s_qa,
	input  wire  [63:0] s_d,
	input  wire   [7:0] s_be,
	output reg          s_ready,
	output reg          s_err,             // no memory there; the address is on f_qa
	// its data fills: the quadword asked for, then the other one of the line
	input  wire         dm_req,            // held until dm_done, then low for a clock or more
	input  wire  [29:0] dm_pa,
	output reg          dm_done, dm_fail,
	output reg          f_we,
	output reg          f_clr,             // somebody else wrote this quadword: forget it
	output reg   [26:0] f_qa,
	output wire  [63:0] f_d,
	// its instruction lines
	input  wire         im_req,            // the same, im_ack
	input  wire  [29:4] im_pa,
	output reg          im_ack, im_bad,
	output wire [127:0] im_d,

	// the microcoded CPU, half rate: strobe held until ack, then dropped
	input  wire         o_stb, o_we, o_lock,
	input  wire  [29:0] o_adr,
	input  wire  [31:0] o_dat,
	input  wire   [3:0] o_sel,
	output wire         o_ack, o_err,
	output wire  [31:0] o_rdat,
	input  wire         o_hold,            // its references wait,
	output wire         o_held,            // one does
	input  wire         o_io,              // go to the I/O side, but for the ROM's
	input  wire         o_unlk,            // gives up a lock without the write
	// DMA, the same protocol
	input  wire         d_stb, d_we,
	input  wire  [29:0] d_adr,
	input  wire  [31:0] d_dat,
	input  wire   [3:0] d_sel,
	output wire         d_ack, d_err,
	output wire  [31:0] d_rdat,
	// what is not memory, for the microcoded CPU only
	output wire         io_stb, io_we,
	output wire  [29:0] io_adr,
	output wire  [31:0] io_dat,
	output wire   [3:0] io_sel,
	input  wire         io_ack, io_err,
	input  wire  [31:0] io_rdat,
	// write back and forget one line, or all; half rate
	input  wire         fl_req, fl_all,    // held until fl_ack
	input  wire  [29:4] fl_adr,
	output reg          fl_ack,

	// SDRAM controller; see sdram_line
	output wire         r_go,
	output wire [26:4]  r_an,
	output wire [LB-1:0] r_q,
	input  wire         r_v,
	input  wire  [63:0] r_d,
	output wire         w_go,
	output wire [26:4]  w_a,
	input  wire [LB-1:0] w_q,
	output reg   [63:0] w_dat,
	input  wire         w_free,
	// XROM = 1: another memory for the ROM, read only, as slow as it likes. x_req
	// stays until the whole line has come, x_a with it: byte address in the
	// megabyte 20000000, bits below the line's size 0. The line's quadwords come in
	// order, the lowest first, x_v high for one clock each, with any gaps; the first
	// at least 8 clocks after x_req
	output reg          x_req,
	output wire  [19:3] x_a,
	input  wire         x_v,
	input  wire  [63:0] x_d
);
	localparam TB = AB - LB - SB;          // tag bits
	localparam LA = AB - LB;               // line address
	localparam [2:0] O_ST = 0, O_RD = 1, O_WR = 2, O_V = 3, O_F = 4;
	localparam [1:0] DMA = 0, OLD = 1, DM = 2, IM = 3;

	// ------------------------------------------------- stores: the ring
	reg   [4:0] tp, lp, hp, cnt;           // next free, next to look up, oldest
	reg  [15:0] dn;                        // done
	(* ramstyle = "M10K, no_rw_check" *) reg [26:0] ra_m [0:15];
	(* ramstyle = "M10K, no_rw_check" *) reg [71:0] rd_m [0:15];
	reg  [26:0] ra_q;
	reg  [71:0] rd_q;
	wire        take = s_valid && s_ready;
	wire        pop = hp != tp && dn[hp[3:0]];
	wire        hold;                      // no new lookups
	wire        again;                     // everything that waits tries again
	wire        look = !hold && lp != tp;
	wire        rwant;
	reg         locked;
	reg         fl_go;
	reg   [3:0] t_slot;
	always @(posedge clk) begin
		if (take) ra_m[tp[3:0]] <= s_qa;
		ra_q <= ra_m[lp[3:0]];
	end
	always @(posedge clk) begin
		if (take) rd_m[tp[3:0]] <= {s_be, s_d};
		rd_q <= rd_m[t_slot];
	end

	// ------------------------------------------------------------ requests
	wire  [1:0] p_req, p_we;               // the two half-rate ports
	wire [29:0] p_adr [0:1];
	wire [31:0] p_dat [0:1];
	wire  [3:0] p_sel [0:1];
	wire        o_lk;
	reg   [3:0] iss;                       // looked up; waits for its end or for again
	wire  [3:0] req = {im_req, dm_req, p_req};
	wire  [3:0] rq = req & ~iss & {!locked, !locked, 1'b1, !locked};
	reg         own_v;                     // a line came for this one: nothing may replace it before
	reg   [1:0] own;
	wire  [1:0] src = own_v && rq[own] ? own : rq[0] ? DMA : rq[1] ? OLD : rq[2] ? DM : IM;
	assign      rwant = rq != 4'd0;

	// ------------------------------------------------------------ pipeline
	reg         s0_v;
	reg   [3:0] s0_slot;
	reg         a_v, a_wr, a_nop, a_1, a_n, a_two;    // first, last beat; another follows
	reg   [2:0] a_op;
	reg   [1:0] a_src;
	reg   [3:0] a_slot;
	reg  [26:0] a_qa;
	reg         t_v, t_wr, t_nop, t_1, t_n, t_bad, t_rom, t_isf, t_isi, t_isd, t_iso, t_isw, t_iss;
	reg   [2:0] t_op;
	reg   [1:0] t_src;
	reg  [26:0] t_qa;
	reg  [TB-1:0] t_tag;
	reg         h_v, h_wr, h_look, h_hit, h_bad, h_1, h_n, h_rom;
	reg   [2:0] h_op;
	reg   [1:0] h_src;
	reg   [3:0] h_slot;
	reg  [TB-1:0] h_tag, h_vtag;
	reg  [SB+LB-1:0] h_ix;                 // line, quadword
	reg         h_vv, h_vd;
	reg         w_v, w_we, w_tw, w_tv, w_dw, w_dd;
	reg   [7:0] w_be;
	reg  [63:0] w_d;
	reg  [SB+LB-1:0] w_ix;
	reg  [TB-1:0] w_tag;

	wire        go = rwant && !hold && !s0_v && !a_two && lp == tp &&
	                 !(a_v && a_wr) && !(t_v && t_wr) && !(h_v && h_wr);
	wire        empty = !s0_v && !a_v && !t_v && !h_v && !w_v;

	// the line being fetched, or the one being flushed
	localparam [2:0] M_INIT = 0, M_IDLE = 1, M_DRAIN = 2, M_V = 3, M_VW = 4, M_FILL = 5, M_AGN = 6, M_FL = 7;
	reg   [2:0] ms;
	reg  [LA-1:0] ma;                      // its address
	reg  [LB-1:0] vc;                      // quadword of the old line
	reg  [LB-1:0] fc, crit;                // quadwords that came; the one to come first
	reg         mrom;                      // it is the ROM's
	reg         bdm, bim;                  // they go straight to a load, to an instruction line
	reg         came;                      // the last thing done was a fill: nothing else is in the pipeline
	reg         fl;
	reg         want;                      // a miss had to wait for the memory
	reg         vd;
	reg         m_rgo, m_wgo, m_x;
	wire        m_idle = w_free && !m_wgo;
	wire        mi = ms == M_V;
	wire        miss, start;
	wire        fv = (r_v || XROM != 0 && x_v) && ms == M_FILL;
	wire        fvl = fv && (&fc);
	wire [LB-1:0] fq;
	generate
		if (LB == 1) assign fq = crit ^ fc;
		else assign fq = {crit[LB-1] ^ fc[LB-1], fc[LB-1] ? fc[0] : crit[0] ^ fc[0]};
	endgenerate
	assign      hold = ms != M_IDLE;
	assign      again = ms == M_AGN && (came || empty) && !pop;

	always @(posedge clk) begin
		s0_v <= look && !start; s0_slot <= lp[3:0];

		// ---- A: whose turn; the address does not wait for the decision
		a_v <= (s0_v || mi || a_two || go) && !start;
		a_two <= go && src[1] && !a_two && !start;
		a_slot <= s0_slot;
		a_nop <= s0_v && dn[s0_slot];
		if (s0_v) begin
			a_op <= O_ST; a_wr <= 1'b1; a_1 <= 1'b1; a_n <= 1'b1; a_qa <= ra_q;
		end else if (mi) begin
			a_op <= O_V; a_wr <= 1'b1; a_1 <= vc == {LB{1'b0}}; a_n <= &vc;
			a_qa <= {{(27-AB){1'b0}}, ma, vc};
		end else if (a_two) begin
			a_qa[0] <= !a_qa[0]; a_1 <= 1'b0; a_n <= 1'b1;
		end else begin
			a_src <= src; a_1 <= 1'b1; a_n <= !src[1];
			a_wr <= !src[1] && p_we[src[0]]; a_op <= !src[1] && p_we[src[0]] ? O_WR : O_RD;
			a_qa <= src[1] ? (src[0] ? {im_pa, 1'b0} : dm_pa[29:3]) : p_adr[src[0]][29:3];
		end
		if (rst) begin s0_v <= 1'b0; a_v <= 1'b0; a_two <= 1'b0; end
	end

	// ---- T: is it memory; the RAMs give tag and data
	wire        rom = a_qa[26:17] == 10'h200 && (a_qa[16] ^ a_qa[15]) &&
	                  (ROM512 != 0 || a_qa[15] || a_op == O_RD && a_src == DMA);    // 20040000-200BFFFF
	wire        ram = a_qa[26:17] < {2'b00, mem_mb};
	wire [AB-1:0] mqa = {rom ? ROMMB[AB-18:0] : a_qa[AB-1:17], a_qa[16:0]};
	always @(posedge clk) begin
		t_v <= a_v && !start; t_wr <= a_wr; t_nop <= a_nop; t_op <= a_op; t_src <= a_src; t_slot <= a_slot;
		t_1 <= a_1; t_n <= a_n; t_qa <= a_qa; t_tag <= mqa[AB-1:SB+LB];
		t_bad <= !ram && !(rom && !a_wr); t_rom <= rom;
		t_isf <= a_v && !start && a_op == O_RD && a_src == DM;
		t_isi <= a_v && !start && a_op == O_RD && a_src == IM;
		t_isd <= a_v && !start && (a_op == O_RD || a_op == O_WR) && a_src == DMA;
		t_iso <= a_v && !start && (a_op == O_RD || a_op == O_WR) && a_src == OLD;
		t_isw <= a_v && !start && a_op == O_WR;
		t_iss <= a_v && !start && a_op == O_ST && !a_nop;
		if (rst) begin
			t_v <= 1'b0; t_isf <= 1'b0; t_isi <= 1'b0; t_isd <= 1'b0; t_iso <= 1'b0; t_isw <= 1'b0; t_iss <= 1'b0;
		end
	end

	(* ramstyle = "M10K, no_rw_check" *) reg [TB:0] tg [0:(1<<SB)-1];
	(* ramstyle = "M10K, no_rw_check" *) reg        dt [0:(1<<SB)-1];
	reg  [TB:0] tq;
	reg         dyq;
	always @(posedge clk) begin
		if (w_tw) tg[w_ix[LB +: SB]] <= {w_tv, w_tag};
		tq <= tg[a_qa[LB +: SB]];
	end
	always @(posedge clk) begin
		if (w_dw) dt[w_ix[LB +: SB]] <= w_dd;
		dyq <= dt[a_qa[LB +: SB]];
	end
	wire [63:0] cq;
	genvar g;
	generate for (g = 0; g < 8; g = g + 1) begin : g_b
`ifdef VERILATOR
		(* ramstyle = "M10K, no_rw_check" *) reg [7:0] m [0:(1<<(SB+LB))-1];
		reg [7:0] q;
		always @(posedge clk) begin
			if (w_we && w_be[g]) m[w_ix] <= w_d[8*g +: 8];
			// a word read while it is written is not defined
			q <= m[a_qa[SB+LB-1:0]] ^ {8{w_we && w_be[g] && w_ix == a_qa[SB+LB-1:0]}};
		end
`else
		// named outright: the synthesizer needs gigabytes to find a RAM this big
		wire [7:0] q;
		altsyncram #(
			.operation_mode("DUAL_PORT"), .width_a(8), .widthad_a(SB+LB), .numwords_a(1<<(SB+LB)),
			.width_b(8), .widthad_b(SB+LB), .numwords_b(1<<(SB+LB)), .width_byteena_a(1),
			.address_reg_b("CLOCK0"), .outdata_reg_b("UNREGISTERED"),
			.read_during_write_mode_mixed_ports("DONT_CARE"), .ram_block_type("M10K"),
			.power_up_uninitialized("FALSE"), .intended_device_family("Cyclone V"), .lpm_type("altsyncram")
		) m (
			.clock0(clk), .wren_a(w_we && w_be[g]), .address_a(w_ix), .data_a(w_d[8*g +: 8]),
			.address_b(a_qa[SB+LB-1:0]), .q_b(q),
			.aclr0(1'b0), .aclr1(1'b0), .addressstall_a(1'b0), .addressstall_b(1'b0), .byteena_a(1'b1),
			.byteena_b(1'b1), .clock1(1'b1), .clocken0(1'b1), .clocken1(1'b1), .clocken2(1'b1), .clocken3(1'b1),
			.data_b(8'hff), .eccstatus(), .q_a(), .rden_a(1'b1), .rden_b(1'b1), .wren_b(1'b0));
`endif
		assign cq[8*g +: 8] = q;
	end endgenerate

	// ---- H: the answers
	wire        hit = tq == {1'b1, t_tag} && !t_bad;
	reg   [1:0] p_dn;
	reg  [63:0] dq, ilo;
	wire [26:0] fqa = {{(27-AB){1'b0}}, ma, fq};
	wire        fh = LB == 1 || !fc[LB-1];    // the 16 bytes asked for
	assign      f_d = dq;
	assign      im_d = {dq, ilo};
	always @(posedge clk) begin
		h_v <= t_v && !start || fv; h_wr <= t_wr; h_op <= fv ? O_F : t_op; h_src <= t_src; h_slot <= t_slot;
		h_1 <= fv ? fc == {LB{1'b0}} : t_1; h_n <= fv ? &fc : t_n;
		h_look <= t_v && !start && t_1 && !t_nop && (t_op == O_ST || t_op == O_RD || t_op == O_WR);
		h_hit <= hit; h_bad <= t_bad; h_rom <= t_rom; h_tag <= fv ? ma[LA-1:SB] : t_tag; h_ix <= fv ? {ma[SB-1:0], fq} : t_qa[SB+LB-1:0];
		{h_vv, h_vtag} <= tq; h_vd <= dyq;
		dq <= !fv ? cq : XROM != 0 && m_x ? x_d : r_d;
		if (h_v && h_1) ilo <= dq;
		f_qa <= fv ? {mrom ? 10'h200 : fqa[26:17], fqa[16:0]} : t_qa;
		f_we <= t_isf && hit && !start || fv && bdm && fh; f_clr <= t_isw && hit && !start;
		dm_done <= t_isf && (hit && t_n || t_bad && t_1) && !start || fv && bdm && fh && !fc[0]; dm_fail <= t_isf && t_bad && t_1;
		im_ack <= t_isi && t_n && (hit || t_bad) && !start || fv && bim && fh && fc[0]; im_bad <= t_isi && t_n && t_bad;
		p_dn <= {t_iso, t_isd} & {2{(hit || t_bad) && !start}};
		s_err <= t_iss && t_bad && !start;
		if (rst) begin
			h_v <= 1'b0; h_look <= 1'b0; f_we <= 1'b0; f_clr <= 1'b0; dm_done <= 1'b0; im_ack <= 1'b0;
			p_dn <= 2'd0; s_err <= 1'b0;
		end
	end

	// ---- W: writes to the RAMs
	wire        h_st = h_op == O_ST && h_look && h_hit;
	wire        h_sw = h_op == O_WR && h_look && h_hit;
	wire        h_f = h_v && h_op == O_F, h_vi = h_v && h_op == O_V;
	reg  [SB-1:0] wk;                        // set number, for clearing and flushing
	wire        init = ms == M_INIT;
	always @(posedge clk) begin
		w_v <= h_v;
		w_we <= h_st || h_sw || h_f;
		w_d <= h_op == O_ST ? rd_q[63:0] : h_op == O_F ? dq : {2{p_dat[h_src[0]]}};
		w_be <= h_op == O_ST ? rd_q[71:64] : h_op == O_F ? 8'hff :
		        p_adr[h_src[0]][2] ? {p_sel[h_src[0]], 4'h0} : {4'h0, p_sel[h_src[0]]};
		w_ix <= init ? {wk, {LB{1'b0}}} : h_ix;
		w_tw <= init || h_vi && h_1 || h_f && h_n;
		w_tv <= h_f; w_tag <= h_tag;
		w_dw <= init || h_st || h_sw || h_f; w_dd <= !init && !h_f;
	end

	// ----------------------------------------------------- ring, waiting
	assign      miss = h_look && !h_hit && !h_bad;
	wire        mine = h_op != O_ST && h_src == own;
	assign      start = miss && ms == M_IDLE && m_idle && (!own_v || mine || locked);
	always @(posedge clk) begin
		if (take) begin tp <= tp + 5'd1; dn[tp[3:0]] <= 1'b0; end
		if (h_op == O_ST && h_look && (h_hit || h_bad)) dn[h_slot] <= 1'b1;
		if (pop) hp <= hp + 5'd1;
		cnt <= cnt + {4'd0, take} - {4'd0, pop};
		if (again) lp <= hp; else if (look) lp <= lp + 5'd1;
		s_ready <= cnt < 5'd14 && !rwant && !locked && !fl_go && !init;
		iss <= again ? 4'd0 : (iss | (go ? 4'd1 << src : 4'd0)) & req;
		if (start) begin own_v <= h_op != O_ST; own <= h_src; end
		else if (h_look && h_op != O_ST && h_src == own && (h_hit || h_bad)) own_v <= 1'b0;
		if (fvl && (bdm || bim)) own_v <= 1'b0;
		if (again) want <= 1'b0; else if (miss && !start) want <= 1'b1;
		// from the moment the read is sent, so that no DMA write comes behind it
		if (go && src == OLD && o_lk && !p_we[1]) locked <= 1'b1;
		if (p_dn[1] && (h_bad || o_lk && p_we[1]) || o_unlk && ph) locked <= 1'b0;
		if (rst) begin
			tp <= 5'd0; lp <= 5'd0; hp <= 5'd0; cnt <= 5'd0; s_ready <= 1'b0; iss <= 4'd0; own_v <= 1'b0;
			want <= 1'b0; locked <= 1'b0;
		end
	end

	// ------------------------------------------------- one line at a time
	reg  [LA-1:0] wa;                      // the old line's address
	wire          hx = XROM != 0 && h_tag[TB-1];
	wire [LA-1:0] na = ms == M_IDLE ? {h_tag, h_ix[LB +: SB]} : ma;
	assign      r_go = m_rgo && !m_x, r_q = crit, x_a = {ma[16-LB:0], {LB{1'b0}}};
	wire [31:0] rx = {{(32-LA){1'b0}}, na} << (LB - 1), wx = {{(32-LA){1'b0}}, wa} << (LB - 1);
	assign      r_an = rx[22:0];
	assign      w_go = m_wgo, w_a = wx[22:0];
	(* ramstyle = "M10K, no_rw_check" *) reg [63:0] vb [0:(1<<LB)-1];
	always @(posedge clk) begin
		if (h_vi) vb[h_ix[LB-1:0]] <= dq;
		w_dat <= vb[w_q];
	end
`ifdef CHECK
	// a line's first quadword may not come before the old line is read out
	always @(posedge clk) if (!rst && (r_v || XROM != 0 && x_v) && (ms != M_FILL || t_v) && ms != M_INIT) $fatal(1, "l2_cache: data from the memory in state %0d", ms);
`endif
	always @(posedge clk) begin
		m_rgo <= 1'b0; m_wgo <= 1'b0;
		if (ph) begin fl_go <= fl_req && !fl_ack; if (!fl_req) fl_ack <= 1'b0; end
		if (h_vi && h_1) begin vd <= h_vv && h_vd; wa <= {h_vtag, h_ix[LB +: SB]}; end
		if (h_vi && h_n) m_wgo <= vd;
		if (ms == M_IDLE) begin
			crit <= h_op == O_RD && !hx ? h_ix[LB-1:0] : {LB{1'b0}};
			// not past a store that waits: it may be for this line; not from the slow port
			bdm <= h_op == O_RD && h_src == DM && hp == tp && !hx; bim <= h_op == O_RD && h_src == IM && hp == tp && !hx;
			fc <= {LB{1'b0}}; vc <= {LB{1'b0}}; came <= 1'b0;
			m_x <= hx; mrom <= h_rom;
		end
		if (fv) fc <= fc + 1'b1;
		if (mi) vc <= vc + 1'b1;
		case (ms)
		M_INIT: begin wk <= wk + 1'b1; if (&wk) ms <= M_IDLE; end
		M_IDLE:
			if (start) begin
				ms <= M_V; ma <= na; m_rgo <= 1'b1; fl <= 1'b0; x_req <= hx;
			end else if (fl_go && m_idle && hp == tp) begin
				ms <= M_DRAIN; fl <= 1'b1; wk <= {SB{1'b0}};
				ma <= {{TB{1'b0}}, fl_all ? {SB{1'b0}} : fl_adr[LB+3 +: SB]};
			end else if (want && m_idle && (!own_v || locked)) ms <= M_AGN;
		M_DRAIN: if (empty) ms <= M_V;
		M_V: if (&vc) ms <= fl ? M_VW : M_FILL;
		M_VW: if (empty) ms <= M_FL;
		M_FILL: if (fvl) begin ms <= M_AGN; came <= 1'b1; x_req <= 1'b0; end
		M_AGN: if (again) ms <= M_IDLE;
		default:
			if (m_idle && fl_all && !(&wk)) begin
				ms <= M_V; wk <= wk + 1'b1; ma[SB-1:0] <= ma[SB-1:0] + 1'b1;
			end else if (m_idle && ph) begin
				ms <= M_AGN; fl_ack <= 1'b1; fl_go <= 1'b0;
			end
		endcase
		if (rst) begin
			ms <= M_INIT; wk <= {SB{1'b0}}; fl_go <= 1'b0; fl_ack <= 1'b0; x_req <= 1'b0;
		end
	end

	l2_slow #(.IO(1)) old (
		.clk(clk), .ph(ph), .rst(rst),
		.hold(o_hold), .held(o_held), .all_h(o_io), .stb_h(o_stb), .we_h(o_we), .lock_h(o_lock), .adr_h(o_adr), .dat_h(o_dat), .sel_h(o_sel),
		.ack(o_ack), .err(o_err), .rdat(o_rdat),
		.q_req(p_req[1]), .q_we(p_we[1]), .q_lock(o_lk), .q_adr(p_adr[1]), .q_dat(p_dat[1]), .q_sel(p_sel[1]),
		.done(p_dn[1]), .bad(h_bad), .d(dq), .quiet(hp == tp),
		.io_stb(io_stb), .io_ack_h(io_ack), .io_err_h(io_err), .io_rdat_h(io_rdat));
	assign io_we = p_we[1], io_adr = p_adr[1], io_dat = p_dat[1], io_sel = p_sel[1];

	l2_slow #(.IO(0)) dma (
		.clk(clk), .ph(ph), .rst(rst),
		.hold(1'b0), .held(), .all_h(1'b0), .stb_h(d_stb), .we_h(d_we), .lock_h(1'b0), .adr_h(d_adr), .dat_h(d_dat), .sel_h(d_sel),
		.ack(d_ack), .err(d_err), .rdat(d_rdat),
		.q_req(p_req[0]), .q_we(p_we[0]), .q_lock(), .q_adr(p_adr[0]), .q_dat(p_dat[0]), .q_sel(p_sel[0]),
		.done(p_dn[0]), .bad(h_bad), .d(dq), .quiet(1'b1),
		.io_stb(), .io_ack_h(1'b0), .io_err_h(1'b0), .io_rdat_h(32'd0));
endmodule
`default_nettype wire
