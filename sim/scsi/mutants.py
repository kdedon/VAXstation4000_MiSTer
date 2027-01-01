#!/usr/bin/env python3
"""mutants.py DIR [NUMBER...]: plant one bug at a time in a copy; the random
bench must fail each. Prints the first seed that does. Bugs in the program
share one build. MAIN=<Main_MiSTer> as for make."""
import os, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__)) + '/../..'; w = os.path.abspath(sys.argv[1]); pick = sys.argv[2:]
P = 'rtl/ka49/scsi'
T, D, C, F, A = [P + '/' + x for x in ('ka49_scsi.sv', 'scsi_dma.sv', 'scsi_cpu.sv', 'scsi.s', '../kmin/kmin_cdda.sv')]
K = 'rtl/ka49/kmin/kmin_scsi_ddr.sv'
B = [
 ('none: must pass', F, '', ''),
 ('a new phase set too late for the next command', F, "fi5:	ld PH\n	and #7", "fi5:	ld RPH\n	and #7"),
 ('interrupt before the bytes are in memory', F, "fi1:	jidle fi2", "fi1:	jmp fi2"),
 ('terminal count kept from the last command', F, "	st TCF\n	ld rSTAT", "	ld rSTAT"),
 ('a block sent before it is all there', F, "	ld FB			; its half is coming in\n	cmp in:iBLKS", "	ld FB\n	cmp in:iBLKS\n	jz mu\n	jmp mv\nmu:	ld #1\n	ret\nmv:"),
 ('status before the image has the last blocks', F, "do8:	call serve", "do8:	jmp tostat\n	call serve"),
 ('half handed out again while it is written', F, "	ld HF,x\n	jnz do1\n", ""),
 ('LBA carry lost', F, "	add IC\n	st LB\n	ld LB+1\n	out LBA1\n	adc #0", "	add IC\n	st LB\n	ld LB+1\n	out LBA1"),
 ('count of 0 is 0 blocks', F, "	st RN\n	jnz rw1\n", "	st RN\n	jz tostat\n	jnz rw1\n"),
 ('end of the medium off by one', F, "	ld LB+3\n	jnz range\n	ld LB\n", "	ld LB+3\n	jnz range\n	ld LB\n	add #1\n"),
 ('a mode page that is not there is no error', F, "	jmp fld\nms4:", "ms4:"),
 ('sense not cleared', F, "	ld #0\n	st SASC,x\n	st SQ,x\n	out BUF", "	ld #0\n	st SQ,x\n	out BUF"),
 ('message in a long message obeyed', F, "	sub #1\n	st MX\n	ret\n", "	sub #1\n	st MX\n	jmp mb2\n"),
 ('read-only image written', F, "rw5:	ld FLG,x\n	and #$40\n	jnz wprot", "rw5:	ld FLG,x\n	and #$40"),
 ('block size survives a bus reset', F, "modes:	ld #0\n	st BS2K\n", "modes:	ld #0\n"),
 ('ATN drops with the first message byte', F, "	jnsrc mo1\n", ""),
 ('new command not waiting for an old request', F, "decode:	jnsd de0", "decode:	jmp de0"),
 ('pad not counted', T, "if (s_pad || s_wr", "if (s_wr"),
 ('CPU does not wait for its command', T, "cp && ph && !cmd && !mnt", "cp && ph && !mnt"),
 ('buffer byte used too early', T, "bv <= !step && !o_bpl", "bv <= !o_bpl"),
 ('FIFO takes a 17th byte', T, "mnt || cwr && !(fifo && full)", "mnt || cwr"),
 ('INTR read does not clear', T, "&& irq) begin irq <= 1'b0;", "&& irq) begin irq <= ge;"),
 ('count 0 is 0', T, "{acc == 8'd0 && tc[7:0] == 8'd0, acc}", "{1'b0, acc}"),
 ('size clamp', T, "img_size[24:17] : img_size[32:25]", "img_size[24:17] : 8'd0"),
 ('stream runs over the end of a block', T, "s_end = wrap || tc0", "s_end = tc0"),
 ('request dropped only after the ack', T, "if (sact) rs <= R_ACT;", "if (s_ack && !sact) rs <= R_ACT;"),
 ('map error does not stop', D, "d_err)    begin stop <= 1'b1; bad", "d_err)    begin bad"),
 ('bad parity taken', D, "else if (mq[19] && !mq[18])", "else if (mq[19])"),
 ('address not kept over a map entry', D, "wire [12:0] ma = mp || m1 ? adr : a[21:9];", "wire [12:0] ma = mp || m1 && we ? adr : a[21:9];"),
 ('odd bytes written as longwords', D, "bwe ? wb : 4'hF", "4'hF"),
 ('longword kept after its last byte', D, "if (a[1:0] == 2'd3) have <= 1'b0;", "if (a[1:0] == 2'd3 && a[8:2] != 7'd9) have <= 1'b0;"),
 ('map byte write clears the others', D, "be[2] ? dat[17:16] : mq[17:16]", "dat[17:16]"),
 ('address register changes under a reference', D, "ago = ap && st == IDLE", "ago = ap"),
 ('old bytes kept for the next command', D, "if (clr && st != BUS || ago", "if (ago"),
 ('FIFO pointer of the wrong side', C, "ir[11] ? {1'b0, f_a} :", "ir[11] ? {1'b0, f_a[9:1], f_a[0] ^ ir[18]} :"),
 ('stack of 8', C, "stk[sp] <= nx;", "stk[{2'd0, sp[2:0]}] <= nx;"),
 ('tape: a record of odd length not padded', F, "	ld #0\n	call put\ntw2:", "	ld #0\ntw2:"),
 ('tape: no end mark after a write', F, "twe:	call tclose\n", "twe:	call tc1\n"),
 ('tape: residual one off after a filemark', F, "tobj:	call tinfo\n", "tobj:	call tcdec\n	call tinfo\n"),
 ('tape: space back stops after the mark', F, "ts5:	ld SPC\n	jnz ts6\n", "ts5:	call tadv\n	ld SPC\n	jnz ts6\n"),
 ('tape: write protection ignored', F, "twrite:	call twp\n	jnz wprot", "twrite:	call twp"),
 ('tape: marks written on a protected tape', F, "twfm:	call twp\n	jnz wprot", "twfm:	call twp"),
 ('tape: SILI ignored', F, "	ld CDB+1		; shorter\n	and #2\n	jnz tr5\n", ""),
 ('tape: no warning before the end', F, "	cmp #4\n	jnc tostat\n	ld #$40\n", "	cmp #4\n	jmp tostat\n	ld #$40\n"),
 ('tape: a record past the end of the image taken', F, "th3:	call tqlen\n	call tqadd\n	jc th2\n", "th3:	call tqlen\n	call tqadd\n"),
 ('tape: gap counts as a record', F, "	call tmove		; a gap\n	jmp thead\n", "	call tmove		; a gap\n	jmp th1\n"),
 ('tape: record number not kept going back', F, "tback:	ld TBN\n	sub #1\n", "tback:	ld TBN\n	sub #0\n"),
 ('tape: block length survives a bus reset', F, "	st TBS\n	st TBS+1\n	st TBS+2\n	out CDRST\n", "	out CDRST\n"),
 ('tape: old sense information', F, "	ld TIV\n	jz sn3\n", ""),
 ('floppy: format does not look at the tab', F, "	and #$40\n	jnz wprot\n	ld CDB+1\n", "	and #$40\n	ld CDB+1\n"),
 ('floppy: 720 KB writable', F, "	or #$40\n	st FLG+28\n", "	st FLG+28\n"),
 ('floppy: 2.88 MB with 18 sectors', F, "	st PF5R\n	ld #36\n", "	st PF5R\n	ld #18\n"),
 ('CD: a command number twice', F, "cd2:	ld SEQ			; 1 to 255\n	add #1", "cd2:	ld SEQ			; 1 to 255\n	add #0"),
 ('CD: Main is not told of a reset', F, "	ld in:iPLAY\n	and #8\n	jz cd6\n", "	jmp cd6\n"),
 ('CD: reset leaves the sound on', F, "	st TBS+2\n	out CDRST\n", "	st TBS+2\n"),
 ('CD: page 0E of a MODE SELECT(10) four bytes off', F, "	ld #4			; four bytes less of header\n", "	ld #0\n"),
 ('CD: volumes of the reply not handed on', F, "	st PVOL+3\n	out CDVOL+3\n", "	st PVOL+3\n"),
 ('CD: a cue sheet read as data', F, "	ld SZ0+16\n	and #$FC\n", "	ld SZ0+16\n	and #$FF\n"),
 ('CD: a Main without CDs hangs the MODE SELECT', F, "	jz tostat\n	cmp #$15\n	jz tostat\n", "	jz tostat\n"),
 ('CD: length of the reply a byte short', F, "	ld #16\n	st POS\n	ld #12\n", "	ld #17\n	st POS\n	ld #12\n"),
 ("CD: the player's ack taken for the drive's", A, "assign t_ack      = ao == A_TGT && sd_ack;", "assign t_ack      = sd_ack;"),
 ('CD: the drive goes on at any ack', T, "|| cd_ack;", "|| sd_ack[4];"),
 ("CD: the ring on the disks' blocks", T, "{12'h002, cr_addr}", "{12'h000, cr_addr}"),
 ('CD: channels exchanged', A, "src_l <= port(vol[25:24]", "src_l <= port(vol[9:8]"),
 ('CD: a play goes on over a new disc', A, "cd_reset || img_mounted;", "cd_reset;"),
 ('a select does not free the bus', F, "po5a:	ld CON\n	jnz letgo\n", "po5a:	ld CON\n"),
 ('a select frees the bus with an interrupt unread', F, "	cmp #$18\n	jz po3a\n", "	cmp #$18\n"),
 ('a lost select leaves its bytes', F, "po3a:	ld #$16", "po3a:	ld #$12"),
 ('the interrupt of the command given up stays', F, "letgo:	ld #8\n	out MISC\n", "letgo:"),
 ('a chip reset leaves the board\'s request', T, "irq_gone <= o_mis && acc[3];", "irq_gone <= 1'b0;"),
 ('a target waits for ever', F, "	cmp #2\n	jc late\n", "	cmp #2\n"),
 ('a command behind a slow request waits for ever', F, "	ld in:iPLAY\n	and #$80\n	jnz busy\n", ""),
 ('the old request forgotten', T, "rs <= R_ACT; else if (gone)", "rs <= R_ACT; else if (gone || o_mis && acc[3])"),
 ('a flush waits for its turn', F, "	cmp #$01\n	jz pofl\n	cmp #$46", "	cmp #$46"),
 ('an old interrupt shows after a select', T, "if (acc[0] && (!cmd || acc[1])) irq", "if (acc[0]) irq"),
 ('a request older than the reset counts as a use', T, "if (o_sd && s_new && !acc[2] && !acc[4]) used[acc[1:0]]", "if (s_req && !sid[2]) used[sid[1:0]]"),
 ('a bus reset leaves the transfer on', F, "busrst:	ld wCMD\n	st rCMD\n	ld #0\n	out CTL\n", "busrst:	ld wCMD\n	st rCMD\n	ld #0\n"),
 ('a command does not wait for an old request', F, "decode:	jnsd de0", "decode:	jmp de0"),
 ('a reset hides the old request, its words are the new ones', T, "	wire        s_busy = rs != R_IDLE || s_ack || sact;", "	reg mo = 0; always @(posedge clk) mo <= rs != R_IDLE && (mo || crst || o_stb && o_port == 5'd14);\n	wire        s_busy = !mo && (rs != R_IDLE || s_ack || sact);"),
 ('the sequence number stands still', K, "seq    <= seq + 8'd1;", "seq    <= seq;"),
 ('GOOD before the flush is through', F, "	out SD\n	call wsd\n	call isnew\n	jnz newimg\n	ld in:iPLAY\n", "	out SD\n	call isnew\n	jnz newimg\n	ld in:iPLAY\n"),
 ('FUA forgotten', F, "	ld CDB+1\n	and #8\n	jz tostat\n", "	ld CDB+1\n	and #0\n	jz tostat\n"),
 ('another reply ends a flush', K, "again <= !ok && !e5 && !e6;", "again <= !ok && !e5 && !e6 && !fl;"),
 ('another reply ends a flush, GOOD', K, "done  <= (ok && (wr || fl)) || e5 || e6;\n            again <= !ok && !e5 && !e6;", "done  <= (ok && wr) || fl || e5 || e6;\n            again <= !ok && !e5 && !e6 && !fl;"),
 ('the error of a flush given up is lost', T, "if (o_sd && acc[4]) begin fe[acc[1:0]] <= 1'b0; tk[acc[1:0]] <= 1'b1; end", "if (o_sd && acc[4]) begin fe[acc[1:0]] <= 1'b0; tk[acc[1:0]] <= 1'b1; end if (o_sd && acc[5]) fe[acc[1:0]] <= 1'b0;"),
 ('the error of a flush gone with a status nobody took', F, "	st TOLD\n	ld #$0C", "	out SD\n	ld #$0C"),
 ('the error of a flush told for ever', F, "	jz cma1\n	out SD\n", ""),
 ('a new tape gets the old one\'s window', F, "sdreq:	call isnew\n	jnz newimg\n", "sdreq:"),
 ('a window withdrawn counts as written', F, "	ld B\n	out SD\n	call wsd\n	call isnew\n	jnz newimg\n	ret\n", "	ld B\n	out SD\n	jmp wsd\n"),
 ('floppy: a format cut short is GOOD', F, "	jz rwend\n	call take\n", "	jz tostat\n	call take\n"),
 ('an interrupt read as it comes is told twice', F, "	jpost main", "	jirq main"),
 ('block sizes survive a machine reset', F, "	callnz modes\n", ""),
 ('a chip reset takes the block sizes', F, "	callnz modes\n", "	call modes\n"),
 ('a size read while it changes', F, "repnew:	call wsd\n	call isnew\n	jnz newimg\n", "repnew:\n"),
 ('CD: the lane stays with a request withdrawn', A, " else if (ao == A_TGT && !a_seen && !sd_ack && !t_req) ao <= A_IDLE;", ""),
 ('a read error is not looked for', F, "	jz av1\n	ld RH			; the last request's half\n	xor TH\n	jnz badrq\n", ""),
 ('a read error cuts off the blocks before it', F, "	ld RH			; the last request's half\n	xor TH\n	jnz badrq\n", "	jmp badrq\n"),
 ('a read goes on behind an error', F, "	ld DK			; a read first hands out what it has\n	cmp #1\n	retz\n	jmp badrq\nsv0:", "	ld DK\n	cmp #1\n	jnz badrq\nsv0:"),
 ('a write goes on behind an error', F, "	cmp #1\n	retz\n	jmp badrq\nsv0:", "	cmp #1\n	retz\nsv0:"),
 ('a write error is told as a current one', F, "	ld #$13\n	jmp wfail", "	ld #3\n	jmp wfail"),
 ('a write error is told as a read error', F, "	ld #$13\n	jmp wfail", "	jmp bad1"),
 ('an error left for the next command', F, "	out CNT			; clears iPLAY 20\n", ""),
 ('an error is never acknowledged', T, "tk[acc[1:0]] <= 1'b1;", "tk[acc[1:0]] <= 1'b0;"),
 ('acknowledged before the initiator has it', T, "if (k_err && !gone) fe[sid[1:0]] <= 1'b1;", "if (k_err && !gone) begin fe[sid[1:0]] <= 1'b1; tk[sid[1:0]] <= 1'b1; end"),
 ('acknowledged for ever', T, "bad <= k_bad; tk[sid[1:0]] <= 1'b0;", "bad <= k_bad;"),
 ('acknowledged for another disk', T, ".ack(tk[sid[1:0]])", ".ack(|tk)"),
 ('acknowledged after a new image', T, "fe[i] <= 1'b0; tk[i] <= 1'b0;", "fe[i] <= 1'b0;"),
 ('one disk without error replies: none has them', T, ".caps(!nc[sid[1:0]])", ".caps(nc == 4'd0)"),
 ('error replies asked for again and again', T, "			if (nocap) nc[sid[1:0]] <= 1'b1;\n", ""),
 ('a reset does not ask for error replies again', T, "begin tk <= 4'd0; nc <= 4'd0; end", "tk <= 4'd0;"),
 ('a new image does not ask for error replies again', T, "tk[i] <= 1'b0; nc[i] <= 1'b0;", "tk[i] <= 1'b0;"),
 ('a flush answered with words is done', T, "(nocap && s_fl ? R_PRE : R_IDLE)", "R_IDLE"),
 ('a flush answered with words goes for ever', T, "(nocap && s_fl ? R_PRE : R_IDLE)", "(s_fl && !gone ? R_PRE : R_IDLE)"),
 ('block 0 of a flush goes into the buffer', T, "act && !s_dir && !s_fl ||", "act && !s_dir ||"),
 ('asked for with a request for words', K, "caps && (fl || !off);", "caps;"),
 ('a write that asks for them has no data', K, "wr && (on || ask) ||", "wr && on ||"),
 ('a standing error is taken as told', T, "if (rst) begin tk <= 4'd0; nc <= 4'd0; end", "if (rst) begin tk <= 4'd0; nc <= 4'hF; end"),
 ('a flush without its tag', K, "off && !fl && !lg ? 8'h00", "off ? 8'h00"),
 ('an E6 is not known', K, "assign e6      = eq && t6;", "assign e6      = 1'b0;"),
 ('any E5 is of this request', K, "assign e5      = eq && t5 && !wr;", "assign e5      = t5 && !wr;"),
 ('long: none, must pass', F, '', ''),
 ('long: WRITE LONG sent as a write', F, "	ld LG\n	jnz issue\n	ld #$80\n", "	ld LG\n	or #$80\n"),
 ('long: words are an answer', T, "		if (o_sd && acc[3]) bad <= 1'b1;\n", ""),
 ('long: words end the error replies', T, "got && !gone && !s_lg;", "got && !gone;"),
 ('long: Main is not told that it is', K, "asked, filled, lg, slot,", "asked, filled, 1'b0, slot,"),
 ('long: no data with it', K, "wr && (on || ask) || fl && lg;", "wr && (on || ask);"),
 ('long: the data of another block', T, "rs == R_PRE && (s_dir || s_lg);", "rs == R_PRE && s_dir;"),
 ('long: a mark not stored counts as an earlier write', K, "(e5 && fl && !lg);", "(e5 && fl);"),
 ('long: made again as for words', K, "off && !fl && !lg ? 8'h00", "off && !fl ? 8'h00"),
 ('long: no plain READ after it', F, "	ld in:iPLAY\n	and #$20\n	jz rdl1\n", "	jmp rdl1\n"),
 ('long: a plain READ alone', F, "	ld #8\n	st LG\n", "	ld #0\n	st LG\n"),
 ('long: the next command is long too', F, "	st LG\n	ld WDF", "	ld WDF"),
 ('long: any length', F, "long:	ld CDB+8\n	jnz fld\n", "long:	ld CDB+8\n"),
 ('long: length 0 is an error', F, "long:	ld CDB+8\n	jnz fld\n	ld CDB+7\n	jz tostat\n", "long:	ld CDB+8\n	jnz fld\n	ld CDB+7\n"),
 ('long: the tape, CD and floppy too', F, "	cmp #4\n	jc long\n", "	cmp #8\n	jc long\n"),
 ('long: told as a read error', F, "	ld LG\n	jz bad2\n", "	jmp bad2\n"),
 ('sense: none, must pass', F, '', ''),
 ('sense: an ABORT leaves it', F, "mba:	call nosns", "mba:"),
 ('sense: an ABORT leaves the information valid', F, "	retnz\n	ld #0\n	st TIV\n", "	retnz\n"),
 ('sense: the qualifier stays', F, "	st SQ,x\n	ld ID\n	cmp #5\n	retnz\n", "	ld ID\n	cmp #5\n	retnz\n"),
 ("sense: the tape's information goes with a disk's ABORT", F, "	cmp #5\n	retnz\n	ld #0\n	st TIV\n", "	ld #0\n	st TIV\n"),
 ('sense: a bus reset leaves it', F, "mds:	st S\n", "	ret\nmds:	st S\n"),
 ('sense: a bus reset leaves the information valid', F, "	st BS2K\n	st TIV\n", "	st BS2K\n"),
 ("sense: a bus reset leaves disk 0's", F, "	jnc mds\n", "	jnz mds\n"),
]
def build(d):
    r = subprocess.run(['make', '-C', d + '/sim/scsi', 'O=' + d + '/o'], capture_output=True, text=True)
    return r.returncode and r.stderr[-400:]
