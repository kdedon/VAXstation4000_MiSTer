// tb_net.cpp - the KA49's Ethernet: registers, a driver on random descriptor
// lists, the frame ring's other side, another device's DMA. Every frame,
// status and byte of memory is compared; memory in full at the end of each
// round. Any FAIL line fails the run. +seed=N +rounds=N +v
#include "Vnet_tb.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cstring>
#include <cstdarg>
#include <deque>
#include <vector>
typedef uint8_t u8; typedef uint32_t u32; typedef uint64_t u64;
typedef std::vector<u8> Fr;
static Vnet_tb *t; static u64 cyc; static int fails, verb;
static u64 rs = 88172645463325252ull;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs >> 20; }
static u32 rn(u32 n) { return rnd() % n; }
static void fail(const char *f, ...) {
	va_list v; va_start(v, f); printf("FAIL %llu: ", (unsigned long long)cyc); vprintf(f, v); printf("\n"); va_end(v);
	if (++fails > 12) { printf("FAILED\n"); exit(1); }
}
#define CK(c, ...) do { if (!(c)) fail(__VA_ARGS__); } while (0)

// ------------------------------------------------ memory, shadow, the DMA port
static const u32 MEM = 0x100000, OTH = 0x80000;
static u8 mem[MEM], sh[MEM];
static u32 r32(u32 a) { u32 v; memcpy(&v, mem + a, 4); return v; }
static void w32(u32 a, u32 v) { memcpy(mem + a, &v, 4); memcpy(sh + a, &v, 4); }
static int slow = 6, dwait = -1, dst; static u64 ndma;
static bool o_on; static u32 o_a, o_d; static bool o_w; static u8 o_s;
// ------------------------------------------------ DDRAM and Main
static const u32 RW = 1 << 13; static u64 ddr[RW]; static const u32 BASE = 0x06080000;
static int wl, rl, rlat; static u32 wa, ra;
static bool mainup = true; static int epoch = -1; static u32 m_txrd, m_rxwr; static int mgap;
static std::deque<Fr> wire_in;                  // frames for the VAX
struct Tx { Fr f; bool opt; };
static std::deque<Tx> tx_exp; static u64 ntx, nrx, nloop, nsetup, nrst;
static void main_step() {
	if (!mainup || (ddr[0] >> 32) != 0x4D4E4554 || ddr[7] != 0x3154454E5254534Dull) return;
	if ((int)(ddr[0] & 0xFF) != epoch) {
		epoch = ddr[0] & 0xFF; m_txrd = ddr[1]; m_rxwr = ddr[4]; ddr[2] = m_txrd; ddr[3] = m_rxwr; ddr[5] = 0x80000000563412ull << 8 | 2;
		ddr[5] |= 1ull << 63; return;
	}
	if ((u32)ddr[1] != m_txrd) {
		CK((u32)ddr[1] - m_txrd <= 8, "ring: tx_wr %u, taken %u", (u32)ddr[1], m_txrd);
		u32 s = 0x200 + (m_txrd & 7) * 0x100; u32 n = ddr[s]; Fr f(n <= 1536 ? n : 0); memcpy(f.data(), &ddr[s + 1], f.size());
		while (!tx_exp.empty() && tx_exp.front().opt && tx_exp.front().f != f) tx_exp.pop_front();
		if (tx_exp.empty()) fail("ring: a frame of %u bytes nobody sent", n);
		else {
			Fr &e = tx_exp.front().f;
			if (e != f) { size_t i = 0; while (i < f.size() && i < e.size() && f[i] == e[i]) i++; fail("sent frame: %zu bytes, want %zu, differs at %zu", f.size(), e.size(), i); }
			tx_exp.pop_front(); ntx++;
		}
		ddr[2] = ++m_txrd;
	}
	if (!wire_in.empty() && m_rxwr - (u32)ddr[4] < 8 && rn(3)) {
		Fr &f = wire_in.front(); u32 s = 0xA00 + (m_rxwr & 7) * 0x100;
		for (int i = 0; i < 193; i++) ddr[s + i] = ((u64)rnd() << 32) ^ rnd();
		ddr[s] = f.size() == 1 ? (rn(2) ? 0 : 1700) : f.size(); memcpy(&ddr[s + 1], f.data(), f.size());
		ddr[3] = ++m_rxwr; wire_in.pop_front();
	}
}
static int irqd;
static void tick() {
	bool ack = false; u32 a = t->d_adr & ~3u;
	if (dst == 1) { if (!t->d_stb) dst = 0; }
	else if (t->d_stb) {
		if (dwait < 0) dwait = rn(slow) + (rn(40) == 0 ? rn(150) : 0);
		if (dwait-- == 0) { ack = true; dst = 1; dwait = -1; ndma++; }
	}
	t->d_ack = ack; t->d_err = ack && a >= MEM; t->d_rdat = t->d_err ? 0 : rnd() * 65537u;
	if (ack && a < MEM) {
		if (t->d_we) { for (int i = 0; i < 4; i++) if (t->d_sel >> i & 1) mem[a + i] = t->d_dat >> 8 * i; }
		else memcpy(&t->d_rdat, mem + a, 4);
	}
	// the other device
	if (!o_on && !t->rst && rn(30) == 0) { o_on = true; o_a = OTH + (rn(0x1000) << 2); o_w = rn(2); o_d = rnd(); o_s = 1 + rn(15); }
	t->o_stb = o_on && !t->rst; t->o_adr = o_a; t->o_we = o_w; t->o_dat = o_d; t->o_sel = o_s;
	// DDRAM
	t->nt_busy = rl > 0 || rn(4) == 0; t->nt_dout_ready = 0; t->ddr_dout = ((u64)rnd() << 32) | rnd();
	if (rl > 0) { if (rlat > 0) rlat--; else if (rn(4)) { t->nt_dout_ready = 1; t->ddr_dout = ddr[ra++ % RW]; rl--; } }
	t->clk = 0; t->eval();
	bool bw = t->nt_we && !t->nt_busy, br = t->nt_rd && !t->nt_busy; u32 na = t->nt_addr - BASE; u64 nd = t->nt_din; int bc = t->nt_burstcnt;
	if (bw && !wl) { wa = na; wl = bc; }
	if (bw) { CK(wa < RW, "DDRAM write at %x", wa); CK(t->nt_be == 0xFF, "DDRAM be"); ddr[wa++ % RW] = nd; wl--; }
	if (br) { CK(na + bc <= RW, "DDRAM read at %x", na); CK(!wl, "read in a write burst"); ra = na; rl = bc; rlat = 5 + rn(20); }
	bool oa = t->o_ack;
	if (oa && o_on) {
		if (o_w) { for (int i = 0; i < 4; i++) if (o_s >> i & 1) sh[o_a + i] = o_d >> 8 * i; }
		else { u32 v; memcpy(&v, sh + o_a, 4); CK(v == t->m_rdat, "other device read %x got %x want %x", o_a, t->m_rdat, v); }
	}
	t->clk = 1; t->eval(); cyc++;
	if (oa) o_on = false;
	if (t->bad) fail("RAM entry used too early, or request dropped: %02x", t->bad);
	if (--mgap <= 0) { main_step(); mgap = 1 + rn(400); }
}
static void run(int n) { while (n-- > 0) tick(); }
// ------------------------------------------------ registers
static u32 rc(int n) {
	t->a = n; t->we = 0; t->be = 15; tick(); t->go = 1; t->clk = 0; t->eval(); u32 v = t->rdat; tick(); t->go = 0; run(2 + rn(3)); return v;
}
static void wc(int n, u32 v, int be = 15) {
	t->a = n; t->we = 1; t->be = be; t->d = v; tick(); t->go = 1; tick(); t->go = 0; run(2 + rn(3)); t->d = rnd(); t->we = rn(2);
}
enum { VA = 1u << 30, RVT = 1u << 29, TVT = 1u << 23, IE = 1u << 30, BL = 8u << 25, ST = 0x800, SR = 0x400, ILB = 0x100, ELB = 0x200, DC = 0x80, FC = 0x40, ALLM = 4, PROM = 2, OW = 1u << 31 };
// ------------------------------------------------ frames
static u32 crcn(const u8 *p, size_t n) { u32 c = ~0u; while (n--) { c ^= *p++; for (int k = 0; k < 8; k++) c = c & 1 ? c >> 1 ^ 0xEDB88320 : c >> 1; } return c; }
static Fr fcs(Fr f) { u32 c = ~crcn(f.data(), f.size()); for (int k = 0; k < 4; k++) f.push_back(c >> 8 * k); return f; }
struct Filt { bool valid, hash, inv, prom, allm; u8 a[128]; } flt;
static bool passes(const Fr &f) {
	if (flt.prom || (flt.allm && (f[0] & 1))) return true;
	if (!flt.valid) return false;
	if (flt.hash) { if (!(f[0] & 1)) return !memcmp(&f[0], flt.a + 64, 6); u32 h = crcn(&f[0], 6) & 511; return flt.a[h >> 3] >> (h & 7) & 1; }
	bool inv = flt.inv && !flt.allm;
	for (int i = 0; i < 16; i++) if (!memcmp(&f[0], flt.a + 8 * i, 6)) return !inv;
	return inv;
}
static u8 pool[24][6];
static Fr mk(int n) {
	Fr f(n); for (auto &b : f) b = rnd();
	const u8 *d = pool[rn(24)]; u8 bc[6] = {255, 255, 255, 255, 255, 255}; if (rn(6) == 0) d = bc;
	if (flt.valid && !flt.hash && rn(3)) d = flt.a + 8 * rn(16);
	if (flt.valid && flt.hash && rn(3) == 0) d = flt.a + 64;
	for (int i = 0; i < 6 && i < n; i++) f[i] = d[i];
	if (n > 13 && rn(2)) { f[12] = rn(8); }
	return f;
}
static int flen() { switch (rn(8)) { case 0: return 14 + rn(50); case 1: return 1500 + rn(15); case 2: return 20 + rn(5); case 3: return 60 + rn(5); case 4: return 1514; default: return 20 + rn(400); } }
// ------------------------------------------------ the driver
static u32 csr6, rxr, txr; static int nr, nt, rp, tp, tl; static bool lb, elb, dc, holdrx;
static int bs, mode; static u32 tbp;
struct Seg { u32 want; bool last; Fr loop; }; static std::deque<Seg> txs;
static std::deque<Fr> rx_exp;
static const u32 RB = 0x10000, TB = 0x40000;
// a buffer: physical, or pages in any order behind a vector of PTEs. The entry
// after the last is not valid: nobody may read past the end.
static bool virt; static u32 rba[32], rpo[32]; static bool rva[32]; static u8 rperm[32][8];
static u32 rxpa(int i, u32 o) { if (!rva[i]) return rba[i] + o; o += rpo[i]; return RB + 0x1000 * i + 512 * rperm[i][o >> 9] + (o & 511); }
static void shuffle(u8 *q, int n) { for (int i = 0; i < n; i++) q[i] = i; for (int i = n - 1; i > 0; i--) std::swap(q[i], q[rn(i + 1)]); }
static u32 vec(u32 v, const u8 *q, u32 base, u32 len) {
	v += 4 * rn(4); int n = (len + 511) / 512; for (int i = 0; i < n; i++) w32(v + 4 * i, 1u << 31 | (rnd() & 0x3FF) << 21 | (base >> 9) + q[i]);
	w32(v + 4 * n, rnd() & 0x7FFFFFFF); return v;
}
static void rxd(int i) {
	u32 p = rxr + 16 * i, j = rnd() & 0x00FFFFFF; rva[i] = virt && rn(3);
	if (rva[i]) { rpo[i] = rn(3) ? rn(512) : 512 - (bs & 511) & 511; shuffle(rperm[i], 8); w32(p + 12, vec(0x5000 + 64 * i, rperm[i], RB + 0x1000 * i, rpo[i] + bs)); w32(p + 8, bs << 16 | rpo[i]); j |= VA | RVT; }
	else { rba[i] = RB + 0x1000 * i + rn(4); w32(p + 12, rba[i]); w32(p + 8, bs << 16 | rnd() & 0x81FF); }
	w32(p + 4, j); w32(p, OW);
}
static bool rxeq(int i, const Fr &f) { for (size_t k = 0; k < f.size() && k < (size_t)bs; k++) if (mem[rxpa(i, k)] != f[k]) return false; return true; }
static bool lossy; static int nlost; static u64 tlost, tdry;
static int isr_ti, isr_ri, isr_n;
static void rxwork() {
	while (!(r32(rxr + 16 * rp) & OW)) {
		if (rx_exp.empty()) { fail("frame received that must not: %08x", r32(rxr + 16 * rp)); return; }
		if (lossy) while (rx_exp.size() > 1 && (rx_exp.front().size() != (r32(rxr + 16 * rp) >> 16 & 0x7FFF) || !rxeq(rp, rx_exp.front()))) { rx_exp.pop_front(); nlost++; }
		Fr f = rx_exp.front(); rx_exp.pop_front(); size_t L = f.size(), done = 0; bool ce = crcn(f.data(), L) != 0xDEBB20E3, first = true, last;
		do {
			u32 p = rxr + 16 * rp; for (int i = 0; (r32(p) & OW) && i < 100000; i++) tick();
			size_t n = L - done < (size_t)bs ? L - done : bs; for (size_t k = 0; k < n; k++) sh[rxpa(rp, k)] = f[done + k]; done += n; last = done == L || dc;
			bool tlg = L > 1518; u32 w = L << 16 | (tlg || (last && ce)) << 15 | (lb ? 1 : elb ? 2 : 0) << 12 | (dc && done < L) << 10 | first << 9 | last << 8 | tlg << 7 | ((f[12] << 8 | f[13]) > 1500) << 5 | (last && ce) << 1;
			CK(r32(p) == w, "RDES0 %08x want %08x (%zu bytes)", r32(p), w, L); memcpy(sh + p, &w, 4);
			CK(!memcmp(mem + RB + 0x1000 * rp, sh + RB + 0x1000 * rp, 0x1000), "received data differ, %zu bytes, buffer %d", L, bs);
			if (fails) memcpy(mem + RB + 0x1000 * rp, sh + RB + 0x1000 * rp, 0x1000);
			rxd(rp); rp = (rp + 1) % nr; first = false;
		} while (!last);
		nrx++;
	}
}
static void txwork() {
	while (tl != tp && !(r32(txr + 16 * tl) & OW)) {
		u32 p = txr + 16 * tl; Seg s = txs.front(); txs.pop_front();
		CK(r32(p) == s.want, "TDES0 %08x want %08x", r32(p), s.want); memcpy(sh + p, &s.want, 4); tl = (tl + 1) % nt;
	}
}
static void isr() { u32 c = rc(5); if (!(c & 1)) return; isr_n++; isr_ti += c >> 1 & 1; isr_ri += c >> 2 & 1; wc(5, c); if (holdrx && rn(8)) return; rxwork(); txwork(); }
static void work(int n) { while (n-- > 0) { tick(); if (t->irq && rn(20) == 0) isr(); if (holdrx && rn(20000) == 0) { rxwork(); txwork(); } } }
static int txfree() { return (tl + nt - tp - 1) % nt; }
static void desc(u32 a, int n, u32 d1, u32 want, u32 po = 0) { u32 p = txr + 16 * tp; w32(p + 12, a); w32(p + 8, n << 16 | po); w32(p + 4, d1); Seg s = {want, true, Fr()}; txs.push_back(s); tp = (tp + 1) % nt; }
static void kick(int first) { w32(txr + 16 * first, OW); run(rn(8)); wc(1, ~0u); }
static u32 tbuf(int n) { if (tbp + n + 8 > TB + 0x30000) tbp = TB; u32 a = tbp + rn(4); tbp = (a + n + 3) & ~3u; return a; }
// n bytes into memory for descriptor tp: its xDES3, page offset, bits of xDES1
static u32 tput(const u8 *q, int n, u32 &d1, u32 &po) {
	if (!virt || !rn(3)) { u32 a = tbuf(n); memcpy(mem + a, q, n); memcpy(sh + a, q, n); po = rnd() & 0x81FF; return a; }
	po = rn(3) ? rn(512) : 512 - (n & 511) & 511; if (tbp + n + 1600 > TB + 0x30000) tbp = TB;
	u32 b = (tbp + 511) & ~511u; u8 z[8]; int np = (po + n + 511) / 512; shuffle(z, np); tbp = b + 512 * np;
	for (int k = 0; k < n; k++) { u32 o = po + k, a = b + 512 * z[o >> 9] + (o & 511); mem[a] = sh[a] = q[k]; }
	d1 |= VA | TVT; return vec(0x6000 + 64 * tp, z, b, po + n);
}
static void send(Fr f, u32 ac = 0) {
	int k = 1 + rn(4); if ((int)f.size() < k * 4) k = 1; while (txfree() < k) work(20);
	int first = tp; size_t at = 0;
	for (int i = 0; i < k; i++) {
		size_t n = i == k - 1 ? f.size() - at : 1 + rn((f.size() - at) / 2); u32 v = 0, po, a = tput(&f[at], n, v, po); at += n;
		bool l = i == k - 1; u32 w = l && lb ? (csr6 & FC ? 0x8d00 : 0x8c00) : 0;
		int me = tp; desc(a, n, (i == 0) << 26 | l << 25 | (l && rn(2)) << 24 | (i == 0 ? ac << 27 : 0) | v, w, po); if (i) w32(txr + 16 * me, OW);
	}
	Fr p = f; if (p.size() < 60) p.resize(60, 0);
	if (!lb && p.size() <= 1536) { Tx x = {p, false}; tx_exp.push_back(x); }
	if ((lb && !(csr6 & FC)) || elb) { Fr r = ac ? p : fcs(p); if (passes(r)) rx_exp.push_back(r); nloop++; }
	kick(first);
}
static void setup(bool hash, bool inv = false) {
	while (txfree() < 1) work(20);
	u32 a = 0x4000; Filt n = flt; n.valid = true; n.hash = hash; n.inv = inv;
	for (auto &b : n.a) b = rnd();
	if (hash) for (int i = 0; i < 64; i++) n.a[i] = rnd() & rnd(); else for (int i = 0; i < 16; i++) memcpy(n.a + 8 * i, pool[rn(24)], 6);
	if (hash) n.a[64] &= 0xFE;
	memcpy(mem + a, n.a, 128); memcpy(sh + a, n.a, 128); int first = tp; desc(a, 128, 2u << 28 | inv << 26 | hash << 25 | rn(2) << 24, 0); kick(first);
	for (int i = 0; tl != tp && i < 200000; i++) work(1); CK(tl == tp, "setup frame not done: CSR5 %08x CSR6 %08x CSR4 %08x descriptor %d of %d at %x: %08x", rc(5), rc(6), rc(4), tl, nt, txr + 16 * tl, r32(txr + 16 * tl)); flt = n; nsetup++;
}
static void drain(const char *w) {
	for (int i = 0; i < 4000000 && (tl != tp || !rx_exp.empty() || !wire_in.empty() || !tx_exp.empty() || (u32)ddr[4] != m_rxwr); i++) work(1);
	CK(tl == tp, "%s: transmit list stands", w); CK(rx_exp.empty(), "%s: %zu frames not received", w, rx_exp.size());
	CK(tx_exp.empty(), "%s: %zu frames not sent", w, tx_exp.size()); CK(wire_in.empty(), "%s: ring not taken", w); work(9000);
}
static void waitid() { int i; for (i = 0; i < 1000 && !(rc(5) & OW); i++); CK(i < 1000, "no ID after reset"); }
// lists, buffers; the chip is reset and its processes stopped
static void lists(int n_r, int n_t, int size) {
	nr = n_r; nt = n_t; bs = size; rp = tp = tl = 0; txs.clear(); rx_exp.clear(); rxr = 0x1000 + 16 * rn(16); txr = 0x2000 + 16 * rn(16);
	for (int i = 0; i < nr; i++) rxd(i); for (int i = 0; i < nt; i++) { w32(txr + 16 * i, 0); w32(txr + 16 * i + 4, 0); }
	w32(rxr + 16 * nr + 4, OW); w32(rxr + 16 * nr + 12, rxr); w32(rxr + 16 * nr, OW);
	w32(txr + 16 * nt + 4, OW); w32(txr + 16 * nt + 12, txr); w32(txr + 16 * nt, OW);
}
static void memcheck(const char *w) {
	for (int i = 0; i < 2000 && o_on; i++) tick();
	if (memcmp(mem, sh, MEM)) { u32 i = 0; while (mem[i] == sh[i]) i++; fail("%s: memory differs at %x: %02x want %02x", w, i, mem[i], sh[i]); memcpy(sh, mem, MEM); }
}
static void reset(int kind) {
	nrst++; for (auto &x : tx_exp) x.opt = true;
	if (kind == 0) wc(6, OW);
	else if (kind == 1) { t->iorst = 1; run(1 + rn(60)); t->iorst = 0; }
	else { u32 a = o_a; t->rst = 1; o_on = false; run(1 + rn(60)); t->rst = 0; dst = 0; dwait = -1; run(3); memcpy(sh + a, mem + a, 4); }
	wire_in.clear(); waitid(); flt.valid = false; flt.inv = false; CK((rc(5) & 0x03C000FF) == 0, "CSR5 %08x after reset", rc(5));
	for (int i = 0; i < 60000 && (u32)ddr[4] != m_rxwr; i++) tick(); run(9000);
	while (!tx_exp.empty() && tx_exp.front().opt) tx_exp.pop_front();
	// what was under way may have been written
	for (u32 a = 0x1000; a < 0x3000; a += 4) memcpy(sh + a, mem + a, 4);
	memcpy(sh + RB, mem + RB, 0x20000);
}
static void start(u32 m) { csr6 = IE | BL | m; lb = (m & 0x300) == ILB; elb = (m & 0x300) == ELB; dc = m & DC; flt.prom = m & PROM; flt.allm = m & ALLM; wc(6, csr6 | ST | SR); }
static void lists_to_chip() { wc(0, 0x104 | 0x1fff0003); CK(rc(0) == 0x1fff0107, "CSR0 %08x", rc(0)); CK(t->vec == 0x104, "vector %x", t->vec); wc(3, rxr); wc(4, txr); }

