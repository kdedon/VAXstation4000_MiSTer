// The microcoded CPU (cpu.v, 50 MHz) and the fast pipeline (fx_core, 100 MHz).
//
// Both clocks come from one PLL with their edges aligned: clk50 rises with
// every second edge of clk100. ph is high in the second half of a clk50 clock.
// Whatever clk50 registers send is taken at the end of that half; what goes
// the other way is registered with clk50. Only one of the two runs at a time.
//
// The CPU's registers are the ones that count. fx_core keeps a copy: every
// write of the CPU goes to it at once. What fx_core writes is marked stale and
// copied back one register a clock, also while it runs; a hand-over waits for
// the last one.
`default_nettype none
module vax_join #(
	parameter RX = 27,                      // log2 bytes of memory
	parameter NVAX = 0,                     // cpu.v
	parameter MONITOR = 1                   // cpu.v
) (
	input  wire         clk50, clk100,
	input  wire         rst,                // from clk50; at least 20 of its clocks
	input  wire         en,                 // 0: the microcoded CPU runs everything
	input  wire   [1:0] slow,               // 0: 100 MHz, 1: 83.3, 2: 71.4; changes in reset only
	// clk100: a reference to a device is under way; the microcoded CPU's
	// references are to wait; one does
	input  wire         dev,
	output wire         hold,
	input  wire         held,
	input  wire   [7:0] mem_mb,             // megabytes of memory

	output wire  [31:0] CPU_ADR_O, CPU_DAT_O,
	output wire         CPU_STB_O, CPU_WE_O,
	input  wire  [31:0] CPU_DAT_I,
	input  wire         CPU_ACK_I,
	output wire   [1:0] CPU_SIZE_O,
	output wire         CPU_PMEM_O, CPU_WINT_O, CPU_PROBE_O,
	output wire   [1:0] CPU_MODE_O,
	output wire         CPU_CON_O,
	input  wire         CPU_MMF_I,
	input  wire  [31:0] MMU_VA_I,
	input  wire   [2:0] MMU_PAR_I,
	input  wire         MMU_TNV_I, MMU_PROG_I,
	output wire         IPR_WE_O,
	output wire   [6:0] IPR_ADR_O,
	output wire  [31:0] IPR_DAT_O,
	input  wire  [31:0] ICR_I,              // the interval timer's count, clk50 (NVAX)
	output wire         tto_tx,
	input  wire         tti_rx, halt_req, con_boot, CON_ROM_I,
	output wire         cpu_halted, cpu_mcheck,
	// for the trace, clk50: PC, PSL, halt code
	output wire  [31:0] t_pc, t_psl,
	output wire   [7:0] t_hc,
	input  wire         IO_ERR_I,
	input  wire   [4:0] IO_IPL_I,
	input  wire  [15:0] IO_VEC_I,
	output wire         IO_IACK_O,
	output wire   [4:0] IO_ILVL_O,
	output wire  [15:0] IO_IAVEC_O,

	// the MMU's port for the pipeline
	output wire         x_req, x_wr, x_if,
	output wire   [1:0] x_mode,
	output wire  [31:0] x_va,
	input  wire         x_ack, x_ackif, x_fail,
	input  wire  [25:0] x_pte,

	// the pipeline's memory, with clk100; see fx_core. Physical addresses;
	// a line's stays until im_ack
	output reg          im_req,
	output reg   [25:0] im_pa,
	input  wire         im_ack, im_bad,
	input  wire [127:0] im_d,
	output wire         dm_req,
	output wire  [29:0] dm_pa,
	input  wire         dm_done, dm_fail,
	input  wire         f_we, f_clr,
	input  wire  [26:0] f_qa,
	input  wire  [63:0] f_d,
	output wire         s_valid,
	output wire  [26:0] s_qa,
	output wire  [63:0] s_d,
	output wire   [7:0] s_be,
	input  wire         s_ready,
`ifdef CHECK
	output wire  [31:0] retire_pc,