def fresh(d):
    for x in (P, 'rtl/ka49/kmin', 'sim/scsi'): shutil.copytree(here + '/' + x, d + '/' + x, dirs_exist_ok=True, ignore=shutil.ignore_patterns('obj'))
first = next(k for k, x in enumerate(B) if x[0] == 'a read error is not looked for')   # from here on errors.h alone
longs = next(k for k, x in enumerate(B) if x[0].startswith('long:'))   # and longs.h
senses = next(k for k, x in enumerate(B) if x[0].startswith('sense:'))   # and senses.h
ready = False; miss = []; f0 = w + '/mutf'
for k, (name, f, a, b) in enumerate(B):
    if pick and str(k) not in pick: continue
    d = w + '/mut'
    if f == F:
        d = f0
        if not ready: fresh(d); e = build(d); assert not e, e; ready = True
        shutil.copy(here + '/' + F, d + '/' + F)
    else: fresh(d)
    s = open(d + '/' + f).read(); assert not a or s.count(a) == 1, (name, s.count(a)); open(d + '/' + f, 'w').write(s.replace(a, b) if a else s)
    if f == F: subprocess.run(['make', '-B', '-C', d + '/sim/scsi', 'fw'], capture_output=True, check=True)
    else:
        e = build(d)
        if e: print(k, name, ': does not build', e); miss.append(k); continue
    got = None
    for s in range(1, 41 if a else 6):
        try: r = subprocess.run([d + '/o/Vka49_scsi', '+seed=%d' % s, '+n=150'] + ['+only=%d' % (6 + (k >= longs) + (k >= senses))] * (k >= first), capture_output=True, text=True, timeout=170); bad = r.returncode; m = next((x for x in r.stdout.split('\n') if x.startswith('FAIL')), 'crashes')
        except subprocess.TimeoutExpired: bad = 1; m = 'hangs'
        if bad: got = s; break
    print('%2d %-50s %s' % (k, name, 'NOT CAUGHT' if got is None else 'seed %d: %s' % (got, m[:90])), flush=True)
    if (got is None) == bool(a): miss.append(k)
print('wrong:', miss)
sys.exit(bool(miss))
