; quad.s - MOVQ, CLRQ, MOVAQ: registers, both alignments, stack, a base just
; written, data just stored, the last longwords of a page

DAT	= ^x9000

	.org	^x1000
start:	movl	#^x100000, sp
	movl	#DAT, r6
	movl	#1, r7
	movl	#200, r8
f:	mull2	#69069, r7
	incl	r7
	movl	r7, (r6)+
	sobgtr	r8, f
	movl	#6, r10
loop:	movl	#DAT, r6
	moval	DAT+^x40, DAT+20
	movl	#3, r9
	movl	#DAT+^x64, r11
	movl	#^x11112222, r2
	movl	#^x33334444, r3
	movq	r2, -(sp)
	pushl	r3
	pushl	r2
	moval	DAT+^x1f4, DAT+24
	movq	(r6), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	(r6), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	(r6), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	(r6), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	(r6), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	(r6), ^x90(r6)[r9]
	movq	(r6), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	(r6), @24(r6)
	movq	(r6), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	4(r6), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	4(r6), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	4(r6), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	4(r6), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	4(r6), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	4(r6), ^x90(r6)[r9]
	movq	4(r6), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	4(r6), @24(r6)
	movq	4(r6), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	8(r6), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	8(r6), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	8(r6), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	8(r6), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	8(r6), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	8(r6), ^x90(r6)[r9]
	movq	8(r6), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	8(r6), @24(r6)
	movq	8(r6), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	12(r6), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	12(r6), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	12(r6), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	12(r6), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	12(r6), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	12(r6), ^x90(r6)[r9]
	movq	12(r6), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	12(r6), @24(r6)
	movq	12(r6), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	r0, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	r0, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	r0, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	r0, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	r0, -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	r0, r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	r0, r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	r2, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	r2, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	r2, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	r2, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	r2, ^x90(r6)[r9]
	movq	r2, @24(r6)
	movq	r4, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	r4, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	r4, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	r4, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	r4, -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	r4, r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	r4, r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	#5, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	#5, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	#5, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	#5, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	#5, ^x90(r6)[r9]
	movq	#5, @24(r6)
	movq	@20(r6), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	@20(r6), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	@20(r6), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	@20(r6), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	@20(r6), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	@20(r6), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	@20(r6), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	(r6)[r9], r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	(r6)[r9], r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	(r6)[r9], ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	(r6)[r9], ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	(r6)[r9], ^x90(r6)[r9]
	movq	(r6)[r9], @24(r6)
	movq	4(r6)[r9], r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	4(r6)[r9], r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	4(r6)[r9], ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	4(r6)[r9], ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	4(r6)[r9], -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	4(r6)[r9], r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	4(r6)[r9], r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	(r11)+, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	(r11)+, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	(r11)+, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	(r11)+, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	(r11)+, ^x90(r6)[r9]
	movq	(r11)+, @24(r6)
	movq	-(r11), r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	-(r11), r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	-(r11), ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	-(r11), ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	-(r11), -(sp)
	movq	(sp)+, r0
	addl2	r0, r1
	movq	-(r11), r2
	addl2	r3, r7
	xorl2	r2, r7
	movq	-(r11), r8
	addl2	r9, r7
	xorl2	r8, r7
	movq	r0, -(sp)
	movq	(sp)+, r0
	addl2	r1, r7
	xorl2	r0, r7
	movq	r2, -(sp)
	movq	(sp)+, r4
	addl2	r5, r7
	xorl2	r4, r7
	movq	r4, -(sp)
	movq	(sp)+, ^x80(r6)
	addl2	^x84(r6), r7
	xorl2	^x80(r6), r7
	movb	^x83(r6), r0
	movq	r0, -(sp)
	movq	(sp)+, ^x84(r6)
	addl2	^x88(r6), r7
	xorl2	^x84(r6), r7
	movq	^x84(r6), r0
	movq	r4, -(sp)
	movq	(sp)+, ^x90(r6)[r9]
	movq	r2, -(sp)
	movq	(sp)+, @24(r6)
	mull2	#69069, r7
	incl	r7
	movl	r7, ^x100(r6)
	movq	^x100(r6), r0
	movq	r0, ^x104(r6)
	movq	^x100(r6), ^x104(r6)
	movl	r7, ^x10c(r6)
	movq	^x10c(r6), r2
	movl	r6, r3
	movq	r2, r4
	movq	(r5), r0
	moval	^x40(r6), 28(r6)
	movq	28(r6), r2
	movq	(r2), r4
	clrq	^x100(r6)
	addl3	^x104(r6), #1, r0
	clrq	^x10c(r6)
	addl3	^x110(r6), ^x10c(r6), r0
	clrq	r2
	addl3	r2, r3, r0
	movl	r6, r5
	clrq	r4
	movl	DAT(r5), r1
	clrl	r1
	tstl	#-1
	movq	#0, r0
	beql	b1
	halt
b1:	movl	#^x80000000, r1
	movq	r0, r2
	blss	b2
	halt
b2:	movl	#1, r0
	clrl	r1
	movq	r0, r2
	bgtr	b3
	halt
