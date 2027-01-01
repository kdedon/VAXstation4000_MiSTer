; MOVC3, MOVC5, CMPC3, LOCC and SKPC of all lengths and alignments, overlapping
; both ways, and long; BBS and BBC on registers and memory.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#^x9000, r6
	movl	#200, r7
f1:	mull2	#69069, r8
	incl	r8
	movl	r8, (r6)+
	sobgtr	r7, f1
	movl	#250, r10
loop:	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFFC0, r9, r6
	ashl	#-6, r9, r9
	bicl3	#^xFFFFFFF8, r9, r7
	addl2	#^x9000, r7
	ashl	#-3, r9, r9
	bicl3	#^xFFFFFFF8, r9, r11
	addl2	#^x9800, r11
	movl	r8, (r7)
	movl	#40, r2
	subl3	#7, r6, r2
	addl2	#7, r2
	movc3	r2, (r7), (r11)
	movl	(r11), r9
	addl2	r1, r9
	addl2	r3, r9
	movl	r9, @#^xA000
; overlapping: the target a little above, then a little below
	movc3	r6, (r7), 5(r7)
	movc3	r6, 9(r7), 2(r7)
	movc3	#8, (r7), 8(r7)
	movc3	r6, (r7), (r7)
	bitl	#^x7000, r8
	bneq	l1
	movc3	#256, (r7), ^x400(r7)
	movc3	#257, (r7), ^x401(r7)
	movc3	#300, (r7), ^x402(r7)
l1:	bbs	#0, r8, l2
	incl	r9
l2:	bbc	#31, r8, l3
	incl	r9
l3:	bbs	#17, r8, l4
	incl	r9
l4:	movl	r8, @#^xA008
	bbs	#3, @#^xA008, l5
	incl	r9
l5:	bbc	#30, @#^xA008, l6
	incl	r9
l6:	bbs	#63, @#^xA004, l7
	incl	r9
l7:	moval	@#^xA008, r1
	bbc	#22, (r1), l8
	incl	r9
l8:	movl	#3, r2
	bbs	r2, (r1), l9
	bbc	#9, @#^xA008[r2], l9
	incl	r9
l9:	movl	r9, @#^xA00C
; compares: equal, then one byte changed somewhere, then unaligned
	movc3	r6, (r7), (r11)
	cmpc3	r6, (r7), (r11)
	ashl	#-20, r8, r4
	bicl2	#^xFFFFFFC0, r4
	xorb2	#^x81, (r11)[r4]
	cmpc3	r6, (r7), (r11)
	addl2	r0, r9
	addl2	r3, r9
	cmpc3	r6, 1(r7), (r11)
	bgtru	l10
	incl	r9
l10:	cmpc3	r6, 1(r7), 1(r11)
	blss	l11
	incl	r9
l11:	subl3	#1, r6, r2
	incl	r2
	cmpc3	r2, (r11), (r7)
	cmpc3	#0, (r7), (r7)
	cmpc3	#300, (r7), (r7)
; cleared: every length and start, read back at both ends; after a copy
	movc5	#0, (sp), #0, r6, (r11)
	movc3	r6, (r7), (r11)
	bicl3	#^xFFFFFFF8, r8, r2
	addl2	r11, r2
	movc5	#0, (r7), #0, r6, (r2)
	blss	z1
	incl	r9
z1:	addl2	r1, r9
	addl2	r3, r9
	addl2	-(r3), r9
	addl2	-4(r3), r9
	addl2	4(r3), r9
	movw	r6, @#^xA024
	movc5	#0, (r3), #0, @#^xA024, 1(r11)
	addl2	1(r11), r9
	addl2	-3(r11), r9
	movc5	#0, (r3), #0, #0, (r11)
	bneq	z2
	incl	r9
z2:	movc5	#0, (r3), #0, #300, @#^xA400
	movc5	#2, (r7), #0, #5, (r11)
	movc5	#0, (r7), #3, #5, (r11)
	movc5	#0, (r7), #0, #40, (r11)
	movc3	r6, (r7), (r11)
; filled, copied and filled: every length and start; each byte counts
	bicl3	#^xFFFFFFC0, r8, r2
	movc5	r2, (r7), r8, r6, (r11)
	bneq	z3
	incl	r9
z3:	addl2	r0, r9
	addl2	r1, r9
	addl2	r3, r9
	movc3	#80, (r11), @#^xA500
	addl2	#3, r9
	movc5	#0, (r7), r8, r6, 3(r11)
	bgequ	z4
	incl	r9
