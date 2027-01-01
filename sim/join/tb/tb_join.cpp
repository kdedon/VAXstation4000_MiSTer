// Driver for vax_join on the CPU bench (tb_join.sv).
//
//   Vtb_join prog.bin loadaddr startpc [maxclocks] [dump...]
//       a program, as the CPU bench runs it: same output for tests/mmu/run.py
//   Vtb_join -l prog.bin loadaddr startpc [count]
//       the program with both, then with the microcoded CPU alone, compared
//       after every instruction (PC, registers, PSL) and memory at the end
//
// Built with SYS: on the cache and the SDRAM of tb_join.sv. mem then follows
// what is written, and at the end the SDRAM must hold the same. DMA=n: the
// driver as a device, about n references of 1000 clocks, to memory no program
// uses (8 MB up; 128 KB lie on the same cache lines) and reads anywhere.
// BOX=1: the driver as the device of tb/dma.s, with or without SYS. LINES=1: DMA
// only to the odd longwords of the lines tb/dmaline.s works on.
//
// JOIN=old: the microcoded CPU alone. JOIN=rand: control also changes hands at
// random instructions (SEED). Otherwise the pipeline runs what it can.
// GAP: clocks between the quadwords of a line from the memory (SYS: more than there are), FIRST: more
// before the first (SYS); -1 random. LAT: clocks of the pipeline's memory, -1 random (default 4). MEMLAT: of the
// other side's, 0: as with a cache that always hits. NOCODE=from-to: with -l, stop
// comparing once something is stored there. RESUME=addr: go on at addr after a HALT, unless just behind it. IRQ=n (with -l): n device interrupts at
// random instructions. HALT=1 (with -l): it ends with a halt request,
// else by itself. TBDEV=n: Devices, a request about every n clocks; DEVCNT=addr: where the program
// counts the interrupts it got. TBIRQ, TBDROP, SOCHALT: tbirq, tbdrop,
// sochalt in tests/mmu/run.py. TBOFF=1: no translation buffer. DISK0, DISK1: hpsdisk.h. WATCH=addr: writes to it. DBG=1: a line for each instruction, 2: also the microcoded CPU's states,
// 3: the pipeline's registers and memory. STAT=1: clocks of hand-overs. MARK=addr:
// clocks and instructions whenever the one at addr is done.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <algorithm>
#include <deque>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <vector>
#include "hpsdisk.h"
#include "Vtb_join.h"
#include "Vtb_join___024root.h"
#include "verilated.h"
typedef uint32_t u32; typedef uint64_t u64; typedef uint8_t u8;
#ifdef SYS
// where sdram_line puts a 16-bit word in two chips of 64 MB
#define LOC(w) (((w) >> 25 & 1) << 25 | (((w) >> 9 & 3) ^ ((w) >> 16 & 3)) << 23 | ((w) >> 11 & 0x1FFF) << 10 | ((w) >> 24 & 1) << 9 | ((w) & 511))
#define IN(x) t.rootp->tb_join__DOT__m__DOT__##x
#else
#define IN(x) t.rootp->tb_join__DOT__##x
#endif
#define CPU(x) IN(j__DOT__cpu__DOT__##x)
#define MM(x) IN(mmu__DOT__##x)
#define FX(x) IN(j__DOT__fast__DOT__##x)
static int envi(const char *n, int d) { const char *s = getenv(n); return s ? strtol(s, 0, 0) : d; }
#ifdef SYS
static const int RGAP = 0;
#else
static const int RGAP = 3;
#endif
static const u32 MB = envi("MEM", 32), WORDS = MB << 18, BB = envi("BOXAT", 0);   // memory; the box's buffers are this much higher
enum { OLD, FAST, RANDOM };
struct Inst { u32 pc, psl, r[15]; };
struct Wrt { u32 idx, a, d; };

