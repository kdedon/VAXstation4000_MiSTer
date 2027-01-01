// tb_held.cpp - Vheld_tb SEED CLOCKS
#include "Vheld_tb.h"
#include "Vheld_tb___024root.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c, char **v) {
	Verilated::commandArgs(c, v); int s = atoi(v[1]); long n = atol(v[2]); Verilated::randSeed(s);
	auto *t = new Vheld_tb; t->seed = s; t->clk = t->clk50 = 0; t->eval();
	auto &xd = t->rootp->held_tb__DOT__xrom__DOT__x_d; auto &md = t->rootp->held_tb__DOT__src__DOT__m_rdat; auto &rd = t->rootp->held_tb__DOT__dma__DOT__rdat;
	const QData BX = 0xDEADBEEF0BADF00DULL; const IData BM = 0xDEADBEEF; long xl = 0, ml = 0;
	for (long i = 0; i < n; i++) {
		bool u = t->inuse; if (!u) xd = BX; md = BM; t->clk = 1; t->clk50 = i & 1; t->eval();
		bool x = !u && xd != BX, m = md != BM; xl += x; ml += m;
		const char *e = x && t->moved & 2 ? "x_d loaded at the edge that changes q" : m && t->moved & 1 ? "m_rdat loaded at the edge that changes rdat" :
			t->acked && !m && i & 1 ? "acknowledge without data" : t->acked && m && md != rd ? "m_rdat is not rdat" : nullptr;
		if (e && i > 40) { printf("held: %s, clock %ld\n", e, i); return 1; }
		t->clk = 0; t->eval();
	}
	auto k = [&](int i) { return (unsigned long long)t->n[i]; };
	printf("PASS %d: DMA %llu taken, %llu writes; CPU %llu, %llu writes; of them page tables %llu, %llu writes; %llu accesses waited for those; %ld answers, %ld ROM words\n",
		s, k(0), k(1), k(2), k(3), k(4), k(5), k(6), ml, xl);
	return k(1) && k(3) && k(5) && k(6) && ml && k(7) ? 0 : 1;
}
