; The 53C94's sequencer and the SCSI targets, for scsi_cpu.
;
; main waits for a command and runs it to its interrupt (fin). A command that
; waits for anything calls poll, which takes the next one the CPU writes: a
; reset is done at once and never returns, another command waits in Q.
;
; Targets have no life of their own. PH is the bus phase; the command that
; moves the last byte of a phase works out the next (setph).

; ------------------------------------------------------------ ports
TCL    = 1
TCH    = 2
CTL    = 3		; 1 DMA, 2 pad, 4 run, 8 to the CPU, 10 flush, 20 a byte wanted
MISC   = 4		; 1 set INT, 2 command taken, 4 empty the FIFO, 8 clear INT and gross error, 10 gross error
BPL    = 5		; buffer pointer; the low half clears wrap
BPH    = 6
BUF    = 7
DMAB   = 8
LBA0   = 9
LBA1   = 10
LBA2   = 11
CNT    = 12
SD     = 13		; 80 write, 40 half, 20 flush, 10 an error told, 8 long, ID
CDRST  = 14		; the CD was reset: its play ends; clears iPLAY 10
CDST   = 26		; byte 10 of Main's reply, the play
CDVOL  = 28		; bytes 12-15, channels and volumes
X      = 0
iBLKS  = 0		; blocks of the request under way that have come in
iBUF   = 1
iDMA   = 2
iPLAY  = 3		; 80 a request has stood too long, 40 a write of Main's failed, 20 the last request was not done, 10 the machine was reset, 8 the CD was reset since the last reply, the play it has
iPOS0  = 4		; sectors of it played
iPOS1  = 6
iPOS2  = 7
iSHR   = 5		; A shifted right, the carry above it

; ------------------------------------------------------------ chip registers
rTCL   = $00
rTCH   = $01
rCMD   = $03
rDID   = $04
rCF1   = $08
rCF2   = $0B
rCF3   = $0C
wCMD   = $13
rSTAT  = $14
rINTR  = $15
rSTEP  = $16
rFFL   = $17
FIFO0  = $20

; ------------------------------------------------------------ mounted images
SZ0    = $40		; per ID, 4 apart: size in blocks, rounded down; flags
SZ1    = $41
SZ2    = $42
FLG    = $43		; 80 new, 40 read-only, 1 size <8>
SZL    = $F0		; per ID: size <7:0>

; ------------------------------------------------------------ variables
	.data $60
CDB:	.res 12
CDBN:	.res 1
CLEN:	.res 1
Q:	.res 1		; the command waiting, 0 none
C:	.res 1		; the command running
CC:	.res 1		; without the DMA bit
CTLB:	.res 1		; CTL between transfers
CON:	.res 1		; connected
PH:	.res 1		; 0 data out, 1 data in, 2 command, 3 status, 6, 7 messages, 8 free
RPH:	.res 1		; the phase after message out
ATN:	.res 1
IV:	.res 1		; what the command will interrupt with
SV:	.res 1		; and the step
TCF:	.res 1		; terminal count, 10
ID:	.res 1
IDX:	.res 1		; ID x 4
LUN:	.res 1
	.data $80
HF:	.res 1		; blocks in each half of the buffer (second at C0), 0 free
MX:	.res 1		; bytes left of a long message, FF its length comes next
SC:	.res 1		; message bytes left in a selection
STS:	.res 1
DK:	.res 1		; data phase: 0 reply, 1 read, 2 write, 3 parameters
NB:	.res 1		; the buffer pointer needs its next block
TH:	.res 1		; half on the bus side, 0 or 40
FB:	.res 1		; block in it
RH:	.res 1		; half for the next request
SF:	.res 1		; a write is on its way
BN:	.res 1		; blocks the bus will put in its half
IC:	.res 1		; blocks of the request
LB:	.res 4
RN:	.res 3		; blocks not requested, or not taken from the bus
T:	.res 4
AL:	.res 1		; allocation length
L:	.res 1		; reply length
RB:	.res 1		; its start in the block
S:	.res 1		; bytes to copy
P:	.res 1		; mode page
PX:	.res 1
B:	.res 1		; a byte in passing
D10:	.res 1		; a 10-byte MODE command
BS2K:	.res 1		; the CD's block size is 2048
	.data $A0
HBP:	.byte 0		; buffer address <15:8> of each half
TK:	.res 1		; what MISC has to do for the command taken
	.data $E0
	.byte HALF
	.data $A8
SKEY:	.res 8		; sense per ID
	.data $B0
SASC:	.res 8
	.data $B8
UB:	.res 8		; per ID: was reset by a message
	.data $C8
TYP:	.byte 0, 0, 0, 0, 5, 1, $FF, 2	; per ID: 0 disk, 5 CD, 1 tape, 2 floppy, FF none
	.data $D0
FST:	.byte 0, $20, $40, $60, $80

; ------------------------------------------------------------ tables
	.data $100
TAB:
; mode pages: code, length, the rest; 0 ends
PDISK:	.byte $01, 10, $24, 0, 0, 0, 0, 0, 0, 0, 0, 0
	.byte $03, 22, 0, 1, 0, 0, 0, 0, 0, 0, 0, 32, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	.byte $04, 22, 0
PCYL:	.byte 0, 0, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, $0E, $10, 0, 0
	.byte 0
PCD:	.byte $01, 10, $24, 0, 0, 0, 0, 0, 0, 0, 0, 0
	.byte $0E, 14, $04, 0, 0, 0, 0, 0
PVOL:	.byte 1, $FF, 2, $FF, 0, 0, 0, 0
	.byte 0
PTAPE:	.byte $01, 10, 0, 3, 0, 0, 0, 0, 3, 0, 0, 0
	.byte $02, 14, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	.byte $10, 14, 0, 0, $80, $80, 0, 0, $40, 0, $10, 0, 0, 0, 0, 0
	.byte 0
PFLOP:	.byte $01, 10, $24, 3, 0, 0, 0, 0, 0, 0, 0, 0
	.byte $03, 22, 0, 1, 0, 0, 0, 0, 0, 0, 0
PF3S:	.byte 18, 2, 0, 0, 1, 0, 0, 0, 0, $A0, 0, 0, 0
	.byte $05, 30
PF5R:	.byte 1, $F4, 2
PF5S:	.byte 18, 2, 0, 0, 80, 0, 0, 0, 0, 0, 30, 1, 0, 150, 5, 20, 0, 0, 0, 0, 0, 0, 0, 1, $2C, 0, 0
	.byte 0
	.data $4A0			; per ID: its page list, its INQUIRY data
PIX:	.byte PDISK-TAB, PDISK-TAB, PDISK-TAB, PDISK-TAB, PCD-TAB, PTAPE-TAB, 0, PFLOP-TAB
	.data $4A8
IIX:	.byte 0, 0, 0, 0, 36, 72, 0, 108
	.data $500
INQ:	.byte $00, $00, 2, 2, 31, 0, 0, 0, "DEC     RZ58     (C) DEC2000"
	.byte $05, $80, 2, 2, 31, 0, 0, 0, "DEC     RRD42   (C) DEC 4.5d"
	.byte $01, $80, 2, 2, 31, 0, 0, 0, "DEC     TLZ06     (C)DEC0491"
	.byte $00, $80, 2, 2, 31, 0, 0, 0, "DEC     RX26     (C) DEC0054"

; ------------------------------------------------------------ byte streams
; A tape's records lie anywhere in the image. POS is a
; byte of it; the window, half 1 of the buffer, holds the 8 blocks from WLB on
	.data $400
POS:	.res 4
N:	.res 3		; bytes left of the piece for the bus, less one
NS:	.res 2
WB:	.res 3		; the block POS is in
WLB:	.res 3
WI:	.res 1		; WB - WLB
WVD:	.res 1		; whose window it is, ID + 8; 0 none
WDF:	.res 1		; written, not in the image yet
WDL:	.res 1		; the last block written
WBK:	.res 1		; going backwards
WWR:	.res 1		; writing on: a new window's old bytes do not count
TM:	.res 1		; the data phase: 0 whole blocks, 1 tape read, 2 tape write, 4 Main's reply
TGO:	.res 1		; in the data phase already
GI:	.res 1
PV:	.res 2
; the tape
TP:	.res 4		; position: where the next object starts
TE:	.res 4		; end of the image
TQ:	.res 4		; after the object
TBN:	.res 3		; objects before the position
TBS:	.res 3		; block length, 0 variable
TC:	.res 3		; count still to do
RL:	.res 3		; record length
HK:	.res 1		; object: 0 record, 1 mark, 2 end of data (or of the tape), 3 bad
TFX:	.res 1
SPC:	.res 1		; what SPACE counts
TUL:	.res 1		; unloaded
TINF:	.res 4		; sense information
TIV:	.res 1		; it is valid
CQ:	.res 1		; additional sense qualifier
TOLD:	.res 1		; for SD: this status tells of a write that failed
LG:	.res 1		; for SD: 8 a READ LONG, 28 a WRITE LONG
	.data $450
