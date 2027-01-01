// drives.h - models of the tape, and of the CD, its Main and its player, for tb_scsi
struct Res {
	int dir = 0; Bytes in; u64 off = 0; u32 out = 0; bool img = false; u8 sts = 0;
	bool fmt = false, pos = false, wrote = false; std::vector<u32> recs;    // tape: position moves; records to come
};
static void put32(Bytes &b, u64 at, u32 v) { for (int i = 0; i < 4; i++) if (at + i < b.size()) b[at + i] = v >> (8 * i); }
static u32 le32(const Bytes &b, u64 at) { return b[at] | b[at + 1] << 8 | b[at + 2] << 16 | (u32)b[at + 3] << 24; }

// ---------------------------------------------------------------- tape
static u64 tpos; static u32 tbn, tbs; static bool tul, lost;
struct Obj { int k; u32 len; u64 data, next; };     // 0 record, 1 mark, 2 end, 3 bad
static Obj obj() {
	const Bytes &b = un[5].want;
	while (tpos + 4 <= b.size()) {
		u32 w = le32(b, tpos); u64 e = tpos + 8 + (w & 0xFFFFFF) + (w & 1);
		if (!w) return {1, 0, 0, tpos + 4};
		if (w == 0xFFFFFFFE) { tpos += 4; continue; }
		if (w >> 24 == 255) break;
		if (w >> 24 && w >> 24 != 0x80) return {3, 0, 0, tpos};
		if (e > b.size()) break;
		return {w >> 24 ? 3 : 0, w & 0xFFFFFF, tpos + 4, e};
	}
	return {2, 0, 0, tpos};
}
static void tapenew() { tpos = tbn = 0; tul = false; }
static Res sense(Res r, int k, int a, int q, u32 info) { Unit &u = un[5]; r.sts = 2; u.key = k; u.asc = a; u.q = q; u.info = info; u.inv = true; return r; }
static Res other(Res r, const Obj &o, u32 left) {
	if (o.k == 1) { tpos = o.next; tbn++; return sense(r, 0x80, 0, 1, left); }
	if (o.k == 2) return sense(r, 8, 0, 5, left);
	tpos = o.next; return sense(r, 3, 0x11, 0, left);
}
static void endmark() { if (tpos + 4 <= un[5].want.size()) put32(un[5].want, tpos, 0xFFFFFFFF); }
static Res closing(Res r) {
	r.wrote = true;
	return un[5].want.size() - tpos < 262144 ? sense(r, 0x40, 0, 2, 0) : r;
}
static Res tapemodel(const Bytes &c) {
	Res r; Unit &u = un[5]; Bytes &b = u.want; u64 sz = b.size();
	auto bad = [&](int k, int a) { r = Res(); r.sts = 2; u.key = k; u.asc = a; return r; };
	int32_t n = c[2] << 16 | c[3] << 8 | c[4]; bool fix = c[1] & 1; u32 left = n;
	switch (c[0]) {
	case 0: return r;
	case 1: tpos = tbn = 0; return r;
	case 5: r.in = {0, 255, 255, 255, 0, 1}; r.dir = 1; return r;
	case 0x34: r.in = Bytes(20); r.in[0] = tpos ? 0 : 0x80; for (int i = 0; i < 3; i++) r.in[5 + i] = r.in[9 + i] = tbn >> (16 - 8 * i); r.dir = 1; return r;
	case 8:
		if ((c[1] & 3) == 3) return bad(5, 0x24);
		if (!n) return r;
		if (fix && !tbs) return bad(5, 0x24);
		r.pos = true;
		if (!fix) {
			Obj o = obj(); if (o.k) return other(r, o, n);
			tpos = o.next; tbn++;
			u32 m = o.len < (u32)n ? o.len : n;
			r.in.assign(b.begin() + o.data, b.begin() + o.data + m); r.dir = 1;
			if (o.len != (u32)n && (!(c[1] & 2) || (o.len > (u32)n && tbs))) return sense(r, 0x20, 0, 0, n - o.len);
			return r;
		}
		for (; left; left--) {
			Obj o = obj(); if (o.k) return other(r, o, left);
			tpos = o.next; tbn++;
			if (o.len != tbs) return sense(r, 0x20, 0, 0, left);
			r.in.insert(r.in.end(), b.begin() + o.data, b.begin() + o.data + o.len); r.dir = 1;
		}
		return r;
	case 0x0A: {
		if (u.ro) return bad(7, 0x27);
		if (!n) return r;
		if (fix && !tbs) return bad(5, 0x24);
		u32 l = fix ? tbs : n, k = fix ? n : 1; u64 at = tpos;
		for (; k; k--) {
			u64 e = at + 8 + l + (l & 1); if (e > sz) break;
			r.recs.push_back(l); r.out += l; at = e;
		}
		r.dir = r.out ? 2 : 0; r.img = r.wrote = true;
		u64 was = tpos; tpos = at;
		if (k) { if (r.recs.empty()) endmark(); r = sense(r, 0x4D, 0, 2, fix ? k : n); }
		else r = closing(r);
		tpos = was; return r; }                  // tapedone() moves it
	case 0x10:
		if (u.ro) return bad(7, 0x27);
		if (c[1] & 2) return bad(5, 0x24);
		if (!n) return r;
		for (; left; left--) { if (tpos + 4 > sz) { endmark(); r.wrote = true; return sense(r, 0x4D, 0, 2, left); } put32(b, tpos, 0); tpos += 4; tbn++; }
		endmark(); return closing(r);
	case 0x19: if (u.ro) return bad(7, 0x27); endmark(); r.wrote = true; return r;
	case 0x2B: {
		u32 to = (u32)c[3] << 24 | c[4] << 16 | c[5] << 8 | c[6];
		if ((to & 0xFFFFFF) < tbn) tpos = tbn = 0;
		while (tbn != to) {
			Obj o = obj();
			if (o.k > 1) { tpos = o.next; bad(o.k == 2 ? 8 : 3, o.k == 2 ? 0 : 0x11); if (o.k == 2) u.q = 5; return r; }
			tpos = o.next; tbn++;
		}
		return r; }
	case 0x11: {
		int w = c[1] & 7;
		if (w == 2 || w > 3) return bad(5, 0x24);
		if (w == 3) { for (;;) { Obj o = obj(); if (o.k == 2) return r; if (o.k == 3) return other(r, o, 0); tpos = o.next; tbn++; } }
		if (n & 0x800000) {
			// where everything before the position starts
			std::vector<std::pair<u64, int>> v; u64 p = tpos, end = tpos; u32 nb = tbn; tpos = 0;
			while (tpos < end) { Obj o = obj(); if (tpos >= end) break; v.push_back({tpos, o.k}); tpos = o.next; }
			tpos = p; tbn = nb;
			for (left = 0x1000000 - n; left;) {
				if (v.empty()) { tpos = 0; return sense(r, 0x40, 0, 4, left); }
				tpos = v.back().first; int k = v.back().second; v.pop_back(); tbn--;
				if (k == 3) return sense(r, 3, 0x11, 0, left);
				if (k == 1 && !w) return sense(r, 0x80, 0, 1, left);
				if (k == w) left--;
			}
			return r;
		}
		while (left) {
			Obj o = obj();
			if (o.k > 1 || (o.k == 1 && !w)) return other(r, o, left);
			tpos = o.next; tbn++; if (o.k == w) left--;
		}
		return r; }
	}
	return bad(5, 0x20);
}
static void tapedone(const Res &r, const Bytes &o) {
	Unit &u = un[5]; u64 p = 0;
	for (u32 l : r.recs) {
		put32(u.want, tpos, l); std::copy(o.begin() + p, o.begin() + p + l, u.want.begin() + tpos + 4); p += l;
		if (l & 1) u.want[tpos + 4 + l] = 0;
		put32(u.want, tpos + 4 + l + (l & 1), l); tpos += 8 + l + (l & 1); tbn++;
	}
	if (!r.recs.empty()) endmark();
	u64 n = r.wrote ? std::min<u64>(tpos + 4, u.want.size()) : u.want.size();
	for (u64 i = 0; i < n; i++) if (u.img[i] != u.want[i]) FAIL("tape image: byte %llu is %02x, not %02x; position %llu", (unsigned long long)i, u.img[i], u.want[i], (unsigned long long)tpos);
	u.want = u.img;                         // beyond the end mark: anything
}
static void newtape() {
	Bytes b; u32 cap = 2000 + rn(one(2) ? 60000 : 500000); static const u32 z[] = {512, 512, 100, 1024, 77};
	auto rec = [&](u32 w, u32 l) {
		u64 at = b.size(); b.resize(at + 8 + l + (l & 1)); put32(b, at, w);
		for (u32 i = 0; i < l; i++) b[at + 4 + i] = rnd();
		put32(b, at + 4 + l + (l & 1), w);
	};
	auto word = [&](u32 w) { b.resize(b.size() + 4); put32(b, b.size() - 4, w); };
	if (one(8)) for (int k = 1 + rn(3); k; k--) { u32 l = 12000000 + rn(4000000); rec(l, l); cap += l + 9; }     // positions past 16 MB
	while (b.size() < cap) {
		u32 l = z[rn(5)];
		if (one(6)) word(0); else if (one(20)) word(0xFFFFFFFE);
		else if (one(60)) rec(0x80000000 | l, l); else if (one(5)) { l = 1 + rn(one(4) ? 20000 : 3000); rec(l, l); }
		else for (int k = 1 + rn(12); k; k--) rec(l, l);
	}
	int e = rn(5);
	if (e == 0) word(0xFFFFFFFF);
	if (e == 1) { word(0x40000000 | rnd()); }
	if (e == 2) { u32 at = b.size(); rec(5000, 5000); b.resize(at + 4 + rn(5000)); }
	if (e < 2 || e == 3) { u32 x = rn(one(2) ? 3000 : e == 3 ? 100000 : 400000), at = b.size(); b.resize(at + x); if (e < 2) for (u32 i = at; i < b.size(); i++) b[i] = rnd(); }
	insert(5, b, one(4)); lost = false;
}

