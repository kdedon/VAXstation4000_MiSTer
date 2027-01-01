// Bench of ka49_trace: known events, then what it sends is compared.
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>
#include "Vka49_trace.h"
#include "verilated.h"
static Vka49_trace *t; static std::string got; static int st = -1, cnt; static unsigned ch;
static bool dec = true;                             // the line carries the trace
static const int BIT = 10, REST = 50000000 / 800, LATE = 5000000;
static void tick() {
	t->clk = 0; t->eval(); t->clk = 1; t->eval();
	if (!dec) st = -1;
	else if (st < 0) { if (!t->txd) { st = 0; cnt = BIT + BIT / 2; ch = 0; } }
	else if (--cnt == 0) { if (st < 8) { ch |= t->txd << st; st++; cnt = BIT; } else { if (!t->txd) { puts("FAIL stop bit"); exit(1); } got += (char)ch; st = -1; } }
}
static void run(int n) { while (n--) tick(); }
static void io(bool we, unsigned a, bool err = false, bool irq = false) {
	t->io_stb = 1; t->io_we = we; t->io_adr = a; run(3); t->io_ack = 1; t->io_err = err; if (irq) { t->irq_ack = 1; t->irq_lvl = 0x15; t->irq_avec = 0x148; }
	tick(); t->irq_ack = 0; t->io_ack = 0; t->io_err = 0; t->io_stb = 0; run(2);
}
static std::string send(bool ref = true) {
	got.clear(); t->send = 1; run(5); if (!t->busy) { puts("FAIL not sent"); exit(1); }
	for (long n = 0; t->txd; n++) { tick(); if (n > REST + 100) { puts("FAIL no start"); exit(1); } }
	if (ref) io(false, 0x25000000);                 // while it sends: not kept
	for (long n = 0; t->busy; n++) { tick(); if (n > 1000000) { puts("FAIL no end"); exit(1); } }
	t->send = 0; run(5); if (got.size() != 261 * 12) { printf("FAIL %zu characters\n", got.size()); exit(1); }
	return got;
}
static int bad;
static void want(const std::string &s, int l, const char *w) {
	std::string g = s.substr((l < 0 ? 261 + l : l) * 12, 12);
	if (g != std::string(w) + "\r\n") { printf("FAIL line %d: %s want %s\n", l, g.substr(0, 10).c_str(), w); bad++; }
}
int main(int ac, char **av) {
	Verilated::commandArgs(ac, av); t = new Vka49_trace;
	t->line = 1; t->rst_pwr = 1; t->rst_cpu = 1; run(5); t->rst_pwr = 0; run(5);
	t->pc = 0x20040000; t->leds = 0xA5; t->haltcode = 6; t->psl = 0x041F0000;
	std::string s = send(); want(s, 0, "9120040000"); want(s, 1, "A0041F0000"); want(s, 2, "B000000000"); want(s, 4, "D0A5060000"); want(s, -1, "0000000000");
	t->rst_cpu = 0; run(5);
	io(false, 0x25000000); io(false, 0x25000000); io(false, 0x25000000); io(true, 0x25000000);
	t->pc = 0x1234; io(false, 0x26800000, true); t->mcheck = 1; run(3); t->mcheck = 0;
	t->pc = 0x5678; io(true, 0x38000004, true, true);
	t->d_stb = 1; t->d_adr = 0x07FFFFFC; t->d_we = 1; run(3); t->d_ack = 1; t->d_err = 1; tick(); t->d_ack = 0; t->d_err = 0; t->d_stb = 0; run(3);
	t->halted = 1; run(5);
	s = send();
	want(s, 0, "9200005678"); want(s, 2, "B826800000"); want(s, 3, "C000001234"); want(s, 4, "D0A5060300");
	const char *e[] = {"7020040000", "0025000000", "2025000000", "1026800000", "6000001234", "3038000004", "4000150148", "8007FFFFFC", "5000005678"};
	for (int i = 0; i < 9; i++) want(s, i - 9, e[i]);
	want(s, -10, "0000000000");
	// what waits: each alone for 3 ms; busy with short ones does not count
	for (int k = 0; k < 4; k++) {
		t->io_stb = k == 0; t->d_stb = k == 1; t->x_req = k == 2; t->m_stb = k == 3; run(150001); s = send(k != 0);
		char w[16]; snprintf(w, 16, "D0A50603%02X", 1 << k); want(s, 4, w);
		t->io_stb = 0; t->d_stb = 0; t->x_req = 0; t->m_stb = 0; run(5);
	}
	for (int i = 0; i < 10000; i++) { t->m_stb = i % 10 != 0; run(11); }
	t->m_stb = 0;
	s = send(); want(s, 4, "D0A5060300");
	// a row of references to a table
	for (int i = 0; i < 600; i++) io(true, 0x21010000 + 16 * i);
	io(true, 0x25800004); io(true, 0x25800000);
	s = send(); const char *r[] = {"2021010000", "2021011000", "2021012000", "2025800004", "2025800000"};
	for (int i = 0; i < 5; i++) want(s, i - 5, r[i]);
	// more than the ring holds: the last 256; a reset of the CPU keeps them
	for (int i = 0; i < 1000; i++) io(i & 1, 0x20000000 + 4 * i);
	t->rst_cpu = 1; run(5); s = send(); want(s, 0, "9300005678"); want(s, 5, "0020000BA0"); want(s, 6, "2020000BA4"); want(s, -1, "2020000F9C");
	t->rst_cpu = 0; t->halted = 0; run(5); s = send(); want(s, 2, "B026800000"); want(s, 4, "D0A5060000"); want(s, -1, "7000005678");
	// the machine's characters on the line are whole, before and after
	const int CH = REST / 12 * 10;
	auto chr = [&](bool busy) { for (int b = 0; b < 10; b++) { t->line = b == 9 || b > 0 && 0x55 >> (b - 1) & 1; for (int i = 0; i < CH / 10; i++) { tick(); if (t->txd != t->line) { puts("FAIL a character cut"); exit(1); } } } if (busy != (bool)t->busy) { puts("FAIL busy"); exit(1); } };
	dec = false; run(2 * REST); chr(false); t->send = 1; for (int i = 0; i < 5; i++) chr(true);
	got.clear(); dec = true; run(REST + 100); if (t->txd && st < 0 && got.empty()) { puts("FAIL no start after the characters"); exit(1); }
	while (got.size() < 3000) tick();
	t->line = 0; while (t->busy) tick(); run(REST / 12 * 5); if (!t->txd) { puts("FAIL given back inside a character"); exit(1); }
	dec = false; t->line = 1; run(REST + 100); t->line = 0; run(3); if (t->txd) { puts("FAIL not given back"); exit(1); }
	// a line that never rests
	t->send = 0; run(5); t->send = 1; got.clear();
	for (long n = 0; n < LATE - 1000; n++) { t->line = n / 100 & 1; tick(); }
	t->line = 1; run(100); dec = true; run(3000); if (got.size() < 5) { puts("FAIL a busy line keeps the trace away"); bad++; }
	puts(bad ? "FAIL trace" : "PASS trace"); return bad != 0;
}
