// fx_int against an instruction-level model: random operations every clock or
// with gaps, few registers so that most operands are still in flight
#include "Vfx_int.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <deque>
typedef uint32_t u32;
enum { MOV, MCOM, MNEG, ADD, SUB, CMP, TST, BIS, BIC, XOR, ADWC, SBWC, MOVZB, CVTBL, CVTWL, NOPS };
int main(int c, char **v) {
	srand(c > 1 ? atoi(v[1]) : 1); long N = 400000, errs = 0, brs = 0;
	Vfx_int t; u32 r[16] = {}; int cc = 0;
	struct E { u32 res, mask; int cc; long at; }; std::deque<E> q; struct B { int tk; long at; }; std::deque<B> bq;
	auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); };
	t.clk = 0; t.rst = 1; t.i_valid = t.kill = t.cc_we = t.i_chold = t.i_cset = t.i_za = t.i_zb = 0; t.x_we = 0; for (int i = 0; i < 5; i++) tick(); t.rst = 0;
	for (int i = 0; i < 16; i++) { t.x_we = 1; t.x_rd = i; t.x_d = r[i] = rand() * 2u + rand(); tick(); } t.x_we = 0;
	int ccexp = 0;
	for (long n = 0; n < N && errs < 5; n++) {
		bool go = rand() % 5; t.i_valid = go;
		if (go) {
			int op = rand() % NOPS, sz = op >= ADWC ? 2 : rand() % 3, ra = rand() % 4, rb = rand() % 4, rd = rand() % 4;
			bool ai = rand() % 4 == 0, bi = rand() % 4 == 0;
			auto rnd = [&]() -> u32 { switch (rand() % 4) { case 0: return rand() % 3 - 1; case 1: return 0x80u << (8 * (rand() % 3)); default: return rand() * 2u + rand(); } };
			u32 ia = rnd(), ib = rnd(), a = ai ? ia : r[ra], b = bi ? ib : r[rb];
			int bits = 8 << sz; u32 m = sz == 2 ? ~0u : (1u << bits) - 1; auto sx = [&](u32 x) { return (int64_t)(int32_t)(x << (32 - bits)) >> (32 - bits); };
			u32 am = a & m, bm = b & m, res = 0; int V = 0, C = cc & 1, cin = cc & 1; int64_t s = 0; bool bz = false; bool wr = true, neg = false, setn = false;
			t.i_nota = t.i_notb = t.i_logic = t.i_lnot = t.i_borrow = t.i_ckeep = t.i_cmp = 0; t.i_cin = t.i_lop = t.i_ext = 0;
			switch (op) {
			case MOV: res = a; t.i_logic = 1; t.i_ckeep = 1; break;
			case MCOM: res = ~a; t.i_logic = 1; t.i_lnot = 1; t.i_ckeep = 1; break;
			case MNEG: res = -a; s = -sx(a); V = s != sx(res); C = am != 0; t.i_nota = 1; t.i_bimm = 1; bz = true; t.i_cin = 1; t.i_borrow = 1; break;
			case ADD: res = a + b; s = sx(a) + sx(b); V = s != sx(res); C = ((uint64_t)am + bm) >> bits & 1; break;
			case SUB: res = b - a; s = sx(b) - sx(a); V = s != sx(res); C = bm < am; t.i_nota = 1; t.i_cin = 1; t.i_borrow = 1; break;
			case CMP: res = a - b; wr = false; C = am < bm; setn = true; neg = sx(a) < sx(b); t.i_notb = 1; t.i_cin = 1; t.i_borrow = 1; t.i_cmp = 1; break;
			case TST: res = a; wr = false; C = 0; t.i_logic = 1; break;
			case BIS: res = a | b; t.i_logic = 1; t.i_lop = 1; t.i_ckeep = 1; break;
			case BIC: res = ~a & b; t.i_logic = 1; t.i_lop = 2; t.i_ckeep = 1; break;
			case XOR: res = a ^ b; t.i_logic = 1; t.i_lop = 3; t.i_ckeep = 1; break;
			case ADWC: res = a + b + cin; s = sx(a) + sx(b) + cin; V = s != sx(res); C = ((uint64_t)a + b + cin) >> 32; t.i_cin = 2; break;
			case SBWC: res = b - a - cin; s = sx(b) - sx(a) - cin; V = s != sx(res); C = (uint64_t)b < (uint64_t)a + cin; t.i_nota = 1; t.i_cin = 3; t.i_borrow = 1; break;
			case MOVZB: res = a & 255; t.i_logic = 1; t.i_ext = 1; t.i_ckeep = 1; break;
			case CVTBL: res = (int32_t)(int8_t)a; t.i_logic = 1; t.i_ext = 5; t.i_ckeep = 1; break;
			case CVTWL: res = (int32_t)(int16_t)a; t.i_logic = 1; t.i_ext = 6; t.i_ckeep = 1; break;
			}
			int Nf = setn ? neg : (res >> (bits - 1)) & 1, Z = (res & m) == 0; bool setcc = rand() % 4;
			if (setcc) cc = Nf << 3 | Z << 2 | V << 1 | C;
			if (wr) r[rd] = (r[rd] & ~m) | (res & m);
			t.i_ra = ra; t.i_rb = rb; t.i_rd = rd; t.i_aimm = ai; t.i_bimm = bi || bz; t.i_a = ia; t.i_b = bz ? 0 : ib; t.i_we = wr; t.i_size = sz; t.i_cc = setcc;
		}
		t.i_la = t.i_lb = go;
		tick();
		if (!q.empty() && q.front().at == n + 1) {
			E e = q.front(); if (!t.o_valid || ((t.o_res ^ e.res) & e.mask)) { errs++; printf("clock %ld: result %x want %x\n", n, t.o_res, e.res); }
			ccexp = e.cc; q.pop_front(); E z = e; z.at = -1; static int pend = -1;
			if (pend >= 0) {} pend = ccexp;
		}
	}
	t.i_valid = 0; for (int i = 0; i < 6; i++) tick();
	if (t.psl_cc != cc) { errs++; printf("cc %x want %x\n", t.psl_cc, cc); }
	for (int i = 0; i < 16; i++) { if (t.o_regs[i] != r[i]) { errs++; printf("r%d %x want %x\n", i, t.o_regs[i], r[i]); } }
	printf("%s int: %ld clocks\n", errs ? "FAIL" : "PASS", N); return errs != 0;
}
