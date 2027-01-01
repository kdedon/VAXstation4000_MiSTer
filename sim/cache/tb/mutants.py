#!/usr/bin/env python3
"""mutants.py DIR [n ...]: plant one bug at a time in a copy of the cache and the
controller; the random bench must fail each. Prints the first seed that does."""
import os, shlex, shutil, subprocess, sys
here = os.path.realpath(os.path.dirname(os.path.abspath(__file__)) + '/..'); rtl = os.path.realpath(here + '/../../rtl/cpu/cache')
w = os.path.abspath(sys.argv[1]); pick = sys.argv[2:]; slot = os.environ.get('SLOT', '').split()
C, P, S = 'l2_cache.sv', 'l2_slow.sv', 'sdram_line.sv'
B = [
 ('hits pass a read in the pipe with writes before it', C, "!(h_v && h_wr);", "1'b1;"),
 ('read does not wait for older stores', C, "!a_two && lp == tp &&", "!a_two &&"),
 ('ring not gone through again after a fill', C, "if (again) lp <= hp; else if (look)", "if (again && fl) lp <= hp; else if (look)"),
 ('again before a store\'s slot is free', C, "(came || empty) && !pop", "(came || empty)"),
 ('ports not tried again after a fill', C, "iss <= again ? 4'd0", "iss <= again && fl ? 4'd0"),
 ('pipe not emptied before a flush', C, "M_DRAIN: if (empty) ms", "M_DRAIN: ms"),
 ('changed line not written back', C, "if (h_vi && h_n) m_wgo <= vd;", "if (h_vi && h_n) m_wgo <= vd && wa[2:0] != 3'd5;"),
 ('store does not mark the line', C, "w_dd <= !init && !h_f;", "w_dd <= !init && !h_f && !h_st;"),
 ('DMA write does not mark the line', C, "w_dd <= !init && !h_f;", "w_dd <= !init && !h_f && !(h_sw && !h_src[0]);"),
 ('old line stays valid while its set is emptied, tag not written', C, "w_tw <= init || h_vi && h_1 || h_f && h_n;", "w_tw <= init || h_f && h_n && h_ix[LB+2:LB] != 3'd1 || h_vi && h_1;"),
 ('no clear after a DMA write', C, "f_clr <= t_isw && hit", "f_clr <= t_isw && !t_isd && hit"),
 ('no clear after the microcoded CPU\'s write', C, "f_clr <= t_isw && hit", "f_clr <= t_isw && !t_iso && hit"),
 ('a done store is done again', C, "a_nop <= s0_v && dn[s0_slot];", "a_nop <= 1'b0;"),
 ('ring overfilled', C, "cnt < 5'd14", "cnt < 5'd16"),
 ('store bytes ignored', C, "h_op == O_ST ? rd_q[71:64]", "h_op == O_ST ? 8'hff"),
 ('tag one bit short', C, "tq == {1'b1, t_tag}", "tq[TB] && tq[TB-2:0] == t_tag[TB-2:0]"),
 ('write to the ROM taken', C, "!(rom && !a_wr)", "!rom"),
 ('lock does not hold DMA', C, "{!locked, !locked, 1'b1, !locked}", "{!locked, !locked, 1'b1, 1'b1}"),
 ('what is behind a miss is not dropped: at A', C, "(s0_v || mi || a_two || go) && !start;", "(s0_v || mi || a_two || go);"),
 ('the same, at T', C, "t_v <= a_v && !start;", "t_v <= a_v;"),
 ('the same, stores', C, "h_look <= t_v && !start &&", "h_look <= t_v && (!start || t_op == O_ST) &&"),
 ('the same, the other CPU\'s answer', C, "{2{(hit || t_bad) && !start}}", "{2{hit || t_bad}}"),
 ('quadwords of a fill in the wrong order', C, "fc[0] : crit[0] ^ fc[0]", "crit[0] ^ fc[0] : crit[0] ^ fc[0]"),
 ('the other half of a line handed on too', C, "wire        fh = LB == 1 || !fc[LB-1];", "wire        fh = 1'b1;"),
 ('load gets its line past waiting stores', C, "h_src == DM && hp == tp", "h_src == DM"),
 ('instruction line past waiting stores', C, "h_src == IM && hp == tp", "h_src == IM"),
 ('ROM line filled under the address of its copy', C, "mrom ? 10'h200 : fqa[26:17]", "fqa[26:17]"),
 ('load ends before its data', C, "fv && bdm && fh && !fc[0];", "ms == M_V && bdm && (&vc);"),
 ('line valid from the first quadword', C, "h_n <= fv ? &fc : t_n;", "h_n <= fv ? fc == 0 : t_n;"),
 ('new miss while the old line\'s buffer is full', C, "wire        m_idle = w_free && !m_wgo;", "wire        m_idle = 1'b1;"),
 ('owner of a miss not kept', C, "&& (!own_v || mine || locked);", ";"),
 ('waiting misses not tried again', C, "end else if (want && m_idle", "end else if (1'b0 && m_idle"),
 ('flush leaves stores', C, "fl_go && m_idle && hp == tp)", "fl_go && m_idle)"),
 ('I/O does not wait for stores', P, "!io_ack && quiet)", "!io_ack)"),
 ('tRCD short', S, "wt <= act || pre ? {!quick, 1'b1}", "wt <= act || pre ? {!quick && !act, 1'b1}"),
 ('tRP short', S, "wt <= act || pre ? {!quick, 1'b1}", "wt <= act || pre ? {!quick && !pre, 1'b1}"),
 ('tRAS short', S, "tras <= act ? 4'hf", "tras <= act ? 4'h7"),
 ('tWR short', S, "wr ? 8'hff : np >> 1", "wr ? 8'h7f : np >> 1"),
 ('tRFC short', S, "if (sq == 5'd12) begin", "if (sq == 5'd11) begin"),
 ('row closed in the middle of a read', S, "rd ? 8'h7f", "rd ? 8'h3f"),
 ('row closed with a write in another bank not over', S, "(np[0] && cb == b)", "(np[0] && cb == b && !rv)"),
 ('reads too close', S, "nr <= rd || wr ? 7'h7f", "nr <= rd || wr ? 7'h3f"),
 ('write too close behind a read', S, "13'h0fff) : wr", "13'h01ff) : wr"),
 ('row opened during a burst: A11 and A12 mask the data', S, "&& !opn && !nr[0];", "&& !opn;"),
 ('row of the other chip taken', S, "row[r_bn] == {r_an[26], r_an[24:12]}", "row[r_bn][12:0] == r_an[24:12]"),
 ('column bit 9 lost', S, "{a[25], a[9:5]", "{1'b0, a[9:5]"),
 ('refresh too seldom', S, "10'(MHZ * 5) && sq == 5'd0; must <= rc >= 10'(MHZ * 7)", "10'(MHZ * 9) && sq == 5'd0; must <= rc >= 10'(MHZ * 9)"),
 ('rows thought open after a refresh', S, "if (pall) open <= 4'd0;", ""),
 ('second chip not refreshed', S, "sq == 5'd5 || sq == 5'd14)", "sq == 5'd5 || sq == 5'd6 || sq == 5'd14)"),
 ('data taken a clock early', S, "lt[0] ? r0[7:1] : r0[6:0];", "lt[0] ? r0[7:1] : {r0[5:0], 1'b0};"),
 ('late changes during a read', S, "if (!rbusy) lt <= late;", "lt <= late;"),
 ('write starts before its data are there', S, "wrdy <= wp && !shift && !wl[4] && !clr;", "wrdy <= wp && !clr;"),
 ('second quadword of a write too late', S, "(wr || wl[3]) w_q", "(wl[1] || wl[3]) w_q"),
 ('buffer free too early', S, "if (wl[2] && !wp) w_free", "if (wl[2]) w_free"),
 ('halves of a written line swapped', S, "r_q[LB-1] ^ r2 : w2;", "r_q[LB-1] ^ r2 : !w2;"),
 ('bank of the old line not exclusive-ored', S, "w_bn = w_a[11:10] ^ w_a[18:17]", "w_bn = w_a[11:10]"),
]
X = {'late changes during a read': 'move', 'column bit 9 lost': 'm64', 'row of the other chip taken': 'm128', 'second chip not refreshed': 'm128', 'tRAS short': 'often', 'tRFC short': 'often'}
def ram(a, b): return ['-GRAMMB=%d' % a, '-GROMMB=%d' % b, '-CFLAGS', '-DRAMMB=%d -DROMMB=%d' % (a, b)]
O = {'11_2': ['-GSB=11', '-GLB=2'], 'm64': ['-GSB=11', '-GLB=2', '-GAB=23', '-GCOLS=10'] + ram(60, 63),
     'm128': ['-GSB=11', '-GLB=2', '-GAB=24', '-GCOLS=10', '-GCHIPS=2'] + ram(120, 127)}
