// senses.h - ABORT, BUS DEVICE RESET and a bus reset take the sense with them, for tb_scsi
static void sensed(int id, u8 resp, u8 key, u32 info, u8 asc, u8 q) {
	Bytes b = raw(id, {3, 0, 0, 0, 18, 0}).in, w = {resp, 0, key, u8(info >> 24), u8(info >> 16), u8(info >> 8), u8(info), 10, 0, 0, 0, 0, asc, q, 0, 0, 0, 0};
	if (b != w) FAIL("ID %d: sense %02x %02x, information %02x%02x%02x%02x, %02x/%02x", id, b[0], b[2], b[3], b[4], b[5], b[6], b[12], b[13]);
}
static void senses() {
	bool nm[4], va = viaddr; memcpy(nm, nmain, 4); int ff = fforce; calm = true; fforce = 0;
	static const char *hows[] = {"nothing", "ABORT", "BUS DEVICE RESET", "a bus reset"}, *whats[] = {"a read of a shorter record", "a write near the end", "a status told", "a status told, the message to the disk"};
	for (int how = 0; how < 4; how++) for (int what = 0; what < 4; what++) {
		char d[80]; snprintf(d, 80, "sense after %s, %s", whats[what], hows[how]); doing = d;
		quiet(); chip(); scsirst(); mount(0, 200, 0); Bytes b(20000); for (u32 at : {0u, 100u + 4}) put32(b, at, 100); put32(b, 108, 0xFFFFFFFF); insert(5, b, 0); settle(0); settle(5);
		auto msg = [&] { if (how == 3) { wr(3, 3); want(0x80, 0); wr(3, 1); } else { give(0x10, {u8(how == 1 ? 6 : 0x0C)}, 0); want(0x20, 0); } };
		// the disk has a sense of its own
		if (raw(0, {8, 0xFF, 0, 0, 1, 0}).s != 2) FAIL("no error of the disk");
		u8 key = what == 1 ? 0x40 : 0x20, q = what == 1 ? 2 : 0; u32 info = what == 1 ? 0 : 100;
		Bytes c = {u8(what == 1 ? 0x0A : 8), 0, 0, 0, 200, 0}; u32 n = what == 1 ? 200 : 100;
		if (what > 1 || !how) { if (raw(5, c, some(what == 1 ? 200 : 0)).s != 2) FAIL("no error of the tape"); }
		else {
			Bytes x = {0x80}; x.insert(x.end(), c.begin(), c.end()); wr(3, 1); wr(4, 5); give(0x42, x, 0); want(0x18, what != 1);
			u32 a = rn(1 << 20); mapall(a, n); adr(a, what != 1); wr(3, 0x1A); count(n); wr(3, 0x90); want(0x10, 6);
			msg();
		}
		if (what > 1 && how == 3) msg();
		if (what > 1 && how && how < 3) { wr(3, 1); wr(4, what == 2 ? 5 : 0); give(0x43, {0x80}, 0); want(0x18, 6); msg(); }
		if (how == 3 || how && what < 3) sensed(5, 0x70, 0, 0, 0, 0); else sensed(5, 0xF0, key, info, 0, q);
		if (how == 3 || how && what == 3) sensed(0, 0x70, 0, 0, 0, 0); else sensed(0, 0x70, 5, 0, 0x25, 0);
	}
	calm = false; memcpy(nmain, nm, 4); viaddr = va; fforce = ff; resync();
}
