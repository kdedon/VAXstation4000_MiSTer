// The sound chip on the KA49 board: its registers on the I/O bus, the
// interrupt with its vector, IORESET, and that nothing answers beside it. Then the
// disk swap guard: the bus stands still until a reset.
`timescale 1ns/1ns
module tb_board;
	reg clk = 0, rst = 1; always #10 clk = ~clk;
	reg stb = 0, we = 0; reg [29:0] a = 0; reg [31:0] d = 0; reg [3:0] sel = 0;
	wire ack, err; wire [31:0] q; wire [4:0] ipl; wire [15:0] vec, snd;
	reg [7:0] im = 0; reg guard = 0; wire held;
	reg iack = 0; reg [4:0] lvl = 0;
	board_ka49 board (.clk(clk), .rst_pwr(rst), .rst(rst), .niaddr(48'd0), .io_stb(stb), .io_we(we), .io_adr(a), .io_dat(d), .io_sel(sel),
		.io_ack(ack), .io_err(err), .io_rdat(q), .irq_ipl(ipl), .irq_vec(vec), .irq_lvl(lvl), .irq_ack(iack), .irq_avec(16'h0158),
		.ipr_we(1'b0), .ipr_adr(7'd0), .ipr_dat(32'd0), .d_ack(1'b0), .d_err(1'b0), .d_rdat(32'd0), .cfg(14'd0), .rxd(4'hF),
		.nv_we(1'b0), .nv_addr(6'd0), .nv_din(8'd0), .nv_seed(1'b0), .nv_time(55'd0), .img_mounted(im), .disk_guard(guard), .disk_held(held), .img_readonly(1'b0), .img_size(64'd0),
		.sd_ack(7'd0), .sd_buff_addr(14'd0), .sd_buff_dout(8'd0), .sd_buff_wr(1'b0), .snd(snd), .mic(16'd0), .gd_busy(1'b0), .gd_dout_ready(1'b0),
		.clk_pix(clk), .vid_direct(1'b0), .vid_hz72(1'b0), .ddr_busy(1'b0), .ddr_dout(64'd0), .ddr_dout_ready(1'b0));
	integer bad = 0, n, big = 0; reg [31:0] v; reg e;
	always @(posedge clk) if ($signed(snd) > 15000) big = 1;
	task io(input w, input [29:0] adr, input [7:0] x);
		begin
			@(negedge clk); we = w; a = adr; d = {4{x}}; sel = 4'd1; stb = 1; n = 0;
			while (!ack && n < 1000) begin @(negedge clk); n = n + 1; end
			v = q; e = err; stb = 0; if (n == 1000) begin $display("FAIL: no answer at %h", adr); bad = 1; end
			@(negedge clk); @(negedge clk);
		end
	endtask
	task wr(input [2:0] r, input [7:0] x); io(1, 30'h26800000 + 4 * r, x); endtask
	task is(input [2:0] r, input [7:0] x);
		begin io(0, 30'h26800000 + 4 * r, 0); if (e || v !== {4{x}}) begin $display("FAIL: register %0d: %h err %b, expected %h", r, v, e, x); bad = 1; end end
	endtask
	task ireg(input [7:0] c, input [7:0] x); begin wr(0, c); wr(1, x); end endtask
	integer k;
	initial begin
		#1000 rst = 0; #10000;
		is(7, 8'h10); wr(0, 8'h8E); is(1, 8'h03);
		ireg(8'h21, 8'h01); ireg(8'h42, 0); ireg(8'h43, 8'h33); wr(0, 8'h68); wr(1, 8'h20); wr(1, 8'h20); wr(0, 8'h67); wr(1, 8'h41); wr(1, 8'h41);
		wr(0, 8'h66); wr(1, 8'h08); wr(1, 8'h90); ireg(8'h69, 8'h40); ireg(8'h6A, 8'h08); wr(0, 8'h6A); is(1, 8'h08);
		#5000000 if (!big) begin $display("FAIL: no tone"); bad = 1; end
		io(1, 30'h25C0000C, 8'hFF);             // clear, then enable the request
		io(1, 30'h25C00008, 8'h10);
		if (ipl != 0) begin $display("FAIL: request %h", ipl); bad = 1; end
		is(0, 0); ireg(8'h44, 8'h08);
		for (k = 0; k < 3; k = k + 1) begin
			n = 0; while (ipl == 0 && n < 7000) begin @(negedge clk); n = n + 1; end
			lvl = ipl; repeat (3) @(negedge clk);
			if (lvl != 5'h15 || vec != 16'h0158) begin $display("FAIL: interrupt %h %h", ipl, vec); bad = 1; end
			iack = 1; @(negedge clk); iack = 0; lvl = 0; is(0, 8'h10); wr(5, 8'h55); #1000 if (ipl != 0) begin $display("FAIL: request stays"); bad = 1; end
		end
		io(0, 30'h26800020, 0); if (!e) begin $display("FAIL: 26800020 answers"); bad = 1; end
		io(0, 30'h267FFFFC, 0); if (!e) begin $display("FAIL: 267FFFFC answers"); bad = 1; end
		io(1, 30'h25C00010, 8'h03); is(7, 8'h10); wr(0, 8'h43); io(1, 30'h25C00010, 8'h00); #10000;   // IORESET
		wr(0, 8'h43); is(1, 0); wr(0, 8'h21); is(1, 0);
		// disk 1 gets another image: guard off; not used; used, in the middle of a reference
		force board.scsi.used = 4'b0010;
		@(negedge clk); im = 2; @(negedge clk); im = 0; is(7, 8'h10);
		guard = 1; @(negedge clk); im = 1; @(negedge clk); im = 0; is(7, 8'h10);
		if (held) begin $display("FAIL: held"); bad = 1; end
		@(negedge clk); we = 0; a = 30'h2680001C; sel = 1; stb = 1; @(negedge clk); im = 2; @(negedge clk); im = 0;
		n = 0; while (!ack && n < 1000) begin @(negedge clk); n = n + 1; end
		if (n == 1000 || q != 32'h10101010) begin $display("FAIL: the reference under way did not end"); bad = 1; end
		stb = 0; repeat (3) @(negedge clk);
		stb = 1; repeat (5000) begin @(negedge clk); if (ack) begin $display("FAIL: an answer while held"); bad = 1; end end
		guard = 0; repeat (100) begin @(negedge clk); if (ack || !held) begin $display("FAIL: let go without a reset"); bad = 1; end end
		release board.scsi.used; stb = 0; rst = 1; repeat (10) @(negedge clk); rst = 0; #10000 is(7, 8'h10);
		if (held) begin $display("FAIL: held after the reset"); bad = 1; end
		if (bad) $fatal(1); $display("on the board: ok"); $finish;
	end
endmodule
