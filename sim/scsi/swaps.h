// swaps.h - what hangs on one moment of a command, for tb_scsi
struct Raw { u8 s; Bytes in; };
static Raw raw(int id, const Bytes &c, const Bytes &out = Bytes()) {
	Raw r; u32 p = 0; Bytes x = {0x80}; x.insert(x.end(), c.begin(), c.end()); wr(3, 1); wr(4, id); give(0x42, x, 0); want(0x18);
	while ((st & 7) < 2) {
		bool in = st & 1; u32 n = in ? 1 + rn(6000) : std::min<u32>(1 + rn(6000), out.size() - p), a = rn(1 << 20); if (!n) FAIL("more data out than %u", p);
		mapall(a, n); if (!in) for (u32 i = 0; i < n; i++) mem[phys(a + i)] = out[p + i];
		adr(a, in); count(n); wr(3, 0x90); want(0x10); n -= tc; p += n;
		if (in) for (u32 i = 0; i < n; i++) r.in.push_back(mem[phys(a + i)]);
	}
	if ((st & 7) != 3) FAIL("phase %d", st & 7);
	wr(3, 0x11); want(8, 7); r.s = rd(2); rd(2); wr(3, 0x12); want(0x20, 0); return r;
}
static u32 rawsense(int id) { Bytes b = raw(id, {3, 0, 0, 0, 18, 0}).in; return b.size() < 18 ? 0 : (b[2] & 15) << 8 | b[12]; }
static void settle(int id) { for (int i = 0; raw(id, {0, 0, 0, 0, 0, 0}).s; i++) if (rawsense(id) >> 8 != 6) return; else if (i > 4) FAIL("unit attention for ever"); }
static void resync() {
	swapat = swapreq = ~0ull; quiet(); chip(); scsirst(); mount(0, 200, 0); mount(7, 100, 0); newtape(); newcd(0);
	for (int id : {0, 4, 5, 7}) { Unit &u = un[id]; u.key = u.asc = u.q = 0; u.inv = u.ub = false; } memcpy(ref, mem, MB);
}
static Bytes some(u32 n) { Bytes b(n); for (auto &x : b) x = rnd(); return b; }
// GOOD: the old image has or gave everything. Else unit attention. The new image stays as it is.
// which: a kind, or -1 for a quarter of them
static void swaps(int which, u32 seed) {
	enum { WR, WRFIX, MARKS, ERASE, RD, SPACE, FWR, FRD, FFMT, DWR, DRD, KINDS };
	static const char *nm[] = {"tape write", "tape write, fixed", "filemarks", "erase", "tape read", "space", "floppy write", "floppy read", "format", "disk write", "disk read"};
	int h = hslow; sfrom = ~0ull;
	for (int k = 0; k < KINDS; k++) {
		if (which < 0 ? (k + seed) % 4 : k != which) continue;
		int id = k < FWR ? 5 : k < DWR ? 7 : 0; u64 len = 0, nreq = 0; Bytes c, out, img(id == 5 ? 1200 * 512 : 120 * 512), good; u32 n = 40 * 512; bool rd = k == RD || k == FRD || k == DRD;
		if (id == 5) put32(img, 0, 0xFFFFFFFF); else img = some(img.size());
		if (k == RD || k == SPACE) { u32 l = k == RD ? 20001 : 100, at = 0; for (int i = k == RD ? 1 : 300; i; i--) { put32(img, at, l); for (u32 j = 0; j < l; j++) img[at + 4 + j] = rnd(); put32(img, at + 4 + l + (l & 1), l); at += 8 + l + (l & 1); } put32(img, at, 0xFFFFFFFF); }
		if (id != 5 && !rd && k != FFMT || k == WRFIX) out = some(n); if (k == WR) out = some(20001);
		c = k == WR ? Bytes{0x0A, 0, 0, 0x4E, 0x21, 0} : k == WRFIX ? Bytes{0x0A, 1, 0, 0, 40, 0} : k == MARKS ? Bytes{0x10, 0, 0, 4, 0x4C, 0} : k == ERASE ? Bytes{0x19, 0, 0, 0, 0, 0} : k == RD ? Bytes{8, 0, 0, 0x4E, 0x21, 0}
			: k == SPACE ? Bytes{0x11, 0, 0, 1, 0x22, 0} : k == FFMT ? Bytes{4, 0, 0, 0, 0, 0} : Bytes{u8(rd ? 0x28 : 0x2A), 0, 0, 0, 0, 30, 0, 0, 40, 0};
		for (int i = -1; i < int(nreq) + 10; i++) {               // -1: no swap; each request; any time
			char w[80]; snprintf(w, 80, "image changed in: %s, %d", nm[k], i); doing = w; hslow = 4000;
			quiet(); insert(id, img, 0); settle(id);
			if (k == WRFIX) if (raw(5, {0x15, 0, 0, 0, 12, 0}, {0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 2, 0}).s) FAIL("block length");
			quiet(); swid = id; swnew = some(i & 1 ? 1500 * 512 : 100 * 512); swapped = 0; u64 q = nsd, c0 = cyc;
			if (i >= int(nreq)) swapat = cyc + rn(len + len / 8); else if (i >= 0) swapreq = nsd + i;
			Raw r = raw(id, c, out);
			if (i < 0) { quiet(); len = cyc - c0; nreq = nsd - q; if (r.s) FAIL("status %02x", r.s); good = un[id].img; if (rd ? r.in != Bytes(img.begin() + (k == RD ? 4 : 30 * 512), img.begin() + (k == RD ? 20005 : 70 * 512)) : k != SPACE && k != ERASE && good == img) FAIL("nothing done"); continue; }
			bool in = swapped; u32 e = r.s ? rawsense(id) : 0; swapreq = ~0ull; if (!in) swapat = 0; for (int j = 0; j < 40 || !swapped; j++) tick(); swapat = ~0ull; quiet();
			if (un[id].img != swnew) { u32 m = 0, f = 0; for (u32 j = swnew.size(); j--;) if (un[id].img[j] != swnew[j]) m++, f = j; FAIL("%u bytes of the new image changed, from %u on", m, f); }
			if (r.s && (!in || e != 0x628)) FAIL("status %02x, sense %03x", r.s, e);
			u32 m = k == WR ? 20014 : k == WRFIX ? 40 * 520 + 4 : k == MARKS ? 4404 : good.size();       // behind the end mark: anything
			if (!r.s && (rd ? r.in != Bytes(img.begin() + (k == RD ? 4 : 30 * 512), img.begin() + (k == RD ? 20005 : 70 * 512)) : !std::equal(good.begin(), good.begin() + m, swold.begin()))) FAIL("GOOD, but not done on the old image");
		}
	}
	hslow = h; resync();
}
// INTR read at each clock around the interrupt, by a driver that does not look first: told once
static void blind() {
	quiet(); insert(0, Bytes(200 * 512), 0); chip(); scsirst(); settle(0); static const u8 v[] = {0x18, 8, 0x20};
	for (int k = 0; k < 3; k++) for (int d = -1, at = 0; d < 26; d++) {
		char w[80]; snprintf(w, 80, "INTR %02x read blind, %d", v[k], d); doing = w; quiet(); wr(3, 1); wr(4, 0);
		if (k) { give(0x42, {0x80, 0, 0, 0, 0, 0, 0}, 0); want(0x18, 3); } if (k > 1) { wr(3, 0x11); want(8, 7); rd(2); rd(2); }
		if (k) wr(3, k == 1 ? 0x11 : 0x12); else give(0x42, {0x80, 0, 0, 0, 0, 0, 0}, 0);
		if (d < 0) { while (!t->irq) { tick(); at++; } want(v[k]); }
		else {
			for (int i = at - 22 + d; i > 0; i--) tick(); u8 r = rd(5); for (int i = 0; i < 2000; i++) tick();
			if (r && r != v[k]) FAIL("INTR %02x", r); if (r && t->irq) FAIL("told twice"); if (!r) { if (!t->irq) FAIL("lost"); want(v[k]); }
		}
		if (!k) { wr(3, 0x11); want(8, 7); } if (k < 2) { rd(2); rd(2); wr(3, 0x12); want(0x20, 0); }
	}
	resync();
}
// the block lengths set with MODE SELECT: a reset of the chip or of the board's
// options is none of the drives; those of the bus and the machine are
static void modes() {
	for (int how = 0; how < 4; how++) {
		static const char *nm[] = {"chip", "options", "bus", "machine"}; doing = std::string("modes after a reset of the ") + nm[how]; quiet(); chip(); scsirst(); settle(4); settle(5);
		if (raw(4, {0x15, 0, 0, 0, 12, 0}, {0, 0, 0, 8, 0, 0, 0, 0, 0, 0, 8, 0}).s || raw(5, {0x15, 0, 0, 0, 12, 0}, {0, 0, 0, 8, 0, 0, 0, 0, 0, 1, 2, 3}).s) FAIL("MODE SELECT");
		if (how & 1) { (how == 3 ? t->rst : t->iorst) = 1; for (int i = 0; i < 40; i++) tick(); t->rst = t->iorst = 0; for (int i = 0; i < 40; i++) tick(); }
		for (int i = 0; i < 2; i++) {
			if (how == 2 && !i) { wr(3, 3); want(0x80, 0); wr(3, 1); } else chip();
			Bytes a = raw(4, {0x1A, 0, 0x3F, 0, 255, 0}).in, b = raw(5, {0x1A, 0, 0x3F, 0, 255, 0}).in; if (a.size() < 12 || b.size() < 12) FAIL("MODE SENSE");
			u32 x = a[9] << 16 | a[10] << 8 | a[11], y = b[9] << 16 | b[10] << 8 | b[11]; if (x != (how < 2 ? 2048 : 512) || y != (how < 2 ? 0x10203 : 0)) FAIL("block lengths %u, %u", x, y);
		}
	}
	resync();
}
// READ CAPACITY and MODE SENSE while the size changes: the old one or unit attention
static void sizes() {
	doing = "sizes during a mount"; quiet(); const u32 z[] = {0x10300, 0x50607};
	for (int k = 0; k < 2; k++) {
		Bytes c = k ? Bytes{0x1A, 0, 4, 0, 255, 0} : Bytes{0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0}, was; int len = 0;
		for (int d = -1; d < len; d += d < 0 ? 1 : 3) {
			swid = 0; swnew = Bytes(512); swsize = z[0] * 512; swapat = 0; swapped = 0; while (!swapped) tick(); for (int i = 0; i < 60; i++) tick(); if (d < 1) settle(0); else { raw(0, {0, 0, 0, 0, 0, 0}); }
			swsize = z[1] * 512; wr(3, 1); wr(4, 0); Bytes x = {0x80}; x.insert(x.end(), c.begin(), c.end()); swapped = 0;
			if (d >= 0) swapat = cyc + 80 + d; u64 c0 = cyc; give(0x42, x, 0); while (!t->irq) tick(); if (d < 0) len = cyc - c0; want(0x18); Bytes in;
			while ((st & 7) == 1) { wr(3, 0x10); want(0x10); in.push_back(rd(2)); }
			wr(3, 0x11); want(8, 7); u8 s = rd(2); rd(2); wr(3, 0x12); want(0x20, 0);
			if (d < 0) was = in; if (!s && in != was) FAIL("%02x, %d clocks: %02x %02x %02x %02x, not %02x %02x %02x %02x", c[0], d, in[k * 13 + 0], in[k * 13 + 1], in[k * 13 + 2], in[k * 13 + 3], was[k * 13], was[k * 13 + 1], was[k * 13 + 2], was[k * 13 + 3]);
			if (s && rawsense(0) != 0x628) FAIL("status %02x", s);
		}
	}
	swsize = 0; resync();
}
// a new disc withdraws the drive's request: its lane is free for the player
static void cdgone() {
	quiet(); newcd(0); doing = "CD request withdrawn"; settle(4); quiet(); sheld = false; sfrom = nsd; suntil = ~0ull;
	wr(3, 1); wr(4, 4); give(0x42, {0x80, 8, 0, 0, 0, 1, 0}, 0); want(0x18, 1); mapall(0, 512); adr(0, 1); count(512); wr(3, 0x90); for (int i = 0; !(t->sd_rd & 16); i++) { tick(); if (i > 20000) FAIL("no request"); }
	mount(4, 400, true); for (int i = 0; i < 20; i++) tick(); if (t->sd_rd & 16) FAIL("not withdrawn"); if (CDA(ao)) FAIL("the lane is still the drive's");
	suntil = cyc; sfrom = ~0ull; resync();
}
