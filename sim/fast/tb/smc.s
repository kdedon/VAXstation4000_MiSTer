; A call and a branch whose displacements are rewritten. MTPR forgets the
; fetched code, as REI would; the predictions stay and must be found wrong.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#400, r10
	moval	p0, r2
	moval	p1, r3
	moval	ca+7, r4
	subl2	r4, r2
	subl2	r4, r3
	moval	ca+3, r6
loop:	mull2	#69069, r8
	incl	r8
	movl	r2, r5
	bitl	#^x3000, r8
	bneq	l1
	movl	r3, r5
l1:	movl	r5, (r6)
	ashl	#-14, r8, r5
	bicl2	#^xFFFFFFFD, r5
	movb	r5, br+1
	mtpr	#0, #^x3A
	movl	#6, r9
l2:
ca:	calls	#0, p0
	addl2	#1, r7
br:	brb	b1
	incl	r7
b1:	incl	r7
	incl	r7
	sobgtr	r9, l2
	sobgtr	r10, loop
	halt
	.align	2
p0:	.word	0
	addl2	#3, r7
	ret
	.align	2
p1:	.word	0
	addl2	#5, r7
	ret
