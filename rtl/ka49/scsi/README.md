# SCSI for the KA49

A 53C94, its DMA with the map RAM, disks, a CD-ROM with audio, a tape and a floppy. Top: `ka49_scsi.sv`. Bench: `sim/scsi`.

## Interface

Everything on `clk` (50 MHz). Conventions of the board's README.

**Registers.** `go_chip`, `go_adr` or `go_map` for one clock; `we`, `a[14:2]`, `be`, `d` stand
until `ack`; `rdat` comes with `ack`. Always answers, also during `iorst`.

| Strobe | Addresses | |
|---|---|---|
| `go_chip` | 26000080-260000BF | register n at + 4n, byte lane 0, read back in all lanes |
| `go_adr` | 25C00000, 25C00004 | DMA address, direction |
| `go_map` | 27000000-27007FFF | map RAM |

**Resets.** `rst`: the CPU's. `iorst`: the board's IORESET, a level; resets the chip only.
Mounted images outlive both. `rst` and a bus reset put the CD's and the tape's block length back;
`iorst` and RESET CHIP do not: neither drives the bus's RST line. The sense goes with a bus reset,
ABORT and BUS DEVICE RESET, as SCSI-2 7.6 has it; ABORT and BUS DEVICE RESET clear only their own ID's.

**Requests.** `irq`: level, to INT_REQ 1. `map_err`: one clock, to INT_REQ 7.
`irq_gone`: one clock, the chip took back an interrupt nobody had read (chip reset, target let go); INT_REQ 1 falls with it.
That is a choice: whether the KA49 keeps the bit isn't known. VMS's boot driver, which polls the bit
right after a bus reset and a chip reset, would take the old one for the end of its first select.

**DMA.** `d_stb, d_we, d_adr[29:0], d_dat, d_sel, d_ack, d_err, d_rdat`: master 0 of `ka49_dma`.

**Images.** hps_io with `VDNUM` 8, `BLKSZ` 2, `WIDE` 1; `hps_bytes` makes bytes of its words.

| Signal | |
|---|---|
| `img_mounted[7:0]` | lane = SCSI ID |
| `img_size`, `img_readonly` | must stand for 16 clocks after `img_mounted`; hps_io leaves them |
| `sd_lba`, `sd_blk_cnt`, `sd_buff_din` | one each: connect to every lane; lane 4 has `cd_lba`, `cd_blk_cnt` |
| `sd_rd[7:0]`, `sd_wr[7:0]`, `sd_ack[7:0]` | per lane; a request stands until its ack |
| `sd_buff_addr[13:0]`, `sd_buff_dout`, `sd_buff_wr` | shared |

| ID | Lane | |
|---|---|---|
| 0-3 | 0-3 | disk; there only with an image |
| 4 | 4 | CD-ROM, read-only; there without a disc too |
| 5 | 5 | tape, TLZ06; there without a tape too |
| 6 | none | the controller |
| 7 | 7 | floppy, RX26; there without one too. The top level has it on slot 6 |

A mount of slot 7 arrives as `img_mounted` = 80 and nothing else: bit 7 is also the read-only
flag of the others. Its own flag is lost, so the NVRAM file is there: Main drops what is
written to a read-only one.
Slots 8 and 9 are signalled as slot 0 and cannot be used: none are left.

**The disks' blocks.** `dk_*`: 8 KB of DDR3, bursts of 16, a master of `vxt_ddr_arb`. `rst_pwr` is
the arbiter's reset: a burst under way must end.

```
 word 0           Main: the reply, the request it has served
      1           core: the request
      200h-3FFh   the data, up to 8 blocks

 core: a write's data, the request; reads the request back; sd_rd or sd_wr
 Main: moves the data; reply = request; sd_ack up and down, no words
 core: compares the reply; a read's data to the buffer
```

`DSK` in `CONF_STR` names the area. A Main that does not know it sends words, as for ID 4-7, and
the core takes them. The first write after that goes as words too. No reply and too few words:
Main was started anew, and the request is made again. A read's blocks that came
before are kept: DMA may be at them. The request carries a number, so
that the reply to an old one does not count.

**A new image** withdraws a request that Main has not taken; one that it has taken ends first,
with the old image. The command makes no more and ends with UNIT ATTENTION, 28; between
commands the next one gets that. An ID 0-3 without an image does not answer.

`guard`: `disk_held` rises when a disk read or written since `rst` gets another image or
none, and stands until `rst`. The board then answers no reference of the CPU; memory, DMA and
a transfer under way go on. FORMAT and VERIFY do not touch the image and do not count;
SYNCHRONIZE CACHE counts.

