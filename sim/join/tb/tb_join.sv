// vax_join on the CPU bench's bus: vcache, mmu, disks and a Unibus test device, with
// the memory in the driver, tb_join.cpp, which both CPUs share.
//
// SYS: with the real memory instead: the second-level cache, the SDRAM controller
// and a model of the module. DMA is that of the disks and of the test device, or
// the driver's (dv).
`default_nettype none

module tb_join #(
	parameter TSCALE = 16,          // the disks' mechanical times / 16
	parameter NVAX = 0,             // cpu.v
	parameter MONITOR = 1,          // cpu.v
	parameter LB = 2, SB = 11       // the cache: log2 quadwords in a line, log2 lines
) (
	input         clk,              // 50 MHz
	input         clk100,
	input         rst,
	input         en,
	input         halt_req,
	output        halted,
	input   [7:0] mem_mb,           // megabytes of memory; without SYS 32
	input   [1:0] slow,             // the model's speed
	input         tb_off,           // the MMU's translation buffer off (taken at reset)
	input  signed [7:0] rgap,       // clocks added between a line's quadwords from the SDRAM, -1: 0-39
	input  signed [7:0] rfirst,     // and before the first
	input         rom_halt,         // halts enter the console ROM (CON_ROM_I)
	// a test interrupt request from the driver: level (<4> set), vector,
	// and the CPU's acknowledge
	input   [4:0] tb_ipl,
	input  [15:0] tb_vec,
	output        tb_iack,
	output  [4:0] tb_lvl,           // the level it takes, the vector it had for it
	output [15:0] tb_avec,
	output        nvax,

	// the disk images, played by the C++ driver as the HPS would
	output [31:0] sd_lba0,
	output [31:0] sd_lba1,
	output  [1:0] sd_rd,
	output  [1:0] sd_wr,
	input   [1:0] sd_ack,
	input   [8:0] sd_buff_addr,
	input   [7:0] sd_buff_dout,
	input         sd_buff_wr,
	output  [7:0] sd_buff_din0,
	output  [7:0] sd_buff_din1,
	input   [1:0] img_mounted,
	input         img_readonly,
	input  [63:0] img_size,

`ifdef SYS
	input  wire         mrst,             // the SDRAM controller's reset
	output wire         mready,
	input  wire         fl_all,           // everything back to the SDRAM
	output wire         fl_ack,
	// what is written, for the driver to follow
	output wire         still,            // no store on its way: not in the pipeline, the cache's ring or to the SDRAM
	output wire         bell, output wire [31:0] bell_d,    // a write of NICR
	output wire         o_we, d_we, o_end, d_end, s_acc,
	output wire  [31:0] o_adr, o_dat, d_adr, d_dat,
	output wire   [3:0] o_sel, d_sel,
	output wire  [31:0] d_rdat,
	output wire  [26:0] s_qa,
	output wire  [63:0] s_d,
	output wire   [7:0] s_be,
	input  wire         dv_en, dv_stb, dv_we,
	input  wire  [31:0] dv_adr, dv_dat,
	input  wire   [3:0] dv_sel,
	output reg   [31:0] n_miss, n_wb, n_dm, n_im, n_dmc, n_imc,
	input  wire         fm_en,
`else
	// memory, by the driver: the microcoded side, with clk
	output        m_stb, m_we,
	output [31:0] m_adr, m_wdat,
	output  [3:0] m_sel,
	input         m_ackq,
	input  [31:0] m_rdq,
	// its cache-hit path: an answer in the strobe's first clock
	input         fm_en,
	output [31:0] fm_adr,
	input  [31:0] fm_rd,
	output        fm_we,
	output  [3:0] fm_sel,
	output [31:0] fm_wd,
	// the fast pipeline's, with clk100
	output wire         im_req,
	output wire  [25:0] im_pa,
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
`endif
	output wire  [31:0] retire_pc,
	output wire         retire,
	output wire [511:0] regs,
	output wire   [3:0] cc
);

