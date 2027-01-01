// The fast pipeline.
//
//   fe_fetch -> fe_walk -> D0 -> D1 -> D2 -> fx_load (4 clocks) -> T4 -> fx_int
//                          |     |                 ^____________|
//                     predict  base, index       retry ring
//
// Every operand component is a token. All tokens go through the load path in
// order, also the ones without a memory operand: immediates and addresses
// come out as the computed address. At T4 a token hands its operand to fx_int;
// the last one of an instruction starts it.
//
// A token that cannot go on at T4 (cache miss, a store still on its way,
// a pointer to follow, data across two quadwords) goes round the load path again with the ones behind it.
//
// Two register files: D1's own copy takes autoincrements early; the real one
// in fx_int changes only as instructions complete. What this pipeline cannot
// run is handed over with the state before that instruction (slow_req).
`default_nettype none
module fx_core (
	input  wire         clk,
	input  wire         rst,
	input  wire         mapen,
	input  wire   [1:0] mode, pmode,       // the present and the previous mode
	input  wire   [9:0] mem_mb,            // megabytes of memory
	input  wire   [3:0] psw,               // trap enables: DV, FU, IV, T
	input  wire         irq,               // stop before the next instruction
	// interrupts: the highest request pending, now and when slow_done comes; the
	// priority as completed instructions left it, taken over with slow_done
	input  wire   [4:0] irl,
	input  wire   [4:0] slow_ipl,
	output reg    [4:0] ipl,
	// what MFPR reads here besides IPL. SSP and the stack pointers not in use change
	// only while the other CPU runs; the interval timer's count at any time
	input  wire         is,                // on the interrupt stack
	input  wire  [31:0] ksp, ssp, isp, icr,
	input  wire   [1:0] slow,              // the model's speed, fx_pace
	input  wire         dev,               // a reference to a device is under way
	output wire         slow_hold,         // the other CPU's references wait
	input  wire         slow_held,         // one does
	input  wire         tb_clr,
	input  wire         ic_flush,

	// the microcoded CPU: runs from slow_pc until slow_done
	output reg          slow_req,
	output reg   [31:0] slow_pc,
	output reg          slow_fpd,          // stopped half way: PSL<FPD>, and R0 to R5 say where
	output wire   [3:0] slow_cc,
	input  wire         slow_done,
	input  wire  [31:0] slow_npc,
	input  wire         h_we,              // its register results
	input  wire   [3:0] h_rd,
	input  wire  [31:0] h_d,
	input  wire         h_ccwe,
	input  wire   [3:0] h_cc,
	output wire [511:0] regs,
	output wire  [14:0] r_wr,              // those changing now, but for h_we
	output wire   [3:0] cc,

	// instruction lines, by virtual address. Fetching runs ahead: only RAM and
	// ROM may be read for it, anything else is answered with im_bad.
	output wire         im_req,
	output wire  [27:0] im_va,
	input  wire         im_ack, im_bad,
	input  wire [127:0] im_d,
	input  wire   [1:0] im_lim,            // the outermost mode that may read it
	// a translation, or a missing cache quadword (by physical address). dm_fail
	// comes with dm_done; a quadword that could not be read is not written.
	output reg          tm_req,
	output reg          dm_req,
	output reg          dm_wr,
	output reg   [31:0] dm_va,
	output reg   [29:0] dm_pa,
	input  wire         dm_done, dm_fail,
	input  wire         tb_we,
	input  wire  [22:0] tb_vpn,
	input  wire  [25:0] tb_pte,
	input  wire         f_we,              // cache fill
	input  wire  [26:0] f_qa,
	input  wire  [63:0] f_d,
	input  wire         f_clr,             // memory changed: forget the entry at index f_qa;
	                                       // in order with fills, never in one clock with f_we
	// stores to memory
	output wire         s_valid,
	output wire  [26:0] s_qa,
	output wire  [63:0] s_d,
	output wire   [7:0] s_be,
	input  wire         s_ready,
`ifdef CHECK
	output reg   [31:0] retire_pc,
