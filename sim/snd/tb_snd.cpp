// tb_snd.cpp - ka49_snd against a model written from the data sheet.
//   Vka49_snd +coef=FILE               registers, tables, tones, playback
//   Vka49_snd +coef=FILE +seed=N [+n=FRAMES]   random traffic
// Every frame the bytes received and the audio, every 1/48000 s the output,
// must be the model's. Exit 0: all agreed; the first FAIL ends the run with 1.
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <vector>
#include "Vka49_snd.h"
#include "Vka49_snd___024root.h"
#include "verilated.h"
typedef uint8_t u8; typedef uint32_t u32; typedef uint64_t u64; typedef std::vector<double> Sig;
static Vka49_snd *t; static u64 cyc; static std::string doing = "start";
static u64 rs = 88172645463325252ull;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs >> 16; }
static u32 rn(u32 n) { return rnd() % n; }
static bool one(u32 n) { return rn(n) == 0; }
#define FAIL(...) do { printf("FAIL %llu [%s]: ", (unsigned long long)cyc, doing.c_str()); printf(__VA_ARGS__); printf("\n"); exit(1); } while (0)
#define SIG(n) (t->rootp->ka49_snd__DOT__##n)

// ------------------------------------------------------------ the model
// a register's bytes: the command that selects it, and which byte
static std::vector<int> cells(int c) {
	static const std::map<int, int> len = {{0x20,1},{0x21,1},{0x41,1},{0x42,1},{0x43,1},{0x44,1},{0x61,16},{0x62,16},{0x63,2},{0x64,2},{0x65,2},
		{0x66,2},{0x67,2},{0x68,2},{0x69,1},{0x6A,1},{0x6C,1},{0x6D,1},{0x6E,1},{0x81,3},{0x82,3},{0x83,2},{0x84,2},{0x85,2},{0x86,1},{0x87,1},
		{0x89,2},{0x8A,1},{0x8B,1},{0x8C,1},{0x8D,1},{0x8E,1},{0x8F,1},{0x91,1},{0x92,1},{0xA1,1},{0xA2,1},{0xA3,1},{0xA4,1},{0xA6,1},{0xA7,1},
		{0xC0,1},{0xC1,1},{0xC2,1},{0xC3,1},{0xC4,1},{0xC5,1},{0xC8,1}};
	int a = c, b = c;
	if (c == 0x45) a = 0x41, b = 0x44; else if (c == 0x6B) a = 0x61, b = 0x6A; else if (c == 0x88) a = 0x81, b = 0x87;
	else if (c == 0x90) a = 0x8C, b = 0x8F; else if (c == 0xA5) a = 0xA2, b = 0xA4;
	std::vector<int> v;
	for (; a <= b; a++) { auto l = len.find(a); if (l != len.end()) for (int i = 0; i < l->second; i++) v.push_back(a << 8 | i); }
	return v;
}
static bool ronly(int c) { return c == 0x89 || c == 0x91 || c == 0xA1 || c == 0xA7 || c == 0xC1 || (c >= 0xC3 && c <= 0xC5); }
static int clip(int v) { return v > 32767 ? 32767 : v < -32768 ? -32768 : v; }
static int w20(int v) { return (int)((u32)v << 12) >> 12; }
static int expand(u8 c, bool al) {
	c ^= al ? 0x55 : 0xFF;
	int e = c >> 4 & 7, m = c & 15, v = al ? (e ? (2 * m + 33) << (e + 2) : (2 * m + 1) << 3) : ((2 * m + 33) << (e + 2)) - 132;
	return ((c >> 7) != (al ? 1 : 0)) ? -v : v;
}
static u8 compress(int v, bool al) {        // G.711's decision values
	static const int mu[] = {0, 31, 95, 223, 479, 991, 2015, 4063, 8159}, a[] = {0, 32, 64, 128, 256, 512, 1024, 2048, 4096};
	int k = al ? 16 : 4, c = -1; const int *s = al ? a : mu, x = abs(v);
	for (int e = 0; e < 8; e++) for (int m = 0; m < 16; m++) {
		int st = (s[e + 1] - s[e] + (!al && !e)) / 16, dv = s[e] + m * st - (!al && !e && m);
		if (x >= dv * k / (al ? 2 : 1)) c = e << 4 | m;
	}
	return (c | (v < 0 ? 0 : 0x80)) ^ (al ? 0x55 : 0x7F);
}
static int sh(int v, int k) { return k & 8 ? -(v >> (k & 7)) : v >> (k & 7); }
static u8 rev(u8 b) { u8 r = 0; for (int i = 0; i < 8; i++) r |= (b >> i & 1) << (7 - i); return r; }
struct Model {
	std::map<int, u8> r; int cr = 0, at = 0; bool arm = false, ir = false;
	u8 bt[2] = {0xFF, 0xFF}, br[2] = {0xFF, 0xFF}, ba = 0xFF;
	int xd[8] = {}, rd[8] = {}, dc = 0, p1 = 0, p2 = 0, last = 0, out = 0, ain = 0;
	u8 g(int c, int i = 0) { return r[c << 8 | i]; }
	int g2(int c) { return g(c) | g(c, 1) << 8; }
	void reset() {
		static const int keep[] = {0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x68};
		for (int c = 0; c < 256; c++) if (c != 0x45 && c != 0x6B && c != 0x88 && c != 0x90 && c != 0xA5) for (int k : cells(c)) {
			bool q = false; for (int x : keep) q |= x == c;
			if (!q) r[k] = 0;
		}
		r[0x8C00] = 0xFE; r[0x8D00] = 0xFF; r[0x8E00] = 3; r[0xA700] = 0x40; r[0xC000] = 1; r[0xC100] = 2; r[0xC200] = 0x80; r[0xC800] = 0x20;
		cr = 0; at = 0; arm = ir = false; bt[0] = bt[1] = br[0] = br[1] = ba = 0xFF; out = 0;
	}
	void wr(int a, u8 d) {
		if (a == 0) { cr = d; at = 0; if (d != 0x20) arm = false; }
		if (a == 5 || a == 6) bt[a - 5] = d;
		if (a == 1) {
			auto c = cells(cr); if (at >= (int)c.size()) return;
			int k = c[at++];
			if (cr == 0x20) { arm = !arm; if (arm) return; } else arm = false;
			if (ronly(cr)) return;
			r[k] = k == 0xA200 ? d & 15 : k == 0xA600 ? d & 31 : k == 0xC800 ? 0x20 | (d & 1) : d;
		}
	}
	u8 rd8(int a) {
		if (a == 0) { u8 v = ir ? 0x10 : 0; ir = false; return v; }
		if (a == 1) { auto c = cells(cr); if (c.empty()) return 0; arm = at >= (int)c.size() ? arm : false; return r[c[at < (int)c.size() ? at++ : at - 1]]; }
		return a == 5 || a == 6 ? br[a - 5] : a == 7 ? 0x10 : 0;
	}
	bool on() { return (g(0x21) & 3) == 1; }
	bool act() { int p = g(0x21) & 3; return p == 1 || p == 2; }
	int gain(int x, int c) { int v = x; for (int i = 0; i < 4; i++) v = w20(x + sh(v, c >> 4 * i & 15)); return clip(v); }
	int fir(int *d, int c) {
		int s = 0;
		for (int k = 0; k < 8; k++) {
			int h = g(c, 2 * k) | g(c, 2 * k + 1) << 8, v = d[k];
			for (int i = 0; i < 3; i++) v = w20(d[k] + sh(v, h >> 4 * i & 15));
			s = w20(s + w20(sh(v, h >> 12)));
		}
		return clip(s);
	}
	int tone(int &p, int i, int amp, int top, int steps) {
		while (steps--) { p += i; if (p > top || !i) p = 0; }
		int v = lround(32124 * sin(2 * M_PI * (p * 256 / top) / 256));
		v = w20(v + sh(v, amp & 15));
		return w20(sh(v, amp >> 4));
	}
	void frame() {
		u8 m4 = g(0x44); bool sw[2] = {(m4 & 16) != 0, (m4 & 32) != 0};
		auto src = [&](int c) -> u8 { return c == 3 ? ba : c == 4 || c == 5 ? (sw[c - 4] ? rev(bt[c - 4]) : bt[c - 4]) : 0xFF; };
		int to[3] = {};
		for (int c = 0x41; c <= 0x43; c++) { int a = g(c) >> 4, b = g(c) & 15; if (a && b) for (int k = 3; k < 6; k++) { if (a == k) to[k - 3] = b; else if (b == k) to[k - 3] = a; } }
		u8 rx = src(to[0]);
		u8 nb[2]; for (int k = 0; k < 2; k++) { nb[k] = src(to[k + 1]); if (sw[k]) nb[k] = rev(nb[k]); }
		br[0] = nb[0]; br[1] = nb[1];
		if (act() && (m4 & 8)) ir = true;
		if (!on()) { ba = 0xFF; out = last = dc = 0; return; }
		u8 m1 = g(0x69), m2 = g(0x6A), m3 = g(0x6C); bool al = m1 & 1;
		int gen = m2 >> 2 & 7; if (gen & (gen - 1)) gen = 0;
		// transmitter
		int s;
		if (m1 & 0x80 || m3 & 4) { s = last; s += s >> 2; s += s >> 4; }
		else if (m3 & 8) s = 0;
		else s = ain * (m3 & 16 ? 2 : 1) * (m3 & 32 ? 4 : 1) * (m3 & 64 ? 16 : 1);
		s = clip(w20(s));
		if ((m2 & 0x60) != 0x60) { s -= dc >> 4; dc = w20(dc + (m2 & 0x20 ? s >> 4 : s)); }
		if (gen == 1) { s += tone(p1, g(0x67), g(0x68), 8192, 8); s += tone(p2, g(0x67, 1), g(0x68, 1), 8192, 8); }
		else { p2 = 0; if (!gen) p1 = 0; }
		s = clip(s);
		memmove(xd + 1, xd, sizeof xd - sizeof *xd); xd[0] = s;
		if (m1 & 16) s = fir(xd, 0x61);
		int side = m1 & 64 ? gain(s, g2(0x66)) : s >> 3;
		if (m1 & 2) s = gain(s, g2(0x63));
		ba = compress(s, al);
		// receiver
		s = expand(rx, al);
		if (m1 & 4) s = gain(s, g2(0x64));
		s += side;
		if (gen == 2) s += tone(p1, g(0x67), g(0x68), 512, 1);
		s = clip(s);
		if (m1 & 8) { int c = g2(0x65); for (int i = 0; i < 4; i++) s = w20(s + sh(s, c >> 4 * i & 15)); s = clip(s); }
		if (gen == 4) s = clip(tone(p1, g(0x67), g(0x68, 1), 512, 1));
		memmove(rd + 1, rd, sizeof rd - sizeof *rd); rd[0] = s;
		if (m1 & 32) s = fir(rd, 0x62);
		last = s;
		out = (m3 & 4) || ((m3 & 1) && !(m3 & 2) && (m2 & 2)) ? 0 : s;
	}
} m;

