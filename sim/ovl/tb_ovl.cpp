// The overlays against a model of the picture, every clock of a frame, for both
// line lengths. With a file name: the last frame, both overlays on, as a PPM.
#include "Vovl_top.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
typedef unsigned u;
static const int W = 1280, H = 1024, LAT = 10;
static u hash(u x, u y, u f) { u h = x * 2654435761u ^ y * 40503u * 65537u ^ f * 977u; return (h ^ h >> 13) & 0xFFFFFF; }

struct Ch { char c; const char *f; };           // 3 x 5, rows from the top
static const Ch FONT[] = {
	{'H', "#.##.#####.##.#"}, {'O', "####.##.##.####"}, {'L', "#..#..#..#..###"}, {'D', "##.#.##.##.###."},
	{'C', ".###..#..#...##"}, {'K', "#.##.###.#.##.#"}, {'M', "#.########.##.#"}, {'P', "##.#.###.#..#.."},
	{'W', "#.##.########.#"}, {'A', ".#.#.#####.##.#"}, {'I', "###.#..#..#.###"}, {'T', "###.#..#..#..#."},
	{'2', "###..#####..###"}, {'7', "###..#..#..#..#"}, {'F', "####..####..#.."}, {'4', "#.##.####..#..#"}};
static bool dot(char c, int x, int y) {
	if (x < 0 || x > 2 || y < 0 || y > 4) return false;
	for (const Ch &g : FONT) if (g.c == c) return g.f[y * 3 + x] == '#';
	printf("no letter %c\n", c); exit(1);
}
// what is drawn at x, y, or -1
static int kbd_at(int x, int y, u l) {
	x -= W - 162; y -= H - 42;
	if (x < 0 || y < 0 || x >= 150 || y >= 34) return -1;
	x >>= 1; y >>= 1;
	int cell = (x - 3) / 18, cx = (x - 3) % 18;
	if (x < 3 || cx >= 15) return 0x141414;
	static const char *name[4] = {"HOLD", "LOCK", "COMP", "WAIT"};
	if (y >= 3 && y <= 6) return l >> (3 - cell) & 1 ? 0x30FF40 : 0x404040;
	return dot(name[cell][cx / 4], cx % 4, y - 9) ? 0xC8C8C8 : 0x141414;
}
static int code_at(int x, int y, u v) {
	x -= W - 64; y -= H - 128;
	if (x < 0 || y < 0 || y >= 64) return -1;
	char t[3]; sprintf(t, "%02X", v);
	return dot(t[x / 32], x % 32 / 8, y / 8 - 1) ? 0xFF6000 : 0x181818;
}

int main(int argc, char **argv) {
	struct { int code, kbd; } t[] = {{-1, -1}, {-1, 0}, {-1, 1}, {-1, 2}, {-1, 4}, {-1, 8}, {0x27, -1}, {0xF4, 15}};
	Vovl_top d;
	int bad = 0;
	std::vector<u> img(W * H);
	for (int dir = 0; dir < 2; dir++) {
		int x = 0, y = 0, f = 0, n = -1, px = 0, py = 0, lines = 0;
		u q[LAT] = {}, seen = 0;
		bool ovs = false, ode = false;
		d.direct = dir; d.code_en = d.kbd_en = 0;
		for (long c = 0; n < 8; c++) {
			d.clk = 0; d.eval();
			// the picture's input for this clock
			u rgb = d.de ? hash(x, y, f) : 0;
			d.r = rgb >> 16; d.g = rgb >> 8; d.b = rgb;
			u in = d.hs << 26 | d.vs << 25 | d.de << 24 | rgb;
			u want = q[c % LAT];                // LAT clocks ago
			u got = d.hs_o << 26 | d.vs_o << 25 | d.de_o << 24 | d.r_o << 16 | d.g_o << 8 | d.b_o;
			bool wde = want >> 24 & 1, wvs = want >> 25 & 1;
			if (!wvs && ovs) {                  // the end of the sync: next case; two frames to settle
				if (f >= 3) {
					if (lines != H) { printf("direct %d case %d: %d lines\n", dir, n, lines); bad++; }
					printf("direct %d case %d: %u pixels drawn, %s\n", dir, n, seen, bad ? "BAD" : "ok");
				}
				f++; lines = 0; seen = 0; py = 0;
				if (f >= 3) n = f - 3;
			}
			if (n >= 0 && n < 8) {
				if (wde) {
					int o = t[n].kbd >= 0 ? kbd_at(px, py, t[n].kbd) : -1;
					if (t[n].code >= 0) { int k = code_at(px, py, t[n].code); if (k >= 0) { if (o >= 0) { printf("overlays cover each other at %d %d\n", px, py); return 1; } o = k; } }
					if (o >= 0) { want = (want & 0x7000000) | o; seen++; }
					if (n == 7 && dir) img[py * W + px] = got & 0xFFFFFF;
				}
				if (got != want && bad++ < 5) printf("direct %d case %d: x %d y %d: %07X, wanted %07X\n", dir, n, px, py, got, want);
			}
			if (wde) px++; else { if (ode) { if (px != W) bad++; py++; lines++; } px = 0; }
			ovs = wvs; ode = wde;
			q[c % LAT] = in;
			bool de = d.de;
			if (d.vs) {                         // the next case's settings, in the sync
				int m = f - 2; y = 0;
				if (m >= 0 && m < 8) { d.code_en = t[m].code >= 0; d.code = t[m].code; d.kbd_en = t[m].kbd >= 0; d.kbd = t[m].kbd; }
				else if (m < 0) { d.kbd_en = d.code_en = 0; }
			}
			if (de) x++;
			d.clk = 1; d.eval();
			if (de && !d.de) { x = 0; y++; }
			if (bad > 100) { printf("FAIL\n"); return 1; }
		}
	}
	if (argc > 1) {
		FILE *o = fopen(argv[1], "wb");
		fprintf(o, "P6 %d %d 255\n", W, H);
		for (u p : img) { fputc(p >> 16, o); fputc(p >> 8, o); fputc(p, o); }
		fclose(o);
	}
	printf(bad ? "FAIL\n" : "PASS\n");
	return bad != 0;
}