// ---------------------------------------------------------------- CD
// the disc as it is meant: tracks by number, each audio sector's bytes
// (none in data tracks and gaps), the first track's data
struct Disc { int c1 = 1, cl = 0; bool data[102] = {}; u32 st[102] = {}, out = 0; Bytes aud, dat; };
static Disc disc;                                                   // dec: a Main that knows CDs
static int trk(u32 f) { int t = disc.c1; while (t < disc.cl && f >= disc.st[t + 1]) t++; return t; }
static std::string cddir;
static std::string save(const char *n, const Bytes &b) {
	std::string p = cddir + "/" + n; FILE *f = fopen(p.c_str(), "wb"); if (!f || fwrite(b.data(), 1, b.size(), f) != b.size()) FAIL("cannot write %s", p.c_str());
	fclose(f); return p;
}
static Bytes load(const std::string &p) { Bytes b; FILE *f = fopen(p.c_str(), "rb"); if (!f) FAIL("no %s", p.c_str()); fseek(f, 0, SEEK_END); b.resize(ftell(f)); rewind(f); if (fread(b.data(), 1, b.size(), f) != b.size()) FAIL("read"); fclose(f); return b; }
static void be32(Bytes &b, u32 v) { for (int i = 24; i >= 0; i -= 8) b.push_back(v >> i); }
struct Track { bool data, mode2; int ss; u32 n; };
// an uncompressed CHD of version 5: 8 sectors of 2448 bytes a hunk, tracks padded to 4 sectors, audio big endian
static Bytes chd(const std::vector<Track> &tr, const std::vector<Bytes> &sec) {
	Bytes body, meta, v; const u32 hunk = 8 * 2448; int k = 0;
	for (auto &t : tr) {
		const Bytes &b = sec[k++];
		for (u32 i = 0; i < t.n; i++) { size_t at = body.size(); body.resize(at + 2448); for (int j = 0; j < t.ss; j++) body[at + j] = b[i * t.ss + (t.data ? j : j ^ 1)]; }
		while (body.size() / 2448 % 4) body.resize(body.size() + 2448);
	}
	u32 hunks = (body.size() + hunk - 1) / hunk; u64 at = 124 + 4 * hunks; k = 0;
	for (auto &t : tr) {
		char s[200]; int n = snprintf(s, 200, "TRACK:%d TYPE:%s SUBTYPE:NONE FRAMES:%u PREGAP:0 PGTYPE:MODE1 PGSUB:NONE POSTGAP:0", ++k, t.data ? t.ss == 2048 ? "MODE1" : t.mode2 ? "MODE2_RAW" : "MODE1_RAW" : "AUDIO", t.n) + 1;
		meta.insert(meta.end(), {'C', 'H', 'T', '2'}); be32(meta, n); be32(meta, 0); be32(meta, k < (int)tr.size() ? at + meta.size() + 4 + n : 0); meta.insert(meta.end(), s, s + n);
	}
	u32 first = (at + meta.size() + hunk - 1) / hunk;
	v = {'M', 'C', 'o', 'm', 'p', 'r', 'H', 'D'}; for (u32 x : {124u, 5u, 0u, 0u, 0u, 0u, 0u, u32(body.size()), 0u, 124u, 0u, u32(at), hunk, 2448u}) be32(v, x);
	v.resize(124); for (u32 i = 0; i < hunks; i++) be32(v, first + i);
	v.insert(v.end(), meta.begin(), meta.end()); v.resize((size_t)first * hunk); v.insert(v.end(), body.begin(), body.end()); v.resize((size_t)(first + hunks) * hunk); return v;
}
// kind 0 ISO, 1 a raw image without a sheet, 2 a sheet and one BIN, 3 a file for each track, 4 CHD; long: one track of so many sectors
static std::string newdisc(int kind, u32 lng = 0) {
	Disc &d = disc; d = Disc(); char x[200]; std::vector<Track> tr; std::vector<Bytes> sec;
	int nt = kind < 2 ? 1 : lng ? 2 : one(12) ? 99 : 1 + rn(one(3) ? 12 : 4), ad = rn(4); if (kind > 3 && nt > 20) nt = 20;
	for (int i = 0; i < nt; i++) {
		Track t; t.data = kind < 2 || (i ? !lng && one(5) : ad != 0); t.mode2 = t.data && kind && one(3);
		t.ss = !kind || t.data && !t.mode2 && (kind > 3 || kind == 3) && one(2) ? 2048 : 2352;
		t.n = kind < 2 ? 200 + rn(300) : lng ? (i ? lng : 20) : nt > 20 ? 1 + rn(3) : 4 + rn(60); tr.push_back(t);
		Bytes b(t.n * t.ss); for (auto &v : b) v = rnd();
		if (t.data && t.ss == 2352) for (u32 k = 0; k < t.n; k++) { u8 *p = &b[k * 2352]; memset(p, 255, 12); p[0] = p[11] = 0; p[15] = 1 + t.mode2; }
		sec.push_back(b);
	}
	d.c1 = kind > 1 && kind < 4 && one(6) ? 1 + rn(100 - nt) : 1; d.cl = d.c1 + nt - 1;
	std::string s = one(3) ? "REM 01 TRACK\r\n" : "", name = "x"; const char *nl = one(2) ? "\r\n" : "\n"; bool low = one(4);
	auto line = [&](const char *a) { std::string l = a; if (low && l.find(".bin") == l.npos && l.find("TRACK") == l.npos) for (auto &c : l) c = tolower(c); s += (one(2) ? "  " : "") + l + nl; };
	auto msf = [&](const char *w, u32 f) { sprintf(x, "%s %02u:%02u:%02u", w, f / 4500, f / 75 % 60, f % 75); line(x); };
	u32 in = 0, dn = 0; Bytes all;                               // in: sector of the file
	for (int i = 0; i < nt; i++) {
		const Track &t = tr[i]; Bytes b = sec[i]; int n = d.c1 + i; u32 pre = 0, gap = 0; bool mot = false;
		if (kind == 2 || kind == 3) {
			if (kind == 3) { mot = !t.data && one(3); if (mot) for (size_t k = 0; k < b.size(); k += 2) std::swap(b[k], b[k + 1]); sprintf(x, "t%d.bin", n); save(x, b); sprintf(x, "FILE \"t%d.bin\" %s", n, mot ? "MOTOROLA" : "BINARY"); line(x); in = 0; }
			else if (!i) line("FILE \"one.bin\" BINARY");
			sprintf(x, "TRACK %02d %s", n, !t.data ? "AUDIO" : t.mode2 ? "MODE2/2352" : t.ss == 2048 ? "MODE1/2048" : "MODE1/2352"); line(x);
			if (one(4)) line("FLAGS DCP");
			if (one(4)) { u32 g = 1 + rn(one(3) ? 300 : 60); if (i) gap += g; msf("PREGAP", g); }
			if (i && !lng && !t.data && t.n > 2 && one(3)) { pre = 1 + rn(t.n - 2); msf("INDEX 00", in); }
			msf("INDEX 01", in + pre); if (one(5)) msf("INDEX 02", in + pre + 1);
		}
		d.aud.resize((d.out + gap) * 2352ul); d.out += gap; d.st[n] = d.out + pre; d.data[n] = t.data;
		for (u32 k = 0; k < t.n; k++) {
			const u8 *p = &sec[i][k * t.ss]; bool snd = !t.data && (k >= pre || !d.data[n - 1]);
			d.aud.resize(d.aud.size() + 2352); if (snd) memcpy(&d.aud[d.aud.size() - 2352], p, 2352);
			if (!i && t.data) d.dat.insert(d.dat.end(), p + (t.ss == 2048 ? 0 : t.mode2 ? 24 : 16), p + (t.ss == 2048 ? 0 : t.mode2 ? 24 : 16) + 2048);
		}
		d.out += t.n; in += t.n; if (kind == 2) all.insert(all.end(), b.begin(), b.end());
		if ((kind == 2 || kind == 3) && i + 1 < nt && one(9)) { msf("POSTGAP", 7); d.aud.resize(d.aud.size() + 7 * 2352); d.out += 7; }
	}
	if (!kind) { Bytes b = sec[0]; for (u32 k = one(4) ? 512 * rn(4) : 0; k; k--) { b.push_back(rnd()); } d.dat = b; return save("a.iso", b); }
	if (kind == 1) return save("raw.img", sec[0]);
	if (kind == 2) save("one.bin", all);
	if (kind == 4) return save("a.chd", chd(tr, sec));
	Bytes t(s.begin(), s.end()); if (kind == 3 || one(2)) return save("a.cue", t);
	std::string p = save("one.cue", t); return one(2) ? p : cddir + "/one.bin";      // the sheet beside a BIN
}

