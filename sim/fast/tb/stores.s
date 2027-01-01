; Loads close behind stores: to the same bytes twice, of other sizes, overlapping,
; behind several stores,
; and behind a store that a wrongly predicted branch took back.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x9000, r6
	movl	#^x01234567, r8
	movl	#1000, r10
loop:	mull2	#69069, r8
	incl	r8
	movl	r8, (r6)
	movl	r10, (r6)
	movl	(r6), r0
	movl	r8, (r6)
	addl2	(r6), r0
	movb	r10, (r6)
	addl2	(r6), r0
	movb	r8, 1(r6)
	movw	r10, (r6)
	movzwl	(r6), r1
	movzbl	1(r6), r2
	addl2	r1, r0
	addl2	r2, 4(r6)
	addl2	4(r6), 4(r6)
	addl3	4(r6), r0, 8(r6)
	xorl2	8(r6), r0
	movl	r0, 12(r6)
	movw	r8, 14(r6)
	movl	12(r6), r3
	movb	r10, 12(r6)
	cmpb	12(r6), r10
	beql	s0
	halt
s0:
; the store after the branch is often taken back
	movl	r8, 16(r6)
	bitl	#^x10000, r8
	bneq	s1
	movl	r10, 16(r6)
s1:	movl	16(r6), r4
	bitl	#^x40000, r8
	beql	s2
	clrl	16(r6)
	incl	16(r6)
s2:	addl2	16(r6), r4
	movl	r4, 20(r6)
	movl	r8, 24(r6)
	movl	r0, 28(r6)
	movl	r1, 32(r6)
	movl	r2, 36(r6)
	movl	r3, 40(r6)
	addl2	20(r6), r4
	addl2	24(r6), r4
	addl2	40(r6), r4
; the first of three to six stores in a row, at once; CLRL stores every clock
	movl	r8, 44(r6)
	clrl	48(r6)
	clrl	52(r6)
	addl2	44(r6), r4
	movl	r8, 44(r6)
	clrl	48(r6)
	clrl	52(r6)
	clrl	56(r6)
	addl2	44(r6), r4
	movl	r8, 44(r6)
	clrl	48(r6)
	clrl	52(r6)
	clrl	56(r6)
	clrl	60(r6)
	addl2	44(r6), r4
	movl	r8, 44(r6)
	clrl	48(r6)
	clrl	52(r6)
	clrl	56(r6)
	clrl	60(r6)
	clrl	64(r6)
	addl2	44(r6), r4
; a store that waits for its branch, then a load of it
	movl	#5, 60(r6)
s3:	sobgtr	60(r6), s4
s4:	addl2	60(r6), r4
	sobgeq	60(r6), s3
; a pointer whose second byte has just been stored, to a byte
	movl	#^x9100, @#^x9200
	movl	r8, @#^x9000
	mull3	r8, r0, r1
	mull3	r8, r1, r2
	movb	#^x90, @#^x9201
	movzbl	@^x9200, r1
	addl2	r1, r4
	addl2	#4, r6
	bicl2	#^x40, r6
	sobgtr	r10, more
	halt
more:	brw	loop
