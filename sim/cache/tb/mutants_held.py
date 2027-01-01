#!/usr/bin/env python3
"""mutants_held.py DIR [n ...]: plant one bug at a time in a copy of the sources;
make held must fail each by one of its checks."""
import os, re, shlex, shutil, subprocess, sys
here = os.path.realpath(os.path.dirname(os.path.abspath(__file__)) + '/..'); rtl = os.path.realpath(here + '/../../rtl')
w = os.path.abspath(sys.argv[1]); pick = sys.argv[2:]; slot = shlex.split(os.environ.get('SLOT', ''))
X, K, V, M, S = 'ka49/ka49_xrom.v', 'ka49/ka49_dma.v', 'cpu/micro/vcache.v', 'cpu/join/mmu.v', 'cpu/cache/l2_slow.sv'
STB = "		end else if (d_stb) begin\n"
B = [
 ('none: must pass', K, '', ''),
 ('DMA: the next data a clock too early', K, STB, STB + "			d_dat <= m_dat[32*nx +: 32];\n"),
 ('DMA: the next address a clock too early', K, STB, STB + "			d_adr <= m_adr[30*nx +: 30];\n"),
 ('DMA: the next byte enables a clock too early', K, STB, STB + "			d_sel <= m_sel[4*nx +: 4];\n"),
 ('DMA: the next direction a clock too early', K, STB, STB + "			d_we <= m_we[nx];\n"),
 ('DMA: data a clock after the strobe', K, "d_dat <= m_dat[32*nx +: 32];", "end if (d_stb) begin d_dat <= m_dat[32*g +: 32];"),
 ('CPU: high data before the low ones are taken', V, "`WRHIGH: if (UT_ACK_I) begin\n			ut_stb <= 0;\n			ut_wdata <= cwdat[63:32];",
  "`WRHIGH: begin ut_wdata <= cwdat[63:32]; if (UT_ACK_I) begin\n			ut_stb <= 0;"),
 ('CPU: high byte enables before the low ones are taken', V, "`WRHIGH: if (UT_ACK_I) begin\n			ut_stb <= 0;\n			ut_wdata <= cwdat[63:32];\n			ut_sel <= cmask[7:4];",
  "`WRHIGH: begin ut_sel <= cmask[7:4]; if (UT_ACK_I) begin\n			ut_stb <= 0;\n			ut_wdata <= cwdat[63:32];"),
 ('MMU: entry written changes a clock too early', M, "			S_BUS: begin\n", "			S_BUS: begin\n				bwdat <= bdat;\n"),
 ('MMU: its address too', M, "			S_BUS: begin\n", "			S_BUS: begin\n				badr <= pa;\n"),
 ('CPU: an access starts while a page table reference is taken', V, "else if (in_walk)", "else if (1'b0)"),
 ('a request taken again with its acknowledge', S, "if (ph && stb && !ack && !busy && !hold) begin", "if (ph && stb && !busy && !hold) begin"),
 ('ROM: data loaded every clock', X, "if (x_ld) x_d <= q;", "x_d <= q;"),
 ('ROM: q a clock after the word is announced', X, "				q <= ddr_dout;\n", "				q0 <= ddr_dout;\n"),
 ('DMA: answer loaded without the acknowledge', K, "		m_ack <= {N{1'b0}};\n		if (!busy)", "		m_ack <= {N{1'b0}}; if (d_stb) m_rdat <= d_rdat;\n		if (!busy)"),
 ('answer changes again with its acknowledge', S, "rdat <= q_adr[2] ? d[63:32] : d[31:0];\n		end", "rdat <= q_adr[2] ? d[63:32] : d[31:0];\n		end\n		if (ph && ack) rdat <= d[31:0];"),
]
wrong = []
for k, (name, f, a, b) in enumerate(B):
    if pick and str(k) not in pick: continue
    d = '%s/held%d' % (w, k); os.makedirs(d, exist_ok=True)
    for x in ('ka49', 'cpu'): shutil.copytree(rtl + '/' + x, d + '/rtl/' + x, dirs_exist_ok=True)
    s = open(d + '/rtl/' + f).read(); assert not a or s.count(a) == 1, (name, s.count(a))
    s = s.replace(a, b) if a else s
    if 'WRHIGH: begin' in b: s = s.replace("			state <= `WRHIGH2;\n		end\n", "			state <= `WRHIGH2;\n		end end\n")
    if 'q0 <=' in b: s = s.replace("	reg  [63:0] q;\n", "	reg  [63:0] q, q0;\n	always @(posedge clk) q <= q0;\n")
    open(d + '/rtl/' + f, 'w').write(s)
    r = subprocess.run(slot + ['make', '-s', '-C', here, 'held', 'O=' + d + '/obj', 'RT=' + d + '/rtl', 'N=3', 'SLOT='], capture_output=True, text=True)
    m = re.search(r'^(held|l2_slow): .*', r.stdout, re.M)
    got = 'passes' if r.returncode == 0 else 'caught' if m else 'does not build'
    print('%2d %-52s %s  %s' % (k, name, got, m.group(0)[:110] if m else ''), flush=True)
    if got != ('caught' if a else 'passes'): wrong.append(k)
print('wrong:', wrong); sys.exit(bool(wrong))
