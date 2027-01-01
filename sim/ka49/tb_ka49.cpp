// tb_ka49.cpp - driver of the KA49 machine's simulation.
//
//   sim/obj/Vtb_ka49 +rom=FILE [+kbdrom=FILE] [+old] [+mem=0..3] [+test]
//       [+max_ms=N] [+idle_ms=N] [+after_ms=N] [+type=STR] [+pc_ms=N]
//       [+iolog[=MS]] [+slowload] [+nvok] [+obfull] [+save=FILE] [+restore=FILE]
//       [+wall=S] [+noterm] [+id0=FILE .. +id7=FILE] [+mount] [+sdlog]
//       [+optrom=FILE] [+gfxcon] [+direct] [+ppm=MS] [+trace=MS] [+rst=MS] [+brk=MS]
//       [+nopix] [+leds=HEX] [+keys=MS:TEXT] [+mouse=MS] [+keep] [+ram=FILE] [+over=FILE] [+poke=ADDR:BYTES,..] [+modem=N] [+vtnetd]
//
// +old: the microcoded CPU alone. +mem: 16, 32, 64, 128 MB. +test: the
// self-tests after the console's start. +type: typed on line 3 at the first
// ">>>", then runs to the next one. +nvok: the NVRAM holds the console's
// signature. The ROM goes straight into the SDRAM model, its last bytes (with
// +slowload all) through the loader. The O-bits are clear in the memory model, so
// the ROM's loop over them is cut to its first and last regions unless +obfull.
// +save: the whole state at the end of the run, about 100 MB; +restore: go on from
// there with the same program file and any other options. Times count from the
// reset, max_ms too. Line 3's terminal answers a device attributes request as a
// VT220 does; +noterm: there is none, and the ROM waits 3 s for it. +wall: stop
// after so many seconds of real time.
// +idN: image for that SCSI ID, 4 the CD, 5 the tape, 7 the floppy; writes are not kept.
// After +restore they must be given again; +mount: as newly mounted.
// +optrom: the graphics option ROM's image, 256 KB; its first 4 KB through the loader. +gfxcon: console on the screen
// and keyboard. +direct: 72 Hz picture. +nopix: no pixel clock, faster. +leds: stop when they show this or E1 to EF. +ppm: a picture every so many ms, to
// screen-<ms>.ppm; the last one to screen.ppm.
// +trace: ask for the trace then (tools/trace.py reads it from the output); it ends
// the run. +rst: the user reset, held from then on. +brk: on line 3 a break of 5 ms
// then, 10 ms after its start a character of zeros, 15 ms after it another break.
// +keys: typed on the keyboard from then on, small letters and digits, "/" for Return, a key every 120 ms.
// +mouse: moved to the right from then on, 10 packets of 5 in 200 ms. +keep: writes go to the images. +ram: what the memory holds
// at the start. +over: laid over the start of the ROM. +poke: bytes changed in it, all hexadecimal. +modem: line 2's mode, 11 raw and TCP; +vtnetd: vt-netd answers and sends without end.
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <ctime>
#include <deque>
#include <string>
#include <vector>
#include <fcntl.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include "Vtb_ka49.h"
#include "Vtb_ka49___024root.h"
#include "verilated.h"
#include "verilated_save.h"

static Vtb_ka49 *tb;
static uint64_t cycles;
static std::deque<char> txq;
static int tx_bit = -1;
static bool in_brk;
static uint32_t tx_clk;
static uint8_t tx_ch;
static const uint32_t BIT = 50000000 / 9600;
static const uint64_t MS = 50000;
#define V(x) tb->rootp->tb_ka49__DOT__##x
#define CPU(x) V(sys__DOT__cm__DOT__cpu__DOT__j__DOT__cpu__DOT__##x)

