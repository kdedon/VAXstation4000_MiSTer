// tb_emu.v - emu with the SDRAM and DDRAM models; the bench is the HPS on HPS_BUS.
`default_nettype none
module tb_emu (
	input         clk50, clk100, clk_pix, locked, reset,
	input  [15:0] io_din,
	input         io_strobe, io_uio, io_fpga,
	input         main_net,         // Main answers the network ring
	input         vtnetd,           // vt-netd answers the serial ring
	output  [3:0] md_mode,          // the mode told there
	output [15:0] msr,
	input         used1, osd,       // disk 1 counts as used; the menu is open
	input         cd_go,            // play 1 starts
	output [15:0] cd_out,           // the speaker
	output reg [15:0] acks = 0,     // references the board answered
	output reg  [7:0] msgs = 0,     // requests for message 1; the simulator loses it in hps_io
	output [15:0] io_dout,
	output        io_wait,
	output  [7:0] r, g, b,
	output        hs, vs, de, txd, sdclk,
	output  [7:0] leds,
	output [15:0] mask,                          // of the menu's lines
	output  [7:0] nv_30, nv_y, nv_mo, nv_d, mem_mb,
	output [47:0] niaddr,
	output  [7:0] rom0, opt0, kbd0,              // first byte of each ROM
	output        cpu_rst, net_ok, ring_ok, // ring_ok: it is declared with niaddr
	output reg [7:0] mnt = 0, mnt_ro = 0, nv_mnt = 0 // SCSI IDs mounted, read-only; mounts of the NVRAM
);
	wire [45:0] bus;
	assign bus[45:38] = 8'd0;
	assign bus[35:33] = {io_fpga, io_uio, io_strobe};
	assign bus[31:16] = io_din;
	assign io_dout = bus[15:0], io_wait = bus[37];

	wire        d_busy, d_rdy, d_rd, d_we, d_clk;
	wire  [7:0] d_bc, d_be;
	wire [28:0] d_a;
	wire [63:0] d_q, d_d;
	// the framework's part of the port: it drops commands from the second reset on
	wire        p_busy, p_rdy, p_rd, p_we;
	wire  [7:0] p_bc, p_be;
	wire [28:0] p_a;
	wire [63:0] p_q, p_d;
	reg   [1:0] rs = 2'b11;
	always @(posedge d_clk) rs <= {rs[0], reset};
	f2sdram_safe_terminator #(64, 8) term (.clk(d_clk), .rst_req_sync(rs[1]),
		.waitrequest_master(p_busy), .burstcount_master(p_bc), .address_master(p_a), .readdata_master(p_q), .readdatavalid_master(p_rdy), .read_master(p_rd),
		.writedata_master(p_d), .byteenable_master(p_be), .write_master(p_we),
		.waitrequest_slave(d_busy), .burstcount_slave(d_bc), .address_slave(d_a), .readdata_slave(d_q), .readdatavalid_slave(d_rdy), .read_slave(d_rd),
		.writedata_slave(d_d), .byteenable_slave(d_be), .write_slave(d_we));
	ddr_model #(.AW(22)) ddr (.clk(d_clk), .busy(p_busy), .burstcnt(p_bc), .addr(p_a), .dout(p_q), .dout_ready(p_rdy), .rd(p_rd),
		.din(p_d), .be(p_be), .we(p_we));

	// Main: the address it uses, 1 ms after the first ROM
	wire [63:0] r6 = ddr.mem[22'h080006], r7 = ddr.mem[22'h080007];
	int         mt = 0;
	always @(posedge d_clk) begin
		if (main_net && dut.ran && r7 == 64'h3154_454E_5254_534D && mt != 50000) mt <= mt + 1;
		if (mt == 49999) ddr.mem[22'h080005] <= 64'h8000_CCBB_AA00_4D02;
	end
	int         vt = 0;
	always @(posedge d_clk) begin
		vt <= vt == 49999 ? 0 : vt + 1;
		if (vt == 0) ddr.mem[22'h0A0005] <= vtnetd ? {32'h444E_5456, 24'd0, ddr.mem[22'h0A0000][7:0]} : 64'd0;
	end
	assign md_mode = ddr.mem[22'h0A0026][3:0], msr = dut.machine.board.msr;
	assign niaddr = dut.niaddr, net_ok = dut.net_ok, cpu_rst = dut.machine.rst_cpu;
	assign ring_ok = r7 == 64'h3154_454E_5254_534D && r6 == {niaddr[7:0], niaddr[15:8], niaddr[23:16], niaddr[31:24], niaddr[39:32],
	                 niaddr[47:40], 1'b1, dut.status[22:20], 12'h301};

	always @(posedge cd_go) begin force dut.machine.board.scsi.cdda.on = 1'b1; force dut.machine.board.scsi.cdda.play = 3'd1; end
	always @(negedge cd_go) begin release dut.machine.board.scsi.cdda.on; release dut.machine.board.scsi.cdda.play; end
	assign cd_out = dut.AUDIO_L;

	always @(posedge used1) force dut.machine.board.scsi.used = 4'b0010;
	always @(negedge used1) release dut.machine.board.scsi.used;
	always @(posedge d_clk) if (dut.machine.board.ack) acks <= acks + 16'd1;
	reg         inf_q = 0;
	always @(posedge d_clk) begin
		inf_q <= dut.hps_io.info_req;
		if (dut.hps_io.info_req && !inf_q && dut.hps_io.info == 8'd1) msgs <= msgs + 8'd1;
	end

	reg         nv_mq = 0;
	always @(posedge d_clk) begin
		if (dut.machine.board.scsi.mnt && dut.machine.board.scsi.ph && dut.machine.board.scsi.mk == 3'd4) begin
			mnt[dut.machine.board.scsi.mid] <= 1'b1;
			mnt_ro[dut.machine.board.scsi.mid] <= dut.machine.board.scsi.md[6];
		end
		nv_mq <= dut.nvram.img_mounted;              // hps_io holds it for some clocks
		if (dut.nvram.img_mounted && !nv_mq) nv_mnt <= nv_mnt + 8'd1;
	end

	wire [12:0] a;
	wire  [1:0] ba;
	wire        ncs, nras, ncas, nwe, cke;
	wire [15:0] dq, m_dq;
	int         bad;
	assign dq = dut.sd_dq_oe ? 16'hZZZZ : m_dq;
	sdram_chip #(.CHIPS(2), .COLS(10)) sdram (       // 128 MB
		.clk(clk100), .a(a), .ba(ba), .ncs(ncs), .nras(nras), .ncas(ncas), .nwe(nwe), .oe(dut.sd_dq_oe), .dq_i(dut.sd_dq_o),
		.dq_o(m_dq), .bad(bad));

	emu dut (
		.CLK_50M(clk50), .RESET(reset), .HPS_BUS(bus),
		.VGA_R(r), .VGA_G(g), .VGA_B(b), .VGA_HS(hs), .VGA_VS(vs), .VGA_DE(de),
		.HDMI_WIDTH(12'd1920), .HDMI_HEIGHT(12'd1080), .CLK_AUDIO(1'b0), .SD_MISO(1'b0), .SD_CD(1'b0),
		.DDRAM_CLK(d_clk), .DDRAM_BUSY(d_busy), .DDRAM_BURSTCNT(d_bc), .DDRAM_ADDR(d_a), .DDRAM_DOUT(d_q), .DDRAM_DOUT_READY(d_rdy),
		.DDRAM_RD(d_rd), .DDRAM_DIN(d_d), .DDRAM_BE(d_be), .DDRAM_WE(d_we),
		.SDRAM_CLK(sdclk), .SDRAM_CKE(cke), .SDRAM_A(a), .SDRAM_BA(ba), .SDRAM_DQ(dq), .SDRAM_nCS(ncs), .SDRAM_nCAS(ncas),
		.SDRAM_nRAS(nras), .SDRAM_nWE(nwe),
		.UART_CTS(1'b0), .UART_RXD(1'b1), .UART_TXD(txd), .UART_DSR(1'b0), .USER_IN(7'h7F), .OSD_STATUS(osd));
	assign rom0 = ddr.mem[22'h1A0000][7:0], opt0 = ddr.mem[22'h1B0000][7:0], kbd0 = dut.machine.lk401.kbd.rom[0];
	assign mask = dut.hps_io.status_menumask;
	assign leds = dut.leds, nv_30 = dut.machine.board.rtc.nv_c[30], nv_y = dut.machine.board.rtc.n_y, nv_mo = dut.machine.board.rtc.n_mo, nv_d = dut.machine.board.rtc.n_d, mem_mb = dut.machine.cm.mem_mb;
	always @(posedge clk100) if (bad != 0) begin $display("FAIL SDRAM rules"); $finish; end
endmodule
`default_nettype wire
