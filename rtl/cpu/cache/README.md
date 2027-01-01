# Second-level cache and SDRAM controller, 100 MHz

l2_cache.sv (with l2_slow.sv, mcp.sv) and sdram_line.sv; bench in sim/cache.
Write-back, direct mapped, one line fetched at a time. Parameters of the cache:

| | |
|---|---|
| LB | log2 quadwords in a line: 2 (32 bytes) or 1 |
| SB | log2 lines: 11 is 64 KB with LB = 2, 12: 128 KB, 13: 256 KB |
| AB | log2 quadwords of memory: 22: 32 MB, 23: 64, 24: 128, 25: 128 MB and the ROM apart |
| ROMMB | megabyte of memory where the ROM image is |
| ROM512 | 0: only DMA sees 20080000-200BFFFF |
| XROM | 1: the ROM comes from its own port |

## The ROM's port, for 128 MB

With XROM = 1, AB = 25, ROMMB = 128 (mem_mb up to 128) the whole module is main
memory, and lines of the ROM are read from the x port. They are cached like
others. clk100:

- x_req: high from the request until the line's last quadword is taken.
- x_a[19:3]: byte address in the megabyte from 20000000, stable while x_req is
  high; the low LB bits are 0. The CPU's 20040000 is x_a = 40000, 200BFFFF is
  BFFFF: byte n of the image is at 40000 + n.
- x_v, x_d[63:0]: the 1 << LB quadwords, lowest address first, x_v high for one
  clk100 each, any gaps. Byte 0 is x_d[7:0]. The first at least 8 clocks after
  x_req rises.
- One line at a time. x_req is low for some clocks between two lines.
- No writes. Everybody's lookups wait while a line is on its way, so a slow
  answer delays DMA too.

After reset x_req is low; an answer to a request from before the reset must not
be given. With XROM = 0 tie x_v and x_d to 0.

## SDRAM

100 MHz, CAS latency 2, bursts of 8 words, chip clock inverted. tRCD and tRP 3
clocks (quick = 1: 2 clocks, 20 ns, out of the -7 parts' 21 ns). Rows stay open;
bank = address bits 11:10 exclusive-or 18:17. Modules of 32 and 64 MB (one
chip) and 128 MB (two chips on nCS). Refresh when idle after 5 us, in any case
after 7. The word is taken 30 ns after the edge that sends READ: the way out and
back may take 2.5 to 9 ns; `late` moves it by 1 or 2 clocks. EXTRA = 1: one more
register before the pins, everything a clock later.

    word address (27 bits): chip 26 (bit 26 of the byte address), column 9: 25,
    row 24:12, bank 11:10 ^ 18:17, column 8:0: 9:1

There is no port for a loader: the ROM comes from its own port.

## Clocks, first of the request to the one with the answer

| | |
|---|---|
| Load hit | 4, the other quadword 5 |
| Load miss, row to be opened | 16 |
| Instruction line | hit 5, miss 20 |
| Store hits | one a clock |
| Stores to new lines, for 16 bytes | 15, 20 with old lines written |
| Microcoded CPU, DMA, half-rate clocks | hit 4, miss 18 |

A miss drops what is behind it in the pipeline and tries it again. The asked
quadword goes on at once, the other of its 16 bytes 1 to 4 clocks later. If
stores wait, or for the ROM's port, the line comes first and the request is
answered from the cache.

## Rules the ports keep

- o_io high: the microcoded CPU's references with address bit 29 low go to the I/O side
  too. It changes only while one of its I/O references is under way.
- Requests hold until answered, then are low for a clock or more.
- f_we and f_clr come in the order in which the references happened. f_clr: an
  microcoded CPU or DMA write; clear the entry at index f_qa without comparing.
- A store counts for everybody from the clock it is accepted.
- Microcoded CPU: what is not memory goes to the I/O side after all accepted stores,
  one at a time, with byte enables. io_err comes back as o_err, also for writes.
  Absent memory goes there too, so the board logic can set its error registers.
- Failures: dm_fail, im_bad, d_err, o_err, s_err (a pipeline store to nowhere,
  address on f_qa: hard error interrupt).
- o_lock with a read keeps everybody else out until the write with o_lock, or
  o_unlk. The pipeline must be stopped with its stores taken, as it is while the
  microcoded CPU runs.
- fl_req writes back and forgets one line's set, fl_all everything. Not needed for DMA.
- Reset forgets all lines (one clock a line) and loses changed data.
- A line fetch by the pipeline does not wait for its own queued stores.
- After the f_we of a missed load's quadword the other one of its 16 bytes comes
  within 4 clocks: no load, store or fill may be under way then.

## Timing constraints

The half-rate ports sample at edges both clocks have (`ph` high in the clock
before), so paths from the 50 MHz clock have 20 ns: multicycle 2 setup, 1 hold.

## Checks, in sim/cache

    make seeds N=12      random references, 10 configurations
    make lat             latencies
    make core            the pipeline's programs
    make trace T="..."   recorded programs
    make mutants         planted bugs; those named in SAME are not seen, with the reason
