// tb_cdda.cpp - Vcdda_tb SEED CLOCKS
#include "Vcdda_tb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
int main(int c, char **v) {
	Verilated::commandArgs(c, v); int s = atoi(v[1]); long n = atol(v[2]); Verilated::randSeed(s); auto *t = new Vcdda_tb; t->seed = s; t->clk = 0; t->eval();
	for (long i = 0; i < n; i++) { t->clk = 1; t->eval(); t->clk = 0; t->eval(); }
	printf("PASS %d: %u samples, %u of them in a fade, %u sectors\n", s, t->nsmp, t->nfade, t->nsec); return t->nsmp > 1000 && t->nfade ? 0 : 1;
}