struct Machine {
	Vtb_join t; HpsDisk hps; std::vector<u32> mem; u64 cyc = 0; int how; u32 rs;
	int lat = envi("LAT", 4), memlat = envi("MEMLAT", 2), rgap = envi("GAP", RGAP), rfirst = envi("FIRST", 0);
	struct Ev { int k; u32 qa; u64 d; }; std::deque<Ev> evq; bool fillq = false, two = false; int gap = 0; int il = 0, dl = 0;
	bool odd = false; int ocnt = 0; bool ackq = false;
	std::vector<Wrt> *log = nullptr; u32 nc0 = 0, nc1 = 0; bool code = false; u32 idx = 0;    // idx: instructions begun or completed so far
	u32 watch = getenv("WATCH") ? strtoul(getenv("WATCH"), 0, 16) : ~0u; int left = 0;                                    // instructions until control changes hands
	bool retired = false, decoded = false, force = false; int st_d = -1; long nfast = 0, nold = 0, nho = 0;
	bool empty = false;                              // the interrupt begun found no request left: not one of entries
	int entries = 0, busy = 0;                       // exceptions and interrupts begun since the last instruction, clocks in this one
	// clocks of hand-overs: last completion, stop, request, decode, give back, completion
	u64 th[5]; int hs = 0; double sum[5] = {}; long nsum = 0, nfwd = 0; u64 tlast = 0; std::map<int, long> why; double rsum = 0;
	long nx[2][2] = {}, redo = 0, nfl = 0, nrei = 0, mold = 0, mfast = 0;   // translations for loads and stores, for lines; done, failed
	// PTEs marked modified for the pipeline, and those of them whose instruction
	// was then handed over: if it faults or is interrupted, M may stay set
	u32 mnew = 0; std::set<u32> mset;
	std::vector<Wrt> recent; bool ran = false;       // the pipeline's stores since it got control
	u64 nwr = 0;                                     // stores that counted
	std::set<u32> poked;                             // set in mem alone, not written by the machine
	int dma = envi("DMA", 0); bool lines = envi("LINES", 0); bool aq = false, dq = false, quiet = true; std::vector<u32> held; u32 dv0 = 0, ds = 1; long nd = 0, derr = 0;
	explicit Machine(int h, u32 seed) : mem(WORDS, 0), how(h), rs(seed * 2654435761u | 1) {
#ifdef SYS
		t.mrst = 1; t.fl_all = 0; t.dv_en = dma || bell || envi("BOX", 0); t.dv_stb = 0; memlat = 1;
#endif
		t.clk = 0; t.clk100 = 0; t.rst = 1; t.en = how != OLD; t.fm_en = memlat == 0;
		hps.init(HpsPorts{{&t.sd_lba0, &t.sd_lba1}, &t.sd_rd, &t.sd_wr, &t.sd_ack, &t.sd_buff_addr, &t.sd_buff_dout,
		                  &t.sd_buff_wr, {&t.sd_buff_din0, &t.sd_buff_din1}, &t.img_mounted, &t.img_readonly, &t.img_size});
		t.mem_mb = MB; t.tb_off = getenv("TBOFF") ? 1 : 0; t.slow = getenv("SLOW") ? atoi(getenv("SLOW")) : 0; t.rgap = rgap; t.rfirst = rfirst; t.rom_halt = 0; t.tb_ipl = 0; t.tb_vec = 0; t.halt_req = 0;
		t.eval();
		auto rst = [&] { t.rst = 1; for (int i = 0; i < 40; i++) tick();
#ifdef SYS
			t.mrst = 0; while (!t.mready || odd) tick();
#endif
			 t.rst = 0; for (int i = 0; i < 20; i++) tick();
#ifdef SYS
			for (int i = 0; i < 8300; i++) tick();
#endif
		};
		rst(); for (int u = 0; u < 2; u++) for (int k = 0; k < 3; k++) { hps.mount_step(u, k); tick(); tick(); } rst();
	}
	u32 rnd() { rs ^= rs << 13; rs ^= rs >> 17; rs ^= rs << 5; return rs; }
	void load(const std::vector<u8> &d, u32 a) { for (u8 b : d) { u32 &w = mem[a >> 2 & (WORDS - 1)]; int s = 8 * (a++ & 3); w = (w & ~(0xFFu << s)) | (u32)b << s; } sync(); }
	// what the box's device does next: writes in random order, the number last,
	// then it waits for the answer
	struct Dv { u32 a, d; int s; }; bool box = false; std::vector<Dv> bq; u32 bseq = 0; bool bnum = false, bask = false; u32 bs = envi("SEED", 1) * 2654435761u | 1;
	u32 br() { bs ^= bs << 13; bs ^= bs >> 17; bs ^= bs << 5; return bs; }
	bool boxnext(Dv &o, bool &we) {
		if (bask || !bseq) {
			if (bseq) { o = {BB + 0x40004, 0, 15}; we = false; return true; }
			bnum = false; bseq = 1; fillbox();
		}
		we = true; if (bq.empty()) { o = {BB + 0x40000, bseq, 15}; bask = true; return true; }
		u32 i = br() % bq.size(); o = bq[i]; bq.erase(bq.begin() + i); return true;
	}
	void fillbox() {
		for (u32 i = 0; i < 16; i++) { u32 v = bseq << 16 | i; if (br() % 2) bq.push_back({BB + 0x40040 + 4 * i, v, 15}); else { bq.push_back({BB + 0x40040 + 4 * i, v, 3}); bq.push_back({BB + 0x40040 + 4 * i, v, 12}); } }
		bq.push_back({BB + 0x40080, bseq & 255 | 0xAA00, 1}); bq.push_back({BB + 0x40088, (bseq & 255) << 16 | 0xBB000000, 4}); bq.push_back({BB + 0x42004, bseq, 15});
	}
	void answer(u32 v) { if (bask && v == bseq) { bask = false; bseq++; fillbox(); } }
#ifdef SYS
	void sync() { auto &c = t.rootp->tb_join__DOT__chip__DOT__mem; for (u32 i = 0; i < WORDS; i++) c[LOC(2 * i)] = mem[i], c[LOC(2 * i + 1)] = mem[i] >> 16; }
	// everything back to the SDRAM; is it what was written?
	int check() {
		quiet = true; while (t.dv_stb || odd) tick();   // no DMA while the cache is written back
		// nor a CPU that runs: its next store would wait for the end and be in the cache alone.
		// One that is stuck does not halt
		t.halt_req = 1; u64 c0 = cyc; while ((CPU(state) != 0 || odd) && cyc - c0 < 400000) tick();
		auto rest = [&] { u64 c1 = cyc; while (!t.still || odd) { tick(); if (cyc - c1 > 100000) { printf("FAIL stores do not end\n"); return false; } } return true; };
		if (!rest()) return 1; u64 n = nwr; for (int i = 0; i < 20; i++) tick(); diff.clear(); l1(1);
		t.fl_all = 1; while (!t.fl_ack || odd) tick(); t.fl_all = 0; do tick(); while (t.fl_ack || odd); if (!rest()) return 1;
		if (n != nwr) { printf("FAIL stores while the cache is written back\n"); return 1; }
		auto &c = t.rootp->tb_join__DOT__chip__DOT__mem; int e = 0;
		for (u32 i = 0; i < WORDS && e < 5; i++) if (poked.count(i)) continue; else if (u32 v = c[LOC(2 * i)] | (u32)c[LOC(2 * i + 1)] << 16; v != mem[i]) { e++; printf("FAIL SDRAM %08x: %08x want %08x\n", 4 * i, v, mem[i]); }
		if (derr) printf("FAIL %ld DMA reads got wrong data\n", derr); return e + derr + inv;
	}
	// BELL: the device reads what the program stored before it wrote NICR (1) or a flag in memory (2)
	int bell = envi("BELL", 0); bool blq = false; u32 bln = 0; std::deque<Dv> blr; long nbell = 0;
	bool belldev() {
		bool go = bell == 1 && t.bell && !blq; if (go) bln = t.bell_d;
		if (bell == 2 && t.dv_stb && t.d_end && t.dv_adr == 0x40004) { t.dv_stb = 0; if (t.d_rdat == bln + 1) { go = true; bln++; } else { blq = false; return true; } }
		if (go) { u32 b = 0x103000 + (bln & 7) * 65536; for (int i = 19; i >= 0; i--) blr.push_back({b + 0x840 + 64 * i, (bln & 255) << 16, 0}); for (int i = 15; i >= 0; i--) blr.push_back({b + 4 * i, bln << 16 | i, 0}); blr.push_back({0x40000, bln, 15}); }
		blq = t.bell;
		if (t.dv_stb) { if (t.d_end) { Dv o = blr.front(); blr.pop_front(); t.dv_stb = 0; nbell += o.s != 0; if (!o.s && t.d_rdat != o.d) { if (derr++ < 5) printf("FAIL block %u: the device read %08x at %08x, want %08x\n", bln, t.d_rdat, o.a, o.d); } } }
		else if (bell == 2 && !quiet && !t.d_end && blr.empty()) { t.dv_stb = 1; t.dv_we = 0; t.dv_adr = 0x40004; t.dv_sel = 15; }
		else if (!t.d_end && blr.size()) { Dv o = blr.front(); t.dv_stb = 1; t.dv_we = o.s != 0; t.dv_adr = o.a; t.dv_dat = o.d; t.dv_sel = 15; }
		return true;
	}
	void device() {
		if (odd || bell && belldev()) return; if (t.dv_stb) { if (t.d_end) { if (!t.dv_we && box && t.dv_adr == BB + 0x40004) answer(t.d_rdat); if (!t.dv_we && t.d_rdat != dv0 && std::find(held.begin(), held.end(), t.d_rdat) == held.end()) derr++; t.dv_stb = 0; nd++; } return; }
		auto r = [&] { ds ^= ds << 13; ds ^= ds >> 17; ds ^= ds << 5; return ds; }; if (t.d_end || quiet) return; held.clear(); if (box && r() % 12 == 0) { Dv o; bool we; boxnext(o, we); t.dv_stb = 1; t.dv_we = we; t.dv_adr = o.a; t.dv_dat = o.d; t.dv_sel = o.s; dv0 = mem[o.a >> 2]; return; }
		if (r() % 500 >= (u32)dma) return;
		if (lines) { t.dv_stb = 1; t.dv_we = r() % 4 != 0; u32 v = r() >> 8; t.dv_adr = 0x800004 + (v & 3) * 0x10000 + (v >> 2 & 7) * 32 + (v >> 5 & 3) * 8; t.dv_dat = r(); t.dv_sel = r() % 4 ? 15 : r() % 16; dv0 = mem[t.dv_adr >> 2]; return; }
		t.dv_stb = 1; t.dv_we = r() % 2; t.dv_adr = (t.dv_we || r() % 2 ? 0x800000 + r() % 0x40000 : r() % 0x130000) & ~3u; t.dv_dat = r(); t.dv_sel = r() % 4 ? 15 : r() % 16; dv0 = mem[t.dv_adr >> 2];
	}
#else
	void sync() {}
	int check() { return inv; }
#endif
	void start(u32 pc) {
		quiet = false;                           // no DMA before: the resets empty the cache, load() goes past it
		if (odd) tick();
		for (int i = 0; i < 15; i++) CPU(general_reg)[i] = CPU(greg_o)[i] = CPU(greg_e)[i] = CPU(greg_f)[i] = 0;
		CPU(curpc) = pc; CPU(q_v0) = 0; CPU(resopflt) = 0; CPU(manhalt) = 0; CPU(state) = 1; left = 1 + rnd() % 6;
		t.rom_halt = getenv("SOCHALT") != 0; t.eval();   // not before: out of reset it would go to the ROM by itself
	}
	void wr(u32 a, u32 d, int sel, bool other) {
		nwr++;
		u32 &w = mem[a >> 2 & (WORDS - 1)]; for (int i = 0; i < 4; i++) if (sel >> i & 1) w = (w & ~(0xFFu << 8 * i)) | (d & 0xFFu << 8 * i);
#ifdef SYS
		if (t.dv_stb && !((a ^ t.dv_adr) >> 2)) held.push_back(w);     // a read may get any value its longword had meanwhile
#endif
		if (sel == 15 && !poked.empty()) poked.erase(a >> 2 & (WORDS - 1));
		if ((a ^ watch) < 4) printf("%llu wrote %08x: %08x %x by %s, instruction %u at %08x\n", (unsigned long long)cyc, a, d, sel, other ? "microcode" : "the pipeline", nfast + nold, CPU(oldpc));
		code |= a >= nc0 && a < nc1; if (!other) recent.push_back({idx, a & ~3u, w}); if (log) log->push_back({idx, a & ~3u, w}); if (other) evq.push_back({3, a >> 3, 0});
	}
	u32 rd(u32 pa) { return mem[pa >> 2 & (WORDS - 1)]; }
	// physical address, by the page tables as they are in memory
	u32 v2p(u32 a) {
		auto s0 = [&](u32 v) { return (rd(MM(sbr) + (v >> 9 & 0x1FFFFF) * 4) & 0x1FFFFF) << 9 | v & 511; }; if (!MM(mapen)) return a & 0x3FFFFFFF;
		return a >> 31 ? s0(a) : (rd(s0((a >> 30 ? MM(p1br) : MM(p0br)) + (a >> 9 & 0x1FFFFF) * 4)) & 0x1FFFFF) << 9 | a & 511;
	}
	u8 byte(u32 va) { u32 p = v2p(va); return rd(p) >> 8 * (p & 3); }
	bool ram(u32 pa) { return pa >> 2 < WORDS; }
	int L(int k) { return lat >= 0 ? lat : (int)(rnd() % k); }
	int G(int k) { return k >= 0 ? k : (int)(rnd() % 40); }
#ifndef SYS
	void fastmem() {                                 // before an edge of clk100
		t.im_ack = t.im_bad = t.dm_done = t.dm_fail = t.f_we = t.f_clr = 0; t.s_ready = lat >= 0 || rnd() % 3;
		if (t.im_req) {
			if (il-- <= 0) { u32 a = t.im_pa << 4; t.im_ack = 1; t.im_bad = !ram(a); if (ram(a)) for (int i = 0; i < 4; i++) t.im_d[i] = mem[(a >> 2) + i]; il = L(12); }
		} else il = L(12);
		if (t.dm_req) {
			if (!fillq && dl-- <= 0) { dl = L(12); fillq = true; if (!ram(t.dm_pa)) evq.push_back({2, 0, 0}); else { bool l2 = rnd() & 1; for (int i = 0; i < 2; i++) { u32 q = t.dm_pa >> 3 ^ i; evq.push_back({i == l2, q, (u64)mem[2 * q + 1] << 32 | mem[2 * q]}); } two = !l2; } }
		} else dl = L(12);
		if (t.s_valid && t.s_ready) { u32 a = t.s_qa << 3; if (!ram(a)) { printf("store past the memory %08x\n", a); exit(1); } if (t.s_be & 15) wr(a, (u32)t.s_d, t.s_be & 15, false); if (t.s_be >> 4) wr(a + 4, t.s_d >> 32, t.s_be >> 4, false); }
		if (gap) gap--;                             // dm_done comes with the first quadword if it is from the memory
		else if (!evq.empty() && (lat >= 0 || rnd() % 4)) {
			Ev e = evq.front(); evq.pop_front(); t.f_qa = e.qa; if (e.k == 1 && two) { gap = G(rgap); two = false; }
			if (e.k < 2) { t.f_we = 1; t.f_d = e.d; } if (e.k == 1 || e.k == 2) { t.dm_done = 1; t.dm_fail = e.k == 2; fillq = false; } if (e.k == 3) t.f_clr = 1;
		}
	}
#endif
	// one clock of clk100; the first of two also rises clk
	void tick() {
		retired = decoded = false; int sst0 = FX(sst); bool req0 = IN(j__DOT__q_req);
#ifdef SYS
		if (!odd) hps.step(cyc / 2); if (dma || box || bell) device(); t.eval(); // a store counts from here
		if (t.s_acc) { u32 a = t.s_qa << 3; if (!ram(a)) { printf("store past the memory %08x\n", a); exit(1); } if (t.s_be & 15) wr(a, (u32)t.s_d, t.s_be & 15, false); if (t.s_be >> 4) wr(a + 4, t.s_d >> 32, t.s_be >> 4, false); }
		if (!odd) {
			if (t.o_end && !aq && t.o_we && ram(t.o_adr)) { wr(t.o_adr, t.o_dat, t.o_sel, true); if (MM(xact)) mnew = t.o_adr & ~3u; }
			if (t.d_end && !dq && t.d_we && ram(t.d_adr)) wr(t.d_adr, t.d_dat, t.d_sel, true);
			aq = t.o_end; dq = t.d_end;
		}
#else
		fastmem();
		bool na = ackq; u32 nd = t.m_rdq;
		if (!odd) {
			hps.step(cyc / 2); if (box && br() % 12 == 0) { Dv o; bool we; boxnext(o, we); if (we) wr(o.a, o.d, o.s, true); else answer(mem[o.a >> 2]); }
			if (!t.m_stb) { na = false; ocnt = 0; }
			else if (!ackq && ++ocnt >= std::max(memlat, 1)) { na = true; if (t.m_we) wr(t.m_adr, t.m_wdat, t.m_sel, true); else nd = mem[t.m_adr >> 2 & (WORDS - 1)]; }
			if (t.fm_we) wr(t.fm_adr, t.fm_wd, t.fm_sel, true);
		}
#endif
		t.clk100 = 1; t.clk = !odd; t.eval(); t.clk100 = 0; t.eval(); cyc++;
#ifndef SYS
		if (!odd && na && !ackq && t.m_we && MM(xact)) mnew = t.m_adr;
#endif
		if (t.retire) mnew = 0;
#ifndef SYS
		if (!odd) { ackq = na; t.m_ackq = na; t.m_rdq = nd; t.fm_rd = mem[t.fm_adr >> 2 & (WORDS - 1)]; t.eval(); }
#endif
		bool was = odd; odd = !odd; if (!quiet) invariants();
		if (t.retire) { retired = true; nfast++; mfast += MM(mapen); entries = 0; if (hs == 4) { hs = 0; tlast = 0; for (int i = 0; i < 4; i++) sum[i] += th[i + 1] - th[i]; sum[4] += cyc - th[4]; nsum++; } tlast = cyc; change(); }
		if (IN(j__DOT__ic_flush)) nfl++; if (!was && IN(j__DOT__j_rei)) nrei++;
		if (!was) {
			if (MM(x_ack)) nx[MM(x_ackif)][MM(x_fail)]++; if (MM(xact) && MM(x_old) && MM(state) == 14) redo++;
			int st = CPU(state); if (st == 10 && st_d != 10) { decoded = true; if (mnew) mset.insert(mnew); mnew = 0; nold++; mold += MM(mapen); if (hs == 2) { th[3] = cyc; hs = 3; why[CPU(cur_inst)]++; } change(); }
			if (st == 35 && st_d != 35) { nfwd++; recent.clear(); ran = true; if (hs == 3) { th[4] = cyc; hs = 4; } else hs = 0; }
			st_d = st; if (decoded) entries = 0; busy = CPU(doing_intr) ? busy + 1 : 0; if (st == 19 && CPU(doing_intr)) { entries += !empty; empty = false; busy = 0; }
		}
		if (sst0 == 0 && FX(sst) == 1) { nho++; hs = 0; if (tlast) { th[0] = tlast; th[1] = cyc; hs = 1; } }
		if (!req0 && IN(j__DOT__q_req) && hs == 1) { th[2] = cyc; hs = 2; }
		if (how != OLD && force) t.en = 0;
	}
	// Invariants, checked in every run. The first level cache holds what is in memory: not
	// while a store or a fill is on its way, so only what differs three times is wrong,
	// or anything at the end. PTE<M> set changes nothing else in the entry.
#define L1B(g) IN(j__DOT__fast__DOT__load__DOT__g_b__BRA__##g##__KET____DOT__m)
	std::map<u32, int> diff; long nl1 = 0; int inv = 0; bool lost = false;
	void l1(int lim) {
		std::map<u32, int> now; nl1++;
		for (u32 i = 0; i < 4096; i++) {
			u32 g = IN(j__DOT__fast__DOT__load__DOT__tg)[i], a = (g & 0x7FFF) << 15 | i << 3; if (!(g >> 15) || !ram(a)) continue;
			u8 b[8] = {L1B(0)[i], L1B(1)[i], L1B(2)[i], L1B(3)[i], L1B(4)[i], L1B(5)[i], L1B(6)[i], L1B(7)[i]}; u32 h[2]; memcpy(h, b, 8);
			for (int k = 0; k < 2; k++) if (u32 x = a + 4 * k; h[k] != mem[x >> 2] && !poked.count(x >> 2)) {
				int c = diff.count(x) ? diff[x] + 1 : 1; now[x] = c;
				if (c == lim && inv++ < 5) printf("FAIL first level cache %08x: %08x, memory %08x, near %08x\n", x, h[k], mem[x >> 2], CPU(curpc));
			}
		}
		diff.swap(now);
	}
	void invariants() {
		if (MM(state) == 5 && MM(bwe) && ram(MM(badr))) {
			u32 w = mem[MM(badr) >> 2]; if ((w ^ MM(bwdat)) & ~0x04000000u && !lost && inv++ < 5) printf("FAIL entry at %08x for %08x: written %08x, is %08x\n", MM(badr), MM(va), MM(bwdat), w); lost = (w ^ MM(bwdat)) & ~0x04000000u;
		} else lost = false;
		if (cyc % 4096 == 0) l1(3);
	}
	void change() { if (how == RANDOM && --left <= 0) { t.en = !t.en; left = 1 + (rnd() % 4 ? rnd() % 5 : rnd() % 40); } }
	void stat() {
		static const char *n[] = {"last completion to stop", "stop to request", "request to decode", "decode to give back", "give back to completion"};
		printf("%ld instructions in the pipeline, %ld in microcode, %ld hand-overs\nwith mapping: %ld and %ld; translations: data %ld, %ld fail, lines %ld, %ld fail, %ld begun during an IPR write; %ld REI, instruction cache emptied %ld times\n", nfast, nold, nho, mfast, mold, nx[0][0], nx[0][1], nx[1][0], nx[1][1], redo, nrei, nfl); if (!nsum) return; double s = 0;
		for (int i = 0; i < 5; i++) { printf("  %-26s %6.1f\n", n[i], sum[i] / nsum); s += sum[i] / nsum; } printf("  %-26s %6.1f clocks of 100 MHz, %ld measured\n ", "in all", s, nsum);
		for (auto &w : why) printf(" %02x:%ld", w.first, w.second); printf("\n");
	}
};
// Devices that take requests back, as on the KA49: each names its level, and has a
// vector for the level the CPU takes only while it still asks. An NVAX that
// gets none goes on with what it was doing; the others keep the vector. The last is an
// NVAX's timer: it never takes one back, and level 16 always has its vector.
struct Devices {
	static constexpr int N = 5; const int lvl[N] = {0x14, 0x15, 0x15, 0x17, 0x16}; const u32 vec[N] = {0x200, 0x204, 0x208, 0x20C, 0xC0};
	int mean = envi("TBDEV", 0); u32 cnt = getenv("DEVCNT") ? strtoul(getenv("DEVCNT"), 0, 16) : ~0u, s = envi("SEED", 1) * 2654435761u | 1;
	int left[N] = {}, wait = 100; long taken = 0, none = 0, gone = 0, bad = 0;     // left: clocks until it is taken back
	u32 r(u32 n) { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return s % n; }
	void step(Vtb_join &t) {                         // after an edge of clk
		if (t.tb_iack) {
			int k = -1; for (int i = 0; i < N; i++) if (lvl[i] == t.tb_lvl && vec[i] == t.tb_avec) k = i;
			if (k >= 0) { taken++; left[k] = 0; } else if (!t.tb_avec) none++; else if (bad++ < 5) printf("FAIL level %x acknowledged with vector %x\n", t.tb_lvl, t.tb_avec);
		}
		for (int i = 0; i < N; i++) if (left[i] && !--left[i]) { gone++; if (!r(3)) wait = 0; }
		if (--wait <= 0) { int i = r(t.nvax ? N : N - 1); if (!left[i]) left[i] = i < 4 && r(4) ? 1 + r(120) : 1 << 30; wait = 1 + r(r(3) ? 2 * mean : 60); }
		t.tb_ipl = 0; for (int i = 0; i < N; i++) if (left[i] && lvl[i] > t.tb_ipl) t.tb_ipl = lvl[i];
		u32 v = 0; for (int i = N - 1; i >= 0; i--) if ((left[i] || i == 4) && lvl[i] == t.tb_lvl) v = vec[i];
		if (v || t.nvax) t.tb_vec = v;
	}
	void end(Machine &m) {
		if (cnt != ~0u && m.rd(cnt) != taken) printf("FAIL %ld interrupts taken, %u handled\n", taken, m.rd(cnt));
		if (m.t.nvax && !none) printf("FAIL no request went while the CPU took it\n");
		printf("DEVICES %ld interrupts, %ld requests taken back, %ld of them too late for the CPU\n", taken, gone, none);
	}
};
static std::vector<u8> file(const char *n) { FILE *f = fopen(n, "rb"); if (!f) { perror(n); exit(2); } std::vector<u8> d; int c; while ((c = fgetc(f)) != EOF) d.push_back(c); fclose(f); return d; }