V:	.res 8
SQ:	.res 8		; qualifier per ID
; numbers
M:	.res 4
MY:	.res 4
MB:	.res 1
MC:	.res 1
MI:	.res 1
SEQ:	.byte 0		; number of the last command for Main
	.code

; ------------------------------------------------------------ chip reset
start:	ld #0
	out CTL
	st WVD
	st CON
	st Q
	st DK
	st TCF
	st ATN
	st rSTAT
	st rINTR
	st rSTEP
	st rFFL
	st rCF2
	st rCF3
	st FIFO0
	ld rCF1
	and #7
	st rCF1
	ld in:iPLAY		; a reset of the chip alone is none of the drives
	and #$10
	callnz modes
	ld #8
	st PH
	ld #2
	st rCMD
	ld #$0E
	out MISC

; ------------------------------------------------------------ commands
; The CPU's references wait until a command written to the idle chip has
; loaded the counter or emptied the FIFO
main:	ld Q
	jnz mq
	jncmd main
	jirq mp
	ld wCMD
	jz m1
	st rCMD
m1:	st C
	and #$7F
	cmp #$02
	jz start
	cmp #$03
	jz busrst
	st CC
	ld #2
	jmp m0
mp:	call poll
	jmp main
mq:	jcmd mp
	jirq main
	st C
	and #$7F
	st CC
	ld #0
	st Q
m0:	st TK
	ld #0
	st CTLB
	st SV
	ld C
	and #$80
	jz m2
	ld rTCL			; a DMA command loads the counter
	out TCL
	ld rTCH
	out TCH
	ld #0
	st TCF
	ld rSTAT
	and #$EF
	st rSTAT
	ld #1
	st CTLB
m2:	ld CC
	cmp #$01
	jnz m3
	ld #0
	st FIFO0
	ld #4
	or TK
	st TK
m3:	ld TK
	out MISC
	ld CTLB
	out CTL
	ld CC
	and #$7E
	jz main
	ld CC
	and #$70
	cmp #$10
	jz cini
	cmp #$40
	jz csel
illeg:	ld #$40
	jmp fin0

; initiator commands
cini:	ld CON
	jz illeg
	ld #$10
	st IV
	ld CC
	cmp #$10
	jz ti
	cmp #$12
	jz cma
	cmp #$11
	jz iccs
	cmp #$1A
	jz satn
	cmp #$1B
	jz ratn
	cmp #$18
	jnz illeg
	ld #3			; pad: always counted
	st CTLB
	out CTL
	jmp ti
satn:	ld #1
	st ATN
	jmp main
ratn:	ld #0
	st ATN
	jmp main

; message accepted: the only message in is COMMAND COMPLETE
cma:	ld PH
	cmp #7
	jnz fin
	ld TOLD
	jz cma1
	out SD
cma1:	ld #8
	jmp phfin

iccs:	ld PH
	cmp #7
	jz ic1
	cmp #3
	jnz fin
	ld STS
	call putb
	ld #7
	st PH
ic1:	ld #0
	call putb
	ld #8
	jmp fin0

; ------------------------------------------------------------ selection
csel:	ld CC
	cmp #$44		; enable reselection: nobody will
	jz main
	cmp #$45
	jnz se1
	ld #8
	jmp fin0
se1:	cmp #$41
	jc illeg
	cmp #$47
	jnc illeg
	ld #0
	st CON
	ld rDID
	and #7
	st ID
	out X
	add ID
	st IDX
	add IDX
	st IDX
	ld TYP,x
	jz se2			; a disk is there when its image is
	cmp #$FF
	jnz se3
	jmp none
se2:	ld IDX
	out X
	ld SZ0,x
	or SZ1,x
	or SZ2,x
	jnz se3
none:	ld #8
	st PH
	ld #$20
fin0:	st IV
	jmp fin
se3:	ld #1
	st CON
	ld #0
	st CDBN
	st LUN
	st MX
	st ATN
	ld #2
	st RPH
	st PH
	ld #$18
	st IV
	ld #4
	st SV
	ld CC
	cmp #$41
	jz cmdp
	ld #6
	st PH
	ld #0
	st SV
	ld #1
	st ATN
	st SC
	ld CC
	cmp #$42
	jz se5
	cmp #$43
	jz se4
	cmp #$46
	jnz se4
	ld #3
	st SC
	jmp se5
se4:	jsrc fin		; one message, then stop with ATN up
	call getb
	call msgb
	ld #1
	st SV
	jmp fin
se5:	jsrc fin
	call getb
	call msgb
	ld SC
	sub #1
	st SC
	jnz se5
	st ATN
	ld #2
	st SV
	ld RPH
	call setph
	ld PH
	cmp #2
	jnz fin
	ld #4
	st SV
; command phase
cmdp:	jsrc fin
	call getb
	ld CDBN
	out X
	add #1
	st CDBN
	ld B
	st CDB,x
	ld CDBN
	cmp #1
	jnz cm2
	ld B			; length by the group
	cmp #$20
	jc cm6
	cmp #$60
	jc cm10
	cmp #$A0
	jc cm6
	cmp #$C0
	jnc cm10
	ld #12
	jmp cm1
cm6:	ld #6
	jmp cm1
cm10:	ld #10
cm1:	st CLEN
cm2:	ld CDBN
	cmp CLEN
	jnz cmdp
	jmp decode

; ------------------------------------------------------------ transfer
ti:	ld PH
	jz dout0
	cmp #1
	jz din0
	cmp #2
	jz cmdp
	cmp #3
	jz stat
	cmp #6
	jz msgo
	jmp ic1
stat:	ld STS
	call putb
	ld #7
	jmp phfin

msgo:	jsrc fin
	call getb
	jnsrc mo1
	ld #0			; the last byte goes without ATN
	st ATN
mo1:	call msgb
	ld ATN
	jnz msgo
	ld RPH
	jmp phfin

; ------------------------------------------------------------ data in
din0:	ld TM
	jnz tdin
din:	ld NB
	jz di2
di1:	call serve
	call avail
	jz di1
	call setbp
di2:	ld CTLB
	jz di7
	or #$0C
	out CTL
di3:	jsend di4
	call serve
	jmp di3
di4:	ld CTLB
	out CTL
	jnwrap fin
di5:	ld DK
	jz tostat
	ld #1
	st NB
	ld TH
	out X
	ld FB
	add #1
	st FB
	cmp HF,x
	jnz di6
	ld #0
	st HF,x
	st FB
	ld TH
	xor #$40
	st TH
	out X
	ld HF,x
	or RN
	or RN+1
	or RN+2
	jz rwend
di6:	ld #1
	call setph
	ld PH
	cmp #1
	jnz fin
	ld CTLB
	jz fin
	jtc fin
	jmp di1
di7:	ld in:iBUF		; without DMA: one byte
	st fifo
	jwrap di5
	jmp fin
busy:	ld #8
	st STS
tostat:	ld #3
	jmp phfin

; the block at TH, FB is in the buffer: nonzero
avail:	jnsd av0
	ld RH
	xor TH
	jz av1
	ld FB			; its half is coming in
	cmp in:iBLKS
	ld #0
	retnc
	ld #1
	ret
av0:	ld in:iPLAY
	and #$20
	jz av1
	ld RH			; the last request's half
	xor TH
	jnz badrq
av1:	ld TH
	out X
	ld HF,x
	ret

; ------------------------------------------------------------ data out
dout0:	ld TM
	jnz tdout
dout:	ld NB
	jz do2
do1:	call serve
	ld TH
	out X
	ld HF,x
	jnz do1
	ld FB
	jnz do0
	call take
	st BN
do0:	call setbp
do2:	ld CTLB
	jz do7
	or #$04
	out CTL
do3:	jsend do4
	call serve
	jmp do3
do4:	ld CTLB
	out CTL
	jnwrap fin
do5:	ld DK
	cmp #3
	jz params
	ld #1
	st NB
	ld FB
	add #1
	st FB
	cmp BN
	jnz do6
	ld TH
	out X
	ld BN
	st HF,x
	ld #0
	st FB
	ld TH
	xor #$40
	st TH
	ld RN
	or RN+1
	or RN+2
	jz do8
do6:	ld #0
	call setph
	ld PH
	jnz fin
	jsrc fin
	jmp do1
do7:	jsrc fin
	ld fifo
	out BUF
	jnwrap do7
	jmp do5
do8:	call serve		; status when the image has everything
	ld HF
	or HF+$40
	jnz do8
