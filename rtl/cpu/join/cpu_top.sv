// Both CPUs, the MMU and the second-level cache. The I/O bus (all that is not
// memory) and DMA work with clk50, the SDRAM controller and the ROM's port with
// clk100.
`default_nettype none
module cpu_top #(
	parameter RX    = 27,                   // log2 bytes of memory, the most
	parameter LB    = 2,                    // the cache: log2 quadwords in a line
	parameter SB    = 11,                   // log2 lines
	parameter ROM512 = 1,                   // 0: 20080000 up is I/O (l2_cache)
	parameter NVAX = 0,                     // cpu.v
	parameter MONITOR = 1                   // cpu.v
) (
	input  wire         clk50, clk100,      // edges aligned
	input  wire         rst,                // from clk50; at least 20 of its clocks
	input  wire         en,                 // 0: the microcoded CPU runs everything
	// clk50, changed by an I/O reference: the microcoded CPU runs everything and
	// has its memory on the I/O bus
	input  wire         fhit,
	input  wire   [1:0] slow,               // 0: 100 MHz, 1: 83.3, 2: 71.4; changes in reset only
	input  wire         tb_off,             // no translation buffer (diagnostic)
	input  wire   [7:0] mem_mb,             // megabytes of RAM

	output wire         tto_tx,
	input  wire         tti_rx, halt_req, con_boot, con_rom,
	output wire         halted, mcheck,
	// for the trace, clk50: PC, PSL, halt code, a reference of the microcoded CPU
	output wire  [31:0] t_pc, t_psl,
	output wire   [7:0] t_hc,
	output wire         t_stb,
	input  wire   [4:0] irq_ipl,
	input  wire  [15:0] irq_vec,
	output wire         irq_ack,
	output wire   [4:0] irq_lvl,            // the level being taken
	output wire  [15:0] irq_avec,           // with irq_ack: the vector taken (NVAX)
	output wire         ipr_we,
	output wire   [6:0] ipr_adr,
	output wire  [31:0] ipr_dat,
	input  wire  [31:0] icr,                // the interval timer's count (NVAX)

	// what is not memory; strobe held until ack
	output wire         io_stb, io_we,
	output wire  [29:0] io_adr,
	output wire  [31:0] io_dat,
	output wire   [3:0] io_sel,
	input  wire         io_ack, io_err,     // err with ack: machine check
	input  wire  [31:0] io_rdat,
	// DMA, the same protocol
	input  wire         d_stb, d_we,
	input  wire  [29:0] d_adr,
	input  wire  [31:0] d_dat,
	input  wire   [3:0] d_sel,
	output wire         d_ack, d_err,
	output wire  [31:0] d_rdat,
	// write back and forget one line, or all
	input  wire         fl_req, fl_all,
	input  wire  [29:4] fl_adr,
	output wire         fl_ack,

	// SDRAM controller, sdram_line
	output wire         r_go,
	output wire  [26:4] r_an,
	output wire [LB-1:0] r_q,
	input  wire         r_v,
	input  wire  [63:0] r_d,
	output wire         w_go,
	output wire  [26:4] w_a,
	input  wire [LB-1:0] w_q,
	output wire  [63:0] w_dat,
	input  wire         w_free,
	// lines of the ROM; see l2_cache
	output wire         x_req,
	output wire  [19:3] x_a,
	input  wire         x_v,
	input  wire  [63:0] x_d,

`ifdef CHECK
	output wire  [31:0] retire_pc,
	output wire [511:0] regs,
	output wire   [3:0] cc,
`endif
	output wire         retire
);
`ifndef CHECK
	wire [511:0] regs;
	wire   [3:0] cc;