static void regs() {
	static const u32 mk[16] = {0xe000fffc, 0, 0, 0x3ffffffc, 0x3ffffffc, 0, 0x1e0803ce, 0x3ffffffc, 0, 0x7fc07fc0, 0, ~0u, ~0u, 0xff, 0, 0};
	reset(0);
	for (int n = 0; n < 16; n++) for (int i = 0; i < 64; i++) {
		u32 v = (i < 32 ? 1u << i : ~(1u << (i - 32))) & mk[n]; if (!mk[n]) continue;
		wc(n, v); u32 g = rc(n); CK((g & mk[n]) == v, "CSR%d %08x want %08x", n, g & mk[n], v);
	}
	wc(3, 0x11223344); wc(3, 0xAABBCCDD, 4); CK(rc(3) == 0x11BB3344, "CSR3 byte write %08x", rc(3));
	reset(0); CK((rc(6) & (IE | ST | SR | 0x300)) == 0, "CSR6 %08x after reset", rc(6));
}
// interrupts taken at once: two while the list starts up (setup frame with
// IC and the end of the list are one), then one for a frame looped back
static void intrs() {
	reset(0); lists(4, 4, 1600); lists_to_chip(); isr_ti = isr_ri = isr_n = 0;
	auto now = [&](int n) { while (n-- > 0) { tick(); if (t->irq) isr(); } };
	memset(mem + 0x4000, 0xFF, 128); memset(sh + 0x4000, 0xFF, 128); flt.valid = true; flt.hash = false; memset(flt.a, 0xFF, 128);
	desc(0x4000, 128, 2u << 28 | 1u << 24, 0); w32(txr, OW); csr6 = IE | BL; wc(6, csr6 | ST); now(3000);
	CK(isr_ti == 1 && isr_ri == 0, "setup frame: %d TI %d RI", isr_ti, isr_ri);
	wc(6, csr6); now(100); start(ILB | DC); now(2000); CK(isr_ti == 2, "start: %d TI", isr_ti);
	Fr f(80, 0x5A); memset(&f[0], 0xFF, 6); u32 a = tbuf(80); memcpy(mem + a, &f[0], 80); memcpy(sh + a, &f[0], 80); rx_exp.push_back(fcs(f));
	int first = tp; desc(a, 80, 7u << 24, 0x8c00); kick(first); now(6000);
	CK(isr_ti == 3 && isr_ri == 1 && isr_n == 4, "one frame: %d TI %d RI %d interrupts", isr_ti - 2, isr_ri, isr_n); CK(rx_exp.empty(), "frame lost");
	// two frames in the list, IC on the first: its TI, then that of the list's end
	first = tp; for (int i = 0; i < 2; i++) { rx_exp.push_back(fcs(f)); int me = tp; desc(a, 80, (i ? 6u : 7u) << 24, 0x8c00); if (i) w32(txr + 16 * me, OW); }
	kick(first); now(9000); CK(isr_ti == 5, "two frames: %d TI", isr_ti - 3); CK(rx_exp.empty(), "frame lost"); memcheck("interrupts");
}
// one buffer, the list written again for each frame, as the boot ROM does
static void bootrx() {
	reset(0); lists(1, 2, 1600); w32(rxr + 16, 0); w32(rxr + 20, 0); w32(rxr + 28, 0); w32(rxr, 0); lists_to_chip(); start(DC | PROM);
	for (int i = 0; i < 12; i++) {
		if (rn(2)) run(rn(9000)); wc(5, 0xFE); w32(rxr, OW); if (rn(2)) wire_in.push_back(mk(60 + rn(900))), rx_exp.push_back(fcs(wire_in.back())); wc(3, rxr); wc(1, 1);
		if (rx_exp.empty()) wire_in.push_back(mk(60 + rn(900))), rx_exp.push_back(fcs(wire_in.back()));
		int k; for (k = 0; k < 40000 && (r32(rxr) & OW); k++) tick(); CK(k < 40000, "one-buffer receive: frame %d not there", i); if (k == 40000) return;
		Fr f = rx_exp.front(); rx_exp.pop_front(); u32 w = f.size() << 16 | 0x300 | ((f[12] << 8 | f[13]) > 1500) << 5; CK(r32(rxr) == w, "RDES0 %08x want %08x", r32(rxr), w);
		CK(!memcmp(mem + rba[0], f.data(), f.size()), "one-buffer receive: data"); memcpy(sh + rba[0], f.data(), f.size()); memcpy(sh + rxr, &w, 4); run(400); CK((rc(5) & 0x00C00008) == 0x00800008, "list used up: CSR5 %08x", rc(5));
	}
	memcheck("one buffer");
}
// an address outside memory: only ME. 0, 1: a list, at the start; 2, 3: the
// receive list, or its last word, when a frame comes in, which is received once
// the lists are written again; 4, 5: a buffer, its frame is lost
static void memerr() {
	for (int k = 0; k < 6; k++) {
		reset(0); lists(4, 8, 1600); lists_to_chip(); Fr f = mk(100);
		if (k < 2) { wc(k ? 4 : 3, MEM + 0x100); start(DC); run(2000); }
		else {
			if (k < 4) w32(rxr, 0); if (k == 4) w32(rxr + 12, MEM + 0x100);
			start(PROM | DC); run(2000); wc(5, 0xFE);
			if (k == 3) { w32(MEM - 12, OW); w32(MEM - 8, 0); w32(MEM - 4, 1600 << 16); }
			if (k < 4) { wc(3, k == 3 ? MEM - 12 : MEM + 0x100); rx_exp.push_back(fcs(f)); }
			if (k < 5) wire_in.push_back(f); else { desc(MEM + 0x100, 100, 3u << 25, 0); kick(0); }
			for (int i = 0; i < 90000 && (!wire_in.empty() || (u32)ddr[4] != m_rxwr); i++) tick(); run(20000);
		}
		u32 c = rc(5); CK((c & 0x03C0001F) == 0x11, "case %d: CSR5 %08x after a memory error", k, c); CK(t->irq, "no interrupt after a memory error");
		wc(5, 0x10); CK(!(rc(5) & 0x10), "ME stays"); memcheck("memory error");
		wc(6, csr6); wc(5, 0xFE); rxd(0); w32(txr, 0); txs.clear(); tp = tl = 0; lists_to_chip(); start(PROM | DC);
		wire_in.push_back(mk(200)); rx_exp.push_back(fcs(wire_in.back())); send(mk(300)); drain("after a memory error"); memcheck("after a memory error");
	}
}
// back-to-back frames: with the driver in time none is lost; with the receive
// list used up every loss is in the missed frame count, and nothing else is
static void burst(u32 m, bool dry) {
	virt = rn(2);
	reset(0); lists(dry ? 4 : 30, 41, 1700); lists_to_chip(); start(DC | m); setup(false); rc(10); wc(5, 0xFE); int n = 9 + rn(4);
	for (int i = 0; i < n; i++) {
		if (m) send(mk(rn(3) ? 1514 : flen()));
		else { Fr f = mk(rn(3) ? 1514 : flen()); if (f.size() >= 20 && passes(f)) rx_exp.push_back(fcs(f)); wire_in.push_back(f); }
	}
	int all = rx_exp.size(); nlost = 0; lossy = m && dry; for (int i = 0; i < 400 && (rc(5) >> 24 & 3) != 2; i++) run(1000); run(60000); u32 c = rc(5);
	for (int i = 0; i < 200 && (c >> 22 & 3) == 1; i++) c = rc(5);	// frames in the FIFO: now and then it looks at the list again
	if (dry && all > 4) CK((c & 9) == 9 && (c >> 22 & 3) == 2, "list used up: CSR5 %08x", c);
	int miss = rc(10) & 0xFFFF; CK((rc(10) & 0xFFFF) == 0, "missed frame count not cleared by the read");
	// four are in the list; the rest may fit into the FIFO
	size_t rest = 0; for (size_t i = 4; i < rx_exp.size(); i++) rest += rx_exp[i].size();
	if (lossy) { work(200000); nlost += rx_exp.size(); rx_exp.clear(); if (rest > 2048) CK(nlost, "nothing lost in a burst of %d", all); tlost += nlost; }
	lossy = false; tdry += dry; CK(miss == nlost, "%d frames lost, %d counted", nlost, miss); drain("burst"); CK((rc(10) & 0xFFFF) == 0, "missed frames after a burst"); memcheck("burst");
}
// the receiver suspended, a frame on its way in; a poll demand, a clock later
// each time, so that the look at the list meets the frame's end
static void polls() {
	int k = slow; slow = 1; reset(0); lists(2, 4, 1600); w32(rxr, 0); lists_to_chip(); start(PROM | DC); run(2000);
	for (int i = 0; i < 280; i++) {
		w32(rxr + 16 * (1 - rp), 0); w32(rxr + 16 * rp, OW); wire_in.push_back(mk(80)); rx_exp.push_back(fcs(wire_in.back()));
		int j; for (j = 0; j < 9000 && !(rl && ra > 0xA00 && (ra & 0xFF)); j++) tick(); CK(j < 9000, "frame not read from the ring"); while (rl) tick();
		run(10 + i % 70); wc(2, 1); for (j = 0; j < 9000 && (r32(rxr + 16 * rp) & OW); j++) tick(); run(100); w32(rxr + 16 * (1 - rp), OW); rxwork(); CK(rx_exp.empty(), "frame not received after a poll");
	}
	drain("polls"); memcheck("polls"); slow = k;
}
// a reset while a frame goes to the ring: the next one goes out alone
static void rsttx() {
	for (int k = 0; k < 10; k++) {
		virt = false; reset(0); lists(4, 8, 1700); lists_to_chip(); start(DC | PROM); run(2000); int first = tp; Fr f = mk(1500); u32 a = tbuf(1500); memcpy(mem + a, &f[0], 1500); memcpy(sh + a, &f[0], 1500);
		desc(a, 1500, 3u << 25, 0); Tx x = {f, false}; tx_exp.push_back(x); kick(first);
		int i; for (i = 0; i < 90000 && !(t->d_stb && t->d_adr >= a + 1496 && t->d_adr < a + 1504); i++) tick(); CK(i < 90000, "frame not read"); run(20 + 140 * k + rn(100)); reset(1 + (k & 1));
		lists(4, 8, 1700); lists_to_chip(); start(DC | PROM); run(2000); send(mk(100)); drain("frame after a reset"); memcheck("frame after a reset"); if (fails) return;
	}
}
// IORESET while memory is slow to answer; the chip starts again before the answer comes
static void rstold() {
	for (int k = 0; k < 6; k++) {
		virt = false; reset(0); lists(2, 2, 1700); lists_to_chip(); start(DC | PROM); int i; for (i = 0; i < 2000 && !(t->d_stb && t->d_adr == rxr); i++) tick(); CK(i < 2000, "no read of the list");
		dwait = 700; run(3); t->iorst = 1; run(1 + rn(20)); t->iorst = 0; CK(t->d_stb && t->d_adr == rxr, "reference dropped by a reset");
		w32(rxr, 0); rxr = 0x3000; for (int j = 0; j < 2; j++) rxd(j); w32(rxr + 36, OW); w32(rxr + 44, rxr); w32(rxr + 32, OW); run(80); wc(0, 0x104); wc(3, rxr); wc(4, txr); start(DC | PROM); CK(dwait > 0, "answer too early for this test"); run(3000); CK((rc(5) & 0x00C00018) == 0x00400000, "CSR5 %08x after an old answer", rc(5));
		Fr f = mk(100); wire_in.push_back(f); rx_exp.push_back(fcs(f)); for (i = 0; i < 90000 && (r32(rxr) & OW); i++) tick(); run(300); rxwork(); CK(rx_exp.empty(), "frame after an old answer"); memcheck("old answer"); if (fails) return;
	}
}
// a page not valid, a PTE address of the wrong kind; the frame after is good
static void badpte() {
	for (int k = 0; k < 4; k++) {
		reset(0); virt = true; lists(4, 8, 1700); lists_to_chip(); start(PROM | DC); run(3000);
		Fr f(700 + rn(700), 0x33); for (auto &b : f) b = rnd(); f[0] &= 0xFE; int first = tp, me = tp; u32 v, po, a, d; bool sv = k == 1;
		do { v = 0; a = tput(&f[0], f.size(), v, po); } while (!v);
		d = 7u << 24 | (sv ? v & ~TVT : v); if (!sv) w32(a + 4 * rn((po + f.size() - 1) / 512 + 1), 0x7FFFFFFF); desc(a, f.size(), d, 0x8004, po); w32(txr + 16 * me, OW); wc(1, 1);
		for (int i = 0; i < 40000 && tl != tp; i++) work(1); run(10); CK((rc(5) >> 24 & 3) == 2, "transmit goes on after TN"); (void)first;
		send(mk(300));
		// receive
		int bad = rp; run(2000); drain("transmit after TN");
		reset(0); lists(4, 4, 1700); do rxd(0); while (!rva[0]); u32 q = r32(rxr + 12); if (k & 1) w32(rxr + 4, VA); else w32(q + 4, 0); lists_to_chip(); start(PROM | DC);
		bad = 0; int po0 = rpo[0]; Fr g = fcs(mk(1000)); wire_in.push_back(Fr(g.begin(), g.end() - 4)); for (int i = 0; i < 60000 && (r32(rxr) & OW); i++) tick();
		u32 w = g.size() << 16 | 0x8308 | ((g[12] << 8 | g[13]) > 1500) << 5; CK(r32(rxr) == w, "RDES0 %08x want %08x, PTE not valid", r32(rxr), w); memcpy(sh + rxr, &w, 4);
		if (!(k & 1)) for (int i = 0; i < 512 - po0; i++) sh[rxpa(0, i)] = g[i];
		run(100); wc(5, 0xFE); rxd(0); rp = 1; Fr h = mk(500); rx_exp.push_back(fcs(h)); wire_in.push_back(h); drain("receive after TN"); memcheck("TN"); (void)bad;
	}
}
// the order in which VMS starts the chip
static void vms() {
	reset(0); virt = true; lists(30, 8, 1514); CK((rc(5) >> 30 & 3) == 2, "ID"); CK((rc(10) >> 16 & 31) == 3, "revision %08x", rc(10));
	wc(0, 0x1FFF0107); CK(rc(0) == 0x1FFF0107, "CSR0"); u32 L = 0x7000; for (int i = 0; i < 8; i++) w32(L + 4 * i, 0); w32(L + 4, 0x30800000); w32(L + 8, 0xA22AA); w32(L + 12, 0x7100); w32(L, OW);
	wc(4, L); wc(6, 0x880 | BL | 0xB00); wc(14, 0xA2AA0717); CK(rc(5) & 0x10000, "DN");
	int i; for (i = 0; i < 20000 && (r32(L) & OW); i++) tick(); CK(r32(L) == 0, "diagnostic descriptor %08x", r32(L)); w32(L, 0);
	wc(6, 0); for (i = 0; i < 20000 && (rc(5) & 0x03C00000); i++); CK(i < 20000, "does not stop"); CK(!flt.valid && !t->irq, "interrupt before the start");
	wc(3, rxr); wc(4, txr); wc(7, 0x12345678 & ~3); wc(9, 0x04E20000); CK(rc(9) == 0x04E20000, "CSR9"); wc(5, ~0u);
	csr6 = IE | BL | DC; lb = elb = false; dc = true; flt.prom = flt.allm = false;
	// no setup frame yet: an address of the last table must not pass
	wc(6, csr6 | ST | SR); wire_in.push_back(Fr(100, 0xFF)); run(8000); CK(wire_in.empty() && r32(rxr) & OW, "frame passes without a setup frame");
	wc(6, csr6 | ST); for (i = 0; i < 20000 && (rc(5) & 0x00C00000); i++); setup(false);
	CK((rc(5) & 0x00C60000) == 0, "CSR5 %08x: receive runs, or mode not normal", rc(5)); wc(6, rc(6) | IE | ST | SR);
	for (i = 0; i < 40; i++) { if (rn(2)) send(mk(flen())); else { Fr f = mk(20 + rn(1495)); if (passes(f)) rx_exp.push_back(fcs(f)); wire_in.push_back(f); } if (rn(3) == 0) wc(2, 1); work(rn(3000)); }
	drain("VMS"); memcheck("VMS");
	// new filter: receive stopped, setup frame, receive again
	wc(6, csr6 | ST); for (i = 0; i < 20000 && (rc(5) & 0x00C00000); i++); CK(i < 20000, "receive does not stop"); setup(true); wc(6, csr6 | ST | SR);
	for (i = 0; i < 20; i++) { Fr f = mk(20 + rn(1495)); if (passes(f)) rx_exp.push_back(fcs(f)); wire_in.push_back(f); } drain("VMS, new filter"); memcheck("VMS, new filter"); virt = false;
}
// network off: frames leave and are gone
static void nonet() {
	virt = false;
	reset(0); lists(4, 8, 1700); lists_to_chip(); start(DC); setup(false); for (int i = 0; i < 5; i++) send(mk(flen())); tx_exp.clear();
	for (int i = 0; i < 100000 && tl != tp; i++) work(1); CK(tl == tp, "network off: transmit list stands"); run(3000); memcheck("network off");
}
static void round_(int r) {
	virt = rn(3); mode = rn(4); bool ch = rn(3) == 0; slow = rn(3) ? 6 : 30; holdrx = rn(3) == 0 && mode < 2;
	reset(rn(3)); lists(ch ? 8 : 2 + rn(9), 5 + rn(12), ch ? 200 + rn(400) : rn(4) ? 1600 + rn(400) : 300 + rn(1200)); lists_to_chip();
	u32 af = rn(4) == 0 ? PROM : rn(4) == 0 ? ALLM : 0;
	start((mode == 2 ? ILB : mode == 3 ? ELB : 0) | (ch ? 0 : DC) | af | (mode == 2 && rn(4) == 0 ? FC : 0)); setup(rn(3) == 0, rn(5) == 0);
	int ops = 20 + rn(40), stop = rn(4) == 0 ? rn(ops) : -1;
	for (int i = 0; i < ops && !fails; i++) {
		if (i == stop) { reset(1 + rn(2)); lists(4, 6, ch ? 700 : 1700); lists_to_chip(); start(csr6 & ~(ST | SR | IE | BL)); setup(false); }
		if (rn(12) == 0) { drain("before a setup frame"); setup(rn(3) == 0, rn(5) == 0); }
		if (mode < 2 && rn(3)) {
			Fr f = mk(rn(12) == 0 ? (rn(2) ? 1 : 1 + rn(19)) : rn(20) == 0 ? 1515 + rn(22) : flen());
			if (f.size() > 1 && f.size() >= 20 && passes(f)) rx_exp.push_back(fcs(f));
			if (f.size() != 2) wire_in.push_back(f);
			if (ch) { for (int k = 0; k < 400000 && !rx_exp.empty(); k++) work(1); }
		} else {
			u32 ac = mode >= 2 && rn(3) == 0; Fr f = mk(ac ? 64 + rn(1400) : flen()); if (ac && rn(2)) { f.resize(f.size() - 4); f = fcs(f); }
			send(f, ac); if (mode >= 2) for (int k = 0; k < 400000 && !rx_exp.empty(); k++) work(1);
		}
		work(rn(3) ? rn(300) : rn(6000));
	}
	if (fails) return;
	drain("round"); CK((rc(5) >> 24 & 3) == 2, "transmit not suspended: CSR5 %08x", rc(5)); CK((rc(10) & 0xFFFF) == 0, "missed frames"); memcheck("round");
	if (verb) printf("round %d mode %d chain %d: ok\n", r, mode, ch);
}
int main(int c, char **v) {
	Verilated::commandArgs(c, v); int rounds = 12;
	for (int i = 1; i < c; i++) { if (!strncmp(v[i], "+seed=", 6)) rs ^= strtoull(v[i] + 6, 0, 0) * 0x9E3779B97F4A7C15ull; if (!strncmp(v[i], "+rounds=", 8)) rounds = atoi(v[i] + 8); if (!strcmp(v[i], "+v")) verb = 1; }
	t = new Vnet_tb; for (int i = 0; i < 10; i++) rnd();
	for (u32 i = 0; i < MEM; i++) mem[i] = sh[i] = rnd(); for (auto &x : ddr) x = ((u64)rnd() << 32) | rnd();
	for (auto &p : pool) { for (auto &b : p) b = rnd(); } tbp = TB;
	t->rst_pwr = t->rst = t->iorst = 1; t->mac = 0x08002B123456ull; run(10); t->rst_pwr = 0; run(5); t->rst = t->iorst = 0; run(100);
	nonet(); CK((ddr[7]) != 0x3154454E5254534Dull, "ring declared while off"); t->iface = 1; t->mac_ok = 1; run(3000);
	CK(ddr[6] == (0x5634122B0008ull << 16 | 0x8000 | 0x1000 | 0x300 | 1), "ring configuration %llx", (unsigned long long)ddr[6]); CK(t->main_mac_ok, "Main's address not seen");
	regs(); intrs(); bootrx(); memerr(); holdrx = false; polls(); rsttx(); rstold(); badpte(); vms(); for (int i = 0; i < 6; i++) burst(i % 3 == 0 ? 0 : i % 3 == 1 ? ILB : ELB, i > 2); for (int i = 0; i < rounds && !fails; i++) round_(i);
	printf("%llu clocks, %llu frames sent, %llu received, %llu looped, %llu setup, %llu resets, %llu dry lists, %llu frames missed\n", (unsigned long long)cyc, (unsigned long long)ntx, (unsigned long long)nrx, (unsigned long long)nloop, (unsigned long long)nsetup, (unsigned long long)nrst, (unsigned long long)tdry, (unsigned long long)tlost);
	printf(fails ? "FAILED\n" : "PASS\n"); return fails != 0;
}
