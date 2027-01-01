; brk.s - a break on line 3 enters the console, a character does not.
; An image of its own in place of the boot ROM; `make -C sim/ka49 brk`.
; LEDs: 11 at the start, B0 + the halts so far at each halt by the pin, EE for
; any other, C1 when a character arrived without a framing error.
LEDS	= ^x25800004
CSR	= ^x25000000
RBUF	= ^x25000004
	.org	^x20040000
	mfpr	#^x2B, r0		; SAVPSL <13:8>
	extzv	#8, #6, r0, r0
	cmpl	r0, #3
	beql	start
	cmpl	r0, #2
	bneq	bad
	incl	r10
	bisl3	#^xB0, r10, r1
	mcomb	r1, @#LEDS
	brb	wait
bad:	mcomb	#^xEE, @#LEDS
	brb	.
start:	mtpr	#31, #18
	mtpr	#^x8E, #^x7D
	movl	#^x20000, sp
	mtpr	#^x1F000, #4
	clrl	r10
	mcomb	#^x11, @#LEDS
	movw	#^x1E1B, @#RBUF		; line 3, 9600 baud, 8 bits
	movw	#^x20, @#CSR
wait:	movw	@#RBUF, r5
	bbc	#15, r5, wait
	bitw	#^x2000, r5
	bneq	wait
	mcomb	#^xC1, @#LEDS
	brb	wait
