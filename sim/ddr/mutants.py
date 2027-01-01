# mutants.py DIR   each planted bug must fail the bench
import os, re, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)); top = os.path.join(here, '../..')
d = os.path.abspath(sys.argv[1]); only = sys.argv[2:]
G = 'rtl/mister/ddr_guard.sv'
M = [
 ('no-hold',   'assign u_busy       = ddr_busy || r || !run;', 'assign u_busy       = ddr_busy || !run;', 0),
 ('late',      'rs   <= {rs[0], reset_in};', 'rs <= {rs[0], rq[2]}; rq <= {rq[1:0], reset_in};', 0),
 ('withdraw',  'kr <= ddr_rd && ddr_busy;', "kr <= 1'b0;", 0),
 ('withdraw-w', 'kw <= ddr_we && !(took && (one || last));', "kw <= 1'b0;", 0),
 ('no-again',  'st <= rw ? AGAIN : RUN;', "st <= RUN; rw <= 1'b0;", 1),
 ('from-start','if (rw && !one) a <= a_n;', '', 1),
 ('no-fill',   'if (&t[7:0]) begin', "if (1'b1) begin", 0),
 ('no-quiet',  'if (&t && !r) begin', 'if (!r) begin', 0),
 ('no-single', 'kr <= rw; one <= wm;', "kr <= rw; one <= 1'b0;", 0),
 ('burst-off', 'if (!rw && !one) a <= a_n;', '', 0),
 ('real-pad',  "assign ddr_be       = run && !r ? u_be : 8'd0;", 'assign ddr_be       = u_be;', 0),
]
S = ['sys/f2sdram_safe_terminator.sv'] + ['rtl/' + x for x in ('vxt/vxt_ddr_arb.v ka49/gfx/gfx_scan.v ka49/gfx/gfx_mem.v ka49/gfx/vxt_vid_sync.v '
    'ka49/net/vxt_netring.v mister/serial/mstr_serial_ring.sv ka49/ka49_load.v').split()]
src = open(os.path.join(top, G)).read(); missed = 0
for n, a, b, lost in M:
    if only and n not in only: continue
    assert src.count(a) == 1, n
    o = os.path.join(d, n); os.makedirs(o, exist_ok=True)
    t = src.replace(a, b)
    if n == 'late': t = t.replace('reg   [1:0] rs;', "reg   [1:0] rs; reg [2:0] rq = 3'b111;")
    open(o + '/ddr_guard.sv', 'w').write(t)
    subprocess.run(['verilator', '--binary', '--timing', '-j', '2', '--timescale', '1ns/1ps', '-O3', '-Wno-fatal', '-Wno-lint', '-Wno-style', '-Wno-PROCASSWIRE',
        '-Wno-BLKANDNBLK', '--top-module', 'tb_reset', '-DGUARD', '-Mdir', o] + [os.path.join(top, x) for x in S] + [o + '/ddr_guard.sv', os.path.join(here, 'tb_reset.sv')],
        check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    hit = ''
    for s in range(1, 9):
        r = subprocess.run([o + '/Vtb_reset', f'+seed={s}', f'+lost={lost}', '+n=60'], capture_output=True, text=True).stdout
        if 'PASS reset' not in r: hit = f'seed {s}: ' + (re.findall('FAIL.*', r) or ['?'])[0]; break
    print(f'{n:11}', hit or 'NOT caught', flush=True); missed += not hit
sys.exit(missed != 0)