// the output: 48 kHz filter, second ringer
static double coef[96]; static int hist[16], fph, fir_o, half[256], scnt, exp_a, nout; static bool sq, sq1, exp_v;
static Sig rec; static bool recording;
static void strstep() {
	bool on = (m.g(0x6C) & 1) && m.act();
	if (!on) { scnt = half[m.g(0x6E)]; sq = false; }
	else if (scnt <= 1) { scnt = half[m.g(0x6E)]; sq = !sq; } else scnt--;
}
static void out48(bool first) {
	int a = (int16_t)t->audio;
	if (exp_v && a != exp_a) FAIL("output %d, expected %d", a, exp_a);
	if (recording) rec.push_back(a);
	// what the next one must be
	if (first) { memmove(hist + 1, hist, 15 * sizeof(int)); hist[0] = m.out; fph = 0; } else fph++;
	double s = 8192; for (int k = 0; k < 16; k++) s += coef[6 * k + fph] * hist[k];
	fir_o = clip((int)floor(s / 16384));
	strstep(); sq1 = sq; strstep(); nout++;
}
static int ringer() {                       // what of it is in the next sample
	bool on = (m.g(0x6C) & 1) && m.act(); int amp = m.g(0x6D) >> 4;
	static bool pa, pb; bool a = pa, b = pb; pa = sq1; pb = sq;
	if (!on || !amp) return 0;
	int v = (int)(amp & 1 ? 32124 : 22715) >> ((15 - amp) >> 1);
	return a == b ? (a ? v : -v) : 0;
}