`endif

	output reg          retire             // an instruction has completed
);
	`include "fe_optags.svh"
	`include "fx_ctl.svh"
	localparam [2:0] R_A = 1, R_B = 2, R_M = 3, R_W = 4, R_AD = 5, R_J = 6, R_H = 7;

	typedef struct packed {
		logic       v, punt, last, fire;
		logic [2:0] role;
		logic       isreg;                 // operand is register rn
		logic [3:0] rn;
		logic       rd, wr;                // memory access
		logic       ptr;                   // reads a pointer first
		logic       ptx;                   // ... and adds an index to it
	logic       sf;                    // RET: SP and FP were predicted
		logic       x2;                    // reads the second half of data across quadwords
		logic       x, xdec;               // autoincrement, -decrement of rn
		logic [3:0] xsz;
		logic [1:0] sz;
		logic [7:0] op;
		logic       br, pred;
		logic [7:0] bh;
		logic       bb;                    // backwards
		logic [1:0] bc;
		logic [3:0] k;                     // part of CALLS or RET, below
		logic [3:0] rs;                    // its register
		logic       p2;                    // two registers, a quadword
		logic       kb;                    // store: the upper half is kv, else rs2
		logic [3:0] rs2;
		logic       fr;                    // the last one: writes FP, for CALLS AP too
		logic       nolog, al, cm;         // al: align rn; cm: reads the entry mask
		logic       pm;                    // the mask was predicted
		logic [4:0] bi;                    // BBS to BBCC: the bit
		logic [2:0] ip;                    // where its instruction's PC is kept
		logic       dw, pw;                // from D2 on: will write registers dn, rs2, not predicted
		logic [3:0] dn;
	} tok_t;

	localparam [3:0] K_REG = 1, K_PC = 2, K_MW = 3, K_Z = 4,   // store rs, return PC, mask word, 0
	                 K_VAL = 5, K_ADJ = 7,                     // rs = operand, rs = past the arguments
	                 K_CPL = 9,                                // the new FP, kept until the end
	                 K_ARG = 8,                                // store the argument count
	                 K_STR = 10,                               // strings: load or store a quadword
	                 K_CMP = 11,                               // CMPC3: load the other string's, compare; LOCC, SKPC: the character
	                 K_CSE = 12,                               // CASE: load the displacement
	                 K_PRB = 13;                               // PROBE: may the address be used; its value is 1 or 0
	function opctl_bt(input [7:0] o); opctl_bt = o[7:3] == 5'b11100 && o[2:1] != 2'b11; endfunction   // but for BBSSI, BBCCI
	function casop(input [7:0] o); casop = o == 8'h8f || o == 8'haf || o == 8'hcf; endfunction
	function prbop(input [7:0] o); prbop = o[7:1] == 7'h06; endfunction
	function strop(input [7:0] o); strop = prbop(o) || o == 8'h28 || o == 8'h29 || o[7:1] == 7'h16 || o[7:1] == 7'h1d || casop(o); endfunction
	function kd(input tok_t t); kd = t.k == K_VAL || t.k == K_ADJ || t.k == K_CPL; endfunction
	function pl(input tok_t t); pl = t.p2 && !t.wr; endfunction   // writes two registers

	// used before the part they belong to
	tok_t       t1, d2, r1, r2, r3, t4;    // D1, D2, the load clocks, T4
	wire [31:0] ar [0:15];                 // D1's register copy
	wire [31:0] ab;                        // base read from it
	wire        acc0, d1_go;               // D0 takes a component; D1 passes on
	(* keep *) wire d1_take;               // D1 is free
	wire        use4, fire;                // T4 takes an operand, starts an instruction
	wire [31:0] val, val2, l_data, l_hi, ixs;
	wire  [3:0] drn;
	reg         t4_adj;                    // RET's argument count
	// MOVQ, CLRQ: source, destination; a store in two halves: the first, the second
	reg         t4_qs, t4_qd, t4_q1, t4_q2;
	wire        stx;                       // the first half is stored
	reg         md4;                       // waits for fx_md
	reg         t4_em, t4_em2, t4_ev, t4_dn;   // writes the address copy, twice, with the operand; writes a register
	reg         cnl;                       // CALLS: the count is a literal
	reg         slow_st;                   // a hand-over is under way
	reg  [31:0] kv, d0_tgt, rpc, cix, clm;
	reg   [5:0] bpos;
	reg   [3:0] pc12;
	reg   [2:0] c4_md;
	reg   [7:0] e_bm, w_bm;                // strings store parts of quadwords

	wire        rot;                       // T4 goes round again
	(* keep *) wire rot1;                  // a copy for D1
	reg         t4v;                       // T4 holds a token in its turn
	reg         e_fr;                      // the last of a CALLS or RET is in execute
	wire        sthn, st_a, st_b;
	reg         kill;                      // drop everything before execute
	reg         mis;
	reg         ar_copy;
	reg         xredir;                    // from T4, a wrong branch, a hand-over
	reg  [31:0] xredir_pc;
	wire        redir;
	wire [31:0] redir_pc;

	// -------------------------------------------------- fetch and walk
	wire         f_ready, f_valid, f_bad, f_tk, f_bop, f_cal;
	wire  [27:0] f_va;
	wire   [3:0] f_bo;
	wire  [31:0] f_to;
	reg          b_we, b_set, b_op, b_cal;
	reg   [31:0] b_pc;
	wire [127:0] f_data;
	fe_fetch fetch (
		.clk(clk), .rst(rst), .flush(ic_flush), .redir(redir), .redir_pc(redir_pc),
		.f_ready(f_ready), .f_valid(f_valid), .f_data(f_data), .f_bad(f_bad),
		.f_va(f_va), .f_tk(f_tk), .f_bo(f_bo), .f_bop(f_bop), .f_to(f_to), .f_cal(f_cal),
		.b_we(b_we), .b_set(b_set), .b_pc(b_pc), .b_tgt(d0_tgt), .b_op(b_op), .b_cal(b_cal),
		.im_req(im_req), .im_va(im_va), .im_ack(im_ack), .im_bad(im_bad), .im_d(im_d), .im_lim(im_lim), .mode(mode));

	wire        w_stall, o_valid, o_first, o_last, o_slow, o_bad, o_tk, o_spec, o_index, o_imm, o_disp;
	wire  [1:0] o_immq;
	wire  [2:0] o_num, o_len;
	wire  [7:0] op, o_op, o_sb;            // op: also of the components after the first
	wire [31:0] o_data, o_pc, o_to;
	wire        pause, f_want;
	fe_walk walk (
		.clk(clk), .rst(rst), .redir(redir), .redir_pc(redir_pc),
		.pause(pause), .f_want(f_want), .f_ready(f_ready), .f_valid(f_valid), .f_data(f_data), .f_bad(f_bad),
		.f_va(f_va), .f_tk(f_tk), .f_bo(f_bo), .f_bop(f_bop), .f_to(f_to), .f_cal(f_cal),
		.o_stall(w_stall), .o_valid(o_valid), .o_first(o_first), .o_last(o_last), .o_slow(o_slow),
		.o_bad(o_bad), .o_tk(o_tk), .o_to(o_to), .o_spec(o_spec), .o_index(o_index), .o_imm(o_imm), .o_disp(o_disp),
		.o_immq(o_immq), .o_num(o_num), .o_op(o_op), .o_cop(op), .o_sb(o_sb), .o_data(o_data), .o_pc(o_pc), .o_len(o_len));

	// -------------------------------------------------- D0: decode, predict
	reg         dead;                      // ignore the walker until redirected
	reg         psh;                       // a push follows the last operand
	reg         psa;                       // ... after the return address
	reg  [31:0] ra_pc;
	reg   [2:0] ra_len;
	wire        hold0;                     // tokens come from here, not the walker
	reg         ixp;                       // an index prefix came before
	reg   [7:0] op_q;
	reg         d0_redir;
	reg   [2:0] ipn;                       // PC slot of this instruction
	reg  [31:0] ipc [0:7];
	// branch history: the counter, exclusive or its first value (backwards: 2, forwards: 1)
	wire  [1:0] bhq;

	ctl_t       c0;
	assign      c0 = opctl(op);
	wire  [7:0] osz = opsize(op);
	wire  [1:0] sz = o_num == 3'd0 ? osz[1:0] : o_num == 3'd1 ? osz[3:2] : o_num == 3'd2 ? osz[5:4] : o_num[2] ? 2'd0 : osz[7:6];
	wire  [2:0] role = o_num == 3'd0 ? c0.r0 : o_num == 3'd1 ? c0.r1 : o_num == 3'd2 ? c0.r2 : o_num[2] ? R_AD : c0.r3;
	wire  [3:0] md = o_sb[7:4], rn = o_sb[3:0];
	wire        lit = md < 4'd4, isr = md == 4'd5, pcr = rn == 4'd15;
	wire        m8f = o_spec && o_sb == 8'h8f, m9f = o_sb == 8'h9f;
	wire        disp1 = md[3:1] == 3'b101, disp2 = md[3:1] == 3'b110, disp4 = md[3:1] == 3'b111;
	wire        dmode = disp1 || disp2 || disp4;
	wire [31:0] sx1 = {{24{o_data[7]}}, o_data[7:0]}, sx2 = {{16{o_data[15]}}, o_data[15:0]};
	wire        isbr = op[7:1] == 7'b0001000 || op == 8'h11 || op == 8'h30 || op == 8'h31;   // always taken
	wire        bdw = op == 8'h30 || op == 8'h31;
	wire [31:0] bsx = bdw ? sx2 : sx1;
	wire        isrsb = op == 8'h05, isret = op == 8'h04, iscal = op == 8'hfb;
	wire        ismov = strop(op), iscse = casop(op);
	wire        qcmp = op_q == 8'h29, qcse = casop(op_q), qmc5 = op_q == 8'h2c, qcm5 = op_q == 8'h2d, qloc = op_q[7:1] == 7'h1d, qprb = prbop(op_q);    // the one held
	wire        cbr = o_disp && c0.bk != 4'd0;
	wire  [7:0] bhi = o_pc[7:0] ^ {4'b0, o_pc[11:8]};
	wire  [1:0] bhr;
	wire  [1:0] bhc = bhr ^ {o_data[7], !o_data[7]};
	wire        ptaken = bhc[1];
	reg         bf_v;                      // the entry written last
	reg   [7:0] bf_a;
	reg   [1:0] bf_d;
	assign      bhr = bf_v && bf_a == bhi ? bf_d : bhq;
	// Displacement, and what else counts from it: the length if from the PC, the
	// byte a bit is in, 4 from SP if CALLS has stored its count.
	reg         opcal, opbt, opvf;         // op_q is CALLS, one of BBS to BBCC, a bit field
	// A field in memory: position and size are literals. vsc: what to load,
	// from the byte it begins in. Too long a one is found at T4.
	reg         vlp, vok;
	reg   [1:0] vsc;
	wire  [6:0] vend = {1'b0, o_sb[5:0]} + {4'd0, bpos[2:0]};
	wire        vbase = opvf && o_num == 3'd2;
	wire [31:0] dbig = !o_spec ? bsx : disp1 ? sx1 : disp2 ? sx2 : disp4 || m9f ? o_data : 32'd0;
	wire  [2:0] dsml = !o_spec || dmode && pcr ? o_len : opcal && cnl && !o_first && rn == 4'd14 ? 3'd4 : 3'd0;
	wire  [2:0] dbyt = o_spec && (opbt && o_num[0] || vbase) ? bpos[5:3] : 3'd0;
	wire  [3:0] dadd = {1'b0, dsml} + {1'b0, dbyt};
	wire [31:0] dsum = dbig + {28'd0, dadd};
	wire        mrole = role == R_M || role == R_W;
	wire        inln = {1'b0, o_pc[3:0]} + {2'b00, o_len} <= 5'd16;   // ends within its line
	wire        arole = role == R_AD || role == R_J;

	// MFPR and MTPR name their register in a literal
	wire        opmf = op == 8'hdb && o_num == 3'd0, opmt = op == 8'hda && o_num == 3'd1;
	reg         mfsp;                      // this MFPR reads KSP or ISP
	wire        mfok = o_sb[5:0] == 6'h00 || o_sb[5:0] == 6'h02 || o_sb[5:0] == 6'h04 ||     // KSP, SSP, ISP
	                   o_sb[5:0] == 6'h12 || o_sb[5:0] == 6'h1a || o_sb[5:0] == 6'h38;       // IPL, ICR, MAPEN
	// BBS, BBC with the position in a register: on memory bits 31:3 of it go to the
	// address like an index and 2:0 choose the bit; on a register it must be below 32
	wire        bpr = c0.bt && o_num == 3'd0 && !o_disp && o_spec && isr && !pcr;
	// ... in memory: loaded into the address copy's register 15, then used the same way
	wire        bpm = c0.bt && o_num == 3'd0 && !o_disp && o_spec && !lit && !isr && !m8f && !o_index;
	reg         bpp;                       // it is on its way, its use comes next
	reg         bpu;                       // this one's was no literal
	// the mask of PUSHR and POPR: a literal or an immediate, without SP
	wire        opmk = op[7:1] == 7'h5d;
	wire [14:0] mski = o_imm ? o_data[14:0] : {9'd0, o_sb[5:0]};
	wire        badop = o_slow || o_bad || !c0.run || (opmf || opmt) && (mode != 2'd0 || !(o_spec && lit && (opmf ? mfok : o_sb[5:0] == 6'h12))) || (psw[1] && c0.arith) || (psw != 4'd0 && (isret || iscal)) || psw[0] ||
	                    // the count goes where its pointer was: not again after that
	                    (iscal && o_num == 3'd0 && o_spec && md == 4'd9 && rn == 4'd14) ||
	                    (iscal && role == R_J && (ixp || md == 4'd7 || md == 4'd8 || md == 4'd9 && !pcr)) ||
	                    (vbase && !isr && !o_index && (!vok || lit || md == 4'd7 || md == 4'd8 || md == 4'd9 && !m9f || dmode && md[0])) ||
	                    (c0.fd && o_spec && lit) || prbop(op) && !mapen ||
	                    (opmk && (o_spec && !lit && !m8f || o_last && mski[14])) ||
	                    (c0.q && o_spec && isr && rn > 4'd10) ||
	                    // bit position a literal, inside the register, or a register; plain addresses
	                    (c0.bt && o_num == 3'd0 && !o_disp && !(o_spec && (lit || o_index) || bpr || bpm)) ||
	                    (c0.bt && o_num == 3'd1 && !o_disp && bpu && o_index) ||
	                    (c0.bt && o_num == 3'd1 && !o_disp && (lit || isr && bpos[5] || md == 4'd7 || md == 4'd8 || md == 4'd9 && !m9f ||
	                     dmode && md[0] && !bpu)) ||
	                    (o_imm && (mrole || arole || ixp)) ||
	                    (o_spec && !m8f && (
	                       (lit && (mrole || arole || o_index || ixp)) ||
	                       (isr && (arole || pcr || ixp)) ||
	                       (o_index && (pcr || ixp)) ||
	                       (pcr && (md == 4'd6 || md == 4'd7)) ||
	                       (ixp && ((md == 4'd7 || md == 4'd8 || md == 4'd9) && !pcr || dmode && md[0] && o_num[2])) ||
	                       (c0.aob && role == R_M && !isr)));

	// CALLS and RET: the tokens after the operands
	//   CALLS  count (a literal one comes first of all), then registers, PC, FP, AP, mask word, 0 as quadwords
	//   RET    mask word, AP and FP, argument count, registers
	localparam [4:0] Q_NO = 0, Q_ARG = 1, Q_CWT = 2, Q_PSH = 3, Q_RMK = 4, Q_RWT = 5, Q_RAF = 6, Q_RFL = 7, Q_RSP = 8, Q_RRG = 9,
	                 Q_SWT = 10, Q_SL = 11, Q_SS = 12, Q_SR = 13,    // strings: wait, load, store, registers
	                 Q_CM = 14, Q_CW = 15, Q_CF = 16, Q_CS = 17, Q_CG = 18,  // CMPC3: compare, wait; find the byte, add; CASE
	                 Q_PR = 19, Q_PO = 20,    // PUSHR, POPR
	                 Q_PF = 21, Q_PL = 22,    // PROBE: the first byte, the last
	                 Q_CX = 23;               // CMPC5: the shorter string's end
	reg   [4:0] cq;
	reg   [2:0] fx;                        // CALLS: next of PC, FP, AP, mask word, 0
	reg         fst, snd;                  // the first, the second push
	assign      hold0 = psh || bpp || cq != Q_NO;
	reg  [31:0] cmask;                     // entry mask, or the frame's mask word
	reg         mv;                        // it has arrived
	reg         mbad;
	reg  [13:0] ml;                        // registers left
	reg   [6:0] off;                       // offset in the frame
	wire  [6:0] soff = 7'd20 + {1'b0, pc12, 2'b00};   // of its end
	reg   [3:0] hi, lo, hi2, lo2;          // highest, lowest, and the ones next to them
	reg  [13:0] mh, mo;                    // without hi, lo
	// Mask and target are predicted: for CALLS what its call site found last time
	// (if it was the same twice), for RET what its CALLS stored. The fetcher may have
	// followed the call to elsewhere: then that is the target predicted. The real ones
	// are compared at T4; if they differ the other CPU runs the instruction.
	(* ramstyle = "M10K, no_rw_check" *) reg [56:0] em_t [0:255];    // { target, same twice, tag, mask }
	reg  [11:0] pmask;
	reg  [11:0] emtag;                     // read with the first specifier, used with the second
	reg         pmt;                       // the entry is this site's
	reg  [31:0] ptgt;
	reg  [56:0] emq;
	reg         emw;                       // read while written: not to be used
	wire        emt = emq[23:12] == emtag && !emw, emhit = emt && emq[24];
	reg         ppm;                       // this CALLS or RET has a prediction
	reg   [2:0] rp, crp;                   // next free; as of completed instructions
	reg   [3:0] rdep, crdep;
	wire [45:0] rsq;                       // { return PC, SP<1:0>, mask }
	// the caller's FP and SP, for the address registers when RET leaves
	wire [63:0] rfq;
	reg   [7:0] rfk;                       // the count was a literal
	reg         rfg;                       // the entry taken off is read a clock later
	reg  [31:0] pfp, psp, spc;
	reg         psok, frbad, spbad;
	reg   [5:0] cn;
	reg   [2:0] d1_rp;
	reg         mwrong;
	// What a CALLS or RET needs at T4, by PC slot, as the next one may have
	// begun: { known, entry mask's address, mask, frame mask word, return PC }
	wire [108:0] ctq;
	wire [63:0] ftq;                       // { FP, SP } after RET
	wire  [1:0] spq;                       // SP<1:0> before CALLS
	fx_lram #(.W(109), .A(3)) ct (.clk(clk), .we(1'b1), .wa(ipn), .d({pmt, ptgt - 32'd2, pmask, cmask, rpc}), .ra(r3.ip), .q(ctq));
	fx_lram #(.W(64), .A(3)) ft (.clk(clk), .we(1'b1), .wa(ipn), .d({pfp, psp}), .ra(t4.ip), .q(ftq));
	fx_lram #(.W(2), .A(3)) spt (.clk(clk), .we(d1_go && t1.al), .wa(t1.ip), .d(ab[1:0]), .ra(r3.ip), .q(spq));
	reg         pmt4;
	reg  [11:0] pmask4;
	reg  [31:0] pment4, cmask4, pfpe, pspe;
	always @(posedge clk) begin
		{pmt4, pment4, pmask4, cmask4} <= ctq[108:32];
		{pfpe, pspe} <= ftq;
	end
	wire [31:0] int_a, int_b;
	// a + b + 1 == pspe without a carry chain
	wire [31:0] spmaj = (int_a & int_b) | ((int_a | int_b) & ~pspe);
	reg         e_adj, e_sf, w_sf;
	wire [31:0] rpq;                       // return PC predicted, by PC slot
	fx_lram #(.W(32), .A(3)) rpv (.clk(clk), .we(acc0 && o_first), .wa(ipn + 3'd1), .d(rsq[45:14]), .ra(r3.ip), .q(rpq));
	wire        rpred = isret && rdep != 4'd0;
	integer     n;
	always @* begin
		hi = 4'd0; lo = 4'd0; pc12 = 4'd0;
		for (n = 16; n < 28; n = n + 1) pc12 = pc12 + {3'd0, cmask[n]};
		for (n = 0; n < 14; n = n + 1) if (ml[n]) hi = n[3:0];
		for (n = 13; n >= 0; n = n - 1) if (ml[n]) lo = n[3:0];
		mh = ml; mh[hi] = 1'b0; mo = ml & (ml - 14'd1);
		hi2 = 4'd0; lo2 = 4'd0;
		for (n = 0; n < 14; n = n + 1) if (mh[n]) hi2 = n[3:0];
		for (n = 13; n >= 0; n = n - 1) if (mo[n]) lo2 = n[3:0];
	end
	// Two at a time once the address is a multiple of 8. The one before has
	// left D1 or is there now, so the address copy tells.
	wire        two = cq == Q_PSH || cq == Q_PR ? !fst && (!snd || ar[14][2]) && !(ml == 14'd0 && fx == 3'd4) && !(cq == Q_PR && mh == 14'd0)
	                              : mo != 14'd0 && (off[2] == ar[15][2]) && ar[15][1:0] == 2'd0;
	wire        pdone = ml == 14'd0 && (fx == 3'd4 || two && fx == 3'd3);
	wire        rdone = ml == 14'd0 || (two ? (mo & (mo - 14'd1)) == 14'd0 : mo == 14'd0);
	wire        prdone = mh == 14'd0 || two && (mh & (mh - 14'd1)) == 14'd0;
	wire        afp = ar[15][2:0] == 3'd0;  // AP and FP in one quadword
	wire        cgo = cq != Q_NO && d1_take;
	// MOVC3: operands as T4 sees them, then the addresses of the next piece.
	// Overlapping ones and those of more than 4096 bytes go to the other CPU. LOCC and
	// SKPC may be of any length. CMPC5: the shorter string is taken as the first, with
	// fill behind it like MOVC5's source.
	reg  [15:0] sl, s0;                    // length; of the source
	reg   [7:0] sch;                       // MOVC5's fill, LOCC's character
	reg  [31:0] ss, sd;
	reg   [1:0] pm;                        // PROBE: the mode
	reg         sv, sv1, sv2, sv3, sbad;       // captured, and clocks since
	reg   [2:0] sr;
	reg         swp;                       // CMPC5: the strings have changed places
	wire        srl = sr == (qloc ? 3'd1 : qcmp ? 3'd2 : 3'd3);
	wire [31:0] sds = sd - ss, sdn = ss - sd;
	reg         nd1, slz;                  // nd is 1, sl is 0
	reg         fo;                        // only fill is left: no more loads
	wire [12:0] se = {10'd0, sd[2:0]} + s0[12:0];   // end of the source in the second string's quadwords
	reg   [9:0] nc;                        // full quadwords before it
	reg   [3:0] srcb;                      // source bytes in the next one
	reg   [7:0] fm;                        // and as a mask, for the token at T4
	// Aligned quadwords: the second string's as they lie, the first's shifted to
	// match. Its bytes outside the string are masked at both ends.
	//   s1 ....abcd efgh....      prime loads ....abcd, then each store or
	//   s2 ..abcdef gh......      compare has one load before it
	reg  [28:0] qs, qd;                    // next quadword of each
	reg  [13:0] ns, nd;                    // left of each
	reg         prime, shd;                // load once more first; first of s2
	reg   [2:0] rot8;
	wire [16:0] es = {14'd0, ss[2:0]} + {1'b0, s0} + 17'd7, ed = {14'd0, sd[2:0]} + {1'b0, sl} + 17'd7;
	reg   [7:0] hm, tm;                    // bytes wanted of the first, the last
	reg  [63:0] p1, fq;                    // loaded last; shifted
	wire [63:0] lq = {l_hi, l_data};
	reg  [63:0] fn;
	integer     fb, fg;
	always @* for (fb = 0; fb < 8; fb = fb + 1)
		fn[8*fb +: 8] = rot8 == 3'd0 || fb + rot8 > 7 ? lq[8*((fb + rot8) & 7) +: 8] : p1[8*((fb + rot8) & 7) +: 8];
	always @(posedge clk) begin
		if (use4 && t4.k == K_STR && !t4.wr) begin
			p1 <= lq;
			for (fg = 0; fg < 8; fg = fg + 1) fq[8*fg +: 8] <= fm[fg] ? fn[8*fg +: 8] : sch;
		end
		// the strings before have used theirs once sv is set
		if (cq == Q_SWT && sv && (qmc5 || qcm5 || qloc)) fq <= {8{sch}};
		fm <= r3.rs[3] ? 8'hff : ~(8'hff << r3.rs[2:0]);
	end
	wire  [7:0] bm = (t4.rs[0] ? hm : 8'hff) & (t4.rs[1] ? tm : 8'hff);
	// CMPC3: the first quadword that differs, held. LOCC and SKPC compare with the
	// character, eight times; LOCC looks for a byte that does not differ.
	reg  [63:0] cx, cy;
	reg         cv, cl, cne, cend;
	reg  [12:0] cn8;                       // equal ones before it
	wire [63:0] cxs = cx ^ cy;
	reg   [2:0] cj;
	integer     fc;
	always @* begin cj = 3'd0; for (fc = 7; fc >= 0; fc = fc - 1) if (cx[8*fc +: 8] != 8'd0) cj = fc[2:0]; end
	wire  [7:0] cxb = cxs[8*cj +: 8], cyb = cy[8*cj +: 8];
	reg  [15:0] ci, cs;                    // equal bytes, the rest
	reg  [15:0] cs1;                       // CMPC5: the rest of the shorter string
	reg         cgt;                       // ... which has ended before
	wire        swg = qcse || qcm5 ? sv3 : sv1;    // the operands are ready
	reg         csd;                       // CASE: the signs of selector - base and limit differ
	reg  [31:0] c1, c2;
	reg  [16:0] slm;                       // PROBE: length - 1
	wire [31:0] c2a = cq == Q_CG ? {16'd0, ci} : qprb ? {{15{slm[16]}}, slm} : {16'd0, sl};
	reg   [3:0] ccq;                       // codes at the end
	integer     fd;
	always @(posedge clk) begin
		cv <= use4 && t4.k == K_CMP && !kill && !rst; cl <= t4.rs[1];
		if (!cne && !(cv && cx != 64'd0)) begin
			for (fd = 0; fd < 8; fd = fd + 1)
				cx[8*fd +: 8] <= (op_q == 8'h3a ? {7'd0, lq[8*fd +: 8] == fq[8*fd +: 8]} : lq[8*fd +: 8] ^ fq[8*fd +: 8]) & {8{bm[fd]}};
			cy <= lq;
		end
		if (cv && !cne) begin
			if (cx != 64'd0) cne <= 1'b1; else cn8 <= cn8 + 13'd1;
			if (cl || cx != 64'd0) cend <= 1'b1;
		end
		if (cq == Q_SWT) begin
			cne <= 1'b0; cend <= 1'b0; cn8 <= 13'd0;
			qs <= ss[31:3]; qd <= sd[31:3]; ns <= es[16:3]; nd <= ed[16:3]; nd1 <= ed[16:3] == 14'd1;
			nc <= se[12:3]; srcb <= se[12:3] != 10'd0 ? 4'd8 : {1'b0, se[2:0]}; fo <= s0 == 16'd0;
			prime <= ss[2:0] > sd[2:0]; shd <= 1'b1; rot8 <= ss[2:0] - sd[2:0];
			hm <= 8'hff << sd[2:0]; tm <= 8'hff >> (3'd0 - ed[2:0] - 3'd1);
			// by now the string instruction before has used its codes
			if (swg) ccq <= qmc5 ? {s0 != sl, s0 == sl, 1'b0, s0 != sl} : !qcse ? 4'b0100 : {(cix < clm) ^ csd, cix == clm, 1'b0, cix < clm};
		end
		if (d1_take && cq == Q_SL) begin
			qs <= qs + 29'd1; prime <= 1'b0;
			if (ns != 14'd0) ns <= ns - 14'd1;
			if (!prime) begin
				if (nc != 10'd0) nc <= nc - 10'd1;
				srcb <= nc == 10'd0 ? 4'd0 : nc == 10'd1 ? {1'b0, se[2:0]} : 4'd8; fo <= srcb == 4'd0;
			end
		end
		if (d1_take && (cq == Q_SS || cq == Q_CM)) begin qd <= qd + 29'd1; nd <= nd - 14'd1; nd1 <= nd == 14'd2; shd <= 1'b0; end
		if (cq == Q_SL || cq == Q_SS) begin cs <= 16'd0; cs1 <= 16'd0; end
		if (cq == Q_SL || cq == Q_SS || cq == Q_CG || cq == Q_CX && cgt) c1 <= ss + {16'd0, cq == Q_CG ? ci : s0};
		slm <= {1'b0, sl} - 17'd1;
		if (cq == Q_SWT || cq == Q_SL || cq == Q_SS || cq == Q_CG) c2 <= sd + c2a;
		if (cq == Q_CF) ci <= cne ? {cn8, cj} - {13'd0, sd[2:0]} : sl;
		if (cq == Q_CG) begin
			cs <= sl - ci; cs1 <= s0 - ci; cgt <= ci > s0;
			if (cne) ccq <= {!qloc && ($signed(cxb) < $signed(cyb)) != swp, 2'b00, !qloc && (cxb < cyb) != swp};
		end
		if (cq == Q_CX && cgt) cs1 <= 16'd0;
	end
	// CASE: selector - base, limit, both without the bytes above the operand's
	// size; the table behind the instruction
	reg  [31:0] ctab, cadr, cw;
	reg         cin, cgo2;
	wire        csb = op_q[6:5] == 2'd0, csw = op_q[6:5] == 2'd1;
	always @(posedge clk) begin
		if (acc0 && ismov && o_last) ctab <= o_pc + {29'd0, o_len};
		if (use4 && casop(t4.op) && t4.k == 4'd0 && t4.rs == 4'd2) begin
			clm <= val;
			if (csb) clm[15:8] <= 8'd0;
			if (csb || csw) clm[31:16] <= 16'd0;
		end
		cix <= ss - sd;
		if (csb) cix[15:8] <= 8'd0;
		if (csb || csw) cix[31:16] <= 16'd0;
		csd <= csb ? cix[7] ^ clm[7] : csw ? cix[15] ^ clm[15] : cix[31] ^ clm[31]; cin <= cix <= clm; cadr <= ctab + {cix[30:0], 1'b0};
		cgo2 <= use4 && t4.k == K_CSE && !kill && !rst;
		cw <= cin ? {{16{val[15]}}, val[15:0]} : {clm[30:0], 1'b0} + 32'd2;
	end
	always @(posedge clk) begin
		if (acc0 && o_spec && (c0.bt || c0.vf) && o_num == 3'd0) begin bpos <= lit ? o_sb[5:0] : 6'd0; vlp <= lit; bpu <= !lit; end
		if (acc0 && o_spec && o_num == 3'd1) begin
			vok <= lit && vlp; vsc <= vend <= 7'd8 ? 2'd0 : vend <= 7'd16 ? 2'd1 : 2'd2;
		end
		if (use4 && strop(t4.op) && t4.k == 4'd0) begin
			if (t4.rs == (t4.op[7:2] == 6'h0b ? 4'd3 : {3'd0, t4.op[4] || prbop(t4.op)})) sl <= val[15:0];
			if (t4.rs == 4'd0) s0 <= val[15:0];
			if (t4.rs == (t4.op[4] ? 4'd0 : 4'd2)) sch <= val[7:0];
			if (t4.rs == (t4.op[7] ? 4'd0 : t4.op[4] ? 4'd2 : 4'd1)) ss <= val;
			if (t4.rs == (t4.op[7] ? 4'd1 : t4.op[2] && t4.op[5] ? 4'd4 : 4'd2)) sd <= val;
			if (t4.rs == (!t4.op[7] && t4.op[2] && t4.op[5] ? 4'd4 : 4'd2)) begin sv <= 1'b1; swp <= 1'b0; end
			// the less privileged of the mode asked for and the previous one
			if (prbop(t4.op) && t4.rs == 4'd0) pm <= {val[1] || pmode[1], val[1] && val[0] || pmode[1] && pmode[0] || !val[1] && !pmode[1] && (val[0] || pmode[0])};
		end
		if (cq == Q_SWT && qcm5 && sv && !sv1 && s0 > sl) begin swp <= 1'b1; ss <= sd; sd <= ss; sl <= s0; s0 <= sl; end
		sv1 <= sv; sv2 <= sv1; sv3 <= sv2;
		slz <= sl == 16'd0;
		// too long, a source longer than the target, overlapping
		sbad <= !qcse && !qloc && !qprb && (sl[15:13] != 3'd0 || sl[12] && sl[11:0] != 12'd0 || s0 > sl && !qcm5) ||
		        (op_q == 8'h28 || qmc5 && s0 != 16'd0) && (sds[31:13] == 19'd0 && sds[12:0] < s0[12:0] || sdn[31:13] == 19'd0 && sdn[12:0] < sl[12:0]);
		if (cgo && cq == Q_SR) sr <= sr + 3'd1; else if (cq != Q_SR) sr <= 3'd0;
		if (cq == Q_SL || cq == Q_SS || cq == Q_CF || cq == Q_CS || cq == Q_PF || kill || rst) begin sv <= 1'b0; sv1 <= 1'b0; sv2 <= 1'b0; sv3 <= 1'b0; end
	end
	wire        cst = cq == Q_ARG || cq == Q_CWT, rst0 = cq == Q_RMK || cq == Q_RWT;
	wire        gs = cq == Q_RMK ? rdep != 4'd0 : ppm;               // predicted
	wire [31:0] nmask = !gs ? cmask : cst ? {20'd0, pmask} : {rsq[13:12], 2'b10, rsq[11:0], 16'd0};
	wire        mleave = cgo && (cst || rst0) && (gs || mv && (cq == Q_CWT || cq == Q_RWT));
	always @(posedge clk) begin
		if (cgo)
			case (cq)
			Q_ARG, Q_CWT, Q_RMK, Q_RWT: begin
				ml <= {2'b00, cst ? nmask[11:0] : nmask[27:16]}; off <= 7'd20; fx <= 3'd0; fst <= 1'b1; snd <= 1'b0;
				cq <= mleave ? (!gs && mbad ? Q_NO : cst ? Q_PSH : Q_RAF) : cst ? Q_CWT : Q_RWT;
			end
			Q_PSH: begin
				fst <= 1'b0; snd <= fst;
				if (ml == 14'd0) fx <= fx + (two ? 3'd2 : 3'd1);
				else if (two && mh == 14'd0) fx <= 3'd1;
				ml <= mh; if (two) ml[hi2] <= 1'b0;
				if (pdone) cq <= Q_NO;
			end
			Q_PR: begin
				fst <= 1'b0; snd <= fst; ml <= mh; if (two) ml[hi2] <= 1'b0;
				if (prdone) cq <= Q_NO;
			end
			Q_PF: cq <= Q_PL;
			Q_PL: cq <= Q_NO;
			Q_PO: begin fst <= 1'b0; ml <= mo; if (mo == 14'd0) cq <= Q_NO; end
			Q_SWT: if (swg) cq <= sbad ? Q_NO : qcse ? Q_CS : qprb ? Q_PF : slz ? Q_CF : qloc || qcm5 && fo ? Q_CM : fo ? Q_SS : Q_SL;
			Q_SL: if (!prime) cq <= qcmp || qcm5 ? Q_CM : Q_SS;
			Q_CM: cq <= cend || nd1 ? Q_CW : qloc || qcm5 && fo ? Q_CM : Q_SL;
			Q_CW: if (cend) cq <= Q_CF;
			Q_CF: cq <= Q_CG;
			Q_CG: cq <= qcm5 ? Q_CX : Q_SR;
			Q_CX: cq <= Q_SR;
			Q_CS: cq <= Q_NO;
			Q_SS: cq <= nd1 ? Q_SR : fo ? Q_SS : Q_SL;
			Q_SR: if (srl) cq <= Q_NO;
			Q_RAF: cq <= afp ? Q_RSP : Q_RFL;
			Q_RFL: cq <= Q_RSP;
			Q_RSP: cq <= ml == 14'd0 ? Q_NO : Q_RRG;
			Q_RRG: begin
				ml <= two ? mo & (mo - 14'd1) : mo; off <= off + (two ? 7'd8 : 7'd4);
				if (rdone) cq <= Q_NO;
			end
			default: ;
			endcase
		if (acc0 && !badop && iscal && o_last) begin
			cq <= !cnl ? Q_ARG : emhit ? Q_PSH : Q_CWT;
			ml <= {2'b00, emq[11:0]}; fx <= 3'd0; fst <= 1'b1; snd <= 1'b0;
		end
		if (acc0 && !badop && opmk && o_last) begin cq <= op[0] ? Q_PR : Q_PO; ml <= mski[13:0]; fst <= 1'b1; end
		if (acc0 && !badop && isret) cq <= Q_RMK;
		if (acc0 && !badop && ismov && o_last) cq <= Q_SWT;
		if (kill || rst) cq <= Q_NO;
	end

	tok_t       t0;
	reg         e0;                        // emit
	reg  [31:0] dsp0;
	reg         pcb0, zb0, ix0, bx0;       // base is the PC, zero; index prefix, or a bit position
	wire        have0 = o_valid && !dead && !redir && !d0_redir;
	always @* begin
		t0 = '0; e0 = 1'b0; dsp0 = 32'd0; pcb0 = 1'b0; zb0 = 1'b0; ix0 = 1'b0; bx0 = 1'b0;
		t0.op = hold0 ? op_q : op; t0.ip = ipn + {2'b0, o_first && !hold0}; t0.sz = sz; t0.role = role; t0.rn = rn; t0.bc = bhc; t0.bh = bhi; t0.bb = o_data[7];
		t0.xsz = {sz == 2'd3, sz == 2'd2, sz == 2'd1, sz == 2'd0};
		if (cq != Q_NO) begin
			e0 = 1'b1; t0.sz = 2'd2; t0.xsz = 4'd4; t0.rn = 4'd15; t0.role = 3'd0; t0.nolog = 1'b1; t0.rs = 4'd14;
			case (cq)
			Q_ARG: begin t0.rn = 4'd14; t0.role = R_W; t0.wr = 1'b1; t0.x = 1'b1; t0.xdec = 1'b1; t0.nolog = 1'b0; t0.fire = 1'b1; t0.k = K_ARG; end
			Q_CWT, Q_RWT: begin e0 = !ppm && mv && mbad; t0.punt = 1'b1; end
			Q_PSH: begin
				t0.rn = 4'd14; t0.role = R_W; t0.wr = 1'b1; t0.x = 1'b1; t0.xdec = 1'b1; t0.fire = 1'b1; t0.al = fst;
				t0.p2 = two; t0.fr = pdone; t0.last = pdone;
				if (two) begin t0.sz = 2'd3; t0.xsz = 4'd8; end
				// the upper longword, then the lower one
				t0.kb = ml == 14'd0 && (fx == 3'd0 || fx == 3'd3);
				t0.rs2 = ml != 14'd0 ? hi : fx == 3'd1 ? 4'd13 : 4'd12;
				if (two)
					case (ml == 14'd0 ? fx + 3'd1 : 3'd0)
					3'd1: t0.rs = 4'd13; 3'd2: t0.rs = 4'd12;
					default: t0.rs = hi2;
					endcase
				else t0.rs = t0.rs2;
				t0.k = ml != 14'd0 ? (two && mh == 14'd0 ? K_PC : K_REG)
				     : two ? (fx == 3'd2 ? K_MW : fx == 3'd3 ? K_Z : K_REG)
				     : fx == 3'd0 ? K_PC : fx == 3'd3 ? K_MW : fx == 3'd4 ? K_Z : K_REG;
			end
			// only the first step of SP is logged; without a register the other CPU runs it
			Q_PR: begin
				t0.rn = 4'd14; t0.role = R_W; t0.wr = 1'b1; t0.x = 1'b1; t0.xdec = 1'b1; t0.fire = 1'b1; t0.nolog = !fst; t0.punt = ml == 14'd0;
				t0.p2 = two; t0.last = prdone; t0.k = K_REG; t0.rs2 = hi; t0.rs = two ? hi2 : hi;
				if (two) begin t0.sz = 2'd3; t0.xsz = 4'd8; end
			end
			Q_PO: begin
				t0.rn = 4'd14; t0.role = R_AD; t0.rd = 1'b1; t0.x = 1'b1; t0.fire = 1'b1; t0.nolog = !fst; t0.punt = ml == 14'd0;
				t0.last = mo == 14'd0; t0.k = K_VAL; t0.rs = lo;
			end
			Q_RMK: begin t0.rd = 1'b1; dsp0 = 32'd4; t0.cm = 1'b1; t0.pm = rdep != 4'd0; end
			Q_RAF: begin
				t0.sf = psok; t0.role = R_AD; t0.rd = 1'b1; dsp0 = 32'd8; t0.fire = 1'b1; t0.k = K_VAL; t0.rs = 4'd12;
				t0.p2 = afp; t0.rs2 = 4'd13; if (afp) t0.sz = 2'd3;
				// CALLS: its count lies behind the saved registers, so they can be read.
				// CALLG: a fault there would find AP and SP changed
				t0.punt = !cmask[29] && ml != 14'd0;
			end
			Q_RFL: begin t0.sf = psok; t0.rd = 1'b1; dsp0 = 32'd12; t0.k = K_CPL; t0.rs = 4'd13; end
			Q_RSP: begin
				t0.sf = psok; t0.role = R_AD; t0.fire = 1'b1; dsp0 = {25'd0, soff} + {30'd0, cmask[31:30]};
				t0.k = cmask[29] ? K_ADJ : K_VAL; t0.rd = cmask[29]; t0.last = ml == 14'd0; t0.fr = ml == 14'd0; t0.pm = ppm;
			end
			Q_CW, Q_CF, Q_CG, Q_CX: e0 = 1'b0;
			Q_SWT: begin e0 = swg && sbad; t0.punt = 1'b1; end
			Q_SL: begin t0.rs = srcb; t0.rd = ns != 14'd0; zb0 = 1'b1; dsp0 = {qs, 3'd0}; t0.sz = 2'd3; t0.k = K_STR; end
			Q_CM: begin t0.rd = 1'b1; zb0 = 1'b1; dsp0 = {qd, 3'd0}; t0.sz = 2'd3; t0.k = K_CMP; t0.rs = {2'd0, nd1, shd}; end
			Q_CS: begin t0.rd = cin; zb0 = 1'b1; dsp0 = cadr; t0.sz = 2'd1; t0.k = K_CSE; t0.fire = 1'b1; t0.last = 1'b1; end
			Q_SS: begin t0.role = R_W; t0.wr = 1'b1; zb0 = 1'b1; dsp0 = {qd, 3'd0}; t0.sz = 2'd3; t0.p2 = 1'b1; t0.kb = 1'b1; t0.k = K_STR; t0.rs = {2'd0, nd1, shd}; t0.fire = 1'b1; end
			// BITL of the two answers
			Q_PF: begin t0.role = R_A; zb0 = 1'b1; dsp0 = {qd, 3'd0}; t0.k = K_PRB; end
			Q_PL: begin t0.role = R_B; zb0 = 1'b1; dsp0 = c2; t0.k = K_PRB; t0.fire = 1'b1; t0.last = 1'b1; end
			Q_SR: begin
				t0.role = R_AD; zb0 = 1'b1; t0.fire = 1'b1; t0.k = K_VAL; t0.last = srl;
				// R0 and R2, R1, R3, R4 and R5; the pairs get the same value. LOCC, SKPC: R0, R1;
				// CMPC5: R0, R1, R3, R2
				t0.p2 = !qcm5 && (sr == 3'd0 && !qloc || sr == 3'd3); t0.rs = sr == 3'd3 ? (qcm5 ? 4'd2 : 4'd4) : sr == 3'd2 ? 4'd3 : {3'd0, sr[0]}; t0.rs2 = sr == 3'd3 ? 4'd5 : 4'd2;
				dsp0 = sr == 3'd1 || sr == 3'd2 ? (sr[0] != swp ? c1 : c2) : sr[0] && !qcm5 ? 32'd0 : {16'd0, qcm5 && swp == sr[0] ? cs1 : cs};
			end
			default: begin                  // Q_RRG
				t0.sf = psok; t0.role = R_AD; t0.rd = 1'b1; dsp0 = {25'd0, off}; t0.fire = 1'b1; t0.k = K_VAL; t0.rs = lo;
				t0.p2 = two; t0.rs2 = lo2; if (two) t0.sz = 2'd3;
				t0.last = rdone; t0.fr = rdone; t0.pm = ppm;
			end
			endcase
		end else if (bpp) begin
			e0 = 1'b1; ix0 = 1'b1; bx0 = 1'b1; t0.rn = 4'd15; t0.role = 3'd0;
		end else if (psh) begin
			e0 = 1'b1;
			if (psa) begin t0.role = R_AD; pcb0 = 1'b1; dsp0 = {29'd0, ra_len}; end
			else begin t0.role = R_W; t0.rn = 4'd14; t0.x = 1'b1; t0.xdec = 1'b1; t0.wr = 1'b1;
			t0.sz = 2'd2; t0.xsz = 4'd4; t0.last = 1'b1; t0.fire = 1'b1; end
		end else if (have0) begin
			e0 = !m8f && !opmk && !(c0.bt && o_num == 3'd0 && !o_disp && lit) || badop;
			t0.last = o_last && !c0.push && !iscal && !isret && !ismov; t0.rs = {1'b0, o_num}; t0.bi = bpos[4:0]; t0.fire = t0.last;
			t0.punt = badop;
			if (o_imm) begin
				dsp0 = o_data; zb0 = 1'b1;
			end else if (o_index || bpr) begin
				ix0 = 1'b1; bx0 = bpr; t0.role = 3'd0;
			end else if (o_spec) begin
				t0.isreg = isr;
				if (lit) begin dsp0 = {26'd0, o_sb[5:0]}; zb0 = 1'b1; end
				else dsp0 = dsum;
				if (m9f) zb0 = 1'b1;
				if (dmode) begin
					pcb0 = pcr; t0.ptr = md[0];
				end
				t0.ptr = t0.ptr || (md == 4'd9 && !pcr); t0.ptx = ixp || c0.bt && bpu && o_num[0];
				t0.x = (md == 4'd7 || md == 4'd8 || md == 4'd9) && !pcr; t0.xdec = md == 4'd7;
				if (md == 4'd9 && !pcr) t0.xsz = 4'd4;
				t0.rd = !lit && !isr && (role == R_A || role == R_B || role == R_M || role == R_H);
				t0.wr = !isr && mrole;
				if (bpm) begin t0.k = K_VAL; t0.rs = 4'd15; t0.fire = 1'b1; end
				if (c0.aob && role == R_M) t0.fire = 1'b1;
				if (vbase && !isr) t0.sz = vsc;
				if (c0.bt && !isr) t0.bi = {2'd0, bpos[2:0]};
				if (iscal && role == R_J) begin t0.rd = 1'b1; t0.cm = 1'b1; t0.pm = emhit; t0.sz = 2'd1; t0.xsz = 4'd2; end
			end else if (cbr) begin
				t0.br = 1'b1; t0.pred = ptaken; pcb0 = 1'b1; t0.role = 3'd0;
				dsp0 = ptaken ? {29'd0, o_len} : dsum;   // where to go if wrong
			end else begin
				t0.role = 3'd0;
				if (isrsb) begin
					t0.role = R_J; t0.rd = 1'b1; t0.rn = 4'd14; t0.x = 1'b1; t0.sz = 2'd2; t0.xsz = 4'd4;
				end else if (isret) begin     // the return PC first
					t0.role = R_J; t0.rd = 1'b1; t0.rn = 4'd13; dsp0 = 32'd16; t0.sz = 2'd2; t0.pm = rpred;
				end else if (c0.push) begin   // BSB: the return address
					t0.role = R_AD; pcb0 = 1'b1; dsp0 = {29'd0, o_len};
				end
			end
			if (c0.q) begin
				t0.rs2 = rn + 4'd1; t0.p2 = o_spec && !o_index && role == R_W;
				if (o_immq == 2'd2) t0.role = R_B;
			end
			if (op == 8'hdb && o_num[0]) t0.kb = mfsp;
			if (opmf) begin t0.k = K_PC; t0.kb = !o_sb[4] || o_sb[3]; t0.rs2 = o_sb[4:1]; end    // kb: not IPL
			if (iscal && o_num == 3'd0 && o_spec && lit) begin
				dsp0 = 32'd0; zb0 = 1'b0; t0.rn = 4'd14; t0.role = R_W; t0.wr = 1'b1; t0.x = 1'b1; t0.xdec = 1'b1; t0.fire = 1'b1;
				t0.k = K_ARG; t0.kb = 1'b1; {t0.rs2, t0.bi} = {3'd0, o_sb[5:0]};
			end
			if (badop) begin t0.k = 4'd0; t0.last = 1'b1; t0.fire = 1'b0; t0.rd = 1'b0; t0.wr = 1'b0; t0.x = 1'b0; t0.ptr = 1'b0; t0.isreg = 1'b0; t0.br = 1'b0; t0.p2 = 1'b0; ix0 = 1'b0; bx0 = 1'b0; t0.role = 3'd0; end
		end
		t0.v = e0;
	end
	assign w_stall = !d1_take || hold0;
	assign acc0 = have0 && !w_stall;

	always @(posedge clk) begin
		d0_redir <= 1'b0;
		b_we <= 1'b0;
		// where a branch goes, or past one that was followed but should not be
		d0_tgt <= rpred ? rsq[45:14] : iscal && o_last ? emq[56:25] : o_pc + ((o_tk && !isbr) ? 32'd0 : bsx) + {29'd0, o_len};
		b_pc <= o_pc; b_op <= o_first; b_cal <= o_spec;
		if (psh && d1_take) begin psa <= 1'b0; if (!psa) psh <= 1'b0; end
		if (d1_take) bpp <= 1'b0;
		if (acc0) begin
			if (bpm && !badop) bpp <= 1'b1;
			if (o_first) begin op_q <= o_op; opcal <= o_op == 8'hfb; opbt <= opctl_bt(o_op); opvf <= o_op[7:2] == 6'b111011; ipn <= ipn + 3'd1; end
			if (!m8f) ixp <= o_index;
			if (o_last && (c0.push || iscal) && !badop) begin psh <= c0.push; psa <= c0.push && role == R_J && o_spec; ra_pc <= o_pc; ra_len <= o_len; end
			if (badop || (o_last && (role == R_J || isrsb || isret || iscse))) begin
				dead <= badop || !(iscal && emhit && o_tk); d0_redir <= !badop && (rpred || iscal && emhit && !o_tk);
				// a call that is predicted is followed next time
				b_we <= o_tk ? !(iscal && emhit) : iscal && emhit && inln; b_set <= !o_tk;
			end else if (o_spec && o_tk) begin dead <= 1'b1; d0_redir <= 1'b1; b_we <= 1'b1; b_set <= 1'b0; end
			else if (o_disp && (isbr || ptaken) != o_tk) begin
				dead <= 1'b1; d0_redir <= 1'b1;
				b_we <= inln || o_tk; b_set <= !o_tk;
			end
			if (o_bad) begin b_we <= 1'b1; b_set <= 1'b0; end
		end
		if (redir) begin dead <= 1'b0; ixp <= 1'b0; end
		if (kill && slow_st) dead <= 1'b1;
		if (rst) b_we <= 1'b0;
		if (kill || rst) begin psh <= 1'b0; bpp <= 1'b0; psa <= 1'b0; d0_redir <= 1'b0; ixp <= 1'b0; end
		if (rst) begin ipn <= 3'd0; dead <= 1'b1; end
	end
	always @(posedge clk) if (acc0 && o_first) begin ipc[ipn + 3'd1] <= o_pc; end
	always @(posedge clk) if (acc0 && opmf) mfsp <= !o_sb[4] && !o_sb[1];
`ifdef CHECK
	// At most six tokens are between D1 and T4 and every instruction has one, so
	// the oldest is six before the new one: its slot is free, with one to spare.
	// A hand-over mixes them up, but by then they are dead and its PC is taken.
	function old7(input tok_t t); old7 = t.v && 3'(ipn - t.ip) > 3'd5; endfunction
	always @(posedge clk) if (!rst && !slow_st && acc0 && o_first && (old7(t1) || old7(d2) || old7(r1) || old7(r2) || old7(r3) || old7(t4)))
		$fatal(1, "PC slot %0d taken too early", 3'(ipn + 3'd1));
