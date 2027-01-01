// tb_scsi.cpp - ka49_scsi against a model of memory, map and drives.
//   Vka49_scsi [+seed=N] [+n=COMMANDS] [+v] [+new=0-1] [+only=1-8]
// new: a Main with error replies (else odd seeds). only: 1-5 one case of swaps.h, with +kind=0-10 of the first; 6 errors.h, with +kind=0-14; 7 longs.h, with +kind=0-9; 8 senses.h
// A driver selects, follows the phases and transfers in random pieces; what
// came, what is in memory and in the images, the residuals, status and sense
// must agree with the model. Map errors, resets, aborts, new images and stray
// commands come in between. The CD's discs are ISO, raw, cue and CHD files, read
// by Main's own CD module, or by a Main without it.
// Exit 0: all agreed.
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <string>
#include <functional>
#include <vector>
#include "Vka49_scsi.h"
#include "Vka49_scsi___024root.h"
#include "verilated.h"
#include <unistd.h>
typedef uint8_t u8; typedef uint32_t u32; typedef uint64_t u64; typedef std::vector<u8> Bytes;
#include <algorithm>
static Vka49_scsi *t; static u64 cyc; static bool verb; static std::string doing;
static u64 rs;
static u32 rnd() { rs ^= rs << 13; rs ^= rs >> 7; rs ^= rs << 17; return rs >> 16; }
static u32 rn(u32 n) { return rnd() % n; }
static bool one(u32 n) { return rn(n) == 0; }
#define FAIL(...) do { printf("FAIL %llu [%s]: ", (unsigned long long)cyc, doing.c_str()); printf(__VA_ARGS__); printf("\n"); exit(1); } while (0)

// ---------------------------------------------------------------- memory
static const u32 MB = 1 << 19;              // present memory; beyond it: err
static u8 mem[MB], ref[MB];
static u32 mp[8192];
static int mlat, mslow = 3, ms0;
static bool mbusy, mwas, mw0;
static u32 ma0, md0, nerr;
static void memory() {
	bool stb = t->d_stb;
	if (mwas && stb) FAIL("strobe not dropped after ack");
	mwas = false; t->d_ack = 0; t->d_err = rnd() & 1; t->d_rdat = rnd();
	if (!stb) { if (mbusy && !t->rst) FAIL("strobe dropped without ack"); mbusy = false; return; }
	if (!mbusy) { mbusy = true; mlat = one(8) ? rn(60) : rn(mslow); ma0 = t->d_adr; md0 = t->d_dat; mw0 = t->d_we; ms0 = t->d_sel; }
	if (ma0 != t->d_adr || mw0 != t->d_we || ms0 != t->d_sel || (mw0 && md0 != t->d_dat)) FAIL("DMA request changed");
	if (mlat-- > 0) return;
	mbusy = false; mwas = true; t->d_ack = 1; t->d_err = 0;
	if (ma0 & 3) FAIL("DMA address %x", ma0);
	if (ma0 >= MB) { t->d_err = 1; return; }
	if (mw0) {
		if (!ms0) FAIL("empty write");
		for (int i = 0; i < 4; i++) if (ms0 >> i & 1) mem[ma0 + i] = md0 >> (8 * i);
	} else memcpy(&t->d_rdat, mem + ma0, 4);
}

// ---------------------------------------------------------------- images
struct Unit { Bytes img, want; bool ro = false, ua = false, ub = false, inv = false; u8 key = 0, asc = 0, q = 0; u32 info = 0; } un[8];
static bool bs2k, hwr;
static int hs, hid, hn, hi, hwait, hslow = 200;
static u32 hl;
static u64 nsd, ndk; static bool hplr, hold;        // hplr: the player's request, not a drive's
// the disks' blocks in DDR3: 0 the reply, 1 the request, 512 on the data
static u64 dk[1024], ring[1 << 17]; static bool viaddr;      // ring: the CD's, from word 40000
static u32 nrqw;
static u64 &ddrw(u32 a) { if (a >= 1024 && a >> 17 != 2) FAIL("word %x of DDR3", a); return a < 1024 ? dk[a] : ring[a & 0x1FFFF]; }
static void ddr() {
	static int left, wleft, lat; static u32 a; static bool rd, we; static u64 di; static u32 ad, bc;
	if (!t->dk_busy) {
		if (we) {
			if (!wleft) { a = ad; wleft = bc; }
			if (a < 1024 && (t->sd_rd | t->sd_wr | t->sd_ack) & 0xEF) FAIL("DDR3 written under a request");
			if (a > 1 && a < 512) FAIL("word %u of DDR3 written", a);
			if (a == 1) { nrqw++; if (di >> 42 & 1) FAIL("DDR3: a request of ID %d", int(di >> 40 & 7)); }
			ddrw(a++) = di; wleft--;
		} else if (rd) { a = ad; left = bc; lat = 3 + rn(20); }
	}
	t->dk_dout_ready = 0; t->dk_dout = (u64)rnd() << 32 | rnd();
	if (left && --lat < 0 && !one(6)) { t->dk_dout_ready = 1; t->dk_dout = ddrw(a++); left--; }
	t->dk_busy = left || one(5); t->eval();
	rd = t->dk_rd; we = t->dk_we; di = t->dk_din; ad = t->dk_addr; bc = t->dk_burst;
}
// Main's CD module
#ifdef CD_MAIN
u64 cdm_mount(const char *); void cdm_request(int, u32, int); extern u8 cdm_block[];
#else
static u64 cdm_mount(const char *) { return 0; } static void cdm_request(int, u32, int) {} static u8 cdm_block[1];
#endif
static u8 seen[512]; static u32 ncmd; static bool dec; static bool pold; static std::function<void()> oncmd; static void cdserve(); static u8 cdput(int i);
// from request sfrom on the host is busy until suntil: no ack, or the ack up without data
static u64 sfrom = ~0ull, suntil; static bool sheld; static bool plays();
static bool stuck() { return nsd >= sfrom && cyc < suntil; }
// flushes by disk: served, a write since then, one that failed and is not told yet
static u32 nfl[4], nodd, nflc; static bool dirty[4], fe[4], restart; static u64 before;     // restart: the next request gets the answer to the last flush
static int fforce = -1;
// a Main with error replies, by disk: write errors so far, those told by a reply, those acknowledged;
// how: 0 words, 1 done, 2 E5, 3 E6, 4 no answer. calm: no random trouble; mute: no answer to the next; older: it gets the E5 of the request before; stand: written data that the card does not take, reads go on; rfail, wfail: at which request
static bool nmain[4], calm, mute, older, stand[4]; static u32 ec[4], er[4], ek[4]; static int rfail = -1, wfail = -1; struct Rq { int id; u64 w; int how; }; static std::vector<Rq> rql;
// READ LONG and WRITE LONG: lmain, Main knows marks (bads: those it has); lkeep: it can store them. Else each WRITE LONG fails
static bool lmain, lkeep; static std::map<u32, bool> bads[4]; static u32 nlong;
static bool isbad(int id, u32 l, u32 n) { for (u32 i = l; i < l + n; i++) if (bads[id].count(i)) return true; return false; }
// another image at clock swapat, or soon after request swapreq stands; Main does one thing at a time
// swsize: the size it tells, 0 the true one
static u64 swapat = ~0ull, swapreq = ~0ull, swapped, swsize; static int swid; static Bytes swnew, swold;
static void swap() {
	if (nsd == swapreq && (t->sd_rd | t->sd_wr) & 1 << swid) { swapreq = ~0ull; swapat = cyc + rn(60); }
	if (cyc < swapat || hs > 1) return;
	swapat = ~0ull; swapped = cyc; hs = 0; Unit &u = un[swid]; swold = u.img; u.img = u.want = swnew; u.ro = false; if (swid < 4) bads[swid].clear();
	t->img_size = swsize ? swsize : swnew.size(); t->img_readonly = 0; t->img_mounted = 1 << swid;
}
static void host() {
	t->sd_buff_wr = 0; t->img_mounted = 0; swap(); if (cyc < swapped + 20 && swapped) return;
	if (stuck() && (sheld ? nsd > sfrom && hs >= 2 : hs < 2)) return;
	if (hold && hs < 2) return;
	switch (hs) {
	case 0: {
		u32 r = t->sd_rd | t->sd_wr;
		if (!r) return;
		if (u32 d = r & 0xEF; d & (d - 1) || t->sd_rd & t->sd_wr) FAIL("two requests");
		hid = r & 16 && (r == 16 || one(2)) ? 4 : __builtin_ctz(r & 0xEF); hwr = t->sd_wr >> hid & 1; hwait = 1 + rn(hslow) + (one(60) ? rn(300000) : 0); hs = 1; return; }
	case 1: {
		if (--hwait) return;
		if (!((t->sd_rd | t->sd_wr) >> hid & 1)) FAIL("request dropped");
		hl = hid == 4 ? t->cd_lba : t->sd_lba; hn = ((hid == 4 ? t->cd_blk_cnt : t->sd_blk_cnt) + 1) * 512; hi = 0; hs = 2; hwait = 3; hplr = hid == 4 && hl >> 20 >= 8 && hl < 0xF00000; nsd += !hplr; if (verb) printf("%llu %s %d: %u, %u bytes\n", (unsigned long long)cyc, hwr ? "write" : "read", hid, hl, hn);
		if (hid == 4) cdserve();
		if (hn > 4096) FAIL("block count");
		t->sd_ack = 1 << hid; t->sd_buff_addr = 0;
		if (!calm && one(20)) viaddr = !viaddr;
		if (hid < 4 && hwr) dirty[hid] = true;
		if (hid < 4) rql.push_back({hid, dk[1], 0}); if (rql.size() > 4000) rql.clear();
		if (hid < 4 && older) { older = false; dk[0] = (dk[1] ^ 0x30ull << 56) - (1ull << 48); rql.back().how = 4; nsd--; hs = 4; hwait = 2; return; }
		if (hid < 4 && mute) { mute = false; dk[0] = 0; rql.back().how = 4; nsd--; hs = 4; hwait = 2; return; }
		if (hid < 4 && !calm && (one(25) || restart) && !stuck()) {          // Main starts anew, or a reply to the request before
			if (int k = restart ? 0 : rn(5)) dk[0] = k == 1 ? dk[1] - (1ull << 48) : k == 2 ? (dk[1] ^ 1ull << 49) | 0xD5ull << 56 : k == 3 ? 0 : dk[0]; else dk[0] = before;
			restart = false; nodd++; nsd--; hs = 4; hwait = 2; return; }
		bool nw = hid < 4 && nmain[hid], cp = nw && dk[1] >> 45 & 1; u64 rq = dk[1] & ~(255ull << 48 | (nw ? 3ull << 45 : 0)); auto how = [](int k) { if (rql.size()) rql.back().how = k; };
		if (cp && dk[1] >> 46 & 1) ek[hid] = er[hid];
		if (hid < 4 && dk[1] >> 56 == 0xD5 && dk[1] >> 43 & 1) {
			int op = dk[1] >> 38 & 3; u8 *b = (u8 *)&dk[512]; Bytes &im = un[hid].img; bool out = op == 3; nlong++;
			if (hwr) FAIL("a long request as a write"); if (op != 1 && !out || u32(dk[1]) != hl || hn != 512 || (dk[1] >> 40 & 7) != hid || (dk[1] >> 44 & 1) != out) FAIL("long: %016llx", (unsigned long long)dk[1]);
			if (nw && lmain) {
				ndk++; hs = 4; hwait = 2; auto err = [&](int k, u64 x) { how(k); dk[0] = dk[1] ^ x << 56; };
				if (out && calm && cp && (ec[hid] > ek[hid] || stand[hid])) { er[hid] = ec[hid]; err(3, 0x33); return; }
				if (hl * 512ull + 512 > im.size() || out && (un[hid].ro || !lkeep) || !out && !rfail--) { err(2, 0x30); return; }
				if (rfail < -1) rfail = -1;
				if (!out) memcpy(b, &im[hl * 512], 512); else if (memcmp(b, &im[hl * 512], 512)) { memcpy(&im[hl * 512], b, 512); bads[hid][hl] = true; }
				how(1); dk[0] = dk[1]; return;
			}
			return;
		}
		if (hid < 4 && !hwr && rq == (0xD5ull << 56 | (u64)hid << 40 | 0xC0ull << 32)) {
			if (hl || hn != 512) FAIL("flush of %u, %d bytes", hl, hn);
			nfl[hid]++; dirty[hid] = false; before = dk[1];
			if (viaddr || nw) { bool e = fforce < 0 ? one(5) : fforce; if (fforce > 0) fforce = 0; if (cp) { ec[hid] += e; e = ec[hid] > ek[hid] || stand[hid]; er[hid] = ec[hid]; } fe[hid] |= e; how(e ? 2 : 1); dk[0] = e ? dk[1] ^ 0x30ull << 56 : dk[1]; hs = 4; hwait = 2; return; }
		}
		if (hid < 4 && (viaddr || nw) && rq == (0xD5ull << 56 | (u64)hid << 40 | (hwr ? 0x1080ull : 0x40ull) << 32 | (u64)(hn / 512 - 1) << 32 | hl)) {
			u64 sz = un[hid].img.size(); u8 *b = (u8 *)&dk[512]; ndk++; how(1); hs = 4; hwait = 2;
			if (hwr) for (u32 i = 0; i < hn / 512; i++) bads[hid].erase(hl + i); if (cp && !hwr && (isbad(hid, hl, hn / 512) || !rfail--)) { how(2); for (int i = 0; i < hn; i++) b[i] = rnd(); dk[0] = dk[1] ^ 0x30ull << 56; return; }
			if (cp) { if (rfail < -1) rfail = -1; if (!wfail--) ec[hid]++; if (wfail < -1) wfail = -1; }
			if (cp && (ec[hid] > ek[hid] || hwr && stand[hid])) {
				if (calm) { er[hid] = ec[hid]; how(3); dk[0] = dk[1] ^ 0x33ull << 56; return; }
				if (!fe[hid]) FAIL("an error told, not acknowledged");
			}
			for (int i = 0; i < hn; i++) {
				u64 at = hl * 512ull + i;
				if (hwr) { if (at >= (sz + 511) / 512 * 512 || un[hid].ro) FAIL("write outside the image"); if (at < sz) un[hid].img[at] = b[i]; }
				else b[i] = at < sz ? un[hid].img[at] : 0;
			}
			dk[0] = dk[1]; return;
		}
		if (cp && dk[1] >> 56 == 0xD5 && (dk[1] >> 40 & 7) == hid && u32(dk[1]) == hl) FAIL("words from a Main with error replies");
		return; }
	case 2:
		if (--hwait) return;
		hwait = 2 + rn(3);
		if (hwr) {
			if (hid == 4) { cdm_block[dec ? hi : 0] = t->sd_buff_din; if (hi < 512) seen[hi] = t->sd_buff_din; if (++hi == hn) { ncmd++; if (oncmd) { auto f = oncmd; oncmd = nullptr; f(); } if (dec) cdm_request(2, hl, hn); hs = 4; hwait = 5 + rn(20); } t->sd_buff_addr = hi; return; }
			u64 at = hl * 512ull + hi, sz = un[hid].img.size();
			if (at >= (sz + 511) / 512 * 512 || un[hid].ro) FAIL("write outside the image");
			if (at < sz) un[hid].img[at] = t->sd_buff_din;
			if (++hi == hn) { hs = 4; hwait = 5 + rn(20); } t->sd_buff_addr = hi;
			return;
		}
		t->sd_buff_addr = hi; t->sd_buff_dout = hid == 4 ? cdput(hi) : hl * 512ull + hi < un[hid].img.size() ? un[hid].img[hl * 512 + hi] : rnd();
		t->sd_buff_wr = 1; hs = 3; return;
	case 3: hs = ++hi == hn ? 4 : 2; hwait = hs == 4 ? 4 : 1 + rn(3); return;
	case 4: if ((t->sd_rd | t->sd_wr) >> hid & 1) FAIL("request not dropped");
		if (hwait == 3 && !hwr && hi) t->sd_buff_addr = hi; if (--hwait) return; t->sd_ack = 0; hs = 0; return;
	}
}
static void sound();
static u64 nrise; static bool pirq;     // the interrupt pin going up
static bool rqbit, rqold;               // and the board's request bit; rqold: a chip reset leaves it
static bool strict;     // an interrupt tells that all bytes are in memory
static void tick() {
	if (t->rst && !calm) for (int i = 0; i < 4; i++) ek[i] = er[i];
	t->clk = 0; t->eval(); t->rst_pwr = cyc < 5; t->clk = 1; t->eval(); cyc++;
	if (t->map_err) nerr++;
	if (t->irq_gone && !rqold) rqbit = false; if (t->irq && !pirq) { nrise++; rqbit = true; } pirq = t->irq;
	memory(); ddr(); host(); sound();
	if (strict && t->irq && t->d_stb && t->d_we) FAIL("interrupt before the last bytes are in memory"); t->go_chip = t->go_adr = t->go_map = 0; t->eval();
}
static void quiet() { for (int q = 0; q < 600;) { tick(); q = (t->sd_rd | t->sd_wr | t->sd_ack) & 0xEF | t->rootp->ka49_scsi__DOT__rs ? 0 : q + 1; } }
static void cdend(); static void tapenew(); static void busreset();
static void insert(int id, const Bytes &b, bool ro) {
	if (verb) printf("%llu image %d: %zu bytes\n", (unsigned long long)cyc, id, b.size());
	Unit &u = un[id];
	while (hs > 1) tick();
	hold = true; u.img = u.want = b; u.ro = ro;
	t->img_size = b.size(); t->img_readonly = ro;
	if (id != 4) tick(); t->img_mounted = 1 << id; if (id == 4) cdend(); for (int i = 0; i < 17; i++) tick();
	if (id == 4) pold = t->sd_rd >> 4 & 1;          // the old play's request stands
	hold = false;
	u.ua = b.size() >= 512; if (id < 4) { bads[id].clear(); fe[id] = false; ek[id] = er[id] = ec[id]; }
	if (id == 4) bs2k = false;
	if (id == 5) tapenew();
	if (id == 7 && b.size() == 1440 * 512) u.ro = true;
}
static void mount(int id, u32 blocks, bool ro) { Bytes b(blocks * 512ull); for (auto &x : b) x = rnd(); insert(id, b, ro); }

