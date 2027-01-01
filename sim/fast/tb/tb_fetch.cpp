// fe_fetch with 16 lines: they come in order, or go on where the last one says
// it was followed to, and after a flush never with older bytes or targets.
// Targets are written at any time, also between a flush and its redirect. Some lines not every mode may read; the mode
// changes before a redirect. Memory answers with what it held when asked,
// up to 60 clocks later; clearing the lines takes 16.
//   Vfe_fetch SEED CLOCKS
#include "Vfe_fetch.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>
typedef unsigned u32;
static u32 rs;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
int main(int ac, char **av) {
	rs = atoi(av[1]) * 2654435761u | 1; long N = atol(av[2]), clk = 0, lines = 0, flushes = 0, over = 0, late = 0, last = 0; int errs = 0;
	std::map<u32, u32> ver;                   // times a line was rewritten
	auto word = [](u32 va, u32 v, int i) { return (va * 0x9E3779B1u ^ v * 0x85EBCA77u) + i; };
	auto lim = [](u32 va) { return va % 5 ? 3 : (int)(va / 5 % 4); };
	std::map<u32, std::set<unsigned long>> tg; long tks = 0; bool flushed = false;   // targets written since the last flush
	Vfe_fetch t; t.mode = 0; t.rst = 1; t.clk = 0; t.eval();
	auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); clk++; };
	for (int i = 0; i < 3; i++) tick();
	t.rst = 0;
	bool abad = false, asked = false; long bads = 0; bool run = false, stale = false; u32 ava = 0, aver = 0, pc = 0; int al = 0, wait = 1; long fl = 0;
	while (clk < N && errs < 5) {
		t.flush = t.redir = t.im_ack = 0;
		if (t.im_req && !asked) { asked = true; stale = false; ava = t.im_va; aver = ver[ava]; abad = t.mode > lim(ava); al = rnd() % 4 ? rnd() % 6 : rnd() % 60; }
		if (asked && al-- <= 0) {
			t.im_ack = 1; t.im_bad = abad; t.im_lim = lim(ava); for (int i = 0; i < 4; i++) t.im_d[i] = word(ava, aver, i);
			if (stale && clk - fl > 17) late++;
		}
		// new code and a flush, perhaps, then a redirect: what a hand-over does
		if (wait) { if (!--wait) { t.redir = 1; pc = rnd() % 48; t.redir_pc = pc << 4 | (rnd() & 15); run = true; last = clk; } }
		else if (rnd() % 80 == 0) {
			run = false; wait = 2 + rnd() % 6; if (rnd() % 2) t.mode = rnd() % 4;
			if (rnd() % 2) { t.flush = 1; flushed = true; fl = clk; flushes++; for (int i = 0; i < 24; i++) ver[rnd() % 80]++; if (asked) { stale = true; over++; } }
		}
		t.b_we = rnd() % 8 == 0; t.b_set = rnd() % 4 != 0; t.b_pc = rnd() % 4 ? (pc + rnd() % 4) << 4 | rnd() & 15 : rnd() % 768; t.b_tgt = rnd() % 768; t.b_op = rnd() & 1; t.b_cal = rnd() & 1;
		if (t.b_we && t.b_set && !flushed) tg[t.b_pc >> 4].insert((unsigned long)(t.b_pc & 15) << 34 | (unsigned long)t.b_op << 33 | (unsigned long)t.b_cal << 32 | t.b_tgt);
		if (t.flush) tg.clear();
		if (t.redir) flushed = false;
		t.f_ready = rnd() % 3 != 0; t.eval();
		if (run && !t.redir && t.f_valid && t.f_ready) {
			lines++; last = clk;
			if (t.f_va != pc) { errs++; printf("clock %ld: line %x want %x\n", clk, t.f_va, pc); }
			if (t.f_bad != (t.mode > lim(pc))) { errs++; printf("clock %ld: line %x mode %d bad %d\n", clk, pc, t.mode, t.f_bad); }
			if (t.f_bad) { bads++; run = false; }
			else for (int i = 0; i < 4; i++) if (t.f_data[i] != word(pc, ver[pc], i)) { errs++; printf("clock %ld: line %x has old bytes\n", clk, pc); break; }
			if (t.f_tk && !t.f_bad) {
				tks++; if (!tg[pc].count((unsigned long)t.f_bo << 34 | (unsigned long)t.f_bop << 33 | (unsigned long)t.f_cal << 32 | t.f_to)) { errs++; printf("clock %ld: line %x followed to %x, never written\n", clk, pc, t.f_to); }
				pc = t.f_to >> 4;
			} else pc++;
		}
		if (t.im_ack) asked = false;
		tick();
		if (run && clk - last > 400) { errs++; printf("clock %ld: stuck\n", clk); }
	}
	printf("%s fetch: %ld clocks, %ld lines, %ld flushes, %ld during a fill, %ld fills came after the clearing, %ld bad lines, %ld followed\n", errs ? "FAIL" : "PASS", clk, lines, flushes, over, late, bads, tks);
	return errs != 0;
}
