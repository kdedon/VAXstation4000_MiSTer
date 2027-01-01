// Multiply, divide, shift: 32 bits, results held until taken.
//
//   MULL        3 clocks         a * b, on prd
//   DIVL        12 to 36 clocks  b / a, one quotient bit a clock after b's
//                                leading zero bytes are skipped
//   ASHL, ROTL  3 clocks         b shifted by a<7:0>, right if negative
//   field       3 clocks         a bits of b, from bit -pn; sx: sign extended from bit si
//   check       3 clocks         no result; dz if bad was set the clock after go
//
// a and b must stay until take; res is valid a clock before done,
// prd and v with it.
`default_nettype none
module fx_md (
	input  wire        clk,
	input  wire        rst,                 // also drops the operation
	input  wire        go,                  // a, b are valid now
	input  wire  [2:0] fn,                  // 1 MULL, 2 DIVL, 3 ASHL, 4 ROTL, 5 field, 6, 7 check
	input  wire [31:0] a, b,
	input  wire        bad,
	input  wire  [4:0] pn, si,
	input  wire        sx,
	input  wire        take,
	output reg         done,
	output reg         dz,                  // divide by zero or bad, instead of done
	output wire [31:0] res,
	output wire [31:0] prd,
	output wire        v
);
	reg   [6:0] st;                         // clocks since go, one-hot
	reg   [2:0] f;
	reg         run;                        // dividing
	reg         skp;                        // ... about to: skip zero bytes
	reg   [4:0] cnt;

	// ---------------------------------------------------------- multiply
	reg  signed [16:0] al, ah, bl, bh;
	reg  signed [33:0] ll, lh, hl, hh;      // expect: 2 DSP blocks, 18x18 pairs
	reg         [63:0] p;
	always @(posedge clk) begin
		al <= {1'b0, a[15:0]}; ah <= {a[31], a[31:16]}; bl <= {1'b0, b[15:0]}; bh <= {b[31], b[31:16]};
		ll <= al * bl; lh <= al * bh; hl <= ah * bl; hh <= ah * bh;
		p[15:0] <= ll[15:0];
		p[63:16] <= {hh[31:0], ll[31:16]} + {{14{lh[33]}}, lh} + {{14{hl[33]}}, hl};
	end

	// ------------------------------------------------------------ divide
	reg  [31:0] q, d;
	reg  [31:0] r;
	reg         qn;
	wire  [1:0] zb = q[31:8] == 24'd0 ? 2'd3 : q[31:16] == 16'd0 ? 2'd2 : q[31:24] == 8'd0 ? 2'd1 : 2'd0;
	wire [32:0] t = {r, q[31]} - {1'b0, d};

	// ------------------------------------------------------------- shift
	reg   [4:0] k, ks;                      // bits to turn, to mask
	reg         right, big, sgn, all, fs;
	wire        fld = fn == 3'd5;
	wire  [4:0] rl = fld ? pn : a[4:0];
	reg  [31:0] r1, r2, dif, m;
	wire [31:0] ones = 32'hffffffff << ks;
	reg  [31:0] top;                        // bits that must equal the sign
	integer i;
	always @* for (i = 0; i < 32; i = i + 1) top[i] = i == 31 || !ones[(30 - i) & 31];
	reg  [31:0] hm;
	always @(posedge clk) begin
		k <= rl; ks <= a[4:0]; right <= a[7] || fld; sgn <= fld ? sx && b[si] : b[31]; all <= fld && a[5]; fs <= fld || fn == 3'd3;
		big <= fld ? 1'b0 : a[7] ? a[6:5] != 2'b11 || a[4:0] == 5'd0 : a[6:5] != 2'b00;
		case (rl[1:0])
		2'd0: r1 <= b; 2'd1: r1 <= {b[30:0], b[31]}; 2'd2: r1 <= {b[29:0], b[31:30]}; default: r1 <= {b[28:0], b[31:29]};
		endcase
		dif <= b ^ {32{b[31]}};
		case (k[4:2])
		3'd0: r2 <= r1;                     3'd1: r2 <= {r1[27:0], r1[31:28]};
		3'd2: r2 <= {r1[23:0], r1[31:24]};  3'd3: r2 <= {r1[19:0], r1[31:20]};
		3'd4: r2 <= {r1[15:0], r1[31:16]};  3'd5: r2 <= {r1[11:0], r1[31:12]};
		3'd6: r2 <= {r1[7:0], r1[31:8]};    default: r2 <= {r1[3:0], r1[31:4]};
		endcase
		m <= all ? 32'hffffffff : right ? ~ones : ones;
		hm <= big ? 32'hffffffff : top;
	end

	// ----------------------------------------------------------- results
	reg  [31:0] dq;
	reg         dov, vq;
	assign      prd = p[31:0];
	assign      v = f == 3'd1 ? p[63:32] != {32{p[31]}} : vq;
	assign      res = f == 3'd2 ? dq : f == 3'd3 && big ? {32{right && sgn}} :
	                  fs ? (r2 & m) | {32{right && sgn}} & ~m : r2;
	always @(posedge clk) begin
		st <= {st[5:0], go};
		if (go) begin f <= fn; dz <= 1'b0; end
		if (f == 3'd2) begin
			if (st[0]) begin
				q <= b[31] ? 32'd0 - b : b; d <= a[31] ? 32'd0 - a : a; qn <= a[31] ^ b[31];
				r <= 32'd0; cnt <= 5'd31; skp <= a != 32'd0; dz <= a == 32'd0; st[1] <= 1'b0;
			end
			if (skp) begin q <= q << {zb, 3'd0}; cnt <= 5'd31 - {zb, 3'd0}; skp <= 1'b0; run <= 1'b1; end
			if (run) begin
				q <= {q[30:0], !t[32]}; r <= t[32] ? {r[30:0], q[31]} : t[31:0];
				cnt <= cnt - 5'd1;
				if (cnt == 5'd0) begin run <= 1'b0; st[2] <= 1'b1; end
			end
			if (st[3]) done <= 1'b1;
		end else if (f[2] && f[1:0] != 2'd0 && st[0] && bad) begin dz <= 1'b1; st[1] <= 1'b0; end
		else if (st[1]) done <= 1'b1;
		dq <= qn ? 32'd0 - q : q; dov <= !qn && q[31];
		vq <= f == 3'd2 ? dov :
		     f == 3'd3 && !right && (big ? sgn || dif != 32'd0 : (dif & hm) != 32'd0);
		if (take) done <= 1'b0;
		if (rst) begin st <= 7'd0; run <= 1'b0; skp <= 1'b0; done <= 1'b0; dz <= 1'b0; end
	end
endmodule
`default_nettype wire
