// tb_ka49.v - Verilator top: machine_ka49, the DDRAM and SDRAM models.
// Logged here: the LEDs, line 3's output, references nothing answers,
// machine checks and halts, and with iolog the I/O references.
`default_nettype none
module tb_ka49 #(
	parameter BIG = 0           // a module of 128 MB, not 32
) (
	input         clk, clk100, fast_en, rst_mem, rst_sys,
	input         ioctl_download,
	input  [15:0] ioctl_index,
	input         ioctl_wr,
	input  [26:0] ioctl_addr,
	input   [7:0] ioctl_dout,
	output        ioctl_wait,
	input   [1:0] mem_opt,
	input   [1:0] slow,
	input   [3:0] modem,        // line 2's mode
	input         vtnetd,       // vt-netd answers, takes all and keeps its ring full of U
	input         full_test, halt_osd, uart_rxd, con_ser, trace_send,
	input         clk_pix, vid_direct,
	input  [10:0] ps2_key,
	input  [24:0] ps2_mouse,
	output  [7:0] vid_r, vid_g, vid_b,
	output        vid_hs, vid_vs, vid_de,
	input         nv_seed,
	input  [54:0] nv_time,
	input   [7:0] img_mounted,
	input         img_readonly,
	input  [63:0] img_size,
	output [31:0] sd_lba, cd_lba,
	output  [5:0] sd_blk_cnt, cd_blk_cnt,
	output  [7:0] sd_rd, sd_wr,
	input   [7:0] sd_ack,
	input  [13:0] sd_buff_addr,
	input   [7:0] sd_buff_dout,
	output  [7:0] sd_buff_din,
	input         sd_buff_wr,
	output        uart_txd,
	output  [7:0] leds
);
	wire [12:0] sd_a;
	wire  [1:0] sd_ba;
	wire        sd_ncs, sd_nras, sd_ncas, sd_nwe, sd_dq_oe;
	wire [15:0] sd_dq_o, m_dq;
	int         chip_bad;
	wire        s_busy, s_rdy, s_rd, s_we;
	wire  [7:0] s_bc, s_be;
	wire [28:0] s_addr;
	wire [63:0] s_dout, s_din;
	ddr_model #(.AW(22)) ddr (.clk(clk), .busy(s_busy), .burstcnt(s_bc), .addr(s_addr), .dout(s_dout),
		.dout_ready(s_rdy), .rd(s_rd), .din(s_din), .be(s_be), .we(s_we));

	machine_ka49 #(.TRACE(5000000)) sys (
		.clk(clk), .clk100(clk100), .fast_en(fast_en), .rst_mem(rst_mem), .rst_sys(rst_sys),
		.ioctl_download(ioctl_download), .ioctl_index(ioctl_index), .ioctl_wr(ioctl_wr), .ioctl_addr(ioctl_addr),
		.ioctl_dout(ioctl_dout), .ioctl_wait(ioctl_wait),
		.mem_opt(mem_opt), .con_ser(con_ser), .full_test(full_test), .halt_osd(halt_osd), .slow(slow), .tb_off(1'b0), .trace_send(trace_send),
		.niaddr(48'h08002B123456), .net_if(3'd0), .net_ok(1'b1), .main_mac_ok(), .main_mac(), .ps2_key(ps2_key), .ps2_mouse(ps2_mouse), .osd_open(1'b0), .uart_rxd(uart_rxd), .uart_txd(uart_txd), .modem_mode(modem), .vtnetd(),
		.nv_we(1'b0), .nv_addr(6'd0), .nv_din(8'd0), .nv_dout(), .nv_seed(nv_seed), .nv_time(nv_time), .nv_chg(),
		.img_mounted(img_mounted), .img_readonly(img_readonly), .img_size(img_size), .sd_lba(sd_lba), .cd_lba(cd_lba), .sd_blk_cnt(sd_blk_cnt), .cd_blk_cnt(cd_blk_cnt),
		.sd_rd(sd_rd), .sd_wr(sd_wr), .sd_ack(sd_ack), .sd_buff_addr(sd_buff_addr), .sd_buff_dout(sd_buff_dout), .sd_buff_din(sd_buff_din),
		.sd_buff_wr(sd_buff_wr),
		.sd_a(sd_a), .sd_ba(sd_ba), .sd_ncs(sd_ncs), .sd_nras(sd_nras), .sd_ncas(sd_ncas), .sd_nwe(sd_nwe),
		.sd_dqml(), .sd_dqmh(), .sd_dq_o(sd_dq_o), .sd_dq_oe(sd_dq_oe), .sd_dq_i(m_dq),
		.ddr_busy(s_busy), .ddr_burstcnt(s_bc), .ddr_addr(s_addr), .ddr_dout(s_dout), .ddr_dout_ready(s_rdy),
		.ddr_rd(s_rd), .ddr_we(s_we), .ddr_din(s_din), .ddr_be(s_be), .clk_pix(clk_pix), .vid_direct(vid_direct), .vid_hz72(vid_direct), .vid_r(vid_r), .vid_g(vid_g), .vid_b(vid_b),
		.vid_hs(vid_hs), .vid_vs(vid_vs), .vid_de(vid_de), .audio_l(), .audio_r(), .vol_bell(2'd0), .vol_cd(2'd0), .mic(16'd0), .leds(leds), .kbd_leds());

	sdram_chip #(.CHIPS(BIG != 0 ? 2 : 1), .COLS(BIG != 0 ? 10 : 9)) sdram (.clk(clk100), .a(sd_a), .ba(sd_ba), .ncs(sd_ncs), .nras(sd_nras), .ncas(sd_ncas), .nwe(sd_nwe),
		.oe(sd_dq_oe), .dq_i(sd_dq_o), .dq_o(m_dq), .bad(chip_bad));
	always @(posedge clk100) if (chip_bad != 0) begin $display("FAIL SDRAM rules"); $finish; end

	reg [63:0] cyc, last_out, n_fast, n_hand;
	reg  [7:0] leds_q;
	reg  [6:0] pcs_q;
	reg [23:0] tail;
	reg [31:0] prompts;        // ">>>" seen so often
	reg        iolog, hq, haltq;
	initial begin
		cyc = 0; last_out = 0; n_fast = 0; n_hand = 0; leds_q = 0; tail = 0; prompts = 0; iolog = 0; hq = 0; haltq = 0;
	end
	always @(posedge clk100) if (sys.cm.retire) n_fast <= n_fast + 1;
	integer     vt;
	initial vt = 0;
	always @(posedge clk) begin
		vt <= vt == 49999 ? 0 : vt + 1;
		if (vtnetd && ddr.mem[22'h0A0007] == 64'h4C52_4553_5254_534D) begin
			if (vt < 512) ddr.mem[22'h0A0400 + vt[21:0]] <= {8{8'h55}};
			if (vt == 512) begin
				ddr.mem[22'h0A0005] <= {32'h444E_5456, 24'd0, ddr.mem[22'h0A0000][7:0]};
				ddr.mem[22'h0A0021] <= ddr.mem[22'h0A0020];
				ddr.mem[22'h0A0022] <= {32'd0, ddr.mem[22'h0A0023][31:0] + 32'd4096};
				ddr.mem[22'h0A0025] <= 64'hD;
			end
		end
	end
	reg  [15:0] msr_q;
	initial msr_q = 16'h0;
	always @(posedge clk) begin
		msr_q <= sys.board.msr;
		if (sys.board.msr != msr_q) $display("\n[%0d.%03d ms] MSR %04x", cyc / 50000, (cyc / 50) % 1000, sys.board.msr);
	end
	wire [31:0] pc = sys.cm.cpu.j.cpu.curpc;

	wire  [7:0] con_data;
	wire        con_valid;
	vax_uart_rx #(.CLKS(50000000 / 9600)) con_rx (.clk(clk), .rst(1'b0), .rxd(uart_txd || sys.tr_busy), .data(con_data), .valid(con_valid));
	wire  [7:0] tr_data;
	wire        tr_valid;
	vax_uart_rx #(.CLKS(10)) tr_rx (.clk(clk), .rst(1'b0), .rxd(uart_txd || !sys.tr_busy), .data(tr_data), .valid(tr_valid));
	always @(posedge clk) if (tr_valid) begin $write("%c", tr_data); $fflush; end

	always @(posedge clk) begin
		cyc <= cyc + 1;
		hq <= sys.cm.cpu.j.q_req;
		if (sys.cm.cpu.j.q_req && !hq) n_hand <= n_hand + 1;
		haltq <= sys.cm.cpu.j.cpu.dbg_halt;
		if (sys.cm.cpu.j.cpu.dbg_halt && !haltq && !sys.rst_cpu)
			$display("\n[%0d.%03d ms] halt %0d PC %08x", cyc / 50000, (cyc / 50) % 1000, sys.cm.cpu.j.cpu.dbg_haltcode, pc);
		if (sys.board.bad)
			$display("\n[%0d.%03d ms] no answer: %s %08x PC %08x", cyc / 50000, (cyc / 50) % 1000, sys.board.we ? "W" : "R",
			    {2'b00, sys.board.a}, pc);
		pcs_q <= sys.board.regs.pcs;
		if (sys.board.regs.pcs != pcs_q && sys.board.regs.pcs[0])
			$display("\n[%0d.%03d ms] SID patch %0d", cyc / 50000, (cyc / 50) % 1000, sys.board.regs.pcs[6:2]);
		if (iolog && sys.board.ack)
			$display("IO %s %08x %08x %x PC %08x", sys.board.we ? "W" : "R", {2'b00, sys.board.a},
			    sys.board.we ? sys.board.d : sys.board.rq, sys.board.be, pc);
		if (leds != leds_q) begin
			leds_q <= leds; last_out <= cyc;
			$display("\n[%0d.%03d ms] LED %02X", cyc / 50000, (cyc / 50) % 1000, leds);
		end
		if (con_valid) begin
			$write("%c", con_data); $fflush;
			tail <= {tail[15:0], con_data};
			last_out <= cyc;
			if ({tail[15:0], con_data} == ">>>") prompts <= prompts + 1;
		end
	end
endmodule
`default_nettype wire
