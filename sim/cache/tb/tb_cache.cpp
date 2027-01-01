// Random references from all sides against a model of memory.
//   Vl2_tb SEED CLOCKS
// Every byte keeps the writes that may still be its value. A write is there
// for everybody once accepted (the pipeline's stores) or acknowledged (old
// CPU, DMA); a read must return a value that was current at some time between
// its request and its answer. A read that saw a new value moves that write's
// time forward, so nobody may see the old one again. (Not a first-level hit: it
// may have a store that is still in the pipeline's queue.)
#include "Vl2_tb.h"
#include "Vl2_tb__Dpi.h"
#include "svdpi.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <deque>
#include <unordered_map>
#include <vector>
typedef uint32_t u32; typedef uint64_t u64; typedef uint8_t u8;
static u32 rs = 1; static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static long now = 0; static int errs = 0;
static const long INF = 1L << 60;
struct W { long is, ak; u8 v; int id; };
static std::unordered_map<u32, std::vector<W>> mem;      // by byte
static u32 rows[8], tags[8]; static int wide; static const u32 ROM = 0x20040000, MB = 1 << 20;
#ifndef RAMMB
#define RAMMB 18
#endif
#ifndef ROMMB
#define ROMMB 31
#endif
static u8 init(u32 a) { u32 x = a * 0x9E3779B1; return x >> 24 ^ x >> 13; }
static std::vector<W> &byt(u32 a) { auto &v = mem[a]; if (v.empty()) v.push_back({-2, -1, init(a), 0}); return v; }
static void fail(const char *s) { errs++; printf("clock %ld: %s\n", now, s); }
static long oldest();                                     // start of the oldest read under way
static void wr(u32 a, u8 d, long is, long ak, int id) {
	auto &v = byt(a); long o = oldest();
	for (size_t i = 0; i < v.size();) { bool gone = false; for (auto &x : v) if (v[i].ak < x.is && x.ak < o) gone = true; if (gone) v.erase(v.begin() + i); else i++; }
	v.push_back({is, ak, d, id});
}
static void ack(u32 a, int id) { for (auto &w : byt(a)) if (w.id == id && w.ak == INF) w.ak = now; }
static bool legal(std::vector<W> &v, size_t i, long b, long e) { if (v[i].is > e) return false; for (auto &x : v) if (v[i].ak < x.is && x.ak < b) return false; return true; }
static void rd(const char *who, u32 a, u8 d, long b, long e, bool learn = true) {
	auto &v = byt(a); int n = 0; size_t k = 0;
	for (size_t i = 0; i < v.size(); i++) if (v[i].v == d && legal(v, i, b, e)) { n++; k = i; }
	if (!n) { fail(who); printf("  %08x read %02x, may be", a, d); for (size_t i = 0; i < v.size(); i++) if (legal(v, i, b, e)) printf(" %02x", v[i].v); printf("; request at %ld\n", b); }
	else if (n == 1 && learn && v[k].ak > e) v[k].ak = e;
}
static bool isram(u32 a) { return a < RAMMB * MB; }
static bool isrom(u32 a) { return a >= ROM && a < ROM + 512 * 1024; }
static u32 pick(int al, bool rom, bool bad) {
	u32 r = rnd();
	if (bad && r % 60 == 0) { u32 k = (r >> 8) % 3; return (k == 0 ? 0x20140000 + (rnd() & 0xFFFC) : k == 1 ? RAMMB * MB + (rnd() & 0xFFFFC) : 0x25000000 + (rnd() & 0xFC)) & -al; }
	u32 t = tags[(r >> 6) & 7], s = rows[(r >> 9) & 7] + ((r >> 12) & 31);
	if ((r >> 17) % 100 < (u32)wide) { t = rnd() % (RAMMB * MB) & ~0x1FFFFu; s = rnd() & 0x1FFFF; }
	if (rom && (r >> 24) % 12 == 0) return ROM + (((s & 0x1FFFF) + (t & 0x60000)) & -al);
	return (t + (s & 0x1FFFF)) & -al;
}
struct Slow { int st = 0, wait = 0; bool we = false, lk = false; u32 a = 0, d = 0, sel = 0; long is = 0; int id = 0; long n = 0; };
static Slow O, D; static long im_is = INF, dm_is = INF, fl_is = INF, dme = -99, dmb = 0; static u32 dq2 = ~0u;
static long oldest() { long o = now; for (long x : {O.st == 1 ? O.is : INF, D.st == 1 ? D.is : INF, im_is, dm_is, fl_is, dq2 != ~0u ? dmb : INF}) if (x < o) o = x; return o; }

