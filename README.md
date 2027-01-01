# VAXstation 4000/96 for [MiSTer](https://github.com/MiSTer-devel/Main_MiSTer/wiki)

The DEC VAXstation 4000 Model 96 (1995): KA49 board, NVAX CPU at 100 MHz. It
runs DEC's console ROM and OpenVMS VAX 7.3. Target: DE10-Nano with an SDRAM
module.

<table>
<tr><td width="50%" align="center"><img src="docs/img/vms-decwindows.png" alt="DECwindows on the LCSPX, 1280x1024: Paint, Calculator and a task manager"><br><sub>DECwindows on the LCSPX, 1280x1024: Paint, Calculator and a task manager</sub></td><td width="50%" align="center"><img src="docs/img/vms-boot.png" alt="OpenVMS VAX 7.3 starting"><br><sub>OpenVMS VAX 7.3 starting</sub></td></tr>
</table>

- CPU: all VAX instructions with F, D, G and H floating point, memory
  management, 64 KB second-level cache. A pipeline at 100 MHz runs the common
  instructions, a microcoded CPU at 50 MHz the rest.
- Memory: 16, 32, 64 or 128 MB, as far as the SDRAM module goes.
- LCSPX graphics, 1280 x 1024 in 256 colors, with its drawing engine.
- SCSI (53C94): four disks, CD-ROM with audio, tape, floppy.
- Ethernet (SGEC), bridged to a network interface of the MiSTer.
- Sound (Am79C30A), LK401 keyboard with click and bell, mouse.
- Four serial lines: keyboard, mouse, modem port on the network through
  `vt-netd`, and the console line on the MiSTer's UART.
- Clock with NVRAM, kept in a file and set from the MiSTer's clock.

ROMs and software are not included.

This is a beta release.

## Installation

Copy `releases/VAXstation4000_*.rbf` to `_Computer/` and these files to
`games/VAXstation4000/`:

| File | | Size |
|---|---|---|
| `boot0.rom` | KA49 console ROM, V1.4 | 524,288 bytes |
| `boot1.rom` | LCSPX option ROM, a longword for each of its 16-bit words | 262,144 bytes |
| `boot2.rom` | LK401 keyboard ROM, 23-LK401 | 4,096 bytes |
| `ka49.nvr` | NVRAM, see below | 512 bytes, no other size is taken |

The ROMs load when the core starts. Without `boot0.rom` the CPU does not start;
without `boot1.rom` or `boot2.rom` the console falls back to the serial line.

Another version of a ROM can be picked on the menu's BIOS page. The pick resets
the machine and is used at every start in place of the boot file; Backspace in
the file list takes it back, from the next start of the core.

This writes an NVRAM with the console's signature and the SCSI controller's
ID, 6:

    python3 -c "b=bytearray(512); b[0:5]=b'DS12\1'; b[74]=0x20; b[75]=6; b[98:102]=b'\x55\xaa\x33\x0f'; b[111]=6; open('ka49.nvr','wb').write(b)"

Mount it under NVRAM in the menu. `SET BOOT` and the other console settings are
kept in it.

## Media

| Menu entry | Files | |
|---|---|---|
| SCSI 0-3 disk | `.img`, `.hda`, `.raw` | plain image below 1 TB, 512-byte blocks; shown as RZ58; above 8 GB it shows 8 GB |
| SCSI 4 CD-ROM | `.iso`, `.img`, `.bin`, `.cue`, `.chd` | read-only, RRD42 |
| SCSI 5 tape | `.tap` | SIMH format, TLZ06 |
| SCSI 7 floppy | `.img`, `.dsk`, `.ima` | RX26: 2.88 and 1.44 MB; 720 KB read-only |
| NVRAM | `.nvr` | |

- A file without write permission is a write-protected disk, tape or floppy; an
  NVRAM like that is read, but changes are not saved. System, Floppy:
  Protected counts from the next mount.
- An image never grows. Write an empty disk in full:
  `dd if=/dev/zero of=disk0.img bs=1M count=700 conv=fsync`. In an image made
  with `truncate` the first write far inside stops the MiSTer while the card fills
  the gap, and OpenVMS takes the disk offline.
- A blank tape is a file of the size wanted with an end mark in front:
  `dd if=/dev/zero of=blank.tap bs=1M count=100 conv=fsync`, then
  `printf '\377\377\377\377' | dd of=blank.tap conv=notrunc,fsync`.
- Disk writes reach the card up to half a second later: shut OpenVMS down
  before you switch off.
- If the card is full or fails, a message shows on the screen and OpenVMS gets
  an error for every further write to that disk; reading goes on.
  Card full: make room and the waiting data is written; if OpenVMS has locked
  the volume, DISMOUNT and MOUNT it. After any other error eject the image and
  check it. OpenVMS may not report the last half second of writes before the
  error, so heed the message even if a program reported success.
