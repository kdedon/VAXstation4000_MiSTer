// tb_full.cpp - a byte's whole way: image, Main, hps_io, SCSI, DMA, cache, SDRAM.
//   Vfull_tb [+seed=N] [+n=COMMANDS] [+v]
// Main is modelled with its 16 KB read-ahead buffer for each image. While the
// commands run, a CPU with a first-level cache and a second DMA master read and
// write other bytes of the same longwords and lines. Each byte of memory has one
// owner at a time; everything read is compared, and in the end all of memory and
// all of each image. A reset may cut a write off: each block is then old or new.
// The CD's Main knows CD audio or does not; what it answers and plays is made up.
// +real=1: the disks go through Main's own code (make MAIN=), on a card that
// fails now and then: full, bad for writes, for syncs, for reads. Its writer is a
// thread, so two runs of a seed can differ in when an error is told.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <mutex>
#include <string>
#include <vector>
#include <ucontext.h>
#include <unistd.h>
#include "Vfull_tb.h"
#include "Vfull_tb__Dpi.h"
#include "svdpi.h"
#include "verilated.h"
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32; typedef uint64_t u64; typedef std::vector<u8> Bytes;
static Vfull_tb *c; static u64 now; static int ph; static bool verb; static std::string doing = "start";
static u64 rs; static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs >> 16; }
static u32 rn(u32 n) { return rnd() % n; }
static bool one(u32 n) { return rn(n) == 0; }
#define FAIL(...) do { printf("FAIL %llu [%s]: ", (unsigned long long)now, doing.c_str()); printf(__VA_ARGS__); printf("\n"); fflush(stdout); _exit(1); } while (0)

// ---------------------------------------------------------------- memory
static const u32 BASE = 6 << 20, RS = 2 << 20, TOP = 18 << 20;      // all DMA goes to 2 MB of 18
static u8 ref[RS], lockd[RS], flux[RS]; static u64 tw[RS];           // flux: being written; tw: when it changed
static u8 pat(u32 a) { u32 x = a * 0x9E3779B1u; return x >> 24 ^ x >> 13; }
static bool cpus(u32 i) { return (i * 0x9E3779B1u) >> 30 & 1; }     // whose byte: CPU's or the other device's
static void chk(const char *who, u32 a, u8 v, u64 t0) {
	u32 i = a - BASE; if (i >= RS) { if (v != pat(a)) FAIL("%s: %x is %02x, not %02x", who, a, v, pat(a)); return; }
	if (!flux[i] && tw[i] < t0 && v != ref[i]) FAIL("%s: %x is %02x, not %02x", who, a, v, ref[i]);
}

// ---------------------------------------------------------------- coroutines
struct Co { ucontext_t me, back; std::vector<char> st; void run() { swapcontext(&back, &me); } void yield() { swapcontext(&me, &back); }
	void start(void (*f)()) { st.resize(1 << 20); getcontext(&me); me.uc_stack.ss_sp = st.data(); me.uc_stack.ss_size = st.size(); me.uc_link = &back; makecontext(&me, f, 0); } };
static Co cpuco, hostco;

// ---------------------------------------------------------------- CPU
struct L1 { bool v; u32 q; u64 d; }; static L1 l1[4096];
static u64 dm_t0, ops, nld, nst, neth; static bool halt, halted; static u32 nearp[130], nnear; static int cpug = 20;
static std::deque<u32> vq, fq;                                       // quadwords to verify, to fill
static void y() { cpuco.yield(); }
static void y50() { do y(); while (ph); }
static void load(u32 a) {
	a &= ~7u; u32 q = a >> 3; L1 &l = l1[q & 4095]; nld++;
	if (l.v && l.q == q) { for (int i = 0; i < 8; i++) chk("first-level hit", a + i, l.d >> 8 * i, now); y(); return; }
	c->dm_req = 1; c->dm_pa = a; dm_t0 = now;
	for (int i = 0; !c->dm_done; i++) { if (i > 60000) FAIL("load hangs"); y(); }
	if (c->dm_fail) FAIL("load refused"); y(); c->dm_req = 0; for (int i = 0; i < 6; i++) y();
}
static void line(u32 a) {
	u64 t0 = now; c->im_req = 1; c->im_pa = a >> 4;
	for (int i = 0; !c->im_ack; i++) { if (i > 60000) FAIL("line hangs"); y(); }
	for (int i = 0; i < 16; i++) chk("instruction line", (a & ~15u) + i, c->im_d[i / 4] >> 8 * (i & 3), t0);
	y(); c->im_req = 0; y();
}
static void put(u32 a, u8 v) { u32 i = a - BASE; ref[i] = v; tw[i] = now; }
static void store(u32 a, int m, u64 d) {
	if (!m) return;
	c->s_valid = 1; c->s_qa = a >> 3; c->s_d = d; c->s_be = m; nst++;
	for (int i = 0;; i++) { bool r = c->s_ready; y(); if (r) break; if (i > 60000) FAIL("store hangs"); }
	c->s_valid = 0; L1 &l = l1[a >> 3 & 4095];
	for (int i = 0; i < 8; i++) if (m >> i & 1) { put((a & ~7u) + i, d >> 8 * i); if (l.v && l.q == a >> 3) l.d = (l.d & ~(255ull << 8 * i)) | (d & 255ull << 8 * i); }
}
static void old(u32 a, int m, u32 d) {
	if (ph) y50(); a &= ~3u; u64 t0 = now; c->o_stb = 1; c->o_we = m != 0; c->o_adr = a; c->o_dat = d; c->o_sel = m ? m : 15;
	for (int i = 0; i < 4; i++) if (m >> i & 1) flux[a - BASE + i] = 1;
	for (int i = 0; !c->o_ack; i++) { if (i > 60000) FAIL("reference hangs"); y50(); }
	if (c->o_err) FAIL("reference refused");
	for (int i = 0; i < 4; i++) if (!m) chk("microcoded CPU", a + i, c->o_rdat >> 8 * i, t0); else if (m >> i & 1) { flux[a - BASE + i] = 0; put(a + i, d >> 8 * i); }
	c->o_stb = 0; y50();
}
static int mine(u32 a, int n, bool all) { int m = 0; for (int i = 0; i < n; i++) if (all || cpus(a - BASE + i) && !lockd[a - BASE + i] && !flux[a - BASE + i]) m |= 1 << i; return m; }
static void cpu() {
	bool slow = false;
	for (;;) {
		ops++;
		if (one(400)) slow = !slow;
		if (!vq.empty()) { u32 a = vq.front(); if (slow) { old(a, 0, 0); old(a + 4, 0, 0); } else load(a); vq.pop_front(); continue; }
		if (!fq.empty()) { u32 a = fq.front(); if (slow) { old(a, 15, rnd()); old(a + 4, 15, rnd()); } else store(a, 255, (u64)rnd() << 32 | rnd()); fq.pop_front(); continue; }
		if (halt) { halted = true; y(); continue; }
		halted = false;
		for (u32 i = rn(cpug); i; i--) y();
		u32 a = nnear && !one(4) ? nearp[one(2) ? 0 : one(2) ? nnear - 1 : rn(nnear)] + rn(512) : BASE + rn(RS);
		if (one(6)) a = BASE + ((a - BASE) ^ (1 + rn(31)) << 16);      // the same place in the cache
		int k = rn(8);
		if (one(20)) a = rn(TOP), k = 7;
		if (slow) { a &= ~3u; if (k < 4) { int m = mine(a, 4, false) & (one(2) ? 15 : rn(16)); if (m) old(a, m, rnd()); } else old(a, 0, 0); }
		else { a &= ~7u; if (k < 4) store(a, mine(a, 8, false) & (one(2) ? 255 : rn(256)), (u64)rnd() << 32 | rnd()); else if (k == 4) line(a); else load(a); }
	}
}
// what the cache tells the first level, each clock
static void snoop() {
	if (c->s_err) FAIL("store refused");
	if (c->f_clr) l1[c->f_qa & 4095].v = false;
	if (c->f_we) { u32 q = c->f_qa; for (int i = 0; i < 8; i++) chk("fill", q * 8 + i, c->f_d >> 8 * i, dm_t0); l1[q & 4095] = {true, q, c->f_d}; }
}

// ---------------------------------------------------------------- the other DMA master
static int es, ew, ethg = 40; static u32 ea, em; static u64 et0;
static void eth() {
	if (es == 0) {
		if (ew > 0) { ew--; return; }
		if (halt) return;
		ea = nnear && !one(3) ? nearp[one(2) ? 0 : rn(nnear)] + rn(512) : BASE + rn(RS); ea &= ~3u; em = 0; neth++;
		if (one(2)) { for (int i = 0; i < 4; i++) { u32 j = ea - BASE + i; if (!cpus(j) && !lockd[j] && !flux[j]) em |= 1 << i; } if (!em) return; }
		c->e_stb = 1; c->e_we = em != 0; c->e_adr = ea; c->e_dat = rnd(); c->e_sel = em ? em : 15; et0 = now; es = 1;
		for (int i = 0; i < 4; i++) if (em >> i & 1) flux[ea - BASE + i] = 1;
	} else if (es == 1 && c->e_ack) {
		if (c->m_err) FAIL("other DMA refused");
		for (int i = 0; i < 4; i++) if (em >> i & 1) put(ea + i, c->e_dat >> 8 * i); else if (!em) chk("other DMA", ea + i, c->m_rdat >> 8 * i, et0);
		c->e_stb = 0; es = 2; ew = 14;
	} else if (es == 2 && --ew <= 0) { for (int i = 0; i < 4; i++) if (em >> i & 1) flux[ea - BASE + i] = 0; es = 0; ew = rn(ethg); }
}

