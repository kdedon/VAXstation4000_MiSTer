; bcache.s - the second-level cache with force hit, seen by a program: `make -C sim/ka49 bcache`.
; The code is in the ROM, which force hit leaves alone.
; LEDs: 1n while test n runs, En if it failed, AA at the end.
;   1  main memory 0-3FFFF written, some of it still in the caches; how long a loop takes
;   2  force hit: longwords to 0-7FFF, 3F000-3FFFF and past the end of memory read back,
;      also 256 KB and more further on; bytes, words, unaligned, across a page
;   3  check bits: the syndrome of the block's last quadword, for software's and right ones
;   4  force hit off: main memory as it was, the loop as fast as before
;   5  on again: the cache's data is still there, and what main memory got since is not
LEDS	= ^x25800004
SCB	= ^x60000
CCTL	= ^xA0
BCDECC	= ^xA2
BCEDECC	= ^xA8
	.org	^x20040000
	mtpr	#31, #18
	mtpr	#^x8E, #^x7D		; the board's interval timer
	movl	#^x64000, sp
	movl	#SCB, r1
	mtpr	r1, #17
fill:	movab	unexp+1, (r1)+
	cmpl	r1, #SCB+^x400
	blssu	fill
	mtpr	#^xFFF00000, #^x19
	mtpr	#^x11, #^x18		; ICR counts microseconds

	movl	#1, r11
	mcomb	#^x11, @#LEDS
	clrl	r1
pat:	mcoml	r1, (r1)+
	cmpl	r1, #^x40000
	blssu	pat
	bsbw	loop
	movl	r0, r10			; warm caches from the second time on
	bsbw	loop
	movl	r0, r10

	movl	#2, r11
	mcomb	#^x12, @#LEDS
	mtpr	#^x51, #CCTL
	clrl	r1
w2:	addl3	#^x12345678, r1, (r1)
	addl2	#4, r1
	cmpl	r1, #^x8000
	bneq	n2
	movl	#^x3F000, r1
n2:	cmpl	r1, #^x40000
	blssu	w2
	clrl	r1
	movl	#^x2A40000, r2
	movl	#^x1FC0000, r3
	brb	r2l
far2:	brw	bad2
r2l:	addl3	#^x12345678, r1, r0
	cmpl	r0, (r1)
	bneq	far2
	cmpl	r0, (r2)+
	bneq	far2
	cmpl	r0, (r3)+
	bneq	far2
	addl2	#4, r1
	cmpl	r1, #^x8000
	blssu	r2l
	cmpl	@#^x3F010, #^x12345678+^x3F010
	bneq	far2
	movl	#^x3FFFFFC, r1		; the highest longword of the memory it could have
	cmpl	(r1), #^x12345678+^x3FFFC
	bneq	far2
	movb	#^x5A, @#^x1001
	cmpl	@#^x1000, #^x12345A78
	bneq	bad2
	movw	#^xBEEF, @#^x1002
	cmpl	@#^x1000, #^xBEEF5A78
	bneq	bad2
	movl	#^x01020304, @#^x11FE	; across a page
	cmpl	@#^x11FC, #^x03046874
	bneq	bad2
	cmpl	@#^x1200, #^x12340102
	bneq	bad2
	cmpl	@#^x11FE, #^x01020304
	bneq	bad2
	movc5	#0, #0, #^x77, #37, @#^x2003
	cmpl	@#^x2000, #^x77347678
	bneq	bad2
	cmpl	@#^x2024, #^x77777777
	bneq	bad2
	cmpl	@#^x2028, #^x123476A0
	beql	t3
bad2:	bsbw	fail

t3:	movl	#3, r11
	mcomb	#^x13, @#LEDS
	mtpr	#^x1D1, #CCTL
	mtpr	#0, #BCDECC
	movq	#0, @#^x3000		; even address parity
	movq	#0, @#^x3008		; odd
	movl	@#^x3008, r0		; block 1-2-3-0
	mfpr	#BCEDECC, r1
	cmpl	r1, #^x02000200
	bneq	bad3
	movl	@#^x3010, r0
	mfpr	#BCEDECC, r1
	cmpl	r1, #^x02C003C0
	bneq	bad3
	mtpr	#^x02000200, #BCDECC
	movl	#1, @#^x3000		; bit 0 counts in 0, 1, 4, 5, 6: 73
	movl	@#^x3008, r0
	mfpr	#BCEDECC, r1
	cmpl	r1, #^x01C000C0
	bneq	bad3
	mtpr	#^xD1, #CCTL
	movl	#1, @#^x3000
	movl	@#^x3008, r0
	mfpr	#BCEDECC, r1
	beql	t4
bad3:	bsbw	fail

t4:	mtpr	#^x10, #CCTL
	movl	#4, r11
	mcomb	#^x14, @#LEDS
	bsbw	loop
	bsbw	loop
	subl2	r10, r0
	cmpl	r0, #8
	bgtr	bad4
	clrl	r1
cmp:	mcoml	(r1), r2
	cmpl	r2, r1
	bneq	bad4
	addl2	#4, r1
	cmpl	r1, #^x40000
	blssu	cmp
	brb	t5
bad4:	bsbw	fail

t5:	movl	#5, r11
	mcomb	#^x15, @#LEDS
	clrl	@#^x100
	mtpr	#^x11, #CCTL		; enabled, no force hit
	tstl	@#^x100
	bneq	bad5
	mtpr	#^x51, #CCTL
	cmpl	@#^x100, #^x12345778
	bneq	bad5
	movl	#7, @#^x100
	mtpr	#^x11, #CCTL
	tstl	@#^x100
	bneq	bad5
	mcomb	#^xAA, @#LEDS
	brb	.
bad5:	bsbw	fail

; the time of 4000 loads and stores, in microseconds
loop:	movl	#4000, r2
	mfpr	#^x1A, r3
lp:	movl	@#^x50000, @#^x50010
	sobgtr	r2, lp
	mfpr	#^x1A, r0
	subl2	r3, r0
	rsb

fail:	mtpr	#^x10, #CCTL
	bisb3	#^xE0, r11, r0
	mcomb	r0, @#LEDS
	brb	.
	.align	4
unexp:	mcomb	#^xEE, @#LEDS
	brb	.