`endif

	// -------------------------------------------------- D1: base and index
	reg  [31:0] d1_dsp, d1_pc, ixv;
	reg         d1_pcb, d1_zb, d1_ix, ixu, t1_str;
	reg         d1_bx, bxu;                // a bit position; and the one before
	reg   [4:0] bxv;
	reg         bxb;                       // it is above 31
	(* preserve, dont_merge *) reg [3:0] t1_rn;          // t1.rn, for the compares
	reg  [31:0] d2_b, d2_x, d2_dsp;
	reg  [31:0] d2_px;                     // index to add to a pointer
	reg   [1:0] d2_sc;
	reg   [1:0] spa;                       // SP<1:0> before CALLS aligned it

	assign ab = ar[t1.rn];
	wire [31:0] an = {ab[31:2], ab[1:0] & {2{!t1.al}}} + (t1.xdec ? {{28{1'b1}}, ~t1.xsz} + 32'd1 : {28'd0, t1.xsz});
	wire        needb = t1.v && !t1.punt && !d1_pcb && !d1_zb && (!t1.isreg || t1_str) && (t1.isreg || t1.rd || t1.wr || t1.x || t1.role == R_AD || t1.role == R_J || t1.cm || t1.k == K_CPL || d1_ix);

	reg  [31:0] capf;
	reg  [31:0] cap;                       // CALLS: address of the count; RET: old FP
	// registers with a result on its way
	reg         lr_v, e_rv, w_rv;
	reg         e_na, w_na;                // the address copy has it already
	reg  [31:0] capd;
	wire  [3:0] w_be;
	wire [31:0] w_res;
	reg   [1:0] ph;                        // clocks left of a round
	reg   [3:0] lr, e_rn, w_rn;
	function dst(input tok_t t); dst = kd(t) || t.isreg && (t.role == R_M || t.role == R_W); endfunction
	function [3:0] dr(input tok_t t); dr = kd(t) ? t.rs : t.rn; endfunction
	function wrs(input tok_t t, input [3:0] n);      // t will write register n
		wrs = t.v && (t.dw && t.dn == n || t.pw && t.rs2 == n);
	endfunction
	function wf(input tok_t t); wf = wrs(t, 4'd12) || wrs(t, 4'd13); endfunction
	function spfp(input [3:0] n); spfp = n == 4'd13 || n == 4'd14; endfunction
	wire        cfr = t1.v && t1.fr && t1.op[7];    // CALLS writes AP and FP here
	wire        rfr = t1.v && t1.fr && t1.sf;       // RET leaves: SP and FP as predicted
	// Three write ports for four writers. An autoincrement shares the port of
	// a pair's second register, or that of execute's result when a pair is at
	// T4; it waits when both are taken.
	wire        pl4 = t4v && t4_em2;
	wire        wr4 = w_be != 4'd0 && !w_na;
	wire [31:0] mpd = pl4 ? val2 : an;
	wire [31:0] mpw = wr4 ? w_res : an;
	wire        ilk = t1.x && pl4 && wr4 || rfr && (wrs(d2, 4'd14) || wrs(r1, 4'd14) || wrs(r2, 4'd14) || wrs(r3, 4'd14) || wrs(t4, 4'd14) ||
		(lr_v && lr == 4'd14) || (e_rv && e_rn == 4'd14) || (w_rv && w_rn == 4'd14)) || needb && (wrs(d2, t1_rn) || wrs(r1, t1_rn) || wrs(r2, t1_rn) || wrs(r3, t1_rn) || wrs(t4, t1_rn) ||
		(lr_v && lr == t1_rn) || (e_rv && e_rn == t1_rn) || (w_rv && w_rn == t1_rn)) ||
		cfr && (wf(d2) || wf(r1) || wf(r2) || wf(r3) || wf(t4) || (lr_v && lr[3:1] == 3'd6) ||
		(e_rv && e_rn[3:1] == 3'd6) || (w_rv && w_rn[3:1] == 3'd6));
	wire        d2_free = !d2.v || !rot1;
	assign d1_go = t1.v && !ilk && d2_free;
	(* keep *) wire d1_goa = t1.v && !ilk && d2_free;    // a copy for the address registers
	assign      d1_take = !t1.v || !ilk && d2_free;   // beside d1_go, not behind it

	wire        em, em2;
	wire [31:0] emv;
	always @(posedge clk) begin
		if (d1_take) begin
			t1 <= t0; d1_rp <= rp; d1_dsp <= dsp0; d1_pc <= psa ? ra_pc : o_pc; d1_pcb <= pcb0; d1_zb <= zb0; d1_ix <= ix0; d1_bx <= bx0; t1_str <= strop(op); t1_rn <= t0.rn;
		end
		if (d2_free) d2.v <= 1'b0;
		if (d1_go) begin
			d2 <= t1; d2.v <= !d1_ix;
			d2.dn <= dr(t1); d2.dw <= dst(t1) && !(t1.sf && spfp(dr(t1))); d2.pw <= pl(t1) && !(t1.sf && spfp(t1.rs2));
			d2_b <= d1_pcb ? d1_pc : d1_zb ? 32'd0 : t1.xdec ? an : ab;
			d2_x <= ixu && !t1.ptr ? ixv : 32'd0; d2_px <= ixu ? ixv : 32'd0; d2_sc <= {t1.xsz[3] || t1.xsz[2], t1.xsz[3] || t1.xsz[1]}; d2_dsp <= d1_dsp;
			ixu <= d1_ix; ixv <= d1_bx ? {{3{ab[31]}}, ab[31:3]} : ab;
			bxu <= d1_bx; bxv <= ab[4:0]; bxb <= ab[31:5] != 27'd0;
			if (bxu) begin d2.bi <= t1.isreg ? bxv : {2'd0, bxv[2:0]}; if (t1.isreg && bxb) d2.punt <= 1'b1; end
			if (t1.k == K_ARG) capd <= an;
			if (t1.al) spa <= ab[1:0];
			if (cfr) rfk[d1_rp] <= cnl;
		end
		spc <= capd + {24'd0, cn, 2'b00} + 32'd4;
		if (kill || rst) begin t1.v <= 1'b0; d2.v <= 1'b0; ixu <= 1'b0; bxu <= 1'b0; end
	end

	// The address registers. The data is chosen by registers alone; d1_goa comes
	// late and only enables. D1 waits while anything older will write the same
	// register, so its write never meets another. For the same reason T4 writes
	// before it is known to go on: nobody reads the register until it has.
	wire        t1_ret = t1.op == 8'h04 && t1.role == R_J;
	genvar i, j;
	generate for (i = 0; i < 16; i = i + 1) begin : g_ar
		reg  [31:0] q;
		assign ar[i] = q;
		if (i == 15) begin : g_fp                 // RET's frame, by the FP it began with; a bit position
			always @(posedge clk)
				if (ar_copy) q <= regs[32*i +: 32];
				else if (d1_goa && t1_ret) q <= ab;
				else if (t4v && t4_em && t4.dn == 4'd15) q <= emv;
		end else begin : g_r
			wire        h2 = pl4 && t4.rs2 == i && !(t4.sf && i == 13);
			wire        h1 = t4v && t4_em && t4.dn == i && !(t4.sf && i == 13);
			wire        h3 = wr4 && w_rn == i;
			wire        h0 = t1.x && t1_rn == i || cfr && (i == 12 || i == 13) || rfr && (i == 13 || i == 14);
			wire        sp = i == 12 && cfr || (i == 13 || i == 14) && rfr;
			wire [31:0] d0 = i == 12 ? capd : i == 13 ? pfp : psp;
			wire  [1:0] s = h2 ? 2'd0 : h1 ? 2'd1 : h3 ? 2'd2 : sp ? 2'd3 : pl4 ? 2'd2 : 2'd0;
			wire [31:0] d = s == 2'd0 ? mpd : s == 2'd1 ? emv : s == 2'd2 ? mpw : d0;
			for (j = 0; j < 4; j = j + 1) begin : g_b
				wire e = h2 || h1 || h3 && w_be[j];
				always @(posedge clk)
					if (ar_copy) q[8*j +: 8] <= regs[32*i + 8*j +: 8];
					else if (e || h0 && d1_goa) q[8*j +: 8] <= d[8*j +: 8];
			end
`ifdef CHECK
			always @(posedge clk) if (d1_go && h0 && (h2 || h1 || h3) && !ar_copy && !kill && !slow_st && !rst) $fatal(1, "two writes to address register %0d", i);
