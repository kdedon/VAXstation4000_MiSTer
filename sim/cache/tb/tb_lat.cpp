// How long things take, in clocks: from the first clock of a request to the
// one with its answer, counting both.
#include "Vl2_tb.h"
#include "svdpi.h"
#include "verilated.h"
#include <cstdio>
#include <functional>
typedef uint32_t u32;
static Vl2_tb c; static int ph = 0; static long now = 0;
static void tick() { c.clk = 1; c.eval(); ph ^= 1; c.ph = ph; c.clk = 0; c.eval(); now++; }
static void idle(int n = 400) { while (n--) tick(); }
static int load(u32 a, int *first = nullptr) { c.dm_req = 1; c.dm_pa = a; int n = 1, f = 0; c.eval(); while (!c.dm_done) { if (c.f_we && !f) f = n; tick(); n++; } tick(); c.dm_req = 0; if (first) *first = f ? f : n; return n; }
static int line(u32 a) { c.im_req = 1; c.im_pa = a >> 4; int n = 1; while (!c.im_ack) { tick(); n++; } tick(); c.im_req = 0; return n; }
static int slow(bool dma, u32 a, bool we) {               // half-rate clocks from strobe to the edge that takes the answer
	while (ph) tick(); CData &s = dma ? c.d_stb : c.o_stb; (dma ? c.d_adr : c.o_adr) = a; (dma ? c.d_we : c.o_we) = we; (dma ? c.d_sel : c.o_sel) = 15; s = 1; int n = 0;
	while (true) { bool k = dma ? c.d_ack : c.o_ack; tick(); tick(); n++; if (k) break; } s = 0; tick(); tick(); return n;
}
// n stores at a(i): clocks until all are accepted
static int stores(int n, std::function<u32(int)> a) { int i = 0, k = 0; while (i < n) { c.s_valid = 1; c.s_qa = a(i) >> 3; c.s_be = 255; bool r = c.s_ready; tick(); k++; i += r; } c.s_valid = 0; return k; }
int main() {
	c.rst = c.mrst = 1; for (int i = 0; i < 40; i++) tick(); c.mrst = 0; while (!c.ready) tick(); c.rst = 0; idle(9000);
	int f; load(0x1000); idle(); int n = load(0x1000, &f); printf("load hit: first quadword %d, second %d\n", f, n);
	idle(); n = load(0x2008, &f); printf("load miss, old line clean: %d, %d\n", f, n);
	idle(); stores(1, [](int) { return 0x3000; }); idle(); n = load(0x23000, &f); printf("load miss, old line changed: %d, %d\n", f, n);
	idle(); line(0x5000); idle(); printf("line hit: %d\n", line(0x5000)); idle(); printf("line miss: %d\n", line(0x6000));
	idle(); slow(false, 0x1000, false); idle(); printf("microcoded CPU, half-rate clocks: read hit %d", slow(false, 0x1000, false)); idle(); printf(", write hit %d", slow(false, 0x1000, true)); idle(); printf(", read miss %d\n", slow(false, 0x7000, false));
	idle(); printf("DMA, half-rate clocks: read hit %d", slow(true, 0x1000, false)); idle(); printf(", write hit %d\n", slow(true, 0x1000, true));
	for (int i = 0; i < 64; i++) { load(0x8000 + 16 * i); idle(20); } idle();
	printf("200 stores, all hits: %d clocks\n", stores(200, [](int i) { return 0x8000 + 8 * (i & 127); })); idle();
	printf("200 stores, the 20th misses: %d clocks\n", stores(200, [](int i) { return i == 20 ? 0x40000 : 0x8000 + 8 * (i & 127); })); idle();
	{ u32 h = c.n_hold; stores(1, [](int) { return 0x48000; }); idle(); printf("one store that misses: lookups stop for %u clocks in all\n", c.n_hold - h); }
	printf("200 stores, every 20th misses, each another line: %d clocks\n", stores(200, [](int i) { return i % 20 == 19 ? 0x50000 + 64 * i : 0x8000 + 8 * (i & 127); })); idle();
	printf("200 stores, one after the other to lines not there: %d clocks\n", stores(200, [](int i) { return 0x60000 + 8 * i; })); idle();
	printf("the same over changed lines: %d clocks\n", stores(200, [](int i) { return 0x80000 + 8 * i; })); idle();
}
