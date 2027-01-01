# KA49 board: how a device is connected

`board_ka49.v` decodes addresses and answers the CPU. A device is a module of its
own in its own directory. Everything runs on `clk` (50 MHz).

## Register port

| Signal | |
|---|---|
| `go` | One clock: a reference to this device |
| `we`, `a`, `d[31:0]`, `be[3:0]` | Stand from the clock before `go` until `ack` |
| `ack` | One clock, at least one clock after `go`; registered |
| `rdat[31:0]` | Valid with `ack` |

- `a` is the byte address (`a[29:0]`, or the bits needed); `a[1:0]` is 0 or the
  byte's: go by `be`. The data sits in its own byte lanes.
- One reference at a time. The next `go` comes at least two clocks after `ack`.
- Take as long as the device needs, but always answer. The CPU waits.
- Narrow registers repeat their value across the longword.
- A read may have an effect; do it on `go`.
- An address with no register in it: the board must know, so that it can report no
  answer. Say which addresses exist, or give a `none` output with `ack`.

## DMA port

| Signal | |
|---|---|
| `d_stb` | Held until `d_ack`, then low for at least one clock |
| `d_we`, `d_adr[29:0]`, `d_dat[31:0]`, `d_sel[3:0]` | Stand while `d_stb` is high |
| `d_ack` | One clock |
| `d_rdat[31:0]`, `d_err` | Valid with `d_ack`; `d_err`: no memory there |

One longword at a time, physical addresses, memory only. The CPU's caches are kept
right by the port.

`ka49_dma.v` shares it between the devices, in turn, one longword each, so nobody
waits for more than one longword of each other device. The slots:

| Slot | Device |
|---|---|
| 0 | SCSI |
| 1 | SGEC |
| none | Sound: the Am79C30A has no DMA, the program moves each byte |

- Each device has its own `d_stb`, `d_we`, `d_adr`, `d_dat`, `d_sel` and `d_ack`;
  `d_rdat` and `d_err` are common. A device sees only the port above.
- No bursts and no locked sequences. A longword is written at once with its
  `d_sel`, and one device's references stay in order: write an OWN bit last.
- A longword takes about 20 clocks when the cache has to fetch the line,
  measured on the bench without other load. Buffer for 200: at 10 Mbit/s that
  is two longwords, but take more, since descriptors are read in between.
- After `d_err` stop and report it as the chip does. Do not repeat.
- Another device with DMA takes the next slot (parameter N).

## Interrupts

`irq` is a level: high while the device asks. The board catches the rising edge in
INT_REQ and clears its bit at the acknowledge or when software writes INT_CLR, so
`irq` must fall and rise again for another interrupt. The device gives no vector.
INT_CLR leaves a serial request that the chip still makes: both directions share
bit 3 and the ROM's handler for one clears it while the other may be waiting.

| Bit | Device | Vector |
|---|---|---|
| 1 | SCSI | 148 |
| 2 | Graphics | 14C |
| 3 | Serial lines | 150, 154 |
| 4 | Sound | 158 |
| 7 | SCSI map error | none, polled |

The SGEC has IPL 14 and its own vector: `sgec`, a level, and `sgec_vec[15:0]` of
ka49_intr.v. `sgec_ack` is high for one clock when the CPU takes it.

## Reset

`rst` is the CPU's reset. `rst_opt` is also high while software holds either IORESET
bit; SCSI, graphics and sound use it.

## DDRAM port

The MiSTer port's signals, as a master of `vxt_ddr_arb.v` (rtl/vxt): hold `rd` or
`we` with address, data and burst count while `busy`. Order: graphics, SCSI, the
board's store, network. 64-bit word addresses:

| From | Size | Use |
|---|---|---|
| 0600_0000 | 4 MB | Frame buffer |
| 0608_0000 | | Network ring |
| 060A_0000 | 64 KB | Serial ring of the modem port |
| 0610_0000 | 5 MB | O-bits, cache tags, with force hit the cache's data and check bits (ka49_aux.v) |
| 061A_0000 | 512 KB | Boot ROM, read by the cache through ka49_xrom |
| 061B_0000 | 256 KB | LCSPX option ROM, 16-bit word n in bits 15:0 of longword n |
| 0620_0000 | 8 KB | The disks' blocks; `DSK31000000` in `CONF_STR` tells Main |
| 0624_0000 | 1 MB | CD audio |