rwend:	call isnew		; was it all the same image?
	jnz newimg
	ld CDB			; FUA of a WRITE (10)
	cmp #$2A
	jnz tostat
	ld CDB+1
	and #8
	jz tostat
; what Main holds back of a disk goes to the card. A Main that does not know
; this sends block 0, which goes nowhere
flush:	ld ID
	cmp #4
	jnc tostat
	call wsd
	ld #0
	out LBA0
	out LBA1
	out LBA2
	out CNT
	ld ID
	or #$20
	out SD
	call wsd
	call isnew
	jnz newimg
	ld in:iPLAY
	and #$40
	jz tostat
	ld #3
wfail:	st S			; a write failed: told once
	ld ID
	or #$10
	st TOLD
	ld #$0C
	st B
	ld S
	jmp check
; a request was not done: an earlier write failed, or this read
badrq:	call isnew
	jnz newimg
	ld in:iPLAY
	and #$40
	jz bad1
	ld #$13
	jmp wfail
bad1:	ld #$11
	st B
	ld LG
	jz bad2
	ld #$0C
	st B
bad2:	ld #3
	jmp check
newimg:	ld #$28
	jmp attn

; ------------------------------------------------------------ end of a command
phfin:	call setph
; bytes under way go to memory first. A map error leaves them: no interrupt
fin:	ld CTLB
	or #$10
	out CTL
fi1:	jidle fi2
	call poll
	jmp fi1
fi2:	ld CTLB
	jz fi3
	jntc fi3
	ld #$10
	st TCF
fi3:	ld #0
	out CTL
fi4:	jnirq fi5
fi6:	call poll
	jmp fi4
fi5:	ld PH
	and #7
	or TCF
	st rSTAT
	ld IV
	st rINTR
	ld SV
	st rSTEP
	out X
	ld FST,x
	st rFFL
	ld #1
	out MISC		; no interrupt if a command has come meanwhile
	jpost main		; irq itself may have been read already
	jmp fi6

; ------------------------------------------------------------ subroutines
; what cannot wait: the CPU's next command
poll:	ld in:iPLAY
	and #$80
	jz po7
	ld CON
	jz po7
	ld PH			; only in the middle of data
	cmp #2
	jc late
po7:	retncmd
	ld wCMD
	and #$7F
	cmp #$02
	jz start
	cmp #$03
	jz busrst
	cmp #$01
	jz pofl
	cmp #$46
	jz po3
	and #$7C
	cmp #$40
	jnz po6
po3:	jnirq po5a
	ld rINTR		; the select before not even looked at
	cmp #$18
	jz po3a
po5a:	ld CON
	jnz letgo
po6:	ld wCMD
	jz po2
	st rCMD
	ld Q
	jz po1
	ld #$12
	jmp po8
po1:	ld wCMD
	st Q
po2:	ld #2
po8:	out MISC
	ret
po3a:	ld #$16			; this one is lost, a gross error
	jmp po8
pofl:	ld #0			; done at once: a select's bytes come next
	st FIFO0
	ld #6
	jmp po8

; a request of the image takes too long: the target leaves the bus before the
; initiator gives up, whose memory may soon be used for something else
late:	ld #0
	out CTL
	st CTLB
	st CON
	jmp none

; a select with a target still there: the initiator has given it up. The
; target leaves the bus, its interrupt is void, and the select is carried out
letgo:	ld #8
	out MISC
	ld #0
	out CTL
	st Q
	st CON
	jmp main

busrst:	ld wCMD
	st rCMD
	ld #0
	out CTL
	st CON
	st Q
	st DK
	st ATN
	call modes
	ld #8
	st PH
	ld rCF1
	and #$40
	jz br1
	ld #2
br0:	out MISC
	jmp main
br1:	st rSTEP
	st rFFL
	jirq br2
	st rINTR
br2:	ld rINTR
	or #$80
	st rINTR
	ld TCF
	st rSTAT
	ld #3
	jmp br0

; the drives as after power-up
modes:	ld #0
	st BS2K
	st TIV
	st TBS
	st TBS+1
	st TBS+2
	out CDRST
	ld #7
mds:	st S
	out X
	ld #0
	st SKEY,x
	st SASC,x
	st SQ,x
	ld S
	sub #1
	jnc mds
	ret

; the next phase is A, after message out if ATN is up
setph:	st PH
	ld ATN
	jz sp1
	ld PH
	st RPH
	ld #6
	st PH
	ret
sp1:	ld PH
	cmp #8
	retnz
	ld #0
	st CON
	ld #$20
	st IV
	ret

; a byte from the initiator to A and B
getb:	ld CTLB
	jnz ge1
	ld fifo
	st B
	ret
ge1:	or #$20
	out CTL
ge2:	jrv ge3
	call poll
	jmp ge2
ge3:	ld in:iDMA
	st B
	ld CTLB
	out CTL
	ret

; A to the initiator
putb:	st B
	ld CTLB
	jnz pu1
	ld B
	st fifo
	ret
pu1:	out CTL
pu2:	jwrdy pu3
	call poll
	jmp pu2
pu3:	ld B
	out DMAB
	ret

; a message byte, B. Extended messages (synchronous transfer) and tags are
; taken and ignored: the initiator stays asynchronous
msgb:	ld MX
	jz mb2
	cmp #$FF
	jz mb1
	sub #1
	st MX
	ret
mb1:	ld B
	st MX
	ret
mb2:	ld B
	cmp #$01
	jz mbx
	cmp #$06
	jz mba
	cmp #$0C
	jz mbr
	and #$F0
	cmp #$20
	jz mbt
	and #$80
	retz
	ld B
	and #7
	st LUN
	ret
mbx:	ld #$FF
	st MX
	ret
mbt:	ld #1
	st MX
	ret
mbr:	ld ID			; BUS DEVICE RESET
	out X
	ld #1
	st UB,x
	ld ID
	cmp #5
	jnz mbs
	ld #0
	st TBS
	st TBS+1
	st TBS+2
mbs:	cmp #4
	jnz mba
	ld #0
	st BS2K
	out CDRST
mba:	call nosns		; ABORT
	ld #8
	st RPH
	ret

; no sense for this ID
nosns:	ld ID
	out X
	ld #0
	st SKEY,x
	st SASC,x
	st SQ,x
	ld ID
	cmp #5
	retnz
	ld #0
	st TIV
	ret

; poll, and keep the image side going
serve:	call poll
	retsd
	ld in:iPLAY
	and #$20
	jz sv0
	ld DK			; a read first hands out what it has
	cmp #1
	retz
	jmp badrq
sv0:
	ld DK
	cmp #2
	jz sv3
	cmp #1
	retnz
	ld RH
	out X
	ld HF,x
	retnz
	ld RN
	or RN+1
	or RN+2
	retz
	call take
	st HF,x
	st IC
	ld LG
	jmp issue
sv3:	ld RH			; the write before is done
	xor #$40
	out X
	ld SF
	jz sv4
	ld #0
	st HF,x
	st SF
sv4:	ld RH
	out X
	ld HF,x
	retz
	st IC
	ld #1
	st SF
	ld LG
	jnz issue
	ld #$80
; request IC blocks at LB for half RH, direction A
issue:	or RH
	or ID
	st B
	ld IC
	sub #1
	out CNT
	ld LB
	out LBA0
	add IC
	st LB
	ld LB+1
	out LBA1
	adc #0
	st LB+1
	ld LB+2
	out LBA2
	adc #0
	st LB+2
	call isnew		; mnew in the hardware covers the clocks from here to SD
	jnz newimg
	ld B
	out SD
	ld RH
	xor #$40
	st RH
	ret

; A = as many of RN as fit in a half, which leave RN
take:	ld RN+1
	or RN+2
	jnz ta1
	ld RN
	cmp #BLKS
	jc ta2
ta1:	ld #BLKS
ta2:	st S
	ld RN
	sub S
	st RN
	ld RN+1
	sbc #0
	st RN+1
	ld RN+2
	sbc #0
	st RN+2
	ld S
	ret

; point at block FB of half TH
setbp:	ld TH
	out X
	ld HBP,x
	add FB
	add FB
	out BPH
	ld #0
	st NB
	out BPL
	ret

; ------------------------------------------------------------ target commands
decode:	jnsd de0		; an aborted command's request
	ld in:iPLAY
	and #$80
	jnz busy
	call poll
	jmp decode
de0:	ld #0
	out CNT			; clears iPLAY 20
	st STS
	st DK
	st D10
	st TM
	st TGO
	st WBK
	st WWR
	st CQ
	st TOLD
	st LG
	ld WDF			; a write cut off: the window is not the image
	jz de7
	ld #0
	st WDF
	st WVD
