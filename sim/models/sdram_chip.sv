// A MiSTer SDRAM module: one or two chips of 16 bits, their data sheet's times
// checked in ns. Burst of 8 or less, no burst cut short.
//
// Everything happens at the falling edge of clk, the chips' rising one. A word
// is on dq from there to the next falling edge, noise at all other times; WAY
// adds whole clocks for the way out and back.
//
// Times: the slowest of AS4C32M16SB-7, AS4C16M16SA-7 and W9825G6KH-6.
`default_nettype none
module sdram_chip #(
	parameter      CHIPS = 1, COLS = 9,    // 32 MB: 1, 9; 64 MB: 1, 10; 128 MB: 2, 10
	parameter      WAY = 0,
	parameter real TCK = 10.0,
	parameter      QUICK = 0,              // tRCD and tRP 20 instead of 21
	parameter      NOW = 200               // microseconds before the first command
) (
	input  wire        clk,
	input  wire [12:0] a,
	input  wire  [1:0] ba,
	input  wire        ncs, nras, ncas, nwe,
	input  wire        oe,
	input  wire [15:0] dq_i,
	output wire [15:0] dq_o,
	output int         bad
);
	localparam real TRC = 63, TRFC = 63, TRCD = QUICK != 0 ? 20 : 21, TRP = TRCD, TRRD = 14, TMRD = 14, TRAS = 42, TRASX = 120000, TWR = 14, TREFI = 7800;
	localparam AW = 15 + COLS + (CHIPS > 1 ? 1 : 0);
	reg  [15:0] mem [0:(1<<AW)-1];
	typedef longint L;
	L n = 0;
	L act [0:7], pre [0:7], wrt [0:7], rdt [0:7], rfs [0:1], mrs [0:1], since [0:1];
	bit [7:0] opn = 0; bit [12:0] row [0:7]; bit [1:0] pall = 0, mode = 0; int nref [0:1];
	int n_act = 0, n_rd = 0, n_wr = 0, n_ref = 0;
	// data under way: slot k is for k edges from now
	bit [1:0] sk [0:15]; bit [AW-1:0] sa [0:15];       // 1 read, 2 write
	bit [15:0] o [0:7]; bit ov [0:7];
	initial begin
		bad = 0;
		for (int i = 0; i < 8; i++) begin act[i] = -9999; pre[i] = -9999; wrt[i] = -9999; rdt[i] = -9999; ov[i] = 0; end
		for (int i = 0; i < 2; i++) begin rfs[i] = -9999; mrs[i] = -9999; since[i] = 0; nref[i] = 0; end
		for (int i = 0; i < 16; i++) sk[i] = 0;
	end
	task err(input string s); bad++; if (bad < 20) $display("chip, clock %0d: %s", n, s); endtask
	function bit early(input L t, input real ns); return real'(n - t) * TCK < ns - 0.001; endfunction
	bit [15:0] noise;
	int way = WAY;                         // a bench may change it
	assign dq_o = ov[way] ? o[way] : noise;
	always @(negedge clk) begin
		automatic int c = int'(ncs), k = c * 4 + int'(ba);
		automatic bit on = c < CHIPS;
		automatic bit [2:0] cmd = {nras, ncas, nwe};
		n++; noise = 16'($urandom);
		for (int i = 7; i > 0; i--) begin o[i] = o[i-1]; ov[i] = ov[i-1]; end
		ov[0] = 0;
		for (int i = 0; i < 15; i++) begin sk[i] = sk[i+1]; sa[i] = sa[i+1]; end
		sk[15] = 0;
		if (cmd != 3'b111 && on && n > 2) begin     // the pins' registers are not reset before that
			if (early(rfs[c], TRFC)) err("tRFC");
			if (early(mrs[c], TMRD)) err("tMRD");
			if (n * TCK < NOW * 1000.0) err("too soon after power-on");
			if (mode[c] == 0 && (cmd == 3'b011 || cmd == 3'b101 || cmd == 3'b100)) err("not initialised");
			case (cmd)
			3'b011: begin
				if (opn[k]) err("ACTIVE, bank open"); if (early(pre[k], TRP)) err("tRP"); if (early(act[k], TRC)) err("tRC");
				for (int i = 0; i < 4; i++) if (early(act[c*4+i], TRRD)) err("tRRD");
				opn[k] = 1; row[k] = a; act[k] = n; n_act++;
			end
			3'b101, 3'b100: begin
				automatic bit w = !nwe; automatic bit [AW-1:0] ad;
				if (!opn[k]) err("bank not open"); if (early(act[k], TRCD)) err("tRCD"); if (a[10]) err("auto precharge");
				if (COLS == 9 && a[9] && CHIPS == 1 && 0) err("column");
				for (int i = 0; i < 8; i++) begin
					ad = AW'({c[0], ba, row[k], a[COLS-1:3], a[2:0] + 3'(i)});
					if (sk[i + (w ? 0 : 2)] != 0) err("bursts overlap");
					sk[i + (w ? 0 : 2)] = w ? 2 : 1; sa[i + (w ? 0 : 2)] = ad;
				end
				if (w) begin wrt[k] = n + 7; n_wr++; for (int i = 1; i < 3; i++) if (sk[i+7] == 1) err("WRITE in a read"); end
				else begin rdt[k] = n + 7; n_rd++; if (sk[0] == 2) err("READ in a write"); end
			end
			3'b010: begin
				for (int i = 0; i < 4; i++) if (a[10] || i == int'(ba)) begin
					automatic int j = c * 4 + i;
					if (opn[j] && early(act[j], TRAS)) err("tRAS"); if (early(wrt[j], TWR)) err("tWR"); if (n <= rdt[j]) err("PRECHARGE in a read");
					if (opn[j] && real'(n - act[j]) * TCK > TRASX) err("row open too long");
					if (opn[j]) pre[j] = n; opn[j] = 0;
				end
				if (a[10]) begin pall[c] = 1; for (int i = 0; i < 4; i++) pre[c*4+i] = n; end
			end
			3'b001: begin
				for (int i = 0; i < 4; i++) begin if (opn[c*4+i]) err("REFRESH, row open"); if (early(pre[c*4+i], TRP)) err("tRP before REFRESH"); end
				if (!pall[c]) err("REFRESH before PRECHARGE ALL"); rfs[c] = n; since[c] = n; nref[c]++; n_ref++;
			end
			3'b000: begin
				if (opn[c*4 +: 4] != 0) err("mode, row open"); if (nref[c] < 2) err("mode before two REFRESHes");
				for (int i = 0; i < 4; i++) if (early(pre[c*4+i], TRP)) err("tRP before mode");
				if (a != 13'h023 || ba != 0) err("wrong mode"); mode[c] = 1; mrs[c] = n; since[c] = n;
			end
			default: err("unknown command");
			endcase
		end
		for (int i = 0; i < CHIPS; i++) if (mode[i] && real'(n - since[i]) * TCK > 1.05 * TREFI) begin err("REFRESH late"); since[i] = n; end
		// the masks are A11 and A12 on some modules
		if (a[12:11] != 0 && (sk[0] == 2 || sk[2] == 1)) err("data masked");
		if (sk[0] == 2) begin if (!oe) err("no data for a write"); mem[sa[0]] = dq_i; end
		else if (oe && n > 2) err("DQ driven for nothing");
		if (sk[0] == 1) begin o[0] = mem[sa[0]]; ov[0] = 1; end
		if (oe && (sk[0] == 1 || ov[0] || ov[1])) err("DQ driven by both");
	end
endmodule
`default_nettype wire
