// The CPU side of the machine: both CPUs with their caches and the SDRAM
// controller.
// A board connects to the I/O bus, the DMA port and the interrupts, all with
// clk50; its memory map is its own, except RAM from 0 and the ROM at
// 20040000, which is read through the x port.
`default_nettype none
module cpu_mem #(
	parameter RX     = 27,                  // log2 bytes of memory, the most
	parameter LB     = 2, SB = 11,          // the cache: log2 quadwords in a line, log2 lines
	parameter NVAX   = 0,                   // cpu.v; the microcode must match
	parameter ROM512 = 1                    // 0: the CPU's ROM is 256 KB, 20080000 up is I/O
) (
	input  wire        clk50, clk100,       // edges aligned
	input  wire        rst_mem,             // SDRAM controller, at power-up only
	input  wire        rst_cpu,
	output wire        mem_ready,

	input  wire        en,                  // 0: the microcoded CPU runs everything
	input  wire        fhit,                // the second-level cache is being tested; see cpu_top
	input  wire  [1:0] slow,               // 0: 100 MHz, 1: 83.3, 2: 71.4; changes in reset only
	input  wire        tb_off,
	input  wire        halt_req,            // one clock
	output wire        halted, retire,
	// for the trace, clk50: PC, PSL, halt code, machine check, a reference of the microcoded CPU
	output wire [31:0] t_pc, t_psl,
	output wire  [7:0] t_hc,
	output wire        t_mck, t_stb,

	// lines of the ROM, clk100; see l2_cache
	output wire        x_req,
	output wire [19:3] x_a,
	input  wire        x_v,
	input  wire [63:0] x_d,

	// the board
	input  wire  [7:0] mem_mb,
	output wire        io_stb, io_we,
	output wire [29:0] io_adr,
	output wire [31:0] io_dat,
	output wire  [3:0] io_sel,
	input  wire        io_ack, io_err,
	input  wire [31:0] io_rdat,
	input  wire        d_stb, d_we,
	input  wire [29:0] d_adr,
	input  wire [31:0] d_dat,
	input  wire  [3:0] d_sel,
	output wire        d_ack, d_err,
	output wire [31:0] d_rdat,
	input  wire  [4:0] irq_ipl,
	input  wire [15:0] irq_vec,
	output wire        irq_ack,
	output wire  [4:0] irq_lvl,             // the level being taken
	output wire [15:0] irq_avec,            // with irq_ack: the vector taken (NVAX)
	output wire        ipr_we,              // writes to the CPU's processor registers
	output wire  [6:0] ipr_adr,
	output wire [31:0] ipr_dat,
	input  wire [31:0] icr,                // the interval timer's count (NVAX)

	output wire [12:0] sd_a,
	output wire  [1:0] sd_ba,
	output wire        sd_ncs, sd_nras, sd_ncas, sd_nwe, sd_dqml, sd_dqmh,
	output wire [15:0] sd_dq_o,
	output wire        sd_dq_oe,
	input  wire [15:0] sd_dq_i
);
	wire        r_go, r_v, w_go, w_free;
	wire [26:4] r_an, w_a;
	wire [LB-1:0] r_q, w_q;
	wire [63:0] r_d, w_dat;

	cpu_top #(.RX(RX), .LB(LB), .SB(SB), .ROM512(ROM512), .NVAX(NVAX), .MONITOR(0)) cpu (
		.clk50(clk50), .clk100(clk100), .rst(rst_cpu), .en(en), .fhit(fhit), .slow(slow), .tb_off(tb_off), .mem_mb(mem_mb),
		.tto_tx(), .tti_rx(1'b1), .halt_req(halt_req), .con_boot(1'b0), .con_rom(1'b1),
		.halted(halted), .mcheck(t_mck), .t_pc(t_pc), .t_psl(t_psl), .t_hc(t_hc), .t_stb(t_stb), .irq_ipl(irq_ipl), .irq_vec(irq_vec), .irq_ack(irq_ack), .irq_lvl(irq_lvl), .irq_avec(irq_avec),
		.ipr_we(ipr_we), .ipr_adr(ipr_adr), .ipr_dat(ipr_dat), .icr(icr),
		.io_stb(io_stb), .io_we(io_we), .io_adr(io_adr), .io_dat(io_dat), .io_sel(io_sel),
		.io_ack(io_ack), .io_err(io_err), .io_rdat(io_rdat),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat),
		.fl_req(1'b0), .fl_all(1'b0), .fl_adr(26'd0), .fl_ack(),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_dat(w_dat), .w_free(w_free),
		.x_req(x_req), .x_a(x_a), .x_v(x_v), .x_d(x_d),
`ifdef CHECK
		.retire_pc(), .regs(), .cc(),
`endif
		.retire(retire));

	// clk50's resets for clk100
	reg         rsm, rsc, rdy;
	wire        ready;
	initial begin rsm = 1'b1; rsc = 1'b1; rdy = 1'b0; end
	always @(posedge clk100) begin rsm <= rst_mem; rsc <= rst_cpu; end
	always @(posedge clk50) rdy <= ready;
	assign mem_ready = rdy;
	sdram_line #(.LB(LB)) sdram (
		.clk(clk100), .rst(rsm), .clr(rsc), .ready(ready), .late(2'd0), .quick(1'b0),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_d(w_dat), .w_free(w_free),
		.sd_a(sd_a), .sd_ba(sd_ba), .sd_ncs(sd_ncs), .sd_nras(sd_nras), .sd_ncas(sd_ncas), .sd_nwe(sd_nwe),
		.sd_dq_o(sd_dq_o), .sd_dq_oe(sd_dq_oe), .sd_dq_i(sd_dq_i));
	assign sd_dqml = 1'b0, sd_dqmh = 1'b0;
endmodule
`default_nettype wire