de7:	ld CDB+4
	st AL
	ld CDB
	cmp #$12
	jz inquir
	cmp #$03
	jz sense
	call nosns
	call lunok
	jz de1
	ld #$25
	jmp ill
de1:	ld UB,x
	jz de2
	ld #0
	st UB,x
	ld #$29
	jmp attn
de2:	call isnew
	jz de3
	ld FLG,x
	st B
	and #$7F
	st FLG,x
	call newmed
	ld IDX
	out X
	ld SZ0,x
	or SZ1,x
	or SZ2,x
	jz de3
	ld #$28
attn:	st B
	ld #6
	jmp check
de3:	ld CDB
	cmp #$1A
	jz msense
	cmp #$15
	jz mselct
	cmp #$1D
	jz diag
	cmp #$5A
	jz msen10
	cmp #$55
	jz msel10
	cmp #$16		; reserve, release, start, prevent: nothing to do
	jz tostat
	cmp #$17
	jz tostat
	cmp #$1B
	jz stunit
	cmp #$1E
	jz tostat
	ld IDX			; the others need a medium
	out X
	ld SZ0,x
	or SZ1,x
	or SZ2,x
	jnz de4
nomed:	ld #$3A
	st B
	ld #2
	jmp check
de4:	ld ID
	cmp #5
	jz tape
	cmp #4
	jz cdcmd
de5:	ld CDB
	jz tostat
	cmp #$08
	jz rw6
	cmp #$0A
	jz rw6
	cmp #$28
	jz rw10
	cmp #$2A
	jz rw10
	cmp #$25
	jz capac
	cmp #$01		; rezero, format, seek, verify, synchronize
	jz tostat
	cmp #$04
	jz format
	cmp #$0B
	jz tostat
	cmp #$2B
	jz tostat
	cmp #$2F
	jnz de10
	ld CDB+1		; it does not compare with data sent
	and #2
	jz rw10
	jmp fld
de10:	cmp #$35
	jz flush
	and #$FE
	cmp #$3E
	jnz de11
	ld ID
	cmp #4
	jc long
de11:	ld #$20
ill:	st B
	ld #5
; CHECK CONDITION, key A (+10: a deferred error), code B, qualifier CQ
check:	call mkchk
	jmp tostat
mkchk:	st S
	ld ID
	out X
	ld S
	st SKEY,x
	ld B
	st SASC,x
	ld CQ
	st SQ,x
	ld #2
	st STS
	ret

; nonzero: the ID has an image that no command has seen yet
isnew:	ld IDX
	out X
	ld FLG,x
	and #$80
	ret

; zero for LUN 0; X = ID after it
lunok:	ld ID
	out X
	ld CDB+1
	and #$E0
	or LUN
	ret

; ---------------------------------------- READ, WRITE
rw6:	ld CDB+1
	and #$1F
	st LB+2
	ld CDB+2
	st LB+1
	ld CDB+3
	st LB
	ld #0
	st LB+3
	st RN+1
	st RN+2
	ld CDB+4
	st RN
	jnz rw1
	ld #1
	st RN+1
	jmp rw1
; READ LONG, WRITE LONG: a block's 512 bytes, or none, are all there is
long:	ld CDB+8
	jnz fld
	ld CDB+7
	jz tostat
	cmp #2
	jnz fld
	ld #0
	st CDB+7
	ld #1
	st CDB+8
rw10:	ld CDB+2
	st LB+3
	ld CDB+3
	st LB+2
	ld CDB+4
	st LB+1
	ld CDB+5
	st LB
	ld CDB+7
	st RN+1
	ld #0
	st RN+2
	ld CDB+8
	st RN
	or RN+1
	jz tostat
rw1:	ld ID
	cmp #4
	jnz rw3
	ld BS2K
	jz rw3
	ld #2
	st S
rw2:	ld LB
	add LB
	st LB
	ld LB+1
	adc LB+1
	st LB+1
	ld LB+2
	adc LB+2
	st LB+2
	ld LB+3
	adc LB+3
	st LB+3
	jc range
	ld RN
	add RN
	st RN
	ld RN+1
	adc RN+1
	st RN+1
	ld RN+2
	adc RN+2
	st RN+2
	ld S
	sub #1
	st S
	jnz rw2
rw3:	call nodata
	jz range
	ld IDX
	out X
	ld LB+3
	jnz range
	ld LB
	add RN
	st T
	ld LB+1
	adc RN+1
	st T+1
	ld LB+2
	adc RN+2
	jc range
	st T+2
	ld SZ0,x
	sub T
	ld SZ1,x
	sbc T+1
	ld SZ2,x
	sbc T+2
	jnc rw4
range:	ld ID			; a CD's: Main knows the other tracks
	cmp #4
	jnz rg1
	ld CDB
	cmp #$08
	jz cdmain
	cmp #$28
	jz cdmain
rg1:	ld #$21
	jmp ill
rw4:	ld CDB			; VERIFY: the range is all
	cmp #$2F
	jz tostat
	ld IDX
	out X
	ld #0
	st WVD
	st TH
	st RH
	st FB
	st SF
	st HF
	st HF+$40
	ld #1
	st NB
	ld CDB
	cmp #$3E
	jz rdl
	and #2
	jnz rw5
	ld #1
	st DK
	jmp phfin
; the block, marked or not. Main does not know this, or cannot: a plain READ
rdl:	ld #1
	st DK
	ld #8
	st LG
	call serve
	call wsd
	ld #0
	st LG
	ld in:iPLAY
	and #$20
	jz rdl1
	ld #$28
	st CDB
	out CNT			; the old error is not the READ's
	jmp rw10
rdl1:	ld #1
	jmp phfin
rw5:	ld FLG,x
	and #$40
	jnz wprot
	ld CDB
	cmp #$3F
	jnz rw7
	ld #$28
	st LG
rw7:	ld ID
	cmp #4
	jz wprot
	ld #2
	st DK
ph0:	ld #0
	jmp phfin
wprot:	ld #$27
	st B
	ld #7
	jmp check

; ---------------------------------------- replies
; A bytes, or fewer if that is all that is wanted, so that they end with
; the block: its end ends the phase. What is too much spills over it
rep:	st L
	cmp AL
	jc re1
	ld AL
	st L
re1:	ld #0
	sub L
	st RB
re2:	ld #1
	out BPH
	ld RB
	out BPL
	ret
; what tells of the image: not if it changed meanwhile
repnew:	call wsd
	call isnew
	jnz newimg
repend:	ld L
	jz tostat
	call re2
	ld #0
	st NB
	ld #1
	jmp phfin

; S bytes from TAB + X
copy:	ld TAB,x+
	out BUF
	ld S
	sub #1
	st S
	jnz copy
	ret

inquir:	ld CDB+1
	and #1
	jz iq0
	jmp fld
iq0:	ld #36
	call rep
	call lunok
	jz iq1
	ld #$7F
	out BUF
	ld #0
	jmp iq2
iq1:	ld IIX,x
	out X
	ld INQ,x
	out BUF
	ld ID
	out X
	ld IIX,x
iq2:	add #1
	out X
	ld #35
	st S
iq3:	ld INQ,x+
	out BUF
	ld S
	sub #1
	st S
	jnz iq3
	jmp repend

sense:	ld AL
	jnz sn1
	ld #4
	st AL
sn1:	ld #18
	call rep
	call lunok
	jz sn2
	ld #5
	st SKEY,x
	ld #$25
	st SASC,x
sn2:	ld ID
	cmp #5
	jnz sn3
	ld TIV
	jz sn3
	ld TINF
	st T
	ld TINF+1
	st T+1
	ld TINF+2
	st T+2
	ld TINF+3
	st T+3
	ld #$F0
	jmp sn4
sn3:	ld #0
	st T
	st T+1
	st T+2
	st T+3
	ld SKEY,x
	and #$10
	jz sn5
	ld #1
sn5:	or #$70
sn4:	call bz
	ld SKEY,x
	and #$EF
	out BUF
	ld #0
	st SKEY,x
	ld T+3
	out BUF
	ld T+2
	out BUF
	ld T+1
	out BUF
	ld T
	out BUF
	ld #10
	call bz
	out BUF
	out BUF
	out BUF
	ld SASC,x
	out BUF
	ld SQ,x
	out BUF
	ld #0
	st SASC,x
	st SQ,x
	out BUF
	out BUF
	out BUF
	out BUF
	ld ID
	cmp #5
	jnz repend
	ld #0
	st TIV
	jmp repend

; the last block's number and the block length
capac:	call nodata
	jz cdmain
	ld IDX
	out X
	ld SZ0,x
	st T
	ld SZ1,x
	st T+1
	ld SZ2,x
	st T+2
	ld #0
	st T+3
	call is2k
	jz ca2
	ld #6			; a quarter: 6 to the left, 8 to the right
	st S