b3:	movl	#^x00004080, r0
	movl	#^xffffffff, r1
	movd	r0, r2
	bgtr	d1
	halt
d1:	movl	#^x0000c080, r0
	clrl	r1
	movd	r0, r2
	blss	d2
	halt
d2:	clrq	r0
	movd	r0, r2
	beql	d3
	halt
d3:	movl	#^x1234c5a7, r0
	movd	r0, ^x84(r6)
	movd	^x84(r6), ^x88(r6)
	addl2	^x88(r6), r7
	addl2	^x8c(r6), r7
	movd	^x88(r6), r3
	addl2	r4, r7
	movd	r3, -(sp)
	movd	(sp)+, r4
	addl2	r5, r7
	movd	^x88(r6), (r6)[r9]
	movd	r3, r5
	xorl2	r6, r7
	movl	#DAT, r6
	movd	r3, ^x20800(r6)
	movd	^x20800(r6), r0
	movl	#1, r2
	clrl	r3
	movq	r2, DAT+^x1fc
	movq	DAT+^x1fc, r4
	movq	r2, DAT+^x1f8
	clrq	DAT+^x1f4
	movq	DAT+^x1f9, r4
	movaq	(r6)[r9], r0
	movaq	-(r11), r1
	movaq	(r11)+, r2
	pushaq	8(r6)
	movl	(sp)+, r3
	movaq	@28(r6), r4
	movq	(r4), r0
	movl	r7, ^x84(r6)
	movq	r2,	^x84(r6)
	addl2	^x84(r6), r7
	movl	r7, ^x88(r6)
	movq	r2,	^x84(r6)
	addl2	^x88(r6), r7
	movl	r7, ^x84(r6)
	movq	r2,	^x88(r6)
	addl2	^x84(r6), r7
	movl	r7, ^x88(r6)
	movq	r2,	^x88(r6)
	addl2	^x88(r6), r7
	movl	r7, ^x84(r6)
	clrq	^x84(r6)
	addl2	^x84(r6), r7
	movl	r7, ^x88(r6)
	clrq	^x84(r6)
	addl2	^x88(r6), r7
	movl	r7, ^x84(r6)
	clrq	^x88(r6)
	addl2	^x84(r6), r7
	movl	r7, ^x88(r6)
	clrq	^x88(r6)
	addl2	^x88(r6), r7
	ashl	#10, r10, r3
	addl2	r6, r3
	movq	r0, 4100(r3)
	movq	r0, 4116(r3)
	movq	r0, 4132(r3)
	movq	r0, 4148(r3)
	movq	r0, 4164(r3)
	movq	r0, 4180(r3)
	movq	r0, 4196(r3)
	movq	r0, 4212(r3)
	movq	r0, 4228(r3)
	movq	r0, 4244(r3)
	movl	16384(r3), r5
	movq	r0, 16388(r3)
	movl	16640(r3), r5
	movq	r0, 16660(r3)
	movl	16896(r3), r5
	movq	r0, 16900(r3)
	movl	17152(r3), r5
	movq	r0, 17172(r3)
	addl2	4100(r3), r7
	xorl2	4104(r3), r7
	addl2	4116(r3), r7
	xorl2	4120(r3), r7
	addl2	4132(r3), r7
	xorl2	4136(r3), r7
	addl2	4148(r3), r7
	xorl2	4152(r3), r7
	addl2	4164(r3), r7
	xorl2	4168(r3), r7
	addl2	4180(r3), r7
	xorl2	4184(r3), r7
	addl2	4196(r3), r7
	xorl2	4200(r3), r7
	addl2	4212(r3), r7
	xorl2	4216(r3), r7
	addl2	4228(r3), r7
	xorl2	4232(r3), r7
	addl2	4244(r3), r7
	xorl2	4248(r3), r7
	addl2	16388(r3), r7
	xorl2	16392(r3), r7
	addl2	16660(r3), r7
	xorl2	16664(r3), r7
	addl2	16900(r3), r7
	xorl2	16904(r3), r7
	addl2	17172(r3), r7
	xorl2	17176(r3), r7
	movl	#^x40, r3
	movw	r6, r3
	clrq	r2
	movl	DAT(r3), r1
	addl2	r1, r7
	movw	r6, r3
	movq	r0, r2
	clrl	r3
	movl	#^x40, r3
	addl2	#8, r3
	clrq	r2
	movl	DAT(r3), r1
	addl2	r1, r7
	addl2	#8, r3
	movq	r0, r2
	clrl	r3
	movl	#^x40, r3
	movb	#4, r3
	clrq	r2
	movl	DAT(r3), r1
	addl2	r1, r7
	movb	#4, r3
	movq	r0, r2
	clrl	r3
	movl	#^x40, r3
	mull3	#3, r9, r3
	clrq	r2
	movl	DAT(r3), r1
	addl2	r1, r7
	mull3	#3, r9, r3
	movq	r0, r2
	clrl	r3
	decl	r10
	bleq	done
	jmp	loop
done:	halt
