// The chip accesses of VMS's polled boot driver, in order: it
// waits for bit 1 of INT_REQ, never for the chip. With it VMS reads the CD
// after its shutdown, straight after a bus reset, a chip reset and whatever
// the disk driver left. The bench gives bus, tick, mapall, phys and:
static bool req1(); static void clr1();            // the board's request, INT_REQ bit 1
static bool unread();                              // the chip's
static void bfore(u32 v, u32 n), bafter(u32 v, u32 n, const Bytes *want);
static u32 bsize(int id); static Bytes bblk(int id, u32 lba); static void bbus(), bstall(u32 n), bquiet(), bstart(), bend();
static int gapmin, gapmax; static u32 rdly = 20000; static bool rqkept, bv;
static int nboot, nwrong; static u8 bst, bir;
static void rest(u32 n) { while (n--) tick(); }
static void bw(int n, u8 v) { if (bv) printf("  %d < %02x\n", n, v); bus(0, n * 4, 1, v, 1); rest(gapmin + rn(gapmax)); }
static u8 br(int n) { u8 r = bus(0, n * 4, 0, 0, 15); if (bv) printf("  %d > %02x\n", n, r); rest(gapmin + rn(gapmax)); return r; }
// 1, 54 hex, or 22C: none in time. What the poll must find: INTR and the phase
static int bpoll(u8 in, int p) {
	bool q = false; for (u32 k = 0; !q; k++) { if (k > (rqkept ? 1000000 / (gapmin / 4 + 1) : 2000000)) { if (rqkept) return 0x22C; FAIL("boot driver: no interrupt, wants INTR %02x", in); } q = req1(); rest(gapmin / 4 + 1); }
	bst = br(4); bir = br(5); clr1(); rest(gapmin / 2 + 1); if (bv) printf("  poll: STAT %02x INTR %02x\n", bst, bir);
	if (!rqkept && (bir != in || !(bst & 0x80) || p >= 0 && (bst & 7) != p)) FAIL("boot driver: poll finds STAT %02x INTR %02x, not INTR %02x phase %d", bst, bir, in, p);
	return bir & 0x18 || !(bir & 0xC0) ? 1 : 0x54;
}
static bool bph(int p) {
	int q = br(4) & 7; if (q == 7 && p != 7) FAIL("boot driver: HALT, phase 7 instead of %d", p);
	return q == p;
}
static int bio(int id, const Bytes &c, u32 v, u32 n, u8 &status) {
	status = 0xFF; int r;
	bw(4, id); bw(3, 1); bw(2, 0x80); for (u8 x : c) bw(2, x); bw(3, 0x42);
	r = bpoll(0x18, -1); br(4);
	if (r == 1 && n) {
		if (bph(1)) {
			bw(3, 1); bw(12, br(12) | 4); bus(1, 0, 1, v, 15); bw(0, n); bw(1, n >> 8); bus(1, 4, 1, 1, 15); bfore(v, n); bw(3, 0x90);
			r = bpoll(0x10, 3); if (r == 1 && br(7) & 31 && !rqkept) FAIL("boot driver: bytes left in the FIFO"); bw(12, br(12) & ~4);
		} else if (!bph(3)) r = 0x54;
	}
	if (r == 1) { bw(3, 1); if (!bph(3)) r = 0x54; }
	if (r == 1) {
		bw(3, 0x11); r = bpoll(8, 7); status = br(2);
		if (r != 1) ; else if (!bph(7)) r = 0x54; else { if (br(2) && !rqkept) FAIL("boot driver: message"); bw(3, 0x12); bpoll(0x20, 0); }
	}
	br(5); return r;
}
// how: 1 bus reset, 2 chip reset, 3 both
static void bootdrv(int id, int how) {
	static const u32 at[] = {0x1400, 0x1450, 0x1502, 0x15FC, 0x1401, 0x17FF};
	if (how & 1) { bw(3, 3); rest(3000); bw(3, 0); bbus(); }
	if (how & 2) { bw(3, 2); bw(3, 0); }
	bw(5, 0x99); bw(8, 0x16); bw(8, br(8) & ~0x20); bw(9, 5);
	if (how == 1) { bir = br(5); if (bir != 0x80) FAIL("INTR %02x after a bus reset", bir); clr1(); }
	auto go = [&](const Bytes &c, u32 n, int most, const Bytes *want) {
		for (int k = 1;; k++) {
			u32 v = at[rn(6)]; u8 s, q; if (n) mapall(v, n); int r = bio(id, c, v, n, s); if (n) bafter(v, n, r == 1 && !s ? want : 0);
			if (r == 1 && !s) return;
			if (r == 1 && s == 2) { mapall(0x1600, 18); bio(id, {3, 0, 0, 0, 18, 0}, 0x1600, 18, q); bafter(0x1600, 18, 0); } else { nwrong++; if (r == 0x22C) { bw(3, 3); rest(3000); bw(3, 0); bbus(); clr1(); br(5); bw(3, 2); bw(3, 0); bw(5, 0x99); bw(8, 0x16); bw(9, 5); } }
			if (k == most) FAIL("boot driver: %02x fails %d times, last %x, status %02x, STAT %02x", c[0], k, r, s, bst);
			rest(rdly);
		}
	};
	go({0x12, 0, 0, 0, 36, 0}, 36, 16, 0); go({0, 0, 0, 0, 0, 0}, 0, 16, 0); go({0x25, 0, 0, 0, 0, 0, 0, 0, 0, 0}, 8, 4, 0);
	u32 l = rn(bsize(id) - 80);
	auto read = [&](u32 b, u32 n) { Bytes w; for (u32 i = 0; i < n; i++) { Bytes x = bblk(id, b + i); w.insert(w.end(), x.begin(), x.end()); } go({0x28, 0, u8(b >> 24), u8(b >> 16), u8(b >> 8), u8(b), 0, 0, u8(n), 0}, n * 512, 8, &w); };
	read(l, 1); read(l + 1, 25); read(l + 37, 1); read(l + 38, 1); if (one(2)) read(rn(bsize(id) - 32), 1 + rn(32));
	nboot++;
}
// the disk driver stopped at any point, then the boot driver. to: the disk in use
static void bootafter(int id, int to, int prior, int how) {
	static const int g[] = {2, 20, 60, 150, 400}; gapmin = g[rn(5)]; gapmax = 1 + g[rn(5)]; bquiet();
	char s[80]; snprintf(s, 80, "boot driver: unit %d after %d of unit %d, resets %d", id, prior, to, how); doing = s; if (bv) puts(s);
	if (prior) {
		u32 b = rn(bsize(to) - 32); if (prior == 6) bstall(rn(200000)); mapall(0x1400, 4096);
		bw(4, to); bw(3, 1); bw(2, 0xC0); for (u8 x : Bytes{0x28, 0, u8(b >> 24), u8(b >> 16), u8(b >> 8), u8(b), 0, 0, 8, 0}) bw(2, x); bw(3, 0x42);
		if (prior == 1 || prior == 6) rest(rn(3000));             // 1: selection under way, 6: its image slow
		else while (!unread()) tick();                            // 2: INTR 18 not read
		if (prior == 3 || prior == 4) {
			bpoll(0x18, 1); bus(1, 0, 1, 0x1400, 15); bus(1, 4, 1, 1, 15); bw(0, 0); bw(1, 16); bfore(0x1400, 4096); bw(3, 0x90);
			if (prior == 3) rest(rn(one(2) ? 9000 : 60000));      // 3: in the data
			else { while (!unread()) tick(); bpoll(0x10, 3); bw(3, 0x11); bpoll(8, 7); br(2); br(2); bw(3, 0x12); while (!unread()) tick(); }   // 4: INTR 20 not read
		}
		if (prior == 5) { bpoll(0x18, 1); }                       // 5: connected, nothing to read
	}
	bootdrv(id, how); bquiet();
}
static void boots(int n) {
	bstart(); bool a = bsize(0) >= 100, b = bsize(4) >= 100;
	for (; n && (a || b); n--) { int p = rn(7), id = b && (!a || !one(3)) ? 4 : 0; bootafter(id, one(2) || !a || !b ? id : 4 - id, p, !p && one(3) ? rn(2) : 2 + rn(2)); }
	bend();
}