`endif
	output wire         retire,
	output wire [511:0] regs,
	output wire   [3:0] cc
);
	// clk50's halves, found from a bit that changes with it
	reg         tg, tgq, ph;
	initial begin tg = 1'b0; tgq = 1'b0; ph = 1'b0; end
	always @(posedge clk50) tg <= !tg;
	always @(posedge clk100) begin tgq <= tg; ph <= tg != tgq; end

	wire        j_done, j_mapen, j_gwe, j_halt, j_rei;
	wire [31:0] j_pc, j_psl, j_gwd;
	wire  [3:0] j_gwa;
	wire  [4:0] j_irl;
	reg         q_req, q_rwe, q_fpd;
	reg  [31:0] q_pc, q_rd;
	reg   [4:0] q_ipl;
	reg   [3:0] q_cc, q_ra;

	assign t_pc = j_pc, t_psl = j_psl;
	cpu #(.NVAX(NVAX), .MONITOR(MONITOR)) cpu (
		.clk(clk50), .rst(rst),
		.CPU_ADR_O(CPU_ADR_O), .CPU_DAT_O(CPU_DAT_O), .CPU_STB_O(CPU_STB_O), .CPU_WE_O(CPU_WE_O),
		.CPU_DAT_I(CPU_DAT_I), .CPU_ACK_I(CPU_ACK_I), .CPU_SIZE_O(CPU_SIZE_O), .CPU_PMEM_O(CPU_PMEM_O),
		.CPU_WINT_O(CPU_WINT_O), .CPU_PROBE_O(CPU_PROBE_O), .CPU_MODE_O(CPU_MODE_O), .CPU_CON_O(CPU_CON_O),
		.CPU_MMF_I(CPU_MMF_I), .MMU_VA_I(MMU_VA_I), .MMU_PAR_I(MMU_PAR_I), .MMU_TNV_I(MMU_TNV_I),
		.MMU_PROG_I(MMU_PROG_I), .IPR_WE_O(IPR_WE_O), .IPR_ADR_O(IPR_ADR_O), .IPR_DAT_O(IPR_DAT_O),
		.tto_tx(tto_tx), .tti_rx(tti_rx), .halt_req(halt_req), .con_boot(con_boot), .CON_ROM_I(CON_ROM_I),
		.cpu_halted(cpu_halted), .cpu_mcheck(cpu_mcheck),
		.dbg_istart(), .dbg_halt(), .dbg_intr(), .dbg_oldpc(), .dbg_oldpsl(), .dbg_pc(), .dbg_psl(), .dbg_op(),
		.dbg_haltcode(t_hc),
		.IO_ERR_I(IO_ERR_I), .IO_IPL_I(IO_IPL_I), .IO_VEC_I(IO_VEC_I), .IO_IACK_O(IO_IACK_O), .IO_ILVL_O(IO_ILVL_O), .IO_IAVEC_O(IO_IAVEC_O),
		.JN_EN_I(en), .JN_REQ_I(q_req), .JN_PC_I(q_pc), .JN_IPL_I(q_ipl), .JN_CC_I(q_cc), .JN_FPD_I(q_fpd),
		.JN_RWE_I(q_rwe), .JN_RA_I(q_ra), .JN_RD_I(q_rd),
		.JN_DONE_O(j_done), .JN_PC_O(j_pc), .JN_PSL_O(j_psl), .JN_MAPEN_O(j_mapen),
		.JN_GWE_O(j_gwe), .JN_GWA_O(j_gwa), .JN_GWD_O(j_gwd),
		.JN_IRL_O(j_irl), .JN_HALT_O(j_halt), .JN_REI_O(j_rei));

	// ------------------------------------------------ to the pipeline
	reg         f_rst, irq, h_we, ic_flush, tb_clr;
	reg   [4:0] irl;
	reg   [3:0] h_rd;
	reg  [31:0] h_d, ksp, ssp, isp;
	reg  [31:0] icr;
	// registers the mapping depends on
	wire        ipr_map = IPR_WE_O && (IPR_ADR_O[6:3] == 4'd1 || IPR_ADR_O == 7'h38 || IPR_ADR_O == 7'h39 || IPR_ADR_O == 7'h3a);
	// these have 20 ns: used only with ph
	wire        c_gwe, c_map, c_rei, c_rst, c_irq;
	wire  [3:0] c_gwa;
	wire [31:0] c_gwd;
	wire  [4:0] c_irl;
	mcp_in #(46) hin (.clk(clk100), .ph(ph), .d({j_gwe, j_gwa, j_gwd, ipr_map, j_rei || cpu_halted, rst, j_halt || !en, j_irl}),
		.q({c_gwe, c_gwa, c_gwd, c_map, c_rei, c_rst, c_irq, c_irl}));
	wire [31:0] c_icr;
	mcp_in #(32) iin (.clk(clk100), .ph(ph), .d(NVAX != 0 ? ICR_I : 32'd0), .q(c_icr));
	always @(posedge clk100) if (ph) icr <= c_icr;
	always @(posedge clk50) if (IPR_WE_O)
		case (IPR_ADR_O)
		7'h00: ksp <= IPR_DAT_O;
		7'h02: ssp <= IPR_DAT_O;
		7'h04: isp <= IPR_DAT_O;
		default: ;
		endcase
	always @(posedge clk100) begin
		h_we <= c_gwe && ph && c_gwa != 4'd15;
		// REI: only if code may have been written since; and before the
		// console's deposits run
		ic_flush <= ph && (c_map || c_rei && dirty); tb_clr <= ph && c_map;
		if (ph) begin
			h_rd <= c_gwa; h_d <= c_gwd;
			f_rst <= c_rst;
			irq <= c_irq;
			irl <= c_irl;
		end
	end

	// ---------------------------------------------- from the pipeline
	wire        slow_req, slow_fpd;
	wire  [3:0] slow_cc;
	wire [31:0] slow_pc;
	wire  [4:0] ipl;
	wire [14:0] r_wr;
	reg  [14:0] stale;
	reg   [3:0] sel, seln;
	reg         sel_v;
	integer     i;
	always @* begin
		seln = 4'd0;
		for (i = 14; i >= 0; i = i - 1) if (stale[i]) seln = i[3:0];
	end
	always @(posedge clk100) begin
		for (i = 0; i < 15; i = i + 1)
			if (r_wr[i]) stale[i] <= 1'b1;
			else if (ph && seln == i[3:0]) stale[i] <= 1'b0;
		if (f_rst) stale <= 15'd0;
	end
	always @(posedge clk50) begin
		// in reset every register goes over, so that both have the same
		sel <= rst ? sel + 4'd1 : seln; sel_v <= rst || stale != 15'd0;
		q_rwe <= sel_v && sel != 4'd15; q_ra <= sel; q_rd <= regs[{sel, 5'd0} +: 32];
		q_req <= slow_req && stale == 15'd0 && !j_done && !rst;
		q_pc <= slow_pc; q_ipl <= ipl; q_cc <= slow_cc; q_fpd <= slow_fpd;
	end
	initial sel = 4'd0;

	// ------------------------------------------------ translation
	// The MMU's answer comes with clk50; the pipeline's request, or that for a
	// line, is gone before the MMU looks for the next.
	wire        tm_req, dm_wr;
	wire [31:0] dm_va;
	wire        c_req;                      // a line wanted, at this virtual address
	wire [27:0] c_va;
	reg         xd, xi, xf;                 // answers, for a load or store, for a line
	reg  [25:0] xp;
	wire        c_ack, c_ackif, c_fail;     // 20 ns too
	wire [25:0] c_pte;
	mcp_in #(29) xin (.clk(clk100), .ph(ph), .d({x_ack, x_ackif, x_fail, x_pte}), .q({c_ack, c_ackif, c_fail, c_pte}));
	always @(posedge clk100) begin
		xd <= c_ack && ph && !c_ackif && !f_rst; xi <= c_ack && ph && c_ackif && !f_rst;
		if (ph) begin xf <= c_fail; xp <= c_pte; end
	end

	wire        dirty;
	reg   [1:0] im_lim;
	reg         im_reqq;
	always @(posedge clk100) im_reqq <= im_req;
	code_pages #(.RX(RX)) cpg (.clk(clk100), .rst(f_rst), .mark(im_req && !im_reqq), .m_pa(im_pa),
		.s_we(s_valid && s_ready), .s_qa(s_qa), .o_we(f_clr), .o_qa(f_qa), .flush(ic_flush), .dirty(dirty));

	// a line's address; the last page fetched from is kept
	localparam [1:0] I_IDLE = 0, I_WALK = 1, I_MEM = 2, I_BAD = 3;
	reg   [1:0] ist;
	reg   [1:0] pgl;                        // and the outermost mode that may read it
	reg         pgv, iold;                  // iold: the mapping changed during the walk
	reg  [22:0] pgn;
	reg  [20:0] pgf;
	always @(posedge clk100) begin
		case (ist)
		I_IDLE: if (c_req && !ic_flush) begin
			im_pa <= {j_mapen ? pgf : c_va[25:5], c_va[4:0]};
			im_lim <= j_mapen ? pgl : 2'd3;
			if (!j_mapen || pgv && pgn == c_va[27:5] && j_psl[25:24] <= pgl) begin ist <= I_MEM; im_req <= 1'b1; end
			else begin ist <= I_WALK; iold <= 1'b0; end
		end
		I_WALK: begin
			if (ic_flush) iold <= 1'b1;
			if (xi) begin
				ist <= xf && !iold && !ic_flush ? I_BAD : I_IDLE;
				pgv <= !xf && !iold; pgn <= c_va[27:5]; pgf <= xp[20:0];
				pgl <= {xp[24] || xp[23:21] == 3'd4, xp[23]};
			end
		end
		I_MEM: if (im_ack) begin ist <= I_IDLE; im_req <= 1'b0; end
		I_BAD: ist <= I_IDLE;
		endcase
		if (ic_flush) pgv <= 1'b0;
		if (f_rst) begin ist <= I_IDLE; im_req <= 1'b0; pgv <= 1'b0; end
	end
	assign x_req = tm_req || ist == I_WALK && !xi;
	assign x_if = !tm_req, x_wr = tm_req && dm_wr, x_mode = j_psl[25:24];
	assign x_va = tm_req ? dm_va : {c_va, 4'd0};

	fx_core fast (
		.clk(clk100), .rst(f_rst), .mem_mb({2'd0, mem_mb}), .mapen(j_mapen), .mode(j_psl[25:24]), .pmode(j_psl[23:22]), .psw(j_psl[7:4]),
		.irq(irq), .irl(irl), .slow_ipl(j_psl[20:16]), .ipl(ipl), .is(j_psl[26]), .ksp(ksp), .ssp(ssp), .isp(isp), .icr(icr), .slow(slow), .dev(dev), .slow_hold(hold), .slow_held(held), .tb_clr(tb_clr), .ic_flush(ic_flush),
		.slow_req(slow_req), .slow_fpd(slow_fpd), .slow_cc(slow_cc), .slow_pc(slow_pc), .slow_done(j_done && ph), .slow_npc(j_pc),
		.h_we(h_we), .h_rd(h_rd), .h_d(h_d), .h_ccwe(j_done && ph), .h_cc(j_psl[3:0]),
		.regs(regs), .r_wr(r_wr), .cc(cc),
		.im_req(c_req), .im_va(c_va), .im_ack(im_ack || ist == I_BAD), .im_bad(im_bad || ist == I_BAD), .im_d(im_d), .im_lim(im_lim),
		.tm_req(tm_req), .dm_req(dm_req), .dm_wr(dm_wr), .dm_va(dm_va), .dm_pa(dm_pa),
		.dm_done(dm_done || xd), .dm_fail(dm_fail || xd && xf), .tb_we(xd && !xf), .tb_vpn(dm_va[31:9]), .tb_pte(xp),
		.f_we(f_we), .f_qa(f_qa), .f_d(f_d), .f_clr(f_clr),
		.s_valid(s_valid), .s_qa(s_qa), .s_d(s_d), .s_be(s_be), .s_ready(s_ready),
`ifdef CHECK
		.retire_pc(retire_pc),
`endif
		.retire(retire));
`ifdef CHECK
	// a string that has stored goes on, and a RET that has written SP may not begin again
	reg         sst1;
	always @(posedge clk100) begin
		if (fast.use4 && (fast.t4.k == 10 && fast.t4.wr || fast.t4.op == 8'h04 && fast.t4.role == 5 && fast.t4.rs == 14)) sst1 <= 1'b1;
		if (fast.use4 && fast.t4.last || fast.kill || f_rst) sst1 <= 1'b0;
		if (sst1 && fast.punt4 && !(fast.stg && fast.smv)) $fatal(1, "handed over too late, op %02x", fast.t4.op);
	end
`endif
endmodule
`default_nettype wire
