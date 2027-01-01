// Clocks per instruction of recorded programs on the cache and the memory.
// Words of a trace: bits 31:30 0 instruction fetch (29:26 bits 12:9 of the
// virtual address), 1 read, 2 write (27:26 bytes 1, 2, 4, less), 3 an
// instruction; 25:0 the physical address. Files x_0.zst, x_1.zst are one program.
// The pipeline is a rule: BASE clocks an instruction, an 8 KB instruction and a
// 32 KB data cache, 8 stores in a queue, loads wait until it is empty.
#include "Vl2_tb.h"
#include "svdpi.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <deque>
#include <map>
#include <string>
#include <vector>
typedef uint32_t u32;
static Vl2_tb c; static int ph = 0; static long now = 0;
struct S { u32 qa, be; }; static std::deque<S> q;
static void tick() {
	c.s_valid = !q.empty(); if (!q.empty()) { c.s_qa = q[0].qa; c.s_be = q[0].be; }
	c.eval(); bool r = c.s_valid && c.s_ready;
	c.clk = 1;
#ifdef OLDMEM
	c.clk50 = ph;
#endif
	c.eval(); ph ^= 1; c.ph = ph; c.clk = 0; c.eval(); now++;
	if (r) q.pop_front();
	if (c.bad) { printf("FAIL a rule broken\n"); exit(1); }
}
int main(int ac, char **av) {
	double base = getenv("BASE") ? atof(getenv("BASE")) : 3.3; int li = getenv("LI") ? atoi(getenv("LI")) : 9;
	std::map<std::string, std::pair<double, double>> g; std::map<std::string, long> gm, gw;
	c.rst = c.mrst = 1; for (int i = 0; i < 40; i++) tick(); c.mrst = 0; while (!c.ready) tick(); c.rst = 0; for (int i = 0; i < 9000; i++) tick();
	std::vector<u32> it(1 << li, ~0u), dt(4096, ~0u); u32 b[65536];
	for (int f = 1; f < ac; f++) {
		std::string n = av[f]; FILE *p = popen(("zstd -dc " + n).c_str(), "r"); std::vector<u32> v; size_t k;
		while ((k = fread(b, 4, 65536, p)) > 0) v.insert(v.end(), b, b + k);
		pclose(p); if (v.size() < 100000) continue;
		n = n.substr(n.rfind('/') + 1); n = n.substr(0, n.find('_'));
		double t = 0; long ni = 0, t0 = 0, m0 = 0, w0 = 0; u32 last = ~0u; for (auto &x : it) x = ~0u;
		for (size_t i = 0; i < v.size(); i++) {
			if (i == v.size() / 5) { ni = 0; t0 = now; m0 = c.n_miss; w0 = c.n_wb; }   // the first part only fills the caches
			u32 w = v[i], pa = w & 0x3FFFFFF;
			switch (w >> 30) {
			case 3: ni++; for (t += base; t >= 1; t--) tick(); break;
			case 0: {
				u32 l = pa >> 4; if (l == last) break;
				last = l; int x = ((w >> 26 & 15) << 5 | (l & 31) | (l >> 5 & ~15u) << 5) & ((1 << li) - 1); if (it[x] == l) break;
				it[x] = l; c.im_req = 1; c.im_pa = l; do tick(); while (!c.im_ack); tick(); c.im_req = 0; tick(); break; }
			case 1: {
				u32 a = pa >> 3; int x = a & 4095; if (dt[x] == a) break;
				dt[x] = a; dt[x ^ 1] = a ^ 1; while (!q.empty()) tick();
				c.dm_req = 1; c.dm_pa = pa; do tick(); while (!c.dm_done); tick(); c.dm_req = 0; for (int j = 0; j < 5; j++) tick(); break; }
			default: {
				int z = w >> 26 & 3; while (q.size() >= 8) tick();
				q.push_back({pa >> 3, (z == 0 ? 1u : z == 1 ? 3u : z == 2 ? 15u : 1u) << (pa & 7) & 255}); }
			}
		}
		g[n].first += now - t0; g[n].second += ni; gm[n] += c.n_miss - m0; gw[n] += c.n_wb - w0;
	}
	double s = 0; for (auto &x : g) { double y = x.second.first / x.second.second; s += y; printf("%-6s %5.2f clocks, %5.2f lines read, %5.2f written per 100\n", x.first.c_str(), y, 100 * gm[x.first] / x.second.second, 100 * gw[x.first] / x.second.second); }
	s /= g.size(); printf("mean   %5.2f clocks an instruction, %.1f M/s at 100 MHz\n", s, 100 / s);
}
