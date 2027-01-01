// fe_walk against gen_walk.py's component lists, with random fetch delays and
// output stalls; a run that ends early by a redirect is checked as far as it got
#include "Vfe_walk.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <vector>
int main(int c, char **v) {
	FILE *f = fopen(v[1], "r"); int slowrun = c > 2 ? atoi(v[2]) : 0; srand(1);
	Vfe_walk t; unsigned pc, nb, nc; long clk = 0, comps = 0, insn = 0, errs = 0, progs = 0;
	t.rst = 1; for (int i = 0; i < 4; i++) { t.clk = 0; t.eval(); t.clk = 1; t.eval(); } t.rst = 0;
	while (fscanf(f, " P %x %u %u", &pc, &nb, &nc) == 3 && errs < 5) {
		std::vector<unsigned> m(nb); for (auto &x : m) fscanf(f, "%x", &x);
		struct C { unsigned a[14]; }; std::vector<C> e(nc);
		for (auto &x : e) for (int i = 0; i < 14; i++) fscanf(f, (i >= 9 && i <= 11) ? "%x" : "%u", &x.a[i]);
		unsigned line = pc & ~15u, at = pc; size_t k = 0; int wait = 0, idle = 0;
		size_t stop = (slowrun && rand() % 4 == 0) ? rand() % nc : nc;
		t.redir = 1; t.redir_pc = pc; t.f_valid = 0; t.o_stall = 0;
		t.clk = 0; t.eval(); t.clk = 1; t.eval(); t.redir = 0; clk++;
		while (k < stop && errs < 5) {
			t.clk = 0; t.f_valid = wait == 0; t.f_bad = 0; t.f_va = line >> 4; t.f_tk = 0;
			for (int w = 0; w < 4; w++) { t.f_data[w] = 0; for (int b = 0; b < 4; b++) {
				unsigned a = line + w * 4 + b - pc; t.f_data[w] |= (a < nb ? m[a] : (rand() & 255)) << (8 * b); } }
			t.o_stall = slowrun ? rand() % 3 == 0 : 0; t.eval();
			bool took = t.f_valid && t.f_ready;
			if (t.o_valid && !t.o_stall) {
				C &x = e[k]; unsigned n = x.a[12];
				unsigned mask = n >= 4 ? ~0u : (1u << (8 * n)) - 1;
				unsigned g[14] = {t.o_first, t.o_last, t.o_slow, t.o_spec, t.o_index, t.o_imm, t.o_disp, t.o_immq,
					x.a[3] || x.a[5] ? t.o_num : x.a[8], x.a[0] ? t.o_op : x.a[9], x.a[3] ? t.o_sb : 0u, t.o_data & mask, n, t.o_len};
				bool bad = t.o_pc != at; for (int i = 0; i < 14; i++) bad |= g[i] != x.a[i];
				if (bad) { errs++; printf("prog %ld comp %zu pc %x/%x:", progs, k, t.o_pc, at);
					for (int i = 0; i < 14; i++) printf(" %x/%x", g[i], x.a[i]); puts(""); }
				at += x.a[13]; insn += x.a[1]; k++; comps++; idle = 0;
			} else if (++idle > 200) { errs++; printf("prog %ld stuck at comp %zu\n", progs, k); }
			t.clk = 1; t.eval(); clk++;
			if (took) { line += 16; wait = slowrun ? rand() % 4 : 0; } else if (wait) wait--;
		}
		progs++;
	}
	printf("%s walk: %ld programs, %ld instructions, %ld components, %.3f clocks per component\n",
		errs ? "FAIL" : "PASS", progs, insn, comps, (double)clk / comps);
	return errs != 0;
}
