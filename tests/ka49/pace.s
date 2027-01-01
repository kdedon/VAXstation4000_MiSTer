; pace.s - what the slower models' pauses must leave alone, with the instructions
; of DEC's self-tests; `make -C sim/ka49 pace`. An image in place of the boot ROM.
;   A  IT: interrupts of 1.001 ms during 10,000 writes to the LEDs; the ROM makes
;      100,000 and wants 128 to 187. LEDs: the count, times 10 in its test
;   B  LCSPX subtest 7: the scan processor's reset, the test output low at the next
;      instruction, high within 4095 passes. Again after 0 to 599 passes of a loop,
;      so at every phase of the pauses. LEDs: BB, then failures, 0 to 255
;   C  the console driver's wait: starts a drawing, clears the status bits, then waits
;      for them, 131,070 passes if they came before. A box of 12 x 1, at 600 phases.
;      LEDs: CC, then failures, DD, then the fewest passes that a wait took
LEDS	= ^x25800004
SCB	= ^x10000
TBC	= ^x39B00000
CNT	= ^x27000000
	.org	^x20040000
	mtpr	#31, #18
	mtpr	#^x8E, #^x7D		; the board's interval timer
	movl	#^x20000, sp
	mtpr	#^x1F000, #4
	mtpr	#SCB, #17
	movab	tick+1, @#SCB+^xC0
	clrl	@#CNT
	clrl	@#CNT
	mtpr	#^xFFFFFC17, #^x19
	mtpr	#^x10, #^x18
	mtpr	#^x80000041, #^x18
	mtpr	#^x15, #18
	movl	#10000, r2
led:	mcomb	#^x71, @#LEDS
	sobgtr	r2, led
	mtpr	#^x1F, #18
	mtpr	#0, #^x18
	extzv	#9, #17, @#CNT, r0
	mcomb	r0, @#LEDS

	mtpr	#^xFFF00000, #^x19
	mtpr	#^x11, #^x18
	clrl	r10
	clrl	r11
	movl	#TBC, @#^x8000
phase:	movl	r11, r1
	beql	sub
wait:	sobgtr	r1, wait
sub:	movl	@#^x8000, r5
	bisb2	#16, ^xC(r5)
	movl	@#^x8000, r2
	bicb2	#16, ^xC(r2)
	movl	@#^x8000, r5
	extzv	#7, #1, ^xC0003(r5), r2
	cmpl	r2, #1
	beql	bad
	movzwl	#^xFFF, r6
low:	movl	@#^x8000, r2
	extzv	#7, #1, ^xC0003(r2), r2
	cmpl	r2, #1
	beql	next
	decl	r6
	bneq	low
bad:	incl	r10
next:	acbl	#599, #1, r11, phase
	mcomb	#^xBB, @#LEDS
	mcomb	r10, @#LEDS

	clrl	r10
	clrl	r11
	movl	#255, r9
	movl	#^x39302000, @#^x8004
	movl	@#^x8004, r0
	movl	#^x1F, @#TBC+^xC
	clrl	@#TBC+^xC
	movl	#^x05000500, ^x1E8(r0)
	movl	#^xFF000000, ^x0E0(r0)
	movl	#^x01010101, ^x1F0(r0)
	movl	#^x20102003, ^x270(r0)
draw:	movl	r11, r1
	beql	box
idle:	sobgtr	r1, idle
box:	movl	@#^x8004, r0
	movl	#^x848A4648, ^x1EC(r0)
	clrl	^x1D0(r0)
	clrl	^x1D4(r0)
	movl	#^xC0000, ^x1D8(r0)
	movl	#^x10000, ^x1DC(r0)
	movl	#^xFF000000, ^x1E0(r0)
	clrl	^x260(r0)
	movzwl	#^x2019, ^x1FC(r0)
	movl	@#^x8000, r3
	movl	#3, ^x18(r3)
	movl	^x100(r0), r2
	movl	#300, r3
	movl	@#^x8000, r1
	bbc	#0, ^x18(r1), poll
	bbs	#1, ^x18(r1), drawn
poll:	decl	r3
	beql	lost
	movl	@#^x8000, r1
	bbc	#0, ^x18(r1), poll
	bbc	#1, ^x18(r1), poll
	brb	drawn
lost:	incl	r10
drawn:	subl3	r3, #300, r3
	cmpl	r3, r9
	bgeq	more
	movl	r3, r9
more:	acbl	#599, #1, r11, draw
	mcomb	#^xCC, @#LEDS
	mcomb	r10, @#LEDS
	mcomb	#^xDD, @#LEDS
	mcomb	r9, @#LEDS
	mcomb	#^xAA, @#LEDS
	halt
	.align	4
tick:	mtpr	#^x80, #^x18
	extzv	#9, #17, @#CNT, r0
	incl	r0
	movl	r0, @#CNT
	mtpr	#^x41, #^x18
	rei
