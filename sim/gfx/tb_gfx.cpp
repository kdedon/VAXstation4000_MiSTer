// tb_gfx.cpp - ka49_gfx on its own: every address, option ROM, frame
// buffer, raster and line counter, picture against the frame buffer under
// several DDRAM latencies with the engine and another user busy, LEGO table,
// streams, color store, interrupt, reset in mid-burst.
//    tb_gfx [test ...]
#include "gfxsim.h"
#include <string>
#include <set>

static int bad = 0;
static void ok(bool c, const char *f, ...) {
	va_list a; va_start(a, f);
	printf("%s ", c ? "ok  " : "BAD "); vprintf(f, a); printf("\n"); va_end(a); fflush(stdout);
	if (!c) { bad++; if (nargs > 1 && !strncmp(args[1], "+mut", 4)) std::_Exit(1); } // one is enough
}
static uint32_t pal[256];
static const uint32_t TBC = 0x39B00000, BT = 0x39B10000, SP = 0x39302000;

static void bt(Gfx &g, int port, uint8_t v) { g.wr(BT + port * 0x4000, v, 1); }
static void bta(Gfx &g, int a) { bt(g, 0, a); bt(g, 1, a >> 8); }
static void setup(Gfx &g) {                     // as the option ROM does
	g.wr(TBC + 0x100, 0);
	g.wr(TBC + 0x104, 0x0172014A); g.wr(TBC + 0x108, 0x136); g.wr(TBC + 0x10C, 0x01A7013F);
	g.wr(TBC + 0x110, 0x04050402); g.wr(TBC + 0x114, 0x042603FF); g.wr(TBC + 0x118, 0x53B); g.wr(TBC + 0x11C, 0x350);
	g.wr(TBC + 0x100, 0x10); g.wr(TBC + 0x100, 0x30);
	bta(g, 0x201); for (int i = 1; i < 16; i++) bt(g, 2, i == 1 ? 0x40 : i == 4 ? 0xFF : 0);
	bta(g, 0x300); for (int i = 0; i < 13; i++) bt(g, 2, 0);
	bta(g, 0);
	for (int i = 0; i < 256; i++) { pal[i] = g.rnd() & 0xFFFFFF; bt(g, 3, pal[i] >> 16); bt(g, 3, pal[i] >> 8); bt(g, 3, pal[i]); }
}
static void noise(Gfx &g) { for (int i = 0; i < 1280 * 1024; i++) g.fb()[i] = g.rnd(); }
static void frames(Gfx &g, int n) { long f = g.frames + n; uint64_t lim = g.cyc + 1200000ull * n; while (g.frames < f && g.cyc < lim) g.tick(); }
static long differ(Gfx &g, int *first = nullptr) {      // pixels of the last frame
	if (g.frame.size() != 1280 * 1024) return 99999999;
	long n = 0;
	for (int i = 0; i < 1280 * 1024; i++) if (g.frame[i] != pal[g.fb()[i]]) { if (!n && first) *first = i; n++; }
	return n;
}