// ---------------------------------------------------------------- the player
struct Vol { u8 s0 = 1, v0 = 255, s1 = 2, v1 = 255; };
struct Play {
	bool on = false, pause = false; int st = 0x15, id = 0;       // Main's
	bool run = false;                                            // the core plays it
	u32 start = 0, len = 0, played = 0; u64 n = 0; Vol v;        // n: samples heard
} pl;
struct Smp { int id; u32 s; };
static bool win; static std::vector<Smp> cap; static u64 nsmp, ndry; static bool rstd = true, volok = true;
#define CDA(x) t->rootp->ka49_scsi__DOT__cdda__DOT__##x
static void feed(Smp x, bool late) {
	if (x.id != pl.id || !pl.run || pl.n >= pl.len * 588ull || (pl.pause && !late)) FAIL("a sample of play %d: play %d, on %d, pause %d, sample %llu of %u sectors", x.id, pl.id, pl.run, pl.pause, (unsigned long long)pl.n, pl.len);
	u64 a = pl.start * 2352ull + pl.n * 4; const u8 *p = &disc.aud[a]; u32 w = p[0] | p[1] << 8 | p[2] << 16 | (u32)p[3] << 24;
	if (x.s != w) FAIL("sample %llu of play %d, sector %llu, is %08x, not %08x", (unsigned long long)pl.n, pl.id, (unsigned long long)a / 2352, x.s, w);
	pl.n++; nsmp++;
}
static void sound() {
	static struct { bool v; int16_t l, r; } q[3];
	if (q[2].v && (q[2].l != (int16_t)t->cd_l || q[2].r != (int16_t)t->cd_r)) FAIL("output %04x %04x, not %04x %04x", t->cd_l & 0xFFFF, t->cd_r & 0xFFFF, q[2].l & 0xFFFF, q[2].r & 0xFFFF);
	q[2] = q[1]; q[1] = q[0]; q[0].v = false;
	if (!CDA(tick)) return;
	if (CDA(on) && !CDA(pause) && !CDA(w0_v) && CDA(f_on)) ndry++;
	if (!CDA(on) || CDA(pause) || !CDA(w0_v)) return;
	u32 s = CDA(p_h) ? CDA(w0) >> 32 : CDA(w0); Smp x = {CDA(play), s}; int16_t a = s, b = s >> 16;
	auto out = [&](int c, int vol) { c &= 3; return int16_t((c == 3 ? (a + b) >> 1 : c == 1 ? a : c == 2 ? b : 0) * vol >> 8); };
	u32 v = CDA(vol); if (!CDA(f_run)) q[0] = {true, out(v >> 24, v >> 16 & 255), out(v >> 8, v & 255)};
	if (win) cap.push_back(x); else feed(x, false);
}
// a command that may end one play and start another: samples say whose they are
template <class F> static auto withsound(F f) {
	size_t i = 0; int id = pl.id; while (i < cap.size() && cap[i].id == id) feed(cap[i++], true);
	auto r = f(); win = false;
	for (; i < cap.size(); i++) feed(cap[i], false);
	cap.clear(); return r;
}
static void cdend() { pl.on = pl.run = pl.pause = false; pl.st = 0x15; pl.start = pl.len = pl.played = 0; pl.n = 0; }  // a new disc
static void cdreset() { withsound([] { pl.run = false; rstd = true; return 0; }); }
static void nosense(int id) { Unit &u = un[id]; u.key = u.asc = u.q = 0; u.inv = false; }
static void busreset() { for (int i = 0; i < 8; i++) nosense(i); bs2k = false; tbs = 0; cdreset(); }
static void addr(Bytes &b, u32 f, bool msf, bool abs) {
	if (msf) { if (abs) f += 150; Bytes x = {0, u8(f / 4500), u8(f / 75 % 60), u8(f % 75)}; b.insert(b.end(), x.begin(), x.end()); }
	else be32(b, f);
}