// ---------------------------------------------------------------- images and Main
struct Img {
	u64 size = 0; bool ro = false; u32 seed = 0; std::map<u64, Bytes> ov;
	u8 base(u64 at) const { u64 x = (at + seed) * 0x9E3779B97F4A7C15ull; return x >> 56 ^ x >> 30; }
	Bytes blk(u64 b) const { auto i = ov.find(b); if (i != ov.end()) return i->second; Bytes r(512); for (int k = 0; k < 512; k++) r[k] = base(b * 512 + k); return r; }
};
static Img img[8], last[8]; static u64 nrd, nwr, nahead; static int hlat = 2000;
struct Mnt { int id; Img i; }; static std::deque<Mnt> mq; static bool hidle;
static void hy() { hostco.yield(); }
// +perf: Main's times in clocks of 20 ns: a word to the core and from it, a look
// at the core, a request's file work, 4 KB to or from DDR3
static bool perf; static int pto = 20, pfrom = 29, ppoll = 1000, pread_ = 750, pwrite_ = 250, pcopy = 2000;
static u16 word(u16 v, bool from = false) {
	if (perf) { c->io_din = v; hy(); c->io_strobe = 1; hy(); c->io_strobe = 0; for (int i = 2; i < (from ? pfrom : pto); i++) hy(); return c->io_dout; }
	c->io_din = v; hy(); c->io_strobe = 1; hy(); c->io_strobe = 0; int g = from ? 7 + rn(4) : 2 + rn(3); while (g--) hy();     // hps_bytes needs 6 for a word from the core
	return c->io_dout;
}
// ---------------------------------------------------------------- DDR3
// The disks' 8 KB at K; outside it each word is as wpat says. A write lands
// some clocks after it was taken: Main sees it only then, a read from the FPGA
// waits for it. Main's own are there at once.
static const u32 K = 0x06200000, RING = K + 0x40000; static u64 dk[1024]; static int dlat = 12;
static u64 wpat(u32 a) { return (a + 1) * 0x9E3779B97F4A7C15ull; }
struct Qw { u32 a; u64 d; u64 t; }; static std::deque<Qw> qw; static std::map<u32, u64> xw, xref;
static u64 qrd(u32 a) { if (a - K < 1024) return dk[a - K]; auto i = xw.find(a); return i == xw.end() ? wpat(a) : i->second; }
static u32 rda, wra; static int rdn, wrn; static u64 rdt, vwait, nput, nget;
// taken at the edge: what stood before it
static struct Pin { bool rd, we, busy, rdy, vr, vb, vd, xr, xw, xb, xd, kr, kw, kb, req; u32 adr, bc, be; u64 di, dd; } o;
static void pins() {
	c->eval(); o = {bool(c->q_rd), bool(c->q_we), bool(c->q_busy), bool(c->q_rdy), bool(c->v_rd), bool(c->v_busy), bool(c->v_rdy), bool(c->x_rd), bool(c->x_we), bool(c->x_busy), bool(c->x_rdy),
		bool(c->k_rd), bool(c->k_we), bool(c->k_busy), c->dasks || c->sd_ack & 0x6F, c->q_adr, c->q_bc, c->q_be, c->q_din, c->q_dout};
}
static void ddr() {
	while (!qw.empty() && qw.front().t <= now) { Qw q = qw.front(); qw.pop_front(); if (q.a - K < 1024) dk[q.a - K] = q.d; else xw[q.a] = q.d; }
	bool scsi = !o.kb && (o.kr || o.kw);
	if (o.we && !o.busy) {
		if (!wrn) { wra = o.adr; wrn = o.bc; }
		if (o.be != 255) FAIL("a beat without its bytes");
		if (scsi) { nput++; if (wra >> 17 != RING >> 17 && o.req) FAIL("DDR3 written under a request"); if (wra >> 17 != RING >> 17) if (wra - K >= 1024 || (wra > K + 1 && wra < K + 512)) FAIL("SCSI writes word %x of DDR3", wra); }
		u64 t = now + (perf ? 20 : 2 * rn(dlat * 4)); if (!qw.empty()) t = std::max(t, qw.back().t); qw.push_back({wra++, o.di, t}); wrn--;
	}
	if (o.rd && !o.busy) { nget += scsi; rda = o.adr; rdn = o.bc; rdt = now + 2 * (perf ? 24 : 4 + rn(dlat * 2)); }
	c->q_rdy = rdn && qw.empty() && now >= rdt && (perf || !one(8));
	c->q_dout = c->q_rdy ? qrd(rda++) : (u64)rnd() << 32 | rnd(); rdn -= c->q_rdy;
	// the picture: 80 words each half line; the other master: a word, now and then
	static int vn, vg = 100, xs, xg; static u32 va, xa; static u64 vt;
	if (o.vr) { if (!o.vb) { c->v_rd = 0; vwait = std::max(vwait, (now - vt) / 2); vn = 80; } }
	else if (vn) { if (o.vd) { if (o.dd != wpat(va)) FAIL("the picture's word %x", va); va++; vn--; } }
	else if (--vg <= 0) { vg = 680; c->v_rd = 1; c->v_adr = va = 0x06000000 + rn(100000); vt = now; }
	static u64 xd; if (xs == 1) { if (!o.xb) { xs = c->x_we ? 0 : 2; if (c->x_we) xref[xa] = xd; c->x_we = c->x_rd = 0; } }
	else if (xs == 2) { if (o.xd) { if (o.dd != (xref.count(xa) ? xref[xa] : wpat(xa))) FAIL("the other master's word %x", xa); xs = 0; } }
	else if (--xg <= 0) { xg = perf ? 1000 : rn(200); xa = 0x06100000 + rn(64); c->x_adr = xa; c->x_din = xd = (u64)rnd() << 32 | rnd(); if (one(2)) c->x_rd = 1; else c->x_we = 1; xs = 1; }
	c->q_busy = rdn || (!perf && one(6));
}
static size_t fread_(Img &f, u64 at, u8 *b, size_t n); static void en(int e);
// ---------------------------------------------------------------- Main's own disk code
static bool real; static int wmode = 1;
// the card: room for so many blocks (-1: enough), errors of a slot
static std::mutex card; static int room = -1, sick = -1, badw, bads, badr = -1; static u32 ninfo, nfault, nheld; static std::string itext; static u32 cw = 7;
extern "C" {
#ifdef DISK_MAIN
	int dkm_errors(); void dkm_close(int); void dkm_mount(int, uint64_t, int); void dkm_mounted(int); int dkm_service(int, int, uint64_t, int); void dkm_poll(); int dkm_held(int); void dkm_settle(); int dkm_marks(); long dkm_meta(int); void dkm_end();
#else
	static int dkm_errors() { return 0; } static void dkm_close(int) {} static void dkm_mount(int, uint64_t, int) {} static void dkm_mounted(int) {} static int dkm_service(int, int, uint64_t, int) { return 0; } static void dkm_poll() {} static int dkm_held(int) { return 0; } static void dkm_settle() {} static int dkm_marks() { return 0; } static long dkm_meta(int) { return -1; } static void dkm_end() {}
#endif
	uint16_t dkm_word(uint16_t v) { return word(v, true); }
	void dkm_enable(int on) { en(on); }
	void *dkm_area() { return wmode ? dk : nullptr; }
	unsigned long dkm_ms() { return now / 2000; }                  // 50 times as fast
	void dkm_info(const char *s) { ninfo++; itext = s; }
	int dkm_read(int d, void *p, size_t n, uint64_t at, size_t *done) {
		std::lock_guard<std::mutex> l(card);
		if (d == sick && badr >= 0) { if (at / 512 == badr) return EIO; if (at / 512 < badr) n = std::min<u64>(n, badr * 512ull - at); }
		*done = fread_(img[d], at, (u8 *)p, n); return 0;
	}
	int dkm_write(int d, const void *p, size_t n, uint64_t at, size_t *done) {
		std::lock_guard<std::mutex> l(card);
		if (img[d].ro) FAIL("read-only image written"); if (at % 512 || n % 512 || at + n > img[d].size) FAIL("write past the end of the image");
		if (d == sick && badw) return EIO;
		if (d == sick && room >= 0) { if (!room) return ENOSPC; n = std::min<size_t>(n, room * 512); room -= n / 512; } else if (n > 512 && !(++cw % 7)) n = 512;
		for (size_t i = 0; i < n; i += 512) img[d].ov[(at + i) / 512] = Bytes((const u8 *)p + i, (const u8 *)p + i + 512);
		*done = n; return 0;
	}
	int dkm_sync(int d) { return d == sick && bads ? EIO : 0; }
}
static void en(int e) { c->io_enable = e; hy(); hy(); }
static size_t fread_(Img &f, u64 at, u8 *b, size_t n) {
	if (at >= f.size) return 0; if (n > f.size - at) n = f.size - at;
	for (size_t i = 0; i < n;) { Bytes k = f.blk((at + i) / 512); size_t o = (at + i) % 512, m = std::min<size_t>(512 - o, n - i); memcpy(b + i, &k[o], m); i += m; }
	return n;
}
static u16 pair(const u8 *b) { return b[0] | b[1] << 8; }
// +new=: 1 a Main with error replies, else odd seeds
// +main=: 0 words, 1 the disks through DDR3, 2 either, and now and then Main goes
// away in the middle of a request
// ---------------------------------------------------------------- the CD's Main
static bool cdm, crst = true, cskip;       // cskip: a reply may not have been taken
static int cplay; static u8 cseq, cc[512], cr[1024]; static u32 cser, serial[8], clen[8]; static u64 ncd, nsmp, ncdswap;
static u8 cdat(int seq, int i) { return seq * 37 + i * 5 + (i >> 8); }
static u32 csmp(u32 ser, u32 n) { u32 x = (ser * 1000003 + n) * 0x9E3779B1u; return x ^ x >> 15; }
static u32 cdlen(const u8 *c) { return c[0] == 0x43 ? 324 : c[0] == 0x42 ? 16 : 0; }
static void cdread(u32 lba, u8 *b, u32 sz) {
	memset(b, 0, sz); if (!cdm) return;
	if (lba == 0xFFFF10) memcpy(b, cr, sz < 1024 ? sz : 1024);
	else if (lba >> 20 >= 8 && lba >> 20 < 15) {
		if (sz != 2560) FAIL("%u bytes of audio", sz); int p = lba >> 20 & 7; u32 n = lba & 0xFFFFF; if (n >= clen[p]) FAIL("sector %u of %u asked for", n, clen[p]);
		for (u32 i = 0; i < 588; i++) { u32 s = csmp(serial[p], n * 588 + i); memcpy(b + i * 4, &s, 4); }
		b[2352] = 0x5A; b[2353] = n + 1 == clen[p];
	} else FAIL("CD block %x", lba);
}
static void cdwrite(u32 lba, const u8 *b, u32 sz) {
	if (lba != 0xFFFF00 || sz != 512) FAIL("CD written at %x", lba); memcpy(cc, b, 512); ncd++;
	if (!cc[12] || cc[12] == cseq) FAIL("sequence number %u after %u", cc[12], cseq); cseq = cc[12]; if (!cdm) return;
	if ((cc[13] & 1) != crst && !(cskip && !crst)) FAIL("reset flag %d", cc[13] & 1); crst = cskip = false;
	memset(cr, 0, 1024); memcpy(cr, "DCDA", 4); cr[4] = cseq; bool on = cc[14] == cplay && cc[0] != 0x1B;
	if (cc[0] == 0x48) { cplay = (cplay + 1) % 7; serial[cplay] = ++cser; clen[cplay] = cc[8]; on = true; }
	u32 l = std::min<u32>(cdlen(cc), cc[7] << 8 | cc[8]); if (cc[0] == 0x48 || cc[0] == 0x1B) l = 0; cr[8] = l >> 8; cr[9] = l;
	cr[10] = cplay | on << 7; cr[12] = 1; cr[13] = 255; cr[14] = 2; cr[15] = 255; for (u32 i = 0; i < l; i++) cr[16 + i] = cdat(cseq, i);
}
static void sample() {
	static int p = 7; static u32 n; if (c->a_play != p) { p = c->a_play; n = 0; }
	if (!c->a_smp) return;
	if (p == 7 || n >= clen[p] * 588) FAIL("sample %u of play %d", n, p);
	if (c->a_d != csmp(serial[p], n)) FAIL("sample %u of play %d is %08x, not %08x", n, p, c->a_d, csmp(serial[p], n)); n++; nsmp++;
}
static int mode = 2, gone = 40; static bool viaddr = true, soon; static u64 ndk, nword, ngone, nflu; static bool fbad[4];
// newm: a Main with error replies. ferr: an error told, not acknowledged
static bool newm, ferr[4], asked[4];       // asked: a request since the reset
static u64 ncap, nack;
static void host() {
	static u8 buf[8][16384]; static u64 bl[8]; for (auto &x : bl) x = ~0ull;
	for (;;) {
		for (int i = perf ? ppoll : rn(30); i; i--) hy();
		if (real) dkm_poll();
		if (!mq.empty()) {
			Mnt m = mq.front(); bool rl_ = real && m.id < 4; if (rl_) dkm_close(m.id); last[m.id] = img[m.id]; img[m.id] = m.i; bl[m.id] = ~0ull; if (m.id < 4) ferr[m.id] = false; if (rl_) dkm_mount(m.id, m.i.size, m.i.ro);
			en(1); word(0x1D); for (int i = 0; i < 4; i++) word(m.i.size >> 16 * i); en(0);
			en(1); word(0x1C); word(1 << (m.id == 7 ? 6 : m.id) | (m.i.ro ? 0x80 : 0)); en(0); 
			// a request older than the image belongs to neither
			en(1); u16 s = word(0x16); word(0); u32 rl = word(0); rl |= word(0) << 16;
			if (s & 3 && (s >> 2 & 15) == (m.id == 7 ? 6 : m.id) && !(m.id == 4 && rl >= 0x800000 && rl < 0xF00000)) FAIL("a request for the old image stands"); en(0); if (rl_) dkm_mounted(m.id);
			for (int i = 0; i < 40; i++) hy(); mq.pop_front(); continue;
		}
		en(1); u16 s = word(0x16); if (!(s & 0x8000)) FAIL("no status");
		int d = s >> 2 & 15, op = s & 3; word(0); u64 lba = word(0); lba |= (u64)word(0) << 16; u32 n = (s >> 9 & 63) + 1, bs = 128 << (s >> 6 & 7), sz = n * bs; en(0);
		bool cd = d == 4 && lba >= 0x800000, plr = cd && lba < 0xF00000; hidle = !op || plr; if (!op) continue;
		if (bs != 512 || sz > 16384 || op == 3) FAIL("request %04x", s);
		int late = rn(hlat); if (one(12)) late *= 6; if (perf) late = op == 1 ? pread_ : 0; if (soon) late = 0; soon = false; while (late--) hy();
		int sl = d; if (d == 7) {
			if (lba != 5 || n != 1) FAIL("NVRAM's request mixed up"); en(1); word((op == 2 ? 0x18 : 0x17) | d << 8, op == 2);
			for (u32 i = 0; i < sz; i += 2) { u16 v = word(rnd(), op == 2); if (op == 2 && v != 0xA5A5) FAIL("NVRAM's data mixed up"); }
			en(0); continue;
		}
		if (d < 4) asked[d] = true;
		if (d == 6) d = 7;                                           // the floppy's slot, and its ID
		if (real && d < 4) { u64 q = dk[1]; if (dkm_service(d, op, lba, sz)) { op == 2 ? nwr++ : nrd++; ((q >> 56) == 0xD5 && mode ? ndk : nword)++; if (q >> 56 == 0xD5) ncap += q >> 45 & 1, nack += q >> 46 & 1, nflu += op == 1 && (q >> 38 & 3) == 3; continue; } }
		if (mode == 2 && !newm && one(100)) viaddr = !viaddr;
		u64 rq = dk[1], vary = 255ull << 48 | (newm ? 3ull << 45 : 0), ask = 0xD5ull << 56 | (u64)d << 40 | (u64)op << 38 | (u64)(n - 1) << 32 | u32(lba) | (op == 2 ? 1ull << 44 : 0);
		bool use = d < 4 && (mode == 1 || (mode == 2 && viaddr)) && (rq & ~vary) == ask;
		bool cp = newm && d < 4 && rq >> 45 & 1; auto acked = [&] { ncap += cp; if (cp && rq >> 46 & 1) { ferr[d] = false; nack++; } };
		if (verb) printf("%llu %s %d: %llu + %u%s\n", (unsigned long long)now, op == 2 ? "write" : "read", d, (unsigned long long)lba, n, use ? ", DDR3" : "");
		if (d < 4 && op == 1 && !lba && n == 1 && (mode == 1 || (mode == 2 && viaddr)) && (rq & ~vary) == (0xD5ull << 56 | (u64)d << 40 | 0xC0ull << 32)) {
			acked();
			for (int i = rn(3000); i; i--) hy();
			nflu++; dk[0] = rq; if (one(6) || ferr[d]) { fbad[d] = true; ferr[d] = cp; dk[0] ^= 0x30ull << 56; } en(1); word(0x17 | sl << 8); en(0); continue;
		}
		if (cd) {
			static u8 b[4096]; if (sz > 4096) FAIL("CD: %u bytes", sz); if (op == 1) cdread(lba, b, sz);
			en(1); word((op == 2 ? 0x18 : 0x17) | sl << 8, op == 2); for (u32 i = 0; i < sz; i += 2) { u16 v = word(op == 2 ? 0 : pair(b + i), op == 2); if (op == 2) { b[i] = v; b[i + 1] = v >> 8; } } en(0);
			if (op == 2) cdwrite(lba, b, sz); continue;
		}
		if (mode == 2 && !perf && one(gone)) {                             // gone: the first words or none, no reply
			ngone++; if (verb) printf("  gone\n"); if (one(2)) for (int i = 0; i < 512; i++) if (use && op == 1 && one(2)) dk[512 + i] = rnd();
			static u8 g[16384]; memset(g, 0, sz); fread_(img[d], lba * 512, g, sz);
			en(1); word((op == 2 ? 0x18 : 0x17) | sl << 8); for (u32 i = 0, m = one(3) ? rn(3) : one(2) ? rn(sz / 2) : 256 * rn(n) + rn(40); i < m; i++) word(pair(g + 2 * i)); en(0); soon = one(2); continue;
		}
		use ? ndk++ : nword++; if (use) acked(); if (use && cp && ferr[d] && !fbad[d]) FAIL("an error told, not acknowledged");
		auto reply = [&] { dk[0] = rq; en(1); word((op == 2 ? 0x18 : 0x17) | sl << 8); en(0); };
		auto copy = [&](u32 i) { if (perf) for (u32 k = pcopy * (i + 8) / 4096 - pcopy * i / 4096; k; k--) hy(); else if (one(16)) hy(); };
		if (op == 2) {
			nwr++; bl[d] = ~0ull; 
			if (use) { for (u32 i = 0; i < sz; i += 8) { memcpy(buf[d] + i, &dk[512 + i / 8], 8); copy(i); } if (dk[1] != rq) FAIL("the request changed"); reply(); }
			else { en(1); word(0x18 | sl << 8, true); for (u32 i = 0; i < sz; i += 2) { u16 v = word(0, true); buf[d][i] = v; buf[d][i + 1] = v >> 8; } en(0); } if (perf) for (int i = pwrite_; i; i--) hy();
			if (img[d].ro) FAIL("read-only image written");
			if (lba * 512 + sz > img[d].size) FAIL("write past the end of the image");
			for (u32 i = 0; i < n; i++) img[d].ov[lba + i] = Bytes(buf[d] + i * 512, buf[d] + i * 512 + 512);
		} else {
			bool done = false; u64 off = 0; nrd++;
			if (bl[d] == ~0ull || lba < bl[d] || lba + n - bl[d] > 32) {
				bl[d] = ~0ull; if (img[d].size && fread_(img[d], lba * 512, buf[d], 16384)) { done = true; bl[d] = lba; }
				if (!done) memset(buf[d], 0, 16384);
			} else { off = (lba - bl[d]) * 512; done = true; nahead++; }
			
			if (use) { for (u32 i = 0; i < sz; i += 8) { memcpy(&dk[512 + i / 8], buf[d] + off + i, 8); copy(i); } reply(); }
			else { en(1); word(0x17 | sl << 8); for (u32 i = 0; i < sz; i += 2) word(pair(buf[d] + off + i)); en(0); }
			if (done && lba + n - bl[d] == 32) { lba += n; if (fread_(img[d], lba * 512, buf[d], 16384)) bl[d] = lba; else { memset(buf[d], 0, 16384); bl[d] = ~0ull; } }
		}
	}
}