// ---------------------------------------------------------------- registers
static u32 bus(int what, u32 a, bool we, u32 d, int be) {
	t->we = we; t->a = a >> 2; t->d = d; t->be = be; tick();
	(what == 0 ? t->go_chip : what == 1 ? t->go_adr : t->go_map) = 1; tick();
	for (int i = 0; !t->ack; i++) { if (i > 20000) FAIL("no answer %d %x", what, a); tick(); }
	u32 r = t->rdat;
	for (int i = 0; i < 2; i++) { tick(); if (t->ack) FAIL("second ack"); }
	return r;
}
static void wr(int n, u8 v) { if (verb) printf("  %d < %02x\n", n, v); bus(0, n * 4, 1, one(2) ? v * 0x01010101u : v, one(4) ? 15 : 1); }
static u8 rd(int n) {
	u32 r = bus(0, n * 4, 0, 0, 15);
	if (r != (r & 255) * 0x01010101u) FAIL("lanes %08x", r);
	if (verb && n != 4) printf("  %d > %02x\n", n, r & 255);
	return r;
}
static void adr(u32 a, bool in) {
	bus(1, 0, 1, a, 15); bus(1, 4, 1, in, 15);
	u32 r = bus(1, 0, 0, 0, 15), q = bus(1, 4, 0, 0, 15);
	if (r != a || q != ((a & ~1u) | in)) FAIL("address %x read %x %x", a, r, q);
}
static void setmap(int i, u32 v) {
	if (one(4)) { int k = rn(4); bus(2, i * 4, 1, v ^ (rnd() & 255u << 8 * k), 15); u32 m = 255u << 8 * k; bus(2, i * 4, 1, (v & m) | (rnd() & ~m), 1 << k); }
	else bus(2, i * 4, 1, v, 15);
	mp[i] = v;
}
static void ckmap(int i) {
	u32 v = mp[i], x = (v & 0x3FFFF) << 9 | (v >> 31) << 27;
	u32 p = (~__builtin_popcount(x) ^ v >> 30) & 1;   // odd parity, turned over by bit 30
	u32 r = bus(2, i * 4, 0, 0, 15);
	if (r != (x | p << 28)) FAIL("map %d is %08x, not %08x", i, r, x | p << 28);
}
static u8 st, ir, sp, ff;
static u32 tc;
static bool wait(u32 lim = 40000000) {
	u32 i = 0;
	while (!t->irq) { if (++i > lim) return false; tick(); }
	bool f = one(3);
	st = rd(4); if (!(st & 0x80)) FAIL("INT without STAT 7");
	ff = rd(7); sp = rd(6); tc = rd(0) | rd(1) << 8;
	if (f && rd(4) != st) FAIL("STAT moved");
	ir = rd(5);
	if (t->irq) FAIL("irq after INTR");
	if (rd(4) & 0x80 || rd(5)) FAIL("INTR not cleared");
	return true;
}
static void want(u8 i, int ph = -1) {
	if (!wait()) {
		printf("program at"); for (int k = 0; k < 300; k++) { tick(); tick(); printf(" %03x", t->rootp->ka49_scsi__DOT__cpu__DOT__pc); } printf("\n");
		FAIL("no interrupt, want %02x; host %d, rd %02x wr %02x ack %02x", i, hs, t->sd_rd, t->sd_wr, t->sd_ack);
	}
	if (ir != i || (ph >= 0 && (st & 7) != ph) || st & 0x60) FAIL("INTR %02x STAT %02x, want %02x phase %d", ir, st, i, ph);
}
static void chip() {
	wr(3, 2); wr(3, 0);
	if (t->irq || rd(4) & 0xF8 || rd(5) || rd(7) || rd(3) != 2) FAIL("chip reset");
	wr(8, 7); nerr = 0;
}
static void scsirst() { wr(3, 3); want(0x80, 0); busreset(); wr(3, 1); }

