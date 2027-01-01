// The second-level cache's tag store and force hit on the KA49 board, from the I/O bus,
// against a model made from the chip's two code tables.
//   +seed=  +n= random references  +all=1 every quadword as the console ROM's last part does
`timescale 1ns/1ns
`default_nettype none
module tb_bcache;
	reg clk = 0, rst = 1; always #10 clk = ~clk;
	reg stb = 0, we = 0; reg [29:0] a = 0; reg [31:0] d = 0; reg [3:0] sel = 0;
	wire ack, err, fhit; wire [31:0] q;
	wire m_busy, m_rdy, m_rd, m_we; wire [28:0] m_a; wire [63:0] m_q, m_d; wire [7:0] m_be;
	board_ka49 board (.clk(clk), .rst_pwr(rst), .rst(rst), .niaddr(48'd0), .io_stb(stb), .io_we(we), .io_adr(a), .io_dat(d), .io_sel(sel),
		.io_ack(ack), .io_err(err), .io_rdat(q), .fhit(fhit), .irq_lvl(5'd0), .irq_ack(1'b0), .irq_avec(16'd0),
		.ipr_we(1'b0), .ipr_adr(7'd0), .ipr_dat(32'd0), .d_ack(1'b0), .d_err(1'b0), .d_rdat(32'd0), .cfg(14'd0), .rxd(4'hF),
		.nv_we(1'b0), .nv_addr(6'd0), .nv_din(8'd0), .nv_seed(1'b0), .nv_time(55'd0), .img_mounted(8'd0), .disk_guard(1'b0), .img_readonly(1'b0), .img_size(64'd0),
		.sd_ack(8'd0), .sd_buff_addr(14'd0), .sd_buff_dout(8'd0), .sd_buff_wr(1'b0), .mic(16'd0), .gd_busy(1'b1), .gd_dout_ready(1'b0),
		.nt_busy(1'b1), .nt_dout_ready(1'b0), .net_if(3'd0), .net_ok(1'b1), .dk_busy(1'b1), .dk_dout_ready(1'b0),
		.md_on(1'b0), .md_tx_hold(1'b0), .md_dcd(1'b0), .md_dsr(1'b0), .md_cts(1'b0), .md_ri(1'b0),
		.clk_pix(1'b0), .vid_direct(1'b0), .vid_hz72(1'b0), .ddr_busy(m_busy), .ddr_addr(m_a), .ddr_dout(m_q), .ddr_dout_ready(m_rdy), .ddr_rd(m_rd), .ddr_we(m_we), .ddr_din(m_d), .ddr_be(m_be));
	ddr_model #(.AW(22)) ddr (.clk(clk), .busy(m_busy), .burstcnt(8'd1), .addr(m_a), .dout(m_q), .dout_ready(m_rdy), .rd(m_rd), .din(m_d), .be(m_be), .we(m_we));

	// the tables as printed, a row for each check bit
	string DT [8] = '{ // D0..D59; D60, C0-C2; C3-C6; C7, D61-D63; address parity
		"1101 0001 0001 0011 1110 1101 1101 1100 0011 0010 0010 1101 1110 1010 1110 0100 0000 0000 1",
		"1010 0010 0010 0100 1011 1010 1010 1011 0100 0100 0100 1011 1011 1101 1101 1010 0000 0000 1",
		"0111 1100 1100 1000 0101 0111 0111 0111 1000 1001 1001 0110 0101 0111 0011 0001 0000 0000 1",
		"0100 1111 1111 0001 0010 0001 0001 0001 0001 0001 0001 0001 1111 0001 1111 1000 1000 0100 0",
		"1111 0101 1001 0111 0001 0100 0100 1000 0111 1101 1101 0010 0110 1000 0110 0000 0100 0010 1",
		"1111 1010 0110 1101 0100 1000 1000 0010 1101 1011 1011 0100 1001 0100 1001 0000 0010 0001 1",
		"1011 1111 0000 0100 1000 1101 0010 0100 1011 1000 0111 0111 1111 1101 0000 1000 0001 0111 0",
		"0000 1111 0000 1111 0000 1111 0000 0000 0000 1111 0000 1111 0000 1111 1111 0000 0000 1111 0"};
	string TT [6] = '{ // owned, valid, 31-28, 27-24, 23-20, 19-17, address parity
		"10 0010 1111 0101 101 0", "01 0001 0001 0001 111 1", "11 1110 0011 1000 101 1",
		"10 1001 0101 1110 011 1", "11 1101 1011 0111 100 1", "10 0110 1100 1010 111 1"};
	bit dt [8][73], tt [6][18];
	function automatic void tables();
		for (int r = 0; r < 8; r++) begin int c; string t; c = 0; t = DT[r]; for (int i = 0; i < t.len(); i++) if (t[i] != " ") begin dt[r][c] = t[i] == "1"; c++; end if (c != 73) $fatal(1, "table"); end
		for (int r = 0; r < 6; r++) begin int c; string t; c = 0; t = TT[r]; for (int i = 0; i < t.len(); i++) if (t[i] != " ") begin tt[r][c] = t[i] == "1"; c++; end if (c != 18) $fatal(1, "table"); end
	endfunction
	function automatic [7:0] dcheck(input [63:0] v, input [17:3] qa);
		for (int r = 0; r < 8; r++) begin
			bit p; p = r == 3 || r == 7;
			for (int i = 0; i < 61; i++) p ^= dt[r][i] & v[i];
			for (int i = 0; i < 3; i++) p ^= dt[r][69 + i] & v[61 + i];
			dcheck[r] = p ^ (dt[r][72] & ^qa);
		end
	endfunction
	function automatic [31:0] tagof(input [31:0] v, input [17:5] ix, input sw);
		tagof = v & 32'h1FFDFE00;
		if (!sw) for (int r = 0; r < 6; r++) begin
			bit p; p = r == 1 || r == 4;
			p ^= tt[r][0] & v[10] ^ tt[r][1] & v[9] ^ tt[r][17] & ^ix;
			for (int i = 0; i < 15; i++) p ^= tt[r][2 + i] & v[31 - i];
			tagof[11 + r] = p;
		end
	endfunction

	int bad = 0, n_t = 0, n_r = 0, n_w = 0, n_s = 0, n_sw = 0, n_rst = 0, t_max = 0;
	reg [31:0] v; reg e;
	task fail(input string s, input [31:0] x, y); if (bad++ < 10) $display("FAIL %s at %h: %h, expected %h", s, a, x, y); endtask
	task io(input w, input [29:0] adr, input [31:0] x, input [3:0] m);
		int n;
		@(negedge clk); we = w; a = adr; d = x; sel = m; stb = 1; n = 0;
		while (!ack && n < 5000) begin @(negedge clk); n++; end
		v = q; e = err; stb = 0; if (n == 5000) begin fail("no answer", 0, 0); $display("FAILED"); $finish; end
		if (n > t_max) t_max = n;
		@(negedge clk); @(negedge clk);
	endtask
	localparam [29:0] CCTL = 30'h21000280, BCDECC = 30'h21000288, BCEDECC = 30'h210002A0, TAGS = 30'h2D000000;
	bit sw, ne; reg [7:0] ck, syn;
	function automatic [31:0] pos(input [7:0] c); return {6'd0, c[7:4], 12'd0, c[3:0], 6'd0}; endfunction
	task cctl(input bit s, input bit n, input bit f); sw = s; ne = n; io(1, CCTL, {23'd0, s, n, f, 6'h11}, 4'hF); endtask
	task bcd(input [7:0] c); ck = c; io(1, BCDECC, pos(c) | $urandom & ~32'h03C003C0, 4'hF); endtask
	task synis(); io(0, BCEDECC, 0, 4'hF); if (e || v !== pos(syn)) fail("syndrome", v, pos(syn)); n_s++; endtask

	reg [63:0] md [0:32767]; reg [8:0] mc [0:32767]; reg [31:0] mt [0:8191];   // mc: 8 made right, or the bits
	task wr(input [29:0] adr, input [31:0] x, input [3:0] m);
		io(1, adr, x, m); if (e) fail("write answered with an error", 0, 0);
		for (int i = 0; i < 4; i++) if (m[i]) md[adr[17:3]][{adr[2], i[1:0]} * 8 +: 8] = x[8 * i +: 8];
		mc[adr[17:3]] = {!sw, ck}; n_w++; if (sw) n_sw++;
	endtask
	task rd(input [29:0] adr);
		reg [17:3] l; reg [31:0] x;
		io(0, adr, 0, 4'hF); x = adr[2] ? md[adr[17:3]][63:32] : md[adr[17:3]][31:0];
		if (e || v !== x) fail("data", v, x);
		l = {adr[17:5], adr[4:3] - 2'd1};
		if (ne) syn = mc[l][8] ? 8'd0 : mc[l][7:0] ^ dcheck(md[l], l);
		n_r++;
	endtask

	int seed = 1, N = 20000, all = 0;
	reg [29:0] r; reg [31:0] x;
	initial begin
		void'($value$plusargs("seed=%d", seed)); void'($value$plusargs("n=%d", N)); void'($value$plusargs("all=%d", all)); void'($urandom(seed));
		tables();
		#1000 rst = 0; #40000;
		// without force hit no memory answers here
		io(1, CCTL, 32'h11, 4'hF); io(0, 30'h1230, 0, 4'hF); if (!e || fhit) fail("memory answers", v, 0);
		io(1, CCTL, 32'h40, 4'hF); io(0, 30'h1230, 0, 4'hF); if (!e || fhit) fail("force hit without the enable", v, 0);
		// every tag, right check bits or as written, then all again
		for (int k = 0; k < 2; k++) begin
			for (int i = 0; i < 8192; i++) begin
				if (i % 64 == 0) cctl($urandom_range(0, 1), 0, $urandom_range(0, 1));
				x = $urandom; io(1, TAGS + 30'(i * 32), x, 4'hF); mt[i] = tagof(x, i[12:0], sw);
				if (i % 3 == 0) begin io(0, TAGS + 30'(i * 32), 0, 4'hF); if (v !== mt[i]) fail("tag", v, mt[i]); n_t++; end
			end
			for (int i = 0; i < 8192; i++) begin io(0, TAGS + 30'(i * 32), 0, 4'hF); if (e || v !== mt[i]) fail("tag", v, mt[i]); n_t++; end
		end
		cctl(0, 0, 1);
		if (all != 0) begin
			for (int i = 0; i < 65536; i++) wr(30'(i * 4), 0, 4'hF);
			for (int i = 0; i < 32768; i++) begin
				reg [29:0] p, nx; reg [7:0] w; p = 30'(i * 8); nx = {p[29:5], p[4:0] + 5'd8};
				if (i == 0) begin cctl(1, 1, 1); bcd(0); for (int k = 0; k < 65536; k++) wr(30'(k * 4), 0, 4'hF); end
				rd(nx); w = ^p[17:3] ? 8'hBF : 8'h88; if (syn !== w) fail("the model", 32'(syn), 32'(w)); synis();
				bcd(8'hFF); wr(p, 0, 4'hF); wr(p + 4, 0, 4'hF); rd(nx); rd(nx + 4); synis(); bcd(0);
			end
		end else for (int i = 0; i < 1024; i++) wr(30'((i & 255) * 8 + (i >> 8 & 1) * 4 + (i >> 9) * 'h3F800), $urandom, 4'hF);   // both ends
		// anything, at addresses that are the same modulo 256 KB
		for (int i = 0; i < N; i++) begin
			r = {1'b0, 11'($urandom), {7{i[4]}}, 11'($urandom)}; r[1:0] = 0;
			if (all != 0 && i[0]) r[17:11] = 7'($urandom);
			case ($urandom_range(0, 15))
				0: cctl($urandom_range(0, 1), $urandom_range(0, 1), 1);
				1, 2: bcd($urandom);
				3: begin x = $urandom; io(1, TAGS + {12'd0, r[17:5], 5'd0}, x, 4'hF); mt[r[17:5]] = tagof(x, r[17:5], sw); end
				4: begin io(0, TAGS + {12'd0, r[17:5], 5'd0}, 0, 4'hF); if (v !== mt[r[17:5]]) fail("tag", v, mt[r[17:5]]); n_t++; end
				5, 6, 7, 8, 9: wr(r, $urandom, 4'($urandom_range(1, 15)));
				default: begin rd(r); if (i > 0 && (ne || n_s != 0)) synis(); end
			endcase
			if (syn === 8'hxx) begin cctl(0, 1, 1); rd(0); end
			if ($urandom_range(0, 400) == 0) begin       // a reset in the middle of a read
				@(negedge clk); we = 0; a = r; sel = 4'hF; stb = 1; repeat ($urandom_range(1, 150)) @(negedge clk);
				rst = 1; stb = 0; repeat (40) @(negedge clk); rst = 0; repeat (300) @(negedge clk);
				if (fhit) fail("force hit after a reset", 0, 0);
				cctl(0, 1, 1); bcd(0); rd(r); synis(); n_rst++;
			end
		end
		cctl(0, 1, 0); io(0, 30'h1230, 0, 4'hF); if (!e) fail("memory answers", v, 0);
		$display("seed %0d: %0d tags read, %0d writes (%0d with software's check bits), %0d reads, %0d syndromes, %0d resets; the longest %0d clocks", seed, n_t, n_w, n_sw, n_r, n_s, n_rst, t_max);
		if (bad != 0 || n_t == 0 || n_s == 0 || n_sw == 0 || n_rst == 0) $display("FAILED %0d", bad); else $display("PASS bcache");
		$finish;
	end
endmodule
`default_nettype wire