z4:	movc3	#80, (r11), @#^xA560
	movc5	#9, 3(r7), #^x20, #40, 5(r11)
	movc3	#80, (r11), @#^xA5B0
	movc5	#20, (r7), #^x20, #40, 9(r7)
	movc5	#20, 9(r7), #^x20, #40, (r7)
	movc5	#7, (r7), r8, #0, (r11)
	addl2	r0, r9
; the character found, or all of it: every length, start and place
	movc5	#0, (r7), #^x41, r6, (r11)
	skpc	#^x41, r6, (r11)
	bneq	z5
	incl	r9
z5:	addl2	r0, r9
	addl2	r1, r9
	locc	#^x42, r6, (r11)
	addl2	r0, r9
	addl2	r1, r9
	ashl	#-22, r8, r4
	bicl2	#^xFFFFFFC0, r4
	movb	#^x42, (r11)[r4]
	locc	#^x42, r6, (r11)
	beql	z6
	incl	r9
z6:	addl2	r0, r9
	addl2	r1, r9
	addl2	r2, r9
	skpc	#^x41, r6, (r11)
	addl2	r0, r9
	addl2	r1, r9
	locc	r8, #60, (r7)
	addl2	r1, r9
	locc	#^x41, #0, (r7)
	addl2	r1, r9
	movl	r9, @#^xA028
; long ones, now and then
	bitl	#^x1F00, r8
	beql	z8
	brw	z7
z8:	movc3	#4096, (r7), ^x2003(r7)
	movc3	#4096, 5(r7), ^x4001(r7)
	cmpc3	#4096, 5(r7), ^x4001(r7)
	addl2	r0, r9
	incb	^x4F00(r7)
	cmpc3	#4096, 5(r7), ^x4001(r7)
	addl2	r0, r9
	addl2	r1, r9
	movc5	#4090, (r7), #^x20, #4096, ^x6002(r7)
	skpc	#0, #4096, ^x6002(r7)
	movc5	#0, (r7), #0, #4096, ^x6002(r7)
	skpc	#0, #4099, ^x6002(r7)
	addl2	r0, r9
	addl2	r1, r9
	locc	#^x99, #^x1400, ^x6002(r7)
	addl2	r0, r9
	addl2	r1, r9
	movc3	#4097, (r7), ^x2003(r7)
	movc3	#4096, (r7), 4095(r7)
	movc3	#4096, 4095(r7), (r7)
	movl	r9, @#^xA02C
z7:
; operands stored just before
	bicl3	#^xFFFFFFF8, r8, @#^xA020
	casel	@#^xA020, #0, #0
cv:	.word	8
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	movw	r6, @#^xA024
	cmpc3	@#^xA024, (r7), (r11)
	movw	r6, @#^xA024
	movc3	@#^xA024, (r7), (r11)
; a case: in range, one past, far out, negative
	bicl3	#^xFFFFFFF8, r8, r2
	addl3	r2, #90, r3
	casel	r3, #92, #3
ct:	.word	c0-ct, c1-ct, c2-ct, c3-ct
	addl2	#7, r9
	brb	c4
c0:	incl	r9
c1:	incl	r9
	casel	r2, #0, r2
cu:	.word	cu-cu+16, cu-cu+16, cu-cu+16, cu-cu+16, cu-cu+16, cu-cu+16, cu-cu+16, cu-cu+16
c2:	incl	r9
c3:	incl	r9
; bytes and words: what is above the operand's size does not count
c4:	bisl3	#^x100, r8, r4
	insv	r2, #0, #8, r4
	addb3	#^xFD, r2, r3
	caseb	r4, r3, #6
cb1:	.word	c5-cb1, c6-cb1, c7-cb1, c5-cb1, c6-cb1, c7-cb1, c5-cb1
	addl2	#9, r9
	brw	c8
c5:	incl	r9
c6:	incl	r9
c7:	incl	r9
	caseb	r8, r5, #63
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
	.word	128, 128, 128, 128, 128, 128, 128, 128
c8:	blss	c9
	addl2	#3, r9
c9:	insv	r2, #0, #16, r4
	casew	r4, #^xFFFD, #^x8009
cw1:	.blkw	3
	.word	d1-cw1, d2-cw1, d3-cw1, d4-cw1, d1-cw1, d2-cw1, d3-cw1, d4-cw1
	addl2	#99, r9
d1:	bgeq	d5
	incl	r9
d2:	incl	r9
d3:	incl	r9
d4:	incl	r9
d5:	movl	r9, @#^xA010
	sobgtr	r10, more
	halt
more:	brw	loop