// ---------------------------------------------------------------- the drives, modelled
#include "drives.h"
static void cdserve() {
	if (hwr) { if (hl != 0xFFFF00 || hn != 512) FAIL("CD: %d bytes written at %06x", hn, hl); return; }
	if (hplr ? !dec && !pold || hn != 2560 : hl != 0xFFFF10 && hl * 512ull + hn > un[4].want.size() + 511) FAIL("CD: %d bytes read at %06x", hn, hl);
	if (hplr) pold = false;
	if (dec) cdm_request(1, hl, hn);
}
static u8 cdput(int i) { return dec ? cdm_block[i] : hl * 512ull + i < un[4].img.size() ? un[4].img[hl * 512 + i] : 0; }
static Res model(int id, const Bytes &c, int lun) {
	Res r; Unit &u = un[id]; bool cd = id == 4, tp = id == 5, fl = id == 7, bl = lun || (c[1] & 0xE0); u8 op = c[0];
	const char *dsk = "DEC     RZ58     (C) DEC2000", *cdr = "DEC     RRD42   (C) DEC 4.5d", *tpe = "DEC     TLZ06     (C)DEC0491", *flo = "DEC     RX26     (C) DEC0054";
	auto bad = [&](int k, int a) { r = Res(); r.sts = 2; u.key = k; u.asc = a; return r; };
	if (op == 0x12) {
		if (c[1] & 1) { u.q = 0; return bad(5, 0x24); }
		const char *s = bl ? dsk : cd ? cdr : tp ? tpe : fl ? flo : dsk;
		r.in = {u8(bl ? 0x7F : cd ? 5 : tp), u8(!bl && id > 3 ? 0x80 : 0), 2, 2, 31, 0, 0, 0};
		r.in.insert(r.in.end(), s, s + 28);
		if (r.in.size() > c[4]) r.in.resize(c[4]);
		r.dir = !r.in.empty(); return r;
	}
	if (op == 3) {
		if (bl) { u.key = 5; u.asc = 0x25; }
		if (!u.inv) u.info = 0;
		r.in = {u8(u.inv ? 0xF0 : 0x70), 0, u.key, u8(u.info >> 24), u8(u.info >> 16), u8(u.info >> 8), u8(u.info), 10, 0, 0, 0, 0, u.asc, u.q, 0, 0, 0, 0};
		u.key = u.asc = u.q = 0; u.inv = false;
		u32 n = c[4] ? c[4] : 4; if (n < 18) r.in.resize(n);
		r.dir = 1; return r;
	}
	u.key = u.asc = u.q = 0; u.inv = false;
	if (bl) return bad(5, 0x25);
	if (u.ub) { u.ub = false; return bad(6, 0x29); }
	if (u.ua) { u.ua = false; return bad(6, 0x28); }
	u32 bk = u.want.size() / 512; bool nodata = cd && bk < 4;
	if (cd && bk && op == 0x1B) return cdmain(c);
	if (op == 0x1A || op == 0x5A) {
		int pg = c[2] & 63; Bytes h, b;
		if (!(c[1] & 8)) b = {0, 0, 0, 0, 0, 0, u8(cd && bs2k ? 8 : 2), 0};
		if (tp && b.size()) b = {0x13, 0, 0, 0, 0, u8(tbs >> 16), u8(tbs >> 8), u8(tbs)};
		int dl = b.size();
		auto add = [&](int p, Bytes x) { if (pg == p || pg == 63) b.insert(b.end(), x.begin(), x.end()); };
		if (tp) {
			add(1, {1, 10, 0, 3, 0, 0, 0, 0, 3, 0, 0, 0}); add(2, {2, 14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0});
			add(16, {16, 14, 0, 0, 0x80, 0x80, 0, 0, 0x40, 0, 0x10, 0, 0, 0, 0, 0});
		} else if (fl) {
			u8 spt = bk >= 4096 ? 36 : bk < 2048 ? 9 : 18; int rate = bk >= 4096 ? 1000 : bk < 2048 ? 250 : 500;
			add(1, {1, 10, 0x24, 3, 0, 0, 0, 0, 0, 0, 0, 0});
			Bytes x(24); x[0] = 3; x[1] = 22; x[3] = 1; x[11] = spt; x[12] = 2; x[15] = 1; x[20] = 0xA0; add(3, x);
			Bytes y(32); y[0] = 5; y[1] = 30; y[2] = rate >> 8; y[3] = rate; y[4] = 2; y[5] = spt; y[6] = 2; y[9] = 80; y[15] = 30; y[16] = 1; y[18] = 150;
			y[19] = 5; y[20] = 20; y[28] = 300 >> 8; y[29] = 300 & 255; add(5, y);
		} else add(1, {1, 10, 0x24, 0, 0, 0, 0, 0, 0, 0, 0, 0});
		if (cd) add(14, {14, 14, 4, 0, 0, 0, 0, 0, pl.v.s0, pl.v.v0, pl.v.s1, pl.v.v1, 0, 0, 0, 0});
		else if (!tp && !fl) {
			Bytes x(24); x[0] = 3; x[1] = 22; x[3] = 1; x[11] = 32; x[12] = 2; add(3, x);
			Bytes y(24); y[0] = 4; y[1] = 22; y[3] = bk >> 16; y[4] = bk >> 8; y[5] = 8; y[20] = 14; y[21] = 16; add(4, y);
		}
		if (pg && pg != 63 && (int)b.size() == dl) return bad(5, 0x24);
		u8 wp = (cd || u.ro ? 0x80 : 0) | (tp ? 0x10 : 0);
		if (op == 0x5A) h = {0, u8(b.size() + 6), 0, wp, 0, 0, 0, u8(dl)};
		else h = {u8(b.size() + 3), 0, wp, u8(dl)};
		h.insert(h.end(), b.begin(), b.end());
		u32 al = op == 0x5A ? c[7] << 8 | c[8] : c[4];
		if (h.size() > al) h.resize(al);
		r.in = h; r.dir = !h.empty(); return r;
	}
	if (op == 0x15 || op == 0x55 || op == 0x1D) {
		u32 n = op == 0x55 ? c[7] << 8 | c[8] : op == 0x1D ? c[3] << 8 | c[4] : c[4];
		if (n > 255) return bad(5, 0x24);
		r.out = n; r.dir = n ? 2 : 0; return r;
	}
	if (op == 0x1B && tp) { if (u.want.empty()) return bad(2, 0x3A); tpos = tbn = 0; tul = !(c[4] & 1); return r; }
	if (op == 0x16 || op == 0x17 || op == 0x1B || op == 0x1E) return r;
	if (!bk || (tp && tul)) return bad(2, 0x3A);
	if (tp) return tapemodel(c);
	if (cd && op == 0xC9) { u32 n = c[7] << 8 | c[8]; if (n > 255) return bad(5, 0x24); if (!n) return cdmain(c); r.out = n; r.dir = 2; return r; }
	if (cd && (cdaudio(op) || op == 0x25 && nodata)) return cdmain(c);
	u32 m = cd && bs2k ? 4 : 1;
	switch (op) {
	case 4:
		if (!fl) return r;
		if (u.ro) return bad(7, 0x27);
		if (c[1] & 0x10) { r.out = 4; r.dir = 2; r.fmt = true; } else fill(u.want.begin(), u.want.end(), 0);
		return r;
	case 0: case 1: case 0x0B: case 0x2B: case 0x35: return r;
	case 0x2F:
		if (c[1] & 2) return bad(5, 0x24);                       // no comparing with data sent
		if (u32 n = c[7] << 8 | c[8]; n && (nodata || ((u64)(u32(c[2]) << 24 | c[3] << 16 | c[4] << 8 | c[5]) + n) * m > bk)) return bad(5, 0x21);
		return r;
	case 0x3E: case 0x3F: {
		if (id > 3) break; u32 n = c[7] << 8 | c[8]; u64 l = u32(c[2]) << 24 | c[3] << 16 | c[4] << 8 | c[5];
		if (!n) return r; if (n != 512) return bad(5, 0x24); if (l >= bk) return bad(5, 0x21); if (op == 0x3F && u.ro) return bad(7, 0x27);
		if (op == 0x3F) { r.out = 512; r.dir = 2; } else { r.img = true; r.off = l * 512; r.in.assign(u.want.begin() + r.off, u.want.begin() + r.off + 512); r.dir = 1; } return r; }
	case 0x25: { u32 l = bk / m - 1; r.in = {u8(l >> 24), u8(l >> 16), u8(l >> 8), u8(l), 0, 0, u8(m * 2), 0}; r.dir = 1; return r; }
	case 8: case 0x0A: case 0x28: case 0x2A: {
		bool s = op < 0x20;
		u64 l = s ? (c[1] & 31) << 16 | c[2] << 8 | c[3] : u32(c[2]) << 24 | c[3] << 16 | c[4] << 8 | c[5];
		u32 n = s ? (c[4] ? c[4] : 256) : c[7] << 8 | c[8];
		if (!n) return r;
		if (nodata || (l + n) * m > bk) return cd && !(op & 2) ? cdmain(c) : bad(5, 0x21);
		if (op & 2 && (cd || u.ro)) return bad(7, 0x27);
		r.img = true; r.off = l * m * 512; n *= m * 512;
		if (op & 2) { r.out = n; r.dir = 2; }
		else { r.in.assign(u.want.begin() + r.off, u.want.begin() + r.off + n); r.dir = 1; }
		return r; }
	}
	return bad(5, 0x20);
}

