// The whole way of a byte: hps_io, DDR3's arbiter with the picture and another
// master, SCSI, the DMA arbiter with a second master,
// the second-level cache with a CPU at its other ports, SDRAM controller, chip.
`default_nettype none
module full_tb (
	input  wire        clk, clk50, ph, rst, mrst,     // ph: last clk of each clk50
	output wire        ready,
	// SCSI registers, clk50
	input  wire        go_chip, go_adr, go_map, we,
	input  wire [14:2] a,
	input  wire  [3:0] be,
	input  wire [31:0] d,
	output wire        ack, irq, map_err,
	input  wire        rq_clr, output wire rq1,       // INT_REQ bit 1
	output wire [31:0] rdat,
	// Main
	input  wire        io_strobe, io_enable,
	input  wire [15:0] io_din,
	output wire [15:0] io_dout,
	input  wire        guard,
	output reg         again = 0,                     // a block that DMA may be reading is written again
	output wire        s_act,                         // SCSI's request to the image under way
	// DDR3 (clk50), the picture's reads and another master's words
	input  wire        q_busy, q_rdy, input wire [63:0] q_dout,
	output wire        q_rd, q_we, output wire [28:0] q_adr, output wire [7:0] q_bc, q_be, output wire [63:0] q_din,
	input  wire        v_rd, input wire [28:0] v_adr, output wire v_busy, v_rdy,
	input  wire        x_rd, x_we, input wire [28:0] x_adr, input wire [63:0] x_din, output wire x_busy, x_rdy,
	output wire        k_rd, k_we, k_busy,            // SCSI's
	output wire        held, asks, dasks,             // asks: a request stands; dasks: another lane's than the CD's
	output wire        a_smp, output wire [2:0] a_play, output wire [31:0] a_d,   // CD audio, a sample played
	// the NVRAM's slot
	input  wire        nv_rd, nv_wr,
	output wire  [7:0] sd_ack,
	// another device's DMA
	input  wire        e_stb, e_we,
	input  wire [29:0] e_adr,
	input  wire [31:0] e_dat,
	input  wire  [3:0] e_sel,
	output wire        e_ack, m_err,
	output wire [31:0] m_rdat,
	// CPU
	input  wire        s_valid, input wire [26:0] s_qa, input wire [63:0] s_d, input wire [7:0] s_be, output wire s_ready, s_err,
	input  wire        dm_req, input wire [29:0] dm_pa, output wire dm_done, dm_fail, f_we, f_clr, output wire [26:0] f_qa, output wire [63:0] f_d,
	input  wire        im_req, input wire [29:4] im_pa, output wire im_ack, im_bad, output wire [127:0] im_d,
	input  wire        o_stb, o_we, input wire [29:0] o_adr, input wire [31:0] o_dat, input wire [3:0] o_sel, output wire o_ack, o_err, output wire [31:0] o_rdat,
	input  wire        fl_req, output wire fl_ack,
	output wire        s_run, s_step,                 // SCSI's DMA at work, a byte
	output wire        busy,                          // the SDRAM still has a line to write
	output reg  [31:0] bad
);
	localparam CS = "TEST;;";
	wire [45:0] bus;
	assign bus[45:38] = 8'd0, bus[35:33] = {1'b0, io_enable, io_strobe}, bus[31:16] = io_din, io_dout = bus[15:0];
	wire  [7:0] img_mounted, sd_rd, sd_wr, sdo, sdi;
	wire        img_readonly, sbw, wbw;
	wire [15:0] wdo, wdi;
	wire [12:0] wba;
	wire [63:0] img_size;
	wire [31:0] lba, cd_lba;
	wire  [5:0] cnt, cd_cnt;
	wire [13:0] sba;
	wire        nc_rd, nc_wr;
	assign      s_run = scsi.s_on && !scsi.s_pad, s_step = scsi.s_wr || scsi.s_rd;
	assign      asks = |{sd_rd[7], sd_rd[5:0], sd_wr[7], sd_wr[5:0]};
	assign      dasks = |{sd_rd[7], sd_rd[5], sd_rd[3:0], sd_wr[7], sd_wr[5], sd_wr[3:0]};
	assign      a_smp = scsi.cdda.tick && scsi.cdda.smp_v, a_play = scsi.cdda.play, a_d = scsi.cdda.smp;
	hps_io #(.CONF_STR(CS), .WIDE(1), .VDNUM(8), .CONF_STR_BRAM(1)) hps_io (.clk_sys(clk50), .HPS_BUS(bus),
		.img_mounted(img_mounted), .img_readonly(img_readonly), .img_size(img_size),
		.sd_lba('{lba, lba, lba, lba, cd_lba, lba, lba, 32'd5}), .sd_blk_cnt('{cnt, cnt, cnt, cnt, cd_cnt, cnt, cnt, 6'd0}),
		.sd_rd({nv_rd, sd_rd[7], sd_rd[5:0]}), .sd_wr({nv_wr, sd_wr[7], sd_wr[5:0]}), .sd_ack(sd_ack), .sd_buff_addr(wba), .sd_buff_dout(wdo),
		.sd_buff_din('{wdi, wdi, wdi, wdi, wdi, wdi, wdi, wdi}), .sd_buff_wr(wbw));
	hps_bytes hps_bytes (.clk(clk50), .w_wr(1'b0), .w_addr(27'd0), .w_data(16'd0), .w_wait(), .sd_ack(sd_ack), .sdw_addr(wba), .sdw_dout(wdo), .sdw_wr(wbw),
		.sdw_din(wdi), .b_wr(), .b_addr(), .b_data(), .b_wait(1'b0), .sd_addr(sba), .sd_dout(sdo), .sd_wr(sbw), .sd_din({8'hA5, {7{sdi}}}));

	wire [18:0] dk_addr;
	wire  [7:0] dk_bc;
	wire [63:0] dk_din;
	wire        dk_rdy, nc_b, nc_r;
	assign      s_act = scsi.rs != 3'd0;
	reg   [3:0] seen = 0;
	always @(posedge clk50) begin
		if (scsi.o_sd) seen <= 4'd0;
		else if (scsi.s_ack && !scsi.s_dir && sba[12:9] > seen) seen <= sba[12:9];
		again <= scsi.sget && scsi.bwe && {1'b0, scsi.sa[11:9]} < seen;
	end
	vxt_ddr_arb darb (.clk(clk50), .reset(mrst), .m_rd({1'b0, x_rd, k_rd, v_rd}), .m_we({1'b0, x_we, k_we, 1'b0}),
		.m_addr({29'd0, x_adr, 29'h0620_0000 + {10'd0, dk_addr}, v_adr}), .m_burstcnt({8'd1, 8'd1, dk_bc, 8'd80}), .m_din({64'd0, x_din, dk_din, 64'd0}), .m_be({4{8'hFF}}),
		.m_busy({nc_b, x_busy, k_busy, v_busy}), .m_dout_ready({nc_r, x_rdy, dk_rdy, v_rdy}), .m_dout(), .ddr_busy(q_busy), .ddr_burstcnt(q_bc), .ddr_addr(q_adr),
		.ddr_dout(q_dout), .ddr_dout_ready(q_rdy), .ddr_rd(q_rd), .ddr_din(q_din), .ddr_be(q_be), .ddr_we(q_we));

	wire        c_stb, c_we, c_ack, m_stb, m_we, d_stb, d_we, d_ack, d_err;
	wire [29:0] m_adr, d_adr;
	wire [31:0] m_dat, d_dat, d_rdat;
	wire  [3:0] m_sel, d_sel;
	wire        irq_gone;
	wire  [7:0] req;
	assign      rq1 = req[1];
	ka49_intr intr (.clk(clk50), .rst(rst), .we_msk(1'b0), .we_clr(rq_clr), .dat(8'd2), .msk(), .req(req), .dev({6'd0, irq, 1'b0}), .dz_rx(1'b0), .dz_tx(1'b0),
		.sc_gone(irq_gone), .harderr(1'b0), .timer(1'b0), .sgec(1'b0), .sgec_vec(16'd0), .ipl(), .vec(), .lvl(5'd0), .ack(1'b0), .avec(16'd0),
		.harderr_ack(), .timer_ack(), .sgec_ack());
	ka49_scsi #(.CD_HZ(1562500)) scsi (.clk(clk50), .rst(rst), .rst_pwr(mrst), .dk_rd(k_rd), .dk_we(k_we), .dk_addr(dk_addr), .dk_burst(dk_bc), .dk_din(dk_din),
		.dk_busy(k_busy), .dk_dout(q_dout), .dk_dout_ready(dk_rdy), .iorst(1'b0), .go_chip(go_chip), .go_adr(go_adr), .go_map(go_map), .we(we), .a(a), .be(be), .d(d),
		.ack(ack), .rdat(rdat), .irq(irq), .irq_gone(irq_gone), .map_err(map_err), .d_stb(m_stb), .d_we(m_we), .d_adr(m_adr), .d_dat(m_dat), .d_sel(m_sel),
		.d_ack(c_ack), .d_err(m_err), .d_rdat(m_rdat), .img_mounted({img_mounted[6], 1'b0, img_mounted[5:0]}), .img_readonly(img_readonly), .img_size(img_size),
		.sd_lba(lba), .cd_lba(cd_lba), .sd_blk_cnt(cnt), .cd_blk_cnt(cd_cnt), .sd_rd({sd_rd[7], nc_rd, sd_rd[5:0]}), .sd_wr({sd_wr[7], nc_wr, sd_wr[5:0]}), .sd_ack({sd_ack[6], 1'b0, sd_ack[5:0]}), .guard(guard), .disk_held(held),
		.sd_buff_addr(sba), .sd_buff_dout(sdo), .sd_buff_din(sdi), .sd_buff_wr(sbw),
		.cd_l(), .cd_r());
	ka49_dma #(.N(2)) arb (.clk(clk50), .rst(rst), .m_stb({e_stb, m_stb}), .m_we({e_we, m_we}), .m_adr({e_adr, m_adr}), .m_dat({e_dat, m_dat}), .m_sel({e_sel, m_sel}),
		.m_ack({e_ack, c_ack}), .m_err(m_err), .m_rdat(m_rdat), .d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel),
		.d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat));

	wire        r_go, r_v, w_go, w_free;
	wire [26:4] r_an, w_a;
	wire  [1:0] r_q, w_q;
	wire [63:0] r_d, w_dat;
	l2_cache #(.SB(11), .LB(2), .AB(22)) l2 (.o_io(1'b0), .clk(clk), .ph(ph), .rst(rst), .mem_mb(8'd18),
		.s_valid(s_valid), .s_qa(s_qa), .s_d(s_d), .s_be(s_be), .s_ready(s_ready), .s_err(s_err),
		.dm_req(dm_req), .dm_pa(dm_pa), .dm_done(dm_done), .dm_fail(dm_fail), .f_we(f_we), .f_clr(f_clr), .f_qa(f_qa), .f_d(f_d),
		.im_req(im_req), .im_pa(im_pa), .im_ack(im_ack), .im_bad(im_bad), .im_d(im_d),
		.o_stb(o_stb), .o_we(o_we), .o_lock(1'b0), .o_adr(o_adr), .o_dat(o_dat), .o_sel(o_sel), .o_ack(o_ack), .o_err(o_err), .o_rdat(o_rdat), .o_unlk(1'b0), .o_hold(1'b0), .o_held(),
		.d_stb(d_stb), .d_we(d_we), .d_adr(d_adr), .d_dat(d_dat), .d_sel(d_sel), .d_ack(d_ack), .d_err(d_err), .d_rdat(d_rdat),
		.io_stb(), .io_we(), .io_adr(), .io_dat(), .io_sel(), .io_ack(1'b0), .io_err(1'b0), .io_rdat(32'd0),
		.fl_req(fl_req), .fl_all(1'b1), .fl_adr(26'd0), .fl_ack(fl_ack),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_dat(w_dat), .w_free(w_free),
		.x_req(), .x_a(), .x_v(1'b0), .x_d(64'd0));
	wire [12:0] ra;
	wire  [1:0] ba;
	wire        ncs, nras, ncas, nwe, oe;
	wire [15:0] dqo, dqi;
	int         cbad;
	sdram_line #(.LB(2)) sdram (.clk(clk), .rst(mrst), .clr(rst), .ready(ready), .late(2'd0), .quick(1'b0),
		.r_go(r_go), .r_an(r_an), .r_q(r_q), .r_v(r_v), .r_d(r_d), .w_go(w_go), .w_a(w_a), .w_q(w_q), .w_d(w_dat), .w_free(w_free),
		.sd_a(ra), .sd_ba(ba), .sd_ncs(ncs), .sd_nras(nras), .sd_ncas(ncas), .sd_nwe(nwe), .sd_dq_o(dqo), .sd_dq_oe(oe), .sd_dq_i(dqi));
	sdram_chip chip (.clk(clk), .a(ra), .ba(ba), .ncs(ncs), .nras(nras), .ncas(ncas), .nwe(nwe), .oe(oe), .dq_i(dqo), .dq_o(dqi), .bad(cbad));
	assign busy = !w_free || w_go;
	initial bad = 0;
	always @(posedge clk) if (cbad != 0) bad <= bad + 1;

	function int loc(input int ad);                   // a 16-bit word's place in the module
		automatic bit [25:0] w = 26'(ad); automatic bit [1:0] b = w[10:9] ^ w[17:16];
		return int'({b, w[23:11], w[8:0]});
	endfunction
	export "DPI-C" function poke;
	function void poke(input int ad, input int v); chip.mem[loc(ad)] = v[15:0]; endfunction
	export "DPI-C" function peek;
	function int peek(input int ad); peek = {16'd0, chip.mem[loc(ad)]}; endfunction
endmodule
`default_nettype wire