// ---------------------------------------------------------------- clocks
static u32 nerr;
static bool step() {
	bool e = ph; if (e) pins(); c->clk = 1; if (e) c->clk50 = 1; c->eval(); now++;
	if (c->bad) FAIL("a rule of the SDRAM broken");
	if (c->again && !c->mrst) FAIL("a block on its way to memory written again");
	snoop(); ph ^= 1; c->ph = ph; c->clk = 0; if (ph) c->clk50 = 0;
	if (e) { sample(); ddr(); hostco.run(); eth(); if (c->map_err) nerr++; }
	cpuco.run(); return e;
}
static void tick() {
	static int nv = 0;
	while (!step()) c->eval();
	c->go_chip = c->go_adr = c->go_map = 0;
	if (c->sd_ack >> 7 & 1) c->nv_rd = c->nv_wr = 0, nv = 1; else if (nv || !(c->nv_rd | c->nv_wr)) { nv = 0; if (one(60000)) (one(2) ? c->nv_rd : c->nv_wr) = 1; }
	c->eval();
}
static void ticks(u32 n) { while (n--) tick(); }

// ---------------------------------------------------------------- registers
static u32 bus(int what, u32 a, bool we, u32 d, int be) {
	c->we = we; c->a = a >> 2; c->d = d; c->be = be; tick(); (what == 0 ? c->go_chip : what == 1 ? c->go_adr : c->go_map) = 1; tick();
	for (int i = 0; !c->ack; i++) { if (i > 60000) FAIL("no answer"); tick(); }
	u32 r = c->rdat; ticks(2); return r;
}
static void wr(int n, u8 v) { bus(0, n * 4, 1, v, 1); }
static u8 rd(int n) { return bus(0, n * 4, 0, 0, 15); }
static u8 st, ir; static u32 tc;
static void want(u8 i, int p = -1) {
	for (u32 k = 0; !c->irq; k++) { if (k > 60000000) FAIL("no interrupt, want %02x", i); tick(); }
	st = rd(4); tc = rd(0) | rd(1) << 8; ir = rd(5);
	if (ir != i || (p >= 0 && (st & 7) != p) || st & 0x60) FAIL("INTR %02x STAT %02x, want %02x phase %d", ir, st, i, p);
}
static void count(u32 n) { wr(0, n); wr(1, n >> 8); }
static u32 mp[8192]; static bool mpv[8192];
static u32 phys(u32 v) { return (mp[v >> 9 & 8191] & 0x3FFFF) << 9 | (v & 511); }
// pages in a random order, no two the same; now and then next to each other
static void mapall(u32 v, u32 n) {
	static u32 pg; bool seq = one(3); nnear = 0; pg = rn(RS / 512);
	for (u32 i = v >> 9; i <= (v + n - 1) >> 9; i++) {
		pg = (pg + (seq ? 1 : 1237)) % (RS / 512); u32 e = 0x80000000 | (BASE >> 9) + pg; int k = i & 8191;
		if (!mpv[k] || mp[k] != e) bus(2, k * 4, 1, e, 15); mp[k] = e; mpv[k] = true; if (nnear < 130) nearp[nnear++] = e << 9;
	}
	bus(1, 0, 1, v, 15);
}
static void chip() { wr(3, 2); wr(3, 0); wr(8, 7); wr(3, 3); want(0x80, 0); crst = true; wr(3, 1); }
static void idle(bool h) { halt = h; if (h) while (!halted || es || !vq.empty() || !fq.empty()) tick(); }
static void quiet() { for (int q = 0; q < 400;) { tick(); q = hidle && mq.empty() && !c->s_act ? q + 1 : 0; } if (real) dkm_settle(); }