static int program(int ac, char **av, int how) {
	auto mp = std::make_unique<Machine>(how, envi("SEED", 1)); Machine &m = *mp; auto &t = m.t;
	m.load(file(av[1]), strtoul(av[2], 0, 16)); m.start(strtoul(av[3], 0, 16)); m.box = envi("BOX", 0);
	u64 maxc = 2 * (ac > 4 ? strtoull(av[4], 0, 0) : 2000000ULL), t0 = m.cyc; bool soch = getenv("SOCHALT") != 0, dbg = getenv("DBG") != 0, sdbg = dbg && atoi(getenv("DBG")) == 2, fdbg = dbg && atoi(getenv("DBG")) == 3, stopped = false;
	unsigned long long c = 0, per = 0, step = 0, n = 0; unsigned ipl = 0, vec = 0; bool on = getenv("TBIRQ") && sscanf(getenv("TBIRQ"), "%llx:%x:%x:%llx:%llx", &c, &ipl, &vec, &per, &step) >= 3; t.tb_vec = vec;
	u32 mark = getenv("MARK") ? strtoul(getenv("MARK"), 0, 16) : ~0u; u64 cm = 0; long km = 0;
	u64 raised = 0, longest = 0; u32 longpc = 0;
	// FPDIRQ=LO:HI: user mode's strings are interrupted 30 to 129 clocks after they start, and again
	// LO to HI clocks after each start with PSL<FPD>, in turn for each opcode; FPDOUT: a file for the counts: those stopped again without a step, the longest wait
	int flo = 0, fhi = -1, fop = 0, fdel = 0, same = 0; bool finside = false, fstop = false; u64 fat = 0, fraise = 0; std::vector<u32> fpd;
	std::map<int, long> nres, nflt; long nfirst = 0; std::map<int, std::map<int, long>> none; std::map<int, u64> fwait; if (getenv("FPDIRQ")) sscanf(getenv("FPDIRQ"), "%d:%d", &flo, &fhi);
	Devices dev; u64 drop = envi("TBDROP", 0); u32 fr[15] = {}; while (m.cyc - t0 < maxc && !stopped) {
		if (on && !m.odd && (m.cyc - t0) / 2 >= c) t.tb_ipl = 0x10 | ipl;
		if (fat && m.cyc >= fat) { t.tb_ipl = 0x10 | ipl; fat = 0; }
		bool e = !m.odd; m.tick();
		if (fhi >= 0) {
			if (fraise && !fat && t.tb_iack) { if (finside && (CPU(psl) >> 27 & 1)) { fstop = true; u64 w = m.cyc - fraise; if (w > fwait[fop]) fwait[fop] = w; } else if (finside) nflt[fop]++; fraise = 0; finside = false; }
			if (m.retired) finside = false;
			if (m.decoded) {
				if (finside && !fstop) nflt[fop]++;
				finside = CPU(oldpsl) >> 27 & 1; int op = CPU(cur_inst) & 255;
				if (!finside && (CPU(oldpsl) >> 24 & 3) == 3 && (op == 0x0b || op >= 0x28 && op <= 0x2f || op >= 0x39 && op <= 0x3b)) fat = m.cyc + 2 * (30 + nfirst++ % 100);
				if (finside) {
					std::vector<u32> now = {CPU(oldpc)}; for (int i = 0; i < 6; i++) now.push_back(CPU(general_reg)[i]);
					if (fstop && now == fpd) { none[fop][fdel]++; if (++same >= 200) { puts("NO PROGRESS"); break; } } else same = 0;
					fpd = now; fop = op; fdel = flo + nres[fop]++ % (fhi - flo + 1); fat = fraise = m.cyc + 2 * fdel + 1; fstop = false;
				}
			}
		}
		if (mark != ~0u && (m.retired && t.retire_pc == mark || m.decoded && CPU(oldpc) == mark)) { printf("MARK %llu clocks %ld instructions, %ld hand-overs", (unsigned long long)(m.cyc - t0), m.nfast + m.nold, m.nho); if (km) printf("; since the last %.2f clocks each", double(m.cyc - cm) / (m.nfast + m.nold - km)); puts(""); cm = m.cyc; km = m.nfast + m.nold; }
		if (dbg && m.retired) printf("%llu F %08X | r0-5 %08x %08x %08x %08x %08x %08x sp %08x cc %x\n", (unsigned long long)m.cyc, t.retire_pc, t.regs[0], t.regs[1], t.regs[2], t.regs[3], t.regs[4], t.regs[5], t.regs[14], t.cc);
		if (dbg && m.decoded) printf("%llu O %08X op %02x psl %08x r0-3 %08x %08x %08x %08x sp %08x\n", (unsigned long long)m.cyc, CPU(oldpc), CPU(cur_inst), CPU(oldpsl), CPU(general_reg)[0], CPU(general_reg)[1], CPU(general_reg)[2], CPU(general_reg)[3], CPU(general_reg)[14]);
		if (fdbg) {
			for (int i = 0; i < 15; i++) if (t.regs[i] != fr[i]) printf("%llu f r%d = %08x\n", (unsigned long long)m.cyc, i, fr[i] = t.regs[i]);
#ifndef SYS
			if (t.dm_req) printf("%llu f read %08x\n", (unsigned long long)m.cyc, t.dm_pa); if (t.f_we) printf("%llu f fill %08x %016llx\n", (unsigned long long)m.cyc, t.f_qa << 3, (unsigned long long)t.f_d); if (t.f_clr) printf("%llu f clear %08x\n", (unsigned long long)m.cyc, t.f_qa << 3);
			if (t.s_valid) printf("%llu f store %08x %02x %016llx\n", (unsigned long long)m.cyc, t.s_qa << 3, t.s_be, (unsigned long long)t.s_d); if (t.im_ack) printf("%llu f line %08x\n", (unsigned long long)m.cyc, t.im_pa << 4);
#endif
		}
		if (!e) continue;
		if (dev.mean) dev.step(t);
		if (sdbg && CPU(state) != 35) printf("%llu s%d step %d pc %08x req %d\n", (unsigned long long)m.cyc, CPU(state), CPU(scounter), CPU(curpc), CPU(JN_REQ_I));
		if (on && t.tb_ipl && !raised) raised = m.cyc; if (on && t.tb_iack && raised && m.cyc - raised > longest) { longest = m.cyc - raised; longpc = CPU(curpc); }
		if (!on || t.tb_iack) raised = 0;
		if (on && (t.tb_iack || drop && t.tb_ipl && (m.cyc - t0) / 2 >= c + drop)) { on = per != 0; c = (m.cyc - t0) / 2 + per + step * (n++ / 2); t.tb_ipl = 0; }
		int st = CPU(state); stopped = soch ? (st == 1 || st == 3) && CPU(curpc) == 0x20040000u : st == 0;
	}
	if (dev.mean) dev.end(m);
	printf("HALT %d %08X%s\nSAVPC %08X\nSAVPSL %08X\n", stopped ? (int)CPU(haltpos) : -1, CPU(curpc), stopped ? "" : " TIMEOUT", CPU(savpc), CPU(savpsl));
	for (int i = 0; i < 15; i++) printf("R%d %08X\n", i, CPU(general_reg)[i]); printf("PSL %08X\n", CPU(psl));
	for (int i = 5; i < ac; i++) { u32 a = strtoul(av[i], 0, 16), k = strchr(av[i], ':') ? strtoul(strchr(av[i], ':') + 1, 0, 16) : 1; for (; k--; a += 4) printf("M %08X %08X\n", a, m.mem[a >> 2 & (WORDS - 1)]); }
	if (km) printf("MARK end; since the last %.2f clocks each\n", double(m.cyc - cm) / (m.nfast + m.nold - km));
	printf("CLOCKS %llu\n", (unsigned long long)(m.cyc - t0) / 2); u64 cend = m.cyc; m.check();
#ifdef SYS
	if (m.bell) printf("%ld blocks read by the device\n", m.nbell);
#endif
	if (const char *f = getenv("FPDOUT")) if (FILE *o = fopen(f, "a")) {
		for (auto &x : nres) { long a = 0; for (auto &y : none[x.first]) a += y.second;
			fprintf(o, "%02x: %ld resumed, delays %d to %ld; %ld without a step", x.first, x.second, flo, std::min((long)fhi, flo + x.second - 1), a);
			if (a) fprintf(o, " at delays %d to %d", none[x.first].begin()->first, none[x.first].rbegin()->first); fprintf(o, "; %ld ended by a fault; taken after at most %llu clocks\n", nflt[x.first], (unsigned long long)fwait[x.first]); }
		fclose(o); }
	if (getenv("STAT")) { m.stat(); if (longest) printf("longest wait for an interrupt %llu clocks of 100 MHz, at %08x\n", (unsigned long long)longest, longpc); }
	if (const char *f = getenv("COUNTS")) if (FILE *o = fopen(f, "a")) { fprintf(o, "%s %ld %ld %ld %ld %ld\n", av[1], m.nfast, m.nold, m.nho, m.mfast, m.mold); fclose(o); }
	return 0;
}