`endif
	// high in the second half of clk50
	reg         tg, tgq, ph;
	initial begin tg = 1'b0; tgq = 1'b0; ph = 1'b0; end
	always @(posedge clk50) tg <= !tg;
	always @(posedge clk100) begin tgq <= tg; ph <= tg != tgq; end
	reg         rst1;
	always @(posedge clk100) rst1 <= rst;

	wire [31:0] cpu_addr, cpu_wdata, cpu_rdata;
	wire        cpu_write, cpu_stb, cpu_ack, cpu_pmem, cpu_wint, cpu_probe, cpu_con;
	wire  [1:0] cpu_size, cpu_mode;
	wire        mmu_flt, mmu_tnv, mmu_prog, mmu_walk;
	wire [31:0] mmu_va;
	wire  [2:0] mmu_par;
	wire        t_req, t_wr, t_if, t_ack, t_ackif, t_fail;
	wire  [1:0] t_mode;
	wire [31:0] t_va;
	wire [25:0] t_pte;
	wire        im_req, im_ack, im_bad, dm_req, dm_done, dm_fail, f_we, f_clr, s_valid, s_ready;
	wire [25:0] im_pa;
	wire [127:0] im_d;
	wire [29:0] dm_pa;
	wire [26:0] f_qa, s_qa;
	wire [63:0] f_d, s_d;
	wire  [7:0] s_be;
	wire        bus_write, bus_stb;
	wire [31:0] bus_addr, bus_wdata, bus_rdata, o_rdat;
	wire  [3:0] bus_sel;
	wire        o_ack, o_err, c_ack, c_err;
	assign      t_stb = bus_stb;
	wire        bus_ack = bus_stb && c_ack && !c_err;
	wire        bus_err = bus_stb && c_ack && c_err;

	wire        hold, held;
	vax_join #(.RX(RX), .NVAX(NVAX), .MONITOR(MONITOR)) j (
		.clk50(clk50), .clk100(clk100), .rst(rst), .en(en && !fhit), .slow(slow), .dev(io_stb), .hold(hold), .held(held), .mem_mb(mem_mb),
		.CPU_ADR_O(cpu_addr), .CPU_DAT_O(cpu_wdata), .CPU_WE_O(cpu_write), .CPU_STB_O(cpu_stb),
		.CPU_DAT_I(cpu_rdata), .CPU_ACK_I(cpu_ack), .CPU_SIZE_O(cpu_size), .CPU_PMEM_O(cpu_pmem),
		.CPU_WINT_O(cpu_wint), .CPU_PROBE_O(cpu_probe), .CPU_MODE_O(cpu_mode), .CPU_CON_O(cpu_con),
		.CPU_MMF_I(mmu_flt), .MMU_VA_I(mmu_va), .MMU_PAR_I(mmu_par), .MMU_TNV_I(mmu_tnv), .MMU_PROG_I(mmu_prog),
		.IPR_WE_O(ipr_we), .IPR_ADR_O(ipr_adr), .IPR_DAT_O(ipr_dat), .ICR_I(icr),
		.tto_tx(tto_tx), .tti_rx(tti_rx), .halt_req(halt_req), .con_boot(con_boot), .CON_ROM_I(con_rom),
		.cpu_halted(halted), .cpu_mcheck(mcheck), .t_pc(t_pc), .t_psl(t_psl), .t_hc(t_hc),
		.IO_ERR_I(bus_err), .IO_IPL_I(irq_ipl), .IO_VEC_I(irq_vec), .IO_IACK_O(irq_ack), .IO_ILVL_O(irq_lvl), .IO_IAVEC_O(irq_avec),
		.x_req(t_req), .x_wr(t_wr), .x_if(t_if), .x_mode(t_mode), .x_va(t_va),
		.x_ack(t_ack), .x_ackif(t_ackif), .x_fail(t_fail), .x_pte(t_pte),
		.im_req(im_req), .im_pa(im_pa), .im_ack(im_ack), .im_bad(im_bad), .im_d(im_d),
		.dm_req(dm_req), .dm_pa(dm_pa), .dm_done(dm_done), .dm_fail(dm_fail),
		.f_we(f_we), .f_clr(f_clr), .f_qa(f_qa), .f_d(f_d),
		.s_valid(s_valid), .s_qa(s_qa), .s_d(s_d), .s_be(s_be), .s_ready(s_ready),
`ifdef CHECK
		.retire_pc(retire_pc),