// the HPS's side of the images: a byte every 4 clocks, SD_WAIT clocks before a request is seen
static struct { uint8_t *p; uint64_t n; } img[8];
static const int SD_WAIT = 2000;
static int sd_st, sd_id, sd_n, sd_i, sd_w;
static bool sd_put, sd_log;
static uint32_t sd_l;
static void images() {
	tb->sd_buff_wr = 0;
	if (sd_st == 0) {
		int r = tb->sd_rd | tb->sd_wr;
		if (!r) return;
		sd_id = __builtin_ctz(r); sd_put = tb->sd_wr != 0; sd_w = SD_WAIT; sd_st = 1;
	} else if (sd_st == 1) {
		if (--sd_w) return;
		sd_l = sd_id == 4 ? tb->cd_lba : tb->sd_lba; sd_n = ((sd_id == 4 ? tb->cd_blk_cnt : tb->sd_blk_cnt) + 1) * 512; sd_i = 0; sd_st = 2; tb->sd_ack = 1 << sd_id; tb->sd_buff_addr = 0;
		if (sd_log) printf("\n[%.3f ms] image %d %s %u + %d\n", cycles / 50000.0, sd_id, sd_put ? "W" : "R", sd_l, sd_n / 512);
	} else if (!(++sd_w & 3)) {
		uint64_t a = sd_l * 512ull + sd_i;
		if (sd_i == sd_n) { tb->sd_ack = 0; sd_st = 0; }
		else if (sd_put) { if (a < img[sd_id].n) img[sd_id].p[a] = tb->sd_buff_din; tb->sd_buff_addr = ++sd_i; }
		else { tb->sd_buff_dout = a < img[sd_id].n ? img[sd_id].p[a] : 0; tb->sd_buff_wr = 1; sd_i++; }
	} else if ((sd_w & 3) == 2 && !sd_put) tb->sd_buff_addr = sd_i;
}
static std::vector<uint8_t> pic, frame;
static bool vs_q;
static const char *keys; static uint64_t keys_at = ~0ull, mouse_at = ~0ull;
static uint8_t ps2(char c) {                 // scan code, set 2
	static const uint8_t az[] = {0x1C,0x32,0x21,0x23,0x24,0x2B,0x34,0x33,0x43,0x3B,0x42,0x4B,0x3A,0x31,0x44,0x4D,0x15,0x2D,0x1B,0x2C,0x3C,0x2A,0x1D,0x22,0x35,0x1A},
		n[] = {0x45,0x16,0x1E,0x26,0x25,0x2E,0x36,0x3D,0x3E,0x46};
	return c >= 'a' && c <= 'z' ? az[c - 'a'] : c >= '0' && c <= '9' ? n[c - '0'] : c == '/' ? 0x5A : 0x29;
}
static void hand(uint64_t t) {               // keyboard and mouse at time t
	if (t >= keys_at && (t - keys_at) % (60 * MS) == 0) {
		uint64_t k = (t - keys_at) / (60 * MS);
		if (k / 2 < strlen(keys)) tb->ps2_key = (~k & 1) << 10 | (~k & 1) << 9 | ps2(keys[k / 2]);
	}
	if (t >= mouse_at && (t - mouse_at) % (20 * MS) == 0 && t - mouse_at < 200 * MS) tb->ps2_mouse = (~tb->ps2_mouse & 1 << 24) | 5 << 8 | 8;
}
static uint32_t pix_ps = 10526, pix_t;       // ps
static bool nopix;
static void pix(uint32_t ps) {                  // the pixel clock's edges in the next ps
	if (nopix) return;
	for (pix_t += ps; pix_t >= pix_ps; pix_t -= pix_ps) {
		if (tb->vid_de) { pic.push_back(tb->vid_r); pic.push_back(tb->vid_g); pic.push_back(tb->vid_b); }
		if (tb->vid_vs && !vs_q) { frame.swap(pic); pic.clear(); }
		vs_q = tb->vid_vs;
		tb->clk_pix = 1; tb->eval(); tb->clk_pix = 0; tb->eval();
	}
}
static void picture(const char *fn) {
	if (frame.size() != 1280 * 1024 * 3) return;
	FILE *f = fopen(fn, "wb");
	if (!f) return;
	fprintf(f, "P6\n1280 1024\n255\n"); fwrite(frame.data(), 1, frame.size(), f); fclose(f);
}
static void tick() {
	images();
	if (tx_bit < 0 && !txq.empty()) { tx_ch = txq.front(); txq.pop_front(); tx_bit = 0; tx_clk = 0; }
	tb->uart_rxd = in_brk ? 0 : tx_bit < 0 || tx_bit > 8 ? 1 : tx_bit == 0 ? 0 : (tx_ch >> (tx_bit - 1)) & 1;
	if (tx_bit >= 0 && ++tx_clk >= BIT) { tx_clk = 0; if (++tx_bit > 40) tx_bit = -1; }
	tb->clk = 1; tb->clk100 = 1; tb->eval();
	tb->clk100 = 0; tb->eval(); pix(10000);
	tb->clk = 0; tb->clk100 = 1; tb->eval();
	tb->clk100 = 0; tb->eval(); pix(10000);
	cycles++;
}
static const char *plus(const char *name) {
	const char *v = Verilated::commandArgsPlusMatch(name);
	if (!v || !*v) return nullptr;
	v += 1 + strlen(name);
	if (*v == '=') v++;
	return strdup(v);
}
static uint64_t num(const char *name, uint64_t d) { const char *v = plus(name); return v && *v ? strtoull(v, 0, 0) : d; }
static std::vector<uint8_t> file(const char *fn) {
	std::vector<uint8_t> v;
	FILE *f = fopen(fn, "rb");
	if (!f) { perror(fn); exit(1); }
	int c;
	while ((c = fgetc(f)) != EOF) v.push_back(c);
	fclose(f);
	return v;
}
static void load(int index, const std::vector<uint8_t> &v, size_t from, size_t to = ~0) {
	tb->ioctl_index = index; tb->ioctl_download = 1;
	for (int i = 0; i < 4; i++) tick();
	for (size_t i = from; i < v.size() && i < to; i++) {
		while (tb->ioctl_wait) tick();
		tb->ioctl_addr = i; tb->ioctl_dout = v[i];
		tb->ioctl_wr = 1; tick(); tb->ioctl_wr = 0; tick();
	}
	while (tb->ioctl_wait) tick();
	tick();
	tb->ioctl_download = 0;
	for (int i = 0; i < 16; i++) tick();
}

