// Load path: one read a clock, data five clocks after the operation arrives.
//
//   1  address = base + index * size + displacement
//   2  translation buffer (async RAM), physical address into the cache RAMs
//   3  cache RAMs read; tag compared
//   4  align and extend
//
// Pages are 512 bytes, so the cache index needs translated bits: the small
// translation buffer is read in clock 2, ahead of the cache.
`default_nettype none
module fx_load #(
	parameter TBX = 6,                      // log2 translation buffer entries
	parameter CX  = 12                      // log2 cache quadwords
) (
	input  wire        clk,
	input  wire        rst,
	input  wire        mapen,
	input  wire  [1:0] mode,
	input  wire  [9:0] mem_mb,              // megabytes of memory; past it nothing answers

	input  wire        i_valid,
	input  wire [31:0] i_base, i_index, i_disp,
	input  wire  [1:0] i_scale,             // index times 1, 2, 4, 8
	input  wire  [1:0] i_size,              // 0 b, 1 w, 2 l, 3 a quadword, aligned
	input  wire        i_sign,              // sign extend the data
	input  wire        i_wr,                // check for write access
	input  wire        i_prb,               // o_acv for mode i_pm<1:0>, writing if <2>; the M bit does not count
	input  wire  [2:0] i_pm,                // a clock after i_prb

	output reg         o_valid,
	output reg  [31:0] o_data,
	output reg  [31:0] o_hi,                // upper half of a quadword
	output reg  [31:0] o_va,
	output reg  [29:0] o_pa,
	output wire [29:0] c3_pa,               // clock 3
	output wire        c3_miss, c3_tbmiss, c3_acv, c3_cross,   // the flags a clock early
	output reg         o_miss,              // cache
	output reg         o_tbmiss,
	output reg         o_acv,
	output reg         o_cross,             // runs past the quadword

	// translation buffer write
	input  wire        tb_we,
	input  wire        tb_clr,
	input  wire [22:0] tb_vpn,
	input  wire [25:0] tb_pte,              // PTE<30:27>, <26> and frame <20:0>: { M, prot, frame }
	// cache write: a line fill or a store, a quadword with byte enables
	input  wire        c_we,
	input  wire        c_tag,               // write the tag too
	input  wire [26:0] c_qa,                // physical quadword address
	input  wire [63:0] c_d,
	input  wire  [7:0] c_be,
	// forget the entry at this index
	input  wire        x_clr,
	input  wire [CX-1:0] x_ci
);
	localparam TT = 23 - TBX;               // translation buffer tag bits
	localparam CT = 27 - CX;                // cache tag bits

	// ------------------------------------------------------------ clock 1
	reg  [31:0] va;
	reg         v1, sg1, wr1, pb1;
	reg   [1:0] sz1;
	wire [31:0] ix = i_scale == 2'd0 ? i_index : i_scale == 2'd1 ? {i_index[30:0], 1'b0} :
	                 i_scale == 2'd2 ? {i_index[29:0], 2'b0} : {i_index[28:0], 3'b0};
	always @(posedge clk) begin
		va <= i_base + ix + i_disp;
		v1 <= i_valid && !rst; sz1 <= i_size; sg1 <= i_sign; wr1 <= i_wr; pb1 <= i_prb;
	end

	// ------------------------------------------------------------ clock 2
	// { modify, protection, frame, tag }
	reg  [(1<<TBX)-1:0] tbv;
	wire [TBX-1:0] ti = va[9 +: TBX];
	wire [26+TT-1:0] te;
	fx_lram #(.W(26+TT), .A(TBX)) tb (.clk(clk), .we(tb_we), .wa(tb_vpn[TBX-1:0]), .d({tb_pte, tb_vpn[22:TBX]}), .ra(ti), .q(te));
	wire [20:0] pfn = te[TT +: 21];
	always @(posedge clk) begin
		if (rst || tb_clr) tbv <= 0;
		else if (tb_we) tbv[tb_vpn[TBX-1:0]] <= 1'b1;
	end
	wire [29:0] pa = {mapen ? pfn : va[29:9], va[8:0]};
	reg         v2, sg2, wr2, th2, cr2;
	reg   [1:0] mo2;
	reg         tw, tw2;                    // the entry read was written a clock before: no translation yet
	reg  [TBX-1:0] tx;
	reg   [1:0] sz2;
	reg  [29:0] pa2;
	reg  [31:0] va2;
	reg   [4:0] pr2;
	reg         nr2;                        // not translated and past the memory
	always @(posedge clk) begin
		tw <= tb_we; tx <= tb_vpn[TBX-1:0]; tw2 <= tw && tx == ti && mapen;
		v2 <= v1 && !rst; sg2 <= sg1; wr2 <= pb1 ? i_pm[2] : wr1; mo2 <= pb1 ? i_pm[1:0] : mode; sz2 <= sz1; pa2 <= pa; va2 <= va;
		th2 <= !mapen || (tbv[ti] && te[TT-1:0] == va[31 -: TT] && (!wr1 || te[TT+25]));
		pr2 <= te[TT+21 +: 5]; nr2 <= {1'b0, va[28:20]} >= mem_mb;
		cr2 <= sz1 == 2'd1 ? va[2:0] == 3'd7 : sz1 == 2'd3 ? va[2:0] != 3'd0 : sz1[1] && va[2:0] > 3'd4;
	end

	// ------------------------------------------------------------ clock 3
	wire [CX-1:0] ci = pa[3 +: CX];
	wire [CX-1:0] cw = c_qa[CX-1:0];
	wire [63:0] cq;
	genvar g;
	generate for (g = 0; g < 8; g = g + 1) begin : g_b
		(* ramstyle = "M10K, no_rw_check" *) reg [7:0] m [0:(1<<CX)-1];
		reg [7:0] q;
		always @(posedge clk) begin
			if (c_we && c_be[g]) m[cw] <= c_d[8*g +: 8];
			q <= m[ci];
`ifdef CHECK
			if (c_we && c_be[g] && cw == ci) q <= 8'($urandom);
