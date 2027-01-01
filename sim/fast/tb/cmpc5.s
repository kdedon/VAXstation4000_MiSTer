; CMPC5: every pair of lengths and starts, the shorter string first or second, equal
; with the fill behind, one byte changed anywhere in either or behind the shorter;
; none of either, 4096 bytes and more; PROBE's operands are in tests/mmu.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#^x9000, r7
	movl	#^x9400, r11
	movl	#500, r10
loop:	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r0
	bicl3	#^xFFFFFFC0, r0, r6		; lengths
	ashl	#-6, r0, r0
	bicl3	#^xFFFFFFC0, r0, r9
	ashl	#-6, r0, r0
	bicl3	#^xFFFFFFF8, r0, r1		; starts
	addl3	r1, #^x9000, r7
	ashl	#-3, r0, r0
	bicl3	#^xFFFFFFF8, r0, r1
	addl3	r1, #^x9400, r11
	bbc	#30, r8, dif
	movl	r6, r9				; the same length, now and then
dif:	movc5	#0, (sp), r8, #80, @#^x9000	; both full of the fill
	movc5	#0, (sp), r8, #80, @#^x9400
	movl	#^x9900, r1
	movc3	#24, start, (r7)		; and 24 bytes the same, or as many as there are
	cmpl	r6, #24
	bgequ	s1
	subl3	r6, #24, r2
	addl3	r6, r7, r3
	movc5	#0, (sp), r8, r2, (r3)
s1:	movl	#24, r2
	cmpl	r9, r2
	bgequ	s2
	movl	r9, r2
s2:	cmpl	r6, r2
	bgequ	s3
	movl	r6, r2
s3:	movc3	r2, start, (r11)
	bsbw	cmp
	ashl	#-20, r8, r4
	bicl2	#^xFFFFFFC0, r4
	xorb2	#^x81, (r11)[r4]
	bsbb	cmp
	xorb2	#^x81, (r11)[r4]
	xorb2	#^x10, (r7)[r4]
	bsbb	cmp
	incb	(r11)[r4]
	bsbb	cmp
	sobgtr	r10, more
	brb	long
more:	brw	loop
; both ways round, codes and registers used at once
cmp:	movl	r4, -(sp)
	movl	r6, @#^xA000
	movb	r8, @#^xA004
	cmpc5	r6, (r7), r8, r9, (r11)
	blss	c1
	addl2	#3, r5
c1:	addl2	r0, r5
	addl2	r3, r5
	addl2	r2, r5
	addl2	r1, r5
	cmpc5	r9, (r11), @#^xA004, @#^xA000, (r7)
	bgtru	c2
	addl2	#7, r5
c2:	movl	(r1), r4
	movl	-1(r3), r4
	addl2	r4, r5
	mull2	#5, r2
	addl2	r2, r5
	movl	r5, @#^xA008
	movl	(sp)+, r4
	rsb
long:	movc5	#0, (sp), #32, #4096, @#^x10000
	movc5	#0, (sp), #32, #4096, @#^x12001
	cmpc5	#4096, @#^x10000, #32, #4096, @#^x12001
	cmpc5	#0, @#^x10000, #32, #4096, @#^x12001
	cmpc5	#4096, @#^x10000, #32, #0, @#^x12001
	cmpc5	#4096, @#^x10000, #31, #0, @#^x12001
	movb	#1, @#^x12FFF
	cmpc5	#4096, @#^x10000, #32, #4095, @#^x12001
	cmpc5	#4095, @#^x12001, #32, #4090, @#^x10000
	cmpc5	#4096, @#^x10000, #32, #4097, @#^x12001
	cmpc5	#4097, @#^x12000, #32, #1, @#^x10000
	cmpc5	#0, (r7), #1, #0, (r11)
	bneq	e1
	incl	r5
e1:	movl	#^x9000, r7
	cmpc5	#8, (r7)+, #1, #9, (r7)+
	halt