`ifdef SYS
	wire         d_ack;
	// the devices' answer comes with an error or without
	wire         iob_ack, iob_err;
	wire  [31:0] iob_rdat;
	wire        iob_stb, iob_we;
	wire [29:0] iob_adr;
	wire [31:0] iob_dat;
	wire  [3:0] iob_sel;
	// vax_io takes 32 MB for memory
	wire        iob_nx = iob_stb && iob_adr[29:25] == 5'd0 && {3'd0, iob_adr[24:20]} >= mem_mb;
	// an NVAX has its interval timer on the board, at 21000060-68
	wire        nt = NVAX != 0 && iob_stb && iob_adr[29:4] == 26'h2100006 && iob_adr[3:2] != 2'd3;
`endif
	assign      nvax = NVAX != 0;
	wire        mcheck;
	wire [31:0] cpu_addr, cpu_wdata, cpu_rdata;
	wire        cpu_write, cpu_stb, cpu_ack;
	wire        cpu_pmem;
	wire  [1:0] cpu_size;
	wire        tto_tx;
	wire        cpu_wint, cpu_probe, cpu_con;
	wire  [1:0] cpu_mode;
	wire        mmu_flt, mmu_tnv, mmu_prog;
	wire [31:0] mmu_va;
	wire  [2:0] mmu_par;
	wire        ipr_we;
	wire  [6:0] ipr_adr;
	wire [31:0] ipr_dat;

	wire        io_err;
	wire  [4:0] io_ipl, pamm_rd;
	wire [31:0] io_mstat2, io_mear;

	wire        x_req, x_wr, x_if, x_ack, x_ackif, x_fail;
	wire  [1:0] x_mode;
	wire [31:0] x_va;
	wire [25:0] x_pte;

