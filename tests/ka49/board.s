; board.s - parts of the KA49 board as its console ROM's self-tests use them.
; An image of its own in place of the boot ROM; `make -C sim/ka49 board`.
; LEDs: 1n while test n runs, En if it failed, AA at the end.
;   1  option ROM as the loader stored it: word n holds n xor 5AA5; the same
;      longword at 20140000, where VMS's driver looks for <30>, no timeout
;   2  1000 writes to the LEDs in a loop take 1.28 to 1.87 ms
;   3  serial lines 0-2 looped back, 6 characters each by interrupts, both
;      handlers clearing INT_REQ<3>, the transmit one slow enough for a
;      character to arrive meanwhile
;   4  graphics interrupt at vertical blank finish, frames of 33 lines: IPL 15,
;      vector 14C, once a frame, handled as VMS's driver does
LEDS	= ^x25800004
CSR	= ^x25000000
RBUF	= ^x25000004
TCR	= ^x25000008
TDR	= ^x2500000C
INTMSK	= ^x25C00008
INTCLR	= ^x25C0000C
SCB	= ^x10000
SENT	= ^x100				; a longword for each line
GOT	= ^x110
GFX	= ^x120
TBC	= ^x39B00000
	.org	^x20040000
	mtpr	#31, #18
	mtpr	#^x8E, #^x7D		; the board's interval timer
	movl	#^x20000, sp
	mtpr	#^x1F000, #4
	mtpr	#SCB, #17
	movl	#SCB, r1
fill:	movab	unexp+1, (r1)+
	cmpl	r1, #SCB+^x200
	blssu	fill
	movab	rx+1, @#SCB+^x150
	movab	tx+1, @#SCB+^x154
	movab	gfx+1, @#SCB+^x14C
	mtpr	#^xFFF00000, #^x19
	mtpr	#^x11, #^x18		; ICR counts microseconds

	movl	#1, r11
	mcomb	#^x11, @#LEDS
	movl	#^x39BC0000, r1
	clrl	r2
opt:	xorl3	#^x5AA5, r2, r3
	cmpw	r3, (r1)+
	bneq	bad1
	addl2	#2, r1
	aoblss	#1024, r2, opt
	cmpl	@#^x20140FFC, @#^x39BC0FFC
	bneq	bad1
	bbc	#6, @#^x20140003, bad1
	brb	t2
bad1:	bsbw	fail

t2:	movl	#2, r11
	mcomb	#^x12, @#LEDS
	movl	#1000, r2
	mfpr	#^x1A, r3
led:	mcomb	#^x12, @#LEDS
	sobgtr	r2, led
	mfpr	#^x1A, r4
	subl2	r3, r4
	cmpl	r4, #1280
	blss	bad2
	cmpl	r4, #1880
	blss	t3
bad2:	bsbw	fail

t3:	movl	#3, r11
	mcomb	#^x13, @#LEDS
	movl	#GOT+12, r1
zero:	clrl	-(r1)
	cmpl	r1, #SENT
	bgtru	zero
	movw	#^x1E18, @#RBUF		; 9600 baud, 8 bits
	movw	#^x1E19, @#RBUF
	movw	#^x1E1A, @#RBUF
	movb	#8, @#INTCLR
	movb	#8, @#INTMSK
	movw	#^x4068, @#CSR		; loopback, scan, both interrupts
	bisw2	#7, @#TCR
	mfpr	#^x1A, r3
	addl2	#14000, r3
	mtpr	#8, #18
wait:	mfpr	#^x1A, r4
	cmpl	r4, r3
	blssu	wait
	mtpr	#31, #18
	clrw	@#CSR
	clrb	@#INTMSK
	movl	#GOT, r1
	movl	#3, r2
chk:	cmpl	(r1)+, #6
	bneq	bad3
	sobgtr	r2, chk
	brb	t4
bad3:	bsbw	fail

t4:	movl	#4, r11
	mcomb	#^x14, @#LEDS
	clrl	@#GFX
	clrl	@#TBC+^x100
	movl	#^x001A0018, @#TBC+^x110
	movl	#^x00200010, @#TBC+^x114
	movl	#^x30, @#TBC+^x100
	mnegl	#1, @#TBC+^x18
	movl	#^x10, @#TBC+^x14
	movb	#4, @#INTCLR
	movb	#4, @#INTMSK
	mfpr	#^x1A, r3
	addl2	#2400, r3
	mtpr	#8, #18
wait4:	mfpr	#^x1A, r4
	cmpl	r4, r3
	blssu	wait4
	mtpr	#31, #18
	clrb	@#INTMSK
	clrl	@#TBC+^x14
	cmpl	@#GFX, #4
	blss	bad4
	cmpl	@#GFX, #6
	bleq	end
bad4:	bsbw	fail
end:	mcomb	#^xAA, @#LEDS
	brb	.

fail:	bisl3	#^xE0, r11, r0
	mcomb	r0, @#LEDS
	rsb

	.align	4
rx:	movw	@#CSR, r5
	bbc	#7, r5, rxend
	movb	#8, @#INTCLR
	movw	@#RBUF, r5
	extzv	#8, #2, r5, r6
	incl	@#GOT[r6]
	brb	rx
rxend:	rei

	.align	4
tx:	movw	@#CSR, r5
	bbc	#15, r5, txend
	mfpr	#^x1A, r7
	addl2	#300, r7
slow:	mfpr	#^x1A, r8
	cmpl	r8, r7
	blssu	slow
	movb	#8, @#INTCLR
	extzv	#8, #2, r5, r6
	cmpl	@#SENT[r6], #6
	bgequ	txoff
	incl	@#SENT[r6]
	movb	@#SENT[r6], @#TDR
	brb	tx
txoff:	ashl	r6, #1, r7
	bicw2	r7, @#TCR
	brb	tx
txend:	rei

	.align	4
gfx:	pushr	#^x3F
	mfpr	#18, r0
	cmpl	r0, #^x15
	bneq	gfxbad
	bbc	#6, @#^x20140003, gfxbad
gfxlp:	movl	@#TBC+^x18, r3
	mcoml	@#TBC+^x14, r0
	bicl2	r0, r3
	beql	gfxend
	movl	r3, @#TBC+^x18
	brb	gfxlp
gfxend:	incl	@#GFX
gfxbad:	popr	#^x3F
	rei

	.align	4
unexp:	mcomb	#^xEE, @#LEDS
	brb	.