ca1:	ld T
	add T
	st T
	ld T+1
	adc T+1
	st T+1
	ld T+2
	adc T+2
	st T+2
	ld T+3
	adc T+3
	st T+3
	ld S
	sub #1
	st S
	jnz ca1
	ld T+1
	st T
	ld T+2
	st T+1
	ld T+3
	st T+2
ca2:	ld #$FF
	st AL
	ld #8
	call rep
	ld T
	sub #1
	st T
	ld T+1
	sbc #0
	st T+1
	ld T+2
	sbc #0
	st T+2
	ld #0
	out BUF
	ld T+2
	out BUF
	ld T+1
	out BUF
	ld T
	out BUF
	call blen
	jmp repnew

; zero: a CD without data
nodata:	ld ID
	cmp #4
	retnz
	ld SZ0+16
	and #$FC
	or SZ1+16
	or SZ2+16
	ret

; the block length, 4 bytes
blen:	ld #0
	out BUF
	out BUF
	call is2k
	jz bl0
	ld #6
bl0:	add #2
	jmp bz
; nonzero: this is the CD with 2048-byte blocks
is2k:	ld ID
	xor #4
	jz i21
	ld #0
	ret
i21:	ld BS2K
	ret

; ---------------------------------------- MODE SENSE
msen10:	ld #1
	st D10
	ld CDB+8
	st AL
	ld CDB+7
	jz msense
	ld #$FF
	st AL
msense:	ld CDB+2
	and #$3F
	st P
	ld #4			; header, block descriptor, pages
	st T
	ld D10
	jz ms1
	ld #8
	st T
ms1:	ld CDB+1
	and #8
	jnz ms2
	ld T
	add #8
	st T
ms2:	ld IDX			; cylinders of 256 blocks
	out X
	ld SZ1,x
	st PCYL+1
	ld SZ2,x
	st PCYL
	call fgeom
	ld #0
	st RB
	call pfirst
ms3:	call pnext
	jz mse
	st RB
	ld T
	add S
	st T
	jmp ms3
mse:	ld P			; a page the drive does not have: VMS counts on the error
	jz ms4
	cmp #$3F
	jz ms4
	ld RB
	jnz ms4
	jmp fld
ms4:	ld T
	call rep
	ld IDX
	out X
	ld FLG,x
	and #$40
	st B
	ld ID
	cmp #4
	jz ms5
	ld B
	jz ms6
ms5:	ld #$80
ms6:	st B
	ld ID			; the tape is buffered
	cmp #5
	jnz msb
	ld B
	or #$10
	st B
msb:	ld D10
	jz ms7
	ld #0
	out BUF
	ld T
	sub #2
	call bz
	ld B
	call bz
	out BUF
	out BUF
	jmp ms8
ms7:	ld T
	sub #1
	call bz
	ld B
	out BUF
ms8:	ld CDB+1
	and #8
	xor #8
	out BUF
	jz ms9
	ld ID
	cmp #5
	jz msc
	ld #0
	out BUF
	out BUF
	out BUF
	out BUF
	call blen
	jmp ms9
msc:	ld #$13			; the tape's density
	call bz
	out BUF
	out BUF
	out BUF
	ld TBS+2
	out BUF
	ld TBS+1
	out BUF
	ld TBS
	out BUF
ms9:	call pfirst
msa:	call pnext
	jz repnew
	call copy
	jmp msa

; the pages asked for, one a call: S bytes at TAB + X; zero after the last
pfirst:	ld ID
	out X
	ld PIX,x
	st PX
	ret
pnext:	ld PX
	out X
	ld TAB,x+
	retz
	st B
	ld TAB,x
	add #2
	st S
	ld PX
	out X
	add S
	st PX
	ld P
	cmp #$3F
	jz pn1
	cmp B
	jnz pnext
pn1:	ld S
	ret

; ---------------------------------------- MODE SELECT, SEND DIAGNOSTIC
msel10:	ld #1
	st D10
diag:	ld CDB+3		; 1D has its length in 3 and 4
	st B
	ld D10
	jz pa1
	ld CDB+8
	st AL
	ld CDB+7
	st B
pa1:	ld B
	jz mselct
	jmp fld
mselct:	ld AL
	jz tostat
dolist:	call rep			; a parameter list of AL bytes
	ld #0
	st NB
	ld #3
	st DK
	jmp ph0
; the list is in, at the end of the block: the CD's block size counts
params:	ld CDB
	cmp #$04
	jz fmtpar
	cmp #$C9
	jz cdlist
	cmp #$1D
	jz tostat
	ld ID
	cmp #4
	jz pa0
	cmp #5
	jnz tostat
pa0:	ld #3			; descriptor length, then its byte 6
	st S
	ld #6
	st T
	ld D10
	jz pa2
	ld #7
	st S
pa2:	ld AL
	cmp S
	jc tostat
	ld S
	call pbyte
	st GI
	cmp #8
	jc papg
	ld S
	add #8
	cmp AL
	jnc tostat
	ld ID
	cmp #5
	jz pat
	ld S
	add #7
	call pbyte
	cmp #8
	jz pa3
	cmp #2
	jnz papg
	ld #0
pa3:	st BS2K
	jmp papg
pat:	ld S			; the tape's block length
	add #6
	call pbyte
	st TBS+2
	ld in:iBUF
	st TBS+1
	ld in:iBUF
	st TBS
	jmp tostat
; the CD's page 0E, channels and volumes, is Main's, as MODE SELECT(6)
papg:	ld ID
	cmp #4
	jnz tostat
	ld S
	add #1
	add GI
	jc tostat
	st GI
	add #11
	jc tostat
	cmp AL
	jnc tostat
	ld GI
	call pbyte
	and #$3F
	cmp #$0E
	jnz tostat
	ld SZ0+16		; not without a disc
	or SZ1+16
	or SZ2+16
	jz tostat
	ld D10
	jz cdlist
	ld #$15
	st CDB
	ld AL
	sub #4
	st AL
	st CDB+4
	ld #4			; four bytes less of header
	jmp cdl0
; A = byte A of the list
pbyte:	add RB
	out BPL
	ld #1
	out BPH
	ld in:iBUF
	ret

; ---------------------------------------- the window
; until the image has done everything
wsd:	call poll
	jsd wsd
	ret

; WB = the block POS is in
blkof:	ld #0
	add #0
	ld POS+3
	ld in:iSHR
	st WB+2
	ld POS+3
	and #1
	add #$FF
	ld POS+2
	ld in:iSHR
	st WB+1
	ld POS+2
	and #1
	add #$FF
	ld POS+1
	ld in:iSHR
	st WB
	ret

; the buffer pointer to byte POS, its block fetched if need be
point:	call blkof
	ld ID
	or #8
	cmp WVD
	jnz pt1
	ld WB
	sub WLB
	st WI
	ld WB+1
	sbc WLB+1
	jnz pt1
	ld WB+2
	sbc WLB+2
	jnz pt1
	ld WI
	cmp #8
	jnc pt1
pt0:	ld POS+1
	and #1
	add WI
	add WI
	add #$10
	out BPH
	ld POS
	out BPL
	ret
pt1:	ld WDF
	jz pt2
	call wflush
pt2:	ld #0
	st WVD
	st WI
	ld WB
	st WLB
	ld WB+1
	st WLB+1
	ld WB+2
	st WLB+2
	ld WBK
	jz pt4
	ld WLB			; the window ends with this block
	sub #7
	st WLB
	ld WLB+1
	sbc #0
	st WLB+1
	ld WLB+2
	sbc #0
	st WLB+2
	jnc pt3
	ld #0
	st WLB
	st WLB+1
	st WLB+2
pt3:	ld WB
	sub WLB
	st WI
pt4:	ld WWR
	jz pt5
	ld POS
	jnz pt5
	ld POS+1
	and #1
	jnz pt5
	st WDL
	ld #1
	st WDF
	jmp pt6
pt5:	call wsd
	ld #7
	out CNT
	ld #$40
	call wreq
pt6:	ld ID
	or #8
	st WVD
	jmp pt0
wreq:	or ID
	st B
	ld WLB
	out LBA0
	ld WLB+1
	out LBA1
	ld WLB+2
	out LBA2
; request B, to its end. A new image withdraws it: neither the command's data
; nor what is in the window is worth anything then
sdreq:	call isnew
	jnz newimg
	ld B
	out SD
	call wsd
	call isnew
	jnz newimg
	ret
; what was written goes to the image, from the window's start
wflush:	call wsd
	ld WDL
	out CNT
	ld #$C0
	call wreq
	ld #0
	st WDF
	ret