// The pair first, noting the state after each instruction the pipeline
// completed and before each one microcode began; then the microcoded CPU
// alone, which must go through the same states. It gets the interrupts at the
// same instructions.
struct Seen { u32 k; bool after, ret; u32 pc, psl, r[15], pop = 0; };    // pop: registers this POPR loads
static int lockstep(int ac, char **av, int how) {
	std::vector<u8> d = file(av[1]); u32 la = strtoul(av[2], 0, 16), pc = strtoul(av[3], 0, 16), n = ac > 4 ? strtoul(av[4], 0, 0) : 3000;
	u32 nc0 = 0, nc1 = 0, res = strtoul(getenv("RESUME") ? getenv("RESUME") : "0", 0, 16); if (getenv("NOCODE")) sscanf(getenv("NOCODE"), "%x-%x", &nc0, &nc1);
	u32 seed = envi("SEED", 1); int irqs = envi("IRQ", 0); bool dbg = getenv("DBG") != 0; std::vector<Seen> T; struct Irq { u32 k; int ipl, before; }; std::vector<Irq> Q; long gone = 0, nempty = 0; std::vector<Wrt> below; u32 cap = ~0u;
	auto resume = [&](Machine &m) { auto &t = m.t; if (!res || CPU(state) || CPU(haltpos) == 2 || CPU(curpc) - res < 256) return false; if (m.odd) return true; CPU(curpc) = res; CPU(q_v0) = 0; CPU(manhalt) = 0; CPU(state) = 1; t.eval(); return true; };
	auto movc = [](int op) { return op == 8 || op == 9 || op == 0x0B || op >= 0x20 && op < 0x40 || op >= 0xF8; };
	auto mp = std::make_unique<Machine>(how, seed); Machine &a = *mp; a.load(d, la); a.start(pc); a.nc0 = nc0; a.nc1 = nc1; u32 k = 0; u64 last = a.cyc, c0 = a.cyc; long nfpd = 0; u32 fpk = 0; bool ahalt = false, astuck = false, asked = false; const bool hreq = envi("HALT", 0);
	{
		Machine &m = a; auto &t = m.t; const int lim = envi("LATE", 6); int wait = 50, on = 0, lop = 0, hwait = m.rnd() % 200; t.tb_vec = 0x100; long late = 0; int cut = 0, old = 0;   // cut: clocks until the request goes or a higher one comes; old: the one below it, if it stays
		for (;;) {
			m.tick(); if (dbg && (m.retired || m.decoded)) printf("%llu %u %s %08x ipl %x irl %x\n", (unsigned long long)m.cyc, k, m.retired ? "fast" : "old", m.retired ? t.retire_pc : CPU(oldpc), m.retired ? FX(ipl) : CPU(psl) >> 16 & 31, CPU(intlvl));
			if (dbg && t.tb_iack) printf("%llu interrupt acknowledged at %u, on %d ipl %x\n", (unsigned long long)m.cyc, k, on, t.tb_ipl);
			// the pipeline must give way to a request it may see within a few instructions
			if (CPU(state) != 35 || !((t.tb_ipl & 16 && (t.tb_ipl & 15) + 16 > FX(ipl)) || t.halt_req)) late = m.nfast; else if (m.nfast - late > lim) { printf("FAIL %s not taken by instruction %u\n", t.halt_req ? "halt request" : "interrupt", k); return 1; }
			if (irqs && t.nvax && m.odd) {
				if (cut && !on) cut = 0;
				if (cut && !--cut) { int l = t.tb_ipl; if (l < 0x1F && m.rnd() % 2) { do t.tb_ipl = l + 1 + m.rnd() % (0x1F - l); while (t.tb_ipl == 0x16); old = m.rnd() % 2 ? l : 0; } else { t.tb_ipl = 0; on = 0; gone++; wait = 20 + m.rnd() % 300; } }
				t.tb_vec = t.tb_ipl && t.tb_lvl == t.tb_ipl || old && t.tb_lvl == old ? 0x100 : 0;
				if (t.tb_iack && !t.tb_avec) { m.empty = true; nempty++; if (CPU(psl_fpd)) cap = std::min(cap, k - 1); }
			}
			if (irqs) {   // a request, now and then taken back, on an NVAX at any moment, or a higher one comes; none while a long instruction may be stopped half way. Level 16 is the clock's
				if (t.tb_iack && (t.nvax ? m.odd && t.tb_avec : on)) { nfpd += CPU(psl_fpd); if (!m.entries && (movc(lop) || !lop || CPU(psl_fpd))) cap = std::min(cap, k - 1);   // the other machine would stop it half way, or was started again after HALT
					Q.push_back({k, (t.nvax ? t.tb_lvl : t.tb_ipl) & 15, m.entries}); irqs--; if (t.nvax && t.tb_lvl != t.tb_ipl) old = 0; else on = 0, old = 0, t.tb_ipl = 0; wait = 20 + m.rnd() % (m.rnd() % 3 ? 300 : 20); }
				else if (on && m.odd && (on > 1 && --on == 1, on == 1 && CPU(state) == 35 && !IN(j__DOT__q_req) || m.decoded && movc(CPU(cur_inst)))) { on = 0; t.tb_ipl = 0; gone++; if (dbg) printf("%llu gone\n", (unsigned long long)m.cyc); wait = 20 + m.rnd() % 300; }
				else if (!on && --wait <= 0 && !m.odd && k + 1 < n) { on = m.rnd() % 3 ? 400 : 2 + m.rnd() % 30; do t.tb_ipl = 16 | m.rnd() % 16; while (t.tb_ipl == 0x16); cut = m.rnd() % 3 ? 0 : 1 + m.rnd() % 60, old = 0; }
				t.eval();
			}
			// a MOVC begun in the pipeline goes on in microcode with PSL<FPD>; if it is stopped
			// again, the other machine has another state there
			if (fpk && m.entries) { cap = std::min(cap, fpk - 2); fpk = 0; }
			if (m.decoded || m.retired) fpk = 0;
			if (m.decoded && CPU(oldpsl) >> 27 & 1) { m.ran = false; nfpd++; last = m.cyc; lop = CPU(cur_inst); if (k >= n && m.force) { cap = std::min(cap, k - 1); break; } fpk = ++k + 1; continue; }
			if (m.retired) lop = m.byte(t.retire_pc); else if (m.decoded) lop = CPU(cur_inst);
			if (m.retired) { last = m.cyc; Seen s; s.k = ++k; s.after = true; s.ret = false; s.pc = t.retire_pc; s.psl = FX(ipl) << 16 | t.cc; for (int i = 0; i < 15; i++) s.r[i] = t.regs[i]; T.push_back(s); }
			// a CALLS or PUSHR handed over may have stored below SP already, which means nothing
			if (m.decoded && m.ran) { m.ran = false; u32 sp = CPU(general_reg)[14]; if (CPU(cur_inst) == 0xFB || CPU(cur_inst) == 0xBB) for (auto &w : m.recent) for (u32 d = 1; d <= 76; d++) if (m.v2p(sp - d) == w.a) { below.push_back({k, w.a, w.d}); break; } }
			if (m.decoded) { last = m.cyc; Seen s; s.k = k; s.after = false; s.ret = CPU(cur_inst) == 4; s.pc = CPU(oldpc); if (CPU(cur_inst) == 0xBA) { u32 a = s.pc + 1, v = m.byte(a); s.pop = v < 64 ? v : v == 0x8F ? m.byte(a + 1) | (m.byte(a + 2) & 0x3F) << 8 : 0; } s.psl = CPU(oldpsl); for (int i = 0; i < 15; i++) s.r[i] = CPU(general_reg)[i]; T.push_back(s); if (k >= n && m.force) break; k++; }
			if (m.code && k + 40 < n) n = k + 40; if (k >= n) { if (hreq) { if (!m.odd && hwait-- <= 0) t.halt_req = 1; } else m.force = true; }
			if (resume(m)) continue; if (CPU(state) == 0) {
				// halted before a pending trace fault: the other machine takes that first
				if (CPU(haltpos) == 2 && CPU(psl) >> 30 & 1) { asked = true; cap = std::min(cap, k - 1); break; }
				if (CPU(haltpos) == 2) { asked = true; Seen s; s.k = k; s.after = s.ret = false; s.pc = CPU(curpc); s.psl = CPU(psl); for (int i = 0; i < 15; i++) s.r[i] = CPU(general_reg)[i]; T.push_back(s); } else ahalt = true;
				break;
			} if (m.cyc - last > 2000000) { astuck = true; break; }
		}
	}
	long acl = a.cyc - c0; int errs = 0, hc = 0; bool trunc = false; std::vector<Wrt> W;
	auto mp2 = std::make_unique<Machine>(OLD, seed); Machine &m = *mp2; auto &t = m.t; m.load(d, la); std::vector<u32> init = m.mem; m.start(pc); m.log = &W; t.tb_vec = 0x100;
	u32 b = 0; size_t i = 0, qi = 0, bi = 0; bool exc = false, end = false, rap = false; Inst p{}; u32 hist[8] = {}, reis = 1; std::vector<u32> stamp(WORDS, 0); c0 = last = m.cyc;
	auto bad = [&](const Seen &s, u32 pc, u32 mask) {
		if (!s.after && (m.byte(pc) & 0xFE) == 0xF2) mask &= ~0xEu;   // AOB, stopped before its displacement, may have set N, Z, V; it does so again
		Inst w = p; bool x = s.pc != pc || (s.psl ^ w.psl) & mask; // a RET handed over may have loaded registers from its frame already, but not FP and SP; it does so again
		if (s.r[12] == w.r[12]) rap = false;
		// one stopped by a fault may have loaded AP; it loads it again
		for (int j = s.ret ? 13 : 0; j < 15; j++) x |= s.r[j] != w.r[j] && !(j == 12 && rap); if (!x) return;
		errs++; printf("FAIL instruction %u, %s:\n", s.k, s.after ? "after the pipeline" : "before microcode"); if (s.pc != pc) printf("  pc %08x want %08x\n", s.pc, pc); if ((s.psl ^ w.psl) & mask) printf("  psl %08x want %08x\n", s.psl, w.psl);
		for (int j = 0; j < 15; j++) if (s.r[j] != w.r[j]) printf("  r%d %08x want %08x\n", j, s.r[j], w.r[j]);
		printf("  the ones before:"); for (u32 j = b > 7 ? b - 7 : 0; j < b; j++) { u32 a = hist[j & 7]; printf(" %08x:", a); for (int c = 0; c < 8; c++, a++) printf("%02x", m.byte(a)); } printf("\n");
	};
	while (!errs && !end) {
		m.tick(); if (CPU(doing_intr)) exc = true; if (m.odd && t.tb_iack && t.tb_ipl) { qi++; t.tb_ipl = 0; }
		if (W.size()) { for (auto &w : W) if (w.a >= nc0 && w.a < nc1) { if (dbg) printf("stored %08x: opcode %02x at %08x\n", w.a, CPU(cur_inst), CPU(oldpc)); trunc = true; } for (auto &w : W) if (nc1) stamp[w.a >> 2 & (WORDS - 1)] = reis; W.clear(); if (trunc) break; }
		if (m.decoded) {   // before instruction b
			// bytes stored since the last REI may run in the old form or the new
			for (u32 x = CPU(oldpc) & ~3u, e = x + 32; nc1 && x != e; x += 4) if (u32 y = m.v2p(x); m.ram(y) && stamp[y >> 2] == reis) trunc = true; if (trunc) break;
			if (CPU(cur_inst) == 2) reis++;
			last = m.cyc; u32 lpc = p.pc; if (exc && b && m.byte(lpc) == 4) rap = true; p.pc = CPU(oldpc); p.psl = CPU(oldpsl); for (int j = 0; j < 15; j++) p.r[j] = CPU(general_reg)[j];
			// halted before an instruction that faults at once: the other machine
			// has the fault first, with this state in its frame
			if (asked && b == k && exc && T.back().pc != p.pc) {
				const Seen &s = T.back(); bool same = false; for (u32 f = 0; f <= 8; f += 4) same |= m.rd(m.v2p(p.r[14] + f)) == s.pc && m.rd(m.v2p(p.r[14] + f + 4)) == s.psl;
				for (int j = 0; j < 14; j++) same &= s.r[j] == p.r[j]; if (same) { trunc = true; break; }
			}
			for (; i < T.size() && T[i].k <= b && !errs; i++) {
				// a POPR handed over may have loaded some already: give them to this one too, as it keeps them if it faults
				for (int j = 0; j < 14; j++) if (!T[i].after && T[i].pop >> j & 1 && T[i].r[j] != p.r[j]) {
					CPU(general_reg)[j] = CPU(greg_o)[j] = CPU(greg_e)[j] = CPU(greg_f)[j] = p.r[j] = T[i].r[j]; if (CPU(gw_a) == j) CPU(gw_v) = 0;
				}
				if (!T[i].after) bad(T[i], p.pc, ~0u); else if (!exc) bad(T[i], lpc, 0x1F000F); else if (T[i].pc != lpc) { errs++; printf("FAIL instruction %u: completed at %08x, want %08x\n", b, T[i].pc, lpc); }
			}
			exc = false; hist[b & 7] = p.pc; if (b >= cap) { trunc = true; break; } if (b == k) end = true; else b++;
			for (; bi < below.size() && below[bi].idx < b + end; bi++) { m.mem[below[bi].a >> 2] = below[bi].d; m.poked.insert(below[bi].a >> 2); }
			if (qi < Q.size() && Q[qi].k < b) { errs++; printf("FAIL interrupt taken before instruction %u, not possible there\n", Q[qi].k); }
		}
		// behind as many others as the pair took before it at this place
		if (qi < Q.size() && Q[qi].k == b && !end && m.odd && !t.tb_ipl && (Q[qi].before ? m.entries == Q[qi].before - 1 && m.busy > 25 : 1)) t.tb_ipl = 16 | Q[qi].ipl;
		if (resume(m)) continue;
		if (CPU(state) == 0) { hc = CPU(haltpos); if (!ahalt || b != k) { errs++; printf("FAIL halted after %u, the pair %s after %u\n", b, ahalt ? "halted" : "went on", k); } end = true; }
		if (m.cyc - last > 2000000) { if (!astuck || b != k) { errs++; printf("FAIL alone stuck after %u, the pair %s after %u\n", b, astuck ? "stuck" : "went on", k); } trunc = true; break; }
	}
	if (!errs && !trunc && (ahalt || astuck) && !(hc)) { errs++; printf("FAIL the pair %s after %u\n", ahalt ? "halted" : "stuck", k); }
	if (!errs && !trunc && m.mem != a.mem) for (u32 x = 0, c = 0; x < WORDS && c < 5; x++) {
		u32 v = m.mem[x], g = a.mem[x];   // a machine check's frame has the opcode microcode saw last, any if a fetch failed
		if ((v ^ g) == 1u << 26 && g >> 26 & 1 && (a.mset.count(x << 2) || a.mnew == x << 2)) continue;   // or halted before the instruction
		// the same in an NVAX frame (count 18, code 6), if the opcode's own longword is what failed
		if (res && ((v ^ g) & ~0xFF0000u) == 0 && (v & 0xFCFFFF) << 16 == 0x800000u && x > 6 && m.mem[x - 6] == 0x18 && (m.mem[x - 5] & 0xFFFFFF) == 0x060000 && (m.mem[x - 3] ^ m.mem[x - 2]) < 4) continue;
		if (v != g && !(a.dma && x << 2 >= 0x800000 && x << 2 < 0x840000) && !(res && (v ^ g) << 8 == 0 && v << 8 == 0xF0100000)) { errs++; c++; printf("FAIL memory %08x: %08x want %08x\n", x << 2, g, v); }
	}
	errs += a.check() + m.check();
	if (hreq && !trunc && !ahalt && !astuck && !asked) { errs++; printf("FAIL halt request not taken\n"); }
	printf("%s join: %u instructions, %ld in the pipeline, %ld hand-overs, %zu interrupts, %ld gone, %ld of them too late, %ld MOVC half way; clocks %ld, alone %ld; end %s %d\n", errs ? "FAIL" : "PASS", trunc ? b : k, a.nfast, a.nho, Q.size(), gone, nempty, nfpd, acl, (long)(m.cyc - c0), trunc ? "early" : asked ? "asked" : hc ? "halt" : "count", hc);
	if (getenv("STAT")) a.stat();
	return errs != 0;
}
int main(int ac, char **av) {
	Verilated::commandArgs(ac, av); const char *j = getenv("JOIN"); int how = j && !strcmp(j, "old") ? OLD : j && !strcmp(j, "rand") ? RANDOM : FAST;
	if (MB & (MB - 1) || MB < 16 || MB > 128) return 2;
	if (ac > 4 - 0 && !strcmp(av[1], "-l")) return lockstep(ac - 1, av + 1, how);
#ifndef SYS
	if (MB != 32) { fprintf(stderr, "MEM: on the cache only\n"); return 2; }
#endif
	if (ac < 4) { fprintf(stderr, "see tb_join.cpp\n"); return 2; }
	return program(ac, av, how);
}
