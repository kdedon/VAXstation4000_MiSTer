; Pointers with an index, @disp(Rn)[Rx]: every size, read, written, modified and as
; an address, two in one instruction, pointers across a quadword and just stored.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#^x9000, r6
	movl	#300, r7
f1:	mull2	#69069, r8
	incl	r8
	movl	r8, (r6)+
	sobgtr	r7, f1
	moval	@#^x8000, r11
	movl	#400, r10
loop:	mull2	#69069, r8
	incl	r8
	ashl	#-9, r8, r9
	bicl3	#^xFFFFFFC0, r9, r6
	addl2	#^x9100, r6
	ashl	#-6, r9, r9
	bicl3	#^xFFFFFFE0, r9, r2
	ashl	#-5, r9, r9
	bicl3	#^xFFFFFFF8, r9, r3
	mnegl	r2, r4
	movl	r6, 4(r11)
	movl	@4(r11)[r2], r5
	addl2	@4(r11)[r4], r5
	movl	r6, 18(r11)
	movzbl	@18(r11)[r2], r0
	addl2	r0, r5
	cvtwl	@^x12(r11)[r4], r0
	addl2	r0, r5
	movl	r6, 22(r11)
	addl2	@22(r11)[r3], r5
	movb	r8, @4(r11)[r3]
	movw	r8, @18(r11)[r2]
	incl	@4(r11)[r3]
	addb2	r2, @4(r11)[r4]
	decw	@^x204(r11)[r3]
	moval	@4(r11)[r2], ^x204(r11)
	movaq	@22(r11)[r4], r1
	addl2	r1, r5
	movl	@4(r11)[r2], @^x204(r11)[r3]
	addl3	@4(r11)[r3], @18(r11)[r4], @^x204(r11)[r2]
	cmpl	@4(r11)[r2], @22(r11)[r2]
	beql	l1
	incl	r5
l1:	bicl3	#7, r6, 32(r11)
	movq	@32(r11)[r3], r0
	addl2	r0, r5
	addl2	r1, r5
	clrq	@32(r11)[r4]
	pushl	@4(r11)[r2]
	pushal	@4(r11)[r4]
	addl2	(sp)+, r5
	addl2	(sp)+, r5
	movc3	#9, @4(r11)[r3], @^x300(r11)[r2]
	movc5	#3, @4(r11)[r3], #0, @36(r11)[r3], @^x300(r11)[r2]
	bicl3	#^xFFFFFFF8, r9, r3
	addl3	#4, r3, r2
	movl	@4(r11)[r2], r2
	addl2	r2, r5
	movl	@tab[r3], r0
	addl2	r0, r5
; bit tests, the position in a register, also negative and far
	ashl	#-7, r8, r0
	bicl3	#^xFFFFFC00, r0, r1
	bbs	r1, (r6), b1
	incl	r5
b1:	mnegl	r1, r2
	bbc	r2, 60(r6), b2
	addl2	#2, r5
b2:	bbs	r1, @#^x9100, b3
	addl2	#4, r5
b3:	insv	r8, #0, #11, r1
	bbs	r1, ^x100(r6), b4
	addl2	#8, r5
b4:	bicl2	#^xFFFFFFE0, r1
	bbs	r1, r8, b5
	addl2	#16, r5
b5:	movl	r8, (r6)
	bbs	r1, (r6)[r3], b6
	addl2	#32, r5
b6:	incl	r1
	bbc	r1, (r6), b7
	addl2	#64, r5
b7:	movl	r6, 4(r11)
	bbs	r2, @4(r11), b8
	addl2	#128, r5
b8:	movl	r6, 22(r11)
	bbc	r1, @22(r11), b9
	addl2	#256, r5
b9:	bbc	r3, r5, c1
	incl	r5
c1:	mull3	#4, r3, r0
	bbs	r0, r8, c2
	addl2	#2, r5
c2:	movl	r5, @#^xA800
	sobgtr	r10, more
	halt
more:	brw	loop
	.align	2
tab:	.long	^x9000
	.org	^x8024
	.long	^x8040
	.org	^x8040
	.word	1, 5, 9, 13, 20, 0, 8, 7
	.org	^x8204
	.long	^x9200
	.org	^x8300
	.long	^x9800