// ---------------------------------------------------------------- driver
static u64 done, moved;
static bool nofate, forced;                     // the next command waits for the old request, and Main answers just then
static int noldrq, nkill, nmap, nabt, ncut, ngive, nlate, nlcd;
static void mapall(u32 a, u32 n) {          // pages in a random order, no two the same
	static u32 pg;
	for (u32 i = a >> 9; i <= (a + n - 1) >> 9; i++) { pg = (pg + 1) % (MB / 512); setmap(i & 8191, 0x80000000 | (rnd() & 0x3FFC0000) | (pg * 389) % (MB / 512)); }
}
static u32 phys(u32 a) { return (mp[a >> 9 & 8191] & 0x3FFFF) << 9 | (a & 511); }
static void cmp(const char *w) {
	if (!memcmp(mem, ref, MB)) return;
	u32 i = 0; while (mem[i] == ref[i]) i++;
	u32 n = 0, l = i; for (u32 k = i; k < MB; k++) if (mem[k] != ref[k]) n++, l = k;
	FAIL("%s: memory %x is %02x, not %02x; %u bytes to %x", w, i, mem[i], ref[i], n, l);
}
static void count(u32 n) { wr(0, n); wr(1, n >> 8); }
static void deadclean() { chip(); scsirst(); memcpy(ref, mem, MB); }
// bytes out through the FIFO or by DMA
static void give(int cmd, const Bytes &b, bool dma) {
	if (!dma) { for (u8 x : b) wr(2, x); wr(3, cmd); return; }
	u32 a = rn(1 << 22); mapall(a, b.size());
	for (size_t i = 0; i < b.size(); i++) mem[phys(a + i)] = ref[phys(a + i)] = b[i];
	adr(a, 0); count(b.size()); wr(3, 0x80 | cmd);
}
// a write cut off: each of its blocks is old or new, new only if all of it was
// given; the others are as before. No data: what is in its blocks is open
static void cutwrite(const Unit &u, u64 off, u32 tot, u32 given, const Bytes &o) {
	for (u64 b = 0; b < u.img.size(); b += 512) {
		if (std::equal(u.img.begin() + b, u.img.begin() + std::min<u64>(b + 512, u.img.size()), u.want.begin() + b)) continue;
		if (b < off || b >= off + given) FAIL("image: block %llu written by a command cut off", (unsigned long long)b / 512);
		if (o.empty()) continue;
		if (b - off + 512 > given || memcmp(&u.img[b], &o[b - off], 512)) FAIL("image: block %llu is neither old nor new", (unsigned long long)b / 512);
	}
}
// A command the driver has given up: it only selects again. What the image gets
// after that is the one request standing then, whole; memory gets nothing
struct Given { bool on = false, seen; int id; bool img; u64 off; u32 tot, given; Bytes o; } gu;
static bool maygive;
static void letgo() {
	rd(4); while (t->d_stb) tick();
	memcpy(ref, mem, MB); if (!gu.img || gu.seen) return;
	gu.seen = true;
	Unit &u = un[gu.id];
	#define R(x) t->rootp->ka49_scsi__DOT__##x
	int w = R(rs); u64 l = t->sd_lba; u32 n = (t->sd_blk_cnt + 1) * 512;
	if (w < 3) cutwrite(u, gu.off, gu.tot, gu.given, gu.o);     // else it is on its way
	u.want = u.img; if (!w || !R(s_dir) || R(sid) != gu.id) return;
	nlate++;
	if (l * 512 < gu.off || l * 512 + n > gu.off + gu.given) FAIL("request for blocks not given");
	memcpy(&u.want[l * 512], &gu.o[l * 512 - gu.off], n);
}
static void command(int id, const Bytes &c, int lun) {
	char d[200]; int k = snprintf(d, 200, "%d.%d:", id, lun);
	for (u8 x : c) k += snprintf(d + k, 200 - k, " %02x", x);
	doing = d; if (verb) printf("%llu %s\n", (unsigned long long)cyc, d);
	bool there = id == 4 || id == 5 || id == 7 || (id < 4 && !un[id].want.empty());
	u32 fl0 = nfl[id & 3]; wr(4, id); if (one(3)) wr(3, 1);
	int how = forced ? 3 : rn(5); bool dma = one(3) && !gu.on; Bytes m = {u8(0x80 | lun)}, all;
	if (how == 0) { m.push_back(0x20); m.push_back(rnd()); }
	if (how == 1) { lun = 0; m.clear(); }
	all = m; if (how != 2) all.insert(all.end(), c.begin(), c.end());
	if (id == 4) { win = true; lo = pl.n; }
	give(how == 0 ? 0x46 : how == 1 ? 0x41 : how == 2 ? 0x43 : 0x42, all, dma);
	if (gu.on) {
		letgo();
		if (!forced && there && id != 4 && stuck() && one(3)) {    // this one too, if it waits all the time
			bool held = true; for (int i = 500 + rn(5000); i; i--) { held &= (t->sd_rd | t->sd_wr | t->sd_ack) != 0; tick(); }
			if (held && stuck() && !t->irq) { ngive++; return; }      // nobody gives up a select that has answered
		}
		gu.on = false; if (!forced && suntil == ~0ull) suntil = cyc + 1 + rn(one(2) ? 3000 : 200000);
	}
	if (forced) {
		u64 q = nsd; for (int i = 4000 + rn(4000); i; i--) { tick(); if (t->irq || nsd != q || !stuck()) { int w = t->irq; printf("rs %d sid %d, hs %d, i %d\n", t->rootp->ka49_scsi__DOT__rs, t->rootp->ka49_scsi__DOT__sid, hs, i); if (w) { wait(); printf("INTR %02x STAT %02x\n", ir, st); } FAIL("did not wait for the old request: irq %d, %d requests, stuck %d", t->irq, int(nsd - q), stuck()); } }
		if (!((t->sd_rd | t->sd_wr | t->sd_ack) & 1)) FAIL("the old request is gone"); suntil = cyc; forced = false; nofate = true;
		if (c[0] == 0x35 && !sheld) fl0++;                    // the old one is still to come
	}
	if (!there) { want(0x20, 0); if (sp) FAIL("step"); wr(3, 1); if (rd(7)) FAIL("flush"); return; }
	if (how == 2) {
		want(0x18, 6); if (sp != 1) FAIL("step %d", sp);
		if (one(2)) give(0x10, {1, 3, 1, u8(one(2) ? 6 : 12), 6}, one(3));
		else { if (one(2)) wr(3, 0x1B); give(0x10, {8}, 0); }
		want(0x10, 2);
		for (size_t p = 0; p < c.size();) {
			size_t q = one(2) ? c.size() : p + 1 + rn(c.size() - p);
			give(0x10, Bytes(c.begin() + p, c.begin() + q), one(3)); p = q; want(0x10);
			if (p < c.size() && (st & 7) != 2) FAIL("command phase left");
		}
	} else { want(0x18); if (sp != 4) FAIL("step %d", sp); }
	if (ff & 31) FAIL("FIFO left %02x", ff);
	bool fl = id < 4 && (c[0] == 0x35 || c[0] == 0x2A && c[1] & 8);
	Res r = id == 4 ? withsound([&] { return model(id, c, lun); }) : model(id, c, lun);
	int first = r.dir == 1 ? 1 : r.dir == 2 ? 0 : 3;
	if ((st & 7) != first) FAIL("phase %d, want %d (status %02x)", st & 7, first, r.sts);
	u32 tot = r.dir == 1 ? r.in.size() : r.out, p = 0, base = 0, left = 0;
	Bytes o(r.dir == 2 ? tot : 0); for (auto &x : o) x = rnd();
	bool ten = c[0] == 0x55, sel = r.dir == 2 && (c[0] == 0x15 || ten); if (fl) maygive = false;
	u32 h = ten ? 7 : 3;                    // the list's descriptor length; block size <15:8> 7 later
	if (sel && o.size() > h + 8 && !one(3)) { o[h] = 8; o[h + 7] = one(2) ? 8 : 2; if (id == 5) { static const u32 z[] = {0, 512, 100, 1024, 77}; u32 b = z[rn(5)]; o[h + 6] = 0; o[h + 7] = b >> 8; o[h + 8] = b; } }
	if (sel && id == 4 && !one(3)) { o[h] = one(2) ? 8 : 0; if (o.size() > h + 1 + o[h]) o[h + 1 + o[h]] = one(5) ? 1 : 0x8E; }
	if (r.fmt && !one(3)) o[2] = o[3] = 0;
	// whether a list cut off counted is open: not for those that change something
	int fate = one(12) && !(id >= 4 && (sel || c[0] == 0xC9)) ? 1 + rn(4) : 0;     // 1 chip reset, 2 bus reset, 3 map error, 4 abort, 5 given up
	if (maygive && !fate && one(r.dir == 2 && r.img ? 2 : 8) && !(id >= 4 && (sel || c[0] == 0xC9))) fate = 5;
	if (stuck() || nofate) fate = 0; nofate = false;
	bool hang = fate == 5 && tot && r.img && id != 5 && !plays() && !one(4);
	if (hang) { sheld = one(3); sfrom = nsd + rn(3); suntil = ~0ull; }
	while (p < tot) {
		u32 rest = tot - p, n; int w = rn(24);
		if (fate && (hang || one(3))) {
			n = 1 + rn(hang ? rest + 2000 : 4000); if (n > 65536) n = 65536; u32 a = rn(1 << 22); mapall(a, n); adr(a, r.dir == 1); count(n);
			if (r.dir == 2) for (u32 i = 0; i < n && i < rest; i++) o[p + i] = mem[phys(a + i)];
			u32 given = fate == 4 ? 0 : p + (n < rest ? n : rest); bool moved = false;      // an abort pads with zeros
			if (fate == 3) {
				u32 g = n < rest ? n : rest, i = (a + rn(g)) >> 9 & 8191, e = nerr;
				setmap(i, one(3) ? mp[i] | 0x40000000 : one(2) ? mp[i] & ~0x80000000u : 0x80000000 | MB >> 9 | (rnd() & 0x3FFFF)); ckmap(i);
				wr(3, 0x90); if (wait(300000)) FAIL("interrupt %02x after a map error", ir);
				if (nerr != e + 1) FAIL("map errors: %d", nerr - e);
				setmap(i, 0x80000000); nmap++; deadclean();
			} else if (fate == 4) {
				wr(3, 0x1A); wr(3, 0x90); want(0x10);
				for (int g = 0; (st & 7) != 6; g++) { if (g > 4) FAIL("no message out"); count(4000); wr(3, 0x98); want(0x10); }
				bool bdr = one(2); wr(3, 1); give(0x10, {u8(bdr ? 0x0C : 6)}, one(3)); want(0x20, 0); nabt++; memcpy(ref, mem, MB);
				for (int i = 0; i < 40; i++) tick();
				int w = t->rootp->ka49_scsi__DOT__rs; u64 q = nsd + (w == 1 || w == 2 && (hs < 2 || hplr)); quiet(); if (nsd != q) FAIL("request after an abort");
				nosense(id); if (bdr) { un[id].ub = true; if (id == 4) { bs2k = false; cdreset(); } if (id == 5) tbs = 0; }
			} else if (fate == 5) {
				wr(3, 0x90); for (int i = rn(one(2) ? 6000 : 60000); i; i--) tick();
				if (r.dir == 2 && !r.img || id == 5) { while (!t->irq) tick(); quiet(); }
				if (r.dir == 2) { Unit &u = un[id]; u.key = u.asc = u.q = 0; u.inv = false; }
				if (!r.recs.empty()) newtape(); if (id == 5) lost = true;       // how far it came is open
				gu.on = true; gu.seen = false; gu.id = id; gu.img = r.dir == 2 && r.img && id != 5; gu.off = r.off; gu.tot = tot; gu.given = given; gu.o = o; ngive++;
				return;
			} else {
				wr(3, 0x90); for (int i = rn(6000); i; i--) tick();
				if (one(2)) { moved = true; bus(1, 0, 1, rn(1 << 22), 15); bus(1, 4, 1, rn(2), 15); } // in the middle of it
				nkill++;
				if (fate == 1) deadclean();
				else { wr(3, 3); if (!wait() || !(ir & 0x80)) FAIL("reset %02x", ir); busreset(); chip(); memcpy(ref, mem, MB); }
			}
			if (one(2) || r.dir == 2) quiet();
			if (r.dir == 2 && r.img && id != 5) cutwrite(un[id], r.off, tot, fate == 4 || moved ? tot : given, fate == 4 || moved ? Bytes() : o);
			if (r.dir == 2 && r.img) un[id].want = un[id].img;
			if (!r.recs.empty()) newtape(); else if (r.pos) lost = true;
			for (int i = rn(300); i; i--) tick();
			cmp("after an end"); return;
		}
		if (w == 0) {                       // without DMA
			if (r.dir == 1) { wr(3, 0x10); want(0x10); if ((ff & 31) != 1 || rd(2) != r.in[p]) FAIL("byte %u", p); p++; }
			else { n = 1 + rn(rest < 16 ? rest : 16); for (u32 i = 0; i < n; i++) wr(2, o[p + i]); wr(3, 0x10); want(0x10); p += n; }
			left = 0;
		} else if (w == 1 && (id != 4 || first)) {     // pad
			n = one(3) ? rest + rn(100) : 1 + rn(rest); if (n > 65536) n = 65536;
			u32 g = n < rest ? n : rest;
			count(n); wr(3, 0x98); want(0x10); if (r.dir == 2) memset(&o[p], 0, g);
			p += g; left = 0; if (tc != ((n - g) & 0xFFFF)) FAIL("pad residual %x", tc);
		} else {
			n = w < 6 ? 1 + rn(rest) : w < 10 ? 1 + rn(20) : w < 14 ? 512 * (1 + rn(8)) : rest + (one(3) ? rn(600) : 0);
			if (n > 65536 || (rest >= 65536 && one(3))) n = 65536;
			// a new address, or on from where the last piece ended
			if (left < n || one(4)) { left = n + (one(3) ? rn(4000) : 0); base = rn(1 << 22); if (one(3)) base &= ~511u; mapall(base, left); adr(base, r.dir == 1); }
			u32 g = n < rest ? n : rest;
			for (u32 i = 0; i < g; i++) { u32 a = phys(base + i); if (r.dir == 1) ref[a] = r.in[p + i]; else mem[a] = ref[a] = o[p + i]; }
			count(n); if (one(5)) { wr(3, 0x80); if ((rd(0) | rd(1) << 8) != (n & 0xFFFF)) FAIL("counter not loaded"); }
			strict = true; wr(3, 0x90); want(0x10); strict = false;
			if (tc != ((n - g) & 0xFFFF) || !(st & 0x10) != (n > g)) FAIL("residual %x of %x, STAT %02x", tc, n - g, st);
			p += g; base = (base + g) & 0x3FFFFF; left = n > g ? 0 : left - g; moved += g;
			if (ff & 31) FAIL("FIFO %d", ff & 31);
		}
		cmp("data"); if (nerr) FAIL("map error");
		if ((st & 7) != (p < tot ? first : 3)) FAIL("phase %d at %u of %u", st & 7, p, tot);
	}
	if (r.dir == 2 && r.img && id != 5) { memcpy(&un[id].want[r.off], o.data(), tot); if (un[id].img != un[id].want) FAIL("image"); }
	if (c[0] == 0x3F && id < 4 && tot) { if (un[id].img != un[id].want) FAIL("a WRITE LONG that fails changed the image"); r.sts = 2; un[id].key = 3; un[id].asc = 0x0C; }
	if (id == 5) tapedone(r, o);
	if (r.fmt) { if (o[2] | o[3]) { r.sts = 2; un[id].key = 5; un[id].asc = 0x26; } else { fill(un[id].want.begin(), un[id].want.end(), 0); } }
	bool bd = sel && o.size() > h && o[h] >= 8;
	if (bd && id == 5 && o.size() > h + 8) tbs = o[h + 6] << 16 | o[h + 7] << 8 | o[h + 8];
	if (bd && id == 4 && o.size() > h + 8) { if (o[h + 7] == 8) bs2k = true; if (o[h + 7] == 2) bs2k = false; }
	if (id == 4 && c[0] == 0xC9 && r.dir == 2) r = cdmain(c, o);
	if (id == 4 && sel && o.size() > h && un[4].want.size() >= 512) {     // page 0E goes to Main, as MODE SELECT(6)
		u32 g = h + 1 + o[h];
		if (g + 11 < o.size() && (o[g] & 63) == 14) { Bytes c6 = c, l(o.begin() + (ten ? 4 : 0), o.end()); c6[0] = 0x15; c6[4] = l.size(); r = cdmain(c6, l); }
	}
	if (fl && !r.sts && (c[0] == 0x35 || tot)) {        // Main has answered the flush by now
		if (nfl[id] == fl0 || dirty[id]) FAIL("no flush"); nflc++;
		if (fe[id]) { fe[id] = false; r.sts = 2; un[id].key = 3; un[id].asc = 0x0C; un[id].q = 0; }
	}
	u8 s;
	if (one(4)) {
		u32 a = rn(1 << 22); mapall(a, 2); adr(a, 1); count(2); wr(3, 0x91); want(8, 7);
		s = mem[phys(a)]; ref[phys(a)] = r.sts; ref[phys(a + 1)] = 0; cmp("status");
	} else if (one(2)) { wr(3, 0x11); want(8, 7); if ((ff & 31) != 2) FAIL("ICCS FIFO %d", ff); s = rd(2); if (rd(2)) FAIL("message"); }
	else { wr(3, 0x10); want(0x10, 7); s = rd(2); wr(3, 0x10); want(8, 7); if (rd(2)) FAIL("message"); }
	if (s != r.sts) FAIL("status %02x, want %02x (key %x, %02x/%02x)", s, r.sts, un[id].key, un[id].asc, un[id].q);
	wr(3, 0x12); want(0x20, 0); done++;
	if (u32 v = pl.v.s0 << 24 | pl.v.v0 << 16 | pl.v.s1 << 8 | pl.v.v1; volok && CDA(vol) != v) FAIL("volumes %08x, not %08x", CDA(vol), v);
	if (r.fmt || c[0] == 4) if (un[id].img != un[id].want) FAIL("format");
}
static void chiptest() {
	auto run = [](int n) { while (n--) tick(); };
	doing = "chip"; chip();
	for (int i = 0; i < 20; i++) { u8 a = rnd(), b = rnd(), c = rnd(); wr(8, a); wr(11, b); wr(12, c); if (rd(8) != a || rd(11) != b || rd(12) != c) FAIL("config"); }
	chip(); Bytes f;
	for (int i = 0; i < 200; i++)
		if (f.size() < 16 && !one(3)) { u8 x = rnd(); wr(2, x); f.push_back(x); if (rd(7) != f.size()) FAIL("FIFO count"); }
		else if (!f.empty()) { if (rd(2) != f[0]) FAIL("FIFO"); f.erase(f.begin()); }
	chip(); if (rd(2)) FAIL("empty FIFO");
	for (int i = 0; i < 19; i++) wr(2, i);
	if ((rd(4) & 0xC0) != 0x40 || t->irq) FAIL("gross error");
	for (int i = 0; i < 16; i++) if (rd(2) != i) FAIL("FIFO overrun");
	for (int c : {0x22, 0x25, 0x10, 0x12, 0x11, 0x1A, 0x60, 0x7F, 0x40}) { chip(); wr(3, c); want(0x40, 0); if (rd(3) != c) FAIL("command reads %02x", rd(3)); }
	chip(); wr(3, 0x44); run(3000); if (t->irq) FAIL("44 interrupts");
	wr(3, 0x45); want(8);
	wr(3, 0x22); while (!t->irq) tick();
	wr(3, 0x25); run(500); wr(3, 0x25); run(500);
	if ((rd(4) & 0xC0) != 0xC0) FAIL("third command: no gross error");
	if (rd(5) != 0x40) FAIL("INTR");
	want(0x40);
	wr(8, 0x47); wr(3, 3); run(3000); if (t->irq) FAIL("reset interrupt, disabled");
	wr(8, 7);
	for (int k = 0; k < 8192; k++) setmap(k, rnd());
	for (int i = 0; i < 200; i++) {
		int k = rn(8192); if (one(2)) setmap(k, rnd());
		ckmap(k);
		if (one(20)) { t->iorst = 1; tick(); ckmap(k); wr(3, 0x22); rd(4); t->iorst = 0; tick(); chip(); }
	}
}
// a select at every clock around the end of a command, before its interrupt and
// after. Still connected: that never comes, or goes away. Disconnected: 20 comes
// first, as from the real chip. The select is carried out
static void selgap() {
	quiet(); mount(0, 200, 0); mount(2, 100, 0); chip(); scsirst();
	for (int id : {0, 2}) for (int i = 0; i < 2; i++) command(id, {0, 0, 0, 0, 0, 0}, 0);
	int nlost = 0; static const char *nm[] = {"data in", "status", "message accepted", "nobody there", "a selection", "the target's leave"};
	const Bytes tur = {0x80, 0, 0, 0, 0, 0, 0};
	for (int k = 0; k < 6; k++) for (int pre = 0; pre < (k == 3 ? 1 : 2); pre++) for (int d = k == 3 ? 150 : 0; d < (k == 4 ? 700 : 400); d++) {     // 3: not before the first select has taken its ID
		char w[80]; snprintf(w, 80, "select %d clocks into: %s%s", d, nm[k], pre ? ", FIFO filled before" : ""); doing = w;
		quiet(); wr(3, 1); u32 a = 0x1000; adr(a, 1); mapall(a, 4096);
		if (k == 0 || k == 5) { wr(4, 0); give(0x42, {0x80, 8, 0, 0, 0, 1, 0}, 0); want(0x18, 1); if (k == 5) { sfrom = nsd; suntil = ~0ull; sheld = false; } }
		if (k == 1 || k == 2) { wr(4, 0); give(0x42, tur, 0); want(0x18, 3); }
		if (k == 2) { wr(3, 0x11); want(8, 7); }
		if (k == 5) {               // a request that does not end
			wr(3, 1); chip(); wr(4, 0); sfrom = nsd; suntil = ~0ull; sheld = false; give(0x42, {0x80, 8, 0, 0, 100, 1, 0}, 0); want(0x18, 1); count(512); wr(3, 0x90);
			for (int i = 0; i < 300; i++) tick(); t->rootp->ka49_scsi__DOT__lt = (1u << 20) - 40;
		}
		if (pre) { if (k == 1 || k == 2 || k == 4) wr(3, 1); if (k != 4) for (u8 x : tur) wr(2, x); }
		if (k == 0) { count(16); wr(3, 0x90); }
		if (k == 1) { if (pre) count(16); wr(3, pre ? 0x91 : 0x11); }
		if (k == 2) wr(3, 0x12);
		if (k == 3) { wr(4, 6); wr(3, 0x42); }
		if (k == 4) { wr(4, 0); give(0x42, tur, 0); if (pre) for (u8 x : tur) wr(2, x); }
		for (int i = 0; i < d; i++) tick();
		wr(4, 2); if (!pre) { wr(3, 1); for (u8 x : tur) wr(2, x); }
		wr(3, 0x42); u64 q = nrise; if (k == 4 && t->irq) {      // the first is there, unread: this one is lost
			if (!wait() || ir != 0x18 || (st & 0x47) != 0x43) FAIL("INTR %02x STAT %02x", ir, st);
			nlost++; wr(3, 1); wr(3, 0x11); want(8, 7); if (rd(2) || rd(2)) FAIL("status"); wr(3, 0x12); want(0x20, 0); continue;
		}
		rd(8); auto got = [&] { if (k == 2 || k == 3 || k == 5) { if (!wait()) FAIL("no interrupt"); if (st & 0x40) FAIL("gross error"); if (ir == 0x20) { q = nrise; want(0x18, 3); } else if (ir != 0x18 || (st & 7) != 3) FAIL("INTR %02x STAT %02x", ir, st); } else want(0x18, 3); }; suntil = cyc + 1 + rn(300);
		if (k == 5) { got(); if (nrise > q + 1) FAIL("%d interrupts", int(nrise - q)); wr(3, 0x11); want(8, 7); u8 s = rd(2); if (s != 0 && s != 8) FAIL("status %02x", s); rd(2); wr(3, 0x12); want(0x20, 0); suntil = cyc; quiet(); continue; }
		got(); if (sp != 4) FAIL("step %d", sp); if (nrise > q + 1) FAIL("%d interrupts", int(nrise - q));
		wr(3, 1); wr(3, 0x11); want(8, 7); if (rd(2) || rd(2)) FAIL("status"); wr(3, 0x12); want(0x20, 0);
	}
	if (!nlost) FAIL("no select lost"); chip(); memcpy(ref, mem, MB);
}
// the host stops for longer than a target waits: it leaves the bus in the middle
// of the data, other commands end BUSY, and all goes on when the host is back
// a second select with the first one's interrupt unread is lost; the target stays
static void selunread() {
	doing = "select with INTR unread"; quiet(); chip(); scsirst();
	for (int id : {0, 2}) for (int i = 0; i < 2; i++) command(id, {0, 0, 0, 0, 0, 0}, 0);
	for (int k = 0; k < 40; k++) {
		bool fl = k & 1; int id = k & 2; wr(4, id); wr(3, 1); give(0x42, {0x80, 0, 0, 0, 0, 0, 0}, 0);
		for (int i = 0; !t->irq; i++) { tick(); if (i > 100000) FAIL("no interrupt"); }
		if (fl) wr(3, 1); wr(4, 2 - id); give(0x42, {0x80, 0, 0, 0, 0, 0, 0}, 0); for (int i = rn(2000); i; i--) tick();
		if (!wait() || ir != 0x18 || (st & 0x47) != 0x43 || ff & 31) FAIL("INTR %02x STAT %02x", ir, st);
		for (int i = 0; i < 2000; i++) { tick(); if (t->irq) FAIL("one interrupt more"); }
		wr(3, 1); wr(3, 0x11); want(8, 7); if (rd(2) || rd(2)) FAIL("status"); wr(3, 0x12); want(0x20, 0);
	}
	memcpy(ref, mem, MB);
}
static void longstall(bool wr1) {
	doing = wr1 ? "long stall, write" : "long stall, read"; quiet(); mount(0, 200, 0); for (int i = 0; i < 2; i++) command(0, {0, 0, 0, 0, 0, 0}, 0); chip();
	const u32 n = 40 * 512, l = rn(100); Unit &u = un[0]; Bytes o(n); for (auto &x : o) x = rnd();
	u32 a = rn(1 << 20); mapall(a, n); if (wr1) for (u32 i = 0; i < n; i++) mem[phys(a + i)] = o[i];
	sfrom = nsd + rn(3); suntil = ~0ull; sheld = one(2);
	wr(4, 0); give(0x42, {0x80, u8(wr1 ? 0x2A : 0x28), 0, 0, 0, 0, u8(l), 0, 0, 40, 0}, 0); want(0x18, !wr1);
	adr(a, !wr1); count(n); u64 c0 = cyc; wr(3, 0x90); want(0x20, 0); if (cyc - c0 < 1u << 19) FAIL("too early");
	gu.on = true; gu.seen = false; gu.id = 0; gu.img = wr1; gu.off = l * 512; gu.tot = gu.given = n; gu.o = o; letgo(); gu.on = false;
	for (int i = 0; i < 2; i++) {
		wr(4, one(2) && !un[2].want.empty() ? 2 : 0);
		if (one(2)) { give(0x42, {0x80, 8, 0, 0, 0, 1, 0}, 0); want(0x18, 3); }
		else { give(0x43, {0x80}, 0); want(0x18, 6); wr(3, 0x1B); give(0x10, {8}, 0); want(0x10, 2); give(0x10, {0, 0, 0, 0, 0, 0}, 0); want(0x10, 3); }
		wr(3, 0x11); want(8, 7); if (rd(2) != 8 || rd(2)) FAIL("not BUSY"); wr(3, 0x12); want(0x20, 0);
	}
	suntil = cyc; quiet(); cmp("late data"); if (u.img != u.want) FAIL("image");
	command(0, {0x28, 0, 0, 0, 0, u8(l), 0, 0, 40, 0}, 0); if (!un[2].want.empty()) command(2, {0, 0, 0, 0, 0, 0}, 0);
}
// a flush given up while Main is at it: the next one waits for its own reply,
// and tells the error that nobody has heard of
static void lostflush(bool e) {
	doing = "a flush given up"; quiet(); mount(0, 200, 0); for (int i = 0; i < 2; i++) command(0, {0, 0, 0, 0, 0, 0}, 0);
	command(0, {0x2A, 0, 0, 0, 0, 5, 0, 0, 1, 0}, 0); while (un[0].ua || un[0].ub) command(0, {0, 0, 0, 0, 0, 0}, 0); quiet(); viaddr = true; fforce = e; sheld = false; sfrom = nsd; suntil = ~0ull;
	wr(3, 1); wr(4, 0); give(0x42, {0x80, 0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); for (int i = 0; i < 4000; i++) tick();
	if (t->irq || !(t->sd_rd & 1)) FAIL("not at it");
	u32 n = nfl[0]; bool other = one(2) && !un[2].want.empty(); doing = "after a flush given up";
	int how = rn(3); if (!how) { suntil = cyc; want(0x18, 3); if (one(2)) { wr(3, 0x11); want(8, 7); if (rd(2) != (fe[0] ? 2 : 0)) FAIL("status"); rd(2); } }    // given up with its status
	else if (how == 1) { suntil = cyc + rn(20000); command(other ? 2 : 0, {0, 0, 0, 0, 0, 0}, 0); }
	else { wr(4, 0); wr(3, 1); suntil = cyc + 60 + rn(20000); }
	command(0, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); if (nfl[0] < n + 2) FAIL("the old flush's reply taken"); fforce = -1;
}
// Main's flush takes longer than a target waits: SYNCHRONIZE CACHE holds the
// bus, the flush of a FUA write leaves it; the next one tells of the error
static void longflush(bool fua) {
	doing = fua ? "long flush, FUA" : "long flush"; quiet(); mount(0, 200, 0); for (int i = 0; i < 2; i++) command(0, {0, 0, 0, 0, 0, 0}, 0); chip();
	while (un[0].ua || un[0].ub) command(0, {0, 0, 0, 0, 0, 0}, 0); quiet();
	bool e = one(2); u32 a = rn(1 << 20), l = rn(100), n = nfl[0]; mapall(a, 512);
	viaddr = true; fforce = e; sheld = false; sfrom = nsd + fua; suntil = ~0ull; wr(4, 0);
	if (fua) { give(0x42, {0x80, 0x2A, 8, 0, 0, 0, u8(l), 0, 0, 1, 0}, 0); want(0x18, 0); adr(a, 0); count(512); wr(3, 0x90); viaddr = true; want(0x20, 0); if (nfl[0] != n) FAIL("flush"); suntil = cyc + 1 + rn(3000); quiet(); for (int i = 0; i < 512; i++) un[0].want[l * 512 + i] = mem[phys(a + i)]; }
	else {
		give(0x42, {0x80, 0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); for (int i = 0; i < 5 << 18; i++) { tick(); if (t->irq) FAIL("GOOD before the flush"); }
		suntil = cyc; want(0x18, 3); wr(3, 0x11); want(8, 7); u8 s = rd(2); rd(2); if (s != (fe[0] ? 2 : 0)) FAIL("status %02x", s); fe[0] = false; wr(3, 0x12); want(0x20, 0);
	}
	if (un[0].img != un[0].want) FAIL("image"); fforce = 0; command(0, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); fforce = -1;
}
// a request stands across a reset (0 the bus, 1 the machine, 2 its options, 3 none:
// a select ends the command) and Main answers it late: with nothing to do, just
// while a command of the same kind waits, or never, as another image comes. Nothing
// of it reaches memory, the new image or a status, and the guard counts no use
static void oldrequest(int kind, int how, int then) {
	static char what[100]; static const char *const k1[] = {"read", "write", "flush"}, *const h1[] = {"bus", "machine", "options", "nothing"}, *const t1[] = {"idle", "the same again", "new image"};
	snprintf(what, 100, "old %s, reset of %s, %s", k1[kind], h1[how], t1[then]); if (verb) printf("%llu %s\n", (unsigned long long)cyc, what); doing = what; t->guard = 0; quiet();
	mount(0, 200, 0); chip(); for (int i = 0; i < 3 || un[0].ua || un[0].ub; i++) command(0, {0, 0, 0, 0, 0, 0}, 0); quiet(); doing = what;
	const u32 n = 40 * 512, l = rn(60), l2 = 100 + rn(60); Unit &u = un[0]; Bytes o(n); u32 a = rn(1 << 20); bool wr1 = kind == 1; mapall(a, n);
	auto cdb = [&](u32 l) { return kind == 2 ? Bytes{0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0} : Bytes{u8(wr1 ? 0x2A : 0x28), 0, 0, 0, 0, u8(l), 0, 0, 40, 0}; };
	for (u32 i = 0; i < n; i++) { o[i] = rnd(); if (wr1) mem[phys(a + i)] = o[i]; }
	sheld = then != 2 && one(2); sfrom = nsd + (kind == 2 ? 0 : rn(3)); suntil = ~0ull; wr(4, 0);
	{ Bytes x = {0x80}, c = cdb(l); x.insert(x.end(), c.begin(), c.end()); give(0x42, x, 0); }
	if (kind != 2) { want(0x18, !wr1); adr(a, !wr1); count(n); wr(3, 0x90); }
	for (int i = 0; !(stuck() && (sheld ? hs >= 2 && nsd > sfrom : !hs && (t->sd_rd | t->sd_wr) & 1)); i++) { tick(); if (i > 4000000) FAIL("no request"); }
	for (int i = rn(3000); i; i--) tick();
	auto machine = [](int h) { (h == 1 ? t->rst : t->iorst) = 1; for (int i = 0; i < 40; i++) tick(); t->rst = t->iorst = 0; for (int i = 0; i < 40; i++) tick(); };
	{ gu.on = how == 3; gu.seen = false; gu.id = 0; gu.img = wr1; gu.off = l * 512; gu.tot = gu.given = n; gu.o = o; }
	if (how == 3); else if (how) machine(how); else { wr(3, 3); if (!wait() || !(ir & 0x80)) FAIL("reset %02x", ir); }
	if (how != 3) { letgo(); }
	u64 q = nsd; auto still = [&](int c) { for (; c; c--) { tick(); if (t->irq) FAIL("an interrupt"); } };
	if (then == 2) { still(rn(one(2) ? 200 : 20000)); t->guard = 1; mount(0, 200, 0); if (t->disk_held != (how != 1)) FAIL("held %d", t->disk_held); t->guard = 0; }
	if (then != 1) { suntil = cyc + 1 + rn(2000); still(2001); quiet(); still(5000); cmp("late data"); if (then == 2 && nsd != q) FAIL("a request for the old image"); }
	if (how != 3) { if (how) { chip(); wr(3, 3); want(0x80, 0); } busreset(); wr(3, 1); }
	if (then == 1) { forced = true; command(0, cdb(l2), 0); if (forced) FAIL("not waited"); quiet(); doing = what; }
	if (u.img != u.want) FAIL("image"); if (kind != 1) cmp("late data");
	if (then == 0 && how == 1) { t->guard = 1; mount(0, 200, 0); if (t->disk_held) FAIL("held, but not used"); t->guard = 0; }
	if (t->disk_held) { machine(1); chip(); scsirst(); }
	noldrq++; for (int i = 0; i < 2; i++) command(0, {0, 0, 0, 0, 0, 0}, 0); command(0, {0x28, 0, 0, 0, 0, u8(l), 0, 0, 40, 0}, 0);
	for (int i = 0; i < 2; i++) { viaddr = true; restart = i; command(0, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); }
}
// an image over 8 GB counts as FFFFFF blocks
static void bigdisk(u64 blocks, u32 last) {
	doing = "big disk"; quiet();
	t->img_size = blocks * 512; t->img_readonly = 0; tick(); t->img_mounted = 8; for (int i = 0; i < 17; i++) tick();
	wr(4, 3); give(0x42, {0x80, 0, 0, 0, 0, 0, 0}, 0); want(0x18, 3); wr(3, 0x11); want(8, 7); if (rd(2) != 2 || rd(2)) FAIL("a new disk"); wr(3, 0x12); want(0x20);
	wr(4, 3); give(0x42, {0x80, 0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); want(0x18, 1);
	for (int i = 0; i < 8; i++) { wr(3, 0x10); want(0x10); if (rd(2) != (i < 4 ? last >> (24 - 8 * i) & 255 : i == 6 ? 2 : 0)) FAIL("capacity"); }
	wr(3, 0x11); want(8, 7); if (rd(2) || rd(2)) FAIL("status"); wr(3, 0x12); want(0x20);
	un[3] = Unit(); mount(3, 0, 0);
}
static void newcd(int kind, u32 lng = 0) {                     // kind -1: ejected
	doing = "new disc"; quiet(); while (hs > 1) tick(); hold = true;         // Main does one thing at a time
	std::string p = kind < 0 ? "" : newdisc(kind, lng); if (kind < 0) disc = Disc();
#ifdef CD_MAIN
	dec = lng || !one(4);
#endif
	Bytes b; if (dec && kind >= 0) b = disc.data[disc.c1] ? disc.dat : Bytes(512); else if (kind >= 0) b = load(p);
	u64 n = cdm_mount(dec ? p.c_str() : ""); if (dec && n != b.size()) FAIL("%s is %llu bytes, not %zu", p.c_str(), (unsigned long long)n, b.size());
	if (verb) printf("%s, %d tracks%s\n", p.c_str(), disc.cl - disc.c1 + 1, dec ? "" : ", a Main without CDs");
	insert(4, b, true);
}
static bool plays() { return pl.run && !pl.pause && pl.n < pl.len * 588ull; }
// a reset of the bus at any time in a command for Main
static void latecd() {
	if (un[4].ua || un[4].ub || un[4].want.size() < 512 || plays()) return;
	doing = "a command for Main given up"; quiet(); Bytes c[2] = {{0x43, 0, 0, 0, 0, 0, 0, 0, u8(4 + rn(40)), 0}, {0x42, 0, 0x40, 1, 0, 0, 0, 0, 16, 0}}; if (one(2)) std::swap(c[0], c[1]);
	lo = pl.n; bool was = rstd; oncmd = [&] { model(4, c[0], 0); un[4].key = un[4].asc = un[4].q = 0; rstd = was; };   // the core does not take its reply
	sheld = one(3); sfrom = nsd + rn(2); suntil = ~0ull;    // the CDB's block or the reply's
	wr(4, 4); give(0x42, [&] { Bytes x = {0x80}; x.insert(x.end(), c[0].begin(), c[0].end()); return x; }(), 0);
	for (int i = 0; i < 3000000 && !t->irq && !(nsd >= sfrom && (t->sd_rd | t->sd_wr | t->sd_ack) >> 4 & 1); i++) tick();
	for (int i = rn(20000); i; i--) tick();
	if (t->irq || !stuck()) FAIL("not stuck");
	suntil = cyc + 1 + rn(one(2) ? 300 : 60000); command(4, c[1], 0); nlcd++; quiet(); if (oncmd) FAIL("no command for Main");
}
static void cutcd() {
	if (un[4].ua || un[4].ub || un[4].want.size() < 512) return;
	static const u8 ops[] = {0x42, 0x43, 0x45, 0x48, 0x4B, 0x1B, 0xC4}; Bytes c(10); c[0] = ops[rn(7)]; c[4] = disc.c1; c[8] = 20; if (c[0] == 0x1B) c.resize(6);
	doing = "reset in a command for Main"; u32 was = ncmd; lo = pl.n; win = true; wr(4, 4); give(0x42, [&] { Bytes x = {0x80}; x.insert(x.end(), c.begin(), c.end()); return x; }(), 0);
	for (int i = rn(one(2) ? 3000 : 30000); i && !t->irq; i--) tick();
	bool in = one(2); if (in) { t->rst = 1; for (int i = 0; i < 40; i++) tick(); t->rst = 0; for (int i = 0; i < 3000; i++) tick(); }   // the machine's
	else { wr(3, 3); if (!wait() || !(ir & 0x80)) FAIL("reset %02x", ir); }
	quiet(); if (ncmd - was > 1) FAIL("a command for Main came twice");
	withsound([&] { if (ncmd != was) model(4, c, 0); pl.run = false; rstd = true; return 0; });
	volok = false; bs2k = false; tbs = 0; chip(); ncut++; if (in) scsirst(); wr(3, 1);
	un[4].key = un[4].asc = un[4].q = 0; command(4, {0, 0, 0, 0, 0, 0}, 0);
}
// a full ring outlasts a Main that is away for most of what it holds
static void stall() {
	newcd(2, 900); doing = "stall"; command(4, {0, 0, 0, 0, 0, 0}, 0); command(4, {0x48, 0, 0, 0, u8(disc.cl), 0, 0, u8(disc.cl), 0, 0}, 0); if (!pl.run) FAIL("no play");
	command(4, {0x4B, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 0); int h = hslow; hslow = 1; for (int i = 0; i < 40000; i++) { tick(); if (t->sd_rd >> 4 & 1) i = 0; } hslow = h;
	command(4, {0x4B, 0, 0, 0, 0, 0, 0, 0, 1, 0}, 0);
	while (hs > 1) tick(); u64 d = ndry, n = pl.n; hold = true; for (int i = 0; i < 4900000; i++) tick(); hold = false;
	for (int i = 0; i < 300000; i++) tick();
	if (ndry != d || pl.n - n < 138000) FAIL("%llu ticks without a sample, %llu with one", (unsigned long long)(ndry - d), (unsigned long long)(pl.n - n));
}
static void random(int id) {
	if (id == 5 && lost && un[5].want.empty()) { command(5, {0, 0, 0, 0, 0, 0}, 0); lost = gu.on; return; }
	static const u8 ops[] = {0, 1, 3, 3, 4, 8, 8, 8, 8, 0x0A, 0x0A, 0x0A, 0x0B, 0x12, 0x12, 0x15, 0x15, 0x16, 0x17, 0x1A, 0x1A, 0x1B, 0x1D, 0x1E, 0x25, 0x25,
		0x28, 0x28, 0x28, 0x28, 0x2A, 0x2A, 0x2A, 0x2A, 0x2B, 0x2F, 0x35, 0x35, 0x55, 0x5A, 0x09, 0xC1, 0xA8, 0x3E, 0x3E, 0x3F};
	static const u8 tops[] = {8, 8, 8, 8, 8, 8, 8, 8, 0x0A, 0x0A, 0x0A, 0x0A, 0x11, 0x11, 0x11, 0x11, 0x11, 0x10, 0x10, 1, 0x19, 0x2B, 0x34, 0x34, 5, 0x1B, 0x15, 0x15, 0x1A, 3, 3, 3, 0};
	static const u8 cops[] = {0x42, 0x42, 0x42, 0x43, 0x43, 0x44, 0x45, 0x45, 0x47, 0x47, 0x48, 0x48, 0x48, 0x49, 0x4B, 0x4B, 0x4B, 0xA5, 0xA9, 0xC0, 0xC4, 0xC4, 0xC6, 0xC7, 0xC8, 0xC9, 0x1B, 0x15, 0x1A, 3, 3};
	static const u8 pg[] = {0, 1, 3, 4, 14, 63, 5, 16};
	if (id == 5 && lost && !un[5].ua && !un[5].ub && !un[5].want.empty() && !tul) { lost = false; tpos = 1; command(5, {1, 0, 0, 0, 0, 0}, 0); if (tpos) lost = true; return; }
	if (id == 5 && lost && !un[5].want.empty()) { command(5, {0, 0, 0, 0, 0, 0}, 0); if (tul) command(5, {0x1B, 0, 0, 0, 1, 0}, 0); return; }
	u8 op = id == 5 && !one(6) ? tops[rn(sizeof tops)] : id == 4 && one(2) ? cops[rn(sizeof cops)] : ops[rn(sizeof ops)]; int g = op >> 5;
	Bytes c(g == 0 || g == 3 || g == 4 ? 6 : g == 5 ? 12 : 10);
	for (auto &x : c) x = one(2) ? 0 : rnd();
	c[0] = op; c[1] = one(30) ? rnd() : 0; int lun = one(40) ? rn(8) : 0;
	u32 bk = un[id].want.size() / (id == 4 && bs2k ? 2048 : 512), l = one(20) ? rnd() : bk ? rn(bk) : 0, k = 1 + rn(one(3) ? 3 : one(6) ? 200 : 40);
	if (!one(20) && l + k > bk && bk > k) l = bk - k;
	if (one(30)) k = 0;
	if (op == 8 || op == 0x0A) { c[1] |= l >> 16 & 31; c[2] = l >> 8; c[3] = l; c[4] = k; }
	if (op == 0x28 || op == 0x2A || op == 0x2F) { c[2] = l >> 24; c[3] = l >> 16; c[4] = l >> 8; c[5] = l; c[7] = one(60); c[8] = k; }
	if (op == 0x3E || op == 0x3F) { c[2] = l >> 24; c[3] = l >> 16; c[4] = l >> 8; c[5] = l; c[7] = one(9) ? rn(5) : 2; c[8] = one(9) ? rnd() : 0; }
	if (op == 0x2A && one(4)) c[1] = 8;
	if (op == 0x12 || op == 3) { c[4] = one(3) ? rnd() : 36; c[1] = op == 0x12 && one(8); }
	if (op == 0x1A || op == 0x5A) { c[1] = one(3) ? 8 : 0; c[2] = pg[rn(8)] | (rnd() & 0xC0); if (one(2)) c[op == 0x1A ? 4 : 8] = 255; if (op == 0x5A && !one(5)) c[7] = 0; }
	if (op == 0x15) c[4] = one(3) ? rnd() : 12;
	if (op == 0x55) { c[7] = one(9); c[8] = one(3) ? rnd() : 16; }
	if (op == 0x1D) c[3] = one(9);
	if (id == 7 && op == 4) c[1] = one(2) ? 0x10 : 0;
	if (op == 0x2F) c[1] = one(2) ? 2 : 0;
	if (id == 5) {
		if (op == 8 || op == 0x0A) {
			c[1] = one(12) ? 3 : rn(3); static const u32 z[] = {512, 100, 1024, 77}; u32 v = c[1] & 1 ? 1 + rn(one(4) ? 40 : 8) : one(3) ? z[rn(4)] : 1 + rn(one(4) ? 20000 : 1500);
			if (c[1] == 1 && tbs > 20000) c[1] = 0;         // megabytes: too long
			if (one(30)) v = 0;
			c[2] = v >> 16; c[3] = v >> 8; c[4] = v;
		}
		if (op == 0x11) { int32_t v = rn(one(3) ? 100 : 6); if (one(2)) v = -v; c[1] = one(9) ? rn(8) : one(6) ? 3 : rn(2); c[2] = v >> 16; c[3] = v >> 8; c[4] = v; }
		if (op == 0x10) { c[1] = one(20) ? 2 : 0; c[2] = c[3] = 0; c[4] = rn(4); }
		if (op == 0x2B) { u32 v = rn(200); c[3] = one(40); c[4] = 0; c[5] = v >> 8; c[6] = v; }
		if (op == 0x15) c[4] = 12;
		if (op == 0x1B) c[4] = !one(3);
	}
	if (id == 4 && op >= 0x42) {
		u32 lo = disc.out, a = one(20) ? rnd() : rn(lo + 2), b = one(20) ? rnd() : one(2) ? rn(3) : rn(60); auto tk = [] { return one(9) ? rn(110) : disc.c1 + rn(std::max(disc.cl - disc.c1, 0) + 1); };
		auto be = [&](int i, u32 v) { for (int k = 0; k < 4; k++) c[i + k] = v >> (24 - 8 * k); };
		if (op == 0x42 || op == 0x43 || op == 0x44 || op == 0xC4) { c[1] = rn(2) * 2; c[2] = 0; c[7] = one(3); c[8] = one(3) ? rnd() : 64; }
		if (op == 0x42) { c[2] = one(4) ? 0 : 0x40; c[3] = one(9) ? rnd() : 1 + rn(3); }
		if (op == 0x43) { c[6] = one(4) ? 0xAA : one(2) ? tk() : 0; c[7] = rn(4); c[9] = one(12) ? 0x40 : 0; }
		if (op == 0x44 || op == 0x45 || op == 0xC8 || op == 0xA5) be(2, a);
		if (op == 0x45 || op == 0xC8 || op == 0x49) { c[7] = one(9); c[8] = b; }
		if (op == 0xA5 || op == 0xA9) be(6, b);
		if (op == 0x47 || op == 0xC7) { u32 e = a + b + (one(12) ? 0 : 150); a += one(12) ? 0 : 150; c[3] = a / 4500; c[4] = a / 75 % 60; c[5] = a % 75; c[6] = e / 4500; c[7] = e / 75 % 60; c[8] = e % 75; }
		if (op == 0x48 || op == 0xC6) { c[4] = tk(); c[7] = tk(); }
		if (op == 0x49 || op == 0xA9) { be(2, rn(20) - 5); c[op == 0x49 ? 6 : 10] = tk(); }
		if (op == 0xC9) { c[7] = one(20); c[8] = one(5) ? rn(20) : 14; }
	}
	if (id == 4 && op == 0x15) c[4] = one(2) ? 20 : 28;
	command(id, c, lun);
}
// all that OpenVMS's disk and tape drivers send, to all drives
static void vms() {
	static const Bytes l[] = {{0, 0, 0, 0, 0, 0}, {1, 0, 0, 0, 0, 0}, {3, 0, 0, 0, 255, 0}, {3, 0, 0, 0, 0x13, 0}, {7, 0, 0, 0, 0, 0}, {8, 0, 0, 0, 1, 0}, {8, 2, 0, 2, 0, 0}, {0x0B, 0, 0, 0, 0, 0},
		{0x12, 0, 0, 0, 36, 0}, {0x15, 0x10, 0, 0, 20, 0}, {0x15, 0, 0, 0, 12, 0}, {0x55, 0x10, 0, 0, 0, 0, 0, 0, 20, 0}, {0x16, 0, 0, 0, 0, 0}, {0x17, 0, 0, 0, 0, 0}, {0x18, 0, 0, 0, 0, 0},
		{0x1A, 0, 0x3F, 0, 255, 0}, {0x1A, 0, 0, 0, 255, 0}, {0x5A, 0, 0x3F, 0, 0, 0, 0, 0, 255, 0}, {0x1B, 1, 0, 0, 0, 0}, {0x1B, 1, 0, 0, 1, 0}, {0x1B, 1, 0, 0, 3, 0}, {0x1C, 0, 0, 0, 6, 0}, {0x1D, 4, 0, 0, 0, 0},
		{0x1E, 0, 0, 0, 1, 0}, {0x1E, 0, 0, 0, 0, 0}, {0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {0x37, 0, 0, 0, 0, 0, 0, 0, 4, 0}, {0x3E, 0, 0, 0, 0, 0, 0, 2, 0, 0}, {0x3F, 0, 0, 0, 0, 0, 0, 2, 0, 0},
		{0x43, 0, 0, 0, 0, 0, 0, 3, 0x16, 0}, {0x48, 0, 0, 0, 3, 1, 0, 0x0B, 1, 0}, {0x4B, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {0x4B, 0, 0, 0, 0, 0, 0, 0, 1, 0}, {0x45, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {0x47, 0, 0, 0, 2, 0, 0, 2, 0, 0},
		{0x42, 0, 0x40, 1, 0, 0, 0, 0, 0x30, 0}, {0x10, 0, 0, 0, 1, 0}, {0x11, 1, 255, 255, 255, 0}, {0x34, 0, 0, 0, 0, 0, 0, 0, 0, 0}, {0x19, 1, 0, 0, 0, 0}, {1, 0, 0, 0, 0, 0}};
	for (int id : {0, 2, 4, 5, 7}) for (int p : {1, 0x41, 3, 4, 5, 8}) {   // to put a disk online
		command(id, {0x5A, 0, u8(p), 0, 0, 0, 0, 0, 255, 0}, 0); command(id, {3, 0, 0, 0, 255, 0}, 0);
		command(id, {0x1A, 0, u8(p), 0, 255, 0}, 0); command(id, {3, 0, 0, 0, 255, 0}, 0);
	}
	for (int id : {0, 2, 4, 5, 7}) for (const Bytes &c : l) { command(id, c, 0); if (one(2)) command(id, {3, 0, 0, 0, 0x13, 0}, 0); }
}
#include "swaps.h"
#include "errors.h"
#include "longs.h"
#include "senses.h"
#include "bootdrv.h"
static bool req1() { return rqbit; }
static void clr1() { rqbit = false; }
static bool unread() { return t->irq; }
static void bfore(u32 v, u32 n) { strict = true; }
static void bafter(u32 v, u32 n, const Bytes *want) { strict = false; if (want) for (u32 i = 0; i < n; i++) if (mem[phys(v + i)] != (*want)[i]) FAIL("byte %u of %u is %02x, not %02x", i, n, mem[phys(v + i)], (*want)[i]); }
static u32 bsize(int id) { return un[id].want.size() / 512; }
static Bytes bblk(int id, u32 b) { return Bytes(un[id].want.begin() + b * 512, un[id].want.begin() + b * 512 + 512); }
static void bbus() { busreset(); }
static void bstall(u32 n) { sheld = one(2); sfrom = nsd; suntil = cyc + n; }
static void bquiet() { strict = false; quiet(); }
// nothing left to tell, before and, for the model, after
static void btold() { for (int id : {0, 4}) do command(id, {0, 0, 0, 0, 0, 0}, 0); while (un[id].ua || un[id].ub); }
static void bstart() { quiet(); chip(); scsirst(); btold(); quiet(); rqbit = false; }
static void bend() { chip(); scsirst(); quiet(); memcpy(ref, mem, MB); btold(); }
int main(int argc, char **argv) {
	Verilated::commandArgs(argc, argv);
	auto num = [](const char *n, u64 d) { const char *v = Verilated::commandArgsPlusMatch(n); return v && *v ? strtoull(v + strlen(n) + 2, 0, 0) : d; };
	u64 seed = num("seed", 1), n = num("n", 400), only = num("only", 0);
	verb = *Verilated::commandArgsPlusMatch("v"); rs = seed * 0x9E3779B97F4A7C15ull | 1; setvbuf(stdout, 0, _IOLBF, 0);
	Verilated::randReset(2); Verilated::randSeed(seed + 1);
	t = new Vka49_scsi; t->guard = 0; t->rst = 1; t->iorst = 0; t->sd_ack = 0; t->img_mounted = 0;
	t->dk_busy = t->dk_dout_ready = 0; t->go_chip = t->go_adr = t->go_map = 0; cddir = "/tmp/cdXXXXXX"; if (const char *d = getenv("TMPDIR")) cddir = std::string(d) + "/cdXXXXXX"; if (!mkdtemp(&cddir[0])) FAIL("no directory");
	for (bool &x : nmain) x = num("new", seed & 1); lmain = seed & 2;
	for (int i = 0; i < 10; i++) tick();
	for (auto &x : mem) x = rnd();
	memcpy(ref, mem, MB);
	mount(0, 700 + rn(500), 0); mount(2, 300, 1);
	t->rst = 0; if (one(2)) newcd(0);
	mslow = one(2) ? 3 : 30; hslow = one(2) ? 100 : 4000;
	chiptest(); chip(); scsirst(); bigdisk(1u << 25, 0xFFFFFE); bigdisk(0x600005, 0x600004);
	if (u64 k = num("boot", 0)) { rqkept = rqold = num("old", 0); bv = verb; newcd(0); boots(k); printf("%d boots, %d tries wrong\n", nboot, nwrong); return 0; }
	for (u64 i = 0; i < n; i++) {
		if (one(40)) { doing = "mount"; int id = one(3) ? 4 : rn(4); quiet(); if (id == 4) newcd(one(5) ? -1 : 0); else mount(id, one(5) ? 0 : 200 + 4 * rn(300), one(3)); }
		if (one(40) || !i) { doing = "tape"; quiet(); newtape(); if (one(9)) insert(5, Bytes(), 0); }
		if (one(60) || i == 1) { static const u32 z[] = {0, 1440, 2880, 5760}; doing = "floppy"; quiet(); mount(7, one(3) ? z[rn(4)] : 64 + rn(200), one(3)); }
		if (one(40) || i == 2) { newcd(one(3) ? rn(5) : 2 + rn(3)); if (one(2)) command(4, {0, 0, 0, 0, 0, 0}, 0); }
		if (dec && i == 5 && seed % 4 == 0) stall();
		if (one(60)) cutcd();
		if (one(40)) latecd();
		if (plays() && one(4)) { doing = "play on"; for (u64 k = one(3) ? 4000000 : rn(100000); k && plays(); k--) tick(); if (!plays() && !one(3)) command(4, {0x42, 0, 0x40, 1, 0, 0, 0, 0, 16, 0}, 0); }
		int id = one(12) ? rn(8) : one(3) ? 5 : one(2) ? 4 : one(5) ? 7 : one(3) ? 2 : 0;
		maygive = true; random(id); maygive = false;
		if (gu.on) {
			int g = gu.id; while (gu.on) random(one(2) ? g : rn(8));
			doing = "after giving up"; quiet(); if (g != 5 && un[g].img != un[g].want) FAIL("image");
		}
		if (i == 3) vms();
		if (i == 6) { selunread(); boots(6); }
		if (i == 4 && seed % 8 == 1) selgap();
		if (i == 8) for (int k = 0; k < 3; k++) for (int h = 0; h < 4; h++) for (int m = 0; m < (h == 3 ? 2 : 3); m++) if (h < 3 || m) oldrequest(k, h, m);
		if (i == 5) { bool w = one(2); longstall(w); longstall(!w); }
		if (i == 6 || one(60)) { lostflush(true); lostflush(false); }
		if (i == 7) { longflush(false); longflush(true); }
		if (i == 9 && !only || only == 1) swaps(num("kind", -1), seed);
		if (i == 9 && !only || only == 2) blind();
		if (i == 9 && !only || only == 3) modes();
		if (i == 9 && !only || only == 4) sizes();
		if (i == 9 && !only || only == 5) cdgone();
		if (i == 9 && !only || only == 6) errors(num("kind", -1));
		if (i == 9 && !only || only == 7) longs(num("kind", -1));
		if (i == 9 && !only || only == 8) senses();
		if (only) return 0;
	}
	printf("seed %llu: %llu commands, %llu bytes by DMA, %llu image requests (%llu through DDR3), %llu samples, %u commands for Main, %d resets, %d in them, %d aborts, %d map errors, %d given up, %d old requests, %d writes after it, %d for Main, %u flushed, %u odd acks, %d boots, %u long, %llu clocks\n", (unsigned long long)seed,
	       (unsigned long long)done, (unsigned long long)moved, (unsigned long long)nsd, (unsigned long long)ndk, (unsigned long long)nsmp, ncmd, nkill, ncut, nabt, nmap, ngive, noldrq, nlate, nlcd, nflc, nodd, nboot, nlong, (unsigned long long)cyc);
	std::system(("rm -r " + cddir).c_str()); delete t; return 0;
}