**The CD.** Main opens the disc, runs the audio commands and reads the sectors, by the
block numbers below. `CD4` in `CONF_STR` names the lane. `cd_lba`,
`cd_blk_cnt` are its own, as the player and a drive may ask at once. `dk_*` words 40000-5FFFF:
the audio waiting, 1 MB. `cd_l`, `cd_r`: signed, 44.1 kHz, each stands until the next.

```
 scsi.s     CDB, play, position, list --> block FFFF00
            sense, data, play, volumes <-- block FFFF10
 kmin_cdda  a play's sectors <-- blocks 800000 up --> DDR3 --> cd_l, cd_r
```

Main gets the audio commands, a page 0E of MODE SELECT, START STOP, and READ and READ CAPACITY
where the disc has no data. A Main that does not know this answers zeros: the audio commands
then end with ILLEGAL REQUEST, 20, the reads with 21, the others GOOD. A cue sheet or CHD
below 2048 bytes is there a disc without data.

The ROM takes the controller's ID from NVRAM 2F, bits <2:0>; its default is 6. With 0 there it
does not see a disk on ID 0. With 7 there the floppy is in the way.

## Images

| Drive | Image |
|---|---|
| Disk | raw, 512-byte blocks |
| CD | ISO; with a Main that knows CDs also CUE with its files, CHD, and BIN of 2352 bytes a sector |
| Tape | SIMH `.tap`: records and marks |
| Floppy | raw: 2.88 MB, 1.44 MB; 720 KB read-only |

- An image never grows. For a blank tape make a file of the size wanted with an end mark in
  front; zeros alone read as file marks, 14 us each:
  `dd if=/dev/zero of=blank.tap bs=1M count=100 conv=fsync` and then
  `printf '\377\377\377\377' | dd of=blank.tap conv=notrunc,fsync`.
  Each write puts an end mark after itself. The last 256 KB give the early warning.
- Write an empty disk image in full too: `dd if=/dev/zero of=disk0.img bs=1M count=700 conv=fsync`.
  After `truncate`, the first write far inside it makes the card's exFAT fill all before it
  with zeros; Main stands still meanwhile (467 MB: 23 s) and OpenVMS takes the disk offline.

## Drives and OpenVMS

OpenVMS 7.3 knows these drives by name: RZ58, RRD42, RX26, TLZ06. The TLZ06
rather than the TZK10: a cartridge like the TZK10's has blocks of 512 bytes only and
writes only at its end; a `.tap` file, like the TLZ06, holds records of any length.
Tape and floppy also know the commands that VMS does not use, such as LOCATE.
What a drive does not know ends in ILLEGAL REQUEST, 20: REASSIGN BLOCKS, READ DEFECT DATA,
COPY, RECEIVE DIAGNOSTIC RESULTS. So does MODE SENSE for a page it
lacks, with 24: VMS asks for pages 3, 4, 5 and 8 and takes the unit offline if an answer
has no page. INQUIRY offers no tagged queuing.

## How it works

```
 CPU -- chip registers, FIFO -+                    +- sd_* -- images
        (data RAM)            |                    |
                          scsi_cpu ---- buffer, 2 x 4 KB
                          (scsi.s)                 |
 CPU -- map, address ----- scsi_dma ---------------+
                              |
                           memory
```

- `scsi_cpu.sv`: an 8-bit accumulator machine, 25 M instructions/s. Its program plays the
  chip's sequencer and the drives, so there is no SCSI bus inside.
- `ka49_scsi.sv`: chip registers, transfer counter, buffer, image requests. Data move
  between buffer and memory in hardware, a block at a go.
- `../kmin/kmin_cdda.sv`: the player. `../kmin/ddr_share.sv`: its words and the disks'
  bursts on one port.
- `scsi_dma.sv`: map, address counter, a longword of packing.
- `scsi.s`, `asm.py`: the program. `make -C sim/scsi fw` writes `scsi-prog.hex` and
  `scsi-data.hex`, which are read from the top directory at synthesis and in simulation.

Reads fetch 8 blocks ahead within a command and send each block as it arrives. Writes fill
one half of the buffer while the other goes out; status comes when Main has everything.

Main's writer puts a disk's blocks on the card up to half a second later, so a power cut can
lose writes that ended with GOOD. SYNCHRONIZE CACHE, and a WRITE (10) with FUA after its data,
send Main a flush: `kmin_scsi_ddr.sv` has the request. They end once Main has everything on the
card. A write that failed there since the last flush gives MEDIUM ERROR, 0C, also if the flush
that heard of it was given up. A CD, the tape and the floppy have no flush.

Errors of Main, for the disks:

| Main could not | Told by | Sense |
|---|---|---|
| read | that READ, after the blocks before the error | 70, 03, 11 |
| write, found later | the next READ or WRITE, which is not done | 71 (deferred), 03, 0C |
| write, found by a flush | SYNCHRONIZE CACHE, WRITE with FUA | 70, 03, 0C |