- OpenVMS volume shadowing can mark a block of a disk as bad. The image cannot
  hold that, so a small file appears next to it: `disk0.img.meta` for
  `disk0.img`. Copy, move and rename the two together. Without it bad blocks read
  as good ones, with wrong data. With an image it does not belong to it does no harm.
- **Disk swap guard**, On at first: another image for a disk 0-3 that was read
  or written since the reset, or its eject, stops the CPU until Reset. What had
  not yet been written then is missing on the old image, as if its cable had
  been pulled. Off: the swap counts at once. With either setting a command
  under way ends with an error, and none of its data goes to the new image.
  CD, tape and floppy may always be changed.

## First start

Set Console: Display, Self-test: Short, mount `ka49.nvr`, then
Reset. The ROM stops at `>>>`, or shows `85 RESTART SYS` and boots: the device of
`SET BOOT`, without one the network (`-EZA0`). System, Halt then brings `>>>`.
`SHOW CONFIG` shows the ROM's version, `KA49-A V1.4`, the Ethernet address and
the memory.

- `SHOW DEVICE` lists the drives, `BOOT DKA400` starts the CD, `BOOT DKA0` the
  first disk.
- System, Halt stops the CPU at `>>>` (`?02 EXT HLT`); `CONTINUE` goes on.
- Memory, Console, Model and Self-test count from the next Reset.
- OpenVMS uses no more memory than AUTOGEN found at its installation. After
  adding some run `@SYS$UPDATE:AUTOGEN GETDATA REBOOT`, or by hand
  `B/R5:1 DKA0`, `SET PHYSICALPAGES 262144` (128 MB), `CONTINUE`.
- Model: the CPU stands still for one clock of six (90A) or two of seven (90).
  The ROM measures the speed, and OpenVMS shows the model the ROM found. For
  that a read of the interval timer takes 44 CPU clocks longer than the pipeline
  needs, a figure derived from the ROM's limits. Devices keep their speed.
- Self-test: Full plays loud test tones; Beeper volume does not lower them.
- Self-test: Full takes about a minute, with a progress bar. After an error in
  any of its tests the ROM stops at `>>>` and does not boot by itself.
- OpenVMS with a picture needs Console: Display, or Console: Serial port with
  Self-test: Full. With Serial port and Short the ROM leaves out the graphics board
  and the display server ends without a message.
- With Console: Display, the display server takes the screen once you log out of
  the console. Ctrl+F2 switches between the two. The console then only shows
  messages; to log in there again, stop the server first.

**Serial console** (Console: Serial port): 9600 baud, 8N1, on `/dev/ttyS1` in the
MiSTer's Linux, with the OSD's UART connection at None:

    stty -F /dev/ttyS1 9600 raw -echo; cat /dev/ttyS1

A break on the line does the same as Halt.

## Menu

Model, Memory and Network interface are on the main page, with NVRAM, the disks
at ID 0 and 1, the CD-ROM and the tape. The disks at ID 2 and 3 and the floppy
are under More SCSI devices.

Model, Memory, Console and Self-test change at the next reset. Until then Reset
reads Apply and reset; putting the old choice back undoes that. Use it after a
change of Network interface too: the line changes at once, the machine's address
only with the reset.

| Item | Choices |
|---|---|
| Model | 96, 90A or 90: the CPU at 100, 83 or 71 MHz |
| Memory | 128 (default), 64, 32, 16 MB, at most what the SDRAM module holds; 32 MB if MiSTer does not know the module |
| Network interface | Off, eth0, eth1, wlan0, tap0, macvlan |

System:

| Item | Choices |
|---|---|
| Console | Display and keyboard, or Serial port |
| Modem port | Off, Network; gray until `vt-netd` answers |
| Net lines | what the modem port is on the network: Raw, Raw+TCP, Dial-out, Answer; see Modem port |
| Time zone | the zone of the MiSTer's clock, taken off to give the machine UTC; As-is leaves it |
| Disk swap guard | On, Off |
| Floppy | Writable, Protected |
| Self-test | Short, Full |
| Halt | stops the CPU at `>>>` |

Audio & Video:

| Item | Choices |
|---|---|
| Aspect ratio | Original (5:4), Full Screen, custom |
| Scale | for Original: Normal fills the height; V-Integer shows 1280 x 1024 pixel for pixel where it fits, as at 1080p |
| Direct video | 72, 66 Hz; shown only with direct video; experimental |
| Keyboard LEDs | On draws the LK401's four lights on the screen: Hold, Lock, Compose, Wait |
| Beeper volume | the keyboard's click and bell: Normal, Low (-12 dB), Off, High (+6 dB) |
| CD audio volume | -12, -6, 0, -18 dB |

