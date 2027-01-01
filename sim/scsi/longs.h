// longs.h - READ LONG and WRITE LONG, for tb_scsi
static Bytes lcdb(u8 op, u32 l, u32 n) { return {op, 0, u8(l >> 24), u8(l >> 16), u8(l >> 8), u8(l), 0, u8(n >> 8), u8(n), 0}; }
static u8 rdl(int id, u32 l, Bytes *in = nullptr, u32 n = 512) { Raw r = raw(id, lcdb(0x3E, l, n)); if (in) *in = r.in; return r.s; }
static u8 wrl(int id, u32 l, const Bytes &b) { return raw(id, lcdb(0x3F, l, b.size()), b).s; }
static Bytes inv(Bytes b) { for (u8 &x : b) x = ~x; return b; }
static void refused(int id, u8 s, u32 e) { u32 g = s == 2 ? rawsense(id) : 0; if (g != e) FAIL("disk %d: status %02x, sense %03x, not %03x", id, s, g, e); }
static bool lng(const Rq &r) { return r.w >> 43 & 1; }
static void rdlok(int id, u32 l) { Bytes b; good(id, rdl(id, l, &b)); if (b != part(id, l, 1)) FAIL("disk %d: READ LONG of %u: %zu bytes", id, l, b.size()); }
static void wrlok(int id, u32 l, const Bytes &b) { Bytes w = un[id].img; memcpy(&w[l * 512], b.data(), 512); good(id, wrl(id, l, b)); if (un[id].img != w) FAIL("disk %d: the image after a WRITE LONG", id); }
// it fails with this sense, and the image is as before
static void wrlno(int id, u32 l, const Bytes &b, u8 resp, u8 asc) { Bytes w = un[id].img; u8 s = wrl(id, l, b); if (un[id].img != w) FAIL("disk %d: a WRITE LONG that failed wrote", id); told(id, s, resp, asc); }
static void longs(int which) {
	bool nm[4], va = viaddr, lm = lmain; memcpy(nm, nmain, 4); int ff = fforce; quiet(); chip(); scsirst(); calm = true; fforce = 0; sfrom = ~0ull; Bytes b, w;
	for (int k = 0; k < 10; k++) {
		static const char *nms[] = {"as OpenVMS does", "a Main without marks", "a Main with words only", "the mark cannot be stored", "an earlier write failed", "refused", "Main goes away", "a new image", "a block that does not read", "a reset in the data"};
		if (which >= 0 && k != which) continue; doing = nms[k]; if (verb) printf("%s\n", nms[k]);
		fresh(k != 2, k != 2); lmain = k != 1 && k != 2; lkeep = k != 3; if (k == 2) viaddr = false; u32 n0 = nlong;
		switch (k) {
		case 0:
			for (int id : {0, 2}) for (u32 l : {0u, 20u, 199u}) {
				// online: the first length that is GOOD with 512 bytes or more; the others once
				int got = -1; for (u32 n = 0; n <= 0x400; n = !n ? 1 : n == 1 ? 0x200 : n + (id | l ? 0x100 : 1)) { u8 s = rdl(id, l, &b, n); if (s) refused(id, s, 0x524); else if (b.size() != n) FAIL("%zu of %u bytes", b.size(), n); else if (n >= 512 && got < 0) got = n; }
				if (got != 512) FAIL("length %d", got); rql.clear();
				// marked: read, all but the data as they were, inverted
				rdok(id, l, 1); rdlok(id, l); wrlok(id, l, part(id, l, 1)); rdok(id, l, 1); wrlok(id, l, inv(part(id, l, 1)));
				rqs(5); if (lng(nth(0)) || !lng(nth(1)) || !lng(nth(2)) || lng(nth(3)) || !lng(nth(4))) FAIL("which are long"); for (auto &r : rql) if (!caps(r) || r.how != 1) FAIL("%016llx", (unsigned long long)r.w);
				for (int i = 0; i < 2; i++) { told(id, rd10(id, l, 1, &b), 0x70, 0x11); if (b.size()) FAIL("data of a bad block"); rdlok(id, l); }
				// in the middle: the requests before it, as for a block that does not read
				if (l == 20) for (u32 at : {0u, 4u, 5u, 12u, 13u, 20u}) { u32 m = at + 40; told(id, rd10(id, at, 40, &b), 0x70, 0x11); if (b != part(id, at, (l - at) / 8 * 8)) FAIL("%zu bytes before the bad block, of %u at %u", b.size(), m - at, at); }
				if (l) rdok(id, l - 1, 1); if (l < 199) rdok(id, l + 1, 1);
				told(id, rd10(id, l, 1), 0x70, 0x11); wrlok(id, l, some(512)); told(id, rd10(id, l, 1), 0x70, 0x11);
				if (l & 1) wrok(id, l, 1); else wrok(id, l < 8 ? 0 : l - 7, 20); rdok(id, l, 1); rdlok(id, l);
			} break;
		case 1: case 2:
			for (int m = 0; m < 6; m++) {
				if (m == 2) machrst(); if (m == 4) { insert(0, some(200 * 512), 0); settle(0); } if (m & 1) rdok(0, 0, 9);
				rql.clear(); wrlno(0, m * 7, some(512), 0x70, 0x0C); rqs(1); if (!lng(nth(0)) || nth(0).how) FAIL("the request"); rdok(0, 0, 60);
				rql.clear(); rdlok(0, 9); rqs(2); if (!lng(nth(0)) || lng(nth(1))) FAIL("READ LONG"); wrok(0, 0, 60); good(0, sync(0));
				rql.clear(); rdok(0, 0, 9); if (caps(nth(0)) != (k == 1) || nth(0).how != (k == 1)) FAIL("error replies: %016llx", (unsigned long long)nth(0).w);
			}
			if (k == 1) { rfail = 0; told(0, rdl(0, 9, &b), 0x70, 0x11); if (b.size()) FAIL("data of a block that does not read"); } break;
		case 3: for (int m = 0; m < 3; m++) {
				rql.clear(); wrlno(0, 9, some(512), 0x70, 0x0C); rqs(1); if (nth(0).how != 2) FAIL("the reply"); rql.clear(); rdok(0, 0, 20); if (ack(nth(0))) FAIL("acknowledged"); rdlok(0, 9); wrok(0, 5, 9); rql.clear(); good(0, sync(0)); rqs(1);
			} lkeep = true; wrlok(0, 9, some(512)); told(0, rd10(0, 9, 1), 0x70, 0x11); break;
		case 4: for (int m = 0; m < 3; m++) {
				ec[0]++; if (m == 1) stand[0] = true; wrlno(0, 9, some(512), 0x71, 0x0C); if (m == 1) { wrlno(0, 9, some(512), 0x71, 0x0C); stand[0] = false; }
				rql.clear(); if (m == 2) rdlok(0, 3); else wrlok(0, 9, some(512)); if (!ack(nth(0))) FAIL("not acknowledged"); rql.clear(); rdlok(0, 9); if (ack(nth(0))) FAIL("acknowledged twice"); rdok(0, 0, 9);
			} break;
		case 5:
			for (u32 l : {200u, 201u, 0x1000000u, 0xFFFFFFFFu}) { refused(0, rdl(0, l), 0x521); refused(0, wrl(0, l, Bytes()), 0); refused(0, raw(0, lcdb(0x3F, l, 512)).s, 0x521); }
			for (u32 n : {1u, 511u, 513u, 0x400u, 0x300u, 0xFFFFu}) { refused(0, rdl(0, 9, nullptr, n), 0x524); refused(0, raw(0, lcdb(0x3F, 9, n)).s, 0x524); }
			good(0, rdl(0, 9, &b, 0)); if (b.size()) FAIL("data for length 0"); good(0, wrl(0, 9, Bytes()));
			insert(2, some(200 * 512), 1); settle(2); if (nlong != n0) FAIL("a request for nothing"); refused(2, raw(2, lcdb(0x3F, 9, 512)).s, 0x727); if (nlong != n0) FAIL("a request to write a read-only image"); rdlok(2, 9);
			for (int id : {4, 5, 7}) { if (id == 4) newcd(0); if (id == 5) newtape(); if (id == 7) insert(7, some(2880 * 512), 0); settle(id); for (u8 op : {0x3E, 0x3F}) refused(id, raw(id, lcdb(op, 3, 512)).s, 0x520); } break;
		case 6: for (int m = 0; m < 6; m++) {       // no answer, or an old one, then it, or a Main without marks
				bool was = m >= 4; rdok(0, 0, 9); rql.clear(); (m & 1 ? older : mute) = true; w = some(512);
				if (was) { lmain = false; wrlno(0, 9, w, 0x70, 0x0C); lmain = true; } else if (m < 2) wrlok(0, 9, w); else rdlok(0, 9);
				rqs(2); if (nth(0).how != 4 || !lng(nth(1)) || nth(1).w >> 56 != 0xD5 || nth(1).how != !was) FAIL("the second try: %016llx", (unsigned long long)nth(1).w); if (!was && m < 2) told(0, rd10(0, 9, 1), 0x70, 0x11); fresh(true, true);
			} break;
		case 7: for (int m = 0; m < 40; m++) {
				bool o = m & 1; w = some(512); Bytes x = un[0].img, y = x; memcpy(&y[9 * 512], w.data(), 512); swid = 0; swnew = some(200 * 512); swapped = 0; if (m & 2) swapreq = nsd; else swapat = cyc + rn(m < 20 ? 3000 : 20000);
				Raw r = raw(0, lcdb(o ? 0x3F : 0x3E, 9, 512), o ? w : Bytes()); u8 s = r.s; u32 e = s ? rawsense(0) : 0; bool in = swapped; for (int j = 0; j < 40 || !swapped; j++) tick(); swapat = swapreq = ~0ull; quiet();
				if (s && (e != 0x628 || !in)) FAIL("sense %03x", e); if (un[0].img != swnew) FAIL("the new image was written"); if (swold != x && !(o && swold == y)) FAIL("the old image"); if (!s && o && swold != y) FAIL("GOOD, and nothing written");
				if (!s && !o && r.in != part(0, 9, 1) && r.in != Bytes(x.begin() + 9 * 512, x.begin() + 10 * 512)) FAIL("data of neither"); settle(0); rdok(0, 0, 20);
			} swapped = 0; break;
		case 8: for (int m = 0; m < 2; m++) {        // once, then it reads again; or both ways fail
				rql.clear(); rfail = 0; if (m) stand[0] = false; rdlok(0, 9); rqs(2); if (nth(0).how != 2 || lng(nth(1))) FAIL("no second try"); bads[0][9] = true; rfail = 0; told(0, rdl(0, 9, &b), 0x70, 0x11); if (b.size()) FAIL("data"); bads[0].clear(); rdok(0, 0, 20);
			} break;
		case 9: for (int m = 0; m < 4; m++) {        // 100 bytes, then a reset: nothing goes to Main
				n0 = nlong; w = un[0].img; Bytes x = lcdb(0x3F, 9, 512); x.insert(x.begin(), 0x80); wr(3, 1); wr(4, 0); give(0x42, x, 0); want(0x18); mapall(0, 100); adr(0, 0); count(100); wr(3, 0x90); want(0x10, 0);
				if (m & 1) machrst(); else { chip(); scsirst(); settle(0); } quiet(); if (nlong != n0 || un[0].img != w) FAIL("half a WRITE LONG"); rdok(0, 0, 20); wrlok(0, 9, some(512)); told(0, rd10(0, 9, 1), 0x70, 0x11); wrok(0, 9, 1);
			} break;
		}
		if (rfail >= 0) FAIL("an error was not made"); if (k != 5 && nlong == n0 && k != 9) FAIL("no long request");
	}
	calm = false; memcpy(nmain, nm, 4); viaddr = va; lmain = lm; lkeep = false; for (int i = 0; i < 4; i++) { bads[i].clear(); ec[i] = er[i] = ek[i] = 0; } fforce = -1; machrst(); for (auto &u : un) { u.key = u.asc = u.q = 0; u.inv = u.ub = false; }
	mount(2, 100, 0); resync(); fforce = ff;
}