// ------------------------------------------------- what must be true at the end
static Img good[8]; static bool usedm[8], maybe[8];
// a disk used since the reset and given another image is held, if the guard is on
static void guarded(int id, bool was, bool now_used) {
	bool h = c->guard && id < 4 && usedm[id];
	if (c->held != (was || h) && !(c->held && c->guard && id < 4 && (now_used || maybe[id]))) FAIL("disk %d changed, guard %d, used %d: held %d", id, c->guard, usedm[id], c->held);
}
static void mount(int id, u64 size, bool ro);
static void images() {
	if (real) dkm_settle();
	for (int d = 0; d < 8; d++) {
		if (real && d < 4 && dkm_held(d)) continue;
		for (auto &b : img[d].ov) if (b.second != good[d].blk(b.first)) { Bytes g = good[d].blk(b.first); int i = 0; while (b.second[i] == g[i]) i++; FAIL("image %d, block %llu, byte %d is %02x, not %02x", d, (unsigned long long)b.first, i, b.second[i], g[i]); }
		for (auto &b : good[d].ov) if (img[d].blk(b.first) != b.second) FAIL("image %d: block %llu not written", d, (unsigned long long)b.first);
	}
}
static void memory(bool all) {
	idle(true); ticks(400); c->fl_req = 1; while (!c->fl_ack) tick(); c->fl_req = 0; while (c->fl_ack || c->busy) tick(); ticks(100);
	memset(flux, 0, RS);
	for (u32 a = all ? 0 : BASE; a < (all ? TOP : BASE + RS); a += 2) { int v = peek(a >> 1); chk("SDRAM", a, v, now + 1); chk("SDRAM", a + 1, v >> 8, now + 1); }
	idle(false);
}
static void reset() {
	memset(ferr, 0, 4); memset(asked, 0, 4);
	c->rst = 1; ticks(20); crst = true; memset(l1, 0, sizeof l1); c->rst = 0; memset(usedm, 0, sizeof usedm); memset(maybe, 0, sizeof maybe); if (c->held) FAIL("held after a reset"); while (!c->s_ready) tick(); ticks(3000);
	idle(true); ticks(100); c->fl_req = 1; while (!c->fl_ack) tick(); c->fl_req = 0; while (c->fl_ack || c->busy) tick(); ticks(100);   // dirty lines were lost: start from what is there
	for (u32 i = 0; i < RS; i += 2) { int v = peek((BASE + i) >> 1); ref[i] = v; ref[i + 1] = v >> 8; tw[i] = tw[i + 1] = now; }
	for (u32 a = 0; a < TOP; a += 2) if (a - BASE >= RS) { int v = peek(a >> 1); chk("SDRAM after a reset", a, v, now); chk("SDRAM after a reset", a + 1, v >> 8, now); }
	memset(mpv, 0, sizeof mpv); idle(false);
}

