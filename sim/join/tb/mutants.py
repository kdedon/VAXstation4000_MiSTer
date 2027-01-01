#!/usr/bin/env python3
"""mutants.py DIR [NUMBER...]: planted bugs, one at a time, in copies of the
sources under DIR. Each must be found by random programs (rand.sh) or by one of
the directed tests (REFSIM: the reference simulator)."""
import os, shutil, subprocess, sys, tempfile
J = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); R = os.path.abspath(J + '/../..')
W = tempfile.mkdtemp(prefix='mut', dir=os.path.abspath(sys.argv[1])) + '/w'      # its own folder, removed at the end
m, v, c, f, x, g, d, l = 'join/mmu.v', 'join/vax_join.sv', 'join/cpu.v', 'fast/fe_fetch.sv', 'fast/fx_core.sv', 'join/code_pages.sv', 'fast/fx_load.sv', 'cache/l2_cache.sv'
B = [('nothing: must not be found', v, 'module vax_join', 'module vax_join'),
('data past the memory allowed', m, "no || (!xif && e[20:11] >= { 2'b00, mem_mb })", 'no'),
('M clear not looked at', m, 'end else if (wr && !q_m) begin', 'end else if (wr && !q_m && !xact) begin'),
('M not written', m, 'else if (wr && !bdat[26])', 'else if (wr && !bdat[26] && !xact)'),
('P0 length', m, "if ({ 1'b0, vpn } >= p0lr)", "if ({ 1'b0, vpn } >= p0lr && !xact)"),
('P1 length', m, "if ({ 1'b0, vpn } < p1lr)", "if ({ 1'b0, vpn } < p1lr && !xact)"),
('kernel mode for all', v, 'x_mode = j_psl[25:24]', "x_mode = 2'd0"),
('data translations not cleared', v, 'tb_clr <= ph && ipr_map;', "tb_clr <= 1'b0;"),
('lines kept over a mapping change', v, 'ph && (ipr_map || (j_rei', 'ph && ((j_rei'),
('page of lines kept', v, "if (ic_flush) pgv <= 1'b0;", ''),
('mapping change during a walk for a line', v, "if (ic_flush) iold <= 1'b1;", ''),
('bad line taken as good', v, 'im_bad || ist == I_BAD', 'im_bad'),
('page of lines, one bit not compared', v, 'pgn == c_va[27:5]', 'pgn[22:1] == c_va[27:6]'),
('lines kept over REI', v, '(j_rei || cpu_halted) && dirty', "1'b0"),
('flush does not count', f, "gn <= gn + 1'b1; hold", 'hold'),
('failure taken as good', v, 'xd && xf)', "1'b0)"),
('requests not seen by the pipeline', v, 'irl <= j_irl;', "irl <= 5'd0;"),
('halt not seen by the pipeline', v, 'irq <= j_halt || !en;', 'irq <= !en;'),
('IPL not handed over', c, 'psl_ipl <= JN_IPL_I;', ''),
('IPL not taken back', x, 'if (slow_done) ipl <= slow_ipl;', ''),
('MTPR to IPL with a request pending', x, 'irl > int_a[4:0]', "1'b0"),
('T ignored', c, 'JN_EN_I && !jn_keep && !psw[`PSL_T] && !step', 'JN_EN_I && !jn_keep && !step'),
('FPD ignored', c, 'jn_may && !intrq && !psl_fpd && !doing_intr', 'jn_may && !intrq && !doing_intr'),
('level read again', c, 'if (!doing_intr || state == `ENDINST)\n\t\t\tintlvl_q', 'if (1)\n\t\t\tintlvl_q'),
('pages not marked', g, 'wd <= mark;', "wd <= 1'b0;"),
('stores of the pipeline not looked up', g, 'la_v <= s_we || o_v;', 'la_v <= !s_we && o_v;'),
('stores of the others not looked up', g, 'la_v <= s_we || o_v;', 'la_v <= s_we;'),
('one of the others lost', g, 'o_v <= o_we || o_v && s_we;', 'o_v <= o_we;'),
('the bank in use cleared', g, '{!bk, cp}', '{bk, cp}'),
('bank changed before it is clean', g, "if (!clr) begin bk <= !bk; clr <= 1'b1; end", "begin bk <= !bk; clr <= 1'b1; end"),
('mode not looked at in a line', f, ' && mode <= tq[TW+G+1 +: 2]', ''),
('mode not looked at in the page', v, ' && j_psl[25:24] <= pgl', ''),
('wrong mode for a line', v, "pgl <= {xp[24] || xp[23:21] == 3'd4, xp[23]};", "pgl <= {xp[24] || xp[23:21] == 3'd4, 1'b1};"),
# on the cache and the SDRAM, by the tests of the memory's end and of 128 MB
('sys: 128 MB for mapped data', m, "e[20:11] >= { 2'b00, mem_mb }", "e[20:11] >= 10'd128"),
('sys: 128 MB for page tables', m, "adr[29:20] >= { 2'b00, mem_mb }", "adr[29:20] >= 10'd128"),
('sys: 128 MB for data not mapped', d, "va[28:20]} >= mem_mb", "va[28:20]} >= 10'd128"),
('sys: code pages by 32 MB', g, 's_we ? s_qa[RX-4:UG-3]', "s_we ? {2'b00, s_qa[21:UG-3]}"),
# of a line on its way from the memory, by t133; of a page table entry changed, by t132
('sys: stores do not wait for the other quadword', x, 'if (f_we) part <= dm_done && f_qa[0] == dm_pa[3];', "if (f_we) part <= 1'b0;"),
('sys: nor for the look-up behind it', x, "|| fwq != 2'd0 ||", '||'),
('sys: neither, only the fixed wait', x, "part || fwq != 2'd0 || wq_full", 'wq_full'),
('sys: PTE<M> set before older stores', x, 'idle && (!md4 || mdone || ldr)', '!e_v && !w_v && (!md4 || mdone || ldr)'),
# in the cache, by DMA on the cache and the SDRAM
('dma: nothing, must not be found', l, 'module l2_cache', 'module l2_cache'),
('dma: a write that misses is lost', l, 'h_op == O_WR && h_look && h_hit;', 'h_op == O_WR && h_look && h_hit && !(h_src == DMA && own_v && own == DMA);'),
('dma: a write is lost when a line is fetched', l, 'p_dn <= {t_iso, t_isd} & {2{(hit || t_bad) && !start}};', 'p_dn <= {t_iso, t_isd} & {2{hit || t_bad}};'),
('dma: a line it wrote is not written back', l, 'w_dw <= init || h_st || h_sw || h_f;', 'w_dw <= init || h_st || h_f;'),
('dma: a dirty line is filled over', l, 'if (h_vi && h_n) m_wgo <= vd;', "if (h_vi && h_n) m_wgo <= vd && h_src != DMA;"),
# processor registers read by the pipeline, by tb/iprread.s
('nvax: nothing, must not be found', v, 'module vax_join', 'module vax_join'),
('nvax: ICR taken in the wrong half', v, 'if (ph) icr <= c_icr;', 'if (!ph) icr <= c_icr;'),
('nvax: a stack pointer read before its step', x, "r1.rn == 4'd14) r2.punt <= 1'b1;", "r1.rn == 4'd14) r2.punt <= r1.punt;"),
('nvax: the pointer in use from the copies', x, "wire        msp = ", "wire        msp = 1'b0 && "),
]
D = 'tests/mmu/t104*.s tests/mmu/t86_dev*.s tests/mmu/t89*.s tests/mmu/t32*.s tests/mmu/t17*.s tests/mmu/t105*.s tests/mmu/t106*.s tests/mmu/t107*.s tests/mmu/t108*.s ' + J + '/tb/[bfir]*[!s].s'
bad = 0
for i in [int(a) for a in sys.argv[2:]] or range(len(B)):
    n, p, a, b = B[i]; shutil.rmtree(W, ignore_errors=True)
    shutil.copytree(R + '/rtl/cpu', W)
    s = open(W + '/' + p).read(); assert s.count(a) == 1, (n, s.count(a)); open(W + '/' + p, 'w').write(s.replace(a, b))
    if n.startswith('sys'):
        subprocess.run(['make', '-C', J, 'C=' + W, 'O=' + W + '/obj', 'sys'], capture_output=True)
        e = dict(os.environ, RTLBIN=W + '/obj_sys/Vtb_join', JOIN='fast')
        o = ''.join(subprocess.run('python3 tests/mmu/run.py ' + t, shell=True, cwd=R, env=dict(e, GAP=q), capture_output=True, text=True).stdout.replace('.s ', '.s:gap%s ' % q)
                    for q, t in (('0', 'tests/mmu/t109*.s tests/mmu/t110*.s tests/mmu/t13[234]*.s'), ('9', 'tests/mmu/t133*.s')))
        hit = ', '.join(l.split()[0] for l in o.split('\n') if ' FAIL ' in l and l[:1] == 't')
        bad += not hit; print('%2d %-42s %s' % (i, n, hit or 'NOT FOUND'), flush=True); continue
    if n.startswith('nvax'):
        subprocess.run(['make', '-C', J, 'C=' + W, 'O=' + W + '/obj', 'NVAX=1', 'sys'], capture_output=True)
        e = dict(os.environ, RTLBIN=W + '/obj_sys/Vtb_join', JOIN='fast', CPU='nvax')
        o = subprocess.run(['python3', 'tests/mmu/run.py', J + '/tb/iprread.s'], cwd=R, env=e, capture_output=True, text=True).stdout
        hit = 'iprread.s' if ' FAIL ' in o else 'no result' if ' PASS ' not in o else None
        bad += (hit is None) != ('nothing' in n); print('%2d %-42s %s' % (i, n, hit or 'NOT FOUND'), flush=True); continue
    if n.startswith('dma'):
        o = subprocess.run(['make', '-C', J, 'C=' + W, 'O=' + W + '/obj', 'dma'], capture_output=True, text=True).stdout
        hit = ' '.join(l for l in o.split('\n') if l.startswith('FAIL')) or None if 'PASS dma' in o or 'FAIL dma' in o else 'no result'
        bad += (hit is None) != ('nothing' in n); print('%2d %-42s %s' % (i, n, hit or 'NOT FOUND'), flush=True); continue
    subprocess.run(['make', '-C', J, 'C=' + W, 'O=' + W + '/obj'], capture_output=True)
    subprocess.run(['python3', R + '/tools/vasm.py', J + '/tb/dma.s', '-o', W + '/dma.bin'], capture_output=True)
    e = dict(os.environ, MEMS='32', B=W + '/obj/Vtb_join', RTLBIN=W + '/obj/Vtb_join', JOIN='fast'); hit = None
    o = subprocess.run('python3 tests/mmu/run.py ' + D, shell=True, cwd=R, env=e, capture_output=True, text=True).stdout
    if ', 0 failed' not in o: hit = ' '.join(l.split()[0] for l in o.split('\n') if ' FAIL ' in l) or 'no result'
    for start in ('1000', '1800'):                      # with a device: tb/dma.s
        if hit: break
        o = subprocess.run([W + '/obj/Vtb_join', W + '/dma.bin', '1000', start, '1000000'], cwd=W + '/obj/run', env=dict(e, BOX='1'), capture_output=True, text=True).stdout
        if 'R8 00000000\nR9 0000012C' not in o or 'FAIL' in o: hit = 'dma.s'
    subprocess.run(['python3', R + '/tools/vasm.py', J + '/tb/halt.s', '-o', W + '/halt.bin'], capture_output=True)
    if not hit:
        o = subprocess.run([W + '/obj/Vtb_join', '-l', W + '/halt.bin', '1000', '1000', '300'], cwd=W + '/obj/run', env=dict(e, HALT='1'), capture_output=True, text=True).stdout
        if not o.startswith('PASS') and '\nPASS' not in o: hit = 'halt.s'
    for lo in range(301, 341, 8):
        if hit: break
        o = subprocess.run(['sh', J + '/rand.sh', str(lo), str(lo + 7)], env=dict(e, SHOW='1', MAPS='4'), capture_output=True, text=True).stdout
        if 'FAIL:' in o: hit = [l for l in o.split('\n') if 'FAIL:' in l][0]
    bad += not hit; print('%2d %-42s %s' % (i, n, hit or 'NOT FOUND'), flush=True)
shutil.rmtree(os.path.dirname(W), ignore_errors=True); sys.exit(bad != 0)