// ------------------------------------------------------------ the chip
static u64 lastf, lastt, nframe, nirq; static bool wirq; static int since48 = 99999, sincef = 99999;
static bool sync_ok = false;
static void tick() {
	t->clk = 0; t->eval();
	bool tk = t->tick48, fr = SIG(frame);
	if (tk) {
		if (sync_ok) { exp_a = clip(fir_o + ringer()); exp_v = nout > 2; } else { exp_v = false; ringer(); }
		if (fr) {
			if (lastf && cyc - lastf != 6250) FAIL("frame of %llu clocks", (unsigned long long)(cyc - lastf));
			lastf = cyc;
			if (sync_ok && (int16_t)SIG(s8) != m.out) FAIL("audio %d, expected %d", (int16_t)SIG(s8), m.out);
		}
	}
	t->clk = 1; t->eval(); cyc++;
	since48++; sincef++;
	if (tk) { since48 = 0; out48(fr); if (fr) { sincef = 0; nframe++; m.frame(); } }
	if (t->irq && !wirq) nirq++;
	wirq = t->irq;
}
static void ticks(int n) { while (n--) tick(); }
static u32 access(bool w, int a, u32 d, bool be = true) {
	t->we = w; t->a = a; t->d = d; t->be = be; tick();
	t->go = 1; tick(); t->go = 0;
	int n = 0; while (!t->ack) { if (++n > 400) FAIL("no answer"); tick(); }
	u32 v = t->rdat; tick(); if (t->ack) FAIL("two answers"); 
	t->we = rnd(); t->a = rnd(); t->d = rnd(); t->be = rnd();
	return v;
}
static u8 rd(int a) {
	u32 v = access(false, a, rnd()); u8 e = m.rd8(a);
	if ((v & 255) != e) FAIL("register %d (command %02X, byte %d): %02X, expected %02X", a, m.cr, m.at, v & 255, e);
	if (v != e * 0x01010101u) FAIL("lanes %08X", v);
	return v;
}
static void wr(int a, u8 d) { access(true, a, d); m.wr(a, d); if (!((m.g(0x6C) & 1) && m.act())) { scnt = half[m.g(0x6E)]; sq = false; } }
static void ireg(int c, std::vector<int> v) { wr(0, c); for (int x : v) wr(1, x); }
static void quiet() {                       // the frame's program is done, no output sample near
	while (sincef < 2300 || sincef > 5600 || since48 < 20 || since48 > 900) tick();
}
static void set(int c, std::vector<int> v) { quiet(); ireg(c, v); }
static void frames(int n) { u64 e = nframe + n; while (nframe < e) tick(); while (sincef < 2300) tick(); }
static void reset() {
	t->iorst = 1; t->rst = 1; ticks(300); t->rst = 0; t->iorst = 0; m.reset(); ticks(4);
	set(0x21, {5}); 
	set(0x69, {0}); set(0x6A, {0});
}
static void start() {                       // from any state to one the model knows
	sync_ok = false; m.reset(); reset(); ireg(0x21, {0}); frames(2);
	ireg(0x21, {1}); frames(20); m.dc = 0;
	ireg(0x21, {0}); frames(20); sync_ok = true; nout = 0; set(0x21, {1}); frames(2);
}

