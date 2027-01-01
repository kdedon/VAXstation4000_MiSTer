// gfxsim.h - ka49_gfx in Verilator with a DDRAM model, its two clocks and a
// picture grabber. Used by the bench (tb_gfx.cpp) and by the KA49 simulator.
#pragma once
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <vector>
#include "Vgfx_top.h"
#include "verilated.h"

struct Ddr {                                    // latency profile, clocks of clk
	int lat0 = 12, lat1 = 40;               // from the request to the first word
	int slow = 32, slow0 = 100, slow1 = 300; // one read in `slow` takes slow0..slow1
	int gap = 10;                           // per cent of clocks without a word, or busy
};

static char **args; static int nargs;           // for +options
struct Gfx {
	VerilatedContext ctx;
	Vgfx_top *t;
	Ddr prof;
	std::vector<uint8_t> mem;               // byte 0x30000000 on: buffer, ROM, the rest
	uint64_t now = 0, clk_at = 0, pix_at = 0, cyc = 0, pcyc = 0;    // ps
	uint64_t pix_ps = 10526;
	uint64_t rng = 1;
	int hung = 0;
	// DDRAM
	uint32_t ra = 0, wa = 0; int rn = 0, wn = 0; int64_t rat = 0; int maxlat = 0;
	uint64_t words = 0;
	// the other user of the DDRAM
	bool aux_on = false; int aux_st = 0; uint32_t aux_a = 0; uint64_t aux_d = 0; bool aux_we = false;
	std::vector<uint64_t> aux_ref; long aux_n = 0, aux_bad = 0; uint64_t aux_t0 = 0, aux_max = 0;
	// pictures
	bool grab = false; std::vector<uint32_t> pic, frame; int gx = 0, gy = 0, fw = 0, fh = 0; long frames = 0, lines = 0;
	bool de_q = false, hs_q = false, vs_q = false; uint64_t hs_at = 0, vs_at = 0, vs_hs = 0; uint64_t hs_per = 0, vs_per = 0; int lines_vs = 0; int hmin = 1 << 30, hmax = 0;
	std::function<void()> on_vs, on_clk;

	uint32_t rnd() { rng ^= rng << 13; rng ^= rng >> 7; rng ^= rng << 17; return (uint32_t)(rng >> 16); }
	Gfx() : mem(16u << 20), aux_ref(4096) {
		if (args) ctx.commandArgs(nargs, args);
		t = new Vgfx_top(&ctx);
		t->clk = t->clk_pix = 0; t->rst_pwr = t->rst = 1; t->go = t->we = 0; t->x_rd = t->x_we = 0;
		t->ddr_busy = 0; t->ddr_dout_ready = 0; t->direct = t->hz72 = 0; t->a = 0; t->be = 0; t->d = 0;
		t->u_rst = 1; t->u_sel = t->u_wr = t->u_ip = 0; t->u_a = 0; t->u_d = 0; t->u_e = 0;
		for (int i = 0; i < 8; i++) tick();
		t->rst_pwr = 0;
		for (int i = 0; i < 8; i++) tick();
		t->rst = 0;
		for (int i = 0; i < 8; i++) tick();
	}
	~Gfx() { t->final(); delete t; }
	void mode(bool direct, bool hz72) { t->direct = direct; t->hz72 = hz72; pix_ps = !direct ? 10526 : hz72 ? 7645 : 8405; }