BIOS: another version of each of the three ROMs.

## Keyboard and mouse

Each PC key presses the LK401 key with the same legend (US layout). The others:

| PC key | LK401 |
|---|---|
| Esc | F11 (ESC) |
| Home, Insert, Delete | Find, Insert Here, Remove |
| End, Page Up, Page Down | Select, Prev, Next |
| Print Screen | Help |
| Pause | Do |
| Alt | Compose |
| Windows | Alt Function |
| Right Ctrl + F3, F4, F7-F10 | F13, F14, F17-F20 |
| F12, Menu | the MiSTer menu |
| Num Lock, keypad / * - | PF1-PF4 |
| Keypad +, Scroll Lock | keypad comma, minus |

Gray labels are the PC keys, black the LK401 keys they press:

![PC keyboard to LK401](docs/img/keymap-lk401.png)

Lock, Compose and Hold Screen light the PC keyboard's Caps, Num and Scroll
Lock. The mouse is a VSXXX-AA with three buttons.

## Display

1280 x 1024. Through the scaler the picture has 65.7 Hz and the machine sees
the 66 Hz monitor. Experimental: with `direct_video=1` the core sends the board's own timing,
70.2 kHz at 66 Hz or 77.1 kHz at 72 Hz (pixel clock 119 or 131 MHz).

## Network

Off at first; the Ethernet chip is there all the same. The machine's address is
08-00-2B and the last three bytes of the address the MiSTer uses, taken at the
core's start: with Network interface on, the CPU waits up to 3 s for it. After it is
turned on or changed, use Apply and reset.

## Modem port

Line 2 of the serial controller, `TTA2` in OpenVMS. It needs `vt-netd`, a program
of the DEC_VT core, running on the MiSTer; until it answers, the two menu items are
gray. Nothing in this core starts it:

- Install: unzip `vt-netd_<date>.zip` from DEC_VT's releases folder into
  `/media/fat/`, then on the MiSTer `sh /media/fat/vt-netd/install.sh`.
- Start: MiSTer menu, Scripts, `vt-netd`. Run it again to stop it. It runs until
  then or until the MiSTer restarts.

Modem port: Network connects the line under the name `vax0`, Net
lines picks how:

| Net lines | |
|---|---|
| Raw | a terminal device in the MiSTer's Linux, `/run/mister-serial/vax0` |
| Raw+TCP | the same, and a plain TCP connection to port 2300 |
| Dial-out | a Hayes modem: `ATDT host:port` |
| Answer | a telnet login on TCP port 2300 |

- **Answer and Raw+TCP open the port to the whole LAN without encryption**, the
  password included. `vt-netd --bind 127.0.0.1` keeps it to the MiSTer, for an
  SSH tunnel.
- The speed and the format are what the software sets, 50 to 19200 baud.
- The machine sees carrier, DSR, CTS and ring, and `vt-netd` its DTR and RTS. In
  Answer mode a call raises carrier and DSR, and DTR going off ends it.
- Dial-out: anything sent before `CONNECT` ends the dial, also the line feed
  after a `WRITE` in DCL.
- A Reset ends every call.
- With the port off, or without `vt-netd`, all modem signals read as on.

## If the screen stays black

| Seen | Try |
|---|---|
| nothing at all, with direct video | Direct video: 66 Hz, or direct video off |
| nothing at all | `boot0.rom`: 524,288 bytes, in `games/VAXstation4000` |
| still nothing | Console: Serial port and Apply and reset; the ROM's messages come on the serial line, then `SHOW ERROR`, `TEST 2` |
| nothing on the serial line either | Memory: 16 MB, or another SDRAM module |
| `>>>` only on the serial line | `boot1.rom` or `boot2.rom` is missing |

## Limitations

- HDMI: the output's timing is short by 0.075 ns in the worst case, a cold chip.
  Should the picture flicker or drop out, please report it.
- Second-level cache: no ECC errors are detected, corrected or reported. Tags
  written by software make no hits, except that with force hit every reference
  hits. Data check bits written by software count with force hit only. The
  size setting is ignored, the test functions always use 256 KB.
- A new Time zone, or an NVRAM file mounted from the menu, sets the clock to the
  time at which the core was loaded. Load the core again after it.
- Memory: no ECC, and switching a memory bank off has no effect.
- No TURBOchannel option, no DSW21, no SPXg.
- Modem port: only through `vt-netd`, not on the MiSTer's UART. The loopback and
  rate selector outputs lead nowhere, so the ROM's modem test, which wants a
  loopback plug and runs with DIAGENV 2 and 3 only, fails.