int main(int ac, char **av) {
	Verilated::commandArgs(ac, av);
	int seed = atoi(av[1]); long N = atol(av[2]); rs = (seed * 0x9E3779B1u) | 1; for (int i = 0; i < 9; i++) rnd();
	static Vl2_tb c; c.eval(); svSetScope(svGetScopeFromName("TOP.l2_tb"));
	int ph = 0;
	auto tick = [&] { c.clk = 1; c.eval(); ph ^= 1; c.ph = ph; c.clk = 0; c.eval(); now++; };
	// how busy each side is, clocks between references
	int gs = 1 << rnd() % 7, gd = 1 << rnd() % 7, gi = 1 << rnd() % 8, go = 1 << rnd() % 7, gm = 1 << rnd() % 7, gf = 200 << rnd() % 5, gio = 1 << rnd() % 6;
	static const int ws[4] = {0, 2, 10, 60}; wide = ws[rnd() & 3]; int only = rnd() % 8;
	if (only == 1) go = gm = 1 << 20; if (only == 2) gs = gd = 1 << 20;
	int nt = 1 << rnd() % 4;                                  // few tags: mostly hits
	for (int i = 0; i < 8; i++) { tags[i] = i >= nt ? tags[i % nt] : (rnd() % (RAMMB * MB)) & ~0x1FFFFu; rows[i] = rnd() & (rnd() % 2 ? 0x1FFE0 : 0x1FC0); }
	if (rnd() & 1) for (int i = 1; i < 8; i++) rows[i] = rows[0] + 32 * i;
	for (u32 a = 0; a < RAMMB * MB; a += 2) poke(a >> 1, init(a) | init(a + 1) << 8);
	for (u32 a = 0; a < MB / 2; a += 2) poke((ROMMB * MB + 0x40000 + a) >> 1, init(ROM + a) | init(ROM + a + 1) << 8);
	c.rst = c.mrst = 1; c.s_valid = c.dm_req = c.im_req = c.o_stb = c.d_stb = c.fl_req = c.io_ack = c.o_unlk = 0;
	for (int i = 0; i < 40; i++) tick(); c.mrst = 0; while (!c.ready) tick(); c.rst = 0; N += now;
	struct S { u32 qa, be; u64 d; int id; }; std::deque<S> sq; int id = 1; std::deque<u32> serr;
	struct L1 { bool v; u32 tag; u64 d; }; static L1 l1[4096];
	int dms = 0; u32 dma_ = 0, ima = 0, fla = 0; long ns = 0, nl = 0, nh = 0, ni = 0, nio = 0, nlk = 0, nfl = 0; int iod = 0; bool io_used = false, pio = false, pq = false, imo = false, dmo = false; u32 lkv = 0; int flw = 1000; long flc = 0, flb = 0; bool stop = false; long tend = 0;
	auto rdq = [&](const char *w, u32 q, u64 d, long b, long e, bool learn) { for (int i = 0; i < 8; i++) rd(w, q * 8 + i, d >> 8 * i, b, e, learn); };
	bool fl_final = false; long last = now;
	while (errs < 5) {
		if (now > N) stop = true;
		// ---- the pipeline: stores, loads through a first-level cache that is kept
		// right only by fills and clears
		if (!stop && dms == 0 && now - dme >= 5 && sq.size() < 8 && rnd() % gs == 0) {
			u32 a = pick(8, true, true); S s{a >> 3, 0, (u64)rnd() << 32 | rnd(), id++}; int k = rnd() % 6;
			s.be = k < 3 ? 0xFF : k == 3 ? 0xF << 4 * (rnd() & 1) : k == 4 ? 1 << (rnd() & 7) : 3 << (rnd() % 7);
			sq.push_back(s); ns++;
			if (isram(a)) {
				for (int i = 0; i < 8; i++) if (s.be >> i & 1) wr(a + i, s.d >> 8 * i, now, INF, s.id);
				L1 &l = l1[s.qa & 4095]; if (l.v && l.tag == s.qa) for (int i = 0; i < 8; i++) if (s.be >> i & 1) l.d = (l.d & ~(0xFFull << 8 * i)) | (s.d & 0xFFull << 8 * i);
			}
		}
		if (dmo) dmo = false;
		else if (!stop && dms == 0 && now - dme >= 5 && rnd() % gd == 0) {
			u32 a = pick(8, true, true), q = a >> 3; L1 &l = l1[q & 4095]; nl++;
			if (l.v && l.tag == q) { nh++; rdq("first-level hit", q, l.d, now, now, false); }
			else if (sq.empty()) { dms = 1; dma_ = a; dm_is = now; }
		}
		c.s_valid = !sq.empty(); if (!sq.empty()) { c.s_qa = sq[0].qa; c.s_be = sq[0].be; c.s_d = sq[0].d; } else { c.s_qa = rnd() & 0x7FFFFFF; c.s_d = rnd(); }
		c.dm_req = dms != 0; c.dm_pa = dma_ + (rnd() & 7);
		if (imo) imo = false;                                 // a request is low for a clock in between
		else if (!c.im_req && !stop && rnd() % gi == 0) { ima = pick(16, true, true); c.im_req = 1; c.im_pa = ima >> 4; im_is = now; ni++; }
		// ---- microcoded CPU and DMA, at half rate
		if (ph == 0) {
			c.o_unlk = 0; if (rnd() % 64 == 0) c.o_hold = !stop && rnd() % 3 == 0;
			for (Slow *p : {&O, &D}) {
				bool o = p == &O;
				if (p->st == 0 && --p->wait <= 0 && !(stop && !p->lk)) {
					if (o && p->lk) {
						if (rnd() % 8 == 0 && !stop) { c.o_unlk = 1; p->lk = false; p->wait = 1; continue; }
						p->we = true; p->d = lkv + 1; p->sel = 15;
					} else {
						p->we = rnd() % 5 < 2; p->a = pick(4, true, true); p->d = rnd(); p->sel = rnd() & 15; if (!p->sel || rnd() & 1) p->sel = 15;
						if (o && rnd() % gio == 0) p->a = 0x25000000 + (rnd() & 0xFC);
						if (o && isram(p->a) && rnd() % 6 == 0) { p->we = false; p->lk = true; nlk++; }
					}
					p->st = 1; p->is = now; p->id = id++; p->n++;
					if (o && !isram(p->a) && (!isrom(p->a) || p->we)) { iod = rnd() % 20; io_used = false; }
					if (p->we && isram(p->a)) for (int i = 0; i < 4; i++) if (p->sel >> i & 1) wr(p->a + i, p->d >> 8 * i, now, INF, p->id);
				}
			}
			c.o_stb = O.st == 1; c.o_we = O.st == 1 ? O.we : rnd() & 1; c.o_adr = O.st == 1 ? O.a : rnd() & 0x3FFFFFFF; c.o_dat = O.d; c.o_sel = O.sel; c.o_lock = O.st == 1 && O.lk;
			c.d_stb = D.st == 1; c.d_we = D.st == 1 ? D.we : rnd() & 1; c.d_adr = D.st == 1 ? D.a : rnd() & 0x3FFFFFFF; c.d_dat = D.d; c.d_sel = D.sel;
			// the I/O side: slow, checks what arrives
			if (!c.io_stb) c.io_ack = 0;
			else if (!c.io_ack && iod-- <= 0) {
				if (O.st != 1 || c.io_adr != O.a || c.io_we != O.we || (O.we && (c.io_dat != O.d || c.io_sel != O.sel))) fail("wrong I/O cycle");
				if (io_used) fail("I/O twice"); io_used = true; nio++;
				c.io_ack = 1; c.io_err = O.a >> 16 != 0x2500; c.io_rdat = O.a * 3 + 5;
			}
			if (!c.fl_req && !c.fl_ack && !stop && !flc && --flw <= 0) { c.fl_req = 1; c.fl_all = 0; c.fl_adr = (fla = pick(16, false, false)) >> 4; fl_is = now; flw = rnd() % gf; nfl++; }
			else if (c.fl_req && c.fl_ack) {                  // the line's last words are still on their way
				c.fl_req = 0; if (c.fl_all) fl_final = true;
				else { flc = now + 16; flb = fl_is; }
			}
			if (flc && now >= flc) {                          // memory has what was written before the flush
				for (int i = 0; i < 16; i++) { u32 x = (u32)peek((fla + i) >> 1); rd("memory after a flush", fla + i, i & 1 ? x >> 8 : x, flb, now, false); }
				flc = 0; fl_is = INF;
			}
		}
		if (stop && !tend && sq.empty() && now - dme >= 5 && dms == 0 && !c.im_req && O.st == 0 && D.st == 0 && !O.lk && !c.fl_req && !c.fl_ack && !c.o_ack && !c.d_ack && ph == 0) { tend = now; c.fl_req = 1; c.fl_all = 1; }
		if (c.fl_req && c.fl_all) last = now;
		c.eval();
		// ---- what happens at this clock edge
		if (c.s_valid && c.s_ready) { S s = sq.front(); sq.pop_front(); bool m = isram(s.qa * 8); for (int i = 0; i < 8; i++) if ((s.be >> i & 1) && m) ack(s.qa * 8 + i, s.id); if (!m) serr.push_back(s.qa); last = now; }
		if (c.s_err) { bool ok = false; for (size_t i = 0; i < serr.size(); i++) if (serr[i] == c.f_qa) { serr.erase(serr.begin() + i); ok = true; break; } if (!ok) fail("store error without a cause"); }
		if (c.io_stb && !pio && !pq) fail("I/O while stores wait"); pio = c.io_stb; pq = c.quiet;
		if (c.lock_dma) fail("DMA inside a lock");
		if (c.f_clr) l1[c.f_qa & 4095].v = false;
		if (c.f_we && !dms && now - dme < 5 && c.f_qa == dq2) { rdq("second half of a data fill", c.f_qa, c.f_d, dmb, now, true); L1 &l = l1[c.f_qa & 4095]; l.v = true; l.tag = c.f_qa; l.d = c.f_d; dq2 = ~0u; }
		else if (c.f_we) { if (!dms || c.f_qa >> 1 != dma_ >> 4) fail("fill nobody asked for"); rdq("data fill", c.f_qa, c.f_d, dm_is, now, true); L1 &l = l1[c.f_qa & 4095]; l.v = true; l.tag = c.f_qa; l.d = c.f_d; dms |= 2 << (c.f_qa & 1); if (!(dms & (2 << (dma_ >> 3 & 1)))) fail("the wrong quadword first"); }
		if (dq2 != ~0u && now - dme > 4) { fail("no second half"); dq2 = ~0u; }
		if (c.dm_done) { bool ok = isram(dma_) || isrom(dma_); if (!dms || c.dm_fail == ok || dms != (ok ? 1 | 2 << (dma_ >> 3 & 1) : 1) && dms != (ok ? 7 : 1)) fail("data fill's end"); if (ok && dms != 7) { dq2 = dma_ >> 3 ^ 1; dme = now; dmb = dm_is; } dms = 0; dmo = true; dm_is = INF; last = now; }
		bool ia = c.im_ack;
		if (ia) {
			if (!c.im_req) fail("line nobody asked for"); bool ok = isram(ima) || isrom(ima); if (c.im_bad == ok) fail("line's error flag");
			if (ok) for (int i = 0; i < 16; i++) rd("line fill", ima + i, c.im_d[i / 4] >> 8 * (i & 3), im_is, now);
		}
		if (ph) for (Slow *p : {&O, &D}) {
			bool k = p == &D, a = k ? c.d_ack : c.o_ack, e = k ? c.d_err : c.o_err; u32 r = k ? c.d_rdat : c.o_rdat;
			if (p->st == 1 && a) {
				last = now;
				if (isram(p->a) || (isrom(p->a) && !p->we)) { if (e) fail("error from memory"); for (int i = 0; i < 4; i++) if (!p->we) rd(k ? "DMA read" : "microcoded CPU's read", p->a + i, r >> 8 * i, p->is, now); else if (p->sel >> i & 1) ack(p->a + i, p->id); }
				else if (k) { if (!e) fail("DMA to nowhere without an error"); }
				else { if (!io_used) fail("I/O never done"); if (e != (p->a >> 16 != 0x2500)) fail("I/O error flag"); if (!e && !p->we && r != p->a * 3 + 5) fail("I/O data"); }
				if (!k && p->lk) { if (p->we) p->lk = false; else lkv = r; }
				p->st = 2;
			} else if (p->st == 2) { p->st = 0; p->wait = p->lk ? rnd() % 6 : rnd() % (k ? gm : go); }
		}
		tick();
		if (ia) { c.im_req = 0; imo = true; im_is = INF; last = now; }
		if (now - last > 20000) { fail("stuck"); break; }
		if (c.bad) { fail("a rule of the RAMs broken"); break; }
		if (fl_final) break;
	}
	if (!errs) {
		if (!serr.empty()) fail("store error not reported");
		for (int i = 0; i < 100; i++) tick();
		for (auto &m : mem) if (isram(m.first)) { u32 x = (u32)peek(m.first >> 1); rd("memory at the end", m.first, m.first & 1 ? x >> 8 : x, now, now, false); if (errs > 5) break; }
	}
	printf("%s cache seed %d: %ld clocks, %ld stores, %ld loads (%ld first level), %ld lines, %ld old, %ld DMA, %ld I/O, %ld locks, %ld flushes, %u misses, %u written back\n", errs ? "FAIL" : "PASS", seed, now, ns, nl, nh, ni, O.n, D.n, nio, nlk, nfl, c.n_miss, c.n_wb);
	return errs != 0;
}
