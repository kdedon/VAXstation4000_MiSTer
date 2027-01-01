# Sound for the KA49

An Am79C30A: telephone-quality audio, 8 kHz, u-law or A-law. The chip has no DMA here:
the program moves each byte at an interrupt every 125 us. Top: `ka49_snd.sv`. Bench: `sim/snd`.

## Interface

On `clk` (50 MHz), conventions of the board's README.

- `go, we, a[4:2], be, d[7:0]`: 26800000-2680001F, a register every 4 bytes. `ack` comes 2 clocks
  after `go`, up to 130 after the start of a reset. A read gives the byte in all lanes.
- `rst` drops a pending access; `iorst`, a level, resets the chip.
- `irq`: a level, to INT_REQ 4. It is low for a clock or more between two events.
- `audio`: signed, 48 kHz. `ain`: signed, read once a frame, 0 for no input.

```
 ain > gain > DC filter > +DTMF > X > GX > code > Ba --MUX-- Bb, Bc: the program's bytes
                                    \              |
                                    STG         decode > GR
                                      \____________+____/
                          audio < 48 kHz < ringer? < R < GER < + tone
```

`snd_map.sv` runs a program of 219 words each frame on one adder, for coefficients are sums of
shifts. `snd_gen.py` has that program and makes the three hex files.

## By the data sheet

All audio registers: INIT, MCR1-4 with bit reversal, X, R, GX, GR, GER, STG, FTGR, ATGR, MMR1-3,
STRA, STRF; values after a reset; IR, cleared by a read; both loopbacks.

## Guesses

- Tone generator and ringer give a sine. The data sheet tells frequency and level only.
- DC filters: one pole at 80 Hz; at 5 Hz with only auto-zero left. Loopback 2 has loopback 1's gain, 2.5 dB.
- INT_REQ bit 4. A byte not replaced is sent again. A channel connected to nothing reads FF.
- A frame waits up to 63 us for the second half of a coefficient.
- DR past a register's end reads its last byte again and ignores writes.

## Left out

The board has no ISDN line and nothing on the chip's serial port.

| Registers | |
|---|---|
| LIU: LSR, LPR, LMR1-2, MF, MFSB | hold what is written; status as after a reset |
| DLC: FRAR, SRAR, TAR, DRLR, DTCR, DMR1-4, DRCR, RNGR, ASR, EFCR; DCTB, DCRB; DSR1, DSR2, DER | the same; no D channel, no random number |
| PP: PPCR1-2, PPIER, PPSR, MRDR, CIRDR; MTDR, CITDR | the same; writes to the last two are lost |
| MCR codes 1, 2, 6-8 (B1, B2, serial port) | read FF |
| IR bits other than 4 | always 0 |
| INIT bits 7-3, INIT2 | clock divider and power saving: stored |
| MMR2 bit 0 | which microphone: there is one |