`ifndef SYS
	vax_join #(.NVAX(NVAX), .MONITOR(MONITOR)) j (
		.mem_mb     (mem_mb),
		.clk50      (clk),
		.clk100     (clk100),
		.rst        (rst),
		.en         (en),
		.slow       (slow),
		.dev        (1'b0),
		.hold       (),
		.held       (1'b0),
		.CPU_ADR_O  (cpu_addr),
		.CPU_DAT_O  (cpu_wdata),
		.CPU_WE_O   (cpu_write),
		.CPU_STB_O  (cpu_stb),
		.CPU_DAT_I  (cpu_rdata),
		.CPU_ACK_I  (cpu_ack),
		.CPU_SIZE_O (cpu_size),
		.CPU_PMEM_O (cpu_pmem),
		.CPU_WINT_O (cpu_wint),
		.CPU_PROBE_O(cpu_probe),
		.CPU_MODE_O (cpu_mode),
		.CPU_CON_O  (cpu_con),
		.CPU_MMF_I  (mmu_flt),
		.MMU_VA_I   (mmu_va),
		.MMU_PAR_I  (mmu_par),
		.MMU_TNV_I  (mmu_tnv),
		.MMU_PROG_I (mmu_prog),
		.IPR_WE_O   (ipr_we),
		.IPR_ADR_O  (ipr_adr),
		.IPR_DAT_O  (ipr_dat),
		.ICR_I      (32'd0),
		.tto_tx     (tto_tx),
		.tti_rx     (1'b1),
		.halt_req   (halt_req),
		.con_boot   (1'b0),
		.CON_ROM_I  (rom_halt),
		.cpu_halted (halted),
		.cpu_mcheck (mcheck),
		.IO_ERR_I   (io_err),
		.IO_IPL_I   (tb_ipl[4] ? tb_ipl : io_ipl),
		.IO_VEC_I   (tb_vec),
		.IO_IACK_O  (tb_iack),
		.IO_ILVL_O  (tb_lvl),
		.IO_IAVEC_O (tb_avec),
		.x_req(x_req), .x_wr(x_wr), .x_if(x_if), .x_mode(x_mode), .x_va(x_va),
		.x_ack(x_ack), .x_ackif(x_ackif), .x_fail(x_fail), .x_pte(x_pte),
		.im_req(im_req), .im_pa(im_pa), .im_ack(im_ack), .im_bad(im_bad), .im_d(im_d),
		.dm_req(dm_req), .dm_pa(dm_pa), .dm_done(dm_done), .dm_fail(dm_fail),
		.f_we(f_we), .f_clr(f_clr), .f_qa(f_qa), .f_d(f_d),
		.s_valid(s_valid), .s_qa(s_qa), .s_d(s_d), .s_be(s_be), .s_ready(s_ready),
		.retire_pc(retire_pc), .retire(retire), .regs(regs), .cc(cc)
	);

	// FASTMEM: a cache-hit model beside vcache, as the system's CPU port
	// answers: an unmapped memory reference within one longword is
	// acknowledged in the strobe's first clock if its address was on the
	// bus the clock before; anything else takes the chain.
	wire        mapen, vc_stb, vc_ack;
	wire [31:0] vc_rdata;

	wire        mmu_walk, va_write, va_stb, va_ack;
	wire [31:0] va_addr, va_wdata, va_rdata;
	wire  [3:0] va_sel;

	vcache vcache (
		.clk        (clk),
		.rst        (rst),
		.IN_STB_I   (vc_stb),
		.IN_ADR_I   (cpu_addr),
		.IN_DAT_I   (cpu_wdata),
		.IN_WE_I    (cpu_write),
		.IN_DAT_O   (vc_rdata),
		.IN_ACK_O   (vc_ack),
		.in_passthru(cpu_pmem),
		.in_sz      (cpu_size),
		.in_mcheck  (mcheck),
		.in_flt     (mmu_flt),
		.in_walk    (mmu_walk),
		.UT_STB_O   (va_stb),
		.UT_ADR_O   (va_addr),
		.UT_DAT_O   (va_wdata),
		.UT_SEL_O   (va_sel),
		.UT_WE_O    (va_write),
		.UT_DAT_I   (va_rdata),
		.UT_ACK_I   (va_ack)
	);

	wire        bus_write, bus_stb, bus_ack;
	wire [31:0] bus_addr, bus_wdata, bus_rdata;
	wire  [3:0] bus_sel;

	mmu mmu (
		.walk       (mmu_walk),
		.mem_mb     (mem_mb),
		.clk        (clk),
		.rst        (rst),
		.IN_STB_I   (va_stb),
		.IN_WE_I    (va_write),
		.IN_ADR_I   (va_addr),
		.IN_DAT_I   (va_wdata),
		.IN_SEL_I   (va_sel),
		.IN_DAT_O   (va_rdata),
		.IN_ACK_O   (va_ack),
		.cpu_stb    (cpu_stb),
		.in_pmem    (cpu_pmem),
		.in_wint    (cpu_wint),
		.in_probe   (cpu_probe),
		.in_mode    (cpu_mode),
		.in_con     (cpu_con),
		.in_mcheck  (mcheck),
		.tb_off     (tb_off),
		.ipr_we     (ipr_we),
		.ipr_adr    (ipr_adr),
		.ipr_dat    (ipr_dat),
		.flt        (mmu_flt),
		.flt_va     (mmu_va),
		.flt_par    (mmu_par),
		.flt_tnv    (mmu_tnv),
		.progress   (mmu_prog),
		.mapen_o    (mapen),
		.F_VA       (32'd0),
		.f_wr       (1'b0),
		.f_mode     (2'd0),
		.f_fresh    (),
		.f_ok       (),
		.f_pa       (),
		.f_pfnlo    (),
		.x_req      (x_req),
		.x_wr       (x_wr),
		.x_if       (x_if),
		.x_mode     (x_mode),
		.x_va       (x_va),
		.x_ack      (x_ack),
		.x_ackif    (x_ackif),
		.x_fail     (x_fail),
		.x_pte      (x_pte),
		.UT_STB_O   (bus_stb),
		.UT_WE_O    (bus_write),
		.UT_ADR_O   (bus_addr),
		.UT_DAT_O   (bus_wdata),
		.UT_SEL_O   (bus_sel),
		.UT_DAT_I   (bus_rdata),
		.UT_ACK_I   (bus_ack)
	);

`endif

	// ---------------------------------------------- I/O side (vax_io.v)
	wire        mem_stb, mem_we;
	wire [31:0] mem_adr, mem_wdat, mem_rdat;
	wire  [3:0] mem_sel;
	wire        mem_ack;
	// the Unibus (the DW780's) and the test device on it
	wire [17:0] ub_a, dv_a;
	wire  [1:0] ub_c, dv_c;
	wire [15:0] ub_d, ub_rd, dv_d, dv_rd, ub_vec;
	wire        ub_msyn, ub_ssyn, dv_npr, dv_npg, dv_msyn, dv_ssyn;
	wire  [3:0] ub_br, ub_bg;
	wire        ub_intr, ub_init;

	vax_io #(.CLK_HZ(50000000), .MEMMB(32), .TSCALE(TSCALE)) io (
		.clk      (clk),
		.rst      (rst),
