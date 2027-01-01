; iplreq - an interrupt waits when MTPR lowers IPL: it comes before the next
; instruction, whatever that is and however long the pipeline has been running
;@ clocks=400000
;@ expect=R8:0,R9:0,R11:0
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r0
	movab	bad, r1
fill:	movl	r1, (r0)+
	cmpl	r0, #^x200
	blss	fill
	movab	isr, @#^x90			; software level 4
	mtpr	#0, #17
	clrl	r6
	clrl	r8
	clrl	r9
	movl	#40, r11
loop:	clrl	r7
	mtpr	#31, #18
	mtpr	#4, #20
	incl	r3
	addl2	r3, r4
	addl2	r3, r4
	movab	n1, r2
	mtpr	#0, #18
n1:	incl	r7
	incl	r7
	incl	r7
	mtpr	#31, #18
	mtpr	#4, #20
	clrl	r7
	movl	#0, r5
	movab	n2, r2
	addl2	r3, r4
	addl2	r3, r4
	mtpr	r5, #18
n2:	movl	#5, r7
	movl	#6, r7
	mtpr	#31, #18
	clrl	r7
	mtpr	#4, #20
	mfpr	#18, r5
	movab	n3, r2
	mtpr	#3, #18
n3:	brb	n4
n4:	incl	r7
	mtpr	#31, #18
	sobgtr	r11, loop
	halt
	.align	4
isr:	incl	r6
	cmpl	(sp), r2			; the PC pushed
	beql	i1
	incl	r8
i1:	tstl	r7
	beql	i2
	incl	r9
i2:	rei
	.align	4
bad:	halt
