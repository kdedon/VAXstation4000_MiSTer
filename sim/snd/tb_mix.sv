// tb_mix.sv - ka49_mix: every pair of levels, random and extreme samples.
module tb_mix;
	logic clk = 0;
	always #5 clk = !clk;
	logic [1:0] vb, vc;
	logic signed [15:0] bell, snd, cl, cr, l, r;
	ka49_mix dut (.clk(clk), .vol_bell(vb), .vol_cd(vc), .bell(bell), .snd(snd), .cd_l(cl), .cd_r(cr), .l(l), .r(r));
	int bad = 0;
	function automatic int down(int v, int d); return v >= 0 ? v / d : -((d - 1 - v) / d); endfunction
	function automatic logic signed [15:0] pick(int lim); return $urandom_range(3) == 0 ? 16'($urandom_range(1) == 1 ? lim - 1 : -lim) : 16'(int'($urandom_range(2 * lim - 1)) - lim); endfunction
	function automatic int want(int c);
		static int cd[4] = '{4, 2, 1, 8};
		int b = vb == 2 ? 0 : vb == 3 ? 2 * bell : vb == 1 ? down(bell, 4) : bell;
		int s = b + snd + down(c, cd[vc]);
		return s > 32767 ? 32767 : s < -32768 ? -32768 : s;
	endfunction
	initial begin
		for (int i = 0; i < 160000; i++) begin
			@(negedge clk);
			{vb, vc} = i[3:0]; bell = pick(3841); snd = i[4] ? 16'sd0 : pick(32768); cl = pick(32768); cr = pick(32768);
			repeat (2) @(negedge clk);
			if (l != want(cl) || r != want(cr)) begin
				if (bad++ < 5) $display("FAIL levels %0d %0d, bell %0d chip %0d CD %0d %0d: %0d %0d, want %0d %0d", vb, vc, bell, snd, cl, cr, l, r, want(cl), want(cr));
			end
		end
		if (bad == 0) $display("PASS mix"); else $fatal(1, "%0d wrong", bad);
		$finish;
	end
endmodule