`endif
		end
	end endgenerate

	// -------------------------------------------------- the load path, its ring
	reg         again;
	wire        start;                     // T4 cannot go on
	reg         ld_ptr;                    // the pointer has been read
	reg         cr1, cr2;                  // ... the first, the second half of the data
	reg  [23:0] xlo;                       // first half
	reg   [1:0] xk;                        // and its bytes
	assign rot = start || ph != 2'd0;
	assign rot1 = t4v && (st_a || st_b) || ph != 2'd0;
	wire [31:0] l_va;
	wire [29:0] l_pa, c3_pa;
	wire        l_v, l_miss, l_tbm, l_acv, l_cross;
	wire        c3_miss, c3_tbm, c3_acv, c3_cross;
	wire        c_we, c_tag;
	wire [26:0] c_qa;
	wire [63:0] c_d;
	wire  [7:0] c_be;
	tok_t       n1;
	always @* begin
		n1 = rot ? t4 : d2;
		if (rot && ld_ptr) begin n1.ptr = 1'b0; n1.x = 1'b0; end
		if (rot && cr1) begin n1.x2 = 1'b1; n1.x = 1'b0; if (!t4.ptr && t4.op[7] && t4.role == R_J) n1.role = 3'd0; end
		// joined, the data goes on like an immediate, a pointer like a base
		if (rot && cr2) begin n1.x2 = 1'b0; if (t4.ptr) n1.ptr = 1'b0; else n1.rd = 1'b0; end
	end
	wire [31:0] xhi = t4.sz == 2'd1 && !t4.ptr ? {16'd0, l_data[7:0], 8'd0} : xk == 2'd1 ? {l_data[23:0], 8'd0} : xk == 2'd2 ? {l_data[15:0], 16'd0} : {l_data[7:0], 24'd0};
	always @(posedge clk) if (cr1) begin xlo <= l_data[23:0]; xk <= 2'd0 - l_va[1:0]; end
	// The index of @disp(Rn)[Rx], scaled, waits here for the pointer, by PC slot
	// and operand: @4(R1)[R2] reads 4(R1), then goes round with this added.
	wire [31:0] pxq;
	reg  [31:0] px4;
	fx_lram #(.W(32), .A(5)) pxr (.clk(clk), .we(d2.ptr), .wa({d2.ip, d2.rs[1:0]}), .d(d2_px << d2_sc), .ra({r3.ip, r3.rs[1:0]}), .q(pxq));
	always @(posedge clk) px4 <= pxq;
	fx_load load (
		.clk(clk), .rst(rst), .mapen(mapen), .mode(mode), .mem_mb(mem_mb), .i_valid(1'b1),
		.i_base(!rot ? d2_b : ld_ptr ? l_data : cr2 ? {8'd0, xlo} : {l_va[31:3], l_va[2:0] & {3{!cr1}}}),
		.i_index(rot ? 32'd0 : d2_x), .i_disp(!rot ? d2_dsp : cr2 ? xhi : ld_ptr ? px4 : {28'd0, cr1, 3'd0}),
		.i_scale(d2_sc), .i_size(n1.ptr ? 2'd2 : n1.sz), .i_sign(1'b0), .i_wr(n1.wr && !n1.ptr), .i_prb(n1.k == K_PRB), .i_pm({r1.op[0], pm}),
		.o_valid(l_v), .o_data(l_data), .o_hi(l_hi), .o_va(l_va), .o_pa(l_pa), .c3_pa(c3_pa),
		.o_miss(l_miss), .o_tbmiss(l_tbm), .o_acv(l_acv), .o_cross(l_cross),
		.c3_miss(c3_miss), .c3_tbmiss(c3_tbm), .c3_acv(c3_acv), .c3_cross(c3_cross),
		.tb_we(tb_we), .tb_clr(tb_clr || rst), .tb_vpn(tb_vpn), .tb_pte(tb_pte),
		.c_we(c_we), .c_tag(c_tag), .c_qa(c_qa), .c_d(c_d), .c_be(c_be),
		.x_clr(f_clr), .x_ci(f_qa[11:0]));

	// in a round's other clocks T4 holds tokens out of order
	always @(posedge clk) t4v <= r3.v && !kill && !rst && !mis && !slow_st && !start && !ph[1];
`ifdef CHECK
	always @(posedge clk) if (!rst && t4v != (t4.v && ph == 2'd0 && !kill && !slow_st)) $fatal(1, "t4v");
`endif

	// stores on their way, by quadword address
	reg         ls_v, e_sv, w_sv, s1_v, s2_v, s3_v;
	reg  [29:0] ls_pa, e_pa, w_pa;
	reg         ls_hit, e_hit, w_hit, s1_hit;
	reg  [26:0] s1_qa;
	reg  [11:0] s2_qa, s3_qa;
	reg   [7:0] ls_b, e_b, w_b, s1_be, s2_be, s3_be;   // and their bytes
	wire  [7:0] b4 = ben(t4.sz, l_pa[2:0]), b3 = ben(r3.ptr ? 2'd2 : r3.sz, c3_pa[2:0]);
	reg         hz;
	wire [11:0] hq = c3_pa[14:3];
	ctl_t       c3, c4;
	wire        ldr3 = r3.rd || r3.ptr, mem3 = ldr3 || r3.wr, prb3 = r3.k == K_PRB;
	reg         q_pf, q_tbm, q_lm, q_mf;   // punt, no translation, cache miss
	assign      c3 = opctl(r3.op);
	reg         q_rg;                      // goes round: any reason known a clock ahead
	wire        pf3 = r3.punt || c3_cross && (r3.k == K_ADJ || r3.ptr && r3.ptx) ||
	                  mem3 && (!c3_tbm && (c3_acv || c3_pa[29]) || c3_cross && r3.wr && !r3.ptr && !c3.q ||
	                           // quadwords: only at multiples of 4, stores within a page
	                           c3.q && !r3.ptr && (c3_pa[1:0] != 2'd0 || r3.wr && !r3.x2 && c3_pa[8:2] == 7'h7f));
	wire        p2w3 = r3.p2 && r3.wr, ksp3 = r3.k == K_PC || r3.k == K_MW || r3.k == K_ARG && r3.kb;
	localparam [2:0] A_VAL = 0, A_KV = 1, A_MD = 2, A_ADJ = 3, A_STR = 4, A_HOLD = 5, A_HI = 6;
	reg   [2:0] t4_as, t4_bs;
	reg   [3:0] t4_ra, t4_rb;
	reg         t4_f2, t4_la, t4_lb, t4_ai, t4_an, t4_bn;
	// The last stores leave their data in fx_int's registers 16-19. A load of
	// just the same bytes takes it from there and need not wait for the cache.
	typedef struct packed { logic [2:0] age; logic [29:0] pa; logic [1:0] sz; logic [7:0] be; logic [1:0] n; } st_t;
	st_t        en [0:3];                  // newest first
	st_t        ec [0:4];                  // the one at T4 before them
	reg   [1:0] sn;                        // register of the next store
	function [7:0] ben(input [1:0] z, input [2:0] a); ben = z == 2'd3 ? 8'hff : (z == 2'd0 ? 8'h01 : z == 2'd1 ? 8'h03 : 8'h0f) << a; endfunction
	wire        stf = (fire || stx) && t4.wr;
	wire  [7:0] be3 = ben(r3.sz, c3_pa[2:0]);
	reg         fwn, fw;
	reg   [1:0] fsn, fs;
	integer e;
	always @* begin
		ec[0] = {{3{t4v && t4.wr}}, l_pa, t4.sz, ben(t4.sz, l_pa[2:0]), sn};
		for (e = 0; e < 4; e = e + 1) ec[e + 1] = en[e];
		fwn = 1'b0; fsn = 2'd0;
		// the oldest's register goes to a store at T4
		for (e = 4; e >= 0; e = e - 1)
			if (ec[e].age != 3'd0 && !(e == 4 && t4v && t4.wr) && ec[e].pa[29:3] == c3_pa[29:3] && (ec[e].be & be3) != 8'd0) begin
				fwn = ec[e].pa[2:0] == c3_pa[2:0] && ec[e].sz != 2'd3 && ec[e].sz >= r3.sz; fsn = ec[e].n;
			end
	end
	always @(posedge clk) begin
		fw <= fwn && r3.rd && !r3.ptr && !r3.x2 && r3.k == 4'd0 && !r3.cm && !strop(r3.op) &&   // strings take theirs from the load
		      (r3.role == R_A || r3.role == R_H || r3.role == R_B || r3.role == R_M);
		fs <= fsn;
		for (e = 0; e < 4; e = e + 1) begin
			en[e] <= stf ? ec[e] : en[e];
			en[e].age <= stf ? (e == 0 ? 3'd7 : ec[e].age - {2'd0, ec[e].age != 3'd0}) : en[e].age - {2'd0, en[e].age != 3'd0};
			// SOBGTR's store fires with its branch and leaves no data here
			if (kill || mis || rst || use4 && t4.wr && !t4.fire) en[e].age <= 3'd0;
		end
		if (stf) sn <= sn + 2'd1;
		if (rst) sn <= 2'd0;
	end
	// MFPR: the register, by bits 4 to 1 of its number, one clock before kv takes it.
	// The stack pointer in use is R14: from here on the token is that of a MOVL SP. But
	// MFPR reads it after its destination has stepped it: that goes to the other CPU.
	reg  [31:0] prv;
	wire        msp = r1.op == 8'hdb && r1.k == K_PC && r1.rs2 == (is ? 4'h2 : 4'h0);
	always @(posedge clk)
		case (r2.rs2)
		4'h0: prv <= ksp;  4'h1: prv <= ssp;  4'h2: prv <= isp;  4'hd: prv <= icr;
		default: prv <= {31'd0, mapen};
		endcase
	always @(posedge clk) begin
		r1 <= n1; r2 <= r1; r3 <= r2; t4 <= r3; c4 <= c3;
		if (msp) begin r2.isreg <= 1'b1; r2.rn <= 4'd14; r2.k <= 4'd0; end
		if (r1.op == 8'hdb && r1.k == 4'd0 && r1.kb && r1.x && r1.rn == 4'd14) r2.punt <= 1'b1;
		hz <= ldr3 && ((t4v && t4.wr && l_pa[14:3] == hq && (b4 & b3) != 8'd0) || (ls_v && ls_pa[14:3] == hq && (ls_b & b3) != 8'd0) ||
		      (e_sv && e_pa[14:3] == hq && (e_b & b3) != 8'd0) || (w_sv && w_pa[14:3] == hq && (w_b & b3) != 8'd0) ||
		      (s1_v && s1_qa[11:0] == hq && (s1_be & b3) != 8'd0) || (s2_v && s2_qa == hq && (s2_be & b3) != 8'd0) ||
		      (s3_v && s3_qa == hq && (s3_be & b3) != 8'd0));
		t4_ev <= r3.k == K_VAL || r3.k == K_CPL;
		// a moved longword is known at T4: give it to the address copy at once
		t4_em <= r3.k == K_CPL || r3.fire && (r3.k == K_VAL || r3.k == 4'd0 && r3.isreg && r3.role == R_W &&
		         c3.lgc && c3.lop == 2'd0 && !c3.lnot && c3.ext == 3'd0 && c3.size == 2'd2 && !c3.za && c3.md == 3'd0);
		t4_adj <= r3.k == K_ADJ;
		// what the token and its load say by themselves
		q_pf <= pf3;
		t4_qs <= c3.q && r3.role == R_A && !r3.ptr; t4_qd <= c3.q && r3.p2;
		t4_q1 <= c3.q && r3.wr && !r3.ptr && c3_cross; t4_q2 <= c3.q && r3.wr && !r3.ptr && r3.x2;
		q_tbm <= (mem3 || prb3) && c3_tbm; q_lm <= ldr3 && c3_miss;
		q_mf <= (mem3 || prb3) && c3_tbm || ldr3 && c3_miss;
		// FP and AP of a CALLS or RET cannot be read for two clocks
		q_rg <= pf3 || (mem3 || prb3) && c3_tbm || r3.ptr || (ldr3 || c3.q && r3.wr) && c3_cross || r3.x2 && !c3.q || r3.wr && sthn ||
		        (t4v && t4.fr || e_fr) && (r3.isreg && r3.rn[3:1] == 3'd6 || r3.k == K_REG && r3.rs[3:1] == 3'd6 ||
		                                  r3.p2 && r3.wr && !r3.kb && r3.rs2[3:1] == 3'd6);
		t4_em2 <= pl(r3); md4 <= c3.md != 3'd0 && r3.fire;
		t4_dn <= kd(r3) || r3.isreg && (r3.role == R_M || r3.role == R_W);
		// where fx_int's operands come from
		t4_f2 <= c3.aob && r3.br;
		t4_ra <= r3.k == K_REG ? r3.rs : r3.rn;
		t4_rb <= p2w3 || c3.q && r3.role == R_A && !r3.ptr ? r3.rs2 : r3.rn;
		t4_la <= r3.role == R_A || r3.role == R_AD || r3.role == R_H || r3.k == K_REG || ksp3 || r3.k == K_ADJ || p2w3 && r3.k == K_STR ||
		         c3.aob && r3.br || c3.mda && r3.fire || c3.bt && (r3.role == R_B || r3.role == R_M);
		t4_lb <= r3.role == R_B || r3.role == R_M || r3.k == K_ADJ || c3.aob && r3.br || p2w3 && !c3.q ||
		         c3.q && r3.role == R_A && !r3.ptr && (r3.rd || r3.isreg);
		t4_ai <= c3.aob && r3.br || p2w3 && r3.k == K_STR || c3.md != 3'd0 && r3.fire || c3.bt;
		t4_an <= !(r3.isreg || r3.k == K_REG);
		t4_bn <= !(c3.aob && r3.br) && !(p2w3 && !r3.kb) && !r3.isreg;
		t4_as <= c3.aob && r3.br ? A_HOLD : p2w3 && r3.k == K_STR ? A_STR : c3.md != 3'd0 && r3.fire ? A_MD : ksp3 || c3.bt || prb3 ? A_KV : r3.k == K_ADJ ? A_ADJ : A_VAL;
		t4_bs <= r3.k == K_ADJ ? A_ADJ : p2w3 && r3.k == K_STR ? A_STR : p2w3 || prb3 ? A_KV : c3.q && r3.role == R_A && !r3.ptr && !r3.x2 ? A_HI : A_VAL;
		if (kill || rst) begin r1.v <= 1'b0; r2.v <= 1'b0; r3.v <= 1'b0; t4.v <= 1'b0; end
	end

	// -------------------------------------------------- T4: use the operand
	reg         newi;                      // the next token begins an instruction
	reg   [2:0] sst;
	reg         tfail;                     // no translation or no data: let the other CPU fault
	reg         tfb;                       // ... and not busy
	reg         e_v, w_v, e_bv, w_bv;
	assign val = t4.rd ? l_data : l_va;
	wire        wq_full, wq_empty;
	wire        ldr = t4.rd || t4.ptr;
	wire        mem = ldr || t4.wr || t4.k == K_PRB;
	reg   [2:0] cool;
	reg         filling;                   // the load may be on its way before the whole line is in;
	                                       // a store then would miss, and the line's old data stay
	reg         sthold;                    // that, or the queue was full a clock ago
	wire        busy = tm_req || dm_req || cool != 3'd0;
	// The line's other quadword may come any time after dm_done. A store looks its
	// line up three clocks before it goes: held for two more after each fill.
	reg         part;                      // it has not come
	reg   [1:0] fwq;
	always @(posedge clk) begin
		fwq <= {fwq[0], f_we};
		if (f_we) part <= dm_done && f_qa[0] == dm_pa[3];
		if (rst) part <= 1'b0;
	end
	assign      sthn = dm_req || filling && cool != 3'd0 || part || fwq != 2'd0 || wq_full;
`ifdef CHECK
	always @(posedge clk) if (!rst && tfb != (tfail && !busy)) $fatal(1, "tfb");
`endif
	// multiply, divide, shift: the last operand waits here for the result
	reg         mrun, mgo;
	wire        mdone, mdz, mv_;
	wire [31:0] mres, mprd;
	wire [31:0] mval = c4_md == 3'd1 ? mprd : kv;
	reg         t4_ipl, mbadq, irqq;
	reg         t4_vb, vbad, vsx;
	reg   [4:0] vpos, vpn, vsi;
	reg   [6:0] vsum;
	wire  [4:0] vps = {int_b[4:3] & {2{t4.isreg}}, int_b[2:0]};
	// An interrupt or a fault stops a string half way. MOVC3 and MOVC5 go on in the other
	// CPU from the first byte not stored, with PSL<FPD>. The others have only read, and
	// begin again; the one stopped is not stopped a second time: none is until one ends at
	// its IPL or below.
	reg         irs;                       // the token at T4 may be stopped by an interrupt
	reg         stg;                       // a store of this MOVC is on its way
	reg  [28:0] spos;                      // the last one's quadword
	reg         sfl, flo;
	reg   [4:0] fipl;
	wire        smv = !t4.op[7] && !t4.op[4] && !t4.op[0];     // MOVC3, MOVC5 among the strings
	always @(posedge clk) begin
		irs <= irqq && (r3.k == K_STR || r3.k == K_CMP) && (r3.op[4] || r3.op[0] ? !sfl : stg);
		if (use4 && t4.k == K_STR && t4.wr) begin stg <= 1'b1; spos <= l_va[31:3]; end
		if (use4 && t4.last || kill || rst) stg <= 1'b0;
		flo <= ipl <= fipl;
		if (use4 && t4.last && strop(t4.op) && !t4.op[7] && t4.op[5] && flo) sfl <= 1'b0;
		if (punt4 && irs && !smv && !sfl) begin sfl <= 1'b1; fipl <= ipl; end
		if (rst) sfl <= 1'b0;
	end
	wire        wpunt = q_pf || mwrong || (md4 && mdz) || (q_mf && tfb) || (irqq && newi) || irs;
	wire        wait4 = q_tbm || (q_lm || hz) && !fw;
	assign      st_a = q_rg || mwrong || q_mf && tfb || irqq && newi || irs;
	assign      st_b = md4 && (mdz || !mdone) || (q_lm || hz) && !fw;
	assign      start = t4v && (st_a || st_b);
	always @(posedge clk) e_fr <= use4 && t4.fr && !mis && !kill && !rst;
	assign use4 = t4v && !start;
	assign stx = t4v && t4_q1 && !wpunt && !wait4 && !sthold && !(md4 && !mdone);
	assign      fire = use4 && t4.fire;
	wire        idle = !e_v && !w_v && !s1_v && wq_empty;    // older work is done
	wire        punt4 = t4v && wpunt && idle && !busy;
	wire        md1 = t4v && md4 && !mrun && !wpunt && !(ldr && (wait4 || t4.ptr || l_cross || t4.x2)) && !(t4.wr && sthold);
	always @(posedge clk) begin
		mgo <= md1;
		if (md1) mrun <= 1'b1;
		if (use4 && md4 || kill || rst || slow_st) mrun <= 1'b0;
	end
	fx_md mdu (
		.clk(clk), .rst(rst || kill || slow_st), .go(mgo), .fn(c4_md), .a(int_a), .b(int_b), .bad(mbadq), .pn(vpn), .si(vsi), .sx(vsx), .take(use4 && md4),
		.done(mdone), .dz(mdz), .res(mres), .prd(mprd), .v(mv_));
	always @(posedge clk) if (md1) begin c4_md <= c4.md; vsx <= !t4.op[0]; end
	// MTPR to IPL waits a round, so older branches are decided when it writes.
	// One that would let an interrupt in is handed over. A request noticed too
	// late, or one no longer wanted, does no harm: the other CPU decides.
	always @(posedge clk) begin
		t4_ipl <= c3.md == 3'd6 && r3.fire && r3.v;
		mbadq <= c4_md[1:0] == 2'd3 ? int_a[14:7] == 8'd0 && {int_b, int_a} != 64'd0 : c4_md[0] ? vbad || int_a[7:0] == 8'd0 || int_a[7:6] != 2'd0 || vsum > 7'd32 : int_a[31:5] != 27'd0 || irl > int_a[4:0];
		// a field's position, as its base takes the place in b
		if (use4 && t4_vb) begin vpn <= 5'd0 - vps; vpos <= vps; vbad <= t4.isreg && int_b[31:5] != 27'd0; end
		vsum <= {2'd0, vpos} + {1'b0, int_a[5:0]}; vsi <= vpos + int_a[4:0] - 5'd1;
		t4_vb <= c3.vf && r3.rs == 4'd2;
		if (fire && t4_ipl) ipl <= int_a[4:0];
		if (slow_done) ipl <= slow_ipl;
		if (rst) ipl <= 5'd31;
		irqq <= irq || irl > ipl;
	end
	wire        got = t4v && ldr && !wpunt && !wait4;
	always @* begin
		ld_ptr = got && t4.ptr && !l_cross && !t4.x2;
		cr1 = got && l_cross || stx; cr2 = got && t4.x2 && !t4_qs;
	end

	always @(posedge clk) begin
		ph <= start ? 2'd3 : ph != 2'd0 ? ph - 2'd1 : 2'd0;
		if (kill || rst || slow_st) ph <= 2'd0;
		if (stx) newi <= 1'b0;
		if (use4) newi <= t4.last;
		if (kill || rst) newi <= 1'b1;
		// one miss at a time, once older stores are out
		if (cool != 3'd0) cool <= cool - 3'd1;
		if (dm_done) begin cool <= 3'd5; tm_req <= 1'b0; dm_req <= 1'b0; tfail <= dm_fail; end
		// asking to write marks the page modified: not before older branches are decided
		// and the values are known to be good; the PTE is read and written then, so older
		// stores, one of which may be to it, are out
		if (t4v && mem && !wpunt && !busy && l_tbm && (!t4.wr || t4.ptr || idle && (!md4 || mdone || ldr))) begin
			tm_req <= 1'b1; dm_va <= l_va; dm_wr <= t4.wr && !t4.ptr;
		end else if (t4v && ldr && !fw && !wpunt && !busy && l_miss && !hz && idle) begin
			dm_req <= 1'b1; dm_pa <= l_pa; dm_va <= l_va; dm_wr <= 1'b0;
		end
		filling <= !rst && (dm_req || filling && cool != 3'd0);
		sthold <= !rst && sthn;
		if (use4 || kill) tfail <= 1'b0;
		// nothing new is asked for while tfail is set, so only cool can be left
		tfb <= tfail && !use4 && !kill && !rst && !dm_done && cool[2:1] == 2'd0;
		if (rst) begin tm_req <= 1'b0; dm_req <= 1'b0; tfail <= 1'b0; cool <= 3'd0; end
	end

	// what CALLS stores and loads besides plain operands
	reg  [31:0] jva, rpc4;                 // CALLS target; RET's predicted PC
	reg  [15:0] um;
	reg         uw, uj, us;                // write; target, mask as before
	reg  [19:0] upc;
	always @(posedge clk) begin
		// taken when no older CALLS needs it; ra_pc changes with the next push
		if (cq == Q_PSH && fst) rpc <= ra_pc + {29'd0, ra_len};
		kv <= r3.op == 8'hdb ? (r3.kb ? prv : {27'd0, t4v && t4_ipl ? int_a[4:0] : ipl}) : r3.k == K_ARG ? {26'd0, r3.rs2[0], r3.bi} : r3.k == K_PC || r3.kb && r3.rs2 == 4'd12 && r3.k != K_Z && r3.k != K_MW ? ctq[31:0] : r3.k == K_MW || r3.k == K_Z ? {spq, 2'b10, ctq[43:32], 16'd0} : opctl_bt(r3.op) ? 32'd1 << r3.bi : prb3 ? {31'd0, !c3_acv} : mres;
		if (use4 && t4.k == K_ARG) cap <= l_va;
		if (use4 && t4.fr) capf <= cap;        // the next CALLS may change cap at once
		if (use4 && t4.k == K_CPL) cap <= val;
		if (use4 && pl(t4) && t4.rs2 == 4'd13) cap <= l_hi;
		if (use4 && t4.cm && !t4.pm) begin
			cmask <= val; mv <= 1'b1;
			mbad <= t4.op[7] ? val[15:12] != 4'd0 : val[15:4] != 12'd0;
		end
		if (mleave && gs) cmask <= nmask;
		if (cq == Q_PSH && fst && ppm) cmask <= {20'd0, pmask};
		if (acc0 && iscal && o_spec && o_num == 3'd0) begin cn <= o_sb[5:0]; cnl <= lit; end
		if (mleave && rst0) psok <= gs && rfk[rp - 3'd1];
		rfg <= mleave && rst0; if (rfg) {pfp, psp} <= rfq;
		frbad <= cap != pfpe;
		if (e_adj) spbad <= (int_a ^ int_b ^ ~pspe) != ~{spmaj[30:0], 1'b1};
		if (acc0 && iscal && o_last) begin ppm <= emhit; pmask <= emq[11:0]; ptgt <= o_tk && emq[24] ? o_to : emq[56:25]; pmt <= emt; end
		if (cgo && cq == Q_RMK) ppm <= rdep != 4'd0;
		rpc4 <= rpq;
		mwrong <= (mwrong || (use4 || cr1) && !t4.ptr && t4.pm && t4.role == R_J && (t4.op[7] ? l_va != pment4 : use4 && val != rpc4) ||
		           use4 && t4.cm && t4.pm && (t4.op[7] ? val[15:0] != {4'd0, pmask4} : val != cmask4)) && !kill && !rst && !slow_st;
		// what this call site found
		if (t4v && t4.op[7] && t4.role == R_J) begin jva <= ixs; uj <= l_va == pment4; end
		uw <= use4 && t4.cm && t4.op[7] || punt4 && mwrong && t4.op[7];
		um <= val[15:0]; upc <= ipc[t4.ip][19:0];
		us <= !mwrong && pmt4 && val[15:0] == {4'd0, pmask4};
		if (uw) em_t[upc[7:0]] <= {jva, us && uj, upc[19:8], um[11:0]};
		if ((mleave && !gs) || kill || rst) mv <= 1'b0;
	end
	always @(posedge clk) if (acc0 && o_first) begin
		emq <= em_t[o_pc[7:0]]; emtag <= o_pc[19:8]; emw <= uw && upc[7:0] == o_pc[7:0];
`ifdef CHECK
		if (uw && upc[7:0] == o_pc[7:0]) emq <= {$urandom, 1'b1, o_pc[19:8], 12'($urandom)};
`endif
	end
	// the return stack
	reg         e_cl, w_cl, e_rt, w_rt;
	// written until the push before the last, so that a RET at once may read it
	fx_lram #(.W(46), .A(3)) rs_t (.clk(clk), .we(cq == Q_PSH && !pdone), .wa(rp), .d({rpc, spa, cmask[11:0]}), .ra(rp - 3'd1), .q(rsq));
	fx_lram #(.W(64), .A(3)) rf_t (.clk(clk), .we(d1_go && cfr), .wa(d1_rp), .d({ar[13], spc}), .ra(rp), .q(rfq));
	always @(posedge clk) begin
		if (cgo && cq == Q_PSH && pdone) begin rp <= rp + 3'd1; if (!rdep[3]) rdep <= rdep + 4'd1; end
		if (cgo && cq == Q_RMK && rdep != 4'd0) rdep <= rdep - 4'd1;
		if (mleave && gs && rst0) rp <= rp - 3'd1;
		e_cl <= use4 && t4.fr && t4.op[7]; e_rt <= use4 && t4.fr && !t4.op[7];
		w_cl <= e_cl; w_rt <= e_rt;
		if (w_cl) begin crp <= crp + 3'd1; if (!crdep[3]) crdep <= crdep + 4'd1; end
		if (w_rt && crdep != 4'd0) begin crp <= crp - 3'd1; crdep <= crdep - 4'd1; end
		if (mis || kill || rst) begin e_cl <= 1'b0; w_cl <= 1'b0; e_rt <= 1'b0; w_rt <= 1'b0; end
		if (kill) begin rp <= crp; rdep <= crdep; end
		// the other CPU has run a CALLS or RET: begin again
		if (rst || (punt4 && (t4.op == 8'hfb || t4.op == 8'h04))) begin rdep <= 4'd0; crdep <= 4'd0; crp <= 3'd0; rp <= 3'd0; end
	end
	wire        kadj = t4_adj;
	wire        p2w = t4.p2 && t4.wr, p2s = p2w && t4.k == K_STR;
	reg  [31:0] hold;                      // AOB's limit
	wire        f2 = t4_f2;                // AOB's compare
	assign ixs = l_va + {28'd0, t4.xsz};
	wire        dreg_n = t4_dn;
	assign      drn = t4.dn;
	assign      em2 = use4 && t4_em2;
	assign      val2 = t4_qd ? int_b & {32{!c4.za}} : t4.rd ? l_hi : l_va;  // for the second register
	assign      em = use4 && t4_em;
	assign      emv = t4_ev ? val : int_a;
	reg  [31:0] ia, ib;
	always @* begin
		case (t4_as)
		A_HOLD: ia = hold;  A_STR: ia = fq[31:0];  A_MD: ia = mval;  A_KV: ia = kv;
		A_ADJ: ia = {22'd0, val[7:0], 2'b11};
		default: ia = val;
		endcase
		case (t4_bs)
		A_ADJ: ib = l_va;  A_STR: ib = fq[63:32];  A_KV: ib = kv;  A_HI: ib = l_hi;
		default: ib = val;
		endcase
	end
	wire        n0, z0, lt0, ab0, ev;
	wire        undo;
	wire  [3:0] u_rd;
	wire [31:0] u_d;
	wire        hw = h_we || undo;
	wire        xgo = (use4 || ld_ptr || cr1) && t4.x;
	fx_int int_ (
		.clk(clk), .rst(rst), .kill(kill || mis),
		.i_valid(fire || stx), .i_la((use4 || cr1 && t4_qs) && !(t4_qs && t4.x2) && t4_la), .i_lb((use4 || md1 && !c4.vf) && t4_lb),
		.i_za((use4 || stx) && (c4.za || t4.k == K_Z)), .i_zb((use4 || stx) && c4.zb || use4 && t4_qs),
		.i_ra(fw ? {3'b100, fs} : {1'b0, t4_ra}), .i_rb(fw ? {3'b100, fs} : {1'b0, f2 ? lr : t4_rb}),
		.i_aimm(t4_ai || t4_an && !fw), .i_bimm(t4_bn && !fw),
		.i_a(ia), .i_b(ib),
		.i_we((fire || stx) && (dreg_n || t4.wr || (lr_v && !f2 && t4.role == 3'd0))), .i_rd(t4.wr ? {3'b100, sn} : {1'b0, dreg_n ? drn : lr}), .i_size(c4.size),
		.i_nota(c4.nota || f2), .i_notb(c4.notb), .i_cin(f2 || kadj ? 2'd1 : c4.cin), .i_logic(c4.lgc && !kadj), .i_lop(c4.lop),
		.i_lnot(c4.lnot), .i_ext(c4.ext), .i_cc(c4.cc && !f2 && !t4_q1), .i_q(c4.q), .i_fd(c4.fd), .i_borrow(c4.borrow), .i_ckeep(c4.ckeep),
		.i_chold(c4.chold), .i_cmp(c4.cmp), .i_cset(t4.fr || strop(t4.op) && !prbop(t4.op) && t4.last || c4.mdc && md4), .i_cval(strop(t4.op) ? ccq : md4 ? {mval[31], mval == 32'd0, mv_, 1'b0} : !t4.op[7] && !t4.pm ? cmask4[3:0] : 4'd0),
		.x_we(xgo || hw || em2 && t4.rs2 != 4'd13), .x_rd(h_we ? h_rd : undo ? u_rd : em2 ? t4.rs2 : t4.rn),
		.x_h(h_we), .o_wr(r_wr),
		.x_d(h_we ? h_d : undo ? u_d : em2 ? val2 : t4.xdec ? l_va : ixs),
		.x_fc(use4 && t4.fr && t4.op[7]), .x_fr(use4 && t4.fr && !t4.op[7]), .x_fp(capf),
		.o_valid(ev), .o_res(w_res), .o_be(w_be), .o_rd(), .o_n(n0), .o_z(z0), .o_lt(lt0), .o_ab(ab0),
		.cc_we(h_ccwe), .cc_d(h_cc),   .psl_cc(cc), .o_a(int_a), .o_b(int_b), .o_regs(regs));

	// old values of registers this instruction has stepped, at most five
	reg   [2:0] un;
	reg         aobw;
	always @(posedge clk) aobw <= use4 && c4.aob && t4.role == R_M && !rst;
	wire [35:0] uq;
	wire        ulw = xgo && !t4.nolog || aobw;
	fx_lram #(.W(36), .A(3)) ul (.clk(clk), .we(ulw), .wa(un), .d(aobw ? {lr, int_b} : {t4.rn, t4.xdec ? ixs : l_va}), .ra(un - 3'd1), .q(uq));
	always @(posedge clk) begin
		if (ulw) un <= un + 3'd1;
		if (undo && !slow_fpd) un <= un - 3'd1;
		if ((use4 && t4.last) || rst || kill) un <= 3'd0;
	end
	// or R0 to R5 of a MOVC stopped half way, as the other CPU keeps them:
	// { left of the target, of the source }, source, fill, target, 0, the next PC
	reg   [3:0] fw_n;                      // clocks, then the register
	reg         fw_v, fw_x;                // only fill is left
	reg  [31:0] fw_d, fw_s, snpc;
	reg  [28:0] fw_p;
	reg  [12:0] fw_k;                      // bytes stored
	reg  [15:0] fw_l, fw_r;
	always @(posedge clk) begin
		if (cq == Q_SWT && sv) snpc <= ctab;   // the string before is done
		fw_p <= spos + 29'd1; fw_k <= {fw_p[9:0], 3'd0} - sd[12:0]; fw_x <= {3'd0, fw_k} >= s0;
		fw_l <= sl - {3'd0, fw_k}; fw_r <= fw_x ? 16'd0 : s0 - {3'd0, fw_k}; fw_s <= ss + {16'd0, fw_x ? s0 : {3'd0, fw_k}};
		fw_n <= slow_fpd && sst == 3'd1 ? fw_n + 4'd1 : 4'd0;
		fw_v <= slow_fpd && sst == 3'd1 && fw_n >= 4'd6 && fw_n < 4'd12;
		case (fw_n)
		4'd6: fw_d <= {fw_l, fw_r};  4'd7: fw_d <= fw_s;  4'd8: fw_d <= {24'd0, sch};
		4'd9: fw_d <= {fw_p, 3'd0};  4'd10: fw_d <= 32'd0; default: fw_d <= snpc;
		endcase
	end
	assign u_rd = slow_fpd ? fw_n - 4'd7 : uq[35:32], u_d = slow_fpd ? fw_d : uq[31:0];
	assign slow_cc = slow_fpd ? ccq : cc;

	// -------------------------------------------------- execute, write
	reg         e_l, w_l, w_pred, e_pred, e_q2, w_q2;
	reg   [3:0] e_bk, w_bk;
	reg   [3:0] e_cnd, w_cnd;
	reg   [7:0] e_bh, w_bh;
	reg   [1:0] e_bc, w_bc, e_sz, w_sz;
	reg  [31:0] e_alt, w_alt;
	reg         e_bb, w_bb;
	always @(posedge clk) begin
		if (use4) begin
			if (c4.aob && t4.role == R_M) hold <= int_a;
			// a destination waits for the token that starts the instruction
			if (t4.role == R_M || t4.role == R_W) begin
				lr <= t4.rn; ls_b <= b4; ls_pa <= l_pa; ls_hit <= !l_miss;
				lr_v <= t4.isreg && !t4.fire; ls_v <= t4.wr && !t4.fire;
			end
			if (t4.last) begin lr_v <= 1'b0; ls_v <= 1'b0; end
		end
		e_adj <= use4 && kadj; e_sf <= use4 && t4.sf && t4.fr; w_sf <= e_sf;
		e_na <= em || (t4.sf && kadj); w_na <= e_na || (em && drn == e_rn) || (em2 && t4.rs2 == e_rn);
		e_v <= use4; e_rv <= fire && !em && !(t4.sf && kadj) && (dreg_n || lr_v); e_rn <= dreg_n ? drn : lr;
		e_sv <= (fire || stx) && (t4.wr || ls_v); e_q2 <= t4_q2; w_q2 <= e_q2; e_pa <= t4.wr ? l_pa : ls_pa; e_b <= t4.wr ? b4 : ls_b; w_b <= e_b; e_hit <= t4.wr ? !l_miss : ls_hit;
		e_sz <= t4_q1 ? 2'd2 : p2w ? 2'd3 : c4.bt && ls_v ? 2'd0 : c4.size; e_bm <= p2s ? bm : t4_q2 ? 8'h0f : 8'hff; w_bm <= e_bm; e_l <= use4 && t4.last; e_bv <= use4 && t4.br; e_bk <= c4.bk; e_cnd <= t4.op[3:0];
		e_pred <= t4.pred; e_bh <= t4.bh; e_bc <= t4.bc; e_bb <= t4.bb; w_bb <= e_bb; e_alt <= t4.sf ? rpc4 : l_va;
		w_v <= e_v; w_rv <= e_rv; w_rn <= e_rn; w_sv <= e_sv; w_pa <= e_pa; w_hit <= e_hit; w_sz <= e_sz;
		w_l <= e_l; w_bv <= e_bv; w_bk <= e_bk; w_cnd <= e_cnd; w_pred <= e_pred; w_bh <= e_bh; w_bc <= e_bc; w_alt <= e_alt;
		retire <= w_l && !kill;
		if (kill || rst || mis) begin
			e_v <= 1'b0; e_rv <= 1'b0; e_sv <= 1'b0; e_l <= 1'b0; e_bv <= 1'b0;
			w_v <= 1'b0; w_rv <= 1'b0; w_sv <= 1'b0; w_l <= 1'b0; w_bv <= 1'b0;
			e_sf <= 1'b0; w_sf <= 1'b0;
			lr_v <= 1'b0; ls_v <= 1'b0;
		end
	end

	// branches are decided with the codes older instructions left
	reg         tk, b_v, b_tk, b_bb;
	reg   [7:0] b_bh;
	reg   [1:0] b_bc;
	always @*
		case (w_bk)
		4'd1:
			case (w_cnd[3:1])
			3'd1: tk = cc[2] ^ !w_cnd[0];               // NEQ, EQL
			3'd2: tk = (cc[3] | cc[2]) ^ !w_cnd[0];     // GTR, LEQ
			3'd4: tk = cc[3] ^ !w_cnd[0];               // GEQ, LSS
			3'd5: tk = (cc[0] | cc[2]) ^ !w_cnd[0];     // GTRU, LEQU
			3'd6: tk = cc[1] ^ !w_cnd[0];               // VC, VS
			3'd7: tk = cc[0] ^ !w_cnd[0];               // GEQU, LSSU
			default: tk = 1'b1;
			endcase
		4'd2: tk = !n0;
		4'd3: tk = !n0 && !z0;
		4'd4: tk = w_res[0];
		4'd5: tk = !w_res[0];
		4'd6: tk = lt0;
		4'd7: tk = lt0 || z0;
		4'd8: tk = !z0;
		4'd9: tk = z0;
		4'd10: tk = ab0;                                // the bit as it was
		4'd11: tk = !ab0;
		default: tk = 1'b0;
		endcase
	always @* mis = w_bv && tk != w_pred || w_sf && (frbad || spbad);
	wire  [1:0] b_new = (b_tk ? (b_bc == 2'd3 ? 2'd3 : b_bc + 2'd1) : (b_bc == 2'd0 ? 2'd0 : b_bc - 2'd1)) ^ {b_bb, !b_bb};
	always @(posedge clk) begin
		b_v <= w_bv; b_tk <= tk; b_bh <= w_bh; b_bc <= w_bc; b_bb <= w_bb;
		bf_v <= b_v; bf_a <= b_bh; bf_d <= b_new;
	end
	fx_lram #(.W(2), .A(8)) bht (.clk(clk), .we(b_v), .wa(b_bh), .d(b_new), .ra(bhi), .q(bhq));

	// -------------------------------------------------- redirects, hand-over
	reg   [2:0] kc;
	assign redir = xredir || (d0_redir && !kill && !slow_st);
	reg         xmis;                      // xredir is from a wrong branch
	reg  [31:0] mis_pc;
	assign redir_pc = xmis ? mis_pc : xredir ? xredir_pc : d0_tgt;
	assign undo = slow_st && sst == 3'd1 && (slow_fpd ? fw_v : un != 3'd0);
	always @(posedge clk) begin
		xredir <= 1'b0; kill <= 1'b0;
		if ((use4 || (cr1 && !t4.ptr && t4.op[7])) && t4.role == R_J && !t4.pm) xredir <= 1'b1;
		if (cgo2) xredir <= 1'b1;
		if (mis) begin kill <= 1'b1; xredir <= 1'b1; end
		xmis <= mis && !rst; mis_pc <= w_alt;
		// kept through a hand-over
		if (!slow_st) xredir_pc <= cgo2 ? ctab + cw : t4.op[7] ? ixs : val;
		// the address copy follows once the last results are in
		kc <= {kc[1:0], mis};
		ar_copy <= kc[1];
		case (sst)
		3'd0: if (punt4) begin slow_st <= 1'b1; sst <= 3'd1; slow_pc <= ipc[t4.ip]; slow_fpd <= stg && smv; end
		3'd1: if (slow_fpd ? fw_n == 4'd13 : un == 3'd0) sst <= 3'd2;
		3'd2: sst <= 3'd3;
		3'd3: begin sst <= 3'd4; slow_req <= 1'b1; end
		3'd4: if (slow_done) begin
				slow_req <= 1'b0; slow_fpd <= 1'b0; sst <= 3'd5; kill <= 1'b1; xredir_pc <= slow_npc;
			end
		3'd5: sst <= 3'd6;
		3'd6: begin ar_copy <= 1'b1; sst <= 3'd7; xredir <= 1'b1; end
		default: begin sst <= 3'd0; slow_st <= 1'b0; end
		endcase
		if (rst) begin
			slow_st <= 1'b1; sst <= 3'd4; slow_req <= 1'b0; slow_fpd <= 1'b0; xredir <= 1'b0; kill <= 1'b0; kc <= 3'd0;
		end
	end

	// -------------------------------------------------- stores
	reg  [31:0] w_hi;
	always @(posedge clk) w_hi <= int_b;
	wire [63:0] wd = w_sz == 2'd3 ? {w_hi, w_q2 ? w_hi : w_res} : {32'd0, w_res} << {w_pa[2:0], 3'b0};
	wire  [7:0] wb = w_sz == 2'd3 ? w_bm : (w_sz == 2'd0 ? 8'h01 : w_sz == 2'd1 ? 8'h03 : 8'h0f) << w_pa[2:0];
	reg  [63:0] s1_d;
	always @(posedge clk) begin
		s1_v <= w_sv && !rst; s1_hit <= w_hit; s1_qa <= w_pa[29:3]; s1_d <= wd; s1_be <= wb;
		s2_v <= s1_v; s2_qa <= s1_qa[11:0]; s2_be <= s1_be; s3_v <= s2_v; s3_qa <= s2_qa; s3_be <= s2_be;
	end
	assign c_we = f_we || (s1_v && s1_hit);
	assign c_tag = f_we;
	assign c_qa = f_we ? f_qa : s1_qa;
	assign c_d = f_we ? f_d : s1_d;
	assign c_be = f_we ? 8'hff : s1_be;

	reg   [3:0] wh, wt;
	// written with s1, a clock before it counts
	fx_lram #(.W(99), .A(4)) wq (.clk(clk), .we(w_sv && !rst), .wa(wt), .d({w_pa[29:3], wb, wd}), .ra(wh), .q({s_qa, s_be, s_d}));
	reg   [4:0] wn;                        // entries, counted so that full is no subtraction
	assign wq_empty = wn == 5'd0;
	assign wq_full = wn[4:3] != 2'b00;     // leaves room for those on their way
	assign s_valid = !wq_empty;
	always @(posedge clk) begin
		if (w_sv) wt <= wt + 4'd1;
		if (s_valid && s_ready) wh <= wh + 4'd1;
		wn <= wn + {4'd0, s1_v} - {4'd0, s_valid && s_ready};
		if (rst) begin wh <= 4'd0; wt <= 4'd0; wn <= 5'd0; end
	end
`ifdef CHECK
	reg [31:0] e_pc, w_pc;
	always @(posedge clk) if (wn > 5'd15) $fatal(1, "store queue overrun");
	always @(posedge clk) begin e_pc <= ipc[t4.ip]; w_pc <= e_pc; retire_pc <= w_pc; end
	// Each instruction completed or handed over is the one the last led to. By PC
	// slot: what follows it (nf), and its branch's target (nb); jumps from T4.
	reg [31:0] nf [0:7], nb [0:7], njq, e_nf, e_nb, w_nf, w_nb, nx;
	reg        e_cs, nx_v;
	wire       jnow = (use4 || cr1) && !t4.ptr && t4.role == R_J;
	wire [31:0] nj = jnow ? (t4.op[7] ? ixs : val) : njq, after = o_pc + {29'd0, o_len};
	wire       jop = t4.op[7:1] == 7'h0b || t4.op[7:1] == 7'h02 || t4.op == 8'hfb;   // JSB, JMP, RET, RSB, CALLS
	always @(posedge clk) begin
		if (acc0 && o_last) begin
			nf[ipn + {2'b0, o_first}] <= after + (o_disp && isbr ? bsx : 32'd0); nb[ipn + {2'b0, o_first}] <= after + bsx;
		end
		njq <= nj;
		e_nf <= jop ? nj : nf[t4.ip]; e_nb <= nb[t4.ip]; e_cs <= casop(t4.op);
		w_nf <= e_cs ? ctab + cw : e_nf; w_nb <= e_nb;
		if (w_l && !kill) begin
			if (nx_v && w_pc != nx) $fatal(1, "runs %h, next is %h", w_pc, nx);
			nx <= w_bv && tk ? w_nb : w_nf;
		end
		if (sst == 3'd3 && nx_v && slow_pc != nx) $fatal(1, "hands over %h, next is %h", slow_pc, nx);
		if (sst == 3'd4 && slow_done) begin nx <= slow_npc; nx_v <= 1'b1; end
		if (rst) nx_v <= 1'b0;
	end
`endif
	assign slow_hold = pause && slow != 2'd0;
	fx_pace pace (.clk(clk), .rst(rst), .slow(slow), .pause(pause),
		.work(o_valid && !dead || t1.v || d2.v || r1.v || r2.v || r3.v || t4.v || e_v || w_v || slow_st || busy || kill || d0_redir),
		.other(slow_st), .want(f_want), .held(slow_held), .dev(dev),
		.icr(use4 && t4.op == 8'hdb && t4.k == K_PC && t4.rs2 == 4'hd));
`ifdef TRACE
	always @(posedge clk)
		$display("f%b%b im%b w%b dead%b st%b psh%b | t1 %b%b ilk%b d2 %b r %b%b%b t4 %b ph%0d role%0d op%h punt%b mem%b tbm%b miss%b hz%b flt%b busy%b tf%b idle%b wq%0d | e%b w%b mis%b kill%b redir%b %h sst%0d",
			f_valid, f_ready, im_req, o_valid, dead, w_stall, psh, t1.v, d1_ix, ilk, d2.v, r1.v, r2.v, r3.v, t4.v, ph, t4.role, t4.op,
			t4.punt, mem, l_tbm, l_miss, hz, q_pf, busy, tfail, idle, wn, e_v, w_v, mis, kill, redir, redir_pc, sst);
`endif
endmodule
`default_nettype wire
