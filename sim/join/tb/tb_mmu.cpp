// mmu.v with random requests on the pipeline's port, the CPU's references and
// page table changes at the same time: Vmmu SEED REQUESTS. A change is a store to an entry,
// then TBIS or TBIA. An answer must fit the tables as they are, or, if they changed since
// it was asked, as they were. The CPU has no reference under way at an IPR write.
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <vector>
#include "Vmmu.h"
#include "verilated.h"
typedef uint32_t u32;
static u32 rs; static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static const u32 WORDS = 1u << 23, SPT = 0x10000, P0T = 0x20000, P1T = 0x24000;   // P0T, P1T: physical; seen at S0 pages 0 and 32
static const u32 SLR = 700, P0LR = 1100, P1LR = 0x1FFC00;
static bool acc(int p, int m, bool w) {
	static const int wr[16] = {0,0,1,0,4,2,1,0,3,2,1,0,3,2,1,0}, rd[16] = {0,0,1,1,4,2,2,2,3,3,3,3,4,4,4,4};
	return m < (w ? wr[p] : rd[p]);
}
struct Ans { bool fail; u32 pte, at; };
int main(int ac, char **av) {
	rs = atoi(av[1]) * 2654435761u | 1; long N = atol(av[2]); Vmmu t; std::vector<u32> mem(WORDS, 0);
	auto pfn = [&] { return rnd() % 50 ? rnd() % 0x10000 : 0x10000 + rnd() % 0x100000; };
	auto pte = [&](u32 f) { return (rnd() % 8 ? 1u << 31 : 0) | (rnd() % 4 ? 4 : rnd() % 16) << 27 | (rnd() % 3 ? 1u << 26 : 0) | f; };
	auto tabs = [&](u32 v) { u32 f = ((v < 32 ? P0T : P1T) >> 9) + v % 32; return (rnd() % 10 ? 1u << 31 : 0) | 2u << 27 | 1u << 26 | (rnd() % 20 ? f : 0x20000); };
	for (u32 v = 0; v < SLR; v++) mem[(SPT >> 2) + v] = v < 64 ? tabs(v) : pte(pfn());
	for (u32 v = 0; v < 2048; v++) { mem[(P0T >> 2) + v] = pte(pfn()); mem[(P1T >> 2) + v] = pte(pfn()); }
	auto look = [&](u32 va, bool wr, int mode, bool fetch) {
		u32 v = va >> 9 & 0x1FFFFF, a; Ans f{true, 0, 0};
		if (va >> 30 == 3) return f;
		if (va >> 31) { if (v >= SLR) return f; a = SPT + 4 * v; }
		else {
			if (va >> 30 ? v < P1LR : v >= P0LR) return f;
			u32 s = (va >> 30 ? 32 * 512 + 4 * (v - P1LR) : 4 * v), e = mem[(SPT >> 2) + (s >> 9)]; if (!(e >> 31) || (e & 0x1FFFFF) >= 0x10000) return f;
			a = (e & 0x1FFFFF) << 9 | s & 511;
		}
		u32 e = mem[a >> 2]; if (!acc(e >> 27 & 15, mode, wr) || !(e >> 31)) return f;
		return Ans{!fetch && (e & 0x1FFFFF) >= 0x10000, e & 0x1FFFFF | (e >> 27 & 15) << 21 | (e >> 26 & 1) << 25, a};
	};
	auto page = [&] { u32 k = rnd() % 10; return k < 5 ? (rnd() % (rnd() % 20 ? 40 : 1200)) * 32 % 1201 << 9 : k < 8 ? 0x80000000u + ((64 + rnd() % (rnd() % 20 ? 30 : 700)) << 9) : k < 9 ? 0x7FF80000u + (rnd() % 40 << 9) : rnd() & ~511u; };
	long clk = 0; bool ack = false, stb = false; int al = 0, errs = 0;
	auto tick = [&] {
		t.eval(); bool na = ack; u32 d = t.UT_DAT_I;
		if (stb && !ack && !t.UT_STB_O) { errs++; printf("clock %ld: reference given up\n", clk); } stb = t.UT_STB_O;
		if (!t.UT_STB_O) { na = false; al = rnd() % 3 ? rnd() % 4 : rnd() % 20; }
		else if (!ack && al-- <= 0) { na = true; u32 a = t.UT_ADR_O >> 2; if (a >= WORDS) { if (!t.IN_STB_I) { errs++; printf("clock %ld: reference past the memory %08x\n", clk, t.UT_ADR_O); } d = 0; } else if (t.UT_WE_O) { for (int i = 0; i < 4; i++) if (t.UT_SEL_O >> i & 1) mem[a] = mem[a] & ~(255u << 8 * i) | t.UT_DAT_O & 255u << 8 * i; } else d = mem[a]; }
		bool a = t.x_ack; t.clk = 1; t.eval(); t.clk = 0; if (a) t.x_req = 0; t.UT_ACK_I = ack = na; t.UT_DAT_I = d; t.eval(); clk++;
	};
	t.rst = 1; t.mem_mb = 32; t.tb_off = 0; t.x_req = 0; t.ipr_we = 0; t.IN_STB_I = 0; t.cpu_stb = 0; t.in_pmem = t.in_wint = t.in_probe = t.in_con = t.in_mcheck = 0; t.IN_SEL_I = 15; t.F_VA = 0; t.f_wr = 0; t.f_mode = 0;
	for (int i = 0; i < 5; i++) tick(); t.rst = 0;
	auto ipr = [&](int a, u32 d) { t.ipr_we = 1; t.ipr_adr = a; t.ipr_dat = d; tick(); t.ipr_we = 0; };
	ipr(12, SPT); ipr(13, SLR); ipr(8, 0x80000000u); ipr(9, P0LR); ipr(10, 0x80000000u + 32 * 512 - 4 * P1LR); ipr(11, P1LR); ipr(56, 1); for (int i = 0; i < 3; i++) tick();
	long n = 0, fails = 0, chg = 0, over = 0, refs = 0, flts = 0, sets = 0, t0 = 0; Ans before{}; bool changed = false, busy = false, cpu = false; int inv = 0, itlb = 0, gap = 0; u32 iva = 0; u32 ca = 0, cw = 0;   // the entry changed last, and what it was
	while (n < N && errs < 5) {
		if (!busy && !t.x_req && rnd() % 4 == 0) { busy = true; changed = false; t0 = clk; t.x_req = 1; t.x_va = page() | rnd() & 511; t.x_wr = rnd() % 3 == 0; t.x_if = !t.x_wr && rnd() % 2; t.x_mode = rnd() & 3; t.eval();
			if (inv) { changed = true; std::swap(mem[ca], cw); before = look(t.x_va, t.x_wr, t.x_mode, t.x_if); std::swap(mem[ca], cw); } }
		t.ipr_we = 0;
		if (inv) { if (!--inv) { t.ipr_we = 1; t.ipr_adr = itlb; t.ipr_dat = iva; if (busy) { over++; changed = true; } gap = 4; } }
		else if (gap) gap--;
		else if (!cpu && rnd() % 25 == 0) {              // a table entry changes, the invalidation soon after
			chg++; u32 v = busy && rnd() % 2 ? t.x_va & ~511u : page(), a = 0, w = v >> 9 & 0x1FFFFF; itlb = 58; iva = v;
			if (rnd() % 12 == 0) { w = rnd() % 64; a = SPT + 4 * w; itlb = 57; iva = 0; if (busy) { changed = true; before = look(t.x_va, t.x_wr, t.x_mode, t.x_if); } ca = a >> 2; cw = mem[ca]; mem[ca] = tabs(w); inv = 1 + rnd() % 4; }
			else {
				if (v >> 31 ? v >> 30 != 3 && w >= 64 && w < SLR : v >> 30 ? w >= P1LR : w < P0LR) a = v >> 31 ? SPT + 4 * w : v >> 30 ? P1T + 4 * (w - P1LR) : P0T + 4 * w;
				if (a) { if (busy) { changed = true; before = look(t.x_va, t.x_wr, t.x_mode, t.x_if); } ca = a >> 2; cw = mem[ca]; mem[ca] = pte(pfn()); if (rnd() % 8 == 0) { itlb = 57; } inv = 1 + rnd() % 4; }
			}
		} else if (!cpu && rnd() % 6 == 0) {
			cpu = true; t.IN_ADR_I = page() | rnd() & 508; t.IN_WE_I = 0; t.in_wint = 0; t.in_mode = rnd() & 3; t.in_pmem = rnd() % 5 == 0; if (t.in_pmem) t.IN_ADR_I = rnd() % (WORDS * 4) & ~3u; t.IN_STB_I = t.cpu_stb = 1; refs++;
		}
		tick();
		if (busy && t.x_ack) {
			n++; busy = false; Ans w = look(t.x_va, t.x_wr, t.x_mode, t.x_if); auto same = [&](Ans &a) { return t.x_fail == a.fail && (a.fail || t.x_pte == a.pte); };
			if (t.x_ackif != t.x_if || !same(w) && !(changed && same(before))) { errs++; printf("clock %ld: %08x write %d mode %d fetch %d: %d %07x want %d %07x, changed %d\n", clk, t.x_va, t.x_wr, t.x_mode, t.x_if, t.x_fail, t.x_pte, w.fail, w.pte, changed); }
			fails += t.x_fail; if (t.x_wr && !t.x_fail) { sets++; if (!changed && !(t.x_pte >> 25)) { errs++; printf("clock %ld: %08x written, M clear\n", clk, t.x_va); } }
		} else if (t.x_ack) { errs++; printf("clock %ld: answer to nothing\n", clk); }
		if (cpu && (t.IN_ACK_O || t.flt)) {
			Ans w = t.in_pmem ? Ans{false, t.IN_ADR_I >> 9, 0} : look(t.IN_ADR_I, false, t.in_mode, true); bool pn = !w.fail && (w.pte & 0x1FFFFF) >= 0x10000; u32 d = w.fail || pn ? 0 : mem[(w.pte & 0x1FFFFF) << 7 | t.IN_ADR_I >> 2 & 127];
			// a page table outside the memory reads as zeros for the CPU: a fault too
			if (t.flt != w.fail || !w.fail && t.IN_DAT_O != d) { errs++; printf("clock %ld: CPU at %08x: fault %d %08x want %d %08x\n", clk, t.IN_ADR_I, t.flt, t.IN_DAT_O, w.fail, d); }
			flts += t.flt; cpu = false; t.IN_STB_I = t.cpu_stb = 0; tick(); auto got = [&] { if (t.x_ack) { if (!busy) { errs++; printf("clock %ld: answer to nothing\n", clk); } busy = false; n++; } }; got(); while (t.flt || ack) { tick(); got(); }
		}
		if (busy && clk - t0 > 3000) { errs++; printf("clock %ld: no answer\n", clk); }
	}
	printf("%s mmu port: %ld requests, %ld fail, %ld for writes, %ld table changes, %ld IPR writes during a request, %ld references of the CPU, %ld faults\n", errs ? "FAIL" : "PASS", n, fails, sets, chg, over, refs, flts);
	return errs != 0;
}
