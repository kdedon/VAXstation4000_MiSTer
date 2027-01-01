#!/usr/bin/env python3
"""The trace of a KA49 machine (rtl/ka49/ka49_trace.v) in words.

    trace.py [FILE]      what the serial line gave; other text in it is passed over
"""
import re, sys

DEV = [(0x20008000, 0x40, 'Ethernet'), (0x20040000, 0x80000, 'boot ROM'), (0x21000000, 0x400, 'CPU register'),
       (0x21010000, 0x8000, 'O-bits'), (0x21018000, 0x80, 'NMC'), (0x21020000, 0x20, 'NCA'),
       (0x25000000, 0x10, 'serial lines'), (0x25400000, 0x100, 'clock, NVRAM'), (0x25800000, 8, 'configuration, LEDs'),
       (0x25C00000, 8, 'SCSI DMA'), (0x25C00008, 0xC, 'interrupts, reset'), (0x26000080, 0x40, 'SCSI'),
       (0x26800000, 0x20, 'sound'), (0x27000000, 0x8000, 'SCSI map'), (0x27800000, 0x80, 'Ethernet address'),
       (0x2D000000, 0x1000000, 'cache tags'), (0x38000000, 0x2000000, 'graphics')]
KIND = {0: 'read', 1: 'read, NO ANSWER', 2: 'write', 3: 'write, NO ANSWER', 4: 'interrupt', 5: 'HALT at PC', 6: 'MACHINE CHECK at PC',
        7: 'reset ended', 8: 'DMA TO NO MEMORY', 9: 'PC now', 10: 'PSL now', 11: 'first failed reference', 12: 'its PC', 13: 'state'}
WAIT = ['I/O', 'DMA', 'a line of the ROM', "the microcoded CPU's memory"]


def dev(a):
    if a < 0x20000000: return 'memory'
    for base, size, name in DEV:
        if base <= a < base + size: return name + (' %d' % ((a - base) >> 2) if name == 'CPU register' else '')
    return '?'


def line(s):
    k, f, v = int(s[0], 16), int(s[1], 16), int(s[2:], 16)
    t = '%-24s %08X' % (KIND.get(k, '?'), v)
    if k in (0, 1, 2, 3, 8): return t + '  ' + dev(v)
    if k == 4: return '%-24s IPL %02X vector %03X' % (KIND[k], v >> 16 & 31, v & 0xFFFF)
    if k == 9: return t + (', halted' if f & 2 else '') + (', in reset' if f & 1 else '')
    if k == 10: return t + ', IPL %02X, %s mode%s' % (v >> 16 & 31, ('kernel', 'executive', 'supervisor', 'user')[v >> 24 & 3], ', interrupt stack' if v >> 26 & 1 else '')
    if k == 11: return t + '  ' + dev(v) + (', a DMA' if f & 2 else '') + (' write' if f & 4 else ' read') if f & 8 else KIND[k] + ': none'
    if k == 13:
        w = [n for i, n in enumerate(WAIT) if v >> i & 1]
        return 'LED code %02X, halt code %02X, %d failed references; waiting: %s' % (v >> 24, v >> 16 & 255, v >> 8 & 255, ', '.join(w) or 'nothing')
    return t


def main():
    d = (open(sys.argv[1], 'rb') if len(sys.argv) > 1 else sys.stdin.buffer).read().decode('latin-1')
    n = 0
    for s in re.findall(r'(?m)^([0-9A-F]{10})\r?$', d):
        if s[0] == '9': print('--- trace; the events run from the oldest to the last')
        if int(s, 16) or n: print(line(s)); n += 1
    sys.exit(n == 0)


main()