; the byte at POS, POS + 1
get:	call point
	ld in:iBUF
	st PV
	call pinc
	ld PV
	ret
put:	st PV
	call point
	ld PV
	out BUF
	call dirty
pinc:	ld POS
	add #1
	st POS
	retnc
	ld POS+1
	add #1
	st POS+1
	retnc
	ld POS+2
	add #1
	st POS+2
	retnc
	ld POS+3
	add #1
	st POS+3
	ret
dirty:	ld WI
	st WDL
	ld #1
	st WDF
	ret
; a longword, V
get4:	ld #0
ge41:	st GI
	call get
	ld GI
	out X
	ld PV
	st V,x
	ld GI
	add #1
	cmp #4
	jnz ge41
	ret
put4:	ld #0
pu41:	st GI
	out X
	ld V,x
	call put
	ld GI
	add #1
	cmp #4
	jnz pu41
	ret

; ---------------------------------------- a data phase from or to the window
; a piece is ready: phase A, and on with it, or an interrupt first
tdgo:	st GI
	call setph
	ld TGO
	jz fin
	ld PH
	cmp GI
	jnz fin
	ld CTLB
	jz fin
	jsrc fin
	ld GI
	jz to1
	jmp td1

tdin:	ld #1
	st TGO
td1:	call poll
	call point
	ld N
	st NS
	ld N+1
	st NS+1
	ld CTLB
	jz td7
td2:	jtc td8
td3:	jnwrdy tdw
	ld in:iBUF
	out DMAB
	ld N
	jz tdb
	sub #1
	st N
td4:	jnwrap td2
td8:	call padv
	ld CTLB
	jz td9
	jntc td1
td9:	ld #1
	jmp phfin
tdw:	call poll
	jmp td3
tdb:	call nbor
	jnc td4
tdl:	ld TM			; the piece is out: the next
	cmp #1
	jz trn
	ld #0			; Main's reply is over
	st WDF
	st WVD
	jmp tostat
td7:	ld in:iBUF		; without DMA: one byte
	st fifo
	ld N
	jz td5
	sub #1
	st N
	jmp td8
td5:	call nbor
	jnc td8
	jmp tdl

; N - 1 with N<7:0> = 0; carry: N was 0
nbor:	ld N+1
	or N+2
	jz nb1
	ld #$FF
	st N
	ld N+1
	sub #1
	st N+1
	ld N+2
	sbc #0
	st N+2
	ret
nb1:	sub #1
	ret
; POS on by what went since NS was taken
padv:	ld NS
	sub N
	st PV
	ld NS+1
	sbc N+1
	st PV+1
	ld POS
	add PV
	st POS
	ld POS+1
	adc PV+1
	st POS+1
	ld POS+2
	adc #0
	st POS+2
	ld POS+3
	adc #0
	st POS+3
	ret

tdout:	ld #1
	st TGO
to1:	call poll
	call point
	ld N
	st NS
	ld N+1
	st NS+1
	ld CTLB
	jz to7
	or #$20
	out CTL
to2:	jtc to8
to3:	jnrv tow
	ld in:iDMA
	out BUF
	ld N
	jz tob
	sub #1
	st N
to4:	jnwrap to2
to8:	ld CTLB
	out CTL
	call dirty
	call padv
	jnsrc to1
	jmp ph0
tow:	call poll
	jmp to3
tob:	call nbor
	jnc to4
	jmp tol
to7:	jsrc to8		; without DMA: what the FIFO has
	ld fifo
	out BUF
	ld N
	jz to5
	sub #1
	st N
to6:	jnwrap to7
	jmp to8
to5:	call nbor
	jnc to6
tol:	ld CTLB
	out CTL
	call dirty
	call padv
	call pinc
	jmp twr			; the record is in

; ---------------------------------------- tape
; .tap: a record is its length (4 bytes, low first), the data, a byte of 0
; after an odd length, the length again. Length 0 is a mark, FFFFFFFF the end
; of the data, FFFFFFFE a gap, 80 above the length a record in error.
tape:	ld TUL
	jnz nomed
	ld CDB
	jz tostat
	cmp #$08
	jz tread
	cmp #$0A
	jz twrite
	cmp #$01
	jz trew
	cmp #$05
	jz tlim
	cmp #$10
	jz twfm
	cmp #$11
	jz tspace
	cmp #$19
	jz terase
	cmp #$2B
	jz tloc
	cmp #$34
	jz trpos
	ld #$20
	jmp ill
fld:	ld #$24
	jmp ill

trew:	call rewind
	jmp tostat
rewind:	ld #0
	st TP
	st TP+1
	st TP+2
	st TP+3
	st TBN
	st TBN+1
	st TBN+2
	ret

; load, unload; a CD's play may end; the others have nothing to do
stunit:	ld ID
	cmp #5
	jz tload
	cmp #4
	jnz tostat
	ld SZ0+16
	or SZ1+16
	or SZ2+16
	jz tostat
	jmp cdmain
tload:	ld SZ0+20
	or SZ1+20
	or SZ2+20
	or SZL+5
	jz nomed
	call rewind
	ld CDB+4
	and #1
	xor #1
	st TUL
	jmp tostat

; block limits 1 to FFFFFF
tlim:	ld #6
	st AL
	call rep
	ld #0
	out BUF
	ld #$FF
	out BUF
	out BUF
	call bz
	ld #1
	out BUF
	jmp repend

trpos:	ld #20
	st AL
	call rep
	ld TP
	or TP+1
	or TP+2
	or TP+3
	jz tp1
	ld #$80
tp1:	xor #$80
	call bz
	out BUF
	out BUF
	call tpnum		; first and last block
	call tpnum
	ld #0
	out BUF
	out BUF
	out BUF
	out BUF
	out BUF
	out BUF
	out BUF
	out BUF
	jmp repend
tpnum:	ld #0
	out BUF
	ld TBN+2
	out BUF
	ld TBN+1
	out BUF
	ld TBN
	out BUF
	ret

; the count of CDB bytes 2-4; Z: 0
tcount:	ld CDB+2
	st TC+2
	ld CDB+3
	st TC+1
	ld CDB+4
	st TC
	or TC+1
	or TC+2
	ret
; one of the count is done; Z: 0 now
tcdec:	ld TC
	sub #1
	st TC
	ld TC+1
	sbc #0
	st TC+1
	ld TC+2
	sbc #0
	st TC+2
	or TC+1
	or TC
	ret

; POS = TP
tpos:	ld TP
	st POS
	ld TP+1
	st POS+1
	ld TP+2
	st POS+2
	ld TP+3
	st POS+3
	ret
; past the object
tadv:	ld TBN
	add #1
	st TBN
	ld TBN+1
	adc #0
	st TBN+1
	ld TBN+2
	adc #0
	st TBN+2
tmove:	ld TQ
	st TP
	ld TQ+1
	st TP+1
	ld TQ+2
	st TP+2
	ld TQ+3
	st TP+3
	ret

; TQ = bytes that a record of RL takes
tqlen:	ld RL
	and #1
	add #8
	add RL
	st TQ
	ld RL+1
	adc #0
	st TQ+1
	ld RL+2
	adc #0
	st TQ+2
	ld #0
	adc #0
	st TQ+3
	ret
; TQ = TP + TQ; carry: beyond the image
tqadd:	ld TP
	add TQ
	st TQ
	ld TP+1
	adc TQ+1
	st TQ+1
	ld TP+2
	adc TQ+2
	st TQ+2
	ld TP+3
	adc TQ+3
	st TQ+3
	retc
	ld TE
	sub TQ
	ld TE+1
	sbc TQ+1
	ld TE+2
	sbc TQ+2
	ld TE+3
	sbc TQ+3
	ret
tq4:	ld #4
	st TQ
	ld #0
	st TQ+1
	st TQ+2
	st TQ+3
	jmp tqadd

; the object at TP to HK; a record's data are at POS then, TQ is after it
thead:	call poll
	ld #0
	st WBK
	call tq4
	jc th2
	call tpos
	call get4
	ld V
	st RL
	or V+1
	or V+2
	or V+3
	jz th1
	ld V+1
	st RL+1
	ld V+2
	st RL+2
	ld V+3
	jz th3
	cmp #$80
	jz th4
	cmp #$FF
	jnz th5
	ld V
	cmp #$FE
	jnz th2
	call tmove		; a gap
	jmp thead
th3:	call tqlen
	call tqadd
	jc th2
	ld #0
	jmp thx
th4:	call tqlen		; read with an error once: go past it
	call tqadd
	jc th2
	jmp th6
th5:	call tpos		; no tape image: stay
	call tqpos
th6:	ld #3
	jmp thx
th1:	ld #1
	jmp thx
th2:	ld #2
thx:	st HK
	ret