`endif
		.retire(retire), .regs(regs), .cc(cc));

	wire        va_write, va_stb, va_ack;
	wire [31:0] va_addr, va_wdata, va_rdata;
	wire  [3:0] va_sel;
	vcache vcache (
		.clk(clk50), .rst(rst),
		.IN_STB_I(cpu_stb), .IN_ADR_I(cpu_addr), .IN_DAT_I(cpu_wdata), .IN_WE_I(cpu_write),
		.IN_DAT_O(cpu_rdata), .IN_ACK_O(cpu_ack), .in_passthru(cpu_pmem), .in_sz(cpu_size),
		.in_mcheck(mcheck), .in_flt(mmu_flt), .in_walk(mmu_walk),
		.UT_STB_O(va_stb), .UT_ADR_O(va_addr), .UT_DAT_O(va_wdata), .UT_SEL_O(va_sel), .UT_WE_O(va_write),
		.UT_DAT_I(va_rdata), .UT_ACK_I(va_ack));

	mmu mmu (
		.clk(clk50), .rst(rst), .mem_mb(mem_mb),
		.IN_STB_I(va_stb), .IN_WE_I(va_write), .IN_ADR_I(va_addr), .IN_DAT_I(va_wdata), .IN_SEL_I(va_sel),
		.IN_DAT_O(va_rdata), .IN_ACK_O(va_ack),
		.cpu_stb(cpu_stb), .in_pmem(cpu_pmem), .in_wint(cpu_wint), .in_probe(cpu_probe), .in_mode(cpu_mode),
		.in_con(cpu_con), .in_mcheck(mcheck), .tb_off(tb_off),
		.ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat),
		.flt(mmu_flt), .flt_va(mmu_va), .flt_par(mmu_par), .flt_tnv(mmu_tnv), .progress(mmu_prog), .walk(mmu_walk), .mapen_o(),
		.F_VA(32'd0), .f_wr(1'b0), .f_mode(2'd0), .f_fresh(), .f_ok(), .f_pa(), .f_pfnlo(),
		.x_req(t_req), .x_wr(t_wr), .x_if(t_if), .x_mode(t_mode), .x_va(t_va),
		.x_ack(t_ack), .x_ackif(t_ackif), .x_fail(t_fail), .x_pte(t_pte),
		.UT_STB_O(bus_stb), .UT_WE_O(bus_write), .UT_ADR_O(bus_addr), .UT_DAT_O(bus_wdata), .UT_SEL_O(bus_sel),
		.UT_DAT_I(bus_rdata), .UT_ACK_I(bus_ack));

	// the cache's answers have 20 ns: error and data may come a clock of
	// clk100 before the acknowledge
	mcp_out #(34) oout (.clk(clk100), .ph(ph), .d({o_ack, o_err, o_rdat}), .q({c_ack, c_err, bus_rdata}));
	// the ROM's lines have addresses above the memory's
	l2_cache #(.LB(LB), .SB(SB), .AB(RX - 2), .ROMMB(1 << (RX - 20)), .XROM(1), .ROM512(ROM512)) l2 (.clk(clk100), .ph(ph), .rst(rst1), .mem_mb(mem_mb),
		.s_valid(s_valid), .s_qa(s_qa), .s_d(s_d), .s_be(s_be), .s_ready(s_ready), .s_err(),
		.dm_req(dm_req), .dm_pa(dm_pa), .dm_done(dm_done), .dm_fail(dm_fail),
		.f_we(f_we), .f_clr(f_clr), .f_qa(f_qa), .f_d(f_d),
		.im_req(im_req), .im_pa(im_pa), .im_ack(im_ack), .im_bad(im_bad), .im_d(im_d),
		.o_stb(bus_stb), .o_we(bus_write), .o_lock(1'b0), .o_adr(bus_addr[29:0]), .o_dat(bus_wdata), .o_sel(bus_sel),
		.o_ack(o_ack), .o_err(o_err), .o_rdat(o_rdat), .o_unlk(1'b0), .o_hold(hold), .o_held(held), .o_io(fhit),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat),
		.io_stb(io_stb), .io_we(io_we), .io_adr(io_adr), .io_dat(io_dat), .io_sel(io_sel),
		.io_ack(io_ack), .io_err(io_err), .io_rdat(io_rdat),
		.fl_req(fl_req), .fl_all(fl_all), .fl_adr(fl_adr), .fl_ack(fl_ack),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_dat(w_dat), .w_free(w_free),
		.x_req(x_req), .x_a(x_a), .x_v(x_v), .x_d(x_d));
endmodule
`default_nettype wire
