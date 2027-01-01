#!/usr/bin/env python3
"""core_patch.py DIR: in a copy of the pipeline, give fx_core the clear input
and turn its lockstep bench into one that runs on the cache (core_top)."""
import sys
d = sys.argv[1] + '/'
def sub(f, *rs):
    s = open(d + f).read()
    for a, b in rs:
        assert s.count(a) == 1, (f, a, s.count(a)); s = s.replace(a, b)
    open(d + f, 'w').write(s)
sub('tb/tb_core.cpp',
    ('#include "Vfx_core.h"', '#include "Vcore_top.h"\n#include "Vcore_top__Dpi.h"\n#include "svdpi.h"'),
    ('Vfx_core t; t.clk = 0; t.rst = 1; t.eval(); auto tick = [&] { t.clk = 1; t.eval(); t.clk = 0; t.eval(); clk++; };',
     '''static Vcore_top t; int ph = 0; t.clk = 0; t.rst = t.mrst = 1; t.eval(); svSetScope(svGetScopeFromName("TOP.core_top"));
	auto tick = [&] { t.clk = 1; t.eval(); ph ^= 1; t.ph = ph; t.clk = 0; t.eval(); clk++; };
	for (auto &q : mm.m) for (int i = 0; i < 4; i++) poke(q.first * 4 + i, q.second >> 16 * i & 0xFFFF);
	for (int i = 0; i < 20; i++) tick(); t.mrst = 0; while (!t.ready) tick(); clk = 0;'''),
    ('t.im_ack = t.dm_done = t.dm_fail = t.tb_we = t.f_we = t.h_we', 't.h_we'), (' = t.tb_clr = t.f_clr = 0;', ' = t.tb_clr = 0;'),
    (' t.s_ready = lat >= 0 ? lat < 20 || clk % 24 == 0 : slowst ? rnd() % 40 == 0 : rnd() % 3 != 0;', ''),
    ('		if (t.im_req) { if (il--', '		if (0) { if (il--'),
    ('t.im_ack = 1; t.im_lim = 3; t.im_bad = !prog && hsh(t.im_va) % 97 == 0;', ''),
    ('v << 8 | cb((t.im_va << 4) + 4 * i + j); t.im_d[i] = v;', 'v;'),
    ('		if (t.tm_req || t.dm_req) {\n', '		if (0) {\n'),
    ("t.dm_done = 1; t.dm_fail = !ok; if (ok) { t.tb_we = 1; t.tb_vpn = t.dm_va >> 9; t.tb_pte = (u32)p.m << 25 | p.pr << 21 | p.pfn; }", ''),
    # the other CPU's stores go through its port
    ('		else if (!evq.empty() && (lat >= 0 || rnd() % 4)) {\n', '''		static int hi = 0;
		if (!evq.empty() && !ph) {
			u32 qa = evq.front().qa; t.o_we = 1; t.o_sel = 15; t.o_adr = qa * 8 + 4 * hi; t.o_dat = dm.q(qa) >> 32 * hi;
			if (t.o_stb && t.o_ack) { t.o_stb = 0; if (hi ^= 1); else evq.pop_front(); } else if (!t.o_stb && !t.o_ack) t.o_stb = 1;
		}
		if (0) {\n'''),
    ('t.f_we = 1; t.f_qa = e.qa; t.f_d = e.d;', ''),
    ('t.dm_done = 1; t.dm_fail = e.k == 2; if', 'if'),
    ('t.f_clr = 1; t.f_qa = e.qa; for', 'for'),
    ('printf(", %.2f clocks each outside hand-overs', 'printf("\\n  %ld clocks outside hand-overs; %u line misses, %u written back; %u data fills %.1f clocks each, %u instruction lines %.1f; store queue full %u clocks", clk - slowclk, t.n_miss, t.n_wb, t.n_dm, (double)t.n_dmc / (t.n_dm + !t.n_dm), t.n_im, (double)t.n_imc / (t.n_im + !t.n_im), t.n_full); printf(", %.2f clocks each outside hand-overs'),
    ('for (int i = 0; i < 4; i++) tick(); t.rst = 0;', '''for (int i = 0; i < 4; i++) tick(); t.rst = 0; { long w = clk; while (clk < w + 8200) tick();
		// WARM: the program is in the second-level cache already
		if (getenv("WARM")) for (auto &q : mm.m) { while (ph || t.o_ack) tick(); t.o_stb = 1; t.o_we = 0; t.o_adr = q.first * 8; while (!t.o_ack || ph) tick(); t.o_stb = 0; tick(); }
		clk = 0; }'''))