static void t_decode() {
	Gfx g; g.prof.lat1 = 60;
	int n = 0, wrong = 0, firstw = 0;
	std::vector<uint32_t> as;
	for (uint32_t a = 0; a < 0x2000000; a += 0x4000) { as.push_back(a); as.push_back(a + 0x3FFC); }
	for (uint32_t a = 0x1B00000; a < 0x1B01000; a += 0x40) as.push_back(a);
	for (uint32_t a : as) for (int w = 0; w < 2; w++) {
		bool fifo = a >= 0x1000000 && (a & 0x300000) != 0x300000;
		bool there = a < 0x400000 || fifo && w || a >= 0x1300000 && a < 0x1400000 || a >= 0x1700000 && a < 0x1800000 ||
			a >= 0x1B00000 && a < 0x1B00400 || a >= 0x1B10000 && a < 0x1B40000 || a >= 0x1BC0000 && a < 0x1C00000;
		if (there && w && a >= 0x1000000) continue;     // these would start something
		bool none; g.bus(w, 0x38000000 + a, 0, 15, &none);
		n++; if (none == there) { if (!wrong++) firstw = a; }
	}
	bool none; g.bus(true, 0x39001000, 0, 15, &none); ok(!none, "command FIFO window takes writes");
	ok(!wrong && !g.hung, "decode: %d references, %d wrong (first %08x), %d without an answer", n, wrong, 0x38000000 + firstw, g.hung);
}
static void t_rom() {
	Gfx g; std::vector<uint8_t> im(262144); for (auto &x : im) x = g.rnd();
	g.aux_on = true;
	g.rom(im.data(), im.size());
	int wrong = 0, n = 0;
	for (int i = 0; i < 65536; i = i == 2047 ? 65536 - 1024 : i + 1) {
		uint32_t v = g.rd(0x39BC0000 + 4 * i); n++;
		if ((v & 0xFFFF) != (uint32_t)(im[4 * i] | im[4 * i + 1] << 8) || (v >> 16) != 0xC002) { if (!wrong++) printf("  %05x %08x\n", 4 * i, v); }
	}
	ok(!wrong, "option ROM: %d words read, %d wrong", n, wrong);
	g.t->direct = g.t->hz72 = 1; ok(g.rd(0x39BC0000) >> 16 == 0xC000, "monitor: 72 Hz");
	g.t->direct = 0; ok(g.rd(0x39BC0000) >> 16 == 0xC002, "monitor: 66 Hz unless direct");
	ok(!g.aux_bad && g.aux_n > 100, "other user: %ld words, %ld wrong", g.aux_n, g.aux_bad);
}
static void t_fb() {
	Gfx g; setup(g); g.aux_on = true;
	std::vector<uint8_t> ref(0x400000); int wrong = 0;
	for (int i = 0; i < 20000 && g.hung < 3; i++) {
		uint32_t a = g.rnd() & (i & 1 ? 0x3FFFFC : 0xFC), d = g.rnd() << 16 ^ g.rnd(); int be = g.rnd() & 15;
		if (g.rnd() & 1) { g.wr(0x38000000 + a, d, be); for (int k = 0; k < 4; k++) if (be >> k & 1) ref[a + k] = d >> (8 * k); }
		else { uint32_t v = g.rd(0x38000000 + a); if (v != (uint32_t)(ref[a] | ref[a + 1] << 8 | ref[a + 2] << 16 | ref[a + 3] << 24)) wrong++; }
	}
	g.run(2000);
	ok(!wrong && !g.hung && !memcmp(g.fb(), ref.data(), 0x400000), "frame buffer: 20000 references, %d reads wrong, %d without an answer", wrong, g.hung);
}
static void t_raster() {
	static const struct { bool d, h; int line; const char *n; } m[] = {{0,0,1360,"scaled"},{1,0,1696,"direct 66"},{1,1,1696,"direct 72"}};
	for (auto &x : m) {
		Gfx g; g.mode(x.d, x.h); noise(g); setup(g); g.wr(TBC + 0x14, 8);
		g.grab = true; frames(g, 3); g.hmin = 1 << 30; g.hmax = 0; frames(g, 2);
		double hz = 1e12 / (g.vs_per * (double)g.pix_ps), khz = 1e9 / (x.line * (double)g.pix_ps);
		ok(g.hmin == x.line && g.hmax == x.line && (int)g.vs_per == x.line * 1063 && g.fw == 1280 && g.fh == 1024,
			"%s: line %d..%d clocks, frame %.3f lines, %d x %d, %.2f kHz %.2f Hz", x.n, g.hmin, g.hmax, g.vs_per / (double)x.line, g.fw, g.fh, khz, hz);
		ok(g.vs_hs == (x.d ? 23 : 7), "%s: horizontal sync %llu clocks into vertical sync", x.n, (unsigned long long)g.vs_hs);
		int f = 0; long n = differ(g, &f); ok(!n, "%s: picture, %ld pixels wrong (first %d,%d)", x.n, n, f % 1280, f / 1280);
		// vertical sync as the software sees it against the picture's
		uint64_t t0 = 0, t1 = 0; g.on_vs = [&] { t0 = g.cyc; };
		while (g.rd(TBC + 0x100) >> 18 & 1) ; while (!(g.rd(TBC + 0x100) >> 18 & 1)) ; t1 = g.cyc; frames(g, 1); (void)t1;
		uint64_t d = t0 - t1, per = (uint64_t)(g.vs_per * g.pix_ps / 20000);
		int64_t e = d > per / 2 ? (int64_t)d - (int64_t)per : d;
		ok(llabs(e) < 100, "%s: vertical sync read within %lld clocks of the picture's", x.n, (long long)e);
	}
	// the counter stopped, then odd totals, then the real ones
	Gfx g; noise(g); setup(g); g.grab = true; frames(g, 2); g.wr(TBC + 0x100, 0x10); frames(g, 3);
	ok(g.vs_per == 1360 * 1064ull && !differ(g), "counter stopped: %.3f lines, %ld pixels wrong", g.vs_per / 1360.0, differ(g));
	for (uint32_t t : {0x00100010u, 0x00200018u, 0x04500450u, 0x02000100u}) { g.wr(TBC + 0x114, t); g.wr(TBC + 0x100, 0x30); g.run(700000 + g.rnd() % 50000); g.wr(TBC + 0x100, 0x10); }
	g.wr(TBC + 0x114, 0x042603FF); g.run(g.rnd() % 800000); g.wr(TBC + 0x100, 0x30);
	frames(g, 2); ok(!differ(g), "second frame after a restart: %ld pixels wrong", differ(g));
	frames(g, 1); ok(!differ(g), "third: %ld pixels wrong", differ(g));
}
static void S(Gfx &g, int r, uint32_t v) { g.wr(SP + r, v); }
static void fill(Gfx &g, uint32_t dst, int w, int h, uint8_t c) {
	S(g, 0x1D0, 0); S(g, 0x1D8, w << 16); S(g, 0x1D4, 0); S(g, 0x1DC, h << 16);
	S(g, 0x1E0, 0x3F000000 | dst); S(g, 0x1E4, 0x3F000000 | dst); S(g, 0x1E8, 1280 << 16 | 1280);
	S(g, 0x1EC, 0x84884608 & ~0x60000); S(g, 0x260, 0x01010101u * c); S(g, 0x1F0, ~0u); S(g, 0x1F4, ~0u);
	S(g, 0x270, 0x20102003); S(g, 0x1FC, 0x2019);
	int n = 0; while (!(g.rd(TBC + 0x18) & 2) && n++ < 20000) g.run(50);
	g.wr(TBC + 0x18, ~0u);
}
static void t_load() {
	static const struct { Ddr d; const char *n; } p[] = {
		{{8, 12, 0, 0, 0, 0}, "quick"}, {{12, 40, 32, 100, 300, 10}, "usual"}, {{30, 90, 32, 100, 400, 20}, "slow"}};
	for (auto &x : p) for (int d = 0; d < 2; d++) {
		Gfx g; g.prof = x.d; g.mode(d, d); noise(g); setup(g); g.aux_on = true; g.grab = true;
		long n = 0, fr = 0; int f = 0; bool fresh = false; g.on_vs = [&] { fresh = true; };
		int ff = 0; long wrongf = 0;
		uint64_t t0 = 0, w0 = 0;
		while (fr < 3) {
			uint8_t c = g.rnd(); int w = 200 + g.rnd() % 1000, h = 20 + g.rnd() % 100; uint32_t dst = 0x180000 + (g.rnd() & 0xFFFFF);
			fill(g, dst, w, h, c); ff++;
			for (int y = 0; y < h; y++) for (int z = 0; z < w; z++) if (g.fb()[dst + y * 1280 + z] != c) wrongf++;
			if (fresh) { fresh = false; if (g.frames > 2) { if (!t0) { t0 = g.cyc; w0 = g.words; } n += differ(g, &f); fr++; } }
		}
		ok(!n && !wrongf && !g.aux_bad && !g.hung, "%s DDRAM, %s: 3 frames, %ld pixels wrong (first in line %d); %d fills, %ld bytes wrong; other user %ld words, %ld wrong, longest wait %llu; port %d%% in use; worst latency %d",
			x.n, d ? "72 Hz" : "scaled", n, n ? f / 1280 : 0, ff, wrongf, g.aux_n, g.aux_bad, (unsigned long long)g.aux_max, (int)(100 * (g.words - w0) / (g.cyc - t0)), g.maxlat);
	}
}
static void t_limit() {                         // the latency the picture and the table stand, all bursts alike
	int last = 0;
	for (int l = 100; l <= 600; l += 50) {
		Gfx g; g.prof = {l, l, 0, 0, 0, 0}; noise(g); setup(g); g.grab = true; frames(g, 3);
		if (differ(g)) break; last = l;
	}
	ok(last >= 200, "picture right with every latency at %d clocks", last);
}
static void lego_table(Gfx &g, int skip, int cnt, std::vector<uint32_t> &want) {
	std::vector<int> e; want.assign(pal, pal + 256);
	auto adr = [&] { e.push_back(0x000); e.push_back(0x100); };
	adr();
	for (int i = 0; (int)e.size() + 3 <= cnt; i++) {
		if (i == 256) { adr(); if ((int)e.size() + 3 > cnt) break; }
		uint32_t c = g.rnd() & 0xFFFFFF; want[i & 255] = c;
		e.push_back(0x300 | c >> 16); e.push_back(0x300 | (c >> 8 & 255)); e.push_back(0x300 | (c & 255));
	}
	while ((int)e.size() < cnt) e.push_back(0x000);
	for (int i = 0; i < 64; i++) e.push_back(0x3FF);        // past the end: must not be played
	uint8_t *p = g.fb() + 1280 * 1024;
	for (int i = 0; i < 4096 * 16; i++) p[i] = g.rnd();
	for (size_t i = 0; i < e.size(); i++) for (int b = 0; b < 16; b++) { uint8_t &q = p[skip + 16 * i + b]; q = (q & 0xFE) | (e[i] >> b & 1); }
}
static void t_lego() {
	static const Ddr p[] = {{8, 12, 0, 0, 0, 0}, {12, 40, 32, 100, 300, 10}, {30, 90, 16, 100, 400, 20}};
	for (auto &x : p) for (int k = 0; k < 6; k++) {
		bool fast = !x.slow; if (fast ? k > 1 : &x == p + 2 && (k == 2 || k == 3)) continue;
		int skip = (int[]){0, 3, 8, 15, 0x35, 0xFF}[k], cnt = (int[]){0x53B, 0x53B, 1, 77, 0x53B, 0x401}[k];
		Gfx g; g.prof = x; g.mode(k & 1, k & 1); noise(g); setup(g); g.aux_on = !fast; g.grab = true; frames(g, 2);
		std::vector<uint32_t> w; lego_table(g, skip, cnt, w);
		g.wr(TBC + 0x118, skip << 16 | cnt); g.wr(TBC + 0x14, 8); g.wr(TBC + 0x18, ~0u);
		g.run(60000); g.wr(TBC + 0x100, 0x3B);     // in the picture
		uint64_t tv = 0, tl = 0; bool q = false;
		g.on_clk = [&] {
			if (g.t->irq && !tv) tv = g.cyc;
			bool in = g.ra >= 0x06000000u + 163840 && g.ra < 0x06000000u + 163840 + 3000 && g.rn;
			if (q && !in && tv) tl = g.cyc; q = in; };
		long n0 = differ(g); frames(g, 1); long n1 = differ(g);
		memcpy(pal, w.data(), sizeof pal); frames(g, 2); long n2 = differ(g);
		uint32_t c = g.rd(TBC + 0x100);
		double line = 20e-3 * (tl - tv) / (g.pix_ps * (g.t->direct ? 1696 : 1360) / 1e6);
		ok(!n0 && !n1 && !n2 && !(c & 7) && line < 30, "LEGO table, %4d entries, skip %3d: pixels wrong %ld before, %ld after; %.1f lines of 38; requests left %d", cnt, skip, n1, n2, line, c & 7);
	}
}
static void t_start() {                         // streams started through FIFO 0, as VMS's display server does
	const uint32_t W = 0x39000000, M0 = 0x39B20000, M1 = 0x39B28000;
	Gfx g; setup(g); g.wr(TBC + 4, 0x05810421); g.wr(TBC + 0xC, 0xF); g.wr(TBC + 0xC, 0);
	auto w = [&](int r, uint32_t v) { g.wr(W + 0x2000 + r, v); };
	auto empty = [&] { for (int k = 0; k < 200; k++) { if (g.rd(TBC + 0x4C) == 0x4000) return true; g.run(50); } return false; };
	auto rect = [&](uint32_t dst, int wd, int h, uint32_t cmd) {
		w(0x1EC, cmd); g.wr(W + 0x1BC, 0xA010E010); w(0x1E8, wd); w(0x1F0, ~0u); w(0x1E0, 0x3F000000 | dst);
		w(0x1D0, 0); w(0x1D4, 0); w(0x1D8, (wd - 1) << 16); w(0x1DC, (h - 1) << 16); };
	for (int k = 0; k < 6; k++) {
		int n = (int[]){129, 25, 15, 51, 128, 25}[k], a = n > 100 ? 128 : n > 20 ? 16 : 0, stuck = 0; uint32_t dst = 0x143020 + 0x400 * k;
		std::vector<uint32_t> d(n); for (auto &x : d) x = g.rnd() << 16 ^ g.rnd();
		rect(dst, 4 * n, 1, 0x848B4208); w(0x1FC, k & 1 ? 0x239C : 0x2153); g.wr(W + 0x200004, 0x40000000);
		if (!empty()) stuck |= 1;
		uint32_t p = g.rd(TBC + 0x44);
		if (a) { for (int i = 0; i < a; i++) g.wr(M0 + ((p + 4 * i) & 0x3FFF), d[i]); g.wr(TBC + 0x44, p + 4 * a); if (!empty()) stuck |= 2; }
		g.wr(TBC + 0xC, 3); p = g.rd(TBC + 0x44);
		for (int i = a; i < n; i++, p += 4) g.wr(M0 + p, d[i]);
		g.wr(M0 + p, 0x0120000C); g.wr(M0 + p + 4, 0xF); g.wr(TBC + 0x44, p + 8);   // a packet behind the data
		if (!empty()) stuck |= 4;
		g.run(500); bool same = !memcmp(g.fb() + dst, d.data(), 4 * n);
		ok(!stuck && same, "stream of %d longwords through FIFO 0: %s%s", n, stuck ? "FIFO 0 stays full, " : "", same ? "data right" : "data wrong");
		if (stuck) return;
	}
	uint32_t src = 0x17C7E0, v; for (int i = 0; i < 1024; i++) g.fb()[src + i] = g.rnd();
	w(0x1EC, 0x84874208); g.wr(W + 0x1BC, 0xA010E010); w(0x1E8, 0x20); g.wr(W + 0xE7B8, 0x3F000000 | src); w(0x208, 0);
	g.wr(W + 0xE330, 0); g.wr(W + 0xE300, 0x1F001F); w(0x1FC, 0x214D);
	for (uint32_t c : {0xA0u, 0x05000000u, 0x80000000u}) g.wr(W + 0x200004, c);
	for (int k = 0; k < 1000 && g.rd(TBC + 0x6C) != 1024; k++) g.run(50);
	int wrong = g.rd(TBC + 0x68) != 0;
	for (int i = 0; i < 256; i++) { memcpy(&v, g.fb() + src + 4 * i, 4); if (g.rd(M1 + 4 * i) != v) wrong++; }
	ok(!wrong && !g.hung, "rectangle read into FIFO 1: %d longwords of 256 wrong", wrong);
	// an X fill, 40 x 20 at 7, 5, and a second one behind it
	memset(g.fb(), 0, 1280 * 64); wrong = 0;
	for (int k = 0; k < 2; k++) {
		w(0x270, 0x00272003); w(0x274, 0x60102023); w(0x278, 0); w(0x27C, 0xA010E010); w(0x3CC, 0x012C012C);
		g.wr(W + 0x11EC, 0x848B4620); g.wr(W + 0x1260, 0x11111111 * (k + 5)); w(0x264, ~0u); w(0x1F0, ~0u);
		g.wr(W + 0xE7B8, 0x3F000000 + 100 * k); w(0x3E8, 1280); w(0x208, 0); w(0x3C0, 0); w(0x3C4, 0x04000500);
		g.wr(W + 0x11FC, 0x608F); g.wr(W + 0xD7A4, 0x2090); g.wr(W + 0xD330, 5 << 16 | 7); g.wr(W + 0xE324, 20 << 16 | 40);
	}
	empty(); g.run(5000);
	for (int y = 0; y < 64; y++) for (int x = 0; x < 1280; x++) {
		int e = y < 5 || y >= 25 ? 0 : x >= 7 && x < 47 ? 0x55 : x >= 107 && x < 147 ? 0x66 : 0;
		if (g.fb()[y * 1280 + x] != e) wrong++; }
	ok(!wrong && !g.hung, "two X fills through FIFO 0: %d pixels wrong", wrong);
}
static void t_cmap() {                          // as VMS's display server does
	const uint32_t T0 = 0x3F140000;
	Gfx g; noise(g); setup(g); g.wr(TBC + 0x118, 0x53B); g.grab = true; frames(g, 2);
	memset(g.fb() + 1280 * 1024, 0, 0x3020);
	auto store = [&](uint32_t v) { S(g, 0x238, v); };
	auto go = [&] { S(g, 0x1FC, 0x239C); };
	store(0); S(g, 0x234, T0 + 0x28);          // the table's port numbers: no color
	for (int i = 0; i < 256; i++) { store(0x07030303); go(); }
	for (int i = 0; i < 256; i++) {
		uint32_t c = g.rnd() & 0xFFFFFF, en = i < 200 ? 7 : g.rnd() & 7, m = (en & 1 ? 0xFF0000 : 0) | (en & 2 ? 0xFF00 : 0) | (en & 4 ? 0xFF : 0);
		pal[i] = pal[i] & ~m | c & m;
		store(en << 24 | (c & 255) << 16 | c & 0xFF00 | c >> 16); S(g, 0x234, T0 + 0x20 + 0x30 * i); go();
	}
	g.wr(TBC + 0x118, 0x302); g.wr(TBC + 0x100, 0x3A);
	g.run(20000); frames(g, 2); long n = differ(g);
	ok(!n && !g.hung, "color store: %ld pixels wrong", n);
}
static void t_irq() {
	Gfx g; setup(g); g.wr(TBC + 0x18, ~0u); frames(g, 1);
	ok(!g.t->irq, "masked: no interrupt"); g.wr(TBC + 0x18, ~0u); g.wr(TBC + 0x14, 8);
	uint64_t a = 0, b = 0; int n = 0;
	for (int i = 0; i < 3; i++) { while (!g.t->irq && n++ < 3000000) g.tick(); a = b; b = g.cyc; g.wr(TBC + 0x18, 8); g.run(10); if (g.t->irq) bad++; }
	ok(llabs((long long)(b - a) - (long long)(1360 * 1063 * 10526ull / 20000)) < 200, "vertical blank interrupt every %llu clocks", (unsigned long long)(b - a));
	g.t->rst = 1; g.run(20); g.t->rst = 0; g.run(5); ok(!g.t->irq, "none after a reset");
	// as VMS's driver: errors and vertical blank finish enabled, then a wait for FIFO 0 empty
	setup(g); g.wr(TBC + 0x18, ~0u); g.wr(TBC + 0x14, 0x888810); uint32_t st = 0;
	for (int i = 0; i < 2; i++) { if (i) g.wr(TBC + 4, 0x10421); for (n = 0; !g.t->irq && n++ < 3000000;) g.tick(); st |= g.rd(TBC + 0x18); g.wr(TBC + 0x18, ~0u); }
	ok((st & 0x888810) == 0x10, "idle FIFOs, off and on: status %08x", st);
	g.wr(TBC + 0x50, 0x4000); g.wr(0x39000100, 0xDEADDEAD); g.wr(TBC + 0x18, 0x300); g.wr(TBC + 0x14, 0x888900);
	for (n = 0; !g.t->irq && n < 3000000; n++) g.tick();
	st = g.rd(TBC + 0x18) & 0x888900; uint32_t c = g.rd(TBC + 0x4C); g.wr(TBC + 0x14, 0x888800); g.wr(TBC + 0x18, st); g.run(4);
	ok(st == 0x100 && c == 0x4000 && !g.t->irq, "FIFO 0 empty: interrupt after %d clocks, status %08x, count %x, %s", n, st, c, g.t->irq ? "stays" : "gone");
	setup(g); frames(g, 1); g.wr(TBC + 0x18, ~0u); g.wr(TBC + 0x14, 8);
	for (n = 0; !g.t->irq && n < 3000000; n++) g.tick();
	for (n = 0; !g.t->de && n < 3000000; n++) g.tick();
	ok(n > 26000 && n < 28500, "%d clocks before the picture", n);
}
static void t_mask() {                          // a register changed in the middle of a picture
	Gfx g; noise(g); setup(g); g.grab = true; frames(g, 2); g.run(300000);
	bta(g, 0x204); bt(g, 2, 0x0F);
	frames(g, 1); long a = differ(g);
	for (int i = 255; i >= 0; i--) pal[i] = pal[i & 15];
	frames(g, 1); long b = differ(g);
	ok(!a && !b, "read mask changed in a picture: %ld wrong in it, %ld in the next", a, b);
}
static void t_reset() {                         // in the middle of the engine's bursts
	Gfx g; noise(g); setup(g); g.aux_on = true; int wrong = 0;
	for (int i = 0; i < 300; i++) {
		S(g, 0x1D0, 0); S(g, 0x1D8, 700 << 16); S(g, 0x1D4, 0); S(g, 0x1DC, 60 << 16);
		S(g, 0x1E0, 0x3F180000); S(g, 0x1E4, 0x3F280000); S(g, 0x1E8, 1280 << 16 | 1280);
		S(g, 0x1EC, i & 1 ? 0x84884608 & ~0x60000 : 0x84884648 & ~0x60000); S(g, 0x260, 0x5A5A5A5A); S(g, 0x1F0, ~0u); S(g, 0x1F4, ~0u);
		S(g, 0x270, 0x20102003); S(g, 0x1FC, 0x2019);
		g.run(100 + g.rnd() % 700);
		if (i % 3 == 0) { g.t->a = 0x1BC0000 >> 2; g.t->we = 0; g.t->go = 1; g.tick(); g.t->go = 0; g.run(g.rnd() % 12); }
		g.t->rst = 1; g.run(2 + g.rnd() % 6); g.t->rst = 0; g.run(3);
		if (i % 6 == 0) { g.mem[0xD80004 + 4 * i] = i | 1; if ((g.rd(0x39BC0004 + 4 * i) & 0xFF) != (i & 255 | 1)) wrong++; }
		uint32_t a = 0x300000 + (g.rnd() & 0xFFFC), v = g.rnd(); g.wr(0x38000000 + a, v); if (g.rd(0x38000000 + a) != v) wrong++;
		int k = g.rnd() & 0xFFFF; uint16_t rv = g.rnd(); memcpy(&g.mem[0xD80000 + 4 * k], &rv, 2); if ((g.rd(0x39BC0000 + 4 * k) & 0xFFFF) != rv) wrong++;
	}
	ok(!wrong && !g.hung && !g.aux_bad, "300 resets while drawing: %d wrong, %d hung, other user %ld wrong", wrong, g.hung, g.aux_bad);
	setup(g); g.grab = true; frames(g, 3); ok(!differ(g), "picture afterwards: %ld pixels wrong", differ(g));
}
static const uint32_t WIN = 0x39000000;
struct Driver {                                 // VMS's wait for room in FIFO 0, and its interrupt handler
	Gfx &g; bool waits = false, done = false; int loops = 0; uint32_t seen = 0;
	bool wait(uint32_t thr, bool below = false, int late = 0) {     // true: no need to wait
		auto ok = [&] { uint32_t c = g.rd(TBC + 0x4C); return below ? c < thr : c >= thr; };
		if (ok()) return true;
		waits = true; done = false;
		g.wr(TBC + 0x50, thr); g.wr(TBC + 0x18, 0x300); if (late) while (!ok()) g.run(100);
		g.wr(TBC + 0x14, g.rd(TBC + 0x14) & ~0xF00u | (below ? 0xA00 : 0x900));
		if (ok()) { waits = false; return true; }
		return false;
	}
	void isr() {
		for (loops = 0; loops < 20; loops++) {
			uint32_t r = g.rd(TBC + 0x18) & g.rd(TBC + 0x14); if (!r) return;
			seen |= r;
			if (r & 0x700 && waits) { g.wr(TBC + 0x14, g.rd(TBC + 0x14) & ~(r & 0x700)); waits = false; done = true; }
			g.wr(TBC + 0x18, r);
		}
	}
};
static void bigfill(Gfx &g) {                   // through FIFO 0: 1280 x 1000
	auto w = [&](int r, uint32_t v) { g.wr(WIN + 0x2000 + r, v); };
	w(0x1D0, 0); w(0x1D8, 1280 << 16); w(0x1D4, 0); w(0x1DC, 1000 << 16); w(0x1E0, 0x3F000000); w(0x1E8, 1280 << 16 | 1280);
	w(0x1EC, 0x84884608 & ~0x60000); w(0x260, 0x05050505); w(0x270, 0x20102003); w(0x1FC, 0x2019);
}
static void t_level() {                         // the FIFO threshold interrupts
	Gfx g; setup(g); g.wr(TBC + 0x14, 0x888810); g.wr(TBC + 4, 0x10421); Driver d{g};
	for (int k = 0; k < 2; k++) {           // k = 1: until FIFO 0 is below the threshold
		frames(g, 1); g.wr(TBC + 0x18, ~0u); g.run(30000);
		bool now; uint64_t t = 0;
		if (!k) { bigfill(g); for (int i = 0; i < 300; i++) g.wr(WIN + 0x2264, i); now = d.wait(0x4000); }
		else { bigfill(g); g.run(3000); now = d.wait(0x3F00, true); for (int i = 0; i < 60; i++) g.wr(WIN + 0x2264, i); }
		uint64_t t0 = g.cyc; int n = 0;
		while (!d.done && g.cyc < t0 + 3000000) {
			uint32_t c = g.rd(TBC + 0x4C); if (!t && (k ? c < 0x3F00 : c >= 0x4000)) t = g.cyc;
			if (g.t->irq) { d.isr(); n++; }
		}
		ok(!now && d.done && (t ? g.cyc - t : 0) < 200, "wait for %s: interrupt %llu clocks after it", k ? "FIFO 0 below 3F00" : "FIFO 0 empty", (unsigned long long)(t ? g.cyc - t : 0));
		while (g.rd(TBC + 0x4C) != 0x4000) ; g.run(1000);
	}
	// it empties between the clearing of the bit and the driver's second look
	bigfill(g); g.wr(WIN + 0x2264, 0); bool now = d.wait(0x4000, false, 1); d.isr();
	ok(now && !d.waits && d.loops < 5 && !g.t->irq, "empty while the wait is set up: the handler ends after %d rounds", d.loops);
	// already empty, bit cleared, no second look: the frame's end tells
	g.wr(TBC + 0x14, 0x100); int n = 0; for (; !g.t->irq && n < 3000000; n++) g.tick();
	ok(n < 900000, "empty for long: interrupt within a frame, %d clocks", n);
}
static void t_part() {                          // byte and word writes to registers that also change by themselves
	Gfx g; setup(g); g.wr(TBC + 0x50, 0x1234); g.wr(TBC + 4, 0x20842);
	g.t->rst = 1; g.run(20); g.t->rst = 0; g.run(20); setup(g); g.wr(TBC + 0xC, 0xF); g.wr(TBC + 0xC, 0);
	auto is = [&](uint32_t a, uint32_t e, const char *n) { uint32_t v = g.rd(a); ok(v == e, "%s: %08x, %08x expected", n, v, e); };
	g.wr(TBC + 0x50, 0x56, 1); is(TBC + 0x50, 0x56, "FIFO 0 threshold after a reset");
	for (int i = 0; i < 0x42; i++) g.wr(WIN + 0x2264, i);
	g.wr(TBC + 0x44, 0x20, 1); is(TBC + 0x44, 0x220, "FIFO 0 put, low byte"); is(TBC + 0x4C, 0x4000 - 0x220, "and its count");
	for (int i = 0; i < 100; i++) g.wr(TBC + 0x60, i);
	for (int i = 0; i < 70; i++) g.rd(TBC + 0x60);
	g.wr(TBC + 0x68, 0x10, 1); is(TBC + 0x68, 0x110, "FIFO 1 get, low byte"); is(TBC + 0x6C, 0x4000 - 0x80, "and its count");
	for (int i = 0; i < 70; i++) g.wr(TBC + 0xA0, i);
	g.wr(TBC + 0xAC, 0xE0, 1); is(TBC + 0xAC, 0x3EE0, "FIFO 3 count, low byte");
	S(g, 0x1E0, 0x3F000000); g.wr(0x3930E7B8, 0x3F123456); g.wr(SP + 0x1E0, 0x78, 1); is(SP + 0x1E0, 0x3F123478, "DSTPIX, low byte");
	S(g, 0x1E4, 0x3F000000); g.wr(0x3930E7C0, 0x3F123456); g.wr(SP + 0x1E4, 0x7800, 2); is(SP + 0x1E4, 0x3F127856, "SRCPIX, second byte");
	S(g, 0x278, 0x608F); S(g, 0x1FC, 0x50); g.wr(SP + 0x1FC, 0x8F, 1); is(SP + 0x1FC, 0x608F, "MPC, low byte");
	for (int i = 5; i < 7; i++) { S(g, 0x12C, i << 16 | 0xAAAA + i); S(g, 0x3F8, 0x11111111 * i); }
	S(g, 0x12C, 5 << 16 | 0xAAAF); g.wr(SP + 0x3F8, 0x12, 1); is(SP + 0x3F8, 0x55555512, "microcode word, low byte");
	int wrong = 0;
	for (int k = 0; k < 40; k++) {
		g.wr(TBC + 4, 2); g.wr(TBC + 0xC, 1); g.wr(TBC + 0xC, 0); for (int i = 0; i < 200; i++) g.wr(WIN + 0x2264, i);
		g.wr(TBC + 4, 1); g.run(900 + k); g.wr(TBC + 0x44, 0x600, 2); g.wr(TBC + 4, 2); g.run(20);
		uint32_t p = g.rd(TBC + 0x44), q = g.rd(TBC + 0x48), c = g.rd(TBC + 0x4C);
		if (p != 0x640 || ((p - q) & 0x3FFF) != (0x4000 - c & 0x3FFF)) wrong++; }
	ok(!wrong && !g.hung, "put written while packets are taken: %d of 40 wrong", wrong);
}
static void t_half() {                          // FIFO 0 reset while its packets are taken
	Gfx g; setup(g); int zero = 0, lost = 0, stay = 0, some = 0;
	for (int k = 0; k < 64; k++) {
		g.wr(TBC + 4, 2); S(g, 0x264, 0x1111);
		for (int i = 0; i < 40; i++) g.wr(WIN + 0x2264, 0x2222);
		g.wr(TBC + 4, 1); g.run(k); g.wr(TBC + 0xC, 1); g.wr(TBC + 0xC, 0); g.run(20);
		uint32_t v = g.rd(SP + 0x264); zero += v != 0x1111 && v != 0x2222; some += v == 0x2222; stay += g.rd(TBC + 0x4C) != 0x4000;
		g.wr(WIN + 0x2264, 0x3333 + k); g.run(20); lost += g.rd(SP + 0x264) != 0x3333 + k;
	}
	ok(!zero && !lost && !stay && some, "FIFO reset at 64 moments: %d registers written without data, %d packets lost behind it, %d counts wrong", zero, lost, stay);
}
static void t_full() {                          // more than FIFO 1 holds, through its window
	Gfx g; setup(g); g.wr(TBC + 4, 0x40); g.wr(TBC + 0xC, 0xF); g.wr(TBC + 0xC, 0); g.wr(TBC + 0x18, ~0u);
	for (int i = 0; i < 2048; i++) g.wr(WIN + 0x402264, i);
	uint32_t a = g.rd(TBC + 0x18) & 0x888800, c = g.rd(TBC + 0x6C); g.wr(WIN + 0x402264, 0xBAD); uint32_t b = g.rd(TBC + 0x18) & 0x888800;
	ok(!a && !c && b == 0x8000 && g.rd(0x39B28004) == 0, "FIFO 1 full, errors %06x; one more, errors %06x", a, b);
	g.wr(TBC + 0x18, 0x8000); ok(!(g.rd(TBC + 0x18) & 0x888800), "error cleared");
}
static void t_stream() {                        // VMS's cursor code comes in the middle of a stream: FIFOs off, look at CSR <11>, on
	Gfx g; setup(g); g.wr(TBC + 4, 0x05810421); g.wr(TBC + 0xC, 0xF); g.wr(TBC + 0xC, 0);
	auto w = [&](int r, uint32_t v) { g.wr(WIN + 0x2000 + r, v); };
	auto csr = [&] { return g.rd(TBC); };
	const uint32_t dst = 0x143020; std::vector<uint32_t> d(64); for (auto &x : d) x = g.rnd() << 16 ^ g.rnd();
	auto start = [&] {
		w(0x1EC, 0x848B4208); g.wr(WIN + 0x1BC, 0xA010E010); w(0x1E8, 256); w(0x1F0, ~0u); w(0x1E0, 0x3F000000 | dst);
		w(0x1D0, 0); w(0x1D4, 0); w(0x1D8, 255 << 16); w(0x1DC, 0); w(0x1FC, 0x2153); g.wr(WIN + 0x200004, 0x40000000); g.run(1000); };
	auto put = [&](int a, int b) { uint32_t p = g.rd(TBC + 0x44); for (; a < b; a++, p = p + 4 & 0x3FFF) g.wr(0x39B20000 + p, d[a]); g.wr(TBC + 0x44, p); };
	start(); put(0, 30); g.run(500);
	uint32_t a = csr(); g.wr(TBC + 4, 0x20842); uint32_t b = csr(); g.wr(TBC + 4, 0x10421); uint32_t c = csr();
	put(30, 64); g.run(2000); uint32_t e = csr();
	ok(a >> 11 & b >> 11 & c >> 11 & 1 && !(e >> 11 & 1) && !memcmp(g.fb() + dst, d.data(), 256), "stream running: CSR %08x, FIFOs off %08x, on %08x, done %08x", a, b, c, e);
	auto runs = [&](const char *n) { static int v = 1; w(0x264, ++v); g.run(500); uint32_t r = g.rd(SP + 0x264), s = csr();
		ok(r == v && !(s >> 11 & 1), "%s: CSR %08x, packets %s", n, s, r == v ? "run" : "stand"); };
	runs("after it");
	start(); S(g, 0x1FC, 0x2153); g.run(300); runs("given up by the host's MPC write");
	start(); g.wr(TBC + 0xC, 0x1F); g.wr(TBC + 0xC, 0); g.run(300); runs("given up by a reset");
	g.wr(TBC + 4, 0x40000000); g.run(100); g.wr(TBC + 0xC, 1); g.wr(TBC + 0xC, 0); runs("started with none waiting, FIFO reset");
}
static void t_ip() {                            // palette writes from inside, close together, with the CPU at the port
	Gfx g; g.t->u_rst = 0; g.run(4); int wrong = 0, n = 0;
	auto cpu = [&](int port, bool wr, uint32_t v) { g.t->u_a = port << 12; g.t->u_wr = wr; g.t->u_d = v; g.t->u_sel = 1;
		do g.tick(); while (!g.t->u_ack); g.t->u_sel = 0; uint32_t q = g.t->u_q; g.tick(); return q & 255; };
	std::vector<uint32_t> ref(256);
	for (int gap = 1; gap < 8; gap++) for (int hold = 0; hold < 2; hold++) {
		cpu(0, true, 0); for (int i = 0; i < 256; i++) { ref[i] = i * 0x010203 & 0xFFFFFF; for (int k = 16; k >= 0; k -= 8) cpu(3, true, ref[i] >> k); }
		for (int k = 0; k < 20; k++) {
			if (hold) { g.t->u_a = 0; g.t->u_wr = 1; g.t->u_d = 0; g.t->u_sel = 1; }
			for (int j = 0; j < 2; j++) {
				uint32_t i = g.rnd() & 255, c = g.rnd() & 0xFFFFFF, e = g.rnd() & 7, m = (e & 4 ? 0xFF0000 : 0) | (e & 2 ? 0xFF00 : 0) | (e & 1 ? 0xFF : 0);
				g.t->u_e = (uint64_t)i << 27 | c << 3 | e; g.t->u_ip = 1; g.tick(); g.t->u_ip = 0; ref[i] = ref[i] & ~m | c & m;
				if (g.t->u_ack) g.t->u_sel = 0;
				for (int z = 1; z < gap; z++) { g.tick(); if (g.t->u_ack) g.t->u_sel = 0; }
			}
			while (g.t->u_sel) { g.tick(); if (g.t->u_ack) g.t->u_sel = 0; }
			g.run(12);
		}
		cpu(0, true, 0); for (int i = 0; i < 256; i++) { uint32_t v = 0; for (int k = 0; k < 3; k++) v = v << 8 | cpu(3, false, 0); n++; wrong += v != ref[i]; }
	}
	ok(!wrong, "color stores in pairs, 1 to 7 clocks apart: %d of %d entries wrong", wrong, n);
}
static void t_cursor() {                        // registers 360 + x, 38 + y: the cursor's first pixel at x, y
	Gfx g; setup(g); g.grab = true;
	bta(g, 0x181); for (int i = 0; i < 9; i++) bt(g, 2, 0xA5);
	bta(g, 0x400); for (int i = 0; i < 1024; i++) bt(g, 2, i ? 0 : 0xC0);
	const int x = 640, y = 511; bta(g, 0x300); for (int v : {0xC0, x + 360, x + 360 >> 8, y + 38, y + 38 >> 8}) bt(g, 2, v);
	frames(g, 3); int at = -1; long n = 0;
	for (int i = 0; i < (int)g.frame.size(); i++) if (g.frame[i] != pal[g.fb()[i]]) { n++; at = i; }
	ok(n == 1 && at == y * 1280 + x && g.frame[at] == 0xA5A5A5, "cursor: %ld pixels, the last at %d,%d", n, at % 1280, at / 1280);
}
static void t_console() {                       // the option ROM's text: a character, a line up, the last line cleared, each waited for
	Gfx g; setup(g); const int W = 12, H = 22, L = 1280, F = 2 * L;
	auto wait = [&] {                       // clears bits 0 and 1, then polls until both are set
		g.wr(TBC + 0x18, 3); g.rd(SP + 0x100); int n = 0x1FFFE;
		while (--n && (g.rd(TBC + 0x18) & 3) != 3) g.run(20); return n != 0; };
	auto box = [&](int x, int y, int w, int h, uint32_t dloop) {
		S(g, 0x1EC, 0x848A4648); S(g, 0x1D0, x << 16); S(g, 0x1D4, y << 16); S(g, 0x1D8, w << 16); S(g, 0x1DC, h << 16);
		S(g, 0x1F0, 0x01010101); S(g, 0x270, dloop); S(g, 0x0E0, 0xFF000000); S(g, 0x0E4, 0xFF000000); };
	auto dot = [&](int i) { return i * 7 % 3 == 0; };
	noise(g); for (int i = 0; i < 16 * H; i++) g.fb()[F + i] = g.fb()[F + i] & ~2 | dot(i) << 1;   // the font is in plane 1
	std::vector<uint8_t> m(g.fb(), g.fb() + L * 1024);
	auto took = [&](const char *n, uint64_t c0, bool r, unsigned lim) {
		uint32_t c = g.cyc - c0; long bad = 0; for (int i = 0; i < L * 1024; i++) bad += m[i] != g.fb()[i];
		ok(r && !bad && c < lim, "%s: %u clocks, %ld pixels wrong%s", n, c, bad, r ? "" : ", given up"); };
	uint64_t f = g.frames; while (g.frames == (long)f) g.tick(); g.run(100000);
	uint64_t c0 = g.cyc; const int cx = 5 * W, cy = 30 * H;
	box(0, 0, W, H, 0x20142003); S(g, 0x260, ~0u); S(g, 0x264, 0); S(g, 0x19C, 0x02020202);
	S(g, 0x1E0, 0xFF000000 + cy * L + cx); S(g, 0x1E4, 0xFF000000 + F); S(g, 0x1E8, 16 << 16 | L); S(g, 0x1FC, 0x201A);
	bool r = wait(); uint64_t c1 = g.cyc;
	for (int y = 0; y < H; y++) for (int x = 0; x < W; x++) { uint8_t &p = m[(cy + y) * L + cx + x]; p = p & ~1 | dot(y * 16 + x); }
	took("character", c0 + g.cyc - c1, r, 5000);
	c0 = g.cyc; box(0, 0, 106 * W, 45 * H, 0x20112003);
	S(g, 0x1E8, L << 16 | L); S(g, 0x1E0, 0xFF000000); S(g, 0x1E4, 0xFF000000 + H * L); S(g, 0x1FC, 0x201A);
	r = wait(); c1 = g.cyc;
	for (int y = 0; y < 45 * H; y++) for (int x = 0; x < 106 * W; x++) { uint8_t &p = m[y * L + x]; p = p & ~1 | m[(y + H) * L + x] & 1; }
	took("scroll", c0 + g.cyc - c1, r, 1500000);
	c0 = g.cyc; box(0, 45 * H, 106 * W, 46 * H, 0x20102003); S(g, 0x1E8, L << 16 | L); S(g, 0x1E0, 0xFF000000 + 45 * H * L);
	S(g, 0x260, 0); S(g, 0x1FC, 0x2019); r = wait(); c1 = g.cyc;
	for (int y = 45 * H; y < 46 * H; y++) for (int x = 0; x < 106 * W; x++) m[y * L + x] &= ~1;
	took("line cleared", c0 + g.cyc - c1, r, 60000);
	uint32_t s = 0; g.wr(TBC + 0x18, 3); g.run(5000); s = g.rd(TBC + 0x18) & 3; ok(!s, "nothing drawn: bits %x", s);
}
int main(int c, char **v) {
	static const struct { const char *n; void (*f)(); } t[] = {{"decode", t_decode}, {"rom", t_rom}, {"fb", t_fb}, {"raster", t_raster},
		{"load", t_load}, {"limit", t_limit}, {"lego", t_lego}, {"start", t_start}, {"cmap", t_cmap}, {"irq", t_irq}, {"mask", t_mask}, {"reset", t_reset},
		{"level", t_level}, {"part", t_part}, {"half", t_half}, {"full", t_full},
		{"stream", t_stream}, {"ip", t_ip}, {"cursor", t_cursor}, {"console", t_console}};
	std::set<std::string> w;
	for (int i = 1; i < c; i++) if (*v[i] != '+') w.insert(v[i]);
	args = v; nargs = c;
	for (auto &x : t) if (w.empty() || w.count(x.n)) { printf("-- %s\n", x.n); x.f(); }
	printf("%s\n", bad ? "FAILED" : "PASS"); return bad != 0;
}
