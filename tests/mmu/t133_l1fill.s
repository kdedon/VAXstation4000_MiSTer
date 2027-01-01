; t133_l1fill - a load from one quadword of a line that is in no cache, and close behind
; it a store to the other, which comes from the memory later. All must be read back as
; stored. Both orders, all sizes, a store over the quadwords' border, 0 to 7 instructions
; in between.
;@ dump=8000:200
LN	= ^x100000
	.org	^x1000
start:	movl	#^x7000, sp
	movl	#LN, r6
	movl	#^x5A5A1234, r5
	movl	#32, r2
	movl	#^x11223344, r4
	clrl	r3
	clrl	r7
	movl	(r6), r1
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 11(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 9(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 8(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movb	r5, 3(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movw	r5, 1(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, (r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movl	r5, 6(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	4(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	8(r6), r1
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	incl	r3
	movq	r4, 12(r6)
	addl2	r1, r7
	addl2	r2, r6
	movl	#LN, r6				; read back
	movl	#^x8000, r8
	movl	#128, r9
back:	movl	(r6), (r8)+
	movl	4(r6), (r8)+
	movl	8(r6), (r8)+
	movl	12(r6), (r8)+
	addl2	r2, r6
	sobgtr	r9, back
	halt