	uint8_t *at(uint32_t wadr) { return &mem[((wadr - 0x06000000u) & 0x1FFFFF) << 3]; }
	void pixel() {                          // at a rising edge of clk_pix
		pcyc++;
		bool de = t->de, hs = t->hs, vs = t->vs;
		if (de) { if (grab) pic.push_back(t->r << 16 | t->g << 8 | t->b); gx++; }
		if (de_q && !de) { fw = gx; gx = 0; gy++; }
		if (hs && !hs_q) { if (vs && lines_vs++ == 0) vs_hs = pcyc - vs_at; hs_per = pcyc - hs_at; hs_at = pcyc; lines++; if (frames > 1) { if ((int)hs_per < hmin) hmin = hs_per; if ((int)hs_per > hmax) hmax = hs_per; } }
		if (vs && !vs_q) { lines_vs = 0; vs_per = pcyc - vs_at; vs_at = pcyc; fh = gy; gy = 0; frame.swap(pic); pic.clear(); frames++; if (on_vs) on_vs(); }
		de_q = de; hs_q = hs; vs_q = vs;
	}
	void ddr_out() {                        // the model's answers for the next edge
		bool g = prof.gap && (int)(rnd() % 100) < prof.gap;
		t->ddr_busy = rn != 0 || g;
		t->ddr_dout_ready = 0;
		if (rn && (int64_t)cyc >= rat && !(prof.gap && (int)(rnd() % 100) < prof.gap)) {
			memcpy(&t->ddr_dout, at(ra), 8); t->ddr_dout_ready = 1;
		}
	}
	void ddr_edge() {
		if (t->ddr_dout_ready) { ra++; rn--; words++; }
		else if (t->ddr_rd && !t->ddr_busy) {
			ra = t->ddr_addr; rn = t->ddr_burstcnt;
			int l = prof.slow && rnd() % prof.slow == 0 ? prof.slow0 + rnd() % (prof.slow1 - prof.slow0 + 1)
			                                            : prof.lat0 + rnd() % (prof.lat1 - prof.lat0 + 1);
			if (l > maxlat) maxlat = l;
			rat = cyc + l;
		} else if (t->ddr_we && !t->ddr_busy) {
			if (!wn) { wa = t->ddr_addr; wn = t->ddr_burstcnt; }
			uint8_t *p = at(wa);
			for (int i = 0; i < 8; i++) if (t->ddr_be >> i & 1) p[i] = (uint8_t)(t->ddr_din >> (8 * i));
			wa++; wn--; words++;
		}
	}
	void aux_step() {                       // random words at 30800000, checked
		if (!aux_on && !aux_st) return;
		if (aux_st == 0) {
			if (rnd() % 64) return;
			aux_a = rnd() % 4096; aux_we = rnd() & 1; aux_d = (uint64_t)rnd() << 32 | rnd();
			t->x_addr = 0x06100000 - 0x1000 + aux_a; t->x_din = aux_d; t->x_be = 0xFF; t->x_rd = !aux_we; t->x_we = aux_we;
			aux_st = 1; aux_t0 = cyc; aux_n++;
		}
	}
	bool xb, xr; uint64_t xd;
	void aux_sample() { xb = t->x_busy; xr = t->x_rdy; xd = t->x_dout; }
	void aux_edge() {
		if (aux_st == 1 && !xb) {
			t->x_rd = t->x_we = 0;
			if (aux_we) { aux_ref[aux_a] = aux_d; aux_st = 0; } else aux_st = 2;
		} else if (aux_st == 2 && xr) { if (xd != aux_ref[aux_a]) aux_bad++; aux_st = 0; }
		if (aux_st == 0 && aux_t0) { if (cyc - aux_t0 > aux_max) aux_max = cyc - aux_t0; aux_t0 = 0; }
	}
	void eval() { t->eval(); }
	bool a_s, n_s; uint32_t r_s;            // ack, none, rdat before the edge
	void tick() {                           // one clock of clk
		uint64_t end = clk_at + 20000;
		while (pix_at < clk_at) pix_edge();
		aux_step(); ddr_out(); eval();
		a_s = t->ack; n_s = t->none; r_s = t->rdat; aux_sample();
		ddr_edge();
		t->clk = 1; eval(); aux_edge(); cyc++;
		if (on_clk) on_clk();
		uint64_t mid = clk_at + 10000;
		while (pix_at < mid) pix_edge();
		t->clk = 0; eval();
		clk_at = end;
	}
	void pix_edge() { pixel(); t->clk_pix = 1; eval(); t->clk_pix = 0; eval(); pix_at += pix_ps; }
	void run(uint64_t n) { while (n--) tick(); }
	uint32_t bus(bool w, uint32_t pa, uint32_t d, int be, bool *none = nullptr) {
		t->a = (pa & 0x1FFFFFF) >> 2; t->we = w; t->be = be; t->d = d; t->go = 1; tick(); t->go = 0;
		uint32_t r = 0; int n = 0; bool no = false;
		for (;;) {
			tick();
			if (a_s) { r = r_s; no = n_s; break; }
			if (++n > 200000) { hung++; fprintf(stderr, "gfx: no ack %s %08x\n", w ? "W" : "R", pa); break; }
		}
		if (none) *none = no;
		tick(); tick();
		return r;
	}
	uint32_t rd(uint32_t pa) { return bus(false, pa, 0, 15); }
	void wr(uint32_t pa, uint32_t d, int be = 15) { bus(true, pa, d, be); }
	uint8_t *fb() { return &mem[0]; }
	void rom(const uint8_t *p, size_t n) { memcpy(&mem[0xD80000], p, n); }
};