The board's loader puts both ROMs there. The simulation's model holds
0600_0000-063F_FFFF.

## Sound output

A device gives signed 16-bit samples that stand until the next, on `clk`. The
machine file adds them to the keyboard's bell, with limits, in ka49_mix.v. CD audio:
left and right, the same way. The menu's levels for bell and CD are there too.

## Second-level cache with force hit

CCTL bits 0 and 6: the pipeline stops, and the microcoded CPU's references with PA<29> = 0
come to the board. ka49_bcache.v answers them from 256 KB of the board's store, by PA<17:0>.
Main memory, the caches and DMA have no part in it, so nothing is flushed at either end.

- Written: the bytes, and for their quadword either BCDECC's check bits (CCTL<8>) or
  a mark that they are right.
- Read, with CCTL<7>: BCEDECC gets the syndrome of the block's last quadword, in the order
  asked for, next, next, next. That one is read first and its bits go through the code one a clock.
- A tag holds bits 28:18 and 10:9 and six check bits, the chip's or with CCTL<8> as written.

## Who has what

- **scsi/**: 53C94 (26000080-260000B0), DMA address and direction (25C00000, 25C00004)
  and the map RAM (27000000-27007FFF). The self-test of the timer uses the map RAM
  as storage, so it must always answer. Requests: INT_REQ 1
  and 7. Disks, CD-ROM, tape and floppy go out through the module as `hps_io` block devices.
- **gfx/**: the window 38000000-39FFFFFF, its option ROM also at 20140000; configuration bit 1 is set when it is
  present. Posted writes are the module's own business: a later read of the
  device, or any other reference to it, must see them done.

- **net/**: the SGEC (20008000-2000803F), its vector and the frame ring. `niaddr` must be
  settled when `net_ok` rises; the CPU is in reset until then.

- **snd/**: 26800000-2680001F, 8 byte registers, 4 apart. INT_REQ 4.

## What a real board has and this one does not

| | Here |
|---|---|
| Options not fitted, their configuration bits 0: TURBOchannel 30000000 (INT_REQ 0), DSW21 24100000 (INT_REQ 5), SPXg 28000000 and 2A000000 | no answer, no interrupt, as without them |
| 21000100-2100010C, interrupt acknowledge | no answer; the CPU takes its vectors directly |
| Break on line 3 halts the CPU while the console is there | the same, but only while the line's receiver is on |
| Line 2, the modem port | through a ring in DDR3 to the network; with the port off its modem signals read on |
| Soft error (IPL 1A, vector 54), performance monitor (IPL 1B) | never raised; the counter keeps what is written |
| ECC errors of the second-level cache: BCETSTS, BCETIDX, BCETAG, BCEDSTS, BCEDIDX, correction, machine check | never; the syndrome is only shown, with CCTL<7> |
| Hits by a tag software wrote, without force hit | the reference goes to main memory |
| CCTL<8>, software's check bits, without force hit | tags only |
| CCTL<5:4>, the cache's size | kept; tags and force hit always use 256 KB |
| Memory ECC (MMCDSR), forced memory errors | registers only |
| MEMCON<31>, a memory bank off | kept only |
| CSEAR1, CSEAR2, CIOEAR1, CNEAR | read 0; failed references are told in CIOEAR2 and CESR 31, 15 |
| MEMSIG | FFFFFFFF, no signature |
| Registers seen again at other addresses | no answer; what the real board does is not known |

## Simulation

`make -C sim/ka49` in the repository's top directory, then there
`sim/ka49/obj/Vtb_ka49 +rom=FILE` (options: sim/ka49/tb_ka49.cpp). ROM images stay
outside the repository. `make -C sim/ka49 board` runs tests/ka49/board.s, which needs none:
option ROM, LED timing and serial interrupts as the ROM's self-tests use them.
`make -C sim/ka49 brk` runs tests/ka49/brk.s: breaks on line 3.
`make -C sim/ka49 bcache` runs tests/ka49/bcache.s: force hit. `make -C sim/bcache test all mutants`: tags, force hit
and check bits on the board alone, against the chip's code tables.
