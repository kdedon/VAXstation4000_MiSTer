// fx_load against a model: random mapping, cache contents, addresses, sizes
#include "Vfx_load.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <deque>
typedef uint32_t u32; typedef uint64_t u64;
static u32 r32() { return rand() * 2u ^ rand() << 9; }
int main(int c, char **v) {
	srand(c > 1 ? atoi(v[1]) : 1); Vfx_load t; long errs = 0, N = 600000, hits = 0, tbm = 0, acv = 0;
	struct TE { u32 vpn, pfn; int pr; bool ok, m; } tb[64] = {}; struct CE { u32 tag; u64 d; bool ok; }; static CE cache[4096], ocache[4096]; TE otb[64]; long near_h = 0;
	struct E { bool v, tbmiss, ac, miss, cross; u32 d, va, ci, pa; int sz; bool sg, wr, old; }; std::deque<E> q(3, E{});
	t.rst = 1; t.i_valid = t.tb_we = t.tb_clr = t.c_we = t.x_clr = 0; t.mapen = 1; t.mem_mb = 512; long clrs = 0;
	auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); }; t.clk = 0; for (int i = 0; i < 8; i++) tick(); t.rst = 0;
	auto may = [](int p, int m, bool w) { // least privileged mode that may read, write
		static const int rd[16] = {-1,-1,0,0,3,1,1,1,2,2,2,2,3,3,3,3}, wr[16] = {-1,-1,0,-1,3,1,0,-1,2,1,0,-1,2,1,0,-1};
		return m <= (w ? wr[p] : rd[p]); };
	u32 vpns[96], pfns[96]; for (int i = 0; i < 96; i++) { vpns[i] = r32() & 0x7fffff; pfns[i] = (r32() & 0x1fffff); if (i & 1) pfns[i] = pfns[i - 1] ^ 0x40000; }
	int mode = 0; bool map = true;
	for (long n = 0; n < N && errs < 5; n++) {
		if (n % 5000 == 0) { t.i_valid = t.tb_we = t.c_we = 0; for (int i = 0; i < 6; i++) { tick(); } q.assign(3, E{}); mode = rand() & 3; map = rand() % 4; t.mode = mode; t.mapen = map; }
		int k = rand() % 96; t.tb_we = 0; t.c_we = 0; t.x_clr = 0;
		u32 va = vpns[rand() % 96] << 9 | (rand() & 0x1ff); if (!map) va = pfns[k] << 9 | (rand() & 0x1ff);
		u32 idx = r32(), dis = r32(); int sc = rand() & 3, sz = rand() % 3; bool sg = rand() & 1, wr = rand() & 1;
		E e{}; e.v = t.i_valid = rand() % 8 != 0; t.i_index = idx; t.i_disp = dis; t.i_scale = sc; t.i_base = va - dis - (idx << sc); t.i_size = sz; t.i_sign = sg; t.i_wr = wr;
		TE &x = tb[va >> 9 & 63]; bool th = !map || (x.ok && x.vpn == va >> 9 && (!wr || x.m)); u32 pa = (map ? x.pfn << 9 : va & 0x3ffffe00) | (va & 0x1ff);
		e.va = va; e.pa = pa; e.ci = pa >> 3 & 4095; e.tbmiss = !th; e.ac = th && map && !may(x.pr, mode, wr); int nb = 1 << sz; e.cross = (va & 7) + nb > 8;
		CE &l = cache[pa >> 3 & 4095]; e.miss = !(l.ok && l.tag == pa >> 15);
		u32 m = nb == 4 ? ~0u : (1u << 8 * nb) - 1; e.d = (u32)(l.d >> 8 * (pa & 7)) & m; if (sg && nb < 4 && e.d >> (8 * nb - 1)) e.d |= ~m;
		e.sz = sz; e.sg = sg; e.wr = wr;
		q.push_back(e);
		// the writes below take effect for operations two or more clocks on
		static int hold = 0; if (rand() % 6 == 0) {
			int j = rand() % 96; bool busy = false; (void)hold;
			if (rand() & 1) { u32 vp = vpns[j]; int pr = rand() & 15; if (pr == 1) pr = 4;
				// no read of that entry may be in clock 2 at the write: leave a gap
				t.i_valid = 0; q.back().v = false; tick(); E g{}; q.push_back(g); q.pop_front();
				t.tb_we = 1; t.tb_vpn = vp; bool md = rand() % 4; t.tb_pte = md << 25 | pr << 21 | pfns[j]; tb[vp & 63] = {vp, pfns[j], pr, true, md}; busy = true; q.push_back(E{}); }
			else { t.i_valid = 0; q.back().v = false; for (int i = 0; i < 2; i++) { tick(); q.push_back(E{}); }
				u32 qa = pfns[j] << 6 | (rand() & 63); CE &w = cache[qa & 4095]; u64 d = (u64)r32() << 32 | r32(); int be = rand() & 1 ? 255 : rand() & 255; bool same = w.ok && w.tag == qa >> 12;
				if (!same) be = 255; for (int b = 0; b < 8; b++) if (be >> b & 1) w.d = (w.d & ~(255ull << 8 * b)) | (d & 255ull << 8 * b); w.tag = qa >> 12; w.ok = true;
				t.c_we = 1; t.c_tag = !same; t.c_qa = qa; t.c_d = d; t.c_be = be; busy = true; q.push_back(E{}); }
			if (busy) { t.eval(); tick(); t.tb_we = t.c_we = 0; tick(); q.push_back(E{}); for (int i = 0; i < 6; i++) { tick(); } q.assign(3, E{}); continue; }
		}
		// a translation or a line written among lookups: until it is there they may
		// miss; what does hit must be as before the write or as after it
		static int near = 0;
		if (!near && rand() % 24 == 0 && map) {
			memcpy(ocache, cache, sizeof cache); memcpy(otb, tb, sizeof tb);
			E &y = q[q.size() - 1 - rand() % 3]; u32 vp = y.va >> 9; TE &z = tb[vp & 63]; near = 5;
			if (y.v && (rand() & 1)) { int j = rand() % 96; t.tb_we = 1; t.tb_vpn = vp; t.tb_pte = 1u << 25 | 4 << 21 | pfns[j]; z = {vp, pfns[j], 4, true, true}; }
			else if (y.v && z.ok && z.vpn == vp) { u32 pp = z.pfn << 9 | (y.va & 511); u64 d = (u64)r32() << 32 | r32(); CE &w = cache[pp >> 3 & 4095]; w = {pp >> 15, d, true}; t.c_we = t.c_tag = 1; t.c_qa = pp >> 3; t.c_d = d; t.c_be = 255; }
			for (auto &o : q) o.old = true;
		} else if (near) { near--; q.back().old = true; }
		// a cleared entry misses for this operation and the one before it
		if (!near && rand() % 6 == 0) {
			t.x_clr = 1; t.x_ci = rand() & 1 ? q[q.size() - 1 - rand() % 3].ci : pfns[rand() % 96] << 6 & 4095 | (rand() & 63); cache[t.x_ci].ok = false;
			for (int i = 1; i < 3; i++) if (q[q.size() - i].ci == t.x_ci) { clrs += !q[q.size() - i].miss; q[q.size() - i].miss = true; }
		}
		tick(); e = q.front(); q.pop_front();
		if (t.o_valid != e.v) { errs++; printf("clock %ld valid %d want %d\n", n, t.o_valid, e.v); }
		else if (e.v && e.old) {
			bool bad = t.o_va != e.va || t.o_cross != e.cross;
			if (!t.o_tbmiss && !t.o_acv && !t.o_miss && !e.cross) {
				auto fit = [&](bool now) { TE x = (now ? tb : otb)[e.va >> 9 & 63]; if (!x.ok || x.vpn != e.va >> 9) return false; u32 pa = x.pfn << 9 | (e.va & 511); if (t.o_pa != pa) return false;
					for (CE *c : {cache, ocache}) { CE l = c[pa >> 3 & 4095]; if (!l.ok || l.tag != pa >> 15) continue; int nb = 1 << e.sz; u32 m = nb == 4 ? ~0u : (1u << 8 * nb) - 1, d = (u32)(l.d >> 8 * (pa & 7)) & m; if (e.sg && nb < 4 && d >> (8 * nb - 1)) d |= ~m; if (d == t.o_data) return true; } return false; };
				bad |= !fit(true) && !fit(false) && (e.tbmiss || e.miss || t.o_data != e.d); near_h++; }
			if (!t.o_tbmiss && map) { auto to = [&](TE &x) { return x.ok && x.vpn == e.va >> 9 && t.o_pa == (x.pfn << 9 | (e.va & 511)); };
				bad |= !to(tb[e.va >> 9 & 63]) && !to(otb[e.va >> 9 & 63]) && (e.tbmiss || t.o_pa != e.pa); }
			if (bad) { errs++; printf("clock %ld va %x pa %x d %x: neither before nor after the write\n", n, t.o_va, t.o_pa, t.o_data); }
		}
		else if (e.v) { bool bad = t.o_va != e.va || t.o_cross != e.cross || t.o_tbmiss != e.tbmiss || t.o_acv != e.ac; if (!e.tbmiss) bad |= t.o_miss != e.miss;
			if (!e.tbmiss && !e.miss && !e.cross) { hits++; bad |= t.o_data != e.d; } tbm += e.tbmiss; acv += e.ac;
			if (bad) { errs++; printf("clock %ld va %x/%x d %x/%x miss %d/%d tb %d/%d acv %d/%d cross %d/%d\n", n, t.o_va, e.va, t.o_data, e.d, t.o_miss, e.miss, t.o_tbmiss, e.tbmiss, t.o_acv, e.ac, t.o_cross, e.cross); } }
	}
	printf("%s load: %ld clocks, %ld hits checked, %ld tb misses, %ld access violations, %ld cleared at their lookup, %ld hits near a write\n", errs ? "FAIL" : "PASS", N, hits, tbm, acv, clrs, near_h); return errs != 0;
}