// ------------------------------------------------------------ measuring
static double level(const Sig &s, double f, double fs) {    // amplitude at f, Hann window
	double a = 0, b = 0, w = 0; int n = s.size();
	for (int i = 0; i < n; i++) { double h = 1 - cos(2 * M_PI * i / n); a += h * s[i] * cos(2 * M_PI * f * i / fs); b += h * s[i] * sin(2 * M_PI * f * i / fs); w += h; }
	return 2 * hypot(a, b) / w;
}
static double db(double x) { return 20 * log10(x); }
static void near(const char *w, double v, double e, double tol) { if (!(fabs(v - e) <= tol)) FAIL("%s: %.3f, expected %.3f", w, v, e); }
static Sig listen(int n) { frames(24); recording = true; rec.clear(); u64 e = nframe + n; while (nframe < e) tick(); recording = false; quiet(); return rec; }
static int settle(int n = 20) { frames(n); return (int16_t)SIG(s8); }

static void t_registers() {
	doing = "registers";
	for (int k = 0; k < 256; k++) { wr(0, k); int n = cells(k).size(); for (int i = 0; i < n + 1; i++) rd(1); }
	for (int r = 0; r < 3; r++) {
		for (int k = 0; k < 256; k++) if (k != 0x21) { wr(0, k); int n = cells(k).size(); for (int i = 0; i < n + (int)rn(2); i++) wr(1, rnd()); }
		for (int k = 0; k < 256; k++) { wr(0, k); int n = cells(k).size(); for (int i = 0; i < n; i++) rd(1); }
	}
	for (int a : {2, 3, 4, 7}) { wr(a, rnd()); rd(a); }
	doing = "INIT2";
	auto two = [&](int v) { wr(0, 0x20); wr(1, v); };
	wr(0, 0x21); two(0x11); two(0x22); wr(0, 0x20); if (rd(1) != 0x22) FAIL("not written");
	two(0x33); wr(0, 0x41); two(0x34); wr(0, 0x20); if (rd(1) != 0x22) FAIL("written with another command between");
	doing = "byte lane"; wr(0, 0x43); access(true, 1, 0x5A, false); rd(1);
	doing = "values after a reset";
	reset(); for (int k = 0; k < 256; k++) { wr(0, k); int n = cells(k).size(); for (int i = 0; i < n; i++) rd(1); }
	doing = "reset"; t->iorst = 1; tick(); access(false, 1, 0); access(true, 0, 0x21); access(true, 1, 1); ticks(200); t->iorst = 0; m.reset(); ticks(3);
	wr(0, 0x21); rd(1);
	printf("registers: ok\n");
}

