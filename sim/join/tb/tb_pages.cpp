// code_pages with 16 pages: after a store to a page that a line was asked from
// since the last flush, dirty must follow within 4 clocks without a store
// of the pipeline (it is stopped long before an REI ends) and stay until the
// next flush. A line asked for in the clock of a flush does not count: fe_fetch
// drops what was under way then. How often it is set without need is only counted.
//   Vcode_pages SEED CLOCKS
#include "Vcode_pages.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
typedef unsigned u32;
static u32 rs;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
int main(int ac, char **av) {
	rs = atoi(av[1]) * 2654435761u | 1; long N = atol(av[2]), need = 0, flushes = 0, extra = 0, both = 0; int errs = 0;
	Vcode_pages t; t.rst = 1; t.clk = 0; t.eval();
	auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); };
	for (int i = 0; i < 3; i++) tick();
	t.rst = 0; u32 marks = 0; int due = -1; bool real = false; u32 rate = 8, frate = 60;
	for (long c = 0; c < N && errs < 5; c++) {
		if (c % 1000 == 0) { rate = 2 + rnd() % 30; frate = 20 + rnd() % 200; }
		t.mark = rnd() % rate == 0; t.m_pa = (rnd() % 16) << 7 | rnd() % 128;
		t.s_we = rnd() % rate == 0; t.s_qa = (rnd() % 16) << 8 | rnd() % 256;
		t.o_we = rnd() % rate == 0; t.o_qa = (rnd() % 16) << 8 | rnd() % 256;
		t.flush = rnd() % frate == 0; if (t.s_we && t.o_we) both++;
		// a mark counts for the stores of later clocks; a store with the flush, for the lines before it
		bool hit = t.s_we && marks >> (t.s_qa >> 8) & 1 || t.o_we && marks >> (t.o_qa >> 8) & 1;
		if (t.flush) { flushes++; if (t.dirty && !real) extra++; marks = 0; due = -1; real = false; }
		else if (hit) { real = true; if (due < 0) due = 4; }
		if (t.mark && !t.flush) marks |= 1u << (t.m_pa >> 7);
		tick(); if (due > 0 && !t.s_we) due--;
		if (due == 0) { need++; if (!t.dirty) { errs++; printf("clock %ld: store to code not seen\n", c); due = -1; real = false; } }
	}
	printf("%s pages: %ld clocks, %ld flushes, %ld of them without need, %ld times two stores at once\n", errs ? "FAIL" : "PASS", N, flushes, extra, both); return errs != 0;
}
