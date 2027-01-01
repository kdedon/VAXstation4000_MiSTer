// errors.h - Main's error replies for disks, for tb_scsi
static u8 rd10(int id, u32 l, u32 n, Bytes *in = nullptr) { Raw r = raw(id, {0x28, 0, 0, 0, u8(l >> 8), u8(l), 0, 0, u8(n), 0}); if (in) *in = r.in; return r.s; }
static u8 wr10(int id, u32 l, const Bytes &b, bool fua = false) { return raw(id, {0x2A, u8(fua ? 8 : 0), 0, 0, u8(l >> 8), u8(l), 0, 0, u8(b.size() / 512), 0}, b).s; }
static u8 sync(int id) { return raw(id, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}).s; }
static Bytes part(int id, u32 l, u32 n) { return Bytes(un[id].img.begin() + l * 512, un[id].img.begin() + (l + n) * 512); }
static void machrst() { quiet(); t->rst = 1; for (int i = 0; i < 40; i++) tick(); t->rst = 0; for (int i = 0; i < 40; i++) tick(); chip(); scsirst(); for (int i : {0, 2}) settle(i); }
// status 2 and its sense: response code, key, code
static void told(int id, u8 s, u8 resp, u8 asc) {
	if (s != 2) FAIL("disk %d: status %02x, no error", id, s); Bytes b = raw(id, {3, 0, 0, 0, 18, 0}).in;
	if (b.size() != 18 || b[0] != resp || b[2] != 3 || b[12] != asc || b[13]) FAIL("disk %d: sense %02x %02x %02x %02x", id, b[0], b[2], b[12], b[13]);
}
static void good(int id, u8 s) { if (s) FAIL("disk %d: status %02x, sense %03x", id, s, rawsense(id)); }
static void rdok(int id, u32 l, u32 n) { Bytes b; good(id, rd10(id, l, n, &b)); if (b != part(id, l, n)) FAIL("disk %d: wrong data at %u", id, l); }
static void wrok(int id, u32 l, u32 n) { Bytes b = some(n * 512), w = un[id].img; memcpy(&w[l * 512], b.data(), b.size()); good(id, wr10(id, l, b)); if (un[id].img != w) FAIL("disk %d: the image after a write at %u", id, l); }
static const Rq &nth(size_t i) { if (i >= rql.size()) FAIL("%zu requests, not %zu", rql.size(), i + 1); return rql[i]; }
static void rqs(size_t n) { if (rql.size() != n) FAIL("%zu requests, not %zu", rql.size(), n); }
static bool caps(const Rq &r) { return r.w >> 45 & 1; }
static bool ack(const Rq &r) { return r.w >> 46 & 1; }
static void fresh(bool n0, bool n2) {
	quiet(); nmain[0] = n0; nmain[2] = n2; viaddr = true; for (int i = 0; i < 4; i++) ec[i] = er[i] = ek[i] = 0;
	for (int id : {0, 2}) { insert(id, some(200 * 512), 0); settle(id); fe[id] = false; } rql.clear();
}
static void errors(int which) {
	bool nm[4], va = viaddr; memcpy(nm, nmain, 4); int ff = fforce; quiet(); chip(); scsirst(); calm = true; fforce = 0; sfrom = ~0ull;
	for (int k = 0; k < 15; k++) {
		static const char *nms[] = {"read error", "write error, told by a read", "write error, told by a write", "flush error", "write error, then a new image", "write error, then a reset", "two disks at once", "another error before the first is acknowledged",
			"today's Main", "today's Main, a flush first", "words only", "one disk falls back", "a flush and the buffer", "no answer to a request", "an error that stays"};
		if (which >= 0 && k != which) continue; doing = nms[k]; if (verb) printf("%s\n", nms[k]);
		fresh(k < 8 || k > 12, k < 8 || k == 11 || k > 12); Bytes b, w;
		switch (k) {
		case 0: for (int m = 0; m < 5; m++) {
				rql.clear(); rfail = m; u8 s = rd10(0, 20, 40, &b); if (b != part(0, 20, m * 8)) FAIL("%zu bytes before the error, request %d", b.size(), m); if (rfail >= 0) FAIL("no error made");
				told(0, s, 0x70, 0x11); rql.clear(); rdok(0, 20, 40); if (ack(nth(0))) FAIL("a read error acknowledged"); older = true; rdok(0, 20, 40); older = true; good(0, sync(0));
			} break;
		case 1: for (int m = 0; m < 6; m++) {        // 5: before the command
				rql.clear(); rdok(2, 1, 1); if (m == 5) ec[0]++; else wfail = m; u8 s = rd10(0, 20, 40, &b); if (b != part(0, 20, m % 5 * 8)) FAIL("%zu bytes before the error", b.size());
				told(0, s, 0x71, 0x0C); rql.clear(); good(0, raw(0, {0, 0, 0, 0, 0, 0}).s); rdok(0, 20, 40); wrok(0, 9, 20); if (!ack(nth(0))) FAIL("not acknowledged"); for (size_t i = 1; i < rql.size(); i++) if (ack(nth(i))) FAIL("acknowledged twice");
			} break;
		case 2: for (int m = 0; m < 5; m++) {
				good(0, rd10(0, 0, 1)); w = un[0].img; b = some(40 * 512); wfail = m; u8 s = wr10(0, 50, b, one(2)); memcpy(&w[50 * 512], b.data(), m * 8 * 512); if (un[0].img != w) FAIL("the image, error at request %d", m);
				told(0, s, 0x71, 0x0C); wrok(0, 50, 40); rdok(0, 45, 50);
			} break;
		case 3: for (int m = 0; m < 4; m++) {
				rdok(0, 0, 1); if (m & 1) { fforce = 1; } else wrok(0, 3, 4), ec[0]++; u8 s = m & 2 && fforce ? wr10(0, 7, some(512), true) : sync(0);
				told(0, s, 0x70, 0x0C); rql.clear(); if (one(2)) rdok(0, 0, 9); good(0, sync(0)); if (!ack(nth(0))) FAIL("not acknowledged");
			} break;
		case 4: for (int m = 0; m < 2; m++) {
				rdok(0, 0, 1); ec[0]++; if (m) told(0, rd10(0, 0, 1), 0x71, 0x0C); insert(0, some(200 * 512), 0); ek[0] = er[0] = ec[0]; if (rd10(0, 0, 1) != 2 || rawsense(0) != 0x628) FAIL("no unit attention"); settle(0);
				rql.clear(); rdok(0, 0, 20); if (ack(nth(0))) FAIL("acknowledged to another image"); good(0, sync(0));
			} break;
		case 5: for (int m = 0; m < 3; m++) {       // 0: before anybody took the status, 1: the bus's instead, 2: once told
				ec[0]++; if (m == 2) told(0, rd10(0, 0, 1), 0x71, 0x0C);
				else { wr(3, 1); wr(4, 0); mapall(0, 512); give(0x42, {0x80, 0x28, 0, 0, 0, 0, 0, 0, 0, 1, 0}, 0); want(0x18, 1); adr(0, 1); count(512); wr(3, 0x90); want(0x10, 3); }
				if (m == 1) { chip(); scsirst(); settle(0); } else machrst();
				told(0, rd10(0, 0, 1), 0x71, 0x0C); rdok(0, 0, 9);
			} break;
		case 6:
			rdok(0, 0, 1); rdok(2, 0, 1); ec[0]++; rdok(2, 4, 20); wrok(2, 4, 20); told(0, rd10(0, 0, 9), 0x71, 0x0C); rdok(2, 4, 20); rdok(0, 0, 9);
			ec[0]++; ec[2]++; { u8 s = rd10(0, 0, 9); told(2, wr10(2, 0, some(512)), 0x71, 0x0C); if (s != 2) FAIL("disk 0: no error"); } rql.clear(); rdok(2, 0, 9); rdok(0, 0, 9);
			for (size_t i = 0; i < rql.size(); i++) if (ack(nth(i)) != (i == 0 || nth(i).id == 0 && nth(i - 1).id == 2)) FAIL("ack of request %zu", i); break;
		case 7:
			ec[0]++; told(0, rd10(0, 0, 9), 0x71, 0x0C); ec[0]++; told(0, rd10(0, 0, 9), 0x71, 0x0C); rdok(0, 0, 9); good(0, sync(0)); break;
		case 8: for (int m = 0; m < 3; m++) {       // the first request is a write, with its data in DDR3 as disk 2 was read
				nmain[2] = true; if (m == 1) machrst(); if (m == 2) { insert(0, some(200 * 512), 0); settle(0); } rdok(2, 0, 8); rql.clear();
				wrok(0, 10, 8); rqs(1); if (!caps(nth(0)) || nth(0).how) FAIL("the first write"); wrok(0, 18, 8); wrok(0, 14, 8); rdok(0, 0, 30); for (size_t i = 1; i < rql.size(); i++) if (caps(nth(i)) || nth(i).how != 1) FAIL("request %zu: %016llx", i, (unsigned long long)nth(i).w);
				rql.clear(); fforce = 1; told(0, sync(0), 0x70, 0x0C); rqs(1); if (nth(0).how != 2) FAIL("the flush"); rdok(0, 0, 9); good(0, sync(0));
			} break;
		case 9: case 10: for (int m = 0; m < 6; m++) {
				viaddr = k == 9; if (m % 3 == 1) machrst(); if (m % 3 == 2) { insert(0, some(200 * 512), 0); settle(0); } if (m % 3 == 0) fresh(false, false), viaddr = k == 9;
				rql.clear(); u32 n = nfl[0]; bool e = k == 9 && m > 2; if (e) fforce = 1; u8 s = sync(0); rqs(2); if (!caps(nth(0)) || caps(nth(1)) || nth(0).how || nth(1).how != (k == 10 ? 0 : e ? 2 : 1) || nth(1).w >> 56 != 0xD5) FAIL("the tries of a flush");
				if (e) told(0, s, 0x70, 0x0C); else good(0, s); rql.clear(); good(0, sync(0)); rqs(1); wrok(0, 3, 20); good(0, wr10(0, 5, some(512), true)); rdok(0, 0, 30);
				for (auto &r : rql) if (caps(r)) FAIL("caps again"); if (k == 10) for (auto &r : rql) if (r.how) FAIL("not by words");
			} break;
		case 11:
			rdok(0, 0, 20); rdok(2, 0, 20); rql.clear(); for (int i = 0; i < 4; i++) { rdok(0, i, 20); wrok(2, i, 20); rdok(2, i, 20); wrok(0, i, 20); }
			for (auto &r : rql) if (caps(r) != (r.id == 2) || r.how != 1) FAIL("disk %d: %016llx", r.id, (unsigned long long)r.w);
			ec[2]++; told(2, rd10(2, 0, 9), 0x71, 0x0C); rdok(2, 0, 9); break;
		case 12: {                                  // the tape's window and what else the buffer holds
			Bytes img(1200 * 512), x; u32 at = 0; for (int i = 0; i < 9; i++) { put32(img, at, 100); for (int j = 0; j < 100; j++) img[at + 4 + j] = rnd(); put32(img, at + 104, 100); at += 108; } put32(img, at, 0xFFFFFFFF);
			insert(5, img, 0); settle(5); auto rec = [&](int i) { Raw r = raw(5, {8, 0, 0, 0, 100, 0}); if (r.s || r.in != Bytes(img.begin() + i * 108 + 4, img.begin() + i * 108 + 104)) FAIL("record %d", i); };
			for (int m = 0; m < 3; m++) {
				machrst(); settle(5); if (raw(5, {1, 0, 0, 0, 0, 0}).s) FAIL("rewind"); rec(0); rql.clear(); auto buf = [] { Bytes b(8192); for (int i = 0; i < 8192; i++) b[i] = t->rootp->ka49_scsi__DOT__buff[i]; return b; };
				Bytes o = buf(); u32 tp = nsd; good(0, sync(0)); rqs(2); if (nth(0).how) FAIL("not by words"); if (buf() != o) FAIL("block 0 is in the buffer");
				rec(1); if (nsd != tp + 2) FAIL("the window was read again"); rdok(0, 30, 20); wrok(0, 40, 20); rdok(0, 35, 40); rec(2);
			}
			// nothing but disks through DDR3
			u32 n = nrqw; rql.clear(); insert(7, some(2880 * 512), 0); settle(7); if (raw(7, {0x2A, 0, 0, 0, 0, 3, 0, 0, 20, 0}, some(20 * 512)).s || raw(7, {0x28, 0, 0, 0, 0, 3, 0, 0, 20, 0}).s || raw(7, {0x35, 0, 0, 0, 0, 0, 0, 0, 0, 0}).s) FAIL("floppy");
			rec(3); if (nrqw != n) FAIL("a request for DDR3"); break; }
		case 13:                                    // no answer, made again for words, and then another image comes
			rdok(0, 0, 9); rql.clear(); mute = true; wrok(0, 3, 4); if (nth(0).how != 4 || caps(nth(1)) || nth(1).how || nth(1).w >> 56) FAIL("the second try"); rql.clear(); wrok(0, 5, 8); if (!caps(nth(0)) || nth(0).how != 1) FAIL("no caps after it");
			rql.clear(); mute = true; sheld = false; wr(3, 1); wr(4, 0); mapall(0, 512); give(0x42, {0x80, 0x28, 0, 0, 0, 0, 0, 0, 0, 1, 0}, 0); want(0x18, 1); adr(0, 1); count(512); wr(3, 0x90);
			while (mute) tick(); sfrom = nsd; suntil = ~0ull;
			for (int i = 0; hs || !(t->sd_rd & 1); i++) { tick(); if (i > 100000) FAIL("no second try"); }
			if (dk[1] >> 56) FAIL("%016llx", (unsigned long long)dk[1]); insert(0, some(200 * 512), 0); want(0x10, 3); suntil = cyc; sfrom = ~0ull; wr(3, 0x11); want(8, 7); if (rd(2) != 2) FAIL("status"); rd(2); wr(3, 0x12); want(0x20, 0);
			settle(0); rql.clear(); good(0, sync(0)); rqs(1); if (nth(0).how != 1 || !caps(nth(0))) FAIL("the flush: %016llx", (unsigned long long)nth(0).w); rdok(0, 0, 9); break;
		case 14: for (int m = 0; m < 2; m++) {
				rdok(0, 0, 9); stand[0] = true; w = un[0].img; rql.clear();
				for (int i = 0; i < 9; i++) { if (i == 6) machrst(); told(0, wr10(0, 5, some((1 + rn(20)) * 512), one(3)), 0x71, 0x0C); if (i % 3 == 1) rdok(0, 0, 30); if (i % 3 == 2) told(0, sync(0), 0x70, 0x0C); if (un[0].img != w) FAIL("a write taken"); rdok(2, i, 9); wrok(2, i, 9); }
				for (auto &r : rql) if (!caps(r)) FAIL("no caps"); stand[0] = false; if (m) { insert(0, some(200 * 512), 0); settle(0); } wrok(0, 0, 40); good(0, sync(0));
			} break;
		}
		if (rfail >= 0 || wfail >= 0) FAIL("an error was not made");
	}
	calm = false; memcpy(nmain, nm, 4); viaddr = va; for (int i = 0; i < 4; i++) ec[i] = er[i] = ek[i] = 0; fforce = -1; machrst(); for (auto &u : un) { u.key = u.asc = u.q = 0; u.inv = u.ub = false; }
	mount(2, 100, 0); resync(); fforce = ff;
}
