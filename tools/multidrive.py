#!/usr/bin/env python3
"""multidrive.py FILES: registers assigned in more than one always block of a
module. Quartus refuses these; Verilator accepts them on the same clock."""
import re, sys
bad = 0
for fn in sys.argv[1:]:
    s = open(fn, errors='replace').read()
    s = re.sub(r'/\*.*?\*/', lambda m: re.sub(r'[^\n]', ' ', m[0]), s, flags=re.S)
    s = re.sub(r'//[^\n]*', '', s); s = re.sub(r'"[^"\n]*"', '""', s)
    for mod in re.finditer(r'\bmodule\s+(\w+)(.*?)\bendmodule\b', s, re.S):
        body, base = mod[2], mod.start(2); own = {}
        starts = [m.start() for m in re.finditer(r'\balways(_ff|_comb|_latch)?\b', body)]
        for n, a in enumerate(starts):
            # the statement after the event control: a begin/end block or up to ;
            i = re.compile(r'always(_ff|_comb|_latch)?\s*(@\s*(\*|\([^)]*\)))?\s*').match(body, a).end()
            depth, j = 0, i
            for t in re.finditer(r'\b(begin|end|case|casez|casex|endcase)\b|;', body[i:]):
                w = t[0]
                if w in ('begin', 'case', 'casez', 'casex'): depth += 1
                elif w in ('end', 'endcase'): depth -= 1
                j = i + t.end()
                if depth == 0:
                    if w == ';' and re.match(r'\s*else\b', body[j:]): continue
                    if w == 'end' and re.match(r'\s*else\b', body[j:]): continue
                    break
            blk = body[i:j]
            loc = set(re.findall(r'\b(?:reg|logic|integer|int)\b[^;]*?\b(\w+)\s*(?:;|=)', blk))
            for m in re.finditer(r'(?:^|[;)]|\bbegin\b|\bend\b|\belse\b|:)\s*(\{[^{}=;]*\}|\w+)\s*(?:\[[^;=]*?\]\s*)*(?:<=|=)(?!=)', blk):
                names = re.findall(r'[A-Za-z_]\w*', re.sub(r'\[[^\]]*\]', '', m[1]))
                for v in names:
                    if v not in loc: own.setdefault(v, set()).add(n)
        for v, b in sorted(own.items()):
            if len(b) > 1:
                bad += 1
                ln = [s.count('\n', 0, base + starts[k]) + 1 for k in sorted(b)]
                print(f'{fn}: {mod[1]}: {v} in always blocks at lines {ln}')
sys.exit(bad > 0)