; the object before TP likewise, TP goes to its start; HK = 2: beginning of
; the tape
tprev:	call poll
	ld #1
	st WBK
	ld TP
	or TP+1
	or TP+2
	or TP+3
	jz th2
	ld TP
	sub #4
	st POS
	ld TP+1
	sbc #0
	st POS+1
	ld TP+2
	sbc #0
	st POS+2
	ld TP+3
	sbc #0
	st POS+3
	jc th6
	call tqpos
	call get4
	ld V
	st RL
	or V+1
	or V+2
	or V+3
	jz tv3
	ld V+1
	st RL+1
	ld V+2
	st RL+2
	ld V+3
	jz tv2
	cmp #$80
	jz tv2
	cmp #$FF
	jnz th6
	ld V
	cmp #$FE
	jnz th6
	call tmove
	jmp tprev
tv2:	call tqlen
	ld TP
	sub TQ
	st TQ
	ld TP+1
	sbc TQ+1
	st TQ+1
	ld TP+2
	sbc TQ+2
	st TQ+2
	ld TP+3
	sbc TQ+3
	st TQ+3
	jc th6
	call tback
	ld V+3
	jnz th6
	ld #0
	jmp thx
tv3:	call tback
	ld #1
	jmp thx
tback:	ld TBN
	sub #1
	st TBN
	ld TBN+1
	sbc #0
	st TBN+1
	ld TBN+2
	sbc #0
	st TBN+2
	jmp tmove

; sense information = the count left
tinfo:	ld TC
	st TINF
	ld TC+1
	st TINF+1
	ld TC+2
	st TINF+2
	ld #0
	st TINF+3
	ld #1
	st TIV
	ret
; the object HK is not what was wanted
tobj:	call tinfo
	ld HK
	cmp #1
	jz tob1
	cmp #2
	jz tob2
	call tmove
tbad:	ld #$11			; unrecovered read error
	st B
	ld #3
	jmp check
tob1:	call tadv
tmark:	ld #1			; mark
	st CQ
	ld #0
	st B
	ld #$80
	jmp check
tob2:	ld #5			; end of data
	st CQ
	ld #0
	st B
	ld #8
	jmp check

; ---------------------------------------- READ
tread:	ld CDB+1
	and #3
	cmp #3
	jz fld
	and #1
	st TFX
	call tcount
	jz tostat
	ld TFX
	jz trv
	ld TBS
	or TBS+1
	or TBS+2
	jz fld
; the next of a run of blocks; the count is 0 after a single record
trn:	ld TC
	or TC+1
	or TC+2
	jz tostat
	call thead
	ld HK
	jnz tobj
	call tadv
	ld RL
	xor TBS
	st PV
	ld RL+1
	xor TBS+1
	or PV
	st PV
	ld RL+2
	xor TBS+2
	or PV
	jnz tili
	call tcdec
	call nset
tr1:	ld #1
	st TM
	jmp tdgo
tili:	call tinfo
	ld #0
	st B
	ld #$20
	jmp check
; N = RL - 1
nset:	ld RL
	sub #1
	st N
	ld RL+1
	sbc #0
	st N+1
	ld RL+2
	sbc #0
	st N+2
	ret
; one record: as much of it as is wanted
trv:	call thead
	ld HK
	jnz tobj
	call tadv
	ld TC
	sub RL
	st TINF
	ld TC+1
	sbc RL+1
	st TINF+1
	ld TC+2
	sbc RL+2
	st TINF+2
	ld #0
	sbc #0
	st TINF+3
	jc tr3
	or TINF
	or TINF+1
	or TINF+2
	jz tr5
	ld CDB+1		; shorter
	and #2
	jnz tr5
	jmp tr4
tr3:	ld TC			; longer
	st RL
	ld TC+1
	st RL+1
	ld TC+2
	st RL+2
	ld CDB+1
	and #2
	jz tr4
	ld TBS
	or TBS+1
	or TBS+2
	jz tr5
tr4:	ld #1
	st TIV
	ld #0
	st B
	ld #$20
	call mkchk
tr5:	ld #0
	st TC
	st TC+1
	st TC+2
	call nset
	jmp tr1

; ---------------------------------------- WRITE
; Z: the tape may be written
twp:	ld FLG+20
	and #$40
	ret
twrite:	call twp
	jnz wprot
	ld CDB+1
	and #1
	st TFX
	call tcount
	jz tostat
	ld #1
	st WWR
	ld TFX
	jz tw1
	ld TBS
	or TBS+1
	or TBS+2
	jz fld
	ld TBS
	st RL
	ld TBS+1
	st RL+1
	ld TBS+2
	st RL+2
	jmp twn
tw1:	ld TC
	st RL
	ld TC+1
	st RL+1
	ld TC+2
	st RL+2
	ld #1
	st TC
	ld #0
	st TC+1
	st TC+2
; the next record
twn:	ld TC
	or TC+1
	or TC+2
	jz twe
	call tqlen
	call tqadd
	jc tovf
	call tpos
	call twlen
	call nset
	ld #2
	st TM
	ld #0
	jmp tdgo
twlen:	ld RL
	st V
	ld RL+1
	st V+1
	ld RL+2
	st V+2
	ld #0
	st V+3
	jmp put4
; its data are there
twr:	ld RL
	and #1
	jz tw2
	ld #0
	call put
tw2:	call twlen
	call tcdec
	call tpend
	jmp twn
; POS is the new position
tpend:	call tqpos
	jmp tadv
; the end mark after the last, then everything to the image
tclose:	call tq4
	jc tc1
	call tpos
	ld #$FF
	st V
	st V+1
	st V+2
	st V+3
	call put4
tc1:	ld WDF
	jnz wflush
	ret
twe:	call tclose
	ld TE			; less than 256 KB left: a warning
	sub TP
	ld TE+1
	sbc TP+1
	ld TE+2
	sbc TP+2
	st PV
	ld TE+3
	sbc TP+3
	jnz tostat
	ld PV
	cmp #4
	jnc tostat
	ld #$40
	jmp teom
; no room
tovf:	call tclose
	ld TFX
	jnz tw3
	ld RL
	st TC
	ld RL+1
	st TC+1
	ld RL+2
	st TC+2
tw3:	ld #$4D
teom:	st PV
	call tinfo
	ld #2
	st CQ
	ld #0
	st B
	ld PV
	jmp check

twfm:	call twp
	jnz wprot
	ld CDB+1
	and #2
	jnz fld
	ld #1
	st WWR
	st TFX
	call tcount
	jz tostat
tf1:	call tq4
	jc tovf
	call tpos
	ld #0
	st V
	st V+1
	st V+2
	st V+3
	call put4
	call tadv
	call tcdec
	jnz tf1
	jmp twe
terase:	call twp
	jnz wprot
	call tclose
	jmp tostat

; ---------------------------------------- SPACE, LOCATE
tspace:	ld CDB+1
	and #7
	st SPC
	cmp #3
	jz tseod
	cmp #2
	jnc fld
	call tcount
	jz tostat
	ld TC+2
	and #$80
	jnz tsr
tsf:	call thead
	ld HK
	jz ts1
	cmp #1
	jnz tobj
	ld SPC
	jz tobj
	call tadv
	jmp ts2
ts1:	call tadv
	ld SPC
	jnz tsf
ts2:	call tcdec
	jnz tsf
	jmp tostat
tsr:	ld #0
	sub TC
	st TC
	ld #0
	sbc TC+1
	st TC+1
	ld #0
	sbc TC+2
	st TC+2
ts3:	call tprev
	ld HK
	jz ts4
	cmp #1
	jz ts5
	call tinfo
	ld HK
	cmp #2
	jnz tbad
	ld #4			; beginning of the tape
	st CQ
	ld #0
	st B
	ld #$40
	jmp check
ts4:	ld SPC
	jnz ts3
	jmp ts6
ts5:	ld SPC
	jnz ts6
	call tinfo
	jmp tmark
ts6:	call tcdec
	jnz ts3
	jmp tostat
tseod:	ld #0
	st TC
	st TC+1
	st TC+2
ts7:	call thead
	ld HK
	cmp #2
	jz tostat
	cmp #3
	jz tobj
	call tadv
	jmp ts7

tloc:	ld CDB+4
	st TC+2
	ld CDB+5
	st TC+1
	ld CDB+6
	st TC
	sub TBN
	ld TC+1
	sbc TBN+1
	ld TC+2
	sbc TBN+2
	jnc tl1
	call rewind
tl1:	ld TC
	xor TBN
	st PV
	ld TC+1
	xor TBN+1
	or PV
	st PV
	ld TC+2
	xor TBN+2
	or PV
	or CDB+3
	jz tostat
	call thead
	ld HK
	cmp #2
	jz tob2
	jnc tl2
	call tadv
	jmp tl1
