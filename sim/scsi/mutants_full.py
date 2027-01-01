#!/usr/bin/env python3
"""mutants_full.py DIR [NUMBER...]: plant one bug at a time in a copy; the bench
of the whole way (make full) must fail each, and by itself: a hang does not count."""
import os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor, as_completed
here = os.path.dirname(os.path.abspath(__file__)) + '/../..'; w = os.path.abspath(sys.argv[1]); pick = sys.argv[2:]
P = 'rtl/ka49/scsi'
T, D, F = [P + '/' + x for x in ('ka49_scsi.sv', 'scsi_dma.sv', 'scsi.s')]
K, L = 'rtl/ka49/ka49_dma.v', 'rtl/cpu/cache/l2_cache.sv'
M, H = 'rtl/ka49/kmin/kmin_scsi_ddr.sv', 'rtl/mister/hps_bytes.sv'
B = [
 ('none: must pass', K, '', ''),
 ('arbiter: data of the master before', K, "m_dat[32*nx +: 32]", "m_dat[32*g +: 32]"),
 ('arbiter: byte enables of the master before', K, "m_sel[4*nx +: 4]", "m_sel[4*g +: 4]"),
 ('odd bytes written as longwords', D, "bwe ? wb : 4'hF", "4'hF"),
 ('page of the longword before', D, "if (st == IDLE || st == GAP) mq", "if (st == GAP) mq"),
 ('first level not told of DMA', L, "f_clr <= t_isw && hit", "f_clr <= t_isw && t_src != DMA && hit"),
 ('a line written by DMA is not dirty', L, "w_dw <= init || h_st || h_sw || h_f", "w_dw <= init || h_st || h_sw && h_src[0] || h_f"),
 ('DMA write not tried again after a miss', L, "p_dn <= {t_iso, t_isd} & {2{(hit || t_bad) && !start}}", "p_dn <= {t_iso, t_isd} & {{(hit || t_bad) && !start}, {(hit || t_bad || t_isw && ms == M_IDLE) && !start}}"),
 ('interrupt before the bytes are in memory', F, "fi1:	jidle fi2", "fi1:	jmp fi2"),
 ('status before the image has the last blocks', F, "do8:	call serve", "do8:	jmp tostat\n	call serve"),
 ('a block sent before it is all there', F, "	ld FB			; its half is coming in\n	cmp in:iBLKS", "	ld FB\n	cmp in:iBLKS\n	jz mu\n	jmp mv\nmu:	ld #1\n	ret\nmv:"),
 ('new command not waiting for an old request', F, "decode:	jnsd de0", "decode:	jmp de0"),
 ('carry into the block number\'s top byte lost', F, "	out LBA2\n	adc #0\n	st LB+2\n	call isnew", "	out LBA2\n	st LB+2\n	call isnew"),
 ('6-byte commands: block number of 20 bits', F, "rw6:	ld CDB+1\n	and #$1F", "rw6:	ld CDB+1\n	and #$0F"),
 ('read-only image written', F, "rw5:	ld FLG,x\n	and #$40\n	jnz wprot", "rw5:	ld FLG,x\n	and #$40"),
 ('request for the old image goes to the new one', T, "wire        gone = s_old || img_mounted[sid];", "wire        gone = 1'b0;"),
 ('guard: a disk not used is held', T, "img_mounted[3:0] & used", "img_mounted[3:0]"),
 ('guard: held with the guard off', T, "		if (guard) held", "		held"),
 ('guard: a used disk is not held', T, "s_new && !acc[2]", "s_new && acc[2]"),
 ('guard: a reset does not let go', T, "begin used <= 4'd0; held <= 4'd0; end", "used <= 4'd0;"),
 ('new image: not looked for in a command', F, "	call isnew		; mnew in the hardware covers the clocks from here to SD\n	jnz newimg\n", ""),
 ('new image: not looked for at the end', F, "rwend:	call isnew		; was it all the same image?\n	jnz newimg\n", "rwend:\n"),
 ('new disk: no unit attention', F, "de2:	call isnew\n	jz de3\n", "de2:	ld TYP,x\n	jz de3\n	call isnew\n	jz de3\n"),
 ('DDR3: any reply is good', M, "eq <= w[55:0] == rq[55:0];", "eq <= w[55:0] == rq[55:0] || !own;"),
 ('DDR3: a write without its data says it has them', M, "filled <= fill;", "filled <= wr;"),
 ('DDR3: the byte after', T, "kb_a <= kx_a;", "kb_a <= kx_a + 12'd1;"),
 ('DDR3: a block counted before it is there', T, "{1'b0, kb_a[11:9]}", "{1'b0, kb_a[11:9]} + 4'd1"),
 ('DDR3: the other half of the buffer', T, "{s_half, kon ? kb_a", "{s_half ^ kon, kon ? kb_a"),
 ('DDR3: over at the ack', T, "wire        s_busy = rs != R_IDLE ||", "wire        s_busy = rs == R_PRE || rs == R_REQ ||"),
 ('DDR3: a request made again goes to the new image', T, "wire        gone = s_old || img_mounted[sid];", "wire        gone = (rs == R_PRE || rs == R_REQ) && img_mounted[sid];"),
 ('DDR3: a reset of the machine ends a burst', T, "ddr (.clk(clk), .rst_n(!rst_pwr)", "ddr (.clk(clk), .rst_n(!rst)"),
 ('Main gone: some of the words are enough', T, "== cnt[4:0] + 5'd1;", "== cnt[4:0] + 5'd1 || some;"),
 ('Main gone: no words are enough', T, ": sid[2] ? R_REQ : R_PRE;", ": sid[2] ? R_IDLE : R_PRE;"),
 ('Main gone: blocks on their way to memory written again', T, ">= have :", ">= 4'd0 :"),
 ('CD: a new disc not looked for in a command', F, "	out SD\n	call wsd\n	call isnew\n	jnz newimg\n	ret\n", "	out SD\n	call wsd\n	ret\n"),
 ('words: the bytes of a pair changed over', H, "assign sd_addr = {wa, ph[1]};", "assign sd_addr = {wa, !ph[1]};"),
]
def run(k):
    name, f, a, b = B[k]; d = '%s/full%d' % (w, k); shutil.rmtree(d, ignore_errors=True)
    for x in (P, 'sim/scsi', 'sim/models', 'rtl/cpu/cache', 'sys', 'rtl/ka49/kmin', 'rtl/mister', 'rtl/vxt'): shutil.copytree(here + '/' + x, d + '/' + x, ignore=shutil.ignore_patterns('obj'))
    for x in (K, 'rtl/ka49/ka49_intr.v'): shutil.copy(here + '/' + x, d + '/' + x)
    s = open(d + '/' + f).read(); assert not a or s.count(a) == 1, (name, s.count(a)); open(d + '/' + f, 'w').write(s.replace(a, b) if a else s)
    subprocess.run(['make', '-B', '-C', d + '/sim/scsi', 'fw'], capture_output=True, check=True)
    r = subprocess.run(['make', '-C', d + '/sim/scsi', 'full', 'O=' + d + '/o', 'SEEDS=1', 'FN=1'], capture_output=True, text=True); e = d + '/o/full/Vfull_tb'
    if not os.path.exists(e): return k, 'does not build', r.stdout[-300:]
    for s in range(1, 25 if a else 5):
        try: r = subprocess.run([e, '+seed=%d' % s, '+n=30'] + ['+swap=1'] * ('image' in name or 'guard' in name or 'gone' in name), capture_output=True, text=True, timeout=60, cwd=d)
        except subprocess.TimeoutExpired: return k, 'hangs', 'seed %d' % s
        if r.returncode: return k, 'caught', 'seed %d: %s' % (s, r.stdout.split('\n')[0][:110])
    return k, 'passes', ''
todo = [k for k in range(len(B)) if not pick or str(k) in pick]; wrong = []
with ThreadPoolExecutor(4) as x:
    for k, r, m in (f.result() for f in as_completed([x.submit(run, k) for k in todo])):
        print('%2d %-48s %s %s' % (k, B[k][0], r, m), flush=True)
        if r != ('caught' if B[k][2] else 'passes'): wrong.append(k)
        else: shutil.rmtree('%s/full%d' % (w, k), ignore_errors=True)
print('wrong:', wrong); sys.exit(bool(wrong))
