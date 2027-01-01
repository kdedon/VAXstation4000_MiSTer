#!/usr/bin/env python3
"""mutants.py DIR [n ...]: planted bugs, one at a time; the bench must fail
with each. All are built into one program in DIR, +mut=n picks one. SLOT: a
command to start the build and each run with."""
import os, subprocess, sys
M = [  # tests, file, right, wrong
    ('raster', 'gfx_scan.v', "ahead != 4'd6", "ahead == 4'd0 && !p_s"),
    ('raster', 'gfx_scan.v', "if (ft_s != ft_q)", "if (1'b0)"),
    ('raster', 'gfx_scan.v', "{vq, vc[1:0], 5'd0}", "{vc[3:0], 5'd0}"),
    ('raster', 'gfx_scan.v', "if (pre_s && !pre_q || start) rs", "if (start) rs"),
    ('lego', 'gfx_scan.v', "{dout[56], dout[48], dout[40], dout[32], dout[24], dout[16], dout[8], dout[0]}",
     "{dout[56], dout[48], dout[40], dout[32], dout[24], dout[16], dout[0], dout[8]}"),
    ('lego', 'gfx_scan.v', "{b[6:0], prev} >> sh", "{7'd0, prev}"),
    ('lego', 'gfx_scan.v', "assign room = used < 5'd15", "assign room = 1'b1"),
    ('mask', 'ka49_gfx.v', ".vs(p_late)", ".vs(p_de)"),
    ('lego', 'gfx_scan.v', "odd && lg_left != 11'd0", "odd"),
    ('decode', 'ka49_gfx.v', "c_win && we || c_scn", "c_win || c_scn"),
    ('decode', 'ka49_gfx.v', "a[19:10] == 10'd0", "a[19:12] == 8'd0"),
    ('rom', 'ka49_gfx.v', "rom_q <= rom_adr[0]", "rom_q <= !rom_adr[0]"),
    ('rom', 'ka49_gfx.v', "!(direct && hz72)", "!hz72"),
    ('reset', 'gfx_mem.v', "(wmid || st == READ)", "1'b0"),
    ('reset', 'ka49_gfx.v', "rom_stb && ro_ok", "rom_stb"),
    ('irq', 'ka49_gfx.v', ".vbs(vbs), .speed(SPEED)", ".vbs(vbf), .speed(SPEED)"),
    ('raster', 'gfx_scan.v', "dir ? 11'd1695", "dir ? 11'd1694"),
    ('fb', 'ka49_gfx.v', "{3'b000, a[21:2]}", "{4'b0000, a[20:2]}"),
    ('load', 'gfx_mem.v', "!v_hold", "1'b1"),
    ('fb', 'gfx_mem.v', "e_busy = !(ok && g == E", "e_busy = !(act && g == E"),
    ('level', 'vxt_spx_engine.v', "lev_q & ~lev_qq", "lev_q"),
]
here = os.path.dirname(os.path.abspath(__file__)); os.chdir(here)
d = os.path.abspath(sys.argv[1]); pick = [int(x) for x in sys.argv[2:]] or range(1, len(M) + 1)
slot = os.environ.get('SLOT', '').split(); src = '../../rtl/ka49/gfx'; os.makedirs(d + '/rtl', exist_ok=True)
text = {f: open(src + '/' + f).read() for f in os.listdir(src) if f.endswith('.v')}
for n, (_, f, a, b) in enumerate(M, 1):
    assert text[f].count(a) == 1, (n, a, text[f].count(a))
    x, y = a, b                 # to choose between two expressions
    for h in ('assign room = ', 'if (', 'rom_q <= ', 'dir ? ', '.vs(', '.vbs(', 'e_busy = '):
        if a.startswith(h): x, y = a[len(h):], b[len(h):]; head = h; break
    else: head = ''
    for t in (') rs', '), .speed(SPEED)', ' && g == E', ' || c_scn'):
        if x.endswith(t): x, y = x[:-len(t)], y[:-len(t)]; tail = t; break
    else: tail = ''
    if head in ('if (', '.vs(') and not tail: x, y, tail = x[:-1], y[:-1], ')'
    if head == 'e_busy = ': x, y, head = x[2:], y[2:], head + '!('
    text[f] = text[f].replace(a, "%s(gfx_top.mut == %d ? (%s) : (%s))%s" % (head, n, y, x, tail))
for f, s in text.items(): open(d + '/rtl/' + f, 'w').write(s)
if subprocess.run(['make', '-s', 'T=', 'R=' + d + '/rtl', 'O=' + d + '/obj', 'MUT=1', 'SLOT=' + ' '.join(slot)]).returncode: sys.exit('no build')
left = 0
for n in pick:
    r = subprocess.run(slot + [d + '/obj/tb_gfx', '+mut=%d' % n, M[n - 1][0]], capture_output=True, text=True)
    hit = [l for l in r.stdout.splitlines() if l.startswith('BAD')]
    print('%2d %-6s %-9s %s' % (n, M[n - 1][0], 'found' if hit else 'NOT FOUND' if 'PASS' in r.stdout else 'no result', M[n - 1][3] + ('   ' + hit[0][:90] if hit else '')), flush=True)
    left += not hit
sys.exit(left != 0)