- SCSI: targets never disconnect and transfers are asynchronous, so a slow
  image holds the bus. READ LONG and WRITE LONG, with which volume shadowing
  marks bad blocks, take 512 bytes only: there is no ECC. WRITE LONG needs a
  Main that keeps the marks and fails with any other. VERIFY does not see
  bad blocks.
  The tape has one density, no setmarks, no partitions and no compression.
- Ethernet: no watchdog timers and no boot message. With the receive list used
  up, frames wait where the chip drops and counts them.
- wlan0: the machine has an address of its own, and an access point takes only
  the card's.
- Sound: the Am79C30A's audio part; no ISDN line. No recording: programs record
  silence.
- 72 Hz only with direct video.

## Building

Quartus Prime Lite 17.0.2: open `VAXstation4000.qpf` and compile; sources are
in `files.qip`. The generated files are in the repository. To make them again:

    make -C sim/ka49 ucode          # microcode ROMs, rtl/uc-*
    make -B -C sim/scsi fw          # the SCSI program
    make -C sim/snd gen             # the sound tables
    make -C sim/fast gen            # the pipeline's decode tables
    python3 rtl/cpu/join/gen_ops.py # what the pipeline runs

The benches need Verilator:

    make -C sim/cache; make -C sim/gfx
    make -C sim/fast core
    make -C sim/ka49 board brk
    make -C sim/scsi test           # the same in sim/net, snd, dz, ddr, modem, nvram, ovl
    make -C sim/emu lint; make -C sim/emu
    make -C sim/join bench && python3 tests/mmu/run.py

`sim/emu/obj/Vtb_emu` starts the top with the ROMs. `run.py` runs each program on
the RTL and on open-simh's `vax8600` (`REFSIM`), and compares.

    rtl/cpu/micro   microcoded CPU
    rtl/cpu/fast    pipeline
    rtl/cpu/join    the pair, MMU, work split
    rtl/cpu/cache   second-level cache, SDRAM controller
    rtl/ka49        the board; each device's README says how it works
    rtl/vxt, ctl, mcs51, lk201   keyboard, mouse, serial parts
    rtl/mister      NVRAM file, LED code and keyboard lights, HPS bytes, a serial line on the network
    sys/            Template_MiSTer, unchanged
    sim/            one bench for each of these
    tests/          VAX test programs
    tools/          assembler, trace reader

## License and credits

GPL-3 (`LICENSE`) for the core as a whole and for files without a notice of
their own, except those from r-vax and its port below: BSD 2-Clause.

- The microcoded CPU is [r-vax](https://github.com/ragge0/dec_vax) by Anders
  Magnusson, BSD 2-Clause (`rtl/cpu/micro/LICENSE.r-vax`), changed for this
  core.
- Its MMU, floating point, decimal, compatibility mode and 8600 console units,
  `rtl/ctl/vax_uart.v`, `rtl/ka49/gfx/vxt_pixclk.v`, the bench in `sim/micro`,
  most test programs in `tests/mmu` and the assembler in `tools` come from the
  [MiSTer port of r-vax](https://github.com/Maverick-Shark/dec_vax), BSD
  2-Clause. Akio Itoh's fixes of REMQUE and of the interrupt level and the tests
  `t69`-`t82` came with it.
- Graphics engine, Bt459, SGEC, keyboard, mouse and DDR3 arbiter: from the
  VXT 2000 core. The drawing engine's register sequencing and FIFOs follow the
  SPX model in [open-simh](https://github.com/open-simh/simh) by Matt Burke.
- LK401, its 8051 and its lights on the screen (`rtl/lk201`, `rtl/mcs51`): from
  the DEC VT core, GPL-3 or later; `lk_led_ovl.sv` is commit 3db37e9's but for a
  comment.
- Serial lines, clock, CD audio and the disks' DDR3 path (`rtl/ka49/kmin`):
  from the DECstation core.
- The serial ring and its pin UART (`rtl/mister/serial/mstr_*.sv`) and the bench
  `sim/modem/tb_ring.sv`: from the MiSTer VT420 core, MIT
  (`rtl/mister/serial/LICENSE`).
- The files from the VXT 2000, DEC VT, DECstation and VT420 cores and from the
  port of r-vax were changed for this core in December 2026.
- `sys/`: [Template_MiSTer](https://github.com/MiSTer-devel/Template_MiSTer)
  by Sorgelig and the MiSTer contributors, GPL-2 or later, some files GPL-3 or
  later.
- `sim/fast/perf/dhry40.s` follows Dhrystone 2.1 by Reinhold Weicker.

## AI disclosure

This core was developed with AI assistance (Claude, by Anthropic): writing and
reviewing the RTL, simulation benches and documentation, analyzing the original
software, and running the hardware tests. Hardware results were checked on a
real DE10-Nano.