// ---------------------------------------------------------------- commands
static u64 done, moved, ncut, nrej, nswap; static u8 key, asc;
static void sel(int id, const Bytes &cdb, int phase) {
	wr(4, id); wr(3, 1); wr(2, 0xC0); for (u8 x : cdb) wr(2, x); wr(3, 0x42); want(0x18); if (phase >= 0 && (st & 7) != phase) FAIL("phase %d, not %d", st & 7, phase);
}
static u8 status() { wr(3, 0x11); want(8, 7); u8 s = rd(2); if (rd(2)) FAIL("message"); wr(3, 0x12); want(0x20, 0); done++; return s; }
static void sense(int id) {
	sel(id, {3, 0, 0, 0, 18, 0}, 1); Bytes b; for (int i = 0; i < 18; i++) { wr(3, 0x10); want(0x10); b.push_back(rd(2)); }
	if (status()) FAIL("sense status"); key = b[2] & 15; asc = b[12];
}
static void ready(int id) { for (int i = 0;; i++) { sel(id, {0, 0, 0, 0, 0, 0}, 3); if (!status()) return; sense(id); if (i > 3) FAIL("unit %d not ready, %x %02x", id, key, asc); } }
static void verify(u32 v, u32 n) { for (u32 i = 0; i < n + 32; i += 8) { u32 x = v - 16 + i; if ((x ^ v) >> 9 && (x ^ (v + n - 1)) >> 9 && (x < v || x >= v + n)) continue; if (mpv[x >> 9 & 8191]) vq.push_back(phys(x & ~7u)); } while (!vq.empty()) tick(); ticks(30); }
static void rw(int id, bool w, u32 lba, u32 n, bool ten) {
	char s[80]; snprintf(s, 80, "%s%d %d: %u + %u", w ? "write" : "read", ten ? 10 : 6, id, lba, n); doing = s; if (verb) printf("%llu %s\n", (unsigned long long)now, s);
	Bytes cdb = ten ? Bytes{u8(w ? 0x2A : 0x28), 0, u8(lba >> 24), u8(lba >> 16), u8(lba >> 8), u8(lba), 0, u8(n >> 8), u8(n), 0} : Bytes{u8(w ? 10 : 8), u8(lba >> 16 & 31), u8(lba >> 8), u8(lba), u8(n), 0};
	if (!ten) { lba &= 0x1FFFFF; n = (u8)n ? (u8)n : 256; }
	if (ten && w && one(3)) cdb[1] = 8;                              // FUA
	bool past = n && (u64)lba + n > good[id].size / 512, prot = n && !past && w && good[id].ro;
	sel(id, cdb, past || prot || !n ? 3 : w ? 0 : 1);
	if (past || prot || !n) { nrej++; u8 r = status(); if (r != (n ? 2 : 0)) FAIL("status %02x", r); if (n) { sense(id); if (key != (past ? 5 : 7) || asc != (past ? 0x21 : 0x27)) FAIL("sense %x %02x", key, asc); } images(); return; }
	usedm[id] = true; Bytes data(n * 512ul); if (!w) for (u32 i = 0; i < n; i++) { Bytes b = good[id].blk(lba + i); memcpy(&data[i * 512], b.data(), 512); }
	int cut = one(10) ? 1 + rn(3) : 0; u32 p = 0, tot = n * 512;     // 1 chip and bus reset, 2 the machine's, 3 the same in the middle of a request
	while (p < tot) {
		u32 rest = tot - p, k = one(3) ? 1 + rn(rest) : one(6) ? 1 + rn(40) : rest; k = std::min(std::min(k, rest), 65536u);
		u32 more = one(5) && k < 65000 ? rn(500) : 0, v = rn(1 << 22); if (one(3)) v &= ~511u;
		if (p + k < tot) more = 0;
		mapall(v, k + more); bus(1, 4, 1, !w, 15);
		if (one(2)) ticks(rn(3000));                             // let the others use the lines
		for (u32 i = 0; i < k + more; i++) lockd[phys(v + i) - BASE] = 1;
		{ u64 o = ops; bool e = false; while (ops < o + 3 || !e) { tick(); e |= es == 0; } }
		if (w) {
			if (!one(4)) { for (u32 i = 8; i + 8 <= k; i += 8) { u32 x = phys(v + i); if (!(x & 7)) fq.push_back(x); } if (v & 7) for (u32 i = 8 - (v & 7); i + 8 <= k; i += 8) fq.push_back(phys(v + i)); while (!fq.empty()) tick(); ticks(30); }
			for (u32 i = 0; i < k; i++) data[p + i] = ref[phys(v + i) - BASE];
		} else for (u32 i = 0; i < k; i++) { u32 j = phys(v + i) - BASE; flux[j] = 1; ref[j] = data[p + i]; }
		if (verb) printf("%llu   %u bytes at %u, %x, page %x..%x, cut %d\n", (unsigned long long)now, k, p, v, phys(v), phys(v + k - 1), cut);
		if (cut && (one(2) || p + k == tot)) {
			std::map<u64, Bytes> was = good[id].ov; ncut++; if (w) idle(cut > 1);
			count(k + more); wr(3, 0x90);
			if (cut == 3) for (int i = 0; !(c->sd_ack & 0xBF) && i < 200000; i++) tick();
			ticks(rn(cut == 3 ? 20000 : k * 3 + 100));
			if (cut == 3 && one(2)) { for (int i = 0; !c->k_we && i < 20000; i++) tick(); ticks(rn(12)); }     // in a burst to DDR3
			if (cut == 1) { idle(true); chip(); if (!w) { ticks(100); for (u32 i = 0; i < k; i++) { u32 j = phys(v + i); flux[j - BASE] = 1; } } }
			else { idle(true); reset(); chip(); }
			nnear = 0; quiet(); if (cut == 1 && id < 4 && !asked[id]) usedm[id] = false, maybe[id] = true;     // too few bytes for a request
			for (u32 i = 0; i < k + more; i++) lockd[phys(v + i) - BASE] = 0;
			if (w) {
				for (u32 i = 0; i < n; i++) {
					Bytes o = good[id].blk(lba + i), g = img[id].blk(lba + i), x(data.begin() + i * 512, data.begin() + i * 512 + 512);
					if (g != o && (g != x || i * 512 + 512 > p + k)) FAIL("after a reset: block %u is neither old nor new", lba + i);
					if (g != o) good[id].ov[lba + i] = g;
				}
			} else if (cut == 1) {                               // each byte old or new: take what is there
				ticks(400); c->fl_req = 1; while (!c->fl_ack) tick(); c->fl_req = 0; while (c->fl_ack || c->busy) tick(); ticks(100);
				for (u32 i = 0; i < k; i++) { u32 a = phys(v + i); int m = peek(a >> 1); ref[a - BASE] = a & 1 ? m >> 8 : m; tw[a - BASE] = now; flux[a - BASE] = 0; l1[a >> 3 & 4095].v = false; }
			}
			memset(flux, 0, RS); idle(false); images(); return;
		}
		count(k + more); wr(3, 0x90); want(0x10);
		// all of it is there with the interrupt
		if (!w) for (u32 i = 0; i < k; i++) { u32 a = phys(v + i); L1 &l = l1[a >> 3 & 4095]; flux[a - BASE] = 0; tw[a - BASE] = now - 1; if (l.v && l.q == a >> 3 && u8(l.d >> 8 * (a & 7)) != ref[a - BASE]) FAIL("stale in the first level: %x", a); }
		if (tc != more || (st & 7) != (p + k < tot ? !w : 3)) FAIL("residual %u of %u, STAT %02x", tc, more, st);
		if (!w && one(2)) verify(v, k);
		for (u32 i = 0; i < k + more; i++) lockd[phys(v + i) - BASE] = 0;
		p += k; moved += k;
	}
	u8 r = status(); if (r && id < 4 && cdb[0] == 0x2A && cdb[1] & 8 && fbad[id]) { fbad[id] = false; r = 0; sense(id); if (key != 3 || asc != 0x0C) FAIL("sense %x %02x", key, asc); }
	if (r) FAIL("status %02x", r);
	if (w) for (u32 i = 0; i < n; i++) good[id].ov[lba + i] = Bytes(data.begin() + i * 512, data.begin() + i * 512 + 512);
	images(); if (one(3)) memory(false);
}
static void flush() { ticks(400); c->fl_req = 1; while (!c->fl_ack) tick(); c->fl_req = 0; while (c->fl_ack || c->busy) tick(); ticks(100); }
// another image comes during a command: GOOD only if the old image was read or
// written to the end; else unit attention, and the new image stays as it is
static void swap(int id) {
	bool w = !good[id].ro && one(2); u32 n = 1 + rn(40), l = rn(150), v = rn(1 << 22); char s[80]; snprintf(s, 80, "swap, %s %d: %u + %u", w ? "write" : "read", id, l, n); doing = s; if (verb) printf("%llu %s\n", (unsigned long long)now, s);
	quiet(); gone = one(2) ? 3 : 40; c->guard = one(2); bool hw = c->held; Img was = good[id], i; i.size = id == 0 && one(5) ? 0 : (200 + rn(900)) * 512; i.ro = was.ro; i.seed = rnd();
	mapall(v, n * 512); bus(1, 4, 1, !w, 15); idle(true); Bytes o(n * 512);
	for (u32 k = 0; k < n * 512; k++) o[k] = w ? ref[phys(v + k) - BASE] : was.blk(l + k / 512)[k % 512];
	sel(id, {u8(w ? 0x2A : 0x28), 0, 0, 0, u8(l >> 8), u8(l), 0, 0, u8(n), 0}, w ? 0 : 1);
	count(n * 512); wr(3, 0x90); u32 at = one(3) ? rn(3000) : rn(n * 512 * 8); bool put = false, ask = false; int rq = one(2) ? 1 + rn(3) : 0;   // or as the rq-th request comes
	for (u32 k = 0; !c->irq; k++) { if (rq) { at = ~0u; if (c->asks && !ask && !--rq) at = k; } ask = c->asks; if (k == at) { put = true; mq.push_back({id, i}); } if (k > 60000000) FAIL("no interrupt"); tick(); }
	gone = 40; want(0x10, 3); u8 r = status(); if (!put) mq.push_back({id, i}); quiet();
	guarded(id, hw, true); (r ? maybe : usedm)[id] = true;
	good[id] = i; for (auto &b : img[id].ov) FAIL("the new image was written, block %llu", (unsigned long long)b.first);
	if (r == 2) { nswap++; } else if (r) FAIL("status %02x", r);
	for (u32 b = 0; b < n && w; b++) {
		Bytes g = last[id].blk(l + b), x(o.begin() + b * 512, o.begin() + b * 512 + 512);
		if (g != x && (!r || g != was.blk(l + b))) FAIL("status %02x, block %u of the old image", r, l + b);
	}
	flush();
	if (!w) for (u32 k = 0; k < n * 512; k++) { u32 a = phys(v + k); int m = peek(a >> 1); u8 x = a & 1 ? m >> 8 : m; if (!r && x != o[k]) FAIL("GOOD, but byte %u is %02x, not %02x", k, x, o[k]); ref[a - BASE] = x; tw[a - BASE] = now; l1[a >> 3 & 4095].v = false; }
	idle(false);
	if (!i.size) { wr(4, id); wr(3, 1); wr(2, 0xC0); for (int k = 0; k < 6; k++) wr(2, 0); wr(3, 0x42); want(0x20); wr(3, 1); mount(id, (200 + rn(900)) * 512, false); }
	else if (r == 2) { sense(id); if (key != 6 || asc != 0x28) FAIL("sense %x %02x", key, asc); }
	sel(id, {0, 0, 0, 0, 0, 0}, 3); if (status() != 2) FAIL("a new image, no unit attention"); sense(id); if (key != 6 || asc != 0x28) FAIL("sense %x %02x", key, asc); ready(id);
}
// Main's disk code on a bad card. A transfer: its status, and what was read or
// is to be written in b
static bool stay;       // the CPU and the other device leave the memory as it is
static u8 xfer(int id, bool w, u32 l, u32 n, Bytes &b, bool fua = false, bool lng = false, bool keep = false) {	// keep: from where the last one was
	static u32 v; quiet(); if (!keep) { v = rn(1 << 22); mapall(v, n * 512); } bus(1, 0, 1, v, 15); bus(1, 4, 1, !w, 15); idle(true); b.resize(n * 512); if (w) for (u32 k = 0; k < n * 512; k++) b[k] = ref[phys(v + k) - BASE];
	sel(id, {u8(lng ? w ? 0x3F : 0x3E : w ? 0x2A : 0x28), u8(fua ? 8 : 0), 0, 0, u8(l >> 8), u8(l), 0, u8(lng ? 2 : 0), u8(lng ? 0 : n), 0}, -1); if ((st & 7) != !w) { u8 r = status(); sense(id); if (!stay) idle(false); b.clear(); if (r != 2 || key != 3) FAIL("status %02x, sense %x %02x", r, key, asc); return r; } count(n * 512); wr(3, 0x90); want(0x10, 3); u32 got = n * 512 - tc; u8 r = status(); if (r) sense(id); usedm[id] = true; flush();
	if (!w) for (u32 k = 0; k < n * 512; k++) { u32 a = phys(v + k); int m = peek(a >> 1); u8 x = a & 1 ? m >> 8 : m; b[k] = x; if (k >= got && x != ref[a - BASE]) FAIL("byte %u written, %u read", k, got); ref[a - BASE] = x; tw[a - BASE] = now; l1[a >> 3 & 4095].v = false; }
	if (!w) b.resize(got); if (!stay) idle(false); if (r && (r != 2 || key != 3)) FAIL("status %02x, sense %x %02x", r, key, asc); return r;
}
static u8 syncc(int id) { maybe[id] = true; sel(id, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 3); u8 r = status(); if (r) { sense(id); if (key != 3 || asc != 0x0C) FAIL("sense %x %02x", key, asc); } return r; }
static void rdall(int id, u32 l, u32 n) { Bytes b; if (xfer(id, false, l, n, b)) FAIL("block %u: a read fails, %x %02x", l, key, asc); for (u32 i = 0; i < n; i++) if (Bytes(b.begin() + i * 512, b.begin() + i * 512 + 512) != good[id].blk(l + i)) FAIL("block %u read wrong", l + i); }
static u8 wrsome(int id, u32 l, u32 n, bool fua) {
	Bytes b, g; u8 r = xfer(id, true, l, n, b, fua); if (r && asc != 0x0C) FAIL("a write's sense %x %02x", key, asc);
	if (r) { nheld++; if (xfer(id, false, l, n, g)) FAIL("a refused write's blocks can't be read"); }          // each old or new: it has to stay so
	for (u32 i = 0; i < n; i++) { Bytes x(b.begin() + i * 512, b.begin() + i * 512 + 512); if (r) { Bytes y(g.begin() + i * 512, g.begin() + i * 512 + 512); if (y != x && y != good[id].blk(l + i)) FAIL("block %u is neither old nor new", l + i); if (y == x) good[id].ov[l + i] = x; } else good[id].ov[l + i] = x; }
	return r;
}
// READ LONG and WRITE LONG. With Main's own code that knows them the block goes bad
// until it is written, or another image comes; with any other nothing is written
static u32 nlong, nmark;
static void longs(int k) {
	int id = 0; bool knows = real && mode && dkm_marks(); u32 bk = good[id].size / 512, l = one(4) ? 0 : one(4) ? bk - 1 : rn(bk); char s[80]; snprintf(s, 80, "long, block %u, %d", l, k); doing = s; if (verb) printf("%llu %s\n", (unsigned long long)now, s);
	quiet(); long had = std::max(528l, dkm_meta(id)); Bytes b, was = good[id].blk(l), g; nlong++;      // had: marks of an image before stay
	auto rdlong = [&](const Bytes &x) { if (xfer(id, false, l, 1, b, false, true)) FAIL("READ LONG: %x %02x", key, asc); if (b != x) FAIL("READ LONG: other data"); };
	if (k & 1) { if (wrsome(id, l, 1, false)) FAIL("a write"); was = good[id].blk(l); }     // it is in Main's buffer
	stay = true; rdlong(was); stay = false; u8 r = xfer(id, true, l, 1, g, false, true, true); if (r != (knows ? 0 : 2) || !g.empty() && g != was) FAIL("WRITE LONG of the same data: status %02x", r); r = xfer(id, true, l, 1, g, false, true);
	if (!knows) { if (!r || asc != 0x0C) FAIL("WRITE LONG: status %02x, %02x", r, asc); rdall(id, l, 1); rdlong(was); if (syncc(id) && mode && !real) fbad[id] = false; images(); return; }
	if (r) FAIL("WRITE LONG: %x %02x", key, asc); good[id].ov[l] = g; nmark++; images(); if (img[id].blk(l) != g) FAIL("GOOD, and not on the card"); if (dkm_meta(id) < 536) FAIL("no file of marks");
	for (int i = 0; i < 2; i++) { u32 at = l > 9 ? l - rn(9) : 0; if (!xfer(id, false, at, std::min(l - at + 5, bk - at), b) || asc != 0x11) FAIL("a bad block reads"); rdlong(g); if (l) rdall(id, l - 1, 1); if (l + 1 < bk) rdall(id, l + 1, 1); if (k & 2) { idle(true); reset(); chip(); quiet(); } }
	if (k % 5 == 4) { mount(id, (200 + rn(900)) * 512ull, false); ready(id); bk = good[id].size / 512; if (dkm_meta(id) < 536) FAIL("the file of marks is gone"); for (u32 i = 0; i < bk; i += 100) rdall(id, i, std::min(100u, bk - i)); return; }
	stay = true; rdlong(g); stay = false; if (xfer(id, true, l, 1, b, one(2), false, !(k & 4))) FAIL("a write to a bad block: %x %02x", key, asc); if (!(k & 4) && b != g) FAIL("other data written"); good[id].ov[l] = b; rdall(id, l, 1); if (syncc(id)) FAIL("a flush"); images(); if (dkm_meta(id) > had) FAIL("%ld bytes of marks left", dkm_meta(id));
}
static void fault(int k) {
	static const char *nm[] = {"card full, room again", "card full, new image", "card full, room again, new image", "bad for writes", "bad for syncs", "bad for reads", "a reset in an error"};
	doing = nm[k]; if (verb) printf("%llu %s\n", (unsigned long long)now, nm[k]); int id = 0; quiet(); images(); nfault++; u32 i0 = ninfo; u32 bk = good[id].size / 512; auto at = [&](u32 n) { return rn(bk - n); }; Bytes b; bool told = false;
	auto set = [&](int rm, int w, int s, int r) { std::lock_guard<std::mutex> g(card); sick = id; room = rm; badw = w; bads = s; badr = r; };
	if (syncc(id)) FAIL("an error before any");
	if (k == 5) {
		u32 x = rn(bk), l = x > 30 ? x - rn(30) : 0, n = std::min(bk - l, x - l + 1 + rn(9)); set(-1, 0, 0, x); for (int i = 0; i < 2; i++) { u8 r = xfer(id, false, l, n, b); if (r != 2 || asc != 0x11) FAIL("status %02x, sense %x %02x", r, key, asc); if (b.size() > (x - l) * 512) FAIL("%zu bytes, bad after %u", b.size(), (x - l) * 512); for (u32 j = 0; j < b.size(); j++) if (b[j] != good[id].blk(l + j / 512)[j % 512]) FAIL("byte %u wrong", j); }
		if (x + 8 < bk) rdall(id, x + 1, 5); if (syncc(id)) FAIL("a read's error is kept"); if (wrsome(id, at(5), 5, false)) FAIL("a read's error is kept"); set(-1, 0, 0, -1); rdall(id, l, n); images(); return;
	}
	set(k < 3 || k == 6 ? rn(3) * rn(20) : -1, k == 3, k == 4, -1);
	for (int i = 0; i < 12; i++) {
		u32 n = 1 + rn(20); u8 r = wrsome(id, at(n), n, one(6)); if (told && !r) FAIL("a write taken, the error stands"); told |= r != 0;
		if (one(3)) { n = 1 + rn(20); rdall(id, at(n), n); } if (one(3)) { r = syncc(id); if (told && !r) FAIL("the disk is not good"); told |= r != 0; } if (one(3)) rw(1, one(2), rn(5000), 1 + rn(20), true);
		if (k == 6 && i == 6) { idle(true); reset(); chip(); quiet(); }
	}
	for (int i = 0; !told; i++) { if (i > 9) FAIL("no error"); told = wrsome(id, at(20), 20, true); }
	if (!syncc(id)) FAIL("the disk is not good"); if (!wrsome(id, at(9), 9, false)) FAIL("a write taken, the error stands"); if (!syncc(id)) FAIL("the disk is not good"); quiet();
	if (ninfo != i0 + 1 || itext.find(k == 3 || k == 4 ? "Input/output" : "No space") == std::string::npos) FAIL("%u messages, the last: %s", ninfo - i0, itext.c_str());
	if (k != 1) set(-1, 0, 0, -1);
	if (k == 4) for (int i = 0; i < 3; i++) { if (!syncc(id) || !wrsome(id, at(9), 9, false)) FAIL("a sync's error is forgotten"); ticks(rn(100000)); }
	if (k == 1 || k == 2 || k == 4) {
		Img was = good[id]; mount(id, (200 + rn(900)) * 512ull, false); set(-1, 0, 0, -1); ready(id); if (k != 1) for (auto &x : was.ov) if (last[id].blk(x.first) != x.second) FAIL("block %llu is not on the old image", (unsigned long long)x.first); bk = good[id].size / 512;
	} else if (one(2)) { ticks(600 * 1000 * 2); quiet(); if (dkm_held(id)) FAIL("not tried again"); }
	if (syncc(id)) FAIL("the disk is good again"); images(); for (int i = 0; i < 4; i++) { u32 n = 1 + rn(20); if (wrsome(id, at(n), n, one(2))) FAIL("the disk is good again"); rdall(id, at(n), n); } images(); if (ninfo != i0 + 1) FAIL("a second message");
}
// a command that Main carries out; another disc may come in the middle of it
static void cdcom(bool sw) {
	static const u8 ops[] = {0x43, 0x43, 0x42, 0x48, 0x48, 0x4B, 0x1B}; u8 op = ops[rn(7)]; Bytes b(op == 0x1B ? 6 : 10); b[0] = op; u32 al = op == 0x43 && one(2) ? rn(400) : 324;
	if (op == 0x48) b[8] = 1 + rn(9); else if (b.size() > 6) { b[7] = al >> 8; b[8] = al; }
	u8 cb[10] = {op}; u32 n = cdm ? std::min(cdlen(cb), al) : 0, v = rn(1 << 22); char s[60]; snprintf(s, 60, "CD command %02x%s", op, sw ? ", new disc" : ""); doing = s; if (verb) printf("%llu %s\n", (unsigned long long)now, s);
	quiet(); Img was = good[4], i = was; if (sw) { i.size = (300000 + rn(900)) * 512; i.seed = rnd(); }
	mapall(v, 512); bus(1, 4, 1, 1, 15); idle(true); u32 at = one(2) ? rn(3000) : rn(30000); bool put = !sw; u64 t0 = now;
	auto look = [&] { if (!put && now - t0 > at * 2) { put = true; mq.push_back({4, i}); } };
	wr(4, 4); wr(3, 1); wr(2, 0xC0); for (u8 x : b) wr(2, x); wr(3, 0x42); for (u32 k = 0; !c->irq; k++) { look(); if (k > 60000000) FAIL("no interrupt"); tick(); } want(0x18);
	int p = st & 7; if (p != 3 && (p != 1 || !n)) FAIL("phase %d", p);
	if (!sw && n && p != 1) FAIL("no data");
	if (p == 1) { count(n); wr(3, 0x90); while (!c->irq) { look(); tick(); } want(0x10, 3); if (tc) FAIL("residual %u", tc); }
	u8 r = status(); if (!put) mq.push_back({4, i}); quiet(); good[4] = i;
	if (r) sense(4); bool ua = r && sw && key == 6 && asc == 0x28; ncdswap += ua;
	if (!ua && r != (cdm || op == 0x1B ? 0 : 2)) FAIL("status %02x, sense %x %02x", r, key, asc);
	if (!ua && r && (key != 5 || asc != 0x20)) FAIL("sense %x %02x", key, asc);
	ticks(400); c->fl_req = 1; while (!c->fl_ack) tick(); c->fl_req = 0; while (c->fl_ack || c->busy) tick(); ticks(100);
	if (p == 1) for (u32 k = 0; k < n; k++) { u32 a = phys(v + k); int m = peek(a >> 1); u8 x = a & 1 ? m >> 8 : m; if (!r && x != cdat(cseq, k)) FAIL("GOOD, but byte %u is %02x, not %02x", k, x, cdat(cseq, k)); ref[a - BASE] = x; tw[a - BASE] = now; l1[a >> 3 & 4095].v = false; }
	idle(false);
	if (sw) { cskip = true; sel(4, {0, 0, 0, 0, 0, 0}, 3); if (status() != 2) { if (!ua) FAIL("a new disc, no unit attention"); } else { sense(4); if (key != 6 || asc != 0x28) FAIL("sense %x %02x", key, asc); } ready(4); }
}
static void mount(int id, u64 size, bool ro) { quiet(); c->guard = one(2); bool hw = c->held; Img i; i.size = size; i.ro = ro; i.seed = rnd(); good[id] = i; mq.push_back({id, i}); while (!mq.empty()) tick(); quiet(); guarded(id, hw, false); }

