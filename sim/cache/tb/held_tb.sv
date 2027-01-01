// What the hold exceptions count on, with the real sources: a register that
// l2_slow copies does not change at the edge that takes the copy.
`default_nettype none
`include "ipr.vh"
module held_tb (input wire clk, clk50, input wire [31:0] seed, output reg [63:0] n [0:7], output wire [1:0] moved, output wire acked, inuse);
	reg         tg = 0, tgq = 0, ph = 0, rst = 1, rst1 = 1;
	always @(posedge clk50) tg <= !tg;
	always @(posedge clk) begin tgq <= tg; ph <= tg != tgq; rst1 <= rst; end
	function automatic bit one(input int k); return $urandom_range(k - 1) == 0; endfunction
	reg   [9:0] up = 0;
	int         gap = 1;                      // how busy everything is, changed at times
	always @(posedge clk50) begin
		if (!(&up)) up <= up + 1'd1;
		rst <= up < 10'd8 || (&up) && one(20000);
		if (one(500)) gap <= 1 << $urandom_range(6);
	end

	// two DMA masters, each holds its request until the answer
	reg   [1:0] m_stb = 0, m_we;
	reg  [59:0] m_adr;
	reg  [63:0] m_dat;
	reg   [7:0] m_sel;
	wire  [1:0] m_ack;
	always @(posedge clk50) for (int i = 0; i < 2; i++) if (rst || !m_stb[i] || m_ack[i]) begin
		m_stb[i] <= !rst && one(gap);
		m_we[i] <= 1'($urandom); m_adr[30*i +: 30] <= 30'($urandom); m_dat[32*i +: 32] <= $urandom; m_sel[4*i +: 4] <= 4'($urandom);
	end
	wire        d_stb, d_we, d_ack, d_err;
	wire [29:0] d_adr;
	wire [31:0] d_dat, d_rdat;
	wire  [3:0] d_sel;
	ka49_dma #(.N(2)) src (.clk(clk50), .rst(rst), .m_stb(m_stb), .m_we(m_we), .m_adr(m_adr), .m_dat(m_dat), .m_sel(m_sel), .m_ack(m_ack), .m_err(), .m_rdat(),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel), .d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat));

	// answers to the DMA engine; loads and changes seen by tb_held.cpp, which spoils m_rdat
	// and x_d before each edge: what is not spoilt after it was loaded there
	reg  [32:0] dr;
	reg  [63:0] xq;
	always @(posedge clk) begin dr <= {dma.err, dma.rdat}; xq <= xrom.q; end
	assign      moved = {xrom.q !== xq, {dma.err, dma.rdat} !== dr};
	assign      acked = m_ack != 2'd0;
	assign      inuse = x_v;                 // being used, not to be spoilt

	// the boot ROM's words
	reg         x_req = 0, dbs = 0;
	reg  [63:0] dd, want [$];
	reg   [4:0] pend = 0;
	reg   [2:0] got = 0;
	wire        x_v, dq_rd;
	wire [63:0] x_d;
	reg         dv = 0;
	always @(posedge clk50) begin
		dbs <= one(3); dv <= 1'b0; dd <= {$urandom, $urandom};
		if (dq_rd && !dbs) pend <= 5'd4;
		if (pend != 5'd0 && one(gap > 4 ? 4 : gap)) begin dv <= 1'b1; pend <= pend - 1'b1; end
		if (dv && !rst && !xrom.drop) want.push_back(dd);
	end
	always @(posedge clk) begin
		if (rst1) begin x_req <= 1'b0; got <= 3'd0; want.delete(); end
		else if (!x_req) begin if (one(20)) x_req <= 1'b1; end
		else if (x_v) begin
			got <= got + 1'b1; n[7] <= n[7] + 1; if (got[1:0] == 2'd3) x_req <= 1'b0;
			if (want.size() == 0 || x_d !== want[0]) begin $display("held: x_d is %h with x_v", x_d); $fatal; end
			void'(want.pop_front());
		end
	end
	ka49_xrom #(.LB(2)) xrom (.clk(clk50), .clk100(clk), .rst(rst), .x_req(x_req), .x_a(17'd0), .x_v(x_v), .x_d(x_d),
		.ddr_busy(dbs), .ddr_rd(dq_rd), .ddr_addr(), .ddr_burstcnt(), .ddr_dout_ready(dv), .ddr_dout(dd));

	// the microcoded CPU's references, and translations for the pipeline
	reg         stb = 0, we, pmem, wint, prb, mck = 0, iwe = 0;
	reg  [31:0] adr, dat, idat;
	reg   [1:0] sz, mode;
	reg   [6:0] iadr;
	wire        ack, flt, bus_err;
	always @(posedge clk50) begin
		iwe <= 1'b0;
		if (rst || stb && (ack || flt)) stb <= 1'b0;
		else if (!stb && !ack && !flt) begin
			if (one(gap)) begin
				bit w, p;
				w = !one(3); p = one(16);
				stb <= 1'b1; adr <= {2'($urandom), 14'd0, 16'($urandom)}; if (one(3)) adr[8:0] <= 9'h1FC + 9'($urandom_range(3));
				dat <= $urandom; sz <= 2'($urandom); mode <= 2'($urandom); pmem <= one(4); prb <= p; we <= w && !p; wint <= w;
			end else if (!(&up) || one(100)) begin
				iwe <= 1'b1; idat <= $urandom;
				case ($urandom_range(8))
				0: iadr <= `IPR_P0BR;
				1: iadr <= `IPR_P0LR;
				2: iadr <= `IPR_P1BR;
				3: iadr <= `IPR_P1LR;
				4: iadr <= `IPR_SBR;
				5: iadr <= `IPR_SLR;
				6: begin iadr <= `IPR_MAPEN; idat[0] <= !one(8); end
				7: iadr <= `IPR_TBIA;
				default: iadr <= `IPR_TBIS;
				endcase
				if (one(2)) idat[31:30] <= 2'b10;
			end
		end
		mck <= stb && !rst && (mck || bus_err);
	end
	reg         xr = 0, xw, xi;
	reg   [1:0] xm;
	reg  [31:0] xv;
	wire        xa;
	always @(posedge clk50) if (rst || !xr || xa) begin
		xr <= !rst && one(gap); xw <= 1'($urandom); xi <= 1'($urandom); xm <= 2'($urandom); xv <= {2'($urandom), 14'd0, 16'($urandom)};
	end
	wire        va_stb, va_we, va_ack, o_stb, o_we, o_ack, o_err, c_ack, c_err;
	wire [31:0] va_adr, va_dat, va_rdat, o_adr, o_dat, o_rdat, c_rdat;
	wire  [3:0] va_sel, o_sel;
	wire        walk;
	assign      bus_err = o_stb && c_ack && c_err;
	vcache vcache (.clk(clk50), .rst(rst), .IN_STB_I(stb), .IN_ADR_I(adr), .IN_DAT_I(dat), .IN_WE_I(we), .IN_DAT_O(), .IN_ACK_O(ack),
		.in_passthru(pmem), .in_sz(sz), .in_mcheck(mck), .in_flt(flt), .in_walk(walk), .UT_STB_O(va_stb), .UT_ADR_O(va_adr), .UT_DAT_O(va_dat), .UT_SEL_O(va_sel),
		.UT_WE_O(va_we), .UT_DAT_I(va_rdat), .UT_ACK_I(va_ack));
	mmu mmu (.clk(clk50), .rst(rst), .mem_mb(8'd128), .IN_STB_I(va_stb), .IN_WE_I(va_we), .IN_ADR_I(va_adr), .IN_DAT_I(va_dat), .IN_SEL_I(va_sel),
		.IN_DAT_O(va_rdat), .IN_ACK_O(va_ack), .cpu_stb(stb), .in_pmem(pmem), .in_wint(wint), .in_probe(prb), .in_mode(mode), .in_con(1'b0),
		.in_mcheck(mck), .tb_off(1'b0), .ipr_we(iwe), .ipr_adr(iadr), .ipr_dat(idat), .flt(flt), .flt_va(), .flt_par(), .flt_tnv(), .progress(), .walk(walk), .mapen_o(),
		.F_VA(32'd0), .f_wr(1'b0), .f_mode(2'd0), .f_fresh(), .f_ok(), .f_pa(), .f_pfnlo(),
		.x_req(xr), .x_wr(xw), .x_if(xi), .x_mode(xm), .x_va(xv), .x_ack(xa), .x_ackif(), .x_fail(), .x_pte(),
		.UT_STB_O(o_stb), .UT_WE_O(o_we), .UT_ADR_O(o_adr), .UT_DAT_O(o_dat), .UT_SEL_O(o_sel), .UT_DAT_I(c_rdat), .UT_ACK_I(o_stb && c_ack && !c_err));
	mcp_out #(34) oout (.clk(clk), .ph(ph), .d({o_ack, o_err, o_rdat}), .q({c_ack, c_err, c_rdat}));

	// the cache: answers when it likes, mostly with valid page table entries
	reg         hold = 0, io_ack = 0, io_err;
	reg  [31:0] io_rdat;
	reg   [1:0] dn = 0, bad;
	reg  [63:0] rd;
	wire  [1:0] q_req;
	wire        io_stb, q_we, q_dwe;
	wire [29:0] q_dadr;
	wire [31:0] q_ddat;
	wire  [3:0] q_dsel;
	always @(posedge clk) begin
		for (int i = 0; i < 2; i++) dn[i] <= q_req[i] && !dn[i] && !rst1 && one(gap > 8 ? 8 : gap);
		bad <= {one(40), one(40)}; rd <= {$urandom, $urandom};
		if (!one(8)) begin rd[31] <= 1'b1; rd[63] <= 1'b1; rd[30:27] <= 4'd4; rd[62:59] <= 4'd4; end
		hold <= hold ? !one(20) : one(100);
	end
	always @(posedge clk50) begin
		io_ack <= io_stb && !rst && (io_ack || one(4));
		if (!io_ack) begin io_err <= one(8); io_rdat <= $urandom; end
	end
	l2_slow #(.IO(1)) old (.clk(clk), .ph(ph), .rst(rst1), .hold(hold), .held(), .all_h(1'b0), .stb_h(o_stb), .we_h(o_we), .lock_h(1'b0), .adr_h(o_adr[29:0]), .dat_h(o_dat), .sel_h(o_sel),
		.ack(o_ack), .err(o_err), .rdat(o_rdat), .q_req(q_req[1]), .q_we(q_we), .q_lock(), .q_adr(), .q_dat(), .q_sel(), .done(dn[1]), .bad(bad[1]), .d(rd), .quiet(1'b1),
		.io_stb(io_stb), .io_ack_h(io_ack), .io_err_h(io_err), .io_rdat_h(io_rdat));
	l2_slow #(.IO(0)) dma (.clk(clk), .ph(ph), .rst(rst1), .hold(1'b0), .held(), .all_h(1'b0), .stb_h(d_stb), .we_h(d_we), .lock_h(1'b0), .adr_h(d_adr), .dat_h(d_dat), .sel_h(d_sel),
		.ack(d_ack), .err(d_err), .rdat(d_rdat), .q_req(q_req[0]), .q_we(q_dwe), .q_lock(), .q_adr(q_dadr), .q_dat(q_ddat), .q_sel(q_dsel), .done(dn[0]), .bad(bad[0]), .d(rd), .quiet(1'b1),
		.io_stb(), .io_ack_h(1'b0), .io_err_h(1'b0), .io_rdat_h(32'd0));

	// an access that waits for a page table reference is there before the MMU looks
	reg         wt = 0;
	always @(posedge clk50) begin
		if (stb && walk && vcache.state == 0 && !rst) begin wt <= 1'b1; if (!wt) n[6] <= n[6] + 1; end else if (va_stb || !stb || rst) wt <= 1'b0;
		if (wt && !va_stb && mmu.state == 0 && stb && !rst) begin $display("held: the wait costs a clock"); $fatal; end
	end

	// the registers themselves, before and after each edge that takes
	wire [66:0] D = {src.d_adr, src.d_dat, src.d_sel, src.d_we};
	wire [68:0] V = {vcache.ut_addr, vcache.ut_wdata, vcache.ut_sel, vcache.ut_write};
	wire [96:0] M = {mmu.pa, mmu.badr, mmu.bwdat, mmu.bwe};
	reg  [66:0] D1;
	reg  [68:0] V1;
	reg  [96:0] M1;
	reg         ob, db, w1;
	initial begin for (int i = 0; i < 8; i++) n[i] = 0; void'($urandom(seed)); end
	always @(posedge clk) begin
		D1 <= D; V1 <= V; M1 <= M; ob <= old.busy; db <= dma.busy; w1 <= mmu.bstb;
		if (!rst1 && dma.busy && !db) begin
			n[0] <= n[0] + 1; n[1] <= n[1] + 64'(q_dwe);
			if (D !== D1) begin $display("held: ka49_dma changed at the edge that takes, %h now %h", D1, D); $fatal; end
			if ({q_dadr, q_ddat, q_dsel, q_dwe} !== {m_adr[30*src.g +: 30], m_dat[32*src.g +: 32], m_sel[4*src.g +: 4], m_we[src.g]}) begin
				$display("held: not the master's request"); $fatal;
			end
		end
		if (!rst1 && old.busy && !ob) begin
			n[2] <= n[2] + 1; n[3] <= n[3] + 64'(q_we); n[4] <= n[4] + 64'(w1); n[5] <= n[5] + 64'(w1 && q_we);
			if (M !== M1) begin $display("held: mmu changed at the edge that takes, %h now %h", M1, M); $fatal; end
			if (V !== V1) begin $display("held: vcache changed at the edge that takes, %h now %h", V1, V); $fatal; end
		end
	end
endmodule
`default_nettype wire
