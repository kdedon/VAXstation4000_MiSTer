; badpc - the pipeline changes IPL and the codes, then jumps past the end of
; memory: the machine check's frame must have the PSL and PC of that moment.
; R8 counts wrong frames.
;@ noref board=skip clocks=2000000
;@ expect=R8:0,R11:0
SCBB	= ^x11
IPL	= ^x12
	.org	^x1000
start:	movl	#^xE000, sp
	mtpr	#0, #SCBB
	movab	mchk, @#^x4
	clrl	r8
	movl	#40, r11
loop:	bicl3	#^xFFFFFFF0, r11, r5		; another IPL each time
	incl	r5
	mtpr	r5, #IPL
	movl	#^xE000, sp
	movl	r11, r6
	movl	#^x10000000, r9
	bbs	#0, r11, odd
	ashl	#16, r5, r7
	bisl2	#^x04000004, r7			; IS, Z
	clrl	r6
	jmp	(r9)
odd:	ashl	#16, r5, r7
	bisl2	#^x04000009, r7			; IS, N, C
	mnegl	#1, r6
	jmp	(r9)
	.align	4
mchk:	movl	(sp)+, r0
	addl2	r0, sp
	cmpl	(sp), r9
	bneq	bad
	cmpl	4(sp), r7
	beql	next
bad:	incl	r8
next:	sobgtr	r11, loop
	halt
