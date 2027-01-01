// kmin_cdda beside an earlier copy of it, cdda_old, on the same inputs: every
// output the same, the samples LATE clocks later. The slot and the ring are modelled.
`default_nettype none
module cdda_tb #(parameter LATE = 1) (input wire clk, input wire [31:0] seed, output reg [31:0] nsmp, nsec, nfade);
	function automatic bit one(input int k); return $urandom_range(k - 1) == 0; endfunction
	reg         rst_n = 0, mnt = 0, crst = 0, st_v = 0, trd = 0, twr = 0, ack = 0, bwr = 0, busy = 0, dv = 0, rp = 0;
	reg   [3:0] st_i = 0;
	reg   [7:0] st_d = 0, bd;
	reg  [13:0] ba = 0;
	reg  [63:0] dd, ring [1 << 17];
	reg  [16:0] ra;
	reg  [11:0] bi = 0;
	reg         lastsec;
	wire [174:0] o, p;
	wire [15:0] al, ar, bl, br;
	wire [127:0] dg, dh;
	wire        srd, swr, crd, cwe;
	wire [16:0] ca;
	wire [63:0] cd;
	wire [44:0] mo, mp;
`define PORTS(S, L, R, M, D, C) .clk(clk), .rst_n(rst_n), .img_mounted(mnt), .cd_reset(crst), .st_v(st_v), .st_i(st_i), .st_d(st_d), \
	.t_rd(trd), .t_wr(twr), .t_lba(32'h1234), .t_blk_cnt(6'd3), .sd_ack(ack), .sd_buff_addr(ba), .sd_buff_dout(bd), .sd_buff_wr(bwr), \
	.cr_busy(busy), .cr_dout(dd), .cr_dout_ready(dv), .audio_l(L), .audio_r(R), .dbg(D), \
	.cd_play(S[2:0]), .cd_pos(S[22:3]), .cd_rstd(S[23]), .cd_vol(S[55:24]), .t_ack(S[56]), .sd_lba(S[88:57]), .sd_blk_cnt(S[94:89]), \
	.sd_rd(S[95]), .sd_wr(S[96]), .cr_rd(S[97]), .cr_we(S[98]), .cr_addr(S[115:99]), .cr_din(C)
	wire [63:0] cq;
	kmin_cdda #(.CLK_HZ(44100 * 24)) u (`PORTS(o, al, ar, mo, dg, cd));
	cdda_old #(.CLK_HZ(44100 * 24)) v (`PORTS(p, bl, br, mp, dh, cq));
	assign srd = o[95], swr = o[96], crd = o[97], cwe = o[98], ca = o[115:99], mo = 0, mp = 0;
	assign o[174:116] = 0, p[174:116] = 0;
	reg  [11:0] t = 0;
	initial begin nsmp = 0; nsec = 0; nfade = 0; void'($urandom(seed)); end
	always @(posedge clk) begin
		t <= t + 1'b1;
		rst_n <= !(nsec == 0 && t < 20 && nsmp == 0) && !one(300000);
		mnt <= one(400000); crst <= one(400000); trd <= trd ? !ack : one(3000); twr <= 0;
		st_v <= one(2000); st_i <= one(2) ? 4'd10 : 4'(12 + $urandom_range(3)); st_d <= 8'($urandom);
		if (one(2)) st_d <= {1'b1, one(4), 3'd0, 3'($urandom_range(1))};          // mostly plays that go on
		// Main: a sector, its trailer 5A and whether it is the last
		bwr <= 1'b0;
		if (!ack) begin if ((srd || swr) && one(30)) begin ack <= 1'b1; bi <= 0; lastsec <= one(12); end end
		else if (bi < 12'd2354) begin
			bwr <= 1'b1; ba <= {2'd0, bi}; bi <= bi + 1'b1;
			bd <= bi == 12'd2352 ? 8'(one(40) ? 0 : 8'h5A) : bi == 12'd2353 ? {7'd0, lastsec} : 8'($urandom);
		end else if (!bwr) begin ack <= 1'b0; nsec <= nsec + 1; end
		// the ring; now and then slow enough to run dry
		busy <= t[11:9] == 3'd0 && nsec[1] ? 1'b1 : one(3); dv <= 1'b0;
		if (cwe && !busy) ring[ca] <= cd;
		if (crd && !busy) begin rp <= 1'b1; ra <= ca; end
		if (rp && one(4)) begin rp <= 1'b0; dv <= 1'b1; dd <= ring[ra]; end
	end
	reg  [31:0] q [0:3];
	reg   [3:0] ok = 0;                      // out of reset so long
	always @(posedge clk) begin
		q[0] <= {bl, br}; q[1] <= q[0]; q[2] <= q[1]; q[3] <= q[2]; ok <= rst_n ? {ok[2:0], 1'b1} : 4'd0;
		if (ok[3]) begin
			if (o !== p || cd !== cq || {dg[127:64+32], dg[64+15:0]} !== {dh[127:64+32], dh[64+15:0]}) begin $display("cdda: an output differs"); $fatal; end
			if ({al, ar} !== q[LATE-1]) begin $display("cdda: samples %h %h, not %h", al, ar, q[LATE-1]); $fatal; end
			if ({bl, br} != q[0]) begin nsmp <= nsmp + 1; if (u.f_run) nfade <= nfade + 1; end
		end
	end
endmodule
`default_nettype wire
