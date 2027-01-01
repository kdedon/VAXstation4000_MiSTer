# Ethernet (SGEC) of the KA49

```
 registers 20008000-2000803F --+                     +-- frame ring in DDRAM -- MiSTer Main
                               +-- vxt_sgec -- bytes -- vxt_netring
 DMA slot 1 of ka49_dma -------+
```

`ka49_net.v` is the block. Registers answer at once: `rdat` is
combinational and valid with `go`. `irq` is a level (IPL 14), `vec` the vector
from CSR0. DMA is in longwords. The ring starts at DDRAM word 0608_0000; its
protocol is in the header of `vxt_netring.v`.

- `iface`: 0 off, 1 eth0, 2 eth1, 3 wlan0, 4 tap0, 5 macvlan. Off: frames sent are
  dropped, loopback works.
- `mac`: the station address, `mac_ok` once it is settled. `main_mac` is the address
  Main uses on the host; with some interfaces the machine must take it as its own,
  before the CPU starts.
- `rst` CPU reset, `iorst` the board's IORESET, `rst_pwr` power-up (ring only).

## Compared with the VXT 2000's

- The next receive descriptor is read after each frame: the process is suspended as
  soon as the list is used up, and CSR3 can be written again.
- TI of a frame comes with the look at the next descriptor, one interrupt with that of
  the end of the list.
- Buffers behind a vector of PTEs (VA with VT, a physical PTE address), as VMS
  gives them; TN when a PTE is not valid. Diagnostic descriptors are closed unread.
  Revision 3. RDES0<BO>. Inverse filtering.
- 16 filter entries; the hash table is in the same RAM.
- A DMA error stops both processes and sets CSR5<ME>.
- FIFOs of 2048 bytes.
- The missed frame count leaves out frames for other stations, and counts one
  lost in the clock of the read.
- A reset drops the part of a frame the ring has taken.

## What VMS does with it

OpenVMS 7.3's driver does this:

- Start: reset, wait for ID; revision 3 or 4: a code patch by a diagnostic descriptor
  and CSR14 in mode 3, stop, then CSR3, 4, 7, 9 and CSR6 (IE, ST, DC, the machine's
  burst limit). Below 3 it stops the system.
- Receive: 64 buffers of 1514 bytes, transmit: 8 descriptors, one or two per frame, IC on
  the last. All with VA and VT and a physical PTE address.
- Setup frames: physical buffer, 16 addresses or the hash table. Receive is stopped for them
  when the address mode changes.
- Interrupts: TI, RI, RU, RW; ME or TW restart the chip.

## Missing

- System virtual PTE addresses (VA without VT, through CSR7): ended with TN. VMS sets
  CSR7 but gives no such descriptor.
- Watchdogs, boot message.
- With the receive list used up, frames from the line wait (one in the FIFO, eight in the
  ring) where the chip drops and counts them. What Main drops with the ring full
  is not counted. In loopback they are lost and counted.
- RDES0<OF> is never set.
- A chain descriptor that points to itself is followed without end.

## Test

`sim/net`: `make test`, `mutants.py DIR`. Random descriptor lists, both
loopbacks, resets inside frames and DMA, lists used up, bursts, memory errors, PTE
errors, a one-buffer driver, the start sequence of VMS; every frame, status and all of memory compared.