// the rate of transfers of 4, 8 and 64 KB, one command after the other
static void rates() {
	doing = "rates"; idle(true); quiet();
	for (int w = 0; w < 2; w++) for (u32 k : {8, 16, 128}) {
		u64 t0 = now, run = 0, by = 0; int reps = k == 128 ? 2 : 6; u32 v = 0;
		for (int r = 0; r < reps; r++) {
			mapall(v, k * 512); bus(1, 4, 1, !w, 15); u32 l = r * k; if (!perf) vwait = 0; perf = true;
			sel(1, {u8(w ? 0x2A : 0x28), 0, 0, 0, u8(l >> 8), u8(l), 0, 0, u8(k), 0}, w ? 0 : 1);
			count(k * 512); wr(3, 0x90); while (!c->irq) { tick(); run += c->s_run; by += c->s_step; } want(0x10, 3); if (status()) FAIL("status");
		}
		printf("%s %2u KB: %.2f MB/s; DMA alone %.2f MB/s\n", w ? "write" : "read ", k / 2, reps * k * 512 / ((now - t0) * 0.01), by / (run * 0.02));
	}
	printf("the picture waited %llu clocks at most\n", (unsigned long long)vwait); perf = false;
}

#include "bootdrv.h"
static bool req1() { return c->rq1; }
static void clr1() { c->rq_clr = 1; tick(); c->rq_clr = 0; }
static bool unread() { return c->irq; }
static void bfore(u32 v, u32 n) {}
static void bafter(u32 v, u32 n, const Bytes *want) {
	if (!want) return;
	flush(); for (u32 i = 0; i < n; i++) { u32 a = phys(v + i); u8 b = peek(a >> 1) >> (a & 1) * 8; if (b != (*want)[i]) FAIL("byte %u of %u is %02x, not %02x", i, n, b, (*want)[i]); }
}
static u32 bsize(int id) { return good[id].size / 512; }
static Bytes bblk(int id, u32 b) { return good[id].blk(b); }
static void bbus() {}
static void bstall(u32 n) {}
static void bquiet() { quiet(); }
static void bstart() { quiet(); idle(true); chip(); clr1(); }
static void bend() {
	chip(); quiet(); flush(); nnear = 0;
	for (u32 i = 0; i < RS; i += 2) { int v = peek((BASE + i) >> 1); ref[i] = v; ref[i + 1] = v >> 8; tw[i] = tw[i + 1] = now; }
	for (L1 &l : l1) l.v = false;
	memset(maybe, 1, 4);     // the driver has read some of them
	idle(false); for (int i : {0, 1, 2, 4, 7}) ready(i);
}
int main(int argc, char **argv) {
	Verilated::commandArgs(argc, argv);
	auto num = [](const char *n, u64 d) { const char *v = Verilated::commandArgsPlusMatch(n); return v && *v ? strtoull(v + strlen(n) + 2, 0, 0) : d; };
	u64 seed = num("seed", 1), n = num("n", 60), nsw = num("swap", 8); verb = *Verilated::commandArgsPlusMatch("v"); rs = seed * 0x9E3779B97F4A7C15ull | 1; for (int i = 0; i < 9; i++) rnd(); setvbuf(stdout, 0, _IOLBF, 0);
	Verilated::randReset(2); Verilated::randSeed(seed + 1); c = new Vfull_tb;
	c->clk = c->clk50 = c->ph = c->go_chip = c->go_adr = c->go_map = c->io_strobe = c->io_enable = c->nv_rd = c->nv_wr = c->guard = c->e_stb = c->s_valid = c->dm_req = c->im_req = c->o_stb = c->fl_req = c->v_rd = c->x_rd = c->x_we = c->q_rdy = c->q_busy = c->rq_clr = 0; c->eval(); svSetScope(svGetScopeFromName("TOP.full_tb"));
	for (u32 a = 0; a < TOP; a += 2) poke(a >> 1, pat(a) | pat(a + 1) << 8);
	for (u32 i = 0; i < RS; i++) ref[i] = pat(BASE + i);
	mode = num("main", 2); newm = mode && num("new", seed & 1); real = num("real", 0); wmode = mode; if (real) { mode = !!mode; newm = false; }
#ifndef DISK_MAIN
	if (real) FAIL("built without Main's code");
#endif
	 cdm = num("cd", !one(4)); static const int dl[] = {4, 12, 60}; dlat = dl[rn(3)]; for (u64 &x : dk) x = (u64)rnd() << 32 | rnd();
	cpuco.start(cpu); hostco.start(host); halt = true;
	c->rst = c->mrst = 1; ticks(20); c->mrst = 0; while (!c->ready) tick(); c->rst = 0; while (!c->s_ready) tick(); ticks(3000);
	static const int lat[] = {50, 2000, 20000}, gap[] = {1, 20, 300}; hlat = lat[rn(3)]; cpug = gap[rn(3)]; ethg = gap[rn(3)] * 2;
	mount(0, (700 + rn(500)) * 512ull + (one(2) ? rn(512) : 0), false); mount(1, 734003200, false); mount(2, 300 * 512, true); mount(4, 650309632, true); mount(7, 1474560, one(2));
	chip(); idle(false); for (int i : {0, 1, 2, 4, 7}) ready(i);
	if (*Verilated::commandArgsPlusMatch("perf")) { pcopy = num("copy", pcopy); pto = num("to", pto); pfrom = num("from", pfrom); ppoll = num("poll", ppoll); rates(); _exit(0); }
	if (u64 k = num("boot", 0)) { bv = verb; boots(k); printf("%d boots, %d tries wrong, %llu clocks\n", nboot, nwrong, (unsigned long long)now); fflush(stdout); _exit(0); }
	for (u64 i = 0; i < n; i++) {
		if (one(25)) { mount(0, (200 + rn(900)) * 512ull + rn(512), false); ready(0); }
		if (one(5)) cdcom(one(4));
		if (one(nsw)) swap(one(3) ? 7 : one(4) ? 4 : 0);
		if (i % 20 == 5) boots(4);
		if (real && mode && dkm_errors() && i % 6 == 3) fault((seed * 3 + i / 6) % 7);
		if (i % 8 == 6) longs(seed + i / 8);
		if (one(15)) { hlat = lat[rn(3)]; cpug = gap[rn(3)]; ethg = gap[rn(3)] * 2; }
		int id = one(2) ? 0 : one(3) ? 4 : one(4) ? 2 : one(3) ? 7 : 1; u32 bk = good[id].size / 512, k = one(40) ? 128 + rn(130) : one(3) ? 1 + rn(40) : 1 + rn(9);
		static u32 prev[8]; u32 l = one(4) ? prev[id] : id == 1 && one(3) ? (one(2) ? 0x1FFFF0 : 0x10000 * (1 + rn(20))) - rn(20) : one(6) ? bk - rn(k + 2) : rn(bk);
		if (one(40)) k = 0; bool w = id == 4 ? one(9) : one(2);
		rw(id, w, l, k, l + k > 0x1FFFFF || one(2)); prev[id] = one(2) ? l + k : l > 8 ? l - rn(8) : l;       // go on, or back over it
	}
	doing = "end"; quiet(); memory(true); images();
	printf("seed %llu: %llu commands, %llu bytes, %llu refused, %llu cut off, %llu swaps seen; image %llu reads (%llu from Main's buffer), %llu writes; CPU %llu loads, %llu stores, other DMA %llu; %llu clocks\n", (unsigned long long)seed, (unsigned long long)done, (unsigned long long)moved,
	       (unsigned long long)nrej, (unsigned long long)ncut, (unsigned long long)nswap, (unsigned long long)nrd, (unsigned long long)nahead, (unsigned long long)nwr, (unsigned long long)nld, (unsigned long long)nst, (unsigned long long)neth, (unsigned long long)now);
	printf("   CD: Main %s audio, %llu commands for it, %llu new discs seen in them, %llu samples\n", cdm ? "with" : "without", (unsigned long long)ncd, (unsigned long long)ncdswap, (unsigned long long)nsmp);
	printf("   disks: %llu requests through DDR3, %llu flushed, %llu of all lanes with words, Main gone in %llu; the picture waited %llu clocks at most\n", (unsigned long long)ndk, (unsigned long long)nflu, (unsigned long long)nword, (unsigned long long)ngone, (unsigned long long)vwait);
	printf("   error replies: %s; %llu requests for them, %llu acknowledged\n", newm || real && dkm_errors() ? "yes" : "no", (unsigned long long)ncap, (unsigned long long)nack);
	if (real) printf("   Main's own disk code, %s error replies: %u times a bad card, %u writes refused\n", dkm_errors() ? "with" : "without", nfault, nheld);
	printf("   long: %u, %u blocks marked\n", nlong, nmark); if (n > 6 && (!nlong || real && mode && dkm_marks() && !nmark)) FAIL("no long commands"); dkm_end();
	if (mode == 1 ? !ndk : !mode && ndk) FAIL("the wrong way");
	fflush(stdout); _exit(0);
}
