"""Reads the LEDs of tests/ka49/pace.s: 13 to 18 interrupts, no failures."""
import sys
bad = 0
for p in sys.argv[1:]:
    led = [int(l.split()[-1], 16) for l in open(p) if 'LED' in l]
    if 0xAA not in led:
        print(p, 'did not end'); bad = 1; continue
    led = led[:led.index(0xAA)]
    b, c, d = led.index(0xBB), led.index(0xCC), led.index(0xDD)
    it, sub7, lost = led[b - 1], led[b + 1:c], led[c + 1:d]
    ok = 13 <= it <= 18 and sub7 == [0] and lost == [0]
    bad |= not ok
    print(p, 'IT', it * 10, 'subtest 7', sub7, 'waits lost', lost, 'shortest', led[d + 1:], 'ok' if ok else 'BAD')
print('FAIL' if bad else 'PASS', 'pace')
sys.exit(bad)