tl2:	call tmove
	jmp tbad

; ---------------------------------------- a new medium in drive ID, B its flags
newmed:	ld #0
	st WVD
	ld ID
	cmp #4
	jz cdnew
	cmp #5
	jz tpnew
	ld SZ0+28		; the drive only reads 720 KB floppies
	cmp #$A0
	retnz
	ld SZ1+28
	cmp #$05
	retnz
	ld SZ2+28
	retnz
	ld FLG+28
	or #$40
	st FLG+28
	ret
tpnew:	ld #0
	st TUL
	st TIV
	ld SZL+5
	st TE
	ld SZ0+20
	st M
	ld SZ1+20
	st M+1
	ld SZ2+20
	st M+2
	ld FLG+20
	call msize
	ld M
	st TE+1
	ld M+1
	st TE+2
	ld M+2
	st TE+3
	ld M+3
	jz rewind
	ld #$FF			; 4 GB is the end
	st TE+3
	st TE+2
	st TE+1
	jmp rewind
; M = size <31:8> of an image of M blocks, flags A
msize:	and #1
	st MC
	ld #0
	st M+3
	ld #2
	jmp mul

; ---------------------------------------- floppy
; sectors and data rate for the mode pages
fgeom:	ld ID
	cmp #7
	retnz
	ld SZ1+28
	cmp #$10
	jnc fg1
	cmp #$08
	jc fg2
	ld #$F4			; 1.44 MB
	st PF5R+1
	ld #1
	st PF5R
	ld #18
	jmp fg3
fg1:	ld #$E8			; 2.88 MB
	st PF5R+1
	ld #3
	st PF5R
	ld #36
	jmp fg3
fg2:	ld #$FA
	st PF5R+1
	ld #0
	st PF5R
	ld #9
fg3:	st PF5S
	st PF3S
	ret

format:	ld ID
	cmp #7
	jnz tostat
	ld FLG,x
	and #$40
	jnz wprot
	ld CDB+1
	and #$10
	jz ffill
	ld #4			; a list: its header, no defects
	st AL
	jmp dolist
fmtpar:	ld #2
	call pbyte
	st S
	ld in:iBUF
	or S
	jz ffill
	ld #$26
	jmp ill
ffill:	ld #0
	st WVD
	st LB
	st LB+1
	st LB+2
	st S
	out BPL
	out BPH
	ld #16
	st T
ff1:	ld #0
	out BUF
	ld S
	add #1
	st S
	jnz ff1
	ld T
	sub #1
	st T
	jnz ff1
	ld SZ0+28
	st RN
	ld SZ1+28
	st RN+1
	ld SZ2+28
	st RN+2
ff2:	call wsd
	ld RN
	or RN+1
	or RN+2
	jz rwend
	call take
	st IC
	ld #0
	st RH
	ld #$80
	call issue
	jmp ff2

; ---------------------------------------- numbers
; M = M x A + MC
mul:	st MB
	ld M
	st MY
	ld M+1
	st MY+1
	ld M+2
	st MY+2
	ld M+3
	st MY+3
	ld #0
	st M
	st M+1
	st M+2
	st M+3
	ld #8
	st MI
mu1:	call mshl
	ld MB
	add MB
	st MB
	jnc mu2
	ld M
	add MY
	st M
	ld M+1
	adc MY+1
	st M+1
	ld M+2
	adc MY+2
	st M+2
	ld M+3
	adc MY+3
	st M+3
mu2:	ld MI
	sub #1
	st MI
	jnz mu1
	ld MC
	add M
	st M
	ld M+1
	adc #0
	st M+1
	ld M+2
	adc #0
	st M+2
	ld M+3
	adc #0
	st M+3
	ret
mshl:	ld M
	add M
	st M
	ld M+1
	adc M+1
	st M+1
	ld M+2
	adc M+2
	st M+2
	ld M+3
	adc M+3
	st M+3
	ret

; ---------------------------------------- CD: what Main does
cdnew:	ld #0
	st BS2K
	ret
cdcmd:	ld CDB
	cmp #$42
	jz cdmain
	cmp #$43
	jz cdmain
	cmp #$44
	jz cdmain
	cmp #$45
	jz cdmain
	cmp #$47
	jz cdmain
	cmp #$48
	jz cdmain
	cmp #$49
	jz cdmain
	cmp #$4B
	jz cdmain
	cmp #$A5
	jz cdmain
	cmp #$A9
	jz cdmain
	cmp #$C0		; DEC's older ones
	jz cdmain
	cmp #$C4
	jz cdmain
	cmp #$C6
	jz cdmain
	cmp #$C7
	jz cdmain
	cmp #$C8
	jz cdmain
	cmp #$C9
	jnz de5
	ld CDB+7
	jnz fld
	ld CDB+8
	st AL
	jnz dolist

; The CDB, the player's state and a parameter list go to block FFFF00, then
; the reply comes from FFFF10. Half 1 of the buffer holds both; the list is
; at the end of block 0
cdmain:	ld #0
	st AL
cdlist:	ld #0
cdl0:	st P			; its first byte
	call wsd
	ld #0
	st WVD
	st PX
cd1:	ld PX
	cmp AL
	jz cd2
	add P
	call pbyte
	st B
	ld PX
	add #64
	out BPL
	ld #$10
	adc #0
	out BPH
	ld B
	out BUF
	ld PX
	add #1
	st PX
	jmp cd1
cd2:	ld SEQ			; 1 to 255
	add #1
	jnz cd3
	ld #1
cd3:	st SEQ
	call cdbp
	ld #12
	st S
	ld #0
	out X
cd4:	ld CDB,x+
	out BUF
	ld S
	sub #1
	st S
	jnz cd4
	ld SEQ
	out BUF
	ld BS2K
	jz cd5
	ld #2
cd5:	st B
	ld in:iPLAY
	and #8
	jz cd6
	ld #1
cd6:	or B
	out BUF
	ld in:iPLAY
	and #7
	call bz
	out BUF
cd7:	ld in:iPOS1		; again if it went on meanwhile
	st T+1
	ld in:iPOS2
	st T+2
	ld in:iPOS0
	st T
	ld in:iPOS1
	xor T+1
	jnz cd7
	ld T+2
	out BUF
	ld T+1
	out BUF
	ld T
	out BUF
	ld #0
	out CNT
	out LBA0
	ld #$C4
	call cdreq
	ld #1
	out CNT
	ld #$10
	out LBA0
	ld #$44
	call cdreq
	call cdbp
	ld in:iBUF
	cmp #'D'
	jnz cdnone
	ld in:iBUF
	cmp #'C'
	jnz cdnone
	ld in:iBUF
	cmp #'D'
	jnz cdnone
	ld in:iBUF
	cmp #'A'
	jnz cdnone
	ld in:iBUF
	cmp SEQ
	jnz cdnone
	ld in:iBUF		; sense
	st PV
	ld in:iBUF
	st B
	ld in:iBUF
	st CQ
	ld in:iBUF		; length
	st N+1
	ld in:iBUF
	st N
	ld in:iBUF
	out CDST
	ld in:iBUF
	ld in:iBUF
	st PVOL
	out CDVOL
	ld in:iBUF
	st PVOL+1
	out CDVOL+1
	ld in:iBUF
	st PVOL+2
	out CDVOL+2
	ld in:iBUF
	st PVOL+3
	out CDVOL+3
	ld PV
	jnz check
	ld CDB
	cmp #$08
	jz rg1
	cmp #$28
	jz rg1
	ld N			; the data, from the window
	or N+1
	jz tostat
	ld N
	sub #1
	st N
	ld N+1
	sbc #0
	st N+1
	ld #0
	st N+2
	st POS+1
	st POS+2
	st POS+3
	st WLB
	st WLB+1
	st WLB+2
	ld #16
	st POS
	ld #12
	st WVD
	st WDF			; if it is cut off: not the image
	ld #4
	st TM
	ld #1
	jmp tdgo
; no reply: a Main that does not know this
cdnone:	ld CDB
	cmp #$1B
	jz tostat
	cmp #$15
	jz tostat
	cmp #$08
	jz rg1
	cmp #$28
	jz rg1
	ld #$20
	jmp ill
; request A of block FFFFxx, to its end
cdreq:	st B
	ld #$FF
	out LBA1
	out LBA2
	jmp sdreq
; the buffer's half 1
cdbp:	ld #$10
	out BPH
	ld #0
	out BPL
	ret
; TQ = POS
tqpos:	ld POS
	st TQ
	ld POS+1
	st TQ+1
	ld POS+2
	st TQ+2
	ld POS+3
	st TQ+3
	ret
; A and a 0 to the buffer
bz:	out BUF
	ld #0
	out BUF
	ret
