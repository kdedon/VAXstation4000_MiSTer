// fx_core in lockstep with an instruction-level VAX model.
//   Vfx_core SEED CLOCKS          random code, registers, translations
//   COV=1: also how often each opcode completed
//   Vfx_core -p prog.bin HEXBASE  a program, until HALT; prints its speed
// After each completed instruction registers and condition codes must match,
// and every store must match in order. An instruction handed over is run by
// the model; one the model does not know changes the state at random.
// Fills fail, now and then or always at that place. Another device writes memory; an instruction may
// see such a write from then on, and must once its cache entry was cleared
// before the instruction began. Writes are seen in order.
#include "Vfx_core.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <deque>
#include <algorithm>
#include <map>
#include <set>
#include <unordered_map>
#include <vector>
typedef uint32_t u32; typedef uint64_t u64; typedef int32_t s32; typedef int64_t s64; typedef uint8_t u8;
static u32 rs = 1; static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
static u32 hsh(u32 x) { x *= 0x9E3779B1; x ^= x >> 15; x *= 0x85EBCA77; x ^= x >> 13; return x; }
static bool prog;
// some longwords look like a frame's mask word, so that RET finds good ones
static u32 deflt(u32 a) { u32 v = hsh(~a); return v & 0x700 ? v : v & 0xEFFF000F; }
struct Mem {                                  // by physical quadword
	std::unordered_map<u32, u64> m; bool keep = false; std::vector<std::pair<u32, u64>> old;
	u64 &q(u32 a) { auto i = m.find(a); if (i != m.end()) return i->second; return m[a] = prog ? 0 : (u64)deflt(a + 0x10000000) << 32 | deflt(a); }
	u8 rb(u32 a) { return q(a >> 3) >> 8 * (a & 7); }
	void wb(u32 a, u8 v) { u64 &x = q(a >> 3); if (keep) old.push_back({a >> 3, x}); int s = 8 * (a & 7); x = (x & ~(0xFFull << s)) | (u64)v << s; }
};
static Mem mm, dm;                            // the model's, the pipeline's
static std::vector<u8> code; static u32 cbase;
static u8 cb(u32 va) { return prog ? mm.rb(va & 0x3FFFFFFF) : code[(va - cbase) % code.size()]; }
static bool mapen, is; static int mode, prv; static std::vector<u32> mlog; static std::unordered_map<u32, bool> mset, pset;   // pages modified: the model's, those asked for
static bool acc(int p, int m, bool w) {
	static const char *t[16] = {"", "", "W", "R", "WWWW", "WW", "WR", "RR", "WWW", "WWR", "WRR", "RRR", "WWWR", "WWRR", "WRRR", "RRRR"};
	int n = strlen(t[p]); return m < n && (!w || t[p][m] == 'W');
}
struct Fault {};
struct Pte { bool ok; int pr; bool m; u32 pfn; };
static Pte pte(u32 va) {
	u32 v = va >> 9, h = hsh(v ^ 0x55AA); Pte p; p.ok = h % 40 != 0; p.pr = (h >> 8) % 6 ? 4 : (h >> 12) & 15;
	p.pfn = hsh(v) & 0xFFFFF; if ((h >> 20) % 50 == 0) p.pfn |= 0x100000; p.m = mset.count(v) || pset.count(v) || (h >> 4) % 2; return p;
}
static bool io_seen;
static u32 xlat(u32 va, bool w) {
	u32 pa;
	if (!mapen) pa = va & 0x3FFFFFFF;
	else { Pte p = pte(va); if (!acc(p.pr, mode, w) || !p.ok) throw Fault(); if (w && !mset.count(va >> 9)) { mset[va >> 9] = true; if (mm.keep) mlog.push_back(va >> 9); } pa = p.pfn << 9 | (va & 511); }
	if (pa >> 29) io_seen = true;
	return pa;
}
struct St { u32 pa; int n; u64 d; };
struct Wr { long no; u32 qa, be; u64 d; long clr; };  // a write that reached memory, numbered; clr: when its entry was cleared
static std::deque<Wr> dq, pend;               // by the pipeline, not matched yet; by the device, not seen yet
static std::vector<Wr> got;                   // seen by this instruction
static u32 rq[64]; static int rqn, nacc, at[2]; static u32 lastq;
static bool oldmask;                         // see CALLS
static void put(Mem &m, const Wr &w) { for (int i = 0; i < 8; i++) if (w.be >> i & 1) m.wb((w.qa << 3) + i, w.d >> 8 * i); }
static void see() { put(mm, pend.front()); got.push_back(pend.front()); pend.pop_front(); }
struct M {
	u32 r[16]; int cc; u32 ipl = 31, ssp = 0, osp[2] = {}, icr = 0; bool halted = false; bool special;
	std::vector<St> w;
	u64 rd(u32 a, int n) { u64 v = 0; for (int i = 0; i < n; i++) {
		u32 pa = xlat(a + i, false); if (pa >> 3 != lastq) { lastq = pa >> 3; rq[rqn++ & 63] = lastq; nacc++; for (int k : at) if (k == nacc) see(); } v |= (u64)mm.rb(pa) << 8 * i; } return v; }
	// of two strings: each reads its quadwords on its own, also those they share
	u32 sq[2]; u8 rds(u32 a, int k) { lastq = sq[k]; u8 v = rd(a, 1); sq[k] = lastq; return v; }
	void wr(u32 a, int n, u64 d) { for (int i = 0; i < n; i++) xlat(a + i, true); if ((a & 7) + n > 8) special = true; w.push_back({a, n, d}); }
	struct Op { int k; u32 a; int n; u64 v; };  // k: 0 value, 1 register, 2 memory
	u32 pc; u32 t[16];
	u32 imm(int n) { u32 v = 0; for (int i = 0; i < n; i++) v |= (u32)cb(pc + i) << 8 * i; pc += n; return v; }
	Op spec(int n, char ac, bool fp = false) {                 // ac: r w m a
		lastq = ~0u;                             // each operand is read on its own
		int b = imm(1), md = b >> 4, rn = b & 15; u32 ix = 0; bool x = false;
		if (md == 4) { if (rn == 15) throw 1; ix = t[rn] * n; x = true; b = imm(1); md = b >> 4; rn = b & 15; if (md < 6 || b == 0x8F) throw 1; }
		if (md < 4) { if (ac != 'r' || fp) throw 1; return {0, 0, n, (u64)(b & 63)}; }
		if (md == 5) { if (ac == 'a' || rn == 15) throw 1; Op o{1, (u32)rn, n, t[rn]}; if (n == 8) { if (rn > 13) throw 1; o.v |= (u64)t[rn + 1] << 32; } return o; }
		if (b == 0x8F) { if (ac != 'r') throw 1; Op o{0, 0, n, imm(n > 4 ? 4 : n)}; if (n == 8) o.v |= (u64)imm(4) << 32; return o; }
		u32 a;
		if (b == 0x9F) a = imm(4);
		else {
			if (rn == 15 && md < 10) throw 1;
			switch (md) {
			case 6: a = t[rn]; break;
			case 7: a = t[rn] -= n; break;
			case 8: a = t[rn]; t[rn] += n; break;
			case 9: a = rd(t[rn], 4); t[rn] += 4; break;
			default: {
				int sz = md < 12 ? 1 : md < 14 ? 2 : 4; u32 d = imm(sz); if (sz == 1) d = (s32)(int8_t)d; else if (sz == 2) d = (s32)(int16_t)d;
				a = d + (rn == 15 ? pc : t[rn]); if (md & 1) a = rd(a, 4); }
			}
		}
		lastq = ~0u; a += ix; Op o{2, a, n, a};   // so is a pointer
		if (ac == 'r' || ac == 'm') o.v = rd(a, n);
		if (ac == 'm' || ac == 'w') for (int i = 0; i < n; i++) xlat(a + i, true);
		return o;
	}
	void put(const Op &o, u64 v) {
		if (o.k == 1) { u32 m = o.n >= 4 ? ~0u : (1u << 8 * o.n) - 1; t[o.a] = (t[o.a] & ~m) | (v & m); if (o.n == 8) t[o.a + 1] = v >> 32; }
		else if (o.n == 8 && (o.a & 7) == 4) { wr(o.a, 4, (u32)v); wr(o.a + 4, 4, v >> 32); }   // in halves
		else wr(o.a, o.n, v);
	}
	static s64 sx(u64 v, int n) { return n == 8 ? (s64)v : (s64)(v << (64 - 8 * n)) >> (64 - 8 * n); }
	// one instruction; throws if it faults (Fault) or is not known (int)
	void run() {
		w.clear(); lastq = sq[0] = sq[1] = ~0u; nacc = 0; special = false; io_seen = false; memcpy(t, r, sizeof t); pc = r[15]; int c = cc; int op = imm(1);
		auto nz = [&](u64 v, int n) { return (sx(v, n) < 0 ? 8 : 0) | (sx(v, n) == 0 ? 4 : 0); };
		auto push = [&](u32 v) { t[14] -= 4; wr(t[14], 4, v); };
		auto addf = [&](u64 a, u64 b, int ci, int n) { u64 mk = n == 4 ? ~0u : (1u << 8 * n) - 1; u64 s = (a & mk) + (b & mk) + ci; s64 e = sx(a, n) + sx(b, n) + ci; c = nz(s, n) | (e != sx(s, n) ? 2 : 0) | (s >> 8 * n & 1); return s & mk; };
		auto subf = [&](u64 b, u64 a, int ci, int n) { u64 mk = n == 4 ? ~0u : (1u << 8 * n) - 1; b &= mk; a &= mk; u64 s = b - a - ci; s64 e = sx(b, n) - sx(a, n) - ci; c = nz(s, n) | (e != sx(s, n) ? 2 : 0) | (b < a + ci); return s & mk; };
		auto br = [&](bool y, int n) { s32 d = n == 1 ? (s32)(int8_t)imm(1) : (s32)(int16_t)imm(2); if (y) pc += d; };
		int g = op >> 4, lo = op & 15;
		int n = g == 8 || g == 9 ? 1 : g == 0xA || g == 0xB ? 2 : 4;
		if (op == 0x00 && prog) { halted = true; return; }
		if (op == 0x01) {}
		else if (op == 0x05) { u32 a = rd(t[14], 4); t[14] += 4; pc = a; }
		else if (op == 0x10) { u32 p = pc + 1; br(true, 1); push(p); }
		else if (op == 0x30) { u32 p = pc + 2; br(true, 2); push(p); }
		else if (op == 0x11) br(true, 1);
		else if (op == 0x31) br(true, 2);
		else if (g == 1 && lo != 6 && lo != 7) {
			int N = c >> 3, Z = c >> 2 & 1, V = c >> 1 & 1, C = c & 1; bool y;
			switch (lo) { case 2: y = !Z; break; case 3: y = Z; break; case 4: y = !(N | Z); break; case 5: y = N | Z; break; case 8: y = !N; break; case 9: y = N; break;
			case 10: y = !(C | Z); break; case 11: y = C | Z; break; case 12: y = !V; break; case 13: y = V; break; case 14: y = !C; break; default: y = C; }
			br(y, 1);
		}
		else if (op == 0x16 || op == 0x17) { Op o = spec(1, 'a'); if (op == 0x16) push(pc); pc = o.a; }
		else if (op == 0xE8 || op == 0xE9) { Op o = spec(4, 'r'); br((o.v & 1) == (op == 0xE8), 1); }
		else if (op == 0xF4 || op == 0xF5) { Op o = spec(4, 'm'); int k = c & 1; u32 v = subf(o.v, 1, 0, 4); c = (c & ~1) | k; br(op == 0xF4 ? (s32)v >= 0 : (s32)v > 0, 1); put(o, v); }
		else if (op == 0xF2 || op == 0xF3) { Op l = spec(4, 'r'), o = spec(4, 'm'); int k = c & 1; u32 v = addf(o.v, 1, 0, 4); c = (c & ~1) | k; br(op == 0xF2 ? (s32)v < (s32)l.v : (s32)v <= (s32)l.v, 1); put(o, v); }
		else if (op == 0x7D) { Op o = spec(8, 'r'), d = spec(8, 'w'); c = (c & 1) | nz(o.v, 8); put(d, o.v); }
		else if (op == 0x70) { Op o = spec(8, 'r', true), d = spec(8, 'w'); if (!(o.v >> 7 & 255) && o.v) throw 1; c = (c & 1) | (o.v >> 15 & 1) << 3 | !o.v << 2; put(d, o.v); }
		else if (op == 0x7C) { Op d = spec(8, 'w'); c = (c & 1) | 4; put(d, 0); }
		else if (op == 0xDD) { Op o = spec(4, 'r'); c = (c & 1) | nz(o.v, 4); push(o.v); }
		else if (op == 0x9E || op == 0x3E || op == 0xDE || op == 0x9F || op == 0x3F || op == 0xDF || op == 0x7E || op == 0x7F) {
			int z = g == 7 ? 8 : g == 9 ? 1 : g == 3 ? 2 : 4; Op o = spec(z, 'a'); c = (c & 1) | nz(o.a, 4); if (op & 1) push(o.a); else { Op d = spec(4, 'w'); put(d, o.a); }
		}
		else if (op == 0x9A || op == 0x9B || op == 0x3C) { Op o = spec(op == 0x3C ? 2 : 1, 'r'); int z = op == 0x9B ? 2 : 4; Op d = spec(z, 'w'); u32 v = o.v & (op == 0x3C ? 0xFFFF : 0xFF); c = (c & 1) | nz(v, z); put(d, v); }
		else if (op == 0x98 || op == 0x99 || op == 0x32) { Op o = spec(op == 0x32 ? 2 : 1, 'r'); int z = op == 0x99 ? 2 : 4; Op d = spec(z, 'w'); u32 v = sx(o.v, op == 0x32 ? 2 : 1); c = nz(v, z); put(d, v); }
		else if (op == 0xD8) { Op a = spec(4, 'r'), o = spec(4, 'm'); u32 v = addf(o.v, a.v, c & 1, 4); put(o, v); }
		else if (op == 0xD9) { Op a = spec(4, 'r'), o = spec(4, 'm'); u32 v = subf(o.v, a.v, c & 1, 4); put(o, v); }
		else if ((g == 8 || g == 0xA || g == 0xC) && lo < 14 && !(g != 8 && 0 == 1) && (lo < 4 || lo >= 8)) {
			Op a = spec(n, 'r'), b, d; bool three = lo & 1; if (three) { b = spec(n, 'r'); d = spec(n, 'w'); } else { b = d = spec(n, 'm'); }
			u32 mk = n == 4 ? ~0u : (1u << 8 * n) - 1; u32 v;
			switch (lo >> 1) { case 0: v = addf(b.v, a.v, 0, n); break; case 1: v = subf(b.v, a.v, 0, n); break;
			case 4: v = a.v | b.v; break; case 5: v = b.v & ~a.v; break; default: v = a.v ^ b.v; }
			v &= mk; if (lo >= 8) c = (c & 1) | nz(v, n); put(d, v);
		}
		else if (op == 0xC4 || op == 0xC5) { Op a = spec(4, 'r'), b, d; if (op & 1) { b = spec(4, 'r'); d = spec(4, 'w'); } else b = d = spec(4, 'm'); s64 p = (s64)(s32)a.v * (s32)b.v; c = nz(p, 4) | (p != (s32)p ? 2 : 0); put(d, (u32)p); }
		else if ((op == 0xC6 || op == 0xC7)) { Op a = spec(4, 'r'), b, d; if (op & 1) { b = spec(4, 'r'); d = spec(4, 'w'); } else b = d = spec(4, 'm'); if (!(u32)a.v) throw 1; s64 q = (s64)(s32)b.v / (s32)a.v; c = nz(q, 4) | (q != (s32)q ? 2 : 0); put(d, (u32)q); }
		else if (op == 0x90 || op == 0xB0 || op == 0xD0) { Op a = spec(n, 'r'), d = spec(n, 'w'); c = (c & 1) | nz(a.v, n); put(d, a.v); }
		else if (op == 0x91 || op == 0xB1 || op == 0xD1) { Op a = spec(n, 'r'), b = spec(n, 'r'); s64 x = sx(a.v, n), y = sx(b.v, n); u64 mk = n == 4 ? ~0u : (1u << 8 * n) - 1; c = (x < y ? 8 : 0) | (x == y ? 4 : 0) | ((a.v & mk) < (b.v & mk)); }
		else if (op == 0x92 || op == 0xB2 || op == 0xD2) { Op a = spec(n, 'r'), d = spec(n, 'w'); c = (c & 1) | nz(~a.v, n); put(d, ~a.v); }
		else if (op == 0x93 || op == 0xB3 || op == 0xD3) { Op a = spec(n, 'r'), b = spec(n, 'r'); c = (c & 1) | nz(a.v & b.v, n); }
		else if (op == 0x94 || op == 0xB4 || op == 0xD4) { Op d = spec(n, 'w'); c = (c & 1) | 4; put(d, 0); }
		else if (op == 0x95 || op == 0xB5 || op == 0xD5) { Op a = spec(n, 'r'); c = nz(a.v, n); }
		else if (op == 0x96 || op == 0xB6 || op == 0xD6) { Op o = spec(n, 'm'); u32 v = addf(o.v, 1, 0, n); put(o, v); }
		else if (op == 0x97 || op == 0xB7 || op == 0xD7) { Op o = spec(n, 'm'); u32 v = subf(o.v, 1, 0, n); put(o, v); }
		else if (op == 0x8E || op == 0xAE || op == 0xCE) { Op a = spec(n, 'r'), d = spec(n, 'w'); u32 v = subf(0, a.v, 0, n); put(d, v); }
		else if ((prog || op == 0xDA || op == 0xDB || (op >= 0xEC && op <= 0xEF) || op == 0xFB || op == 0x04 || op == 0x78 || op == 0x9C || op == 0x28 || op == 0x29 || op == 0x2C || op == 0x2D || op == 0x3A || op == 0x3B || op == 0x0C || op == 0x0D || op == 0xBA || op == 0xBB || op == 0x8F || op == 0xAF || op == 0xCF || op >= 0xE0 && op <= 0xE5) && more(op, c, push, br, nz)) {}
		else throw 1;
		t[15] = pc; memcpy(r, t, sizeof r); cc = c;
		for (auto &s : w) for (int i = 0; i < s.n; i++) mm.wb(xlat(s.pa + i, true), s.d >> 8 * i);
	}
	template <class P, class B, class Z> bool more(int op, int &c, P push, B br, Z nz) {
		if (op == 0x78) { Op n = spec(1, 'r'), a = spec(4, 'r'), d = spec(4, 'w'); int s = (int8_t)n.v; s32 x = a.v; s64 v = s >= 32 ? 0 : s >= 0 ? (s64)x << s : x >> (s < -31 ? 31 : -s); c = nz(v, 4) | ((s > 0 && (s >= 32 ? x != 0 : v != (s32)v)) ? 2 : 0); put(d, (u32)v); }
		else if (op == 0x9C) { Op n = spec(1, 'r'), a = spec(4, 'r'), d = spec(4, 'w'); int s = n.v & 31; u32 x = a.v, v = s ? x << s | x >> (32 - s) : x; c = (c & 1) | nz(v, 4); put(d, v); }
		else if (op == 0xDB) { if (mode) throw 1; Op o = spec(4, 'r'); Op d = spec(4, 'w'); u32 v = 0x80; if (o.v == 2) v = ssp; else if (o.v == 18) v = ipl; else if (o.v == 0) v = is ? osp[0] : t[14]; else if (o.v == 4) v = is ? t[14] : osp[1]; else if (o.v == 26) v = icr; else if (o.v == 56) v = mapen; else if (!prog) throw 1; put(d, v); c = (c & 1) | nz(v, 4); }
		else if (op == 0xDA) { if (mode) throw 1; Op s = spec(4, 'r'), o = spec(4, 'r'); if (o.v == 2) ssp = s.v; else if (prog && o.v == (is ? 0 : 4)) osp[!is] = s.v; else if (o.v == 18) { if (s.v >> 5) throw 1; ipl = s.v; } else if (!prog) throw 1; c = (c & 1) | nz(s.v, 4); }
		else if (op == 0xE0 || op == 0xE1) { Op p = spec(4, 'r'); int b = imm(1); pc--; u32 v; if (b >> 4 == 5) { Op o = spec(4, 'r'); if (p.v > 31) throw 1; v = o.v >> (p.v & 31); } else { Op o = spec(1, 'a'); v = rd(o.a + ((s32)p.v >> 3), 1) >> (p.v & 7); } br((v & 1) == (op == 0xE0), 1); }
		else if (op >= 0xE2 && op <= 0xE5) {
			Op p = spec(4, 'r'); int b = imm(1); pc--; bool set = op < 0xE4, old;
			if (b >> 4 == 5) { Op o = spec(4, 'm'); if (p.v > 31) throw 1; u32 m = 1u << (p.v & 31); old = o.v & m; put(o, set ? o.v | m : o.v & ~m); }
			else { Op o = spec(1, 'a'); u32 a = o.a + ((s32)p.v >> 3), m = 1 << (p.v & 7), v = rd(a, 1); old = v & m; wr(a, 1, set ? v | m : v & ~m); }
			br(old == !(op & 1), 1);
		}
		else if (op >= 0xEC && op <= 0xEF) {
			Op p = spec(4, 'r'), z = spec(1, 'r'); int b = imm(1), s = z.v & 255; pc--; u64 v = 0; if (s > 32) throw 1;
			if (b >> 4 == 5) { Op o = spec(4, 'r'); if (s) { if ((u32)p.v > 31 || (s + p.v > 32 && o.a > 13)) throw 1; v = o.v; if (s + p.v > 32) v |= (u64)t[o.a + 1] << 32; v >>= p.v; } }
			else { Op o = spec(1, 'a'); if (s) v = rd(o.a + ((s32)p.v >> 3), ((p.v & 7) + s + 7) / 8) >> (p.v & 7); }
			v = s ? v & ((1ull << s) - 1) : 0; if (!(op & 1) && s && v >> (s - 1) & 1) v |= ~0ull << s;
			if (op >= 0xEE) { Op d = spec(4, 'w'); put(d, (u32)v); c = (c & 1) | nz((u32)v, 4); } else { Op o = spec(4, 'r'); s32 x = v, y = o.v; c = (x < y ? 8 : 0) | (x == y ? 4 : 0) | ((u32)x < (u32)y); }
		}
		// only the other CPU's: INSV, FFS, EMUL, ASHQ
		else if (prog && op == 0xF0) { Op s = spec(4, 'r'), p = spec(4, 'r'), z = spec(1, 'r'); int b = imm(1); pc--; Op o = spec(b >> 4 == 5 ? 4 : 1, b >> 4 == 5 ? 'm' : 'a'); int q = p.v & 7, k = z.v & 255; if (b >> 4 == 5) { u32 m = (u32)((1ull << k) - 1) << p.v; put(o, ((u32)o.v & ~m) | ((u32)s.v << p.v & m)); } else { u32 a = o.a + ((s32)p.v >> 3); int by = (q + k + 7) / 8; u64 m = ((1ull << k) - 1) << q, x = 0; for (int i = 0; i < by; i++) x |= rd(a + i, 1) << 8 * i; x = (x & ~m) | (s.v << q & m); for (int i = 0; i < by; i++) wr(a + i, 1, x >> 8 * i & 255); } }
		else if (prog && op == 0xEA) { spec(4, 'r'); spec(1, 'r'); Op o = spec(4, 'r'), d = spec(4, 'w'); u32 v = o.v; put(d, v ? __builtin_ctz(v) : 32); c = v ? 0 : 4; }
		else if (prog && op == 0x7A) { Op a = spec(4, 'r'), b = spec(4, 'r'), x = spec(4, 'r'), d = spec(8, 'w'); s64 v = (s64)(s32)a.v * (s32)b.v + (s32)x.v; c = nz(v, 8); put(d, v); }
		else if (prog && op == 0x79) { Op n = spec(1, 'r'), a = spec(8, 'r'), d = spec(8, 'w'); u64 v = a.v << (n.v & 63); c = nz(v, 8) | ((s64)v >> (n.v & 63) != (s64)a.v ? 2 : 0); put(d, v); }
		else if (op == 0x28) { Op n = spec(2, 'r'), s = spec(1, 'a'), d = spec(1, 'a'); u32 k = n.v & 0xFFFF; if (!prog && k > 4096) throw 1; std::vector<u8> b(k); for (u32 i = 0; i < k; i++) b[i] = rd(s.a + i, 1); for (u32 i = 0; i < k;) { u32 p = d.a + i, z = std::min(k - i, 8 - (p & 7)); u64 v = 0; for (u32 j = 0; j < z; j++) v |= (u64)b[i + j] << 8 * j; wr(p, z, v); i += z; } t[0] = t[2] = t[4] = t[5] = 0; t[1] = s.a + k; t[3] = d.a + k; c = 4; }
		else if (op == 0x2C) {
			Op n = spec(2, 'r'), s = spec(1, 'a'), f = spec(1, 'r'), m = spec(2, 'r'), d = spec(1, 'a'); u32 a = n.v & 0xFFFF, k = m.v & 0xFFFF, c0 = std::min(a, k);
			if (!prog && k > 4096) throw 1;
			std::vector<u8> b(k, f.v); for (u32 i = 0; i < c0; i++) b[i] = rd(s.a + i, 1);
			for (u32 i = 0; i < k;) { u32 p = d.a + i, z = std::min(k - i, 8 - (p & 7)); u64 v = 0; for (u32 j = 0; j < z; j++) v |= (u64)b[i + j] << 8 * j; wr(p, z, v); i += z; }
			t[0] = a - c0; t[2] = t[4] = t[5] = 0; t[1] = s.a + c0; t[3] = d.a + k; c = ((int16_t)a < (int16_t)k ? 8 : 0) | (a == k ? 4 : 0) | (a < k);
		}
		else if (op == 0x29) { Op n = spec(2, 'r'), s = spec(1, 'a'), d = spec(1, 'a'); u32 k = n.v & 0xFFFF, i = 0; if (!prog && k > 4096) throw 1; u8 x = 0, y = 0; for (; i < k; i++) { x = rds(s.a + i, 0); y = rds(d.a + i, 1); if (x != y) break; } t[0] = t[2] = k - i; t[1] = s.a + i; t[3] = d.a + i; if (i == k) x = y = 0; c = ((int8_t)x < (int8_t)y ? 8 : 0) | (x == y ? 4 : 0) | (x < y); }
		else if (op == 0x2D) {
			Op n = spec(2, 'r'), s = spec(1, 'a'), f = spec(1, 'r'), m = spec(2, 'r'), d = spec(1, 'a'); u32 a = n.v & 0xFFFF, k = m.v & 0xFFFF, i = 0; u8 x = 0, y = 0;
			if (!prog && std::max(a, k) > 4096) throw 1;
			for (; i < std::max(a, k); i++) { x = i < a ? rds(s.a + i, 0) : f.v; y = i < k ? rds(d.a + i, 1) : f.v; if (x != y) break; } if (i == std::max(a, k)) x = y = 0;
			t[0] = a - std::min(a, i); t[1] = s.a + std::min(a, i); t[2] = k - std::min(k, i); t[3] = d.a + std::min(k, i); c = ((int8_t)x < (int8_t)y ? 8 : 0) | (x == y ? 4 : 0) | (x < y);
		}
		else if (op == 0x3A || op == 0x3B) { Op h = spec(1, 'r'), n = spec(2, 'r'), s = spec(1, 'a'); u32 k = n.v & 0xFFFF, i = 0; while (i < k && (rd(s.a + i, 1) == (h.v & 255)) != (op == 0x3A)) i++; t[0] = k - i; t[1] = s.a + i; c = i == k ? 4 : 0; }
		else if (op == 0x8F || op == 0xAF || op == 0xCF) { int n = op >> 6 & 1 ? 4 : op >> 5 & 1 ? 2 : 1; u32 k = n == 4 ? ~0u : (1u << 8 * n) - 1; Op s = spec(n, 'r'), b = spec(n, 'r'), l = spec(n, 'r'); u32 i = (u32)(s.v - b.v) & k, m = l.v & k; c = (sx(i, n) < sx(m, n) ? 8 : 0) | (i == m ? 4 : 0) | (i < m); u32 p = pc; if (i <= m) pc = p + (s32)(int16_t)rd(p + 2 * i, 2); else pc = p + 2 * m + 2; }
		else if (op == 0x0C || op == 0x0D) { Op k = spec(1, 'r'), n = spec(2, 'r'), b = spec(1, 'a'); int pm = std::max((int)k.v & 3, prv); bool ok = !mapen || acc(pte(b.a).pr, pm, op & 1) && acc(pte(b.a + (n.v & 0xFFFF) - 1).pr, pm, op & 1); c = (c & 1) | !ok << 2; }
		else if (op == 0xBB) { Op k = spec(2, 'r'); u32 s0 = t[14]; for (int i = 14; i >= 0; i--) if (k.v >> i & 1) push(i == 14 ? s0 : t[i]); }
		else if (op == 0xBA) { Op k = spec(2, 'r'); u32 s = t[14]; for (int i = 0; i < 15; i++) if (k.v >> i & 1) { lastq = ~0u; u32 v = rd(s, 4); s += 4; if (i < 14) t[i] = v; else { t[14] = v; } } if (!(k.v >> 14 & 1)) t[14] = s; }
		else if (op == 0xFB) {
			Op n = spec(4, 'r'), a = spec(1, 'a'); push(n.v); u32 ap = t[14]; u32 m = rd(a.a, 2);
			// The count may be stored over the mask, which is instruction stream: with no
			// REI between, either value may be used.
			for (int i = 0; i < 2 && !oldmask; i++) for (int j = 0; j < 4; j++) if (xlat(a.a + i, false) == xlat(ap + j, true)) m = (m & ~(0xFFu << 8 * i)) | (n.v >> 8 * j & 0xFF) << 8 * i;
			if (!prog && m >> 12) throw 1; int al = t[14] & 3; t[14] &= ~3u;
			for (int i = 11; i >= 0; i--) if (m >> i & 1) push(t[i]);
			push(pc); push(t[13]); push(t[12]); push((u32)al << 30 | 1u << 29 | (m & 0xFFF) << 16); push(0); t[13] = t[14]; t[12] = ap; pc = a.a + 2; c = 0;
		}
		else if (op == 0x04) {
			auto pop = [&](u32 a) { lastq = ~0u; return (u32)rd(a, 4); };   // each longword is read on its own
			u32 s = t[13] + 4, k = pop(s); if (k & 0xFFF0) throw 1; s += 4; t[12] = pop(s); s += 4; u32 fp = pop(s); s += 4; pc = pop(s); s += 4;
			for (int i = 0; i < 12; i++) if (k >> (16 + i) & 1) { t[i] = pop(s); s += 4; } t[13] = fp; t[14] = s + (k >> 30); if (k >> 29 & 1) { u32 n = pop(t[14]); t[14] += 4 + 4 * (n & 255); } c = k & 15;
		}
		else return false;
		return true;
	}
};
int main(int ac, char **av) {
	prog = ac > 2 && !strcmp(av[1], "-p"); const bool irqy = !prog && atoi(av[1]) % 5 == 3; long N = 1000000, clk = 0, ret = 0, slow = 0, stopped = 0, slowclk = 0, errs = 0; M m; bool dbg = getenv("DBG");
	int lat = getenv("LAT") ? atoi(getenv("LAT")) : prog ? 4 : -1;
	if (prog) {
		cbase = strtoul(av[3], 0, 16); FILE *f = fopen(av[2], "rb"); int c; for (u32 a = cbase; (c = fgetc(f)) != EOF; a++) { mm.wb(a, c); dm.wb(a, c); } fclose(f);
		for (int i = 0; i < 16; i++) m.r[i] = 0; m.r[14] = 0x100000; m.r[15] = strtoul(ac > 4 ? av[4] : av[3], 0, 16); m.cc = 0; mode = 0; mapen = false; is = true; N = 200000000;
	} else {
		rs = hsh(atoi(av[1])) | 1; N = atol(av[2]); code.resize(4096); cbase = rnd() & 0x3FFFF000;
		static const u8 ops[] = {0x01,0x05,0x04,0xFB,0xFB,0x04,0x10,0x11,0x12,0x13,0x14,0x15,0x16,0x17,0x18,0x19,0x1A,0x1B,0x1C,0x1D,0x1E,0x1F,0x30,0x31,0x32,0x3C,0x3E,0x3F,0x98,0x99,0x9A,0x9B,0x9E,0x9F,0xDE,0xDF,0xDD,0xD8,0xD9,0xE8,0xE9,0xF2,0xF3,0xF4,0xF5,0x8E,0xAE,0xCE,
			0x90,0x91,0x92,0x93,0x94,0x95,0x96,0x97,0xB0,0xB1,0xB2,0xB3,0xB4,0xB5,0xB6,0xB7,0xD0,0xD1,0xD2,0xD3,0xD4,0xD5,0xD6,0xD7,0xD0,0xD0,0xD0,0xD1,0xD5,0xC0,0xC1,0xC2,0xC3,0xC0,0xC1,0xC2,0xC3,0xC4,0xC5,0xC6,0xC7,0xC4,0xC5,0x78,0x78,0x9C,0xE0,0xE1,0xE0,0xE1,0xE2,0xE3,0xE4,0xE5,0x28,0x29,0x2C,0x2C,0x2D,0x2D,0x3A,0x3B,0x0C,0x0D,0x0C,0x0D,0xBA,0xBA,0xBB,0xBB,0x8F,0xAF,0xCF,0xDA,0xDB,0x7C,0x7D,0x7D,0x7D,0x70,0x70,0x7E,0x7F,0xEC,0xED,0xEE,0xEE,0xEF,0xEF,0xEF};
		// mostly opcodes and specifiers in sensible places; where a branch
		// lands in the middle, whatever is there runs
		size_t p = 0; auto e = [&](u32 v, int n) { while (n--) { if (p < code.size()) code[p++] = v; v >>= 8; } };
		while (p < code.size()) {
			int k = rnd() % 100; u8 op = k < 75 ? ops[rnd() % sizeof ops] : k < 98 ? (0x80 | (rnd() % 3 * 0x20) | (rnd() % 14)) : rnd();
			// every fifth seed: many branches with multiplies and shifts behind them
			static const u8 mb[] = {0xC4,0xC5,0x78,0x9C,0xC6,0xC4,0x12,0x13,0x14,0x15,0x18,0x19,0xE8,0xF5,0xD0,0xD1};
			if (atoi(av[1]) % 5 == 0 && rnd() % 4) op = mb[rnd() % sizeof mb];
			// another fifth: bit fields, quadwords, internal registers
			static const u8 nb[] = {0xEC,0xED,0xEE,0xEF,0xEF,0x2C,0x7C,0x7D,0x70,0x70,0x7E,0xDA,0xDB,0xD0,0xC0,0xD1,0x12,0x14,0xF5};
			if (atoi(av[1]) % 5 == 1 && rnd() % 4) op = nb[rnd() % sizeof nb];
			// another: strings, with interrupts often
			static const u8 sb[] = {0x2C,0x2C,0x2C,0x28,0x28,0x29,0x2D,0x3A,0x3B,0xD0,0x9E,0xC0};
			if (irqy && rnd() % 6) op = sb[rnd() % sizeof sb];
			// another: registers saved, bits changed, probes, cases, compares
			static const u8 vb[] = {0xBA,0xBB,0xBB,0xE2,0xE3,0xE4,0xE5,0xE0,0x0C,0x0D,0x2D,0x8F,0xAF,0xD0,0xC0,0xD5,0x12,0x14,0x05,0xF5};
			if (atoi(av[1]) % 5 == 2 && rnd() % 4) op = vb[rnd() % sizeof vb];
			e(op, 1);
			static const u8 mf[] = {0, 4, 26, 56, 0, 4, 26, 56, 27, 24, 16, 57, 58, 6};
			static const u8 pr[] = {18, 18, 18, 18, 2, 2, 2, 2, 1, 0x52}; u8 ipr = op == 0xDB && rnd() % 2 ? mf[rnd() % sizeof mf] : pr[rnd() % sizeof pr];
			int g = op >> 4, lo = op & 15, ns = 0, z = g == 8 || g == 9 ? 1 : g == 10 || g == 11 ? 2 : 4, bd = 0;
			if (g == 1 && lo != 6 && lo != 7) bd = 1; else if (op == 0x30 || op == 0x31) bd = 2; else if (op == 0x16 || op == 0x17 || op == 0xDD || op == 0xDF || op == 0x9F || op == 0x3F) ns = 1;
			else if (op == 0xE8 || op == 0xE9 || op == 0xF4 || op == 0xF5) ns = 1, bd = 1; else if (op == 0xF2 || op == 0xF3) ns = 2, bd = 1;
			else if ((g == 8 || g == 10 || g == 12) && lo < 14) ns = lo & 1 ? 3 : 2; else if ((g & 9) == 9 && g != 15 && lo >= 4 && lo < 8) ns = 1; else if (op > 5) ns = 2;
			if (op == 0x70) ns = 2, z = 8;
			if (op == 0xBA || op == 0xBB) ns = 1; if (g == 7 && lo >= 12) ns = lo == 13 || lo == 14 ? 2 : 1, z = 8;
			if (op == 0x3C || op == 0x32) z = 2; if (op == 4) ns = 0; if (op == 0x78 || op == 0x9C || op == 0x28 || op == 0x29 || op == 0x3A || op == 0x3B || (g % 2 == 0 && lo == 15) || op == 0x0C || op == 0x0D) ns = 3; if (op == 0x3A || op == 0x3B) z = 1; if (op >= 0xE0 && op <= 0xE5) bd = 1; bool vf = op >= 0xEC && op <= 0xEF; int vp = rnd() % 32; if (vf) ns = 4; bool c5 = op == 0x2C || op == 0x2D; if (c5) ns = 5;
			for (int i = 0; i < ns; i++) {
				if ((op == 0xDB && i == 0) || (op == 0xDA && i == 1)) { e(ipr, 1); continue; } if (vf && i < 2 && rnd() % 4) { e(i ? 1 + rnd() % (rnd() % 4 ? 32 - vp : 32) : vp, 1); continue; } if (vf && i == 1) z = 1; else if (vf) z = 4;
				if (op == 0xBA || op == 0xBB) { if (rnd() % 16) { u32 v = rnd() & rnd() & 0x3FFF; if (rnd() % 4 == 0) e(v & 63, 1); else e(0x8F, 1), e(v | (rnd() % 16 ? 0 : 0xC000), 2); continue; } z = 2; }
				if (op == 0xDA && rnd() % 2) { e(rnd() & 31, 1); continue; }
				if (c5 && i != 1 && i < 4 && rnd() % 16) { if (i < 3) e(rnd() % 2 ? 0 : rnd() & 63, 1); else if (rnd() % 2) e(rnd() & 63, 1); else e(0x8F, 1), e(rnd() % 270, 2); continue; } if (c5) z = i & 1 && i > 1 ? 2 : i ? 1 : 2;
				int q = rnd() % 100; int rn = rnd() % 15; if (rnd() % 3 == 0) rn &= 3;
				if (q < 10 && i < ns - (ns > 1)) e(rnd() & 63, 1); else if (q < 45) e(0x50 | rn, 1); else if (q < 50 && !i) { e(0x8F, 1); e(rnd() % 4 ? rnd() % 4 << rnd() % 31 : rnd(), z); }
				else { if (q < 56) e(0x40 | rn, 1), rn = rnd() % 15; int md = 6 + rnd() % 10; if (rnd() % 2) md = 6 + rnd() % 3; if (rnd() % 12 == 0 && md >= 9) rn = 15; e(md << 4 | rn, 1); if (md == 9 && rn == 15) e(rnd(), 4); if (md >= 10) e(rnd() % 2 ? rnd() : rnd() % 64, md < 12 ? 1 : md < 14 ? 2 : 4); }
			}
			if (bd) e(rnd(), bd);
		}
		for (int i = 0; i < 16; i++) m.r[i] = rnd(); m.r[15] = cbase + rnd() % 4096; m.cc = rnd() & 15; mapen = rnd() % 4 != 0; mode = rnd() % 3 ? 0 : rnd() & 3; prv = rnd() % 2 ? mode : rnd() & 3; is = atoi(av[1]) & 1;
	}
	Vfx_core t; t.clk = 0; t.rst = 1; t.eval(); auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); clk++; };
	auto show = [&](const char *s) { errs++; printf("clock %ld, instruction %ld: %s; model pc %08x\n", clk, ret + slow, s, m.r[15]); };
	int ccm = 15; auto same = [&](const char *s) { for (int i = 0; i < 15; i++) if (t.regs[i] != m.r[i]) { show(s); printf("  r%d %08x want %08x\n", i, t.regs[i], m.r[i]); } if ((t.cc ^ m.cc) & ccm) { show(s); printf("  cc %x want %x\n", t.cc, m.cc); } };
	t.slow = getenv("SLOW") ? atoi(getenv("SLOW")) : 0; t.mapen = mapen; t.mode = mode; t.pmode = prv; t.is = is; t.mem_mb = 512; t.psw = !prog && rnd() % 8 == 0 ? rnd() & 15 : 0; t.irq = 0; t.irl = 0;
	std::vector<Wr> half; u32 lastq = 0; long hot = 0; bool ffl = false;            // when a request was last above the IPL; a line failed
	long irs = 0, ires = 0;                    // the interrupt request: since when, completed then
	for (int i = 0; i < 4; i++) tick(); t.rst = 0;
	int hs = 0; u32 oldr[16]; int il = 0, dl = 0, sl = 0; u32 pcs = 0; long last = 0; std::map<int, long> why, cov;
	auto L = [&](int k) { return lat >= 0 ? lat : (int)(rnd() % k); };
	struct Ret { long clk; u32 r[15]; int cc; u32 pc; }; std::deque<Ret> rets; long prev = 0, seq = 0, dmas = 0, late = 0, ffail = 0; size_t tried = 0;
	struct Ev { int k; u32 qa; u64 d; long no; }; std::deque<Ev> evq;   // on the way to the cache: 0 fill, 1 its last, 2 it failed, 3 clear
	std::vector<std::pair<u32, long>> asked; long lret = 0; std::set<u32> part, devs; bool raced = false; bool fillq = false, two = false; int gap = 0;
	// the model's stores against those that reached memory: how many match, -1 no, -2 not all here
	auto stores = [&]() -> int {
		std::vector<St> s; for (auto &x : m.w) s.push_back({xlat(x.pa, true), x.n, x.d}); size_t i = 0, k = 0;
		while (i < s.size()) {
			if (k == dq.size()) return -2;
			Wr &q = dq[k++]; St h = s[i++];
			if (q.be == 0xff && h.n != 8) {   // two pushes in one
				if (i == s.size()) return -1; St l = s[i++];
				if (h.n != 4 || l.n != 4 || l.pa != q.qa << 3 || h.pa != l.pa + 4 || q.d != (h.d << 32 | (u32)l.d)) return -1;
				continue;
			}
			u32 be = ((1u << h.n) - 1) << (h.pa & 7); u64 mk = 0; for (int b = 0; b < 8; b++) if (be >> b & 1) mk |= 0xFFull << 8 * b;
			if (q.qa != h.pa >> 3 || q.be != be || ((q.d ^ h.d << 8 * (h.pa & 7)) & mk)) return -1;
		}
		return k;
	};
	// run the model for the oldest completed instruction; the device's writes
	// become visible as late as the results allow
	auto match = [&]() -> bool {
		if (rets.size() < 2 && !t.slow_req) return false;
		Ret &e = rets.front(); u32 npc = rets.size() > 1 ? rets[1].pc : t.slow_pc;
		if (e.pc != m.r[15]) { show("wrong pc"); printf("  %08x\n", e.pc); rets.clear(); return false; }
		while (!pend.empty() && pend.front().clr && pend.front().clr + 12 < prev) see();
		got.clear();
		u32 r0[16]; memcpy(r0, m.r, sizeof r0); int c0 = m.cc, n = 0; u32 i0 = m.ipl; auto p0 = pend; bool wait = false;
		auto one = [&](int a0, int a1) -> int {
			at[0] = a0; at[1] = a1; mm.keep = true; mm.old.clear(); mlog.clear(); int k = -1; bool h0 = m.halted;
			try { m.run(); if (!m.special && !io_seen) { k = (m.cc == e.cc && m.r[15] == npc && !memcmp(m.r, e.r, sizeof e.r)) ? stores() : -1; } } catch (...) {}
			at[0] = at[1] = 0; mm.keep = false; if (k >= 0) return k;
			while (!mm.old.empty()) { mm.m[mm.old.back().first] = mm.old.back().second; mm.old.pop_back(); }
			for (u32 v : mlog) mset.erase(v); memcpy(m.r, r0, sizeof r0); m.cc = c0; m.ipl = i0; m.halted = h0; pend = p0; got.clear(); if (k == -2) wait = true; return k;
		};
		int k = one(0, 0); n = nacc;
		for (int i = n; k < 0 && i && !p0.empty(); i--) k = one(i, 0);
		for (int i = n; k < 0 && i && p0.size() > 1; i--) for (int j = i; k < 0 && j; j--) k = one(i, j);
		if (k < 0 && cb(e.pc) == 0xFB) { oldmask = true; k = one(0, 0); oldmask = false; }
		if (k < 0 && wait) return false;
		if (k < 0) {
			u32 p = m.r[15]; m.w.clear(); show("wrong result");
			try { m.run(); for (int i = 0; i < 15; i++) if (e.r[i] != m.r[i]) printf("  r%d %08x want %08x\n", i, e.r[i], m.r[i]); if (npc != m.r[15]) printf("  next pc %08x want %08x\n", npc, m.r[15]); if (e.cc != m.cc) printf("  cc %x want %x\n", e.cc, m.cc); if (m.special || io_seen) printf("  should have been handed over\n"); }
			catch (...) { printf("  completed what the model cannot\n"); }
			for (auto &s : m.w) printf("  store want %08x %d %016lx\n", s.pa, s.n, (long)s.d); for (auto &q : dq) printf("  store %08x %02x %016lx\n", q.qa << 3, q.be, (long)q.d);
			for (auto &q : p0) printf("  device wrote %08x %02x %016lx, cleared at %ld\n", q.qa << 3, q.be, (long)q.d, q.clr);
			printf("  instruction at %08x: %02x %02x %02x %02x %02x %02x %02x %02x\n", p, cb(p), cb(p + 1), cb(p + 2), cb(p + 3), cb(p + 4), cb(p + 5), cb(p + 6), cb(p + 7)); dq.clear(); rets.clear(); return false;
		}
		cov[cb(e.pc)]++;
		// memory ends as the last writer left it, whatever the order seen
		std::vector<Wr> all(dq.begin(), dq.begin() + k); dq.erase(dq.begin(), dq.begin() + k); late += got.size();
		for (auto &s : all) for (auto &d : pend) if (d.qa == s.qa && s.no > d.no) d.be &= ~s.be;
		all.insert(all.end(), got.begin(), got.end()); std::sort(all.begin(), all.end(), [](const Wr &a, const Wr &b) { return a.no < b.no; }); for (auto &s : all) put(mm, s);
		prev = e.clk; rets.pop_front(); return true;
	};
	int flush = -1;                           // clocks until the instruction cache is emptied
	bool slowst = !prog && atoi(av[1]) % 6 == 4;      // memory takes stores slowly: the queue fills
	hs = 2; sl = 600;                         // first: give it its state
	while (clk < N && errs < 4 && !m.halted) {
		t.im_ack = t.dm_done = t.dm_fail = t.tb_we = t.f_we = t.h_we = t.h_ccwe = t.slow_done = t.ic_flush = t.tb_clr = t.f_clr = 0;
		t.ic_flush = !flush; if (flush >= 0) flush--;
		t.irq = !prog && rnd() % (atoi(av[1]) % 7 == 3 ? 15 : 300) == 0; if (!prog && rnd() % (irqy ? 90 : 800) == 0) { t.irl = rnd() % 3 ? 0 : rnd() & 31; irs = clk; ires = ret; }
		if (t.irl > t.ipl || t.irq) hot = clk; if (t.retire || t.slow_done) ffl = false;
		if (!hs && t.irl > t.ipl) { if (clk - irs > 8 && ret - ires > 14) { show("interrupt not taken"); printf("  request %d, at %d\n", t.irl, t.ipl); } } else ires = ret;
	 t.s_ready = lat >= 0 ? lat < 20 || clk % 24 == 0 : slowst ? rnd() % 40 == 0 : rnd() % 3 != 0;
		if (t.im_req) { if (il-- <= 0) { t.im_ack = 1; t.im_lim = 3; t.im_bad = !prog && hsh(t.im_va) % 97 == 0; for (int i = 0; i < 4; i++) { u32 v = 0; for (int j = 3; j >= 0; j--) v = v << 8 | cb((t.im_va << 4) + 4 * i + j); t.im_d[i] = v; } il = L(12); } }
		if (t.tm_req || t.dm_req) {
			if (!fillq && dl-- <= 0) {
				dl = L(12);
				if (t.tm_req) { Pte p = pte(t.dm_va); bool ok = p.ok; if (ok && t.dm_wr && !p.m) { if (acc(p.pr, mode, true)) { pset[t.dm_va >> 9] = true; asked.push_back({t.dm_va >> 9, clk}); p.m = true; } else ok = false; } t.dm_done = 1; t.dm_fail = !ok; if (ok) { t.tb_we = 1; t.tb_vpn = t.dm_va >> 9; t.tb_pte = (u32)p.m << 25 | p.pr << 21 | p.pfn; } }
				else {
					fillq = true; int bad = !prog && rnd() % 30 == 0 ? rnd() & 3 : 4;
					// the quadword asked for, then the line's other one: from the second cache one behind
					// the other, dm_done with the last; from the memory dm_done with the first
					u32 q = t.dm_pa >> 3; bool l2 = rnd() & 1;
					if (bad < 2 || !prog && hsh(q >> 1 ^ 0xE44) % 75 == 0) { evq.push_back({2, q, 0, 0}); ffail++; }   // some places never answer
					else { evq.push_back({!l2, q, dm.q(q), 0}); evq.push_back({l2, q ^ 1, dm.q(q ^ 1), 0}); two = !l2; }
				}
			}
		} else dl = L(12);
		if (t.s_valid && t.s_ready) { dq.push_back({++seq, t.s_qa, t.s_be, t.s_d, 0}); put(dm, dq.back()); }
		if (!prog && rnd() % 24 == 0 && pend.size() < 2) {   // another device writes, mostly what was read lately
			u32 q = rq[rnd() & 63] + (rnd() % 4 == 0); if (!(q >> 26)) {
				Wr w{++seq, q, rnd() & 1 ? 255 : rnd() & 255, (u64)rnd() << 32 | rnd(), 0}; put(dm, w); dmas++; evq.push_back({3, q, 0, w.no}); if (hs) put(mm, w); else pend.push_back(w);
			}
		}
		if (gap) gap--;
		else if (!evq.empty() && (lat >= 0 || rnd() % 4)) {
			Ev e = evq.front(); evq.pop_front(); if (e.k == 1 && two) { gap = rnd() & 1 ? 3 : rnd() % 40; two = false; }
			if (e.k < 2) { t.f_we = 1; t.f_qa = e.qa; t.f_d = e.d; }
			if (e.k == 1 || e.k == 2) { t.dm_done = 1; t.dm_fail = e.k == 2; if (e.k == 2) ffl = true; fillq = false; }
			if (e.k == 3) { t.f_clr = 1; t.f_qa = e.qa; for (auto &d : pend) if (d.no == e.no) d.clr = clk; }
		}
		if (tried != dq.size() + 1000 * rets.size() || t.slow_req && !rets.empty()) { while (!rets.empty() && match()) {} tried = dq.size() + 1000 * rets.size(); }
		if (hs) slowclk++;
		if (!hs && t.slow_req && t.ipl != m.ipl) { show("IPL at hand-over"); printf("  %d want %d\n", t.ipl, m.ipl); }
		if (!hs && t.slow_req) {
			if (!rets.empty()) { show("stores missing at hand-over"); break; }
			hs = 1; slow++; last = clk; if (dbg) printf("handed over %08x op %02x\n", t.slow_pc, cb(t.slow_pc)); if (t.slow_pc != m.r[15]) { show("hand-over pc"); printf("  %08x\n", t.slow_pc); } { int o = cb(m.r[15]); if (o == 0xF2 || o == 0xF3) ccm = 1; if (o == 4) { if (t.regs[13] != m.r[13]) show("RET lost FP"); } else if (o == 0xBA) { if (t.regs[14] != m.r[14]) show("POPR lost SP"); } else if (!t.slow_fpd) same("hand-over"); ccm = 15;
				// CALLS or PUSHR stopped half way has stored below SP, which is harmless
				if (o != 0xFB && o != 0xBB && o != 0x28 && o != 0x2C && !dq.empty()) show("store of an instruction not completed");
				raced = !pend.empty(); devs.clear(); for (auto &q : pend) devs.insert(q.qa); part.clear(); for (auto &q : dq) part.insert(q.qa >> 6);
				// a MOVC stopped half way: the model runs all of it, its operands as they were
				if (t.slow_fpd) { lastq = dq.empty() ? 0 : dq.back().qa; half.assign(dq.begin(), dq.end()); half.insert(half.end(), pend.begin(), pend.end()); std::sort(half.begin(), half.end(), [](const Wr &a, const Wr &b) { return a.no < b.no; }); dq.clear(); }
				dq.insert(dq.end(), pend.begin(), pend.end()); pend.clear(); std::sort(dq.begin(), dq.end(), [](const Wr &a, const Wr &b) { return a.no < b.no; }); for (auto &q : dq) put(mm, q); dq.clear(); }
			memcpy(oldr, m.r, sizeof oldr); why[cb(m.r[15])]++;
			bool tbia = cb(m.r[15]) == 0xDA && cb(m.r[15] + 2) == 0x3A;
			if (!t.slow_fpd) half.clear();
			bool flt = false; u32 fr[15]; memcpy(fr, &t.regs[0], sizeof fr);
			if (t.slow_fpd) { stopped++; if (int o = cb(t.slow_pc); o != 0x28 && o != 0x2C) show("stopped half way, not a MOVC"); }
			try { m.run(); if (t.slow_fpd) {   // what is left, from the registers, must end where the model ends
				u32 ls = fr[0] & 0xFFFF, ld = fr[0] >> 16; bool bad = fr[3] & 7 || fr[1] + ls != m.r[1] || fr[3] + ld != m.r[3] || fr[5] != m.r[15] || t.slow_cc != m.cc || !ld || cb(t.slow_pc) == 0x28 && ls != ld || m.w.empty() || fr[3] - m.w[0].pa - 1 > 4095 || xlat(fr[3] - 8, true) >> 3 != lastq;
				for (int i = 6; i < 15; i++) bad |= fr[i] != m.r[i];
				if (cb(t.slow_pc) == 0x2C && ld > ls) for (auto &s : m.w) if (s.pa + s.n == m.r[3]) bad |= (fr[2] & 255) != (s.d >> 8 * (s.n - 1) & 255);
				if (clk - hot > 300 && !ffl && !io_seen) { show("MOVC stopped with no interrupt to take"); printf("  %08x %08x %08x at %08x %08x\n", fr[0], fr[1], fr[3], xlat(fr[1], false), xlat(fr[3], true)); }
				// what it read, a device may have written since
				for (int i = 1; i <= nacc && i <= 64; i++) if (devs.count(rq[(rqn - i) & 63])) bad = false;
				if (bad) { show("state of a MOVC stopped half way"); printf("  %08x %08x %08x %08x %08x %08x cc %x, ends %08x %08x\n", fr[0], fr[1], fr[2], fr[3], fr[4], fr[5], t.slow_cc, m.r[1], m.r[3]); } }
				 for (auto &s : m.w) for (int i = 0; i < s.n; i++) { u32 pa = xlat(s.pa + i, true); dm.wb(pa, s.d >> 8 * i); if (!(pa >> 29) && (evq.empty() || evq.back().k != 3 || evq.back().qa != pa >> 3)) evq.push_back({3, pa >> 3, 0, 0}); } }
			catch (Fault) { flt = true; m.r[15] = cbase + rnd() % 4096; m.r[rnd() % 15] = rnd() % 4 ? rnd() : rnd() | 508; }
			catch (int) { if (prog) { show("instruction not known"); break; } flt = true; m.r[15] = cbase + rnd() % 4096; { int k = rnd() % 14; m.r[k] = rnd() % 4 ? rnd() : (rnd() | 508) & ~3; if (rnd() % 4 == 0) { m.r[k] &= 0xffff8000 | rnd() % 128; if (rnd() % 2) m.r[k] = 0; if (rnd() % 2) m.r[k + 1] = 0; } } m.cc = rnd() & 15; m.ssp = rnd(); m.osp[0] = rnd(); m.osp[1] = rnd(); m.icr = rnd(); m.ipl = rnd() & 31; }
			if (flt) for (auto &q : half) put(mm, q);
			// CALLS and MOVC3 may have stored some before they stop; with a device's
			// write in between, the instruction may go elsewhere the second time
			// A CALLS whose stack is in I/O space asked for the page, then was handed
			// over before its first store; the other CPU's try faulted elsewhere
			// (another page, a reserved entry mask).
			u32 cs = (cb(t.slow_pc) == 0xFB || cb(t.slow_pc) == 0xBB) && flt ? oldr[14] : 0;
			auto frame = [&](u32 v) { return cs && v >= (cs - 72) >> 9 && v <= (cs - 1) >> 9 && pte(v << 9).pfn >> 20; };
			for (auto &a : asked) if (u32 v = a.first; !(raced && a.second > lret) && !frame(v) && !mset.count(v) && !part.count(pte(v << 9).pfn)) { show("page marked modified, nothing written"); printf("  %08x, instruction %02x at %08x\n", v << 9, cb(t.slow_pc), t.slow_pc); } asked.clear();
			hs = 2; sl = 1;
			if (prog && tbia) flush = 0;
			if (!prog && rnd() % 40 == 0) {              // new code, often another target for a call or branch
				for (int k = 0; k < 6; k++) { size_t q = rnd() % code.size(); for (int j = 0; j < 400 && k; j++) { u8 o = code[q]; if (o == 0xFB || (o >> 4) == 1) break; q = (q + 1) % code.size(); } code[(q + (k ? 1 + rnd() % 5 : 0)) % code.size()] = rnd(); }
				// or the next branch's, which the pipeline may have in hand
				if (rnd() % 2) for (u32 a = t.slow_pc + 1; a < t.slow_pc + 48; a++) if (cb(a) >> 4 == 1 && rnd() % 3 == 0) code[(a + 1 - cbase) % code.size()] = rnd();
				flush = rnd() % 2 ? 0 : rnd() % 24; sl = flush + 1;
			}
		} else if (hs == 2) { if (--sl < 0) { hs = 3; pcs = 0; } }
		else if (hs == 3) {
			if (pcs < 15) { t.h_we = 1; t.h_rd = pcs; t.h_d = m.r[pcs]; if (!pcs) { t.h_ccwe = 1; t.h_cc = m.cc; } pcs++; }
			else if (evq.empty()) { if (pcs++ > 18) { hs = 0; t.slow_done = 1; if (t.irl > m.ipl && rnd() % 4) t.irl = 0; t.slow_ipl = m.ipl; t.ssp = m.ssp; t.ksp = m.osp[0]; t.isp = m.osp[1]; t.icr = m.icr; t.slow_npc = m.r[15]; last = clk; } }
		}
		u32 pipl = t.ipl; tick();
		if (!hs && !t.slow_done && t.ipl < pipl && t.irl > t.ipl && clk - irs > 8) { show("MTPR let an interrupt in"); printf("  request %d, to %d\n", t.irl, t.ipl); }
		if (t.retire) { last = lret = clk; ret++; Ret e; e.clk = clk; memcpy(e.r, &t.regs[0], sizeof e.r); e.cc = t.cc; e.pc = t.retire_pc; rets.push_back(e); if (dbg) { printf("%ld completed %08x:", clk, e.pc); for (int i = 0; i < 12; i++) printf(" %02x", cb(e.pc + i)); printf(" | r1-3 %08x %08x %08x\n", e.r[1], e.r[2], e.r[3]); } }
		if (clk - last > (prog ? 300000 : 60000)) { show("stuck"); break; }
	}
	printf("%s core: %ld clocks, %ld completed, %ld handed over, %ld of them half way", errs ? "FAIL" : "PASS", clk, ret, slow, stopped); if (!prog) printf(", %ld writes by the device, %ld seen in flight, %ld failed fills", dmas, late, ffail);
	if (prog) { printf(", %.2f clocks each outside hand-overs\n  handed over:", (double)(clk - slowclk) / ret); for (auto &w : why) printf(" %02x:%ld", w.first, w.second); }
	if (getenv("COV")) { printf("\n  completed:"); for (auto &w : cov) printf(" %02x:%ld", w.first, w.second); }
	printf("\n"); return errs != 0;
}
