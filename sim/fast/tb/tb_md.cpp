// fx_md against C arithmetic: every pair of edge values, all shift counts, random.
#include "Vfx_md.h"
#include "verilated.h"
#include <cstdio>
#include <cstdint>
typedef uint32_t u32; typedef int32_t s32; typedef int64_t s64;
static u32 rs = 7; static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static Vfx_md t; static long n = 0, bad = 0, most[8];
static void tick() { t.clk = 1; t.eval(); t.clk = 0; t.eval(); }
static void one(int f, u32 a, u32 b) {
	u32 r = 0; bool v = false, dz = false;
	u32 p = rnd() & 31, z = a % 33; bool sx = rnd() & 1;
	if (f >= 5) { dz = t.bad = rnd() % 4 == 0; if (f == 5) { a = z = z ? z : 1; if (p + z > 32) p = 32 - z; r = b >> p; if (z < 32) { r &= (1u << z) - 1; if (sx && r >> (z - 1)) r |= ~0u << z; } t.pn = -p & 31; t.si = (p + z - 1) & 31; t.sx = sx; } }
	else if (f == 1) { s64 p = (s64)(s32)a * (s32)b; r = p; v = p != (s32)p; }
	else if (f == 2) { if (!a) dz = true; else { s64 q = (s64)(s32)b / (s32)a; r = q; v = q != (s32)q; } }
	else if (f == 3) { int s = (int8_t)a; s32 x = b; s64 q = s >= 32 ? 0 : s >= 0 ? (s64)x * (1LL << s) : x >> (s < -31 ? 31 : -s); r = q; v = s > 0 && (s >= 32 ? x != 0 : q != (s32)q); }
	else { int s = a & 31; r = s ? b << s | b >> (32 - s) : b; }
	t.a = a; t.b = b; t.fn = f; t.go = 1; tick(); t.go = 0; int c = 0;
	while (!t.done && !t.dz && c < 60) { tick(); c++; }
	if (c > most[f]) most[f] = c;
	bool ok = dz ? t.dz && !t.done : t.done && (f > 5 || (f == 1 ? t.prd : t.res) == r && t.v == v);
	if (!ok && bad++ < 5) printf("fn %d a %08x b %08x: %08x v%d dz%d, want %08x v%d dz%d\n", f, a, b, t.res, t.v, t.dz, r, v, dz);
	n++; if (dz) { t.rst = 1; tick(); t.rst = 0; } else { t.take = 1; tick(); t.take = 0; }
}
int main() {
	static const u32 e[] = {0, 1, 2, 3, 7, 0x7fff, 0x8000, 0xffff, 0x10000, 0x10001, 0x3fffffff, 0x40000000, 0x7ffffffe, 0x7fffffff, 0x80000000, 0x80000001, 0xbfffffff, 0xc0000000, 0xffff0000, 0xffff7fff, 0xffff8000, 0xfffffffe, 0xffffffff};
	t.rst = 1; tick(); tick(); t.rst = 0;
	for (int f = 1; f < 5; f++) for (u32 a : e) for (u32 b : e) one(f, a, b);
	for (int f = 3; f < 5; f++) for (int c = 0; c < 256; c++) { for (u32 b : e) one(f, c, b); for (int i = 0; i < 32; i++) one(f, c, rnd() % 2 ? 1u << i : ~0u << i); }
	for (int i = 0; i < 400000; i++) one(1 + rnd() % 7, rnd() >> rnd() % 32, (rnd() % 2 ? ~0u : 0) ^ rnd() >> rnd() % 32);
	for (u32 a = 1; a < 33; a++) for (int i = 0; i < 2000; i++) one(5, a, rnd());
	printf("%s md: %ld operations, clocks at most MULL %ld DIVL %ld ASHL %ld ROTL %ld\n", bad ? "FAIL" : "PASS", n, most[1], most[2], most[3], most[4]); return bad != 0;
}