`endif
		end
		assign cq[8*g +: 8] = q;
	end endgenerate
	(* ramstyle = "M10K, no_rw_check" *) reg [CT:0] tg [0:(1<<CX)-1];
	reg  [CT:0] tq;
	always @(posedge clk) begin
		if (x_clr || c_we && c_tag) tg[x_clr ? x_ci : cw] <= {!x_clr, c_qa[26:CX]};
		tq <= tg[ci];
`ifdef CHECK
		if ((x_clr || c_we && c_tag) && (x_clr ? x_ci : cw) == ci) tq <= {1'b1, pa[29:3+CX]};
`endif
	end
	// an entry read while it is filled or cleared may come out as anything: a miss
	reg           xc;
	reg  [CX-1:0] xi;
	always @(posedge clk) begin xc <= x_clr || c_we && c_tag; xi <= x_clr ? x_ci : cw; end

	// may this mode make the reference (VAX protection codes)
	function acc(input [3:0] p, input [1:0] m, input w);
		case (p)
		4'd2:  acc = m == 0;                 4'd3:  acc = m == 0 && !w;
		4'd4:  acc = 1'b1;                   4'd5:  acc = m <= 1;
		4'd6:  acc = w ? m == 0 : m <= 1;    4'd7:  acc = m <= 1 && !w;
		4'd8:  acc = m <= 2;                 4'd9:  acc = w ? m <= 1 : m <= 2;
		4'd10: acc = w ? m == 0 : m <= 2;    4'd11: acc = m <= 2 && !w;
		4'd12: acc = w ? m <= 2 : 1'b1;      4'd13: acc = w ? m <= 1 : 1'b1;
		4'd14: acc = w ? m == 0 : 1'b1;      4'd15: acc = !w;
		default: acc = 1'b0;
		endcase
	endfunction

	reg         v3, sg3, hit3, th3, cr3, ac3;
	reg   [1:0] sz3;
	reg  [31:0] va3;
	reg  [29:0] pa3;
	assign c3_pa = pa3;
	assign c3_miss = !hit3, c3_tbmiss = !th3, c3_acv = th3 && !ac3, c3_cross = cr3;
	reg  [63:0] d3;
	always @(posedge clk) begin
		v3 <= v2 && !rst; sg3 <= sg2; sz3 <= sz2; va3 <= va2; pa3 <= pa2; d3 <= cq;
		hit3 <= tq == {1'b1, pa2[29:3+CX]} && !(xc && xi == pa2[3 +: CX]); th3 <= th2 && !tw2; cr3 <= cr2;
		ac3 <= !mapen ? !nr2 : acc(pr2[3:0], mo2, wr2);
	end

	// ------------------------------------------------------------ clock 4
	wire [31:0] w = va3[2:0] == 3'd0 ? d3[31:0]  : va3[2:0] == 3'd1 ? d3[39:8]  :
	                va3[2:0] == 3'd2 ? d3[47:16] : va3[2:0] == 3'd3 ? d3[55:24] :
	                va3[2:0] == 3'd4 ? d3[63:32] : va3[2:0] == 3'd5 ? {8'b0, d3[63:40]} :
	                va3[2:0] == 3'd6 ? {16'b0, d3[63:48]} : {24'b0, d3[63:56]};
	always @(posedge clk) begin
		o_valid <= v3 && !rst; o_va <= va3; o_pa <= pa3; o_hi <= d3[63:32];
		o_data[7:0]   <= w[7:0];
		o_data[15:8]  <= sz3 == 2'd0 ? {8{sg3 && w[7]}} : w[15:8];
		o_data[31:16] <= sz3[1] ? w[31:16] : {16{sg3 && (sz3[0] ? w[15] : w[7])}};
		o_tbmiss <= c3_tbmiss; o_acv <= c3_acv; o_miss <= c3_miss; o_cross <= c3_cross;
	end
endmodule

// Small RAM, read without a clock. What was written at the last clock edge must
// not be used yet: that path through the RAM is not timed.
module fx_lram #(parameter W = 8, A = 3) (
	input  wire         clk, we,
	input  wire [A-1:0] wa, ra,
	input  wire [W-1:0] d,
	output wire [W-1:0] q
);
	(* ramstyle = "MLAB, no_rw_check" *) reg [W-1:0] m [0:(1<<A)-1];
	always @(posedge clk) if (we) m[wa] <= d;
`ifdef CHECK
	// each changed bit may still be the old one
	reg [W-1:0] ch;
	reg [(W+31)/32*32-1:0] rn;
	reg [A-1:0] la;
	integer     k;
	always @(posedge clk) begin
		ch <= we ? m[wa] ^ d : '0; la <= wa;
		for (k = 0; k < W; k = k + 32) rn[k +: 32] <= $urandom;
	end
	assign q = m[ra] ^ (la == ra ? ch & rn[W-1:0] : '0);
`else
	assign q = m[ra];
`endif
endmodule
`default_nettype wire
