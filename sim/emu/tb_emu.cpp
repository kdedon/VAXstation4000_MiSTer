// tb_emu.cpp - the MiSTer top with the HPS's side of hps_io.
//    obj/Vtb_emu +rom=FILE [+optrom=FILE] [+kbdrom=FILE] [+status=HEX] [+direct] [+until=LED] [+ms=N] [+ppm=FILE] [+net] [+pick] [+again] [+twice]
// Sends the status, the time and an NVRAM file, loads the ROMs byte by byte, and
// runs until the board's LEDs show +until (FC) and a picture with that code is out. Exit code 0: all seen.
// +pick: the ROMs as picks of the BIOS page, sent before the boot files, which must not replace them.
// +net: eth0; Main tells its address late, and the CPU has to wait for it.
// +again: a second reset before the status and the ROMs, as when Main starts another Main.
// +twice: when +until has come, a reset, and the same once more.
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>
#include "Vtb_emu.h"
#include "verilated.h"
static Vtb_emu *tb;
static uint64_t cyc;
static uint32_t pix_ps = 10526, pix_t;
static std::vector<uint8_t> pic, frame;
static bool vs_q;
static int pics;
static int led_q = -1, bad;
static void pix() {
	for (pix_t += 10000; pix_t >= pix_ps; pix_t -= pix_ps) {
		if (tb->de) { pic.push_back(tb->r); pic.push_back(tb->g); pic.push_back(tb->b); }
		if (tb->vs && !vs_q) { frame.swap(pic); pic.clear(); pics++; }
		vs_q = tb->vs;
		tb->clk_pix = 1; tb->eval(); tb->clk_pix = 0; tb->eval();
	}
}
static void tick() {
	tb->clk50 = 1; tb->clk100 = 1; tb->eval(); bad += tb->sdclk; tb->clk100 = 0; tb->eval(); bad += !tb->sdclk; pix();
	tb->clk50 = 0; tb->clk100 = 1; tb->eval(); tb->clk100 = 0; tb->eval(); pix();
	cyc++;
	if (tb->leds != led_q) { led_q = tb->leds; printf("[%.3f ms] LED %02X\n", cyc / 50000.0, led_q); }
}
static void ticks(int n) { while (n--) tick(); }
static uint16_t put(uint16_t v) {                    // a word, and what the core has ready after it
	for (int i = 0; tb->io_wait; i++) {
		if (i == 2000000) { printf("[%.3f ms] FAIL the core keeps Main waiting\n", cyc / 50000.0); exit(1); }
		tick();
	}
	tb->io_din = v; tb->io_strobe = 1; tick(); tb->io_strobe = 0; ticks(2);
	return tb->io_dout;
}
static void cmd(std::vector<uint16_t> v) { tb->io_uio = 1; for (auto x : v) put(x); tb->io_uio = 0; ticks(4); }
static void fio(std::vector<uint16_t> v) { tb->io_fpga = 1; for (auto x : v) put(x); tb->io_fpga = 0; ticks(4); }
static void bytes(const std::vector<uint8_t> &d) { for (size_t i = 0; i < d.size(); i += 2) put(d[i] | (i + 1 < d.size() ? d[i + 1] << 8 : 0)); }
static const char *plus(const char *n) {
	const char *v = Verilated::commandArgsPlusMatch(n);
	if (!v || !*v) return nullptr;
	v += 1 + strlen(n); return strdup(*v == '=' ? v + 1 : v);
}
static bool held;                                   // the CPU's reset at the end of the last ROM's data
static void send(int index, const std::vector<uint8_t> &d) {
	fio({0x55, uint16_t(index)}); fio({0x53, 0xFF});
	tb->io_fpga = 1; put(0x54);
	bytes(d); tb->io_fpga = 0; ticks(4); held = tb->cpu_rst;
	fio({0x53, 0}); ticks(20);
}
static void load(int index, const char *fn) {
	FILE *f = fopen(fn, "rb");
	if (!f) { perror(fn); exit(1); }
	std::vector<uint8_t> d; int c;
	while ((c = fgetc(f)) != EOF) d.push_back(c);
	fclose(f); send(index, d);
	printf("[%.3f ms] ROM %02X, %zu bytes\n", cyc / 50000.0, index, d.size());
}
// answers one block request: the slot, or -1, also after a save of the NVRAM; its block, its blocks
static uint32_t b_lba, b_n;
static int block(std::vector<uint8_t> &d) {
	tb->io_uio = 1; uint16_t s = put(0x16); put(0); b_lba = put(0); b_lba |= put(0) << 16; tb->io_uio = 0; ticks(4);
	int n = s >> 2 & 15; b_n = (s >> 9 & 63) + 1;
	if (!(s & 3)) return -1;
	std::vector<uint8_t> sav(512); bool nv = n == 7 && !(s & 1); auto &w = nv ? sav : d;
	tb->io_uio = 1; put((s & 1 ? 0x17 : 0x18) | n << 8);
	if (s & 1) bytes(d); else for (size_t i = 0; i < w.size(); i += 2) { ticks(6); uint16_t v = put(0); w[i] = v; w[i + 1] = v >> 8; }
	tb->io_uio = 0; ticks(8);
	return nv ? -1 : n;
}
int main(int argc, char **argv) {
	Verilated::commandArgs(argc, argv);
	setvbuf(stdout, nullptr, _IOLBF, 0);
	tb = new Vtb_emu;
	if (!plus("rom")) { fprintf(stderr, "+rom=FILE needed\n"); return 1; }
	int until = plus("until") ? strtol(plus("until"), 0, 16) : 0xFC;
	uint64_t ms = plus("ms") ? atoi(plus("ms")) : 100, st = plus("status") ? strtoull(plus("status"), 0, 16) : 0x20;
	bool net = plus("net"); if (net) st |= 1 << 20;
	tb->main_net = net;
	if (plus("direct")) pix_ps = 7645;
	tb->reset = 1; ticks(50); tb->locked = 1; ticks(400); tb->reset = 0; ticks(100);

	std::string conf;
	tb->io_uio = 1; put(0x14); for (int i = 0; i < 4000; i++) { char c = put(0); if (!c) break; conf += c; } tb->io_uio = 0; ticks(4);
	printf("%zu characters: %.30s ... %s\n", conf.size(), conf.c_str(), conf.substr(conf.size() < 12 ? 0 : conf.size() - 12).c_str());
	bad += conf.compare(0, 15, "VAXstation4000;") != 0;
	if (plus("again")) {
		ticks(900000);                             // into the second frame
		tb->reset = 1; ticks(200000); tb->reset = 0; ticks(100);
		printf("[%.3f ms] second reset done\n", cyc / 50000.0);
	}
	cmd({0x01, uint16_t(plus("direct") ? 0x400 : 0)});
	cmd({0x1e, uint16_t(st), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});
	cmd({0x31, 0x8003});                               // a 128 MB module
	cmd({0x22, 0x3456, 0x2212, 0x2612, 0x4002});       // 22 December 2026, 12:34:56
	// the NVRAM file: read once, the byte of register 30 found in the chip
	std::vector<uint8_t> nv(512);
	memcpy(nv.data(), "DS12\1\x19", 6); nv[64 + 30] = 0xA7;   // base year 2025
	cmd({0x1d, 512, 0, 0, 0}); cmd({0x1c, 0x80});
	int slot = -1;
	for (int i = 0; i < 20 && slot < 0; i++) slot = block(nv);
	ticks(50);
	printf("NVRAM: slot %d, register 30 = %02X\n", slot, tb->nv_30);
	bad += slot != 7 || tb->nv_30 != 0xA7;
	ticks(200);
	printf("clock: year %d, month %d, day %d\n", tb->nv_y, tb->nv_mo, tb->nv_d);
	bad += tb->nv_y != 83 || tb->nv_mo != 12 || tb->nv_d != 22;

	// mounts: bit 7 is slot 7 alone, and with another slot its read-only flag;
	// slot 6 is the floppy, ID 7
	auto mount = [&](int stat, bool prot, int ids, int ro) {
		cmd({0x1e, uint16_t(st), uint16_t(st >> 16 | prot << 3), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});
		cmd({0x1d, 0x8000, 0x16, 0, 0}); cmd({0x1c, uint16_t(stat)}); ticks(200);
		bool ok = tb->mnt == ids && tb->mnt_ro == ro && tb->nv_mnt == 1;
		printf("mount %02X%s: IDs %02X, read-only %02X, NVRAM %d%s\n", stat, prot ? " protected" : "", tb->mnt, tb->mnt_ro, tb->nv_mnt, ok ? "" : " WRONG");
		bad += !ok;
	};
	mount(0x90, false, 0x10, 0x10); mount(0x40, false, 0x90, 0x10); mount(0x40, true, 0x90, 0x90);
	mount(0x01, true, 0x91, 0x90); mount(0x82, false, 0x93, 0x92); mount(0xA0, false, 0xB3, 0xB2);
	mount(0x40, false, 0xB3, 0x32); mount(0xC0, false, 0xB3, 0xB2); mount(0x40, false, 0xB3, 0x32); mount(0x20, false, 0xB3, 0x12); mount(0x90, false, 0xB3, 0x12);
	cmd({0x1e, uint16_t(st), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});

	// the line about VMS without a display: Serial port and Short only
	for (int o = 0; o < 4; o++) {
		cmd({0x1e, uint16_t((st & ~0x18) | o << 3), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0}); ticks(10);
		if ((tb->mask >> 1 & 1) != (o == 1)) { bad++; printf("menu mask %04X with options %d\n", tb->mask, o); }
	}
	cmd({0x1e, uint16_t(st), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});

	bool pick = plus("pick");
	if (pick) {
		auto fill = [](int v) { return std::vector<uint8_t>(64, v); };
		auto roms = [&](const char *what, int r, int o, int k) {
			bool ok = tb->rom0 == r && tb->opt0 == o && tb->kbd0 == k;
			printf("ROMs %s: %02X %02X %02X%s\n", what, tb->rom0, tb->opt0, tb->kbd0, ok ? "" : " WRONG"); bad += !ok;
		};
		cmd({0x1e, uint16_t(st | 1), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});
		send(0x00, fill(0x11)); send(0x40, fill(0x12)); send(0x80, fill(0x13)); roms("without a pick", 0x11, 0x12, 0x13);
		send(0x41, fill(0x21));                     // a .bin
		send(0x00, fill(0x31)); send(0x40, fill(0x32)); send(0x80, fill(0x33)); roms("with one pick", 0x21, 0x32, 0x33);
		send(0x02, fill(0x42)); send(0x03, fill(0x43));
		send(0x00, fill(0x51)); send(0x40, fill(0x52)); send(0x80, fill(0x53)); roms("with three", 0x21, 0x42, 0x43);
		cmd({0x1e, uint16_t(st), uint16_t(st >> 16), uint16_t(st >> 32), uint16_t(st >> 48), 0, 0, 0, 0});
	}
	if (plus("kbdrom")) load(pick ? 3 : 0x80, plus("kbdrom"));
	if (plus("optrom")) load(pick ? 2 : 0x40, plus("optrom"));
	load(pick ? 1 : 0, plus("rom"));
	if (pick) {
		ticks(net ? 100000 : 1000); bool ran = !tb->cpu_rst;
		send(3, std::vector<uint8_t>(64, 0x63)); bool rst = held; ticks(1000);
		printf("keyboard ROM picked: CPU %s, %s, %s\n", ran ? "runs" : "stands", rst ? "in reset" : "NOT in reset", tb->cpu_rst ? "stands" : "runs");
		bad += !ran || !rst || tb->cpu_rst;
		if (plus("kbdrom")) load(3, plus("kbdrom"));
	}
	uint64_t end = cyc + ms * 50000, want = 1280 * 1024 * 3;
	bool led = false, redo = plus("twice");
	while (cyc < end && !(led && pics >= 2)) {
		tick();
		if (!tb->net_ok && tb->leds) bad++;
		if (redo && tb->leds == until) {
			redo = false; ticks(3000);
			tb->reset = 1; ticks(60000); tb->reset = 0; ticks(10);
			printf("[%.3f ms] reset again\n", cyc / 50000.0); end = cyc + ms * 50000;
		}
		else if (!led && !redo && tb->leds == until) {
			led = true; pics = 0;
		}
	}
	int mb = 128 >> (st >> 1 & 3);
	printf("memory: %d MB, %d wanted\n", tb->mem_mb, mb); bad += tb->mem_mb != mb;
	printf("[%.3f ms] LED %02X %s, picture %zu of %zu bytes, %d other faults\n", cyc / 50000.0, until, led ? "seen" : "NOT seen", frame.size(), (size_t)want, bad);
	uint64_t want_mac = net ? 0x08002BAABBCC : 0x08002B000000;
	printf("address %012llX, ring %s\n", (unsigned long long)tb->niaddr, tb->ring_ok ? "declared" : "off");
	if (tb->niaddr != want_mac || tb->ring_ok != net) { bad++; puts("network: wrong"); }
	if (plus("ppm")) {
		FILE *f = fopen(plus("ppm"), "wb");
		fprintf(f, "P6\n1280 1024\n255\n"); fwrite(frame.data(), 1, frame.size(), f); fclose(f);
	}
	// the modem port: grey until vt-netd answers, then each choice's mode on the ring
	auto modem = [&](int o) { cmd({0x1e, uint16_t(st), uint16_t((st >> 16 & 0x3FFF) | o << 14), uint16_t(o >> 2), 0, 0, 0, 0, 0}); ticks(50000); };
	modem(7); bool grey = !(tb->mask >> 2 & 1) && tb->msr == 0x0707; tb->vtnetd = 1; ticks(100000);
	bool shown = tb->mask >> 2 & 1; std::string md;
	for (int o = 0; o < 8; o++) {
		static const int want_md[8] = {0, 3, 0, 11, 0, 1, 0, 2};
		modem(o); md += " " + std::to_string(tb->md_mode); bad += tb->md_mode != want_md[o] || tb->msr != (o & 1 ? 0 : 0x0707);
	}
	tb->vtnetd = 0; ticks(100000); modem(0); bool gone = !(tb->mask >> 2 & 1) && tb->msr == 0x0707;
	printf("modem port: %s, then %s, modes%s, then %s\n", grey ? "grey" : "NOT grey", shown ? "shown" : "NOT shown", md.c_str(), gone ? "grey" : "NOT grey");
	bad += !grey || !shown || !gone;
	// the disk swap guard: the CPU stands still, a message at each close of the menu
	auto runs = [&](uint64_t n) { uint16_t a = tb->acks; ticks(n); return uint16_t(tb->acks - a); };
	int r0 = runs(100000), i0 = tb->msgs; tb->used1 = 1; ticks(4); tb->osd = 1;
	cmd({0x1d, 0x8000, 0x16, 0, 0}); cmd({0x1c, 0x02}); ticks(100); tb->used1 = 0;
	int r1 = runs(500000), i1 = tb->msgs; tb->osd = 0; ticks(10);
	int i2 = tb->msgs; tb->osd = 1; ticks(10); tb->osd = 0; ticks(10); int i3 = tb->msgs;
	cmd({0x1e, uint16_t(st | 1)}); ticks(100); cmd({0x1e, uint16_t(st)}); ticks(200000); int r2 = runs(100000);
	printf("guard: answers %d, held %d, after the reset %d; messages %d, menu open %d, closed %d, again %d\n", r0, r1, r2, i0, i1, i2, i3);
	bad += !r0 || r1 || !r2 || i0 || i1 || i2 != 1 || i3 != 2;
	// Apply and reset: for each option taken at a reset, for no other, gone when put back or taken
	auto stat = [&](uint64_t v) { cmd({0x1e, uint16_t(v), uint16_t(v >> 16), uint16_t(v >> 32), uint16_t(v >> 48), 0, 0, 0, 0}); ticks(10); return tb->mask >> 15 & 1; };
	static const int at_reset[] = {1, 2, 3, 4, 20, 21, 22, 28, 29}; int wrong = stat(st);
	for (int b = 1; b < 35; b++) {
		bool w = std::count(at_reset, at_reset + 9, b);
		if (b == 12 || b == 17) continue;
		wrong += stat(st ^ 1ull << b) != w; wrong += stat(st);
	}
	uint64_t ch = st ^ 0x10; wrong += !stat(ch); stat(ch | 1); ticks(100); wrong += stat(ch); wrong += !stat(st); stat(st | 1); ticks(100); wrong += stat(st);
	bool rows = conf.find(";HFR[0],Reset;hFR[0],Apply and reset;") != std::string::npos && conf.find(";d2P1O[30],Modem") != std::string::npos && conf.find(";d2P1O[32:31],Net") != std::string::npos;
	printf("apply and reset: %d wrong, rows %s\n", wrong, rows ? "right" : "WRONG"); bad += wrong + !rows;
	ticks(200000);
	// CD audio: a play of one sector, asked for on slot 4 by its number, to the speaker
	std::vector<uint8_t> au(2560); for (int i = 0; i < 2352; i += 2) au[i + 1] = 0x40;
	au[2352] = 0x5A; au[2353] = 1; tb->cd_go = 1; ticks(1); tb->cd_go = 0;
	slot = -1; for (int i = 0; i < 20 && slot < 0; i++) slot = block(au);
	uint32_t l0 = b_lba, n0 = b_n; int more = block(au), top = 0;
	for (int i = 0; i < 100000; i++) { tick(); top = std::max<int>(top, int16_t(tb->cd_out)); }
	printf("CD audio: slot %d, block %06X, %d blocks, level %d, then %s\n", slot, l0, n0, top, more < 0 ? "nothing" : "more");
	bad += slot != 4 || l0 != 0x900000 || n0 != 5 || more >= 0 || top < 0xFD0 || top > 0x1000;
	bool ok = led && frame.size() == want && !bad;
	puts(ok ? "PASS" : "FAIL");
	return !ok;
}