int main(int argc, char **argv) {
	Verilated::commandArgs(argc, argv);
	setvbuf(stdout, nullptr, _IOLBF, 0);
	tb = new Vtb_ka49;
	if (!plus("rom")) { fprintf(stderr, "+rom=FILE needed\n"); return 1; }
	std::vector<uint8_t> rom = file(plus("rom"));
	nopix = plus("nopix") != nullptr;
	if (plus("over")) { std::vector<uint8_t> o = file(plus("over")); memcpy(rom.data(), o.data(), std::min(o.size(), rom.size())); }
	for (const char *p = plus("poke"); p && *p;) {
		char *e;
		for (size_t a = strtoull(p, &e, 16) - 0x20040000; *e == ':' || isxdigit(*e); a++) {
			e += *e == ':'; const char h[3] = {e[0], e[1], 0};
			rom.at(a) = strtoul(h, 0, 16); e += 2;
		}
		p = *e ? e + 1 : e;
	}
	uint64_t max_ms = num("max_ms", 20000), idle_ms = num("idle_ms", 10000), after_ms = num("after_ms", 5), pc_ms = num("pc_ms", 0);
	const char *type = plus("type");
	uint64_t start;
	const char *restore = plus("restore"), *save = plus("save");
	if (plus("direct")) pix_ps = 7645;
	tb->slow = num("slow", 0);
	if (restore) {
		VerilatedRestore rs;
		rs.open(restore); rs >> *tb >> cycles >> start; rs.close(); tb->slow = num("slow", tb->slow);
	} else {
		tb->rst_mem = 1; tb->rst_sys = 1; tb->fast_en = !plus("old"); tb->mem_opt = num("mem", 0); tb->modem = num("modem", 0); tb->vtnetd = plus("vtnetd") != nullptr;
		tb->con_ser = !plus("gfxcon"); tb->vid_direct = plus("direct") != nullptr;
		tb->full_test = plus("test") != nullptr; tb->uart_rxd = 1;
		// 12:34:56, Tuesday 22 December
		tb->nv_time = 0x0C16030C2238ull;
		for (int i = 0; i < 20; i++) tick();
		tb->rst_mem = 0;
		while (!V(sys__DOT__mem_ready)) tick();
		tb->nv_seed = 1; tick(); tb->nv_seed = 0;
		while (V(sys__DOT__board__DOT__rtc__DOT__clr_run)) tick();
		size_t from = plus("slowload") || rom.size() < 16 ? 0 : rom.size() - 16;
		for (size_t i = 0; i < from; i++) {
			auto &w = V(ddr__DOT__mem)[0x1A0000 + i / 8];         // DDRAM word 61A0000
			w = (w & ~(0xFFull << i % 8 * 8)) | (uint64_t)rom[i] << i % 8 * 8;
		}
		if (plus("optrom")) {                     // 256 KB, a longword for each 16-bit word
			std::vector<uint8_t> o = file(plus("optrom"));
			for (size_t i = 0; i < o.size(); i++) {
				auto &w = V(ddr__DOT__mem)[0x1B0000 + (i >> 3)];
				w = w & ~(0xFFull << (i % 8 * 8)) | (uint64_t)o[i] << (i % 8 * 8);
			}
			load(0x40, o, 0, plus("slowload") ? o.size() : 4096);
		}
		if (plus("ram")) {
			std::vector<uint8_t> o = file(plus("ram"));
			for (size_t p = 0; p < o.size(); p += 2) V(sdram__DOT__mem)[((p >> 10 ^ p >> 17) & 3) << 22 | (p >> 12 & 0x1FFF) << 9 | (p >> 1 & 511)] = o[p] | o[p + 1] << 8;
		}
		if (plus("kbdrom")) load(0x80, file(plus("kbdrom")), 0);
		load(0, rom, from);
		tb->rst_sys = 0;
		start = cycles;
	}
	if (plus("nvok")) {
		const uint8_t sig[4] = {0x55, 0xAA, 0x33, 0x0F};
		for (int i = 0; i < 4; i++)
			V(sys__DOT__board__DOT__rtc__DOT__nv_c)[0x22 + i] = V(sys__DOT__board__DOT__rtc__DOT__nv_h)[0x22 + i] = sig[i];
		V(sys__DOT__board__DOT__rtc__DOT__nv_c)[0x2F] = V(sys__DOT__board__DOT__rtc__DOT__nv_h)[0x2F] = 6;   // the SCSI controller's ID
	}
	sd_log = plus("sdlog") != nullptr;
	for (int i = 0; i < 8; i++) {
		const char n[4] = {'i', 'd', char('0' + i), 0}, *f = plus(n);
		if (!f) continue;
		int fd = open(f, plus("keep") ? O_RDWR : O_RDONLY);
		struct stat s;
		if (fd < 0 || fstat(fd, &s)) { perror(f); return 1; }
		img[i].n = s.st_size; img[i].p = (uint8_t *)mmap(0, s.st_size, PROT_READ | PROT_WRITE, plus("keep") ? MAP_SHARED : MAP_PRIVATE, fd, 0);
		if (restore && !plus("mount")) continue;
		tb->img_size = s.st_size; tb->img_readonly = i == 4; tb->img_mounted = 1 << i; tick(); tb->img_mounted = 0;
		for (int k = 0; k < 20; k++) tick();
	}
	if ((keys = plus("keys"))) { keys_at = strtoull(keys, 0, 0) * MS; keys = strchr(keys, ':'); if (!keys++) return 1; }
	if (plus("mouse")) mouse_at = num("mouse", 0) * MS;
	uint64_t ppm = num("ppm", 0);
	bool obfull = plus("obfull");
	uint64_t io_at = plus("iolog") ? num("iolog", 0) * MS : ~0ull, stop = ~0ull;
	const char *why = "max_ms";
	uint64_t tr_at = plus("trace") ? num("trace", 0) * MS : ~0ull, rst_at = plus("rst") ? num("rst", 0) * MS : ~0ull;
	uint64_t brk_at = plus("brk") ? num("brk", 0) * MS : ~0ull;
	time_t wall = plus("wall") ? time(nullptr) + num("wall", 0) : 0;
	uint32_t want = 1;
	const char *leds = plus("leds");
	std::string esc;
	bool term = !plus("noterm"), was = false;
	for (;;) {
		tick();
		uint64_t t = cycles - start;
		hand(t);
		uint32_t &moa = V(sys__DOT__board__DOT__nmc__DOT__moamr);
		if (!obfull && (moa >> 6 & 0x1FF) == 2) moa = (moa & ~0x7FC0u) | 0x1FE << 6;
		if (V(con_valid) && !was && term) {
			esc += char(V(con_data));
			if (esc.size() > 3) esc.erase(0, 1);
			if (esc == "\033[c") for (const char *p = "\033[?62;1;2;6;8c"; *p; p++) txq.push_back(*p);
		}
		was = V(con_valid);
		if (t >= rst_at) tb->rst_sys = 1;
		if (t >= brk_at) {
			uint64_t b = t - brk_at;
			if (b == 10 * MS) txq.push_back(0);
			in_brk = b < 20 * MS && b % (15 * MS) < 5 * MS;
		}
		if (t >= tr_at) { tb->trace_send = 1; if (t >= tr_at + 10 && !V(sys__DOT__tr_busy)) { why = "trace"; break; } }
		if (t >= io_at) { V(iolog) = 1; io_at = ~0ull; }
		if (pc_ms && t % (pc_ms * MS) == 0) {
			printf("\n[%llu ms] PC %08x IPL %x", (unsigned long long)(t / MS), CPU(curpc), CPU(psl_ipl));
			for (int r = 0; r < 15; r++) printf(" %08x", CPU(general_reg)[r]);
			printf("\n");
		}
		if (ppm && t % (ppm * MS) == 0) picture(("screen-" + std::to_string(t / MS) + ".ppm").c_str());
		if (V(prompts) >= want && stop == ~0ull) {
			if (type) { for (const char *p = type; *p; p++) txq.push_back(*p); txq.push_back('\r'); type = nullptr; want = V(prompts) + 1; }
			else { stop = cycles + after_ms * MS; why = "prompt"; }
		}
		if (leds && stop == ~0ull && (tb->leds == strtoul(leds, 0, 16) || (tb->leds > 0xE0 && tb->leds < 0xF0))) { stop = cycles + MS / 10; why = "leds"; }
		if (cycles >= stop) break;
		if (t >= max_ms * MS) break;
		if (wall && t % MS == 0 && time(nullptr) >= wall && txq.empty() && tx_bit < 0 && cycles - V(last_out) > 3 * MS) {   // not in the middle of an answer: +save does not keep it
			 why = "wall"; break; }
		if (cycles - V(last_out) >= idle_ms * MS) { why = "idle"; break; }
	}
	printf("\n[%.3f ms] stopped: %s; PC %08x, %llu instructions in the pipeline, %llu hand-overs\n", (cycles - start) / 50000.0, why,
	       CPU(curpc), (unsigned long long)V(n_fast), (unsigned long long)V(n_hand));
	if (save) {
		VerilatedSave sv;
		sv.open(save); sv << *tb << cycles << start; sv.close();
		printf("saved %s\n", save);
	}
	picture("screen.ppm");
	delete tb;
	return 0;
}