`ifdef SYS
		.stb      (iob_stb && !iob_nx && !nt),
		.we       (iob_we),
		.adr      ({2'b00, iob_adr}),
		.wdat     (iob_dat),
		.sel      (iob_sel),
		.rdat     (iob_rdat),
		.ack      (iob_ack),
		.io_err   (iob_err),
`else
		.stb      (bus_stb),
		.we       (bus_write),
		.adr      (bus_addr),
		.wdat     (bus_wdata),
		.sel      (bus_sel),
		.rdat     (bus_rdata),
		.ack      (bus_ack),
		.io_err   (io_err),
`endif
		.ipr_we   (ipr_we),
		.ipr_adr  (ipr_adr),
		.ipr_dat  (ipr_dat),
		.pamm_rd  (pamm_rd),
		.m_stb    (mem_stb),
		.m_we     (mem_we),
		.m_adr    (mem_adr),
		.m_pre    (),
		.m_wdat   (mem_wdat),
		.m_sel    (mem_sel),
		.m_rdat   (mem_rdat),
		.m_ack    (mem_ack),
		.io_mstat2(io_mstat2),
		.io_mear  (io_mear),
		.io_ipl   (io_ipl),
		.sd_lba0  (sd_lba0),
		.sd_lba1  (sd_lba1),
		.sd_rd    (sd_rd),
		.sd_wr    (sd_wr),
		.sd_ack   (sd_ack),
		.sd_buff_addr(sd_buff_addr),
		.sd_buff_dout(sd_buff_dout),
		.sd_buff_wr  (sd_buff_wr),
		.sd_buff_din0(sd_buff_din0),
		.sd_buff_din1(sd_buff_din1),
		.img_mounted (img_mounted),
		.img_readonly(img_readonly),
		.img_size    (img_size),
		.disk_active (),
		.ub_a     (ub_a),
		.ub_c     (ub_c),
		.ub_d     (ub_d),
		.ub_msyn  (ub_msyn),
		.ub_ssyn  (ub_ssyn),
		.ub_rd    (ub_rd),
		.dv_npr   (dv_npr),
		.dv_npg   (dv_npg),
		.dv_a     (dv_a),
		.dv_c     (dv_c),
		.dv_d     (dv_d),
		.dv_msyn  (dv_msyn),
		.dv_ssyn  (dv_ssyn),
		.dv_rd    (dv_rd),
		.ub_br    (ub_br),
		.ub_bg    (ub_bg),
		.ub_intr  (ub_intr),
		.ub_vec   (ub_vec),
		.ub_init  (ub_init)
	);

	// a test device on the DW780's Unibus (cpu_tb/ubdev.v), at 777400
	ubdev ubd (
		.clk     (clk),
		.rst     (rst),
		.ub_a    (ub_a),
		.ub_c    (ub_c),
		.ub_d    (ub_d),
		.ub_msyn (ub_msyn),
		.ub_ssyn (ub_ssyn),
		.ub_rd   (ub_rd),
		.dv_npr  (dv_npr),
		.dv_npg  (dv_npg),
		.dv_a    (dv_a),
		.dv_c    (dv_c),
		.dv_d    (dv_d),
		.dv_msyn (dv_msyn),
		.dv_ssyn (dv_ssyn),
		.dv_rd   (dv_rd),
		.ub_br   (ub_br),
		.ub_bg   (ub_bg),
		.ub_intr (ub_intr),
		.ub_vec  (ub_vec),
		.ub_init (ub_init)
	);

	// ---------------------------------------------------------- memory
`ifdef SYS
	assign       mem_ack = mem_stb && d_ack && !dv_en, mem_rdat = mem_ack ? d_rdat : 32'd0;
	assign       o_adr = m.bus_addr, o_dat = m.bus_wdata, o_sel = m.bus_sel, o_we = m.bus_write, o_end = m.bus_ack;
	assign       s_qa = m.s_qa, s_d = m.s_d, s_be = m.s_be;
	assign       d_adr = dv_en ? dv_adr : mem_adr, d_dat = dv_en ? dv_dat : mem_wdat, d_sel = dv_en ? dv_sel : mem_sel;
	assign       d_we = dv_en ? dv_we : mem_we, d_end = d_ack, s_acc = m.s_valid && m.s_ready;
	cpu_top #(.NVAX(NVAX), .MONITOR(MONITOR), .LB(LB), .SB(SB)) m (.clk50(clk), .clk100(clk100), .rst(rst), .en(en), .fhit(1'b0), .slow(slow), .tb_off(tb_off), .mem_mb(mem_mb),
		.tto_tx(tto_tx), .tti_rx(1'b1), .halt_req(halt_req), .con_boot(1'b0), .con_rom(rom_halt), .halted(halted), .mcheck(mcheck),
		.irq_ipl(tb_ipl[4] ? tb_ipl : nt_irq ? 5'h16 : io_ipl), .irq_vec(!tb_ipl[4] && nt_irq ? 16'h00C0 : tb_vec), .irq_ack(tb_iack), .irq_lvl(tb_lvl), .irq_avec(tb_avec),
		.ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat), .icr(nt_icr),
		.d_stb(dv_en ? dv_stb : mem_stb), .d_we(d_we), .d_adr(d_adr[29:0]), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(), .d_rdat(d_rdat),
		.io_stb(iob_stb), .io_we(iob_we), .io_adr(iob_adr), .io_dat(iob_dat), .io_sel(iob_sel),
		.io_ack(nt ? nt_ack : iob_ack || iob_err || iob_nx), .io_err(!nt && (iob_err || iob_nx)), .io_rdat(nt ? nt_q : iob_rdat),
		.fl_req(fl_all), .fl_all(fl_all), .fl_adr(26'd0), .fl_ack(fl_ack),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_dat(w_dat), .w_free(w_free),
		.x_req(rom_req), .x_a(), .x_v(rom_v), .x_d(64'd0),
		.retire_pc(retire_pc), .retire(retire), .regs(regs), .cc(cc));
	// the NVAX's interval timer
	reg          nt_ack; wire nt_irq; wire [31:0] nt_iccs, nt_nicr, nt_icr;
	wire  [31:0] nt_q = iob_adr[3:2] == 2'd0 ? nt_iccs : iob_adr[3:2] == 2'd1 ? nt_nicr : nt_icr;
	always @(posedge clk) nt_ack <= nt && !nt_ack && !rst;
	ka49_timer nt_timer (.clk(clk), .rst(rst), .we_iccs(nt_ack && iob_we && iob_adr[3:2] == 2'd0), .we_nicr(nt_ack && iob_we && iob_adr[3:2] == 2'd1),
		.dat(iob_dat), .iccs(nt_iccs), .nicr(nt_nicr), .icr(nt_icr), .irq(nt_irq), .iack(tb_iack && tb_lvl == 5'h16));
	// a ROM of zeros
	wire rom_req; reg rom_v; reg [4:0] xn;
	always @(posedge clk100) begin xn <= rom_req ? xn + 5'd1 : 5'd0; rom_v <= rom_req && xn[4:2] == 3'd3 && 32'(xn[1:0]) < 1 << LB; end
	// the SDRAM's answers, later
	wire sr_v; wire [63:0] sr_d; reg [63:0] lq [0:7]; reg [2:0] lw, lr; reg [7:0] lc;
	assign r_v = rgap == 0 && rfirst == 0 ? sr_v : lw != lr && lc == 8'd0, r_d = rgap == 0 && rfirst == 0 ? sr_d : lq[lr];
	always @(posedge clk100) begin
		if (sr_v) begin lq[lw] <= sr_d; lw <= lw + 3'd1; end
		if (lc != 8'd0) lc <= lc - 8'd1;
		if (r_v) begin lr <= lr + 3'd1; lc <= rgap < 0 ? 8'($urandom_range(39)) : rgap == 0 ? 8'd0 : rgap + 8'd3; end
		if (r_go) lc <= rfirst < 0 ? 8'($urandom_range(60)) : rfirst;
		if (mrst) begin lw <= 3'd0; lr <= 3'd0; lc <= 8'd0; end
	end
	wire r_go, r_v, w_go, w_free; wire [26:4] r_an, w_a; wire [LB-1:0] r_q, w_q; wire [63:0] r_d, w_dat;
	wire [12:0] a; wire [1:0] ba; wire ncs, nras, ncas, nwe, oe; wire [15:0] dqo, dqi; int bad;
	reg rsm, rsc; always @(posedge clk100) begin rsm <= mrst; rsc <= rst; end
	sdram_line #(.LB(LB)) sdram (.clk(clk100), .rst(rsm), .clr(rsc), .ready(mready), .late(2'd0), .quick(1'b0), .w_d(w_dat),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(sr_v), .r_d(sr_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_free(w_free),
		.sd_a(a), .sd_ba(ba), .sd_ncs(ncs), .sd_nras(nras), .sd_ncas(ncas), .sd_nwe(nwe), .sd_dq_o(dqo), .sd_dq_oe(oe), .sd_dq_i(dqi));
	sdram_chip #(.CHIPS(2), .COLS(10)) chip (.clk(clk100), .a(a), .ba(ba), .ncs(ncs), .nras(nras), .ncas(ncas), .nwe(nwe), .oe(oe), .dq_i(dqo), .dq_o(dqi), .bad(bad));
	assign       bell = nt && iob_we && iob_adr[3:2] == 2'd1, bell_d = iob_dat;
	// the other CPU starts, and what is not memory is asked for, after all older stores
	wire         st_p = m.j.fast.wn != 5'd0 || m.j.fast.s1_v || m.j.fast.w_sv || m.j.fast.e_sv;
	reg          st_f = 1'b0;
	always @(posedge clk100) if (!st_f && !rst && (m.j.slow_req && st_p || m.l2.io_stb && (st_p || m.l2.hp != m.l2.tp))) begin
		st_f <= 1'b1; $display("FAIL %s before an older store is in the cache", m.j.slow_req && st_p ? "hand-over" : "I/O");
	end
	reg          cbusy; always @* begin cbusy = 1'b0; for (int i = 0; i < 16; i++) cbusy |= chip.sk[i] != 2'd0; end
	assign       still = !st_p && m.j.fast.idle && !m.bus_stb && m.l2.hp == m.l2.tp && m.l2.p_req == 2'd0 &&
	                     m.l2.empty && m.l2.ms == 3'd1 && w_free && !w_go && sdram.wl == 8'd0 && !cbusy;
	always @(posedge clk100) if (bad != 0) begin $display("FAIL SDRAM rules"); $finish; end
	always @(posedge clk100)
		if (rst) begin n_miss <= 0; n_wb <= 0; n_dm <= 0; n_im <= 0; n_dmc <= 0; n_imc <= 0; end
		else begin
			n_miss <= n_miss + 32'(m.l2.start); n_wb <= n_wb + 32'(m.l2.m_wgo);
			n_dm <= n_dm + 32'(m.dm_done); n_im <= n_im + 32'(m.im_ack); n_dmc <= n_dmc + 32'(m.dm_req); n_imc <= n_imc + 32'(m.im_req);
		end
`else
	assign m_stb = mem_stb, m_we = mem_we, m_adr = mem_adr, m_wdat = mem_wdat, m_sel = mem_sel;
	assign mem_ack = mem_stb && m_ackq;
	assign mem_rdat = mem_ack ? m_rdq : 32'd0;

	wire  [1:0] f_sz   = cpu_size[1] ? 2'd2 : cpu_size;
	wire  [7:0] f_mask = (f_sz == 2'd0 ? 8'b0000_0001 :
	                      f_sz == 2'd1 ? 8'b0000_0011 : 8'b0000_1111) << cpu_addr[1:0];
	wire        f_elig = fm_en && (cpu_pmem || !(|f_mask[7:4])) && !cpu_probe && !cpu_con &&
	                     (!mapen || cpu_pmem) && cpu_addr[29:25] == 5'd0;
	reg         f_fwd;
	reg  [31:0] f_aq;
	always @(posedge clk) begin
		f_aq <= cpu_addr;
		if (rst || !cpu_stb)
			f_fwd <= 1'b0;
		else if (!f_elig)
			f_fwd <= 1'b1;
	end
	wire        f_ack = cpu_stb && !f_fwd && f_elig && f_aq == cpu_addr;
	assign vc_stb = cpu_stb && (f_fwd || !f_elig);
	wire  [3:0] f_sel = cpu_pmem ? 4'b1111 : f_mask[3:0];
	wire [31:0] f_wd  = cpu_pmem ? cpu_wdata : (cpu_wdata << {cpu_addr[1:0], 3'b000});
	wire [31:0] f_rw  = fm_rd;
	assign fm_adr = cpu_addr, fm_we = f_ack && cpu_write, fm_sel = f_sel, fm_wd = f_wd;
	wire [31:0] f_rd  = cpu_pmem ? f_rw : (f_rw >> {cpu_addr[1:0], 3'b000});
	assign cpu_ack   = vc_ack | f_ack;
	assign cpu_rdata = vc_rdata | (f_ack ? f_rd : 32'd0);

`endif
endmodule

`default_nettype wire