// ---------------------------------------------------------------- a command that Main gets
static u32 wcmd; static u8 seq; static u64 lo; static bool vmsf;
static Res cdmain(const Bytes &c, const Bytes &list = Bytes()) {
	Res r; Unit &u = un[4]; auto bad = [&](int a) { r = Res(); r.sts = 2; u.key = 5; u.asc = a; return r; };
	auto be = [&](int i) { return (u32)c[i] << 24 | c[i + 1] << 16 | c[i + 2] << 8 | c[i + 3]; };
	bool rd = c[0] == 8 || c[0] == 0x28; u32 per = bs2k ? 1 : 4, pos = seen[16] << 24 | seen[17] << 16 | seen[18] << 8 | seen[19], al = c.size() > 8 ? c[7] << 8 | c[8] : 0;
	if (++wcmd != ncmd) FAIL("%u commands for Main, not %u", ncmd, wcmd);
	if (memcmp(seen, c.data(), c.size())) FAIL("Main got another command, %02x", seen[0]);
	if (!seen[12] || seen[12] == seq) FAIL("sequence number %02x after %02x", seen[12], seq); seq = seen[12];
	if (seen[13] != (bs2k ? 2 : 0) + rstd || seen[15]) FAIL("flags %02x", seen[13]);
	if (!list.empty() && memcmp(seen + 64, list.data(), list.size())) FAIL("Main got another list");
	if (!dec) return rd ? bad(0x21) : c[0] == 0x15 || c[0] == 0x1B ? r : bad(0x20);
	if (rstd) { pl.on = false; pl.st = 0x15; }
	rstd = false; volok = true;
	if (pl.on) {
		if (seen[14] != pl.id || pos < lo / 588 || pos > pl.n / 588) FAIL("the core has %u of play %d; %llu to %llu of play %d", pos, seen[14], (unsigned long long)lo / 588, (unsigned long long)pl.n / 588, pl.id);
		pl.played = pos; if (pos == pl.len) { pl.on = false; pl.st = 0x13; }
	}
	if (seen[14] != 7 && seen[14] != pl.id) FAIL("the core holds play %d of %d", seen[14], pl.id);
	auto stop = [&] { if (pl.on) { pl.on = pl.run = false; pl.st = 0x15; } };
	auto play = [&](u32 a, u32 n) {
		if (!n) return r;
		bool any = false; for (int k = disc.c1; k <= disc.cl; k++) any |= !disc.data[k];
		if (!any) return bad(0x64);
		if (a >= disc.out) return bad(0x21);
		if (disc.data[trk(a)]) return bad(0x64);
		do pl.id = (pl.id + 1) % 7; while (pl.id == seen[14]); pl.on = pl.run = true; pl.pause = false; pl.st = 0x11; pl.start = a; pl.len = std::min(n, disc.out - a); pl.played = 0; pl.n = 0; return r;
	};
	auto reply = [&](Bytes b, u32 n) { if (b.size() > n) b.resize(n); r.in = b; r.dir = !b.empty(); return r; };
	auto over = [&] { if (!pl.on) pl.st = 0x15; };
	auto bad_track = [&](int k) { return k < disc.c1 || k > disc.cl; };
	u32 at = pl.start + pl.played; int k = trk(at); bool msf = c[1] & 2; Bytes b;
	auto pic = [&](int i) { return (c[i] * 60 + c[i + 1]) * 75 + c[i + 2]; };
	switch (c[0]) {
	case 8: case 0x28: { u32 a = rd && c[0] == 8 ? (c[1] & 31) << 16 | c[2] << 8 | c[3] : be(2), n = c[0] == 8 ? (c[4] ? c[4] : 256) : al; return bad((u64)a + n > (u64)disc.out * per ? 0x21 : 0x64); }
	case 0x15: { u32 g = 4 + list[3]; if (g + 12 > c[4]) FAIL("a list without its page"); pl.v = {u8(list[g + 8] & 15), list[g + 9], u8(list[g + 10] & 15), list[g + 11]}; return r; }
	case 0xC9: if (list.size() >= 14) pl.v = {list[10], list[11], list[12], list[13]}; return r;
	case 0x1B: if (!(c[4] & 1)) stop(); return r;
	case 0x25: be32(b, disc.out * per - 1); be32(b, 2048 / per); return reply(b, 8);
	case 0x42: {
		int w = c[2] & 0x40 && c[3] >= 1 && c[3] <= 3 ? c[3] : 0;
		b = {0, u8(pl.st), 0, u8(!w ? 0 : w == 1 ? 12 : 20)}; over();
		if (w == 1) { b.push_back(1); b.push_back(disc.data[k] ? 0x14 : 0x10); b.push_back(k); b.push_back(1); addr(b, at, msf, true); addr(b, at > disc.st[k] ? at - disc.st[k] : 0, msf, false); }
		else if (w) { b.push_back(w); b.push_back(0); b.push_back(w == 3 ? k : 0); b.resize(24); }
		return reply(b, al); }
	case 0x43: {
		int s = c[6]; if (s != 0xAA && s > disc.cl) return bad(0x24);
		s = s == 0xAA ? disc.cl + 1 : std::max(s, disc.c1); b = {0, 0, u8(disc.c1), u8(disc.cl)};
		for (; s <= disc.cl + 1; s++) { bool e = s > disc.cl; b.push_back(0); b.push_back(disc.data[e ? disc.cl : s] ? 0x14 : 0x10); b.push_back(e ? 0xAA : s); b.push_back(0); addr(b, e ? disc.out : disc.st[s], msf, true); }
		b[0] = (b.size() - 2) >> 8; b[1] = b.size() - 2; return reply(b, al); }
	case 0x44: b = {1, 0, 0, 0}; addr(b, be(2), msf, true); return reply(b, al);
	case 0x45: case 0xC8: return play(be(2), al);
	case 0xA5: return play(be(2), be(6));
	case 0x47: case 0xC7: return pic(6) > pic(3) ? play(pic(3) - 150, pic(6) - pic(3)) : r;
	case 0x48: case 0xC6: {
		int s = c[4] & 127, e = c[0] == 0xC6 ? s : c[7] & 127; if (bad_track(s)) return bad(0x24);
		e = std::min(std::max(s, e), disc.cl); return play(disc.st[s], (e < disc.cl ? disc.st[e + 1] : disc.out) - disc.st[s]); }
	case 0x49: if (bad_track(c[6] & 127)) return bad(0x24); return play(disc.st[c[6] & 127] + be(2), al);
	case 0xA9: if (bad_track(c[10] & 127)) return bad(0x24); return play(disc.st[c[10] & 127] + be(2), be(6));
	case 0x4B: if (pl.on) { pl.pause = !(c[8] & 1); pl.st = pl.pause ? 0x12 : 0x11; } return r;
	case 0xC0: vmsf = c[8] & 1; return r;
	case 0xC4: {
		static const u8 m[] = {0, 1, 3, 4, 5}; b = {0, vmsf, 0, 14, m[pl.st - 0x11], u8(disc.data[k] ? 4 : 0)}; over(); addr(b, at, vmsf, true);
		b.push_back(pl.v.s0); b.push_back(pl.v.v0); b.push_back(pl.v.s1); b.push_back(pl.v.v1); b.resize(18); return reply(b, al); }
	}
	FAIL("a command for Main that should not be: %02x", c[0]);
}
static bool cdaudio(u8 op) { static const u8 l[] = {0x42, 0x43, 0x44, 0x45, 0x47, 0x48, 0x49, 0x4B, 0xA5, 0xA9, 0xC0, 0xC4, 0xC6, 0xC7, 0xC8}; return memchr(l, op, sizeof l); }