O['move'] = ['-GSB=5', '-GLB=2', '-GMOVE=1']
O['often'] = O['m128'] + ['-GMHZ=20']
# not seen because something else covers them
SAME = {'again before a store\'s slot is free': 'the slot is marked done and passes as nothing',
     'line valid from the first quadword': 'nothing looks at a tag before the fill is over',
     'owner of a miss not kept': 'only keeps two ports from taking turns for ever',
     'tRAS short': 'a refresh has a clock of its own before it closes the rows; else a burst comes first',
     'write too close behind a read': 'wrdy waits for the read\'s data'}
todo = [(k, x) for k, x in enumerate(B) if not pick or str(k) in pick]
miss = []
for g in range(0, len(todo), 4):                          # four in one job
    sh = ''
    for k, (name, f, a, b) in todo[g:g + 4]:
        d = '%s/mut%d' % (w, k); shutil.rmtree(d, ignore_errors=True); os.makedirs(d)
        for x in (C, P, S, 'mcp.sv'): shutil.copy(rtl + '/' + x, d)
        s = open(d + '/' + f).read(); assert s.count(a) == 1, (name, s.count(a)); open(d + '/' + f, 'w').write(s.replace(a, b))
        v = ['verilator', '--cc', '--exe', '--build', '-j', '1', '-O3', '--x-assign', 'unique', '--x-initial', 'unique', '-DCHECK', '-Wno-fatal', '-Wno-WIDTH', '-Wno-TIMESCALEMOD', *O[X.get(name, '11_2')],
            '-Mdir', d + '/o', '--top-module', 'l2_tb', here + '/tb/l2_tb.sv', *[d + '/' + x for x in (C, P, S, 'mcp.sv')], os.path.realpath(here + '/../models/sdram_chip.sv'), os.path.abspath(here + '/tb/tb_cache.cpp')]
        sh += '(cd %s; %s > log 2>&1 || { echo broken > res; exit; }; for s in $(seq 25); do o/Vl2_tb $s 100000 +verilator+rand+reset+2 +verilator+seed+$s > out 2>&1; r=$?; if [ $r != 0 ] || grep -q "chip,\\|collision" out; then { echo "seed $s:"; head -1 out; } | tr "\\n" " " > res; exit; fi; done; echo "NOT CAUGHT" > res); ' % (d, shlex.join(v))
    subprocess.run(slot + ['sh', '-c', sh])
    for k, (name, *_) in todo[g:g + 4]:
        d = '%s/mut%d' % (w, k); r = open(d + '/res').read().strip() if os.path.exists(d + '/res') else 'NOT CAUGHT, out of time'
        print('%2d %-60s %s' % (k, name, r[:80] + (': ' + SAME[name] if name in SAME else '')), flush=True)
        if r[:4] != 'seed' and name not in SAME: miss.append(k)
        shutil.rmtree(d)
print('not caught:', miss)
