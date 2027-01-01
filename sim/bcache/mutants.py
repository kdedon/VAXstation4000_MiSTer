#!/usr/bin/env python3
"""Plants one bug at a time in a copy of rtl/; the bench must fail for each."""
import os, shutil, subprocess, sys, tempfile
B, C, A = 'ka49/board_ka49.v', 'ka49/ka49_bcache.v', 'ka49/ka49_aux.v'
M = {
    'none': (B, '', ''),
    'tag_mask': (B, "{3'd0, d[28:18], 1'b0,", "{3'd0, d[28:18], d[17],"),
    'tag_soft': (B, "cctl[8] ? d[16:11] : tc", "tc"),
    'tag_parity': (B, "32'h95E60400) ^ tp", "32'h95E60400)"),
    'tag_column': (B, "32'hE38A0600", "32'hE38A0400"),
    'hit_enable': (B, "cctl[0] && cctl[6]", "cctl[6]"),
    'hit_off': (B, "cctl[0] && cctl[6]", "cctl[0]"),
    'bytes': (B, "x_mem && !bc_chk ? be : 4'hF", "4'hF"),
    'check_soft': (B, "!cctl[8], bcdecc[25:22]", "1'b0, bcdecc[25:22]"),
    'answer_early': (B, "ax_ack && !bc_busy", "ax_ack"),
    'last_quad': (C, "a[4:3] - 2'd1", "a[4:3]"),
    'adr_parity': (C, "(ADR & {8{^qa}})", "8'd0"),
    'adr_low': (C, "^qa}", "^qa[17:5]}"),
    'odd': (C, "8'h88", "8'h80"),
    'column': (C, "64'h46164BBE1228E9AF", "64'h46164BBE1228E8AF"),
    'right_flag': (C, "s_rdat[8] ? 8'd0", "1'b0 ? 8'd0"),
    'syn_always': (C, "we || syn_on ? CHK", "1'b1 ? CHK"),
    'high_half': (C, "qa, n[5]}", "qa, 1'b0}"),
    'reset': (C, "s_sh <= 1'b0; st <= DATA; n <= 6'd0; end", "end"),
    'index': (C, "{5'h11, a};", "{5'h11, 1'b0, a[16:2]};"),
    'shift': (A, "{1'b0, rdat[31:1]}", "{rdat[30:0], 1'b0}"),
}
here = os.path.dirname(os.path.abspath(__file__))
top = os.path.dirname(os.path.dirname(here))
bad = 0
for m in sys.argv[1:] or M:
    f, old, new = M[m]
    with tempfile.TemporaryDirectory() as t:
        shutil.copytree(top + '/rtl', t + '/rtl')
        s = open(t + '/rtl/' + f).read()
        if old and s.count(old) != 1:
            sys.exit(f'{m}: found {s.count(old)} times')
        open(t + '/rtl/' + f, 'w').write(s.replace(old, new) if old else s)
        b = subprocess.run(['make', '-C', here, f'O={t}/o', f'K={t}/rtl', f'{t}/o/Vtb_bcache'], capture_output=True, text=True)
        if b.returncode:
            sys.exit(f'{m}: does not build\n{b.stdout[-500:]}')
        try:
            r = subprocess.run([t + '/o/Vtb_bcache', '+n=20000'], cwd=top, capture_output=True, text=True, timeout=170).stdout
        except subprocess.TimeoutExpired:
            r = 'timeout'
        ok = 'PASS bcache' in r
        print(f'{m:14}', 'passes' if ok else next((l for l in r.splitlines() if 'FAIL' in l), 'stopped without a result'), flush=True)
        bad += ok != (m == 'none') or not ok and 'FAIL' not in r
sys.exit(bad and f'{bad} not as expected')
