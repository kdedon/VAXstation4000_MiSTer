#!/usr/bin/env python3
"""snd_gen.py [DIR]: the sound chip's program, sine and output filter:
snd-prog.hex, snd-sin.hex, snd-fir.hex.

The program runs once a frame (8 kHz) on snd_map.sv:
  M  8-bit register: a chip register, tested bit by bit
  A  20-bit signal, 1.0 = 32768
  D  32 words: signals below, 16-23 and 24-31 the X and R filters' samples
  H* one step of a gain: A = L + (A >> k), or minus it. L: d[r], A or 0.
     k and sign: 4 bits, given, or the next ones of the coefficient at SETC."""
import math, os, sys

# chip registers in the register file
X, R, GX, GR, GER, STG, FTGR, ATGR, MMR1, MMR2, MMR3 = 0, 16, 32, 34, 36, 38, 40, 42, 44, 45, 46
INIT, MCR = 49, 52
IDLE, BATX, BARX, BBRB, BCRB = 120, 121, 125, 126, 127
# D
x, y, acc, side, out, dc, ph1, ph2, xs, rs = 0, 1, 2, 3, 4, 5, 6, 7, 16, 24
NEG = 8

code, lab, fix = [], {}, []
def I(op, f=0): code.append(op << 11 | f)
def L(n): assert n not in lab, n; lab[n] = len(code)
def jump(op, b, n): fix.append((len(code), n)); I(op, b << 8)
def LDM(a, sel=0): I(1, sel << 7 | a)       # sel 1-3: a + the source of Ba, Bb, Bc
def STM(a): I(2, a)
def BZ(b, n): jump(3, b, n)                 # to n if M[b] is 0
def JMP(n): jump(4, 0, n)
def LOOP(n): jump(4, 1, n)                  # 8 times
def SETC(a): I(5, 2 * a)
def LD(r): I(6, r)
def ST(r): I(7, r)
def h(op, r, k): I(op, r if k is None else 1 << 9 | k << 5 | r)
def HD(r, k=None): h(8, r, k)
def HA(k=None): h(9, 0, k)
def HZ(k=None): h(10, 0, k)
MISC = 'HLT SCAN MASK REVA REVB REVC IRQ NEXT SAT ONE W9 W13 OUT WAIT LAW ZERO AIN S9 S13 EXP ADM UNSH SGN ABS CMP'.split()
for k, n in enumerate(MISC): globals()[n] = (lambda k: lambda: I(0, k))(k)

def tone(ftgr, ph, amp, dtmf):              # A = a sine
    LDM(ftgr); LD(ph)
    if dtmf: L('t%d' % len(code)); t = list(lab)[-1]; ADM(); W13(); LOOP(t)
    else: ADM(); W9()
    ST(ph); (S13 if dtmf else S9)()
    SETC(amp); HA(); HZ()                   # 2^-hi (1 + 2^-lo)
def gain(c, r=x):                           # 1 + a3(1 + a2(1 + a1(1 + a0)))
    SETC(c)
    for _ in range(4): HD(r)
    SAT()
def fir(c, d, n):                           # A = sum of h[k] d[k]
    SETC(c); ZERO(); ST(acc)
    L(n); LD(d); HD(d); HD(d); HD(d); HZ(); HD(acc, 0); ST(acc); LOOP(n); SAT()

# multiplexer: MCR3 goes before MCR2 before MCR1
for k in range(3): LDM(MCR + k); SCAN()
LDM(IDLE, 1); REVA(); STM(BARX)
LDM(IDLE, 2); REVB(); STM(BBRB)
LDM(IDLE, 3); REVC(); STM(BCRB)
IRQ(); WAIT()
LDM(INIT); BZ(0, 'off'); BZ(1, 'on')
L('off'); LDM(IDLE); STM(BATX); ZERO(); ST(dc); ST(out); JMP('snd')