// the data sheet's tables 6 and following, without rows the scan spoils
struct Row { double db; int c; };
static void t_gains() {
	static const Row ger[] = {{-10,0xAAAA},{-9.5,0x9BBB},{-9,0x79AC},{-8.5,0x099A},{-8,0x4199},{-6,0x749C},{-5,0x6AAE},{-3,0x64AB},{-1,0x5CCE},{0,0x0099},
		{1,0x43DD},{2,0x52EF},{4,0x31DD},{6,0x40DD},{8,0x311F},{10,0x410F},{11.5,0x00DD},{12,0x4210},{14,0x7200},{16.9,0x000B},{18,0x000F}};
	static const Row gx[] = {{0,0x0808},{.5,0x4CB2},{1.5,0x2AE5},{2,0x2533},{3,0x2122},{4,0x12A2},{5,0x1138},{6,0x10F2},{7,0x02CA},{8,0x015A},{9,0x0112},{10,0x0032},{11,0x0013},{12,0x000E}};
	static const Row stg[] = {{-18,0x8B7C},{-17,0x8B35},{-15,0x9123},{-12,0x91F9},{-10,0x91A4},{-8,0x92AA},{-6,0x9F91},{-4,0x9A4A},{-2,0xAAA3},{-1,0xBB52},{0,0x0808}};
	doing = "gains"; start(); set(0x41, {0x43}); set(0x6C, {8}); set(0x66, {8, 0x90});
	for (int al = 0; al < 2; al++) {
		set(0x69, {0x40 | al}); wr(5, 0xB8 ^ (al ? 0xD5 ^ 0xFF : 0)); double ref = settle();
		for (auto &r : ger) { set(0x65, {r.c & 255, r.c >> 8}); set(0x69, {0x48 | al}); near("GER dB", db(settle(3) / ref), r.db, .12); }
		for (auto &r : stg) if (r.db >= -12) { set(0x64, {r.c & 255, r.c >> 8}); set(0x69, {0x44 | al}); near("GR dB", db(settle(3) / ref), r.db, .15); }
	}
	set(0x64, {8, 0x90}); set(0x69, {0x44}); if (abs(settle(3)) > 1) FAIL("9008 is not off");
	set(0x65, {8, 0}); set(0x69, {0x48}); if (settle(3)) FAIL("GER 0008 is not off");
	// transmitter: a constant at the input, both direct-current filters off
	set(0x41, {0x33 ^ 0x70}); wr(5, 0xFF); set(0x41, {0x40}); set(0x6C, {0}); set(0x6A, {0x60}); t->ain = m.ain = 4000; set(0x69, {0x40});
	for (auto &r : stg) { set(0x66, {r.c & 255, r.c >> 8}); near("STG dB", db(settle(3) / 4000.), r.db, .15); }
	set(0x69, {0}); near("STG default", db(settle(3) / 4000.), -18, .1);
	set(0x41, {0x34});
	for (auto &r : gx) { set(0x63, {r.c & 255, r.c >> 8}); set(0x69, {2}); settle(4); near("GX dB", db(expand(rd(5), 0) / 4000.), r.db, .3); }
	set(0x69, {0}); t->ain = m.ain = 1000;
	for (int g = 0; g < 5; g++) { set(0x6C, {g << 4}); settle(4); near("preamplifier dB", db(expand(rd(5), 0) / 1000.), g * 6.02, .3); }
	set(0x6C, {8}); settle(4); if (rd(5) != 0xFF) FAIL("mute");
	set(0x6C, {0}); set(0x6A, {0x20}); settle(3000); if (abs(expand(rd(5), 0)) > 20) FAIL("auto-zero");
	set(0x6A, {0}); t->ain = m.ain = 0; settle(200);
	printf("gains: %zu rows of the data sheet: ok\n", 2 * (sizeof ger / sizeof *ger) + 2 * 7 + sizeof stg / sizeof *stg + sizeof gx / sizeof *gx);
}
static void t_tones() {
	static const int f5[][2] = {{0xAB,2666},{0x81,2000},{0x67,1600},{0x56,1333},{0x4A,1142},{0x41,1000},{0x39,889},{0x34,800},{0x2F,727},{0x25,571},{0x21,500},{0x1A,400},{0x15,320}};
	static const int amp[][2] = {{0x37,-18},{0x32,-16},{0x31,-14},{0x27,-12},{0x22,-10},{0x21,-8},{0x20,-6},{0x12,-4},{0x11,-2},{0x10,0}};
	doing = "tones"; start(); set(0x66, {8, 0x90}); set(0x69, {0x40});
	for (int k = 0; k < 2; k++) {           // tone generator, ringer
		set(0x68, k ? std::vector<int>{0x37, 0x10} : std::vector<int>{0x10, 0x37}); set(0x6A, {k ? 0x10 : 8});
		for (auto &f : f5) {
			set(0x67, {f[0], 0}); frames(30); int n = 512 / f[0] + 1; std::vector<int> v;
			for (int i = 0; i < 3 * n; i++) { frames(1); v.push_back((int16_t)SIG(s8)); }
			for (int i = n; i < 3 * n; i++) if (v[i] != v[i - n]) FAIL("FTGR %02X: period is not %d frames", f[0], n);
			int z = 0; for (int i = n; i < 2 * n; i++) z += v[i] >= 0 && v[i - 1] < 0;
			if (z != 1) FAIL("FTGR %02X: %d periods", f[0], z);
			near("frequency", 8000. / n, f[1], 1);
		}
		set(0x67, {0x41, 0});
		for (auto &a : amp) {
			set(0x68, {k ? 0 : a[0], k ? a[0] : 0}); near("amplitude dB", db(level(listen(80), 1000, 48000) / 32124), a[1], 1);
		}
	}
	// a calculated tone: 800 Hz, sample by sample
	doing = "800 Hz"; set(0x68, {0x20, 0}); set(0x6A, {8}); set(0x67, {0x34, 0}); { Sig s = listen(200); double A = level(s, 800, 48000), re = 0, im = 0, e = 0, p = 0;
		for (size_t i = 0; i < s.size(); i++) re += s[i] * cos(2 * M_PI * 800 * i / 48000), im += s[i] * sin(2 * M_PI * 800 * i / 48000);
		re *= 2. / s.size(); im *= 2. / s.size();
		for (size_t i = 0; i < s.size(); i++) { double w = re * cos(2 * M_PI * 800 * i / 48000) + im * sin(2 * M_PI * 800 * i / 48000); e += (s[i] - w) * (s[i] - w); p += w * w; }
		near("level", A, 16062, 200); if (10 * log10(e / p) > -28) FAIL("distortion %.1f dB", 10 * log10(e / p));
		printf("tone 34: 800 Hz, amplitude %.0f, all else %.1f dB\n", A, 10 * log10(e / p)); }
	doing = "DTMF"; set(0x68, {0x20, 0x20}); set(0x66, {8, 8}); set(0x6A, {4});
	static const int dt[][3] = {{0x5A,0x9B,1209},{0x63,0xAB,1336},{0x6E,0xBF,1477},{0x79,0xD3,1633}}; static const int lo[] = {697, 770, 852, 941};
	for (int k = 0; k < 4; k++) {
		set(0x67, {dt[k][0], dt[k][1]}); Sig s = listen(400);
		for (int j = 0; j < 2; j++) {
			int c = dt[k][j], f = j ? dt[k][2] : lo[k]; double fc = 64000. / (8192 / c + 1), best = 0, bf = 0;
			for (double x = fc * .95; x < fc * 1.05; x += 2) { double l = level(s, x, 48000); if (l > best) best = l, bf = x; }
			near("DTMF Hz", bf, fc, 6); near("DTMF from nominal, %", (fc / f - 1) * 100, 0, 1.3); near("DTMF dB", db(best / 32124), -6, .8);
		}
	}
	doing = "two generators"; set(0x6A, {0x0C}); if (settle()) FAIL("not silent");
	doing = "no frequency"; set(0x6A, {8}); set(0x67, {0, 0x67}); if (settle()) FAIL("not silent");
	doing = "second ringer"; set(0x6A, {0});
	static const int st[][2] = {{0x0F,12000},{0x1E,3692},{0x01,2000},{0x03,1000},{0xD3,522},{0xFF,188}};
	for (auto &x : st) for (int md = 1; md < 3; md++) {
		set(0x21, {md}); set(0x6E, {x[0]}); set(0x6D, {0xF0}); set(0x6C, {1}); Sig s = listen(400); int up = 0; double pk = 0;
		int neg = 0; for (double v : s) { if (v < 0) neg = 1; if (v > 0 && neg) up++, neg = 0; pk = fmax(pk, v); }
		near("Hz", up * 8000. / 400, x[1], 25); near("dB", db(pk / 32124), 0, .1);
		set(0x6D, {0x60}); s = listen(100); pk = 0; for (double v : s) pk = fmax(pk, v); near("dB", db(pk / 32124), -27, .2);
	}
	set(0x21, {1}); set(0x6C, {0});
	printf("tones: ok\n");
}
// a gain changed around the start of a frame: both bytes or, if the second
// does not come, no longer than half a frame of waiting
static void t_halves() {
	doing = "half a coefficient"; start(); set(0x41, {0x43}); set(0x66, {8, 0x90}); wr(5, 0xB8);
	set(0x64, {0xF2, 0x10}); set(0x69, {0x44}); int both = settle(4);
	set(0x64, {0xF2, 0x08}); int half = settle(4);
	set(0x64, {0x08, 0x08}); int old = settle(4);
	if (both == half || half == old || both == old) FAIL("no test");
	for (int k = 0; k < 2; k++) {
		set(0x64, {0x08, 0x08}); settle(4); sync_ok = false;
		while (sincef < 6000) tick();
		access(true, 0, 0x64); access(true, 1, 0xF2);
		while (sincef > 2500 || sincef < 1000) tick();
		if ((int16_t)SIG(s8) != old) FAIL("did not wait");
		if (!k) access(true, 1, 0x10);
		while (sincef < 5500) tick();
		if ((int16_t)SIG(s8) != (k ? half : both)) FAIL("%d: %d, expected %d", k, (int16_t)SIG(s8), k ? half : both);
		start(); set(0x41, {0x43}); set(0x66, {8, 0x90}); wr(5, 0xB8); set(0x69, {0x44});
	}
	printf("half a coefficient: ok\n");
}
static void t_play() {
	doing = "playback"; start(); set(0x66, {8, 0x90}); set(0x69, {0x40}); set(0x43, {0x43}); wr(5, 0xFF); rd(0); set(0x44, {8});
	// 1 kHz, mu-law, byte by byte at the interrupt
	const int N = 800; Sig got; u64 n0 = nirq, f0 = nframe; int late = 0;
	recording = false; rec.clear();
	for (int i = 0; i < N; i++) {
		int w = 0; while (!t->irq) { tick(); if (++w > 12600) FAIL("no interrupt"); }
		if (sincef > 200) late++;
		ticks(rn(3000)); if (rd(0) != 0x10) FAIL("IR"); if (t->irq) FAIL("IR read leaves the interrupt");
		rd(5); wr(5, compress(lround(16000 * sin(2 * M_PI * i / 8)), false));
		if (i == 40) recording = true;
	}
	recording = false;
	if (nirq - n0 != nframe - f0 && nirq - n0 != nframe - f0 + 1) FAIL("%llu interrupts in %llu frames", (unsigned long long)(nirq - n0), (unsigned long long)(nframe - f0));
	if (late) FAIL("late interrupts");
	double A = level(rec, 1000, 48000), im = level(rec, 7000, 48000), im2 = level(rec, 9000, 48000), re = 0, si = 0, e = 0, p = 0; size_t n = rec.size() / 48 * 48;
	for (size_t i = 0; i < n; i++) re += rec[i] * cos(2 * M_PI * i / 48) * 2 / n, si += rec[i] * sin(2 * M_PI * i / 48) * 2 / n;
	for (size_t i = 0; i < n; i++) { double w = re * cos(2 * M_PI * i / 48) + si * sin(2 * M_PI * i / 48); e += (rec[i] - w) * (rec[i] - w); p += w * w; }
	near("level", A, 16000, 200); near("images dB", fmax(db(im / A), db(im2 / A)), -60, 22);
	if (10 * log10(e / p) > -33) FAIL("noise %.1f dB", 10 * log10(e / p));
	printf("playback: 1 kHz at %.0f of 16000, images %.0f dB, all else %.1f dB; %d interrupts\n", A, fmax(db(im / A), db(im2 / A)), 10 * log10(e / p), N);

	doing = "underrun"; frames(1); while (!t->irq) tick(); rd(0); quiet(); wr(5, 0x9C); int v = settle(3);
	if (v != expand(0x9C, false)) FAIL("byte"); for (int i = 0; i < 5; i++) { if (settle(1) != v) FAIL("the byte is not repeated"); }
	doing = "one interrupt until IR is read"; u64 k = nirq; rd(0); while (!t->irq) tick(); k = nirq; frames(5); if (nirq != k || !t->irq) FAIL("interrupt not held");
	rd(0); if (t->irq) FAIL("not cleared"); frames(1); if (nirq != k + 1) FAIL("no new one");
	doing = "IR read as the next one comes"; set(0x44, {8});
	for (int i = 0; i < 60; i++) {          // the board sees edges: the line must fall
		while (!t->irq) tick(); quiet(); while (sincef < 6240) tick(); ticks(i);
		t->we = 0; t->a = 0; t->be = 1; tick(); t->go = 1; tick(); t->go = 0; while (!t->ack) tick(); int v = t->rdat & 255; k = nirq; bool h = t->irq;
		u64 e = cyc + 200; while (cyc < e) { tick(); if (!t->irq) h = false; }
		if (v != 0x10) FAIL("IR %02X", v); if (h) FAIL("no edge, %d", i);
		m.ir = t->irq; frames(1); rd(0);
	}
	doing = "overrun"; set(0x43, {0x44}); rd(0);
	for (int i = 0; i < 4; i++) { quiet(); wr(5, 0x30 + i); frames(1); }
	if (rd(5) != 0x33) FAIL("not the newest byte");
	doing = "interrupt masks"; set(0x21, {5}); frames(2); if (t->irq) FAIL("INIT bit 2"); set(0x21, {1}); if (!t->irq) FAIL("event lost");
	rd(0); set(0x44, {0}); k = nirq; frames(3); if (nirq != k || rd(0)) FAIL("MCR4 bit 3");
	set(0x44, {8}); set(0x21, {0}); rd(0); k = nirq; frames(3); if (nirq != k) FAIL("idle"); set(0x21, {2}); frames(2); if (nirq == k) FAIL("data only");
	printf("interrupts, underrun, overrun: ok\n");
	doing = "record"; set(0x21, {1}); set(0x44, {0}); set(0x43, {0x43}); set(0x69, {0}); settle(5); if (rd(5) != 0xFF) FAIL("silence is not FF");
	doing = "loopback"; set(0x41, {0x43}); set(0x43, {0x53}); set(0x66, {8, 0x90}); set(0x6A, {0x60});
	for (int lb = 0; lb < 2; lb++) {
		set(0x43, {0}); set(0x41, {0x43}); set(0x6C, {lb ? 4 : 0}); set(0x69, {lb ? 0x40 : 0xC0}); wr(5, 0xA0); settle(6);
		near("dB", db((double)expand(rd(5), false) / expand(0xA0, false)), 2.5, .35);
		if (lb && settle(3)) FAIL("outputs not off");
	}
	set(0x6C, {0});
	printf("silence, loopbacks: ok\n");
}
// the register sequences of the VMS driver: a tone, two tones, play and record
static void t_vms() {
	doing = "VMS tone"; start(); quiet(); ireg(0x44, {0}); ireg(0x63, {8, 8}); ireg(0x66, {8, 0x90}); ireg(0x69, {0x40});
	for (int md : {8, 0x10, 4}) {
		quiet(); ireg(0x21, {1}); ireg(0x42, {0}); ireg(0x43, {0x33}); ireg(0x68, {0x20, 0x20}); ireg(0x67, {0x41, md == 4 ? 0x67 : 0x41}); wr(0, 0x6A); int v = rd(1); wr(0, 0x6A); wr(1, (v & ~0x1C) | md);
		Sig x = listen(320); double A = level(x, md == 4 ? 64000. / 127 : 1000, 48000), B = level(x, 64000. / 80, 48000);
		near("dB", db(A / 32124), -6, .8); if (md == 4) near("dB", db(B / 32124), -6, .8);
	}
	doing = "VMS play and record"; quiet(); ireg(0x6A, {0}); ireg(0x21, {1}); ireg(0x41, {0}); ireg(0x42, {0}); ireg(0x43, {0x34}); rd(0); ireg(0x44, {8});
	ireg(0x63, {8, 8}); ireg(0x64, {8, 8}); ireg(0x65, {0x99, 0}); ireg(0x66, {8, 0x90}); ireg(0x69, {0x4E}); frames(1); rd(0);
	double re = 0, im = 0; const int N = 400;
	for (int i = 0; i < N + 100; i++) {
		quiet(); t->ain = m.ain = lround(8000 * sin(2 * M_PI * i / 10)); while (!t->irq) tick();
		if (rd(0) != 0x10) FAIL("IR"); int v = expand(rd(5), false); wr(5, compress(lround(12000 * sin(2 * M_PI * i / 20)), false));
		if (i >= 100) re += v * cos(2 * M_PI * i / 10) * 2 / N, im += v * sin(2 * M_PI * i / 10) * 2 / N;
		if (i == 100) recording = true, rec.clear();
	}
	recording = false; near("recorded", hypot(re, im), 8000, 160); near("played", level(rec, 400, 48000), 12000, 160);
	if (db(level(rec, 800, 48000) / 12000) > -40) FAIL("the input is heard");
	t->ain = m.ain = 0; printf("sequences of the VMS driver: ok\n");
}
static void t_random(int n) {
	doing = "random"; start();
	static const int cs[] = {0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6A, 0x6B, 0x6C, 0x6D, 0x6E, 0x41, 0x42, 0x43, 0x44, 0x45, 0x21};
	for (int i = 0; i < n; i++) {
		if (sincef < 2300) quiet();         // the frame's program reads it
		t->ain = m.ain = one(3) ? (int16_t)rnd() : (int)rn(4000) - 2000;
		frames(1);
		int k = rn(4);
		if (one(3)) while (k--) {           // what the frame reads: while it rests
			int c = cs[rn(sizeof cs / sizeof *cs)]; std::vector<int> v; bool soft = !one(8);
			for (int j = 0; j < (int)cells(c).size(); j++) {
				int b = rnd() & 255;
				if (soft && c == 0x62 || soft && c == 0x61) b |= j & 1 ? 0x10 : 0;
				if (c == 0x21) b = one(5) ? b : (b & ~3) | 1;
				if (c >= 0x41 && c <= 0x43) b = 0x33 + rn(3) + 16 * rn(3) & (one(4) ? rnd() : 255);
				if (c == 0x44 && !one(4)) b |= 8;
				if (c == 0x6C && !one(4)) b &= 0x7A;
				if (c == 0x6A && soft) b &= ~(0x1C & rnd());
				if (c == 0x45) b = j == 3 ? b | 8 : one(3) ? 0x43 : 0x35;
				v.push_back(b);
			}
			if (c == 0x69 && soft) v[0] &= ~0x80;
			set(c, v);
		}
		if (one(60)) {                      // a reset
			quiet(); t->iorst = 1; tick(); m.reset(); int w = 1 + rn(400); ticks(w); if (one(2)) access(false, rn(8), 0); t->iorst = 0;
			if (sincef < 5500) ticks(3); start(); doing = "random"; continue;
		}
		// the program's bytes, and registers that hold no more than what is written: at any time
		int near_f = rn(3);
		for (int j = rn(6); j > 0; j--) {
			switch (rn(6)) {
			case 0: rd(0); break;
			case 1: rd(5); break;
			case 2: rd(6); break;
			case 3: if (sincef < 6150) wr(5, rnd()); break;
			case 4: if (sincef < 6150) wr(6, rnd()); break;
			default: { static const int free_[] = {0x81, 0x84, 0x88, 0x8E, 0x90, 0xA5, 0xC0, 0xC2, 0xC8, 0x20, 0x6B, 0x45, 0xFF}; int c = free_[rn(13)]; wr(0, c);
				int q = rn(cells(c).size() + 1); bool w = one(2) && c != 0x6B && c != 0x45; while (q-- > 0) if (w) wr(1, rnd()); else rd(1); }
			}
			if (sincef > 6200 || sincef < 100) break;
			ticks(rn(600));
			if (sincef > 6150 || sincef < 100) break;
		}
		if (!near_f) {                      // right on the frame's start
			while (sincef > 200 && sincef < 6230) tick();
			ticks(rn(12)); wr(0, 0x81 + rn(15)); for (int j = rn(8); j > 0; j--) { access(false, 1, 0); m.rd8(1); ticks(rn(4)); }
		}
	}
	printf("random: %d frames: ok\n", n);
}