A write error is acknowledged to Main with the disk's next request, once the initiator has taken the
status. Until then, and after a reset, Main tells it again. The core asks a disk's Main for these
replies until it answers such a request with words; it asks again after a reset and a mount. A flush
answered with words goes once more, without asking. Words again mean a Main without a flush, which
writes straight to the card: GOOD.

**READ LONG and WRITE LONG**, disks only, one block, 512 bytes; length 0 is GOOD without data, any other
ends with 24. OpenVMS tries lengths from 0 up until one gives 512 bytes, and marks a block as
bad by writing it back inverted. A real drive's ECC is then wrong; here Main keeps a list of such blocks.

| | Request | Raised as | Main |
|---|---|---|---|
| READ LONG | read, with bit 43 | `sd_rd` | gives the block, bad or not |
| WRITE LONG | flush, with bit 43, the block's number and its data (bit 44) | `sd_rd` | writes it and marks it as bad if it changes; E5h: neither done |

READ of a bad block gets E5h, so 03, 11. A write makes it good again. A Main that does not know the
bit sees a read, for which it has nothing to store, and sends words. WRITE LONG then ends with 03, 0C, as
after E5h; READ LONG is made again as a READ. Such words do not end the error replies.

A driver may give a command up while Main is busy; OpenVMS does so after 4 s, without a
reset. So that nothing old reaches its memory later:

- A request that has stood for 2.7 s ends a data phase, also a FUA write's while it is flushed: the
  target leaves the bus, INTR 20. SYNCHRONIZE CACHE has no data to protect and keeps waiting.
  A command that finds such a request ends with status BUSY.
- A select while a target is still connected makes that target let go, its interrupt with it,
  and is carried out. A real 53C94 calls it illegal, but a real drive would have disconnected.
- Not while the INTR 18 of the select before is unread: nobody has given that one up. The new select
  is lost, a gross error, as when it follows a FLUSH FIFO on a real one.
- After the target has left, INTR 20 stays to be read and a select waits for that, as with a real
  one. FLUSH FIFO never waits: the bytes of the select follow it.
- The request itself stays, with its blocks and its half of the buffer. New commands wait for its end.

An interrupt that ends a transfer comes after its last byte is in memory. A map error
(entry not valid, bad parity, no memory there) pulses `map_err` and stops the command
without an interrupt: the driver resets the chip.

## Gaps

- Targets never disconnect and reselect, so a slow image holds the bus. Requests for synchronous transfer are ignored, so all is asynchronous.
- A selection timeout comes at once instead of after the time set.
- Disks above 8 GB show 8 GB; an image of 1 TB or more can show a wrong size.
- The tape has one density, no setmarks, no partitions and no compression.
- The floppy's format takes no list of defects.
- The sub-channel has no catalog number or ISRC.
- READ LONG and WRITE LONG have no bytes of ECC. A wrong length gives sense 24 without the difference.
- VERIFY looks at the range only, not for bad blocks.
- A READ that meets a bad block gives the requests of 8 blocks before it, not each block before it, and no block number.

## Tests

`make -C sim/scsi O=DIR test SEEDS=n N=n`: chip registers and FIFO, then random commands,
sizes, odd addresses, map entries, stalls, aborts, resets and commands given up while the host stands still, against a model of memory and
images (a write cut off leaves each block old or new), `.tap` tapes, ISO, BIN, CUE and CHD
through Main's own code or without it, an image changed at every stage of
a command, `longs.h`, READ LONG and WRITE LONG, `senses.h`, what ends a command's sense, an interrupt read blind and the block lengths after each reset, `swaps.h`, Main's errors, `errors.h`, the CD's sound sample by sample; a RAM entry read while it is written gives noise. `sim/scsi/mutants.py DIR` plants
bugs and fails if one passes. `bootdrv.h`, also in the full bench: VMS's polled boot driver after a
shutdown, at several speeds. All that the OpenVMS drivers send goes to every drive.

`make -C sim/scsi full SEEDS=n FN=n`: the whole way between Main's file and the CPU: Main's order
of work and its buffer, `hps_io`, SCSI, the DMA arbiter with a second master, `l2_cache`, the
SDRAM controller and chip, with CPU and second master at work around and between the data.
The disks go through DDR3 or as words (`+main=`: 0 words, 1 DDR3, 2 changing), with the picture and
another master on its arbiter; Main goes away in mid-request. `+perf` gives MB/s.
Disks up to 734 MB, images changed at any moment, resets in mid-write. `sim/scsi/mutants_full.py
DIR [NUMBER...]` plants its bugs.