# ---- transmitter
L('on'); LDM(MMR1); LAW(); BZ(7, 'noloop'); JMP('loop')
L('noloop'); LDM(MMR3); BZ(2, 'mic')
L('loop'); LD(out); HA(2); HA(4); JMP('dec')            # +2.5 dB
L('mic'); BZ(3, 'open'); ZERO(); JMP('dec')
L('open'); AIN(); BZ(4, 'g12'); HA(0)
L('g12'); BZ(5, 'g24'); HA(0); HA(0)
L('g24'); BZ(6, 'dec'); HA(0); HA(0); HA(0); HA(0)
L('dec'); SAT(); ST(x)
LDM(MMR2); BZ(5, 'hp'); BZ(6, 'hp'); JMP('nohp')        # y = x - dc; dc += y/16 or y/256
L('hp'); LD(dc); HD(x, NEG | 4); ST(y)
BZ(5, 'hp1'); HZ(4)
L('hp1'); HD(dc, 0); ST(dc); LD(y)
L('nohp'); ONE(); BZ(2, 'nodtmf'); ST(y)
tone(FTGR, ph1, ATGR, 1); HD(y, 0); ST(y)
tone(FTGR + 1, ph2, ATGR + 1, 1); HD(y, 0); JMP('filx')
L('nodtmf'); ST(y); ZERO(); ST(ph2)
BZ(3, 'q1'); JMP('q2')
L('q1'); BZ(4, 'q3'); JMP('q2')
L('q3'); ST(ph1)
L('q2'); LD(y)
L('filx'); SAT(); ST(xs)
LDM(MMR1); BZ(4, 'nox'); fir(X, xs, 'xl')
L('nox'); ST(y); ST(x)
BZ(6, 'st18'); gain(STG); JMP('stok')
L('st18'); HZ(3)
L('stok'); ST(side)
LD(y); BZ(1, 'nogx'); gain(GX)
L('nogx'); ABS(); SAT(); CMP(); STM(BATX)

# ---- receiver
LDM(BARX); MASK(); EXP(); UNSH(); SGN(); ST(x)
LDM(MMR1); BZ(2, 'nogr'); gain(GR)
L('nogr'); HD(side, 0)
LDM(MMR2); ONE(); BZ(3, 'notg'); ST(x)
tone(FTGR, ph1, ATGR, 0); HD(x, 0)
L('notg'); SAT()
LDM(MMR1); BZ(3, 'noger'); SETC(GER); HA(); HA(); HA(); HA(); SAT()
L('noger'); LDM(MMR2); ONE(); BZ(4, 'noring')
tone(FTGR, ph1, ATGR + 1, 0); SAT()
L('noring'); ST(rs)
LDM(MMR1); BZ(5, 'nor'); fir(R, rs, 'rl')
L('nor'); NEXT(); ST(out)
LDM(MMR3); BZ(2, 'nolb'); JMP('mute')
L('nolb'); BZ(0, 'snd'); BZ(1, 'one'); JMP('snd')       # the second ringer has LS
L('one'); LDM(MMR2); BZ(1, 'snd')
L('mute'); ZERO()
L('snd'); OUT(); HLT()

for a, n in fix: code[a] |= lab[n]
assert len(code) <= 256, len(code)
size = len(code); code += [0] * (256 - size)

# ---- a quarter of a sine, peak 8031 * 4 (the top of the mu-law scale)
PEAK = 32124
sin = [round(PEAK * math.sin(2 * math.pi * k / 256)) for k in range(64)]

# ---- 8 to 48 kHz: 96 taps, flat to 3.4 kHz, -40 dB from 4.6 kHz; the first half
def i0(v): return sum((v / 2) ** (2 * k) / math.factorial(k) ** 2 for k in range(30))
N, B = 96, 3.65
w = [i0(B * math.sqrt(1 - ((2 * k + 1) / N - 1) ** 2)) / i0(B) for k in range(N)]
def sinc(v): return math.sin(math.pi * v) / (math.pi * v)
hh = [sinc((k - (N - 1) / 2) / 6) * w[k] for k in range(N)]
fir_c = [0] * N
for p in range(6):
    s = sum(hh[p::6])
    for k in range(p, N, 6): fir_c[k] = round(hh[k] / s * 16384)
assert all(fir_c[k] == fir_c[N - 1 - k] and abs(fir_c[k]) < 16384 for k in range(N))

if __name__ == '__main__':
    d = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
    def out_hex(n, v, m, w): open(os.path.join(d, n), 'w').write(''.join('%0*x\n' % (w, k & m) for k in v))
    out_hex('snd-prog.hex', code, 0x7fff, 4)
    out_hex('snd-sin.hex', sin, 0x7fff, 4)
    out_hex('snd-fir.hex', fir_c[:48] + [0] * 16, 0x7fff, 4)
    print(size, 'words')