int main(int argc, char **argv) {
	std::string cf; long seed = 0; int n = 1500;
	for (int i = 1; i < argc; i++) {
		if (!strncmp(argv[i], "+coef=", 6)) cf = argv[i] + 6;
		if (!strncmp(argv[i], "+seed=", 6)) seed = atol(argv[i] + 6);
		if (!strncmp(argv[i], "+n=", 3)) n = atoi(argv[i] + 3);
	}
	FILE *f = fopen(cf.c_str(), "r"); if (!f) { printf("FAIL: +coef=FILE\n"); return 1; }
	for (int i = 0; i < 48; i++) { int v; if (fscanf(f, "%x", &v) != 1) return 1; coef[i] = coef[95 - i] = v & 0x4000 ? v - 0x8000 : v; }
	fclose(f);
	int s = 0x3F; for (int &x : half) x = 1;
	for (int k = 2; k < 256; k++) { half[s] = k; s = s >> 1 | ((s ^ s >> 2 ^ s >> 3 ^ s >> 4) & 1) << 7; }
	rs ^= seed * 0x9E3779B97F4A7C15ull; for (int i = 0; i < 10; i++) rnd();
	Verilated::commandArgs(argc, argv); Verilated::randReset(2); Verilated::randSeed(seed + 1);
	t = new Vka49_snd; t->ain = 0; t->go = 0; t->rst = 1; t->iorst = 1; ticks(300); t->rst = 0; t->iorst = 0; m.reset(); ticks(3);
	wr(0, 0x6B); for (int i = 0; i < 46; i++) wr(1, 0);     // a reset leaves the coefficients alone
	if (seed) t_random(n); else { t_registers(); t_gains(); t_tones(); t_halves(); t_play(); t_vms(); }
	printf("PASS %llu clocks\n", (unsigned long long)cyc);
	return 0;
}
