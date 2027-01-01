; written by gen_nbmix.py. a program whose completed instructions follow the mix

	.org	^x1000
start:	movl	#^x100000, sp
	movl	sp, fp
	subl2	#64, sp
	movl	#dat, r6
	mtpr	#dat+64, #2
	mtpr	#4, #18
	movl	#^x5A17C3E9, r11
	clrl	r9
	movl	#8, r10
pass:
	blbc	r10, l1
	emul	r9, r2, #0, r2
	ashq	#11, r0, r2
	ffs	#0, #32, r11, r0
	movc5	#0, (sp), #0, #120, buf
	divl3	#10, 4(r7), r5
l1:
	addl2	#2944, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	#29
	pushab	32(r6)
	pushl	r7
	calls	#3, f0
	addl2	#2368, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r4
	pushl	r7
	calls	#2, f1
	addl2	#5760, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r5
	pushl	r7
	calls	#2, f2
	addl2	#3968, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r0
	pushl	r7
	calls	#2, f3
	addl2	#2496, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f4
	addl2	#3392, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	#10
	pushl	r7
	calls	#2, f5
	addl2	#4672, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	(r7)
	pushl	r6
	calls	#2, f6
	addl2	#5760, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r2
	pushl	r7
	calls	#2, f7
	addl2	#5568, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f8
	addl2	#4992, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f9
	addl2	#192, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f10
	addl2	#3200, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	-4(fp)
	pushl	r7
	calls	#2, f11
	addl2	#5760, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r1
	pushl	r7
	calls	#2, f12
	addl2	#3456, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f13
	addl2	#1856, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r0
	pushl	r7
	calls	#2, f14
	addl2	#4800, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f15
	addl2	#3136, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushab	32(r6)
	pushl	r6
	calls	#2, f16
	addl2	#5184, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r5
	pushl	r7
	calls	#2, f17
	addl2	#4032, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r7
	calls	#1, f18
	addl2	#4160, r9
	bicl2	#^xFFFFC03F, r9
	addl3	r9, #dat, r7
	movl	r7, r6
	pushl	r2
	pushl	r7
	calls	#2, f19
	decl	r10
	beql	done
	jmp	pass
done:	halt
sub:	addl2	(r6), r5
	rsb
	.align	2
g0:	.word	^x0BD0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	cmpl	24(r6), #0
	bneq	l2
	clrb	r3
l2:
	subb3	r5, 28(r6), r3
	cmpl	12(r6), #0
	bneq	l3
	movb	(r6), r4
l3:
	cmpl	12(r7), #1
	bneq	l4
	subl3	52(r6), r1, 60(r6)
l4:
	movl	4(ap), r1
	movw	r1, r4
	clrb	r2
	ret	
	.align	2
g1:	.word	^x0FD0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#7, r8
	movab	32(r6), r1
	movab	32(r6), r2
l5:
	cmpb	(r1)+, (r2)+
	bneq	l6
	tstb	-1(r1)
	bneq	l5
l6:
	ret	
	.align	2
g2:	.word	^x03D0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	bitl	#16, r11
	bneq	l7
	movl	#21, 44(r7)
l7:
	addl2	r1, r4
	movb	4(ap), r0
	bicb2	r0, r3
	movb	4(ap), r9
	adwc	r3, r5
	clrl	r4
	movl	r4, r4
	movl	r5, (r6)[r8]
	tstl	24(r7)
	beql	l8
	clrq	-16(fp)
l8:
	ret	
	.align	2
g3:	.word	^x03C8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	movl	24(r7), r4
	beql	l9
	movb	r1, 48(r6)
l9:
	xorl3	(r6)[r8], r1, r1
	cmpl	20(r6), #5
	beql	l10
	movl	r9, r9
	movzwl	60(r6), r1
	movl	r5, r3
l10:
	mfpr	#2, r0
	movl	52(r0), r2
	addl2	r5, r0
	ashl	#13, r9, r9
	movl	24(r7), r3
	bgtr	l11
	movl	4(ap), r3
l11:
	ret	
	.align	2
g4:	.word	^x07E8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	cmpl	20(r6), #1
	bneq	l12
	mfpr	#2, r0
	movl	44(r0), r1
	nop	
l12:
	bicl3	#31, r11, r0
	bneq	l13
	movab	dat, r5
	movl	#29, r9
l13:
	xorb2	r1, r0
	movl	-16(fp), r4
	movb	r9, r9
	subl2	52(r6), r11
	movl	24(r6), r2
	bneq	l14
	incl	(r6)
l14:
	ret	
	.align	2
g5:	.word	^x0BC0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	movl	4(ap), r5
	movb	r1, r1
	movl	20(r6), r4
	bneq	l15
	movl	r2, r2
	movl	r1, r3
l15:
	incl	r0
	addl2	(r6), r4
	subl2	44(r7), r11
	cmpl	12(r7), #1
	beql	l16
	movl	0(r7), 16(r7)
	clrb	r9
l16:
	brw	l17
	clrl	r3
l17:
	extzv	#5, #13, r3, r0
	mcoml	4(ap), r5
	ret	
	.align	2
g6:	.word	^x03C0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	movl	r5, r9
	movl	#28, (r6)
	movb	r5, r1
	addl2	4(ap), r11
	addl2	r2, r0
	ashl	#10, (r6)[r8], r3
	subl2	44(r6), r4
	brw	l18
	subl2	r2, -12(fp)
l18:
	clrb	r0
	subl2	-12(fp), r9
	cmpl	12(r7), #0
	beql	l19
	movl	r5, 28(r7)
l19:
	ret	
	.align	2
g7:	.word	^x0BC4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	movl	#26, r2
	movl	24(r6), r0
	bneq	l20
	movb	-8(fp), r1
l20:
	movl	8(r6), r7
	xorl3	r2, 16(r7), r0
	cmpl	20(r6), #0
	bneq	l21
	clrl	r4
l21:
	tstl	20(r7)
	beql	l22
	addl2	-12(fp), r11
l22:
	bicl3	r4, r2, r3
	ret	
	.align	2
g8:	.word	^x0FD4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	cmpl	24(r6), #1
	blequ	l23
	movl	4(ap), r7
l23:
	movl	r1, r1
	bitl	#8, r11
	bneq	l24
	mcoml	4(ap), r3
	xorl2	4(ap), r9
	clrb	-16(fp)
l24:
	cmpl	12(r6), #1
	beql	l25
	movb	16(r6), r1
	movab	-8(fp), r0
l25:
	bitl	#8, r11
	bneq	l26
	movzbl	52(r7), r9
	addl2	r1, r9
l26:
	clrl	44(r7)
	ret	
	.align	2
g9:	.word	^x03E0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	bicl3	#61, r11, r0
	beql	l27
	decl	r5
	clrb	r5
l27:
	movl	8(r6), r7
	movl	8(r6), r7
	movl	52(r7), r1
	movzwl	r4, r9
	movl	8(r7), r7
	tstl	20(r6)
	bneq	l28
	addl3	#9, r9, r5
l28:
	xorl2	r3, r11
	cmpl	20(r6), #0
	bgtru	l29
	movb	#25, r0
l29:
	ret	
	.align	2
g10:	.word	^x07EC
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	movw	#39, r1
	cmpl	12(r6), #1
	bneq	l30
	movb	r9, r0
l30:
	clrl	52(r6)
	xorl2	#9, 4(r7)
	bitl	#32, r11
	bneq	l31
	movd	dbl, r0
l31:
	cmpl	20(r7), #7
	bneq	l32
	addl2	0(r7), r0
	subl2	#31, r0
	movl	r2, r9
l32:
	cmpl	24(r7), #0
	bneq	l33
	addl2	r4, r9
	clrb	r4
	ashl	#17, r3, r3
l33:
	ret	
	.align	2
g11:	.word	^x03F8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	cmpl	12(r6), #7
	beql	l34
	movl	8(r6), r7
	moval	(r7)[r8], r1
	addl2	r9, r1
l34:
	movw	28(r6), r3
	rotl	#12, 56(r6), r11
	addl2	r3, r9
	movl	16(r6), r3
	movl	r2, r1
	cmpl	20(r6), #1
	bneq	l35
	movb	44(r6), r9
l35:
	ret	
	.align	2
g12:	.word	^x03E0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	movl	4(ap), r7
	subl3	r1, (r7), r2
	subl3	-4(fp), r9, (r6)[r8]
	subl2	(r6), r0
	movl	4(ap), r7
	movb	r5, r0
	movl	12(r6), r9
	beql	l36
	addl3	#34, r3, 16(r6)
	movl	4(r7), 56(r7)
	movl	r1, 4(r6)
l36:
	movl	8(r7), r7
	ret	
	.align	2
g13:	.word	^x0FE0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	addl2	r0, -4(fp)
	movl	r5, (r7)
	movl	(r6)[r8], -12(fp)
	movl	r0, r9
	clrb	-4(fp)
	tstl	12(r6)
	blequ	l37
	rotl	#9, r1, r4
	rotl	#19, r9, r3
	addl2	#39, r9
l37:
	movzbl	24(r6), r2
	bneq	l38
	rotl	#12, r0, r9
l38:
	ret	
	.align	2
g14:	.word	^x07E8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	xorl2	r3, r4
	movl	#7, r2
	cmpl	24(r6), #7
	bneq	l39
	bisl2	r9, r0
l39:
	sbwc	#33, r9
	cmpl	24(r6), #1
	blss	l40
	bicl3	#32, r3, r0
	bicl3	#22, #40, r0
	subl3	r0, r0, 4(r7)
l40:
	movl	4(ap), r7
	movzbl	-4(fp), r2
	addl3	r1, r9, -4(fp)
	tstl	20(r6)
	bneq	l41
	addl2	4(ap), r11
l41:
	ret	
	.align	2
g15:	.word	^x0BEC
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	cmpl	20(r6), #0
	bneq	l42
	clrl	r2
	movl	56(r6), (r7)
l42:
	cmpl	24(r6), #5
	beql	l43
	movw	r4, r3
	movab	(r7)[r8], r0
l43:
	addl2	0(r7), r2
	subl3	#0, r4, (r6)
	movab	32(r6), r1
	movab	32(r6), r2
l44:
	cmpb	(r1)+, (r2)+
	bneq	l45
	tstb	-1(r1)
	bneq	l44
l45:
	ret	
	.align	2
g16:	.word	^x0BE8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	blbs	r11, l46
	movl	8(r7), r7
l46:
	movl	20(r6), r5
	beql	l47
	movl	#15, r1
	movzbl	34(r7), r3
l47:
	subl2	r3, r11
	addl2	r5, r11
	addl3	48(r7), #6, r9
	subl2	r1, r11
	movb	r5, r2
	mfpr	#2, r0
	movl	44(r0), r2
	ret	
	.align	2
g17:	.word	^x0FD8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	movl	8(r6), r7
	brw	l48
	movw	56(r7), r4
	bicl3	4(ap), r3, r9
	xorl2	r0, r11
l48:
	movq	4(ap), r0
	movl	8(r7), r7
	movl	8(r6), r7
	brb	l49
	movb	r5, r9
l49:
	subl2	#34, r11
	subl2	4(ap), r5
	xorl2	56(r7), r2
	rotl	#13, r3, r11
	movl	r1, r4
	movl	#7, (r6)[r8]
	ret	
	.align	2
g18:	.word	^x03D8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	mull3	#29, 16(r6), r9
	movl	r3, r0
	bicl3	r4, r2, r1
	ashl	#19, r5, r2
	decl	-12(fp)
	movb	56(r6), r5
	movzbl	33(r6), r3
	movl	r0, r1
	tstl	20(r7)
	bgtru	l50
	addl3	(r6), r9, (r6)[r8]
	movb	-12(fp), r3
	subl2	r0, (r7)
l50:
	movb	r9, r0
	bicl3	#47, r11, r0
	bneq	l51
	ashl	#25, r1, r5
l51:
	ret	
	.align	2
g19:	.word	^x07F8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	movzbl	34(r7), r5
	movb	r9, r3
	cmpl	12(r6), #7
	bgtru	l52
	movl	4(ap), r7
	extzv	#18, #3, 16(r6), r9
l52:
	extzv	#15, #11, r4, r2
	movl	8(r6), r7
	movl	12(r6), r5
	beql	l53
	movl	r5, (r6)[r8]
l53:
	bicl3	#62, r11, r0
	bneq	l54
	mcoml	r2, r5
	movl	0(r7), r9
l54:
	ret	
	.align	2
g20:	.word	^x07C8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	addl3	4(ap), 28(r6), 0(r7)
	movl	#11, r5
	movw	(r6), r3
	movl	24(r6), r3
	bneq	l55
	movl	4(ap), r9
	movl	r4, 44(r6)
l55:
	movl	r5, r9
	tstl	12(r6)
	bneq	l56
	bicl3	r0, r3, r1
l56:
	movl	r1, r9
	bsbw	sub
	ret	
	.align	2
g21:	.word	^x03FC
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	decl	28(r6)
	subl2	r4, r11
	tstl	24(r7)
	bneq	l57
	movb	r4, r5
	movl	4(ap), (r7)
	movq	44(r7), 52(r7)
l57:
	addl3	r2, r5, r2
	movl	4(ap), r7
	addl3	4(ap), (r7), r9
	movl	r5, r4
	movab	32(r6), r1
	movab	-32(fp), r2
l58:
	movb	(r1)+, (r2)+
	bneq	l58
	ret	
	.align	2
g22:	.word	^x03E8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	movl	r3, r5
	tstl	12(r7)
	bgtru	l59
	movl	-4(fp), 0(r7)
l59:
	mull2	r4, r5
	cmpl	20(r6), #0
	bneq	l60
	addl2	r0, r3
	rotl	#25, r9, r11
	movl	8(r6), r7
l60:
	movl	#3, 48(r6)
	rotl	#24, r2, r11
	bbc	#2, 12(r6), l61
	rotl	#1, r4, r11
l61:
	cmpl	24(r6), #0
	beql	l62
	addl2	#20, r0
l62:
	bicl2	#29, r9
	ret	
	.align	2
g23:	.word	^x07DC
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#7, r8
	movzbl	24(r7), r1
	bneq	l63
	mcoml	60(r6), -4(fp)
	movl	r2, r5
l63:
	clrb	4(r6)
	subl3	44(r6), r3, r9
	cmpb	12(r6), #5
	beql	l64
	xorl2	r1, r11
	mcoml	r5, 16(r6)
	movb	16(r6), r9
l64:
	movl	r2, r5
	ret	
	.align	2
g24:	.word	^x0FE0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	movl	8(r7), r7
	rotl	#11, (r6), r0
	movl	r2, 56(r6)
	cmpl	12(r6), #1
	bneq	l65
	movl	r4, r9
	subb3	56(r6), r0, r0
	movzwl	-12(fp), r9
l65:
	movb	r4, r0
	tstl	20(r7)
	beql	l66
	movl	r4, -12(fp)
l66:
	ret	
	.align	2
g25:	.word	^x0BC0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	nop	
	tstl	12(r6)
	bneq	l67
	subl2	44(r6), r11
l67:
	mfpr	#2, r0
	movl	52(r0), r1
	mfpr	#18, r9
	mtpr	#22, #18
	subl3	-16(fp), r5, r9
	mcoml	r2, 60(r6)
	movab	dat, r3
	movb	r9, r0
	mtpr	#14, #18
	ret	
	.align	2
g26:	.word	^x0FC0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	movb	(r6), r3
	xorl3	-12(fp), r9, r4
	clrl	r4
	xorl3	r5, 4(ap), (r6)
	movl	r0, r2
	cvtbl	34(r7), r3
	tstl	20(r6)
	beql	l68
	mcoml	44(r6), r2
l68:
	movzwl	34(r7), r2
	movl	24(r6), r5
	beql	l69
	movl	0(r7), r1
	addl2	56(r6), r11
l69:
	ret	
	.align	2
g27:	.word	^x07F0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	bicl3	#47, r11, r0
	bneq	l70
	movl	0(r6), 4(r6)
	addl2	#29, 28(r6)
	movzwl	34(r7), r9
l70:
	moval	28(r6), r0
	movl	(r6)[r8], r9
	movl	r3, (r7)
	incl	r0
	tstl	24(r6)
	bneq	l71
	clrw	r1
	bicl3	r1, r3, (r6)
	addl2	r4, r11
l71:
	ret	
	.align	2
g28:	.word	^x03CC
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	incl	r9
	addl3	#13, -4(fp), -8(fp)
	addl3	44(r6), r2, r4
	tstl	24(r6)
	blequ	l72
	decl	r5
l72:
	bitl	#4, r11
	beql	l73
	clrb	r1
l73:
	movl	-16(fp), r4
	cmpl	24(r6), #1
	blssu	l74
	movl	r9, 28(r6)
l74:
	bbs	#3, 20(r7), l75
	movl	r0, 16(r6)
l75:
	ret	
	.align	2
g29:	.word	^x07D8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	bicl3	4(ap), r3, r4
	movl	r3, r4
	movl	4(ap), r5
	cmpl	20(r7), #0
	bgtru	l76
	addl3	r4, -8(fp), r4
l76:
	tstl	12(r6)
	bneq	l77
	addl2	r9, r4
	movb	r0, r4
l77:
	tstl	24(r6)
	bneq	l78
	mcoml	r2, r9
l78:
	clrl	r1
	movzbl	28(r7), r1
	ret	
	.align	2
g30:	.word	^x07F0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	clrb	r4
	cmpl	24(r7), #1
	bneq	l79
	movl	-16(fp), r1
	movl	8(r7), r7
	movzbl	34(r7), r5
l79:
	subb3	r5, #20, r0
	tstl	20(r6)
	bneq	l80
	rotl	#5, r1, r11
	movb	4(r7), r2
	decl	r9
l80:
	cmpl	20(r6), #7
	beql	l81
	mcoml	r9, -12(fp)
	movl	r3, r0
l81:
	ashl	#19, r4, r0
	cmpl	20(r6), #7
	bgequ	l82
	decl	r0
l82:
	ret	
	.align	2
g31:	.word	^x07D0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	tstl	24(r6)
	bneq	l83
	xorl2	r1, r9
	addl3	r1, 4(ap), r9
l83:
	movzbl	33(r6), r5
	tstl	24(r6)
	bneq	l84
	clrl	16(r6)
l84:
	movb	r2, r2
	subl2	#7, r11
	movl	(r7), r9
	cmpl	12(r6), #5
	beql	l85
	rotl	#8, r9, r1
l85:
	ret	
	.align	2
g32:	.word	^x03C0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	tstl	24(r6)
	bneq	l86
	movzbl	33(r6), r9
	movl	#36, 48(r6)
	movl	4(ap), r5
l86:
	tstl	24(r6)
	beql	l87
	movb	r3, r9
l87:
	cmpl	24(r7), #1
	beql	l88
	moval	dat, r9
l88:
	cmpl	20(r6), #0
	beql	l89
	addl2	48(r6), r11
	movl	#18, r9
l89:
	ret	
	.align	2
g33:	.word	^x03D8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	subl3	r4, r9, r1
	movq	48(r6), 56(r6)
	cmpl	20(r7), #1
	bneq	l90
	movab	dat, r4
	decl	r9
l90:
	movl	56(r7), r4
	cmpl	20(r6), #0
	bneq	l91
	moval	20(r6), r9
	movb	#33, 16(r6)
	bicl3	r5, r2, (r7)
l91:
	cmpl	20(r7), #1
	bleq	l92
	clrl	r9
	movl	4(ap), r5
l92:
	brw	l93
	bicl3	-8(fp), #19, r3
l93:
	ret	
	.align	2
g34:	.word	^x03C4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	movb	#7, 4(r7)
	movl	4(ap), r7
	mfpr	#2, r0
	movl	44(r0), r1
	movl	#6, r3
l94:
	addl2	(r6), r5
	sobgtr	r3, l94
	ret	
	.align	2
g35:	.word	^x03C0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	movzbl	28(r6), r1
	cmpl	20(r6), #5
	beql	l95
	xorl2	r0, r9
	addl2	r9, r11
	rotl	#17, r0, r11
l95:
	cmpl	12(r6), #7
	bneq	l96
	bisl2	#31, r11
	addl3	r3, #10, r3
	rotl	#22, #15, r11
l96:
	mfpr	#2, r0
	movl	4(r0), r1
	xorl2	r5, r11
	clrb	r2
	tstl	20(r7)
	bneq	l97
	subl2	r9, r11
	decl	r3
	subl3	48(r6), 56(r6), r2
l97:
	cmpl	12(r6), #1
	bneq	l98
	addl3	#11, #23, r9
l98:
	ret	
	.align	2
g36:	.word	^x03D0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	rotl	#14, r2, r11
	movab	32(r6), r1
	movab	-32(fp), r2
l99:
	movb	(r1)+, (r2)+
	bneq	l99
	ret	
	.align	2
g37:	.word	^x03D4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#0, r8
	movb	4(r6), 52(r7)
	movaq	(r7)[r8], r2
	movl	0(r7), 28(r6)
	cmpl	24(r6), #0
	beql	l100
	bicl3	r0, r1, r0
	rotl	#17, #22, r11
l100:
	cmpl	12(r6), #1
	bneq	l101
	subb3	(r7), #0, r0
	clrl	r1
l101:
	bbs	#3, 24(r7), l102
	rotl	#18, #29, r11
l102:
	bicl3	#31, r11, r0
	beql	l103
	rotl	#6, r9, r11
	rotl	#6, #32, r11
l103:
	ret	
	.align	2
g38:	.word	^x03C8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	addl3	#13, r0, 16(r7)
	movab	dat, r4
	subl2	56(r6), r9
	movb	r9, r2
	tstl	24(r7)
	beql	l104
	movd	dbl, r0
l104:
	movb	#6, r0
	cmpl	12(r6), #1
	beql	l105
	bicl3	#1, 0(r6), 60(r6)
l105:
	cmpl	24(r6), #0
	beql	l106
	bicl3	r3, r2, r1
	addl3	60(r7), 4(r6), r5
	incl	r9
l106:
	movb	#31, 52(r6)
	ret	
	.align	2
g39:	.word	^x0FE0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	movab	4(r6), r9
	bitl	#16, r11
	bneq	l107
	incl	56(r6)
	clrl	r1
	bicl3	#1, 56(r6), r2
l107:
	clrb	-4(fp)
	cmpl	12(r6), #1
	bneq	l108
	movl	8(r6), r7
	clrl	(r7)
	xorl2	r5, r2
l108:
	xorl3	#9, 48(r6), r4
	cmpl	12(r6), #5
	beql	l109
	addl3	r0, r0, 0(r7)
l109:
	ret	
	.align	2
f0:	.word	^x07F8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	addl2	r5, r3
	movl	(r6)[r8], r9
	bicl3	#36, r1, r2
	addl3	(r6), r9, r3
	insv	r0, #20, #3, r0
	pushab	32(r6)
	pushl	r7
	calls	#2, g25
	xorl2	r1, r9
	clrb	r0
	subl3	r9, r5, 0(r6)
	brb	l110
	clrl	(r7)
	movl	r1, r9
	movb	r1, r9
l110:
	cmpl	20(r6), #0
	blequ	l111
	movzwl	34(r7), r2
	mull3	#2, #7, r9
	subl3	r1, r2, 0(r6)
l111:
	pushab	32(r6)
	pushl	r7
	calls	#2, g0
	clrb	48(r6)
	cmpl	12(r6), #7
	bgtru	l112
	bicl3	r9, 4(r6), r9
l112:
	cmpl	24(r6), #1
	beql	l113
	clrb	r1
	bicl3	#27, r4, r3
	subl3	52(r6), 52(r6), r1
l113:
	pushl	(r6)[r8]
	pushl	r7
	calls	#2, g3
	movzbl	(r7), r2
	cmpl	24(r7), #1
	bgtr	l114
	movb	r1, r9
	decl	-8(fp)
	addl3	4(ap), #27, r9
l114:
	pushl	56(r7)
	pushl	r7
	calls	#2, g31
	ashl	#2, r1, r3
	tstl	24(r6)
	bneq	l115
	incl	r5
	movzbl	-12(fp), r5
	movab	-8(fp), r9
l115:
	ret	
	.align	2
f1:	.word	^x0BC4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	incl	r9
	tstl	20(r6)
	blequ	l116
	movzbl	34(r7), r5
l116:
	movzbl	33(r6), r1
	pushl	r1
	pushl	r7
	calls	#2, g39
	bicl3	4(ap), #18, -12(fp)
	bicl3	#59, r11, r0
	beql	l117
	addl3	r5, r2, r1
l117:
	bicl3	#47, r11, r0
	beql	l118
	addl3	r3, r3, r9
l118:
	pushl	r0
	pushl	r7
	calls	#2, g22
	bicl3	48(r6), r5, r2
	nop	
	clrb	r2
	brb	l119
	movzbl	34(r7), r3
l119:
	bsbw	sub
	pushab	32(r6)
	pushl	r7
	calls	#2, g28
	addl3	#7, 28(r7), 16(r6)
	cmpb	20(r7), #0
	beql	l120
	xorl2	r5, r11
l120:
	movw	r2, r9
	pushl	4(ap)
	pushl	r7
	calls	#2, g38
	mfpr	#18, r9
	mtpr	#26, #18
	bisl2	r0, r4
	addl3	r4, r9, r0
	bicl3	4(r6), (r7), r9
	movq	r0, 48(r7)
	mtpr	#3, #18
	ret	
	.align	2
f2:	.word	^x0FD4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	bitl	#1, r11
	bneq	l121
	subl3	-16(fp), r3, r9
	movq	r0, 48(r7)
	movl	r5, 28(r6)
l121:
	tstl	24(r6)
	beql	l122
	bicl3	r1, r9, r1
l122:
	pushab	32(r6)
	pushl	r7
	calls	#2, g16
	cmpl	12(r6), #1
	beql	l123
	mcoml	r9, (r6)[r8]
l123:
	cmpl	12(r7), #1
	beql	l124
	xorl2	r3, r4
l124:
	tstl	20(r6)
	bneq	l125
	rotl	#9, 48(r7), r11
l125:
	pushl	r7
	calls	#1, g8
	incl	r0
	decl	r4
	cmpl	24(r6), #1
	beql	l126
	movl	r1, r5
	movq	48(r6), 56(r6)
	clrl	48(r6)
l126:
	pushl	#14
	pushl	r6
	calls	#2, g24
	cmpl	12(r6), #1
	bneq	l127
	clrl	r5
	incl	0(r6)
l127:
	movb	r0, r9
	pushl	-16(fp)
	pushl	(r6)
	pushl	r7
	calls	#3, g20
	bicl3	r4, #34, r1
	cmpl	20(r7), #1
	beql	l128
	movzbl	33(r6), r9
	moval	(r7)[r8], r2
l128:
	ret	
	.align	2
f3:	.word	^x0BD4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	movzwl	34(r7), r0
	tstl	20(r6)
	bgtr	l129
	movd	dbl, -(sp)
	addl3	r9, r5, 28(r6)
	addl3	r0, r4, r9
l129:
	mfpr	#2, r0
	movl	8(r0), r2
	pushl	4(ap)
	pushl	#18
	pushl	r7
	calls	#3, g32
	cmpl	12(r7), #1
	bneq	l130
	addl3	r4, -16(fp), 0(r6)
	bicl3	48(r6), #15, r9
l130:
	cmpl	24(r6), #0
	bneq	l131
	addl2	16(r6), r11
l131:
	pushl	r9
	pushl	(r6)
	pushl	r6
	calls	#3, g23
	tstl	24(r6)
	bneq	l132
	addl3	(r6)[r8], #31, r2
l132:
	cmpb	24(r6), #0
	beql	l133
	extzv	#23, #8, 16(r6), r0
	rotl	#29, (r6), r11
	movb	r0, r9
l133:
	pushl	-4(fp)
	pushab	32(r6)
	pushl	r7
	calls	#3, g34
	cmpl	20(r6), #0
	beql	l134
	movzbl	r1, r3
l134:
	cmpl	24(r6), #5
	bneq	l135
	extzv	#8, #12, r0, r1
l135:
	pushl	r7
	calls	#1, g39
	xorl3	r2, r4, r3
	movzwl	33(r6), r5
	addl2	#19, -16(fp)
	movw	#8, r9
	movzbl	12(r6), r9
	beql	l136
	addl3	r9, 16(r6), r2
l136:
	ret	
	.align	2
f4:	.word	^x07D0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	tstl	24(r6)
	blequ	l137
	movq	48(r6), r0
l137:
	cmpl	12(r7), #1
	bneq	l138
	subl3	r1, 4(r6), r4
l138:
	pushl	r7
	calls	#1, g20
	cmpl	24(r6), #7
	blss	l139
	mfpr	#2, r0
	movl	0(r0), r2
l139:
	tstl	12(r6)
	beql	l140
	movl	8(r7), r7
	nop	
l140:
	pushl	r7
	calls	#1, g32
	decl	(r6)
	tstl	r11
	bgeq	l141
	bisl3	#5, r2, (r7)
	mfpr	#2, r0
	movl	44(r0), r2
	mcoml	#17, 60(r6)
l141:
	pushl	r7
	calls	#1, g10
	incl	r4
	movb	-4(fp), r2
	cmpl	24(r6), #1
	bgequ	l142
	xorl2	r2, r4
	movl	#36, r9
l142:
	pushl	48(r6)
	pushl	r7
	calls	#2, g13
	movzbl	20(r6), r9
	bneq	l143
	clrb	r5
	bisl2	r0, 48(r7)
l143:
	cmpl	20(r6), #5
	beql	l144
	mcoml	4(ap), r1
	movzbl	16(r7), r5
l144:
	cmpl	12(r6), #5
	beql	l145
	movw	4(ap), r1
	addl3	4(ap), #20, r2
l145:
	ret	
	.align	2
f5:	.word	^x07F8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	movzbl	34(r7), r5
	cmpl	20(r7), #5
	beql	l146
	mfpr	#2, r0
	movl	28(r0), r1
l146:
	cmpl	12(r6), #7
	beql	l147
	mcoml	0(r6), r3
l147:
	pushl	r1
	pushl	r6
	calls	#2, g29
	movzwl	33(r6), r9
	mfpr	#2, r0
	movl	28(r0), r1
	bicl3	#31, r11, r0
	beql	l148
	mfpr	#2, r0
	movl	56(r0), r1
l148:
	pushl	(r6)
	pushl	r7
	calls	#2, g21
	brw	l149
	clrb	r2
l149:
	brw	l150
	movzwl	56(r6), r5
	clrb	52(r6)
	movw	#0, r3
l150:
	xorl2	#31, r3
	addl3	r3, r1, r0
	mull3	r4, r9, r3
	pushab	32(r6)
	pushl	r7
	calls	#2, g15
	cmpl	12(r6), #1
	bneq	l151
	subl3	48(r7), r2, r0
l151:
	movb	r4, r1
	cmpl	12(r7), #1
	beql	l152
	addl3	r5, 44(r6), r0
	movd	dbl, -(sp)
	incl	r9
l152:
	pushl	r9
	pushl	r7
	calls	#2, g33
	bbc	#2, 12(r6), l153
	extzv	#0, #5, r4, r3
l153:
	bisl2	(r6)[r8], r9
	addl3	r4, 16(r7), r9
	xorl2	r0, r4
	ashl	#28, r9, r5
	ret	
	.align	2
f6:	.word	^x0FC4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	brw	l154
	movw	r3, -4(fp)
l154:
	cmpl	12(r7), #0
	bgtru	l155
	incl	r2
	rotl	#24, 60(r7), r0
	movab	-8(fp), r4
l155:
	rotl	#14, (r6)[r8], r11
	bicl3	4(r6), #17, r9
	pushl	#37
	pushl	r7
	calls	#2, g9
	movzbl	-4(fp), r2
	cmpl	20(r6), #1
	bgtru	l156
	movzbl	52(r6), r0
	rotl	#20, 56(r7), r4
	addl3	52(r7), 4(ap), 60(r7)
l156:
	cmpl	24(r7), #5
	bgtru	l157
	decl	r5
l157:
	pushl	r7
	calls	#1, g1
	xorl3	#7, 16(r6), 48(r6)
	decl	48(r6)
	cmpl	12(r6), #1
	bneq	l158
	movzbl	(r6), r0
	mfpr	#2, r0
	movl	44(r0), r1
	movq	48(r6), r0
l158:
	pushl	r7
	calls	#1, g2
	rotl	#15, r5, r2
	incl	r9
	addl3	#13, r9, r4
	addl3	4(ap), r2, r3
	ashl	#13, #38, r9
	pushab	32(r6)
	pushl	r2
	pushl	r7
	calls	#3, g5
	cmpl	24(r7), #1
	bgeq	l159
	bisw2	r9, r1
	rotl	#2, r5, r1
	xorl2	4(ap), r1
l159:
	ret	
	.align	2
f7:	.word	^x03F0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	cmpl	12(r6), #7
	bgtru	l160
	movq	52(r7), r2
l160:
	bitl	#16, r11
	beql	l161
	movzwl	28(r6), r0
	mfpr	#2, r0
	movl	16(r0), r2
l161:
	pushl	r1
	pushl	r7
	calls	#2, g22
	brw	l162
	mull2	r0, r0
l162:
	tstl	20(r7)
	bneq	l163
	mfpr	#2, r0
	movl	56(r0), r2
	movzbl	33(r6), r4
	xorl2	#33, r9
l163:
	tstl	24(r6)
	beql	l164
	subl3	#7, r0, r1
	subl3	(r6)[r8], #4, r5
l164:
	pushl	#2
	pushl	r7
	calls	#2, g17
	addl3	(r7), #21, r3
	tstl	12(r6)
	bneq	l165
	incl	r0
l165:
	brb	l166
	xorb2	#38, r9
	movd	dbl+8, 48(r6)
l166:
	brw	l167
	bisl3	r0, 4(ap), -12(fp)
	addl3	r4, #7, r1
l167:
	pushl	r5
	pushl	r7
	calls	#2, g7
	movw	r9, 48(r6)
	tstl	12(r6)
	bgeq	l168
	xorl2	r9, r11
l168:
	brw	l169
	movb	r0, r4
	movab	(r7)[r8], r0
	subl3	#38, 60(r7), r3
l169:
	brb	l170
	clrl	4(r6)
l170:
	pushl	(r6)[r8]
	pushl	r7
	calls	#2, g23
	tstl	12(r6)
	bneq	l171
	movzbl	33(r6), r2
l171:
	incl	r9
	bicl3	#61, r11, r0
	beql	l172
	movb	r4, r1
	mfpr	#2, r0
	movl	48(r0), r1
l172:
	ret	
	.align	2
f8:	.word	^x03F8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#7, r8
	brb	l173
	clrl	r9
l173:
	addl2	r5, r9
	tstl	r11
	bgeq	l174
	addl2	4(r7), r0
l174:
	tstb	24(r6)
	bneq	l175
	clrq	44(r6)
l175:
	pushl	r6
	calls	#1, g33
	brw	l176
	mcoml	48(r7), 60(r6)
	addl3	r4, r0, r0
	rotl	#30, r5, r0
l176:
	movb	(r6), 56(r7)
	decl	28(r6)
	xorl3	r1, r5, (r7)
	cmpl	24(r6), #5
	blssu	l177
	movab	(r7)[r8], r9
	xorl2	#15, r3
	clrb	r9
l177:
	pushl	0(r6)
	pushl	r6
	calls	#2, g36
	tstl	24(r7)
	bneq	l178
	mull2	r9, r3
	movb	-16(fp), r9
l178:
	xorl2	(r6), (r6)[r8]
	cmpb	12(r6), #1
	bgequ	l179
	xorl2	#6, r0
l179:
	pushl	r7
	calls	#1, g27
	bitl	#4, r11
	beql	l180
	mull3	-16(fp), (r6)[r8], r9
l180:
	mfpr	#2, r0
	movl	48(r0), r2
	nop	
	pushl	r7
	calls	#1, g4
	mcoml	4(ap), r1
	movq	52(r7), r2
	incl	r3
	mfpr	#2, r0
	movl	48(r0), r2
	brw	l181
	mcoml	-4(fp), 44(r7)
	subl3	r9, -16(fp), r0
	cvtbl	r3, r1
l181:
	ret	
	.align	2
f9:	.word	^x0BC0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	blbc	r11, l182
	nop	
l182:
	movab	36(r6), r9
	bisl3	r4, r0, r0
	cmpl	20(r6), #0
	beql	l183
	addl2	r2, r11
l183:
	pushl	r7
	calls	#1, g38
	incl	60(r6)
	tstl	20(r6)
	bleq	l184
	clrl	r1
l184:
	movzbl	r2, r4
	cmpl	24(r6), #5
	beql	l185
	addl3	r5, 0(r7), r0
l185:
	pushl	44(r6)
	pushl	(r6)
	pushl	r6
	calls	#3, g37
	cmpl	20(r6), #0
	beql	l186
	movb	r2, r5
l186:
	cmpl	12(r7), #0
	beql	l187
	rotl	#17, 28(r6), r11
	clrl	r9
l187:
	pushl	r7
	calls	#1, g16
	movzbl	r2, r5
	cmpl	24(r6), #5
	beql	l188
	bicw3	-8(fp), r2, r9
	rotl	#16, (r7), r5
l188:
	cmpl	24(r7), #7
	blequ	l189
	bicw3	r4, r1, r9
l189:
	pushl	r7
	calls	#1, g34
	cmpb	12(r6), #7
	bneq	l190
	movq	48(r6), 56(r6)
l190:
	subl3	r5, 52(r6), r5
	tstl	20(r6)
	beql	l191
	bicl3	r3, 48(r7), r9
	subl3	#40, 4(r6), r9
l191:
	ret	
	.align	2
f10:	.word	^x07E0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#6, r8
	rotl	#6, r9, r9
	movb	r9, r0
	mfpr	#2, r0
	movl	56(r0), r1
	tstb	12(r6)
	bgtru	l192
	subl3	r5, r4, r9
l192:
	pushl	r2
	pushl	r9
	pushl	r7
	calls	#3, g35
	movb	r9, r5
	nop	
	addl3	#33, 16(r6), r4
	movq	r0, 48(r7)
	rotl	#18, r3, r3
	addl2	-12(fp), r11
	pushab	32(r6)
	pushl	r9
	pushl	r7
	calls	#3, g26
	subl3	r3, -16(fp), 52(r6)
	incl	r9
	brw	l193
	addl2	r9, r11
l193:
	movq	r0, -16(fp)
	subl3	#14, 28(r6), r4
	xorl2	r0, r4
	pushl	r7
	calls	#1, g18
	tstl	24(r6)
	beql	l194
	bicl3	56(r6), 48(r6), 44(r6)
l194:
	xorl2	r1, r11
	tstl	24(r7)
	beql	l195
	xorl2	56(r7), r11
	decl	r9
l195:
	tstl	24(r6)
	bneq	l196
	incl	60(r6)
	movb	r3, r2
l196:
	pushl	r2
	pushl	4(ap)
	pushl	r7
	calls	#3, g30
	decl	r2
	cmpb	12(r7), #7
	beql	l197
	mcoml	4(r6), 28(r7)
l197:
	addl2	r0, 52(r6)
	addl3	r5, r4, 52(r7)
	ret	
	.align	2
f11:	.word	^x03D8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	adwc	r0, r2
	movab	32(r6), r1
	movab	-32(fp), r2
l198:
	movb	(r1)+, (r2)+
	bneq	l198
	pushl	r2
	pushl	r7
	calls	#2, g21
	cmpl	20(r6), #5
	bneq	l199
	xorl2	r4, r1
	subl3	4(ap), r1, r3
l199:
	xorb2	r1, r0
	bicl3	-12(fp), -4(fp), r9
	pushl	r2
	pushl	r7
	calls	#2, g2
	cmpl	24(r7), #1
	beql	l200
	addl3	#14, 52(r6), r9
	clrb	0(r6)
l200:
	tstl	24(r7)
	beql	l201
	decl	r9
l201:
	pushl	r7
	calls	#1, g26
	addl2	56(r7), r5
	adwc	r9, r5
	addl3	r4, r1, r4
	brw	l202
	clrb	r4
l202:
	cmpl	12(r6), #1
	beql	l203
	rotl	#20, r2, r9
	movzwl	34(r7), r1
l203:
	pushl	r1
	pushab	32(r6)
	pushl	r7
	calls	#3, g11
	brw	l204
	rotl	#12, #31, r11
	mfpr	#2, r0
	movl	60(r0), r2
l204:
	bitl	#1, r11
	beql	l205
	mfpr	#2, r0
	movl	4(r0), r1
l205:
	mfpr	#2, r0
	movl	44(r0), r1
	ret	
	.align	2
f12:	.word	^x0FE8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#5, r8
	movzbl	24(r6), r3
	bleq	l206
	bicl3	4(ap), 44(r6), r9
	bisl3	r2, r9, r1
l206:
	tstb	12(r6)
	beql	l207
	decl	r4
	rotl	#17, 4(ap), r9
l207:
	pushl	r7
	calls	#1, g25
	movb	r4, r0
	tstl	24(r7)
	beql	l208
	movzbl	r2, r4
	bicl3	#20, r9, (r6)[r8]
l208:
	movzbl	24(r7), r1
	bneq	l209
	mcoml	#25, (r6)
	ashl	#13, 4(ap), r0
l209:
	pushl	r0
	pushl	r7
	calls	#2, g18
	bsbw	sub
	cmpb	24(r6), #5
	bneq	l210
	clrb	r4
	bicl2	r1, 52(r6)
	clrl	r5
l210:
	xorl2	r2, 60(r6)
	tstl	20(r7)
	beql	l211
	bicl3	#34, r5, 52(r6)
	mfpr	#2, r0
	movl	4(r0), r1
	subl3	r2, r9, r9
l211:
	pushl	r7
	calls	#1, g17
	cmpl	20(r6), #1
	blequ	l212
	adwc	4(r6), (r6)
	decl	r1
l212:
	tstl	24(r7)
	beql	l213
	incl	r2
	cvtbl	r9, r0
	bicl3	0(r6), 0(r6), r9
l213:
	pushl	52(r6)
	pushl	r7
	calls	#2, g19
	movd	dbl+8, 48(r6)
	tstl	20(r6)
	bneq	l214
	subw2	#11, r4
l214:
	cmpl	24(r6), #1
	bgequ	l215
	subl3	#40, #22, r4
	addl2	r3, r1
	incl	r1
l215:
	ret	
	.align	2
f13:	.word	^x03C4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#2, r8
	brw	l216
	bicw3	r3, 4(ap), r9
l216:
	movb	r5, r1
	tstl	20(r6)
	beql	l217
	incl	56(r6)
l217:
	pushab	32(r6)
	pushab	32(r6)
	pushl	r7
	calls	#3, g37
	nop	
	bbc	#0, 20(r6), l218
	mfpr	#2, r0
	movl	60(r0), r2
l218:
	movzwl	r2, r4
	pushl	4(r6)
	pushl	r6
	calls	#2, g14
	cmpb	12(r7), #5
	beql	l219
	bisl2	(r6), r3
l219:
	tstl	12(r6)
	bneq	l220
	ashl	#11, (r6)[r8], r5
l220:
	pushl	(r7)
	pushl	r7
	calls	#2, g0
	brw	l221
	addl2	#17, r11
	movzbl	34(r7), r9
l221:
	movb	16(r6), 28(r6)
	tstl	20(r6)
	beql	l222
	rotl	#20, 28(r6), r11
l222:
	pushl	r7
	calls	#1, g14
	bicl3	#61, r11, r0
	beql	l223
	movb	r9, r1
	extzv	#0, #8, r3, r5
l223:
	bisl3	4(ap), r9, r0
	clrl	r0
	ret	
	.align	2
f14:	.word	^x03D8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	cmpl	12(r6), #7
	bgtru	l224
	movb	r4, r9
	mfpr	#2, r0
	movl	60(r0), r2
l224:
	mfpr	#2, r0
	movl	60(r0), r1
	pushl	r2
	pushl	r6
	calls	#2, g31
	tstl	20(r6)
	blequ	l225
	clrb	r3
	rotl	#2, r4, r3
	movzbl	r4, r2
l225:
	movb	r2, r2
	pushl	r7
	calls	#1, g36
	bitl	#4, r11
	beql	l226
	movzbl	33(r6), r4
	rotl	#19, r3, r11
l226:
	mull2	(r6), r0
	mcoml	4(ap), r3
	tstl	24(r7)
	beql	l227
	xorl2	16(r6), 52(r7)
l227:
	pushl	4(r6)
	pushl	r7
	calls	#2, g12
	bicl2	r9, r0
	brw	l228
	ashl	#18, r2, r2
	clrb	4(r6)
	subl3	(r7), r1, 16(r6)
l228:
	mfpr	#2, r0
	movl	4(r0), r2
	cmpl	24(r6), #1
	bgeq	l229
	incl	60(r6)
	movzbl	-8(fp), r2
	incl	r9
l229:
	pushl	r7
	calls	#1, g3
	movzbl	20(r6), r9
	bgtru	l230
	clrb	r5
	addl3	r3, r9, r2
	addl3	#31, 4(ap), r4
l230:
	movzbl	33(r6), r4
	tstb	24(r6)
	beql	l231
	bicl3	r4, 4(r6), 48(r6)
	addl2	#39, r1
	movq	4(ap), r0
l231:
	mfpr	#2, r0
	movl	28(r0), r2
	ret	
	.align	2
f15:	.word	^x03D4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	brw	l232
	addl3	r9, #9, (r6)
l232:
	movab	-8(fp), r9
	brw	l233
	addl2	r4, r11
	addl3	r4, r9, 52(r7)
l233:
	bisl2	(r6)[r8], r1
	rotl	#1, r2, r1
	mfpr	#2, r0
	movl	44(r0), r1
	pushl	(r6)[r8]
	pushl	r7
	calls	#2, g29
	tstl	24(r7)
	blss	l234
	incl	r9
l234:
	cmpl	24(r6), #5
	blss	l235
	movb	r3, r1
l235:
	cmpb	20(r6), #1
	bleq	l236
	subw2	56(r7), r3
	clrl	r9
	bisl2	r9, -12(fp)
l236:
	pushl	r0
	pushl	r7
	calls	#2, g35
	brw	l237
	movzbw	16(r7), r4
l237:
	incl	r2
	rotl	#3, r9, r9
	tstl	24(r6)
	beql	l238
	clrb	r4
l238:
	mnegl	r3, r5
	pushl	#20
	pushl	r7
	calls	#2, g5
	bicw3	r1, r9, r2
	tstl	12(r6)
	beql	l239
	bicl3	4(ap), 56(r6), r2
l239:
	tstl	24(r6)
	bneq	l240
	extzv	#12, #18, r4, r4
l240:
	pushl	r7
	calls	#1, g30
	clrq	-16(fp)
	brw	l241
	movzwl	34(r7), r9
	movzwl	r3, r9
	movzbl	r4, r3
l241:
	subl3	r4, 44(r6), 28(r6)
	bisl3	-16(fp), 48(r6), r9
	tstl	r11
	bgeq	l242
	nop	
	movzbl	33(r6), r5
	incl	r9
l242:
	ret	
	.align	2
f16:	.word	^x07C0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#1, r8
	mull3	4(ap), 4(ap), r5
	tstl	24(r6)
	beql	l243
	addl2	r2, r11
l243:
	cmpl	24(r6), #0
	bneq	l244
	addl3	r1, r3, 16(r6)
l244:
	pushl	r7
	calls	#1, g8
	cmpb	20(r6), #5
	bgtru	l245
	movab	(r7)[r8], r4
l245:
	subw2	(r7), r1
	movq	52(r7), r2
	nop	
	pushl	r9
	pushl	r7
	calls	#2, g13
	bbc	#2, 20(r7), l246
	movzbl	33(r6), r3
	addl2	#11, r2
	xorl2	r1, (r6)[r8]
l246:
	tstb	20(r7)
	blequ	l247
	bicl3	r9, r5, 52(r7)
l247:
	pushl	r7
	calls	#1, g15
	clrl	r9
	extzv	#11, #1, (r7), r3
	subl3	(r6), 16(r6), r0
	movab	32(r6), r1
	movab	-32(fp), r2
l248:
	movb	(r1)+, (r2)+
	bneq	l248
	pushl	r6
	calls	#1, g11
	bicl3	#59, r11, r0
	bneq	l249
	addl2	r2, r9
l249:
	mfpr	#2, r0
	movl	8(r0), r1
	cmpl	20(r6), #1
	bgtru	l250
	mfpr	#2, r0
	movl	60(r0), r1
	addl3	(r6), 60(r6), r3
	rotl	#5, r9, r3
l250:
	ret	
	.align	2
f17:	.word	^x0BC4
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#4, r8
	cmpl	24(r6), #1
	bgeq	l251
	xorl2	r3, r1
	mfpr	#2, r0
	movl	60(r0), r2
l251:
	pushl	r3
	pushl	r7
	calls	#2, g4
	clrl	r0
	tstl	12(r7)
	bgtru	l252
	rotl	#13, #8, r0
l252:
	tstb	20(r7)
	beql	l253
	bicl3	#2, r1, r3
	movzwl	56(r7), r3
l253:
	pushl	-4(fp)
	pushl	#29
	pushl	r7
	calls	#3, g27
	brw	l254
	clrb	r1
	movzwl	33(r6), r2
l254:
	bbc	#0, 12(r7), l255
	decl	r1
l255:
	extzv	#1, #5, r1, r0
	tstb	24(r6)
	bgtru	l256
	addl2	r4, -4(fp)
l256:
	pushl	r1
	pushl	r7
	calls	#2, g24
	cmpb	24(r7), #7
	blss	l257
	moval	(r7)[r8], r9
l257:
	subl3	r0, r0, r9
	rotl	#6, 44(r6), r5
	moval	dat, r9
	pushl	r7
	calls	#1, g7
	cmpl	20(r7), #5
	beql	l258
	movzbl	r2, r0
l258:
	addl2	4(ap), r0
	movd	dbl, -(sp)
	cmpb	20(r6), #1
	beql	l259
	clrb	-8(fp)
	movzwl	r0, r9
l259:
	ret	
	.align	2
f18:	.word	^x0BE0
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#7, r8
	brw	l260
	addl3	r9, r2, r2
l260:
	movw	#7, 60(r6)
	brw	l261
	addl2	#11, r0
l261:
	brw	l262
	extzv	#23, #4, r0, r5
l262:
	tstl	24(r7)
	blss	l263
	incl	r9
l263:
	pushl	r2
	pushl	r3
	pushl	r7
	calls	#3, g6
	decl	r5
	tstl	20(r7)
	bgtru	l264
	bisl2	4(r7), r1
l264:
	tstl	20(r6)
	blequ	l265
	bicl3	r0, (r6)[r8], r0
l265:
	pushl	0(r6)
	pushl	56(r7)
	pushl	r6
	calls	#3, g12
	brw	l266
	decl	0(r6)
	mfpr	#2, r0
	movl	44(r0), r1
l266:
	brw	l267
	mfpr	#2, r0
	movl	4(r0), r1
	bicw3	#10, r4, r0
	movzbl	r9, r9
l267:
	brw	l268
	movb	r9, r1
l268:
	cmpl	20(r7), #0
	bgtr	l269
	rotl	#27, #20, r11
	rotl	#1, 16(r7), r3
	bicw3	#6, 4(ap), r4
l269:
	pushl	r4
	pushl	r7
	calls	#2, g28
	brw	l270
	clrb	r4
l270:
	brw	l271
	xorl2	0(r6), r11
l271:
	movw	#10, r9
	brw	l272
	clrb	r3
l272:
	extzv	#19, #4, (r7), r0
	pushl	r7
	calls	#1, g9
	addl3	(r6)[r8], r4, r3
	movc3	#40, (r7), buf+8
	brw	l273
	subl3	#3, #36, r2
	addl3	0(r7), r5, 16(r7)
l273:
	rotl	#5, 4(ap), r11
	brw	l274
	ashl	#23, (r6), r9
	addl3	r0, 4(ap), r2
l274:
	ret	
	.align	2
f19:	.word	^x0BC8
	subl2	#32, sp
	movl	4(ap), r6
	movl	8(r6), r7
	movl	#3, r8
	addl2	r9, r11
	brw	l275
	bisl2	r9, r9
	rotl	#21, r0, r5
	xorl2	r2, r1
l275:
	brw	l276
	moval	dat, r9
l276:
	tstb	24(r6)
	blequ	l277
	addl3	r0, r3, r4
	decl	-4(fp)
	movb	r5, 52(r6)
l277:
	addl3	r9, r2, r0
	pushl	r7
	calls	#1, g6
	rotl	#30, r0, r1
	brw	l278
	incl	r2
	ashl	#12, r5, r2
l278:
	bicw3	r0, r5, r9
	tstl	12(r6)
	bleq	l279
	rotl	#24, #15, r3
l279:
	pushl	#25
	pushl	r7
	calls	#2, g10
	brb	l280
	movzwl	r9, r0
	addl3	#25, #15, r4
	movb	r4, 60(r6)
l280:
	movzbl	20(r6), r0
	bgtru	l281
	clrb	r9
l281:
	bicl3	#31, r11, r0
	beql	l282
	movb	56(r6), r4
	rotl	#19, #13, r11
	addl3	r5, r1, r5
l282:
	pushl	r4
	pushl	r7
	calls	#2, g19
	tstb	24(r6)
	beql	l283
	moval	-8(fp), r0
l283:
	addl3	#5, 4(r6), r4
	xorl2	#9, r0
	ashl	#5, r1, r0
	casel	r8, #0, #2
l284:	.word	l285-l284, l286-l284, l287-l284
l285:
	mfpr	#2, r0
	movl	56(r0), r1
l286:
	clrl	28(r6)
l287:
	pushl	r7
	calls	#1, g1
	tstl	24(r6)
	bneq	l288
	movq	4(ap), r0
l288:
	cmpl	12(r6), #7
	bgequ	l289
	addl3	-8(fp), 16(r7), r9
l289:
	ret	
	.align	8
dbl:	.long	^x00004080, 0, ^x1234C5A7, ^x55555555
	.align	64
dat:
	.long	34666564, 3743401000, dat+5568, 1, 3174704850, 5, 0, 70762125, 2003073121, 1969422450, 1176166477, 3404344933, 3220920525, 2751980, 1266873764, 968877043
	.long	3523006634, 2966387711, dat+6144, 1, 958785810, 5, 0, 3504504148, 7823993, 1769437044, 3172532556, 4104141589, 1710861424, 2414336248, 1369967045, 2302562829
	.long	438752974, 1476622227, dat+13120, 1, 857376653, 5, 0, 1338805897, 1969907564, 6516581, 2000440649, 1404500563, 3334888650, 2176429975, 1044508463, 3863631160
	.long	391386339, 735471566, dat+1984, 1, 3728776206, 5, 0, 3299119711, 1970434672, 1744857957, 2776506289, 1880200228, 1586846347, 349322929, 673937525, 920155867
	.long	3110906989, 806389832, dat+7680, 1, 1599088627, 5, 0, 494980757, 1701471074, 6977655, 1391542804, 1961498360, 3289096658, 3894456055, 2143115610, 2086045583
	.long	2080423059, 1483776520, dat+64, 1, 3061052487, 5, 0, 1213439656, 7169653, 1919382646, 4265322539, 113248056, 1818349978, 3780050192, 2777118318, 4188456903
	.long	416390660, 1430604161, dat+6144, 1, 4063001394, 5, 0, 1004069420, 1970238067, 1694529642, 3822414778, 2322383183, 4288077877, 839087936, 518732041, 1922702504
	.long	4097460702, 2828055225, dat+7808, 1, 1188439666, 5, 0, 649540599, 1819636836, 1835688960, 1627040847, 4154381276, 2681591898, 2568329743, 1073202286, 2201890372
	.long	3991403807, 1454781894, dat+7488, 1, 2097253665, 5, 0, 1182023751, 6775657, 1786015600, 200652589, 2044480875, 2133533377, 1243207563, 3364658210, 3246829159
	.long	553070431, 3554789895, dat+13120, 1, 3407435635, 5, 0, 326077865, 1887008355, 1979740785, 3053286041, 724984893, 1805984575, 1079203416, 769860200, 1067603997
	.long	30341571, 1569321029, dat+4800, 1, 97552510, 5, 0, 3335637350, 7038826, 1885501538, 861599495, 2288478628, 547523843, 1076632345, 3596299676, 4049179577
	.long	1527586965, 1238138392, dat+10944, 1, 1934616571, 5, 0, 3643787942, 6908780, 1953460596, 4050033278, 2160088592, 2564204998, 4205303907, 4268844499, 1307554576
	.long	2114435231, 3109701683, dat+5824, 1, 3767489024, 5, 0, 2275312778, 1903387495, 1885432320, 2088850779, 1664216842, 2132813158, 3524797226, 2989491915, 397497073
	.long	4244805874, 2760246246, dat+7936, 1, 4205307564, 5, 0, 238980034, 1752722042, 1801781355, 1578090897, 416493679, 1963072696, 3538795341, 1480221597, 77676289
	.long	2839333449, 3492109749, dat+2304, 1, 193169570, 5, 0, 2538348075, 1717725305, 7106169, 4186477984, 1137492355, 3963759716, 352407654, 4092888594, 1020932758
	.long	2367221709, 1045587794, dat+9088, 1, 2635960898, 5, 0, 4026144205, 1785622126, 1969553516, 607505283, 2533576420, 1180451700, 3588401707, 51974087, 1628844279
	.long	3332232169, 1785599996, dat+1792, 1, 4285456448, 5, 0, 1554364375, 7109237, 1786409081, 1121393058, 1652315737, 1777493941, 3973768306, 2015737243, 1799898906
	.long	3937212905, 2784587212, dat+9088, 1, 1216039644, 5, 0, 1402534184, 1633972076, 1845525114, 2191202179, 1088922053, 1153436257, 460560246, 1763460653, 653107997
	.long	1288144789, 1079268151, dat+0, 1, 4061619690, 5, 0, 3071343340, 1836674424, 7105889, 582024373, 3070756194, 1699909204, 2460202915, 1641155472, 3484466610
	.long	704256753, 2627916474, dat+13952, 1, 1472565804, 5, 0, 3574983187, 1903261045, 1946188406, 795716676, 2072140977, 1561522854, 3259349430, 1884885036, 3680355132
	.long	526899311, 2131432619, dat+9088, 1, 3540499091, 5, 0, 2347003632, 2004512624, 7368814, 920231901, 3517903761, 3438624889, 2990474533, 2389059808, 3808764561
	.long	169906185, 683904716, dat+1536, 1, 3455561059, 5, 0, 4131590844, 1719298418, 6386040, 2296051800, 1107763993, 1840443025, 522333057, 1250973302, 3858684145
	.long	587233348, 3356646012, dat+1344, 1, 2457191384, 5, 0, 3961515953, 6715758, 1685549431, 2941396296, 3296683184, 2941028521, 390596891, 1498896385, 1319300368
	.long	2753288914, 1040945395, dat+10880, 1, 773215827, 5, 0, 411483060, 1635410276, 1836056679, 2369523591, 600854481, 3068720721, 1440243847, 3394871417, 1479161852
	.long	1320571269, 2472808913, dat+13184, 1, 2264387315, 5, 0, 2379067465, 1633841772, 2030072935, 1726798813, 2466129479, 3423153514, 2091190635, 2177778275, 741874902
	.long	165383377, 3088789917, dat+11136, 1, 1631838068, 5, 0, 859383372, 1969648245, 2036492288, 1067796924, 3374264638, 1095475261, 1703240013, 1819633995, 3376201924
	.long	4281388277, 2242928721, dat+10688, 1, 1727854767, 5, 0, 3321826675, 1651140984, 1668050432, 3287405502, 3837574633, 3649257087, 848659193, 713179281, 1147578444
	.long	1648387939, 887626646, dat+11584, 1, 3485843157, 5, 0, 1457826824, 1651472231, 1744861559, 2237621204, 1426804227, 2730529490, 829580917, 3695601954, 3721651914
	.long	2326678557, 2324135901, dat+6912, 1, 2167366589, 5, 0, 2808110921, 1785028975, 1728078703, 3092207402, 3916332390, 1212203592, 2581438560, 359412405, 3001097381
	.long	587545417, 1143555898, dat+10176, 1, 899211788, 5, 0, 289599563, 1969449068, 1651769454, 2894508774, 3559528521, 555664664, 1612117982, 3641230449, 2791565292
	.long	1718486691, 3504211969, dat+128, 1, 3677696369, 5, 0, 268148454, 1684894564, 1852113000, 1739790787, 2286053976, 4148177132, 1644390820, 4222548145, 797600426
	.long	1647049672, 251979271, dat+2368, 1, 2890750069, 5, 0, 3261276267, 1635214970, 1744856162, 2503362379, 4057613917, 3174028817, 634931211, 2027912889, 2254369071
	.long	1446582990, 3247639771, dat+11008, 1, 1381095563, 5, 0, 3620382900, 2038067057, 1903389696, 956319333, 3869509534, 3479052185, 1648718978, 2873174471, 2398986506
	.long	1448493979, 1521445697, dat+10496, 1, 1122276619, 5, 0, 2439781576, 1952672885, 1952807168, 624300479, 2762210926, 660749548, 698254896, 4178672111, 1007085970
	.long	2292965050, 1597913086, dat+1408, 1, 49824346, 5, 0, 3150129526, 1701081699, 7567468, 2375476905, 958069584, 3581059400, 916233314, 302775927, 731703404
	.long	4127544021, 2538763203, dat+10240, 1, 4276643144, 5, 0, 1381016390, 7566191, 1818848376, 3476183066, 1270044214, 1309492720, 962358151, 3304086228, 1477042636
	.long	2259417912, 901939204, dat+15424, 1, 4034376120, 5, 0, 2572819855, 7958122, 1667332194, 2649436722, 188531730, 2205878761, 2335158625, 1450331881, 3006068136
	.long	1707396609, 3987833724, dat+7936, 1, 1629648397, 5, 0, 356506725, 1651927664, 1668153466, 2850579662, 506446640, 25157961, 1823792267, 672665645, 557427163
	.long	2554430453, 3339060127, dat+14784, 1, 389921332, 5, 0, 3715522117, 1768973945, 1667917568, 4175571085, 3517189921, 1493837801, 4004577204, 3197913739, 1053446462
	.long	447904257, 42136162, dat+14080, 1, 958088182, 5, 0, 1199107088, 1920427362, 7762289, 2151271890, 1354159350, 2467633025, 705366980, 2398574087, 3322972494
	.long	1280095389, 1122564492, dat+14848, 1, 3118957444, 5, 0, 3540412541, 1954177648, 1634695424, 3106320541, 64555701, 1078123422, 101583457, 3244212332, 2370948256
	.long	957241778, 914076683, dat+8064, 1, 2037975353, 5, 0, 1467734248, 6911586, 1735686252, 1217500683, 4143349665, 4172392505, 1563510706, 1266772145, 2627775987
	.long	3885790379, 3237540734, dat+12672, 1, 3202696207, 5, 0, 771118429, 1835427694, 6911856, 2947442133, 1362464775, 3676716583, 1179735228, 765944098, 1389025374
	.long	3204464185, 982223904, dat+7744, 1, 1150497760, 5, 0, 2466968936, 1684305515, 1735393395, 1761667002, 1406105187, 859410123, 3287979662, 1375960697, 2466594930
	.long	4245560962, 3490651464, dat+15296, 1, 912453591, 5, 0, 3400120100, 1987406962, 1811969391, 1418012311, 3817380593, 3424475206, 853844148, 2704260704, 2531428449
	.long	449196959, 474431833, dat+6400, 1, 3106075697, 5, 0, 2916001050, 1685741939, 1778410342, 4176093679, 3309709558, 1094642385, 2618541237, 856436710, 607283593
	.long	1375478712, 2952959168, dat+3712, 1, 4114427397, 5, 0, 2346810139, 1751479143, 1635019776, 2033814136, 3418618213, 2305070778, 3127818094, 2453861329, 1363197078
	.long	3983501487, 1912481003, dat+10240, 1, 601130937, 5, 0, 3813632867, 1970237552, 1728084582, 3195237011, 4114900076, 3382930133, 3169814939, 1680973560, 2523824799
	.long	1158032984, 1225664669, dat+5760, 1, 937617844, 5, 0, 3146588850, 1902933098, 1879077239, 1857954769, 1774694909, 750307271, 1119949322, 759498697, 1754931903
	.long	2943778144, 1591625267, dat+10432, 1, 2740483090, 5, 0, 1314065100, 6648683, 1818976622, 3432772280, 2589633687, 1858296629, 1142801574, 2695000174, 311093704
	.long	491731171, 3308385139, dat+15808, 1, 106866732, 5, 0, 145121448, 6841970, 2053994081, 2907418843, 1607763067, 319775853, 1882226537, 101762138, 2458906079
	.long	1002885822, 633677724, dat+11456, 1, 3619364570, 5, 0, 1789783518, 1734899834, 7890805, 2483289488, 259393344, 176779805, 661368218, 2345394469, 2817398950
	.long	1535177137, 2142497658, dat+8064, 1, 2866760049, 5, 0, 1419628608, 2036756581, 1651638378, 3218133606, 1893224228, 3227485684, 4196877876, 1863510297, 994031729
	.long	633318554, 4267974951, dat+1536, 1, 863136534, 5, 0, 1807355738, 1937075821, 1785426688, 1532503773, 2400034168, 3208422509, 882071555, 3581254282, 322380027
	.long	2959057717, 3484415616, dat+8512, 1, 2788333584, 5, 0, 1813661730, 6584933, 1970566777, 2644979796, 1006563961, 1677316570, 3044141620, 243218344, 1517742680
	.long	1470013013, 2357217788, dat+5760, 1, 1048268576, 5, 0, 3159633875, 7039085, 1718908789, 1393048406, 489604288, 2829241973, 537990071, 1895367491, 953645583
	.long	1668365039, 2037642177, dat+11904, 1, 929133527, 5, 0, 605779154, 7824485, 2054253669, 183889249, 1838240795, 3834982668, 577377484, 4291885550, 123129915
	.long	1795165206, 242487741, dat+8384, 1, 227919644, 5, 0, 3055498688, 1853059962, 1902313589, 1506693398, 1953395279, 292031264, 1522014744, 3605469575, 2774355633
	.long	1376321506, 4134061217, dat+13696, 1, 2231815819, 5, 0, 1126714565, 2004313714, 1845522790, 3340472782, 1782292339, 2140361650, 1062064716, 1393304278, 3980530272
	.long	1464123290, 2230316860, dat+8576, 1, 555557338, 5, 0, 788608187, 1819109233, 1970536556, 694676880, 67717648, 1063701001, 1866898707, 3534663968, 550429103
	.long	8482642, 1536749005, dat+4544, 1, 3015873025, 5, 0, 1341350082, 2003723119, 7960434, 72900938, 2582974997, 2207105942, 2744298025, 1633922317, 177167013
	.long	434520534, 1950109046, dat+6656, 1, 818504618, 5, 0, 98754327, 7761261, 2020499825, 584043698, 3079282357, 2488145105, 2590458370, 3754512594, 2269083422
	.long	4294621458, 131115128, dat+13184, 1, 4064122007, 5, 0, 2676678025, 1684239974, 1862296941, 2580825253, 1135122989, 1712358296, 295796469, 898455437, 1117041010
	.long	4060289278, 599080033, dat+6272, 1, 4005455302, 5, 0, 935427780, 1835889784, 2020303104, 313374763, 3833992433, 1124173805, 1543262505, 704730106, 993817541
	.long	2067062190, 2700903733, dat+6080, 1, 1493592332, 5, 0, 4078624407, 1869702508, 1902641256, 2943476271, 3317961438, 2613060924, 2882548739, 3897326064, 181167064
	.long	1802975177, 3509142567, dat+8192, 1, 788068943, 5, 0, 3389973589, 2037607288, 2021130360, 1316315943, 2646851241, 3865971577, 996039710, 2603146980, 4022678
	.long	1381541237, 3209940808, dat+7232, 1, 393507554, 5, 0, 794368011, 7365987, 1969909370, 2349242248, 2443640056, 4096910009, 2054427768, 1422150508, 2531207622
	.long	4023135432, 1330141458, dat+192, 1, 855816293, 5, 0, 2984271262, 1651205498, 1819803757, 2094674367, 3982069444, 3086960994, 1462526662, 791327017, 614688608
	.long	1817122669, 1683221893, dat+10240, 1, 2244372096, 5, 0, 3157432834, 1919840887, 1818785792, 3012716861, 948846384, 2039401390, 3282800110, 4055583894, 2375967563
	.long	2202507562, 917551269, dat+14528, 1, 1003860974, 5, 0, 3166102269, 1886548343, 1786380402, 2139061140, 4167069622, 3287991710, 2266149766, 4248515293, 2644370998
	.long	3156441715, 2350098881, dat+15808, 1, 2796273590, 5, 0, 2504998865, 1752133475, 2046849395, 3480072575, 1360045401, 2185734666, 2614032605, 4177280154, 2499718390
	.long	1487360311, 1650438854, dat+9088, 1, 4063122343, 5, 0, 2049108894, 6580594, 1635415393, 1786111297, 1379419409, 2842622522, 2775030278, 2394583697, 2511145885
	.long	832130268, 3184151316, dat+4992, 1, 2232976042, 5, 0, 682633261, 1769104239, 1953890402, 1487826817, 2773248652, 1551036934, 3027384280, 4080030377, 3574067946
	.long	2603362164, 3807474528, dat+16256, 1, 1706269809, 5, 0, 1828360050, 1786344821, 2036924524, 4068235765, 4040595031, 1579636663, 648823243, 2163442084, 1350303940
	.long	3573993250, 2702744708, dat+5376, 1, 2292174851, 5, 0, 1497317156, 1717985912, 1819899392, 2762177557, 1745649379, 1170172407, 3855287032, 3861414702, 3675217274
	.long	576932544, 3393727574, dat+7552, 1, 747400931, 5, 0, 1495185856, 2003464045, 7502190, 2478464510, 1118762499, 3588358807, 4001828987, 2133004651, 605858685
	.long	1255398453, 1166400957, dat+3968, 1, 202464811, 5, 0, 3440167476, 1869048173, 2019819632, 1961433117, 2110087870, 1991839242, 2578257446, 2513511256, 37196504
	.long	1138543696, 2962033365, dat+11456, 1, 500417725, 5, 0, 82632232, 7305574, 1784899957, 836971442, 3500930570, 1281230293, 2174703660, 1147132321, 3823757627
	.long	411614181, 3463963849, dat+10560, 1, 3013122954, 5, 0, 3900333583, 1802789230, 1668967680, 1561022005, 1561043750, 3697438072, 3013920244, 3399385723, 322715093
	.long	3231528551, 3400189754, dat+13568, 1, 2985325676, 5, 0, 3963216174, 2053661044, 1744861558, 235454534, 2642485118, 3521292834, 2989388220, 2427707176, 3133794364
	.long	3048588595, 3693906914, dat+11648, 1, 1113459702, 5, 0, 910633355, 1734635629, 6910325, 1309629319, 610531795, 2465342386, 657279569, 3139488471, 2219992445
	.long	1820278317, 1915443744, dat+3648, 1, 3962018476, 5, 0, 2621333752, 1902338921, 1660972144, 292607709, 4135979244, 3043346902, 3272029, 519636244, 2763483025
	.long	1449434444, 2234176101, dat+8512, 1, 1060076513, 5, 0, 7532774, 7763833, 1869701489, 3588868035, 4074086628, 3816336806, 2526242480, 2789383053, 94997548
	.long	265852103, 1476575260, dat+14656, 1, 3287089727, 5, 0, 186020842, 1634432873, 1953654784, 1176280237, 3263075231, 979834965, 3339371579, 2390570857, 1639149638
	.long	2005490991, 356210318, dat+13952, 1, 807168968, 5, 0, 3429639714, 1919443570, 1752654848, 2367691870, 2746841868, 1797166451, 2898292317, 4060196070, 1790623543
	.long	753089469, 4213965216, dat+8960, 1, 684036699, 5, 0, 1268369643, 2053864044, 1895851381, 3604033997, 1985923492, 3849435551, 725301118, 1169028480, 1353802066
	.long	3995011186, 577136831, dat+4864, 1, 1626672774, 5, 0, 16532906, 1751607658, 7038317, 449527244, 3634359814, 2676950270, 2549681946, 2684506746, 2900149230
	.long	2822967141, 3559422145, dat+7744, 1, 3049687839, 5, 0, 556136832, 7497849, 1634824804, 2693477057, 2866011795, 3334517542, 1687269001, 1054546905, 739824571
	.long	3402768812, 3273643441, dat+7616, 1, 1861861560, 5, 0, 3052012022, 1717727084, 1936195702, 4207321560, 2093287162, 3617638945, 2899452456, 2944884981, 2948593458
	.long	3695558707, 544722770, dat+11648, 1, 2070686911, 5, 0, 4154411232, 2003985522, 1986265205, 1105881848, 785256698, 3576502157, 4078020049, 1956477146, 360466876
	.long	1144697037, 769315420, dat+8512, 1, 341843324, 5, 0, 2260717261, 1819570031, 1785361408, 3976169749, 3467177138, 147817809, 688778101, 3224306219, 3411955740
	.long	3924753191, 548888027, dat+10880, 1, 2140859272, 5, 0, 1788856240, 1667392110, 1986290688, 3176226730, 430711785, 1208222836, 3209977569, 1342067845, 3726721016
	.long	772911299, 1399866708, dat+10496, 1, 2719364721, 5, 0, 985520841, 7435376, 1634432626, 3354153439, 1953609418, 1632755222, 2346642632, 1824911113, 1370466493
	.long	917389742, 3540960823, dat+4928, 1, 3906150921, 5, 0, 1573918041, 6514035, 1802592625, 2491196661, 798577822, 846283761, 4107616988, 2798293897, 786491400
	.long	3811461043, 2057572991, dat+7168, 1, 3086759402, 5, 0, 1031035912, 2019716708, 7759978, 3781849911, 1524059429, 200677222, 4139640856, 1236755137, 2382390929
	.long	1788754257, 2326909489, dat+1152, 1, 2405524787, 5, 0, 1475195762, 7566440, 1634103661, 700816691, 3740266366, 2709898788, 3069501968, 3523798686, 2293381062
	.long	1037612265, 3194244297, dat+13504, 1, 3547531436, 5, 0, 2190746144, 1869968502, 2030070650, 1653520361, 2494184321, 479943846, 2035859575, 3393742744, 959148805
	.long	156926127, 559687778, dat+9088, 1, 1842824563, 5, 0, 1573442632, 1835692392, 1870069872, 3539374683, 1893730851, 477361412, 3495366383, 2406635842, 2499511573
	.long	3622370974, 4057166000, dat+12032, 1, 2217512800, 5, 0, 3187193451, 2004380785, 1946185082, 2232917482, 3195898040, 2346714194, 3329088824, 788244588, 3963295119
	.long	1309900191, 3607318505, dat+16256, 1, 689158225, 5, 0, 3964948703, 1735813741, 1835559168, 345922653, 2988416920, 3195143015, 1453897893, 874962115, 1182036628
	.long	818913133, 313084181, dat+12672, 1, 2281778953, 5, 0, 90253557, 1650552688, 6383204, 872938631, 3878556067, 3688906151, 1532290796, 2380190947, 3526713093
	.long	3377427636, 3607185771, dat+13184, 1, 4113193167, 5, 0, 3306891377, 1634301045, 1885629952, 630402546, 2696534840, 4271477924, 3627562788, 4229611230, 1858202332
	.long	1974076451, 1324868960, dat+13696, 1, 910615202, 5, 0, 174369102, 1852732019, 1987076352, 2100035886, 2772945887, 2453784161, 2248767543, 1741373852, 1136467411
	.long	3257076033, 977300934, dat+5632, 1, 699434001, 5, 0, 3761741895, 2003138663, 2037605120, 3287890341, 3903250721, 3935703749, 2592374566, 2758018093, 1940148674
	.long	4266305938, 13395710, dat+5888, 1, 4134674254, 5, 0, 2417899251, 1685220972, 1801781365, 3990494191, 825750558, 4051697993, 2675073922, 685502961, 2217490136
	.long	3316848667, 2838700895, dat+832, 1, 2041904613, 5, 0, 2950775066, 1769634166, 1987601408, 3869299089, 3086077611, 812131501, 473735210, 1650849929, 2520548482
	.long	1324132478, 1334518208, dat+5888, 1, 4003963130, 5, 0, 541784434, 6514020, 1869707377, 383525574, 1752248534, 4064364313, 3478464965, 3995736753, 1390770729
	.long	4072119972, 1054382548, dat+1664, 1, 3680834311, 5, 0, 2850307946, 1819436146, 1870160128, 3788001981, 1665406731, 3320209020, 3295254928, 1346853418, 2388299752
	.long	1293908475, 2137422456, dat+8448, 1, 3715034416, 5, 0, 2897506605, 1701410168, 1717989888, 565009214, 4004573980, 1838470614, 1291744951, 1868848650, 2958228888
	.long	3286036196, 1631080018, dat+768, 1, 4112346135, 5, 0, 627083825, 1886087025, 6648694, 3460996483, 1280212707, 2537036946, 3001900109, 1663921179, 2518466997
	.long	3964168626, 3258774802, dat+12928, 1, 3436301320, 5, 0, 30739451, 1717991544, 1744856176, 1880473288, 1096469321, 382504151, 2941190357, 107558416, 2686228920
	.long	2191653822, 891243789, dat+5248, 1, 2078558840, 5, 0, 337688919, 1685416813, 7303790, 348789083, 1956196749, 254269583, 3619558928, 291244224, 447895233
	.long	218262549, 2211633925, dat+4544, 1, 1666871891, 5, 0, 712649296, 1735092592, 1912628066, 4228053507, 2578741491, 1413576075, 4186446141, 2206514297, 4257732464
	.long	573256607, 3184076832, dat+12544, 1, 1373450555, 5, 0, 2634719990, 1784903026, 2037842033, 1212097422, 1808627074, 1401520478, 4046046196, 3598237705, 3003168860
	.long	427563577, 3330354418, dat+6144, 1, 2974698254, 5, 0, 3580159058, 1802269812, 1835299328, 1992529480, 3866049095, 1845334926, 3373200288, 2041063367, 1767724773
	.long	27574042, 1192595393, dat+832, 1, 212065917, 5, 0, 2534076661, 1819374955, 1677749345, 1865054158, 2917772566, 1285283355, 2664385076, 2096926112, 3723186285
	.long	903309115, 2280838927, dat+8640, 1, 4046961679, 5, 0, 748313724, 1786277741, 1852899444, 2370919390, 654466833, 3050672371, 2391202776, 1555792112, 388104225
	.long	3274532687, 3066421040, dat+13696, 1, 1079031155, 5, 0, 50503956, 2037741171, 7498358, 1773061420, 834686634, 3448511944, 1758171997, 1333044968, 2879945754
	.long	2267344658, 1089953343, dat+7808, 1, 1356241401, 5, 0, 2850409768, 1935762290, 2053570661, 3147049212, 1259781175, 2166805038, 1192400825, 2128885984, 3266760007
	.long	670326095, 912694365, dat+1088, 1, 2190139187, 5, 0, 1372544849, 1752588918, 1694528632, 994111008, 1124447529, 2781652178, 3996629603, 2697845135, 3112060428
	.long	4040138261, 2096229784, dat+3328, 1, 847012174, 5, 0, 526290411, 7234919, 1836672883, 2342821553, 1994471121, 1814337309, 3889715677, 2139804064, 2986772308
	.long	4092161345, 900950969, dat+4032, 1, 2109338520, 5, 0, 1186060602, 2019977061, 2013295730, 3023353147, 984894191, 3509489442, 1302404161, 717766268, 3652112247
	.long	2450347624, 1601713145, dat+4992, 1, 2598032861, 5, 0, 3957051405, 1987274100, 1651441784, 1538376432, 3850029419, 3598966410, 1256799131, 2136999754, 3201607284
	.long	1441674998, 4149235142, dat+704, 1, 2407526710, 5, 0, 706724902, 2019981927, 1835532398, 4202746022, 2309637664, 506220814, 948621573, 1232846753, 3930027619
	.long	3053489848, 4165844191, dat+7296, 1, 1986312849, 5, 0, 143304069, 1667921002, 1735223808, 2871263485, 3326776054, 2576482067, 3862423938, 11884086, 1696702571
	.long	157990547, 2108859662, dat+4480, 1, 3776056394, 5, 0, 4127643549, 1634165626, 1718384128, 3532631532, 3848710385, 148303768, 3801578897, 4083668333, 3233823535
	.long	1180693393, 1184607915, dat+7168, 1, 573366537, 5, 0, 2729313662, 1987212129, 1929405803, 3501169096, 3299220563, 133321891, 3615749919, 857782312, 3322423761
	.long	3145488217, 3062598483, dat+9792, 1, 4199554097, 5, 0, 2462438549, 1969645421, 1795191138, 44050770, 2091925896, 3487985999, 1273222622, 3333039027, 3373191243
	.long	1628983445, 3530468981, dat+10048, 1, 1481183468, 5, 0, 3426601211, 2053928561, 1701707873, 415488949, 670465583, 1079115052, 61333213, 3591909480, 3999188232
	.long	480642398, 246015055, dat+2368, 1, 3055829650, 5, 0, 4032798370, 1786082671, 2046846063, 3639524081, 648704747, 4272414091, 180829208, 745777973, 101190901
	.long	1759376438, 1026718385, dat+14784, 1, 1697623577, 5, 0, 2362042750, 1818323816, 1836544000, 3353642573, 4104068543, 664240599, 3916954998, 2030685207, 1709707079
	.long	2154558014, 2254240297, dat+5952, 1, 447178202, 5, 0, 1080672724, 1953330802, 2037738496, 1760286651, 2815496135, 4169465256, 3492020421, 3819515087, 402243947
	.long	976008206, 2537781064, dat+7104, 1, 1734768733, 5, 0, 3570025626, 8024954, 1634890862, 172476190, 3153486383, 1357105671, 2592549874, 2598091941, 2599142587
	.long	456663641, 1809383765, dat+4928, 1, 1282830869, 5, 0, 3559419316, 1868853861, 2019688556, 680217312, 2450226746, 4161697444, 3805090721, 882621146, 105640375
	.long	2468416922, 3032219171, dat+8192, 1, 838502265, 5, 0, 354854044, 1685419374, 6842234, 892635269, 4265906101, 3172816464, 3632284810, 3223884063, 2365087542
	.long	3312016747, 487433188, dat+3968, 1, 3922431367, 5, 0, 3762124760, 1919902306, 2036727911, 3350485575, 3444617969, 297254042, 1106588150, 3888096507, 2271927224
	.long	1509587462, 450936557, dat+9152, 1, 1390328535, 5, 0, 747962481, 1836218721, 2046847074, 2111037292, 459294759, 2627597362, 178265734, 1397368694, 1869450393
	.long	2438252803, 3141991939, dat+13376, 1, 2130679698, 5, 0, 2718216742, 1718773110, 2037277952, 3397054313, 2400859231, 523131296, 53967126, 908213645, 3267259141
	.long	2096377797, 219554574, dat+11968, 1, 3422055282, 5, 0, 114084693, 7826791, 1970889842, 3216438619, 853341330, 1986701184, 1523841744, 4217530534, 2545075358
	.long	723418497, 561535796, dat+320, 1, 962133390, 5, 0, 1863528480, 1651207271, 1853292647, 4206199389, 4164153503, 998297303, 1192356822, 1371138681, 600208816
	.long	3721459997, 4074551908, dat+2432, 1, 1551003394, 5, 0, 4238901297, 2003335791, 1768317952, 1108874034, 3291768061, 745572031, 23893454, 1008427884, 863325798
	.long	3538146395, 3400469688, dat+10752, 1, 2403941301, 5, 0, 2430350518, 1719300983, 1937113189, 2557491165, 1123401513, 4055011437, 2301460893, 647283166, 33382155
	.long	4073483906, 3230040781, dat+4416, 1, 3974596346, 5, 0, 2179974405, 1868721266, 1717987072, 231907807, 3839687464, 2035514672, 760474598, 159612425, 2140573664
	.long	4226177429, 3344300379, dat+5504, 1, 1391995235, 5, 0, 2098050720, 7629683, 1870230646, 4252143716, 2117836174, 792398769, 164894919, 2233757731, 1234138440
	.long	2988330816, 1598658160, dat+10752, 1, 3377135391, 5, 0, 4086814121, 1869573985, 1769144422, 1975593464, 2957722830, 3384185766, 1771805093, 2137463068, 4137484086
	.long	1832811336, 741282302, dat+10880, 1, 3212179237, 5, 0, 114244852, 1936028280, 1651638376, 2025282769, 936724473, 1230819630, 2030098398, 3365757658, 3376983069
	.long	3926751660, 83279884, dat+15424, 1, 1089493279, 5, 0, 4147780003, 7567730, 1852271220, 4034987473, 1463952293, 4250289271, 763601152, 3311443029, 4008570959
	.long	41667911, 2019271756, dat+2112, 1, 439980901, 5, 0, 4087692865, 7762031, 1635017570, 2036908594, 3529033207, 1823231081, 1304779382, 4109104310, 999627737
	.long	2194527612, 1115102321, dat+7424, 1, 2461306197, 5, 0, 2254113616, 1719234671, 1795188087, 3222137602, 800483165, 2916160579, 3715337536, 368090787, 2853427827
	.long	4094178056, 632035328, dat+15616, 1, 3833950624, 5, 0, 135905621, 1836345719, 7567466, 645030014, 116744868, 257863828, 3605938186, 1247984263, 3844170922
	.long	2964341264, 2846502565, dat+2752, 1, 3360510794, 5, 0, 492701195, 1987604848, 1633969920, 2822204849, 939997570, 540816195, 2184893687, 3721030383, 2854940688
	.long	2973010517, 1965901397, dat+9024, 1, 2235239718, 5, 0, 2241272263, 2054385763, 2037410304, 2450948249, 124986787, 3642595531, 1597076730, 1947533243, 672346664
	.long	989966083, 1793873504, dat+11648, 1, 3560042332, 5, 0, 3982568867, 2020764280, 7369321, 1650011381, 3185960338, 488091924, 1286473104, 2173429011, 580642297
	.long	1807378559, 1679760110, dat+2112, 1, 3139461036, 5, 0, 3391569608, 2020436842, 1644193123, 448689718, 3708119284, 3633622397, 3281783072, 2281736201, 2544561576
	.long	3270109578, 3808625808, dat+13568, 1, 1537659616, 5, 0, 780752667, 1802599015, 1811964262, 581388181, 2287926543, 1113162654, 2288834849, 2739851127, 4113142507
	.long	584548256, 54553648, dat+12992, 1, 4138842400, 5, 0, 3434357273, 1919842165, 2046847846, 4074399962, 96486636, 3016449111, 3730265071, 4147323451, 3850230464
	.long	1899948756, 1569925587, dat+15360, 1, 4294824375, 5, 0, 1895546422, 1853253996, 7694195, 3735385267, 1108155333, 2387307578, 327170602, 3753392696, 1023737850
	.long	2959147323, 1127131747, dat+6272, 1, 815043869, 5, 0, 2877434303, 1768061285, 1919090800, 3558174576, 114943810, 1291304529, 3413882466, 520035849, 3666775426
	.long	1657929602, 2124392529, dat+4608, 1, 361578768, 5, 0, 3696713299, 1668840052, 1795188834, 1580900507, 3406667686, 2903738485, 647474826, 4238157643, 3465975766
	.long	2114686164, 2729547066, dat+11456, 1, 1957266385, 5, 0, 364107268, 1802138219, 1744859505, 863238440, 994610058, 3739776804, 2687099227, 2377567455, 268706889
	.long	2262237900, 1661862804, dat+3520, 1, 412401791, 5, 0, 3799982411, 1987734627, 1970405491, 1132577786, 3211172247, 902254948, 4058765417, 1611318889, 1634352016
	.long	3559125599, 1342176814, dat+15680, 1, 1227847347, 5, 0, 1638796273, 7562348, 1734767468, 2290887890, 3599465912, 2386207663, 1065174904, 3927665823, 2261778856
	.long	620827042, 2279045245, dat+10304, 1, 2911648573, 5, 0, 1254184171, 1986358137, 1936326761, 3849997289, 145528964, 1676735757, 3234316938, 929866206, 1318461984
	.long	3800451831, 2663865105, dat+12224, 1, 2779857529, 5, 0, 1517842304, 2020631911, 1667694701, 1855429622, 3444783429, 3180186485, 2119303891, 3010348397, 4089013579
	.long	2793309667, 2093632973, dat+832, 1, 3953821460, 5, 0, 3403964304, 1819372405, 6450035, 924267293, 3302824660, 159007603, 2563445099, 378182252, 147963438
	.long	870938953, 3983880111, dat+7104, 1, 2584721104, 5, 0, 501229840, 1802072693, 1936916589, 2124997031, 3228653339, 2922376580, 509937001, 2253169002, 793704256
	.long	1015502285, 4036695820, dat+13376, 1, 1145976168, 5, 0, 1658021812, 1667855974, 1895852915, 2808002945, 2237576270, 2897799036, 440038568, 3615401980, 1107879877
	.long	3093419613, 1132928074, dat+7616, 1, 1779234780, 5, 0, 245862996, 2003531888, 1986292480, 542800215, 272269596, 811909400, 3778660191, 1448810152, 2771869115
	.long	1391884095, 2220833512, dat+7936, 1, 2753331318, 5, 0, 1011739865, 1885960290, 7239521, 3126951416, 959461664, 3194025117, 4045355883, 2894946941, 2662665223
	.long	2742157038, 3452527018, dat+8320, 1, 693980056, 5, 0, 2847819816, 1969906802, 1795187834, 279257394, 2029044713, 1972521965, 2850440146, 1043869173, 580128517
	.long	3460229777, 4169665610, dat+11776, 1, 968266441, 5, 0, 1621586213, 2037084513, 1644195695, 1327256790, 3538525973, 318005536, 2599658869, 775158077, 3478791598
	.long	1583237606, 4186899812, dat+9920, 1, 4204730297, 5, 0, 943011722, 1886350194, 7235693, 650187168, 1668839769, 3518279616, 520024254, 3779021639, 2620597657
	.long	4226303759, 1643279913, dat+14784, 1, 3058343629, 5, 0, 3753773664, 7366246, 2019848568, 921678425, 1346706939, 815887780, 758086988, 2088207840, 3384898480
	.long	1237919986, 3473471470, dat+5760, 1, 2077204332, 5, 0, 1438713541, 1819767408, 1786052716, 2207517046, 339401957, 410199633, 2960900768, 174404831, 1230149458
	.long	2292665808, 3981089462, dat+13056, 1, 1754088677, 5, 0, 1118763827, 1903131246, 1895850612, 1618277285, 1563967895, 3282185866, 3551870400, 3315719548, 1491234490
	.long	543611187, 2322176095, dat+2816, 1, 2131963367, 5, 0, 4095119831, 1803052661, 7632489, 1789265662, 3481475583, 4016401708, 4284354639, 4265631667, 179952444
	.long	2975595845, 3417157152, dat+6208, 1, 1616131277, 5, 0, 1249969774, 1903585635, 1634205807, 1023895129, 3620977714, 3963736862, 1012976425, 20733705, 728059104
	.long	2749402509, 1505569257, dat+12544, 1, 4181205880, 5, 0, 415204724, 1818392675, 1635385450, 974524340, 747368855, 152157396, 1807122818, 1937093577, 2021884032
	.long	1074867579, 2658512630, dat+15168, 1, 3488384032, 5, 0, 292710253, 7764321, 1936613992, 2908635015, 2818429982, 3433332968, 3957752044, 2326344139, 1388800239
	.long	2949363778, 173269578, dat+10816, 1, 3508455291, 5, 0, 2216400931, 1769105529, 1717723904, 1090985320, 231784032, 3202154141, 1107308063, 1511155187, 86435302
	.long	422607365, 2376529919, dat+15744, 1, 3908060731, 5, 0, 121269392, 1684300139, 7239777, 2464348402, 2214844859, 2986562316, 2019973168, 366634455, 2488654420
	.long	3849051714, 2223920581, dat+5952, 1, 2055011856, 5, 0, 3287373790, 1634885999, 1869938788, 27008297, 3800292442, 3280563327, 454795478, 4051916632, 1272283158
	.long	402738851, 667078168, dat+1920, 1, 3782780450, 5, 0, 2409853120, 1953129316, 1684174848, 887843002, 2442037671, 3218985393, 1861473606, 1977703052, 2113377875
	.long	792477129, 960768717, dat+12928, 1, 870729635, 5, 0, 1688033112, 1702262893, 2020111872, 3168016159, 2544261619, 1359862126, 3097086919, 1017596675, 2141732776
	.long	732694615, 383836095, dat+6592, 1, 955653822, 5, 0, 299877712, 2020436838, 2020081768, 2741030958, 2164886477, 2345635043, 1576060126, 2658465658, 3052729578
	.long	2973981339, 3989767094, dat+6912, 1, 1519231913, 5, 0, 1970668968, 7305329, 1734766958, 3302993115, 2558912494, 2983963455, 962484193, 1031596748, 2259637656
	.long	1513840022, 1744791983, dat+12032, 1, 1298648992, 5, 0, 2853960254, 7498860, 1751279971, 1106479626, 1705923987, 3978968823, 3795833684, 3422301743, 4266352212
	.long	2496461893, 1017683709, dat+2560, 1, 1273619505, 5, 0, 946118237, 1903391342, 1895851108, 603251855, 1031902209, 4251653314, 2793019372, 1329340178, 1029081978
	.long	325433149, 325599439, dat+8768, 1, 727166762, 5, 0, 1797116351, 1651928697, 1919025256, 2356591535, 3892761712, 2734657266, 1351607698, 4078037471, 3260534518
	.long	4159594469, 2243125932, dat+1536, 1, 778623430, 5, 0, 1349647796, 1987017337, 1735030016, 3971673976, 1200733404, 2666713166, 2862391665, 1275499041, 1206294580
	.long	938968557, 4047874032, dat+9792, 1, 19984886, 5, 0, 3291839262, 7102830, 2037999722, 369054265, 3100863282, 2066173211, 71590318, 3767532119, 1745809271
	.long	3190827523, 3409803558, dat+13248, 1, 968433368, 5, 0, 568806327, 7496055, 1734504052, 3977322390, 1497072330, 613005733, 2113477425, 755869078, 2805526265
	.long	2336030092, 1651723676, dat+12672, 1, 3719545738, 5, 0, 4276304793, 1987538276, 2036824064, 1081649139, 529373009, 2808651125, 2197901580, 3446313930, 86207466
	.long	3095496812, 3343440022, dat+960, 1, 3809195983, 5, 0, 460043741, 1986818668, 2054029414, 3933223004, 4204696512, 2611108362, 1842531865, 728373099, 2325527246
	.long	135561784, 1001472146, dat+11136, 1, 2855559808, 5, 0, 2780499229, 1734828392, 1895855463, 129688053, 3116555485, 1129189948, 696897243, 3119357158, 4262366810
	.long	1939692797, 3490362852, dat+8960, 1, 1346869676, 5, 0, 2604566873, 1717987704, 1634957824, 3067118788, 3677108479, 724354604, 627884149, 2489734272, 1751724544
	.long	507907471, 2912555059, dat+14080, 1, 4124094362, 5, 0, 2142073277, 1718970995, 1761633391, 4279247392, 3110307452, 2343323172, 45377968, 3117286918, 3893026628
	.long	1518184447, 3403955299, dat+9408, 1, 4171371909, 5, 0, 2636604454, 1920295797, 1644195693, 412280281, 3274659347, 1485317706, 3743533982, 89377224, 3404533634
	.long	2186082749, 30074709, dat+256, 1, 3311634921, 5, 0, 763513351, 1986229877, 1986855015, 270751288, 1153786475, 207093062, 2947100368, 2854124915, 2849994872
	.long	2128874950, 551694879, dat+12800, 1, 3053066826, 5, 0, 1855903093, 7498095, 1718839411, 1356520987, 1727298874, 2964193445, 527197231, 4028599893, 4069041312
	.long	3840506057, 2163318326, dat+8640, 1, 1968838981, 5, 0, 1486128117, 7305325, 2054056045, 1713779621, 337395931, 3061040520, 759632977, 3137418413, 1497451773
	.long	2550392000, 1830310497, dat+320, 1, 2592539470, 5, 0, 708853570, 1919182958, 1920467064, 3458977580, 2744234409, 1141407389, 2507932835, 3994522947, 3602039628
	.long	3340978088, 1591118313, dat+8256, 1, 2142560172, 5, 0, 405797453, 1885760370, 2019688562, 3271915126, 1506889329, 1127644047, 2687028477, 1973699569, 1941704843
	.long	1318459089, 1191042716, dat+9280, 1, 926360025, 5, 0, 1575559525, 2020305523, 8025453, 458297264, 1003630671, 1621409263, 4091988215, 1584461283, 335448479
	.long	3816600286, 3069225927, dat+14528, 1, 3287413786, 5, 0, 3899165472, 1667528057, 6974315, 2978900596, 2893557097, 804365145, 1001232498, 2856007421, 2429000786
	.long	1545740602, 3823288177, dat+15296, 1, 1087024941, 5, 0, 3281482459, 1818653303, 6710121, 483133374, 2221445210, 988002292, 396657598, 387593715, 2848129322
	.long	931555300, 1409179909, dat+8256, 1, 2748566455, 5, 0, 1548340679, 2053666667, 2037186679, 2766072650, 789202549, 964075381, 3010173038, 3386057707, 2054153822
	.long	1375393177, 2952599391, dat+1536, 1, 1927794596, 5, 0, 2664961543, 1986357861, 6515814, 4230649727, 2410733529, 1712676877, 1898963335, 1558117201, 225709809
	.long	2776189622, 2596652167, dat+9344, 1, 1123573878, 5, 0, 2650654691, 1684562808, 1852178534, 248609949, 622334205, 847645901, 3865894254, 866274429, 669972951
	.long	838167651, 1169946811, dat+8640, 1, 1347917015, 5, 0, 3413283307, 1869377639, 1870230528, 560956555, 3723172775, 1621966028, 2528831028, 1875116463, 1690416340
	.long	3582770504, 4010755676, dat+12736, 1, 1945796844, 5, 0, 1431420534, 1785623405, 7562849, 1311342874, 2615357372, 3324240762, 3637805677, 498671826, 2432563362
	.long	2843619483, 3191000026, dat+6400, 1, 302829039, 5, 0, 3916390270, 1920362093, 1728078693, 160764483, 2067398087, 876193486, 1017319852, 2142488513, 3780080141
	.long	2487940481, 3903815084, dat+640, 1, 4176020192, 5, 0, 1078611814, 2053270122, 7561586, 1977630653, 2994201930, 3113302374, 3870659674, 3361028873, 1496414601
	.long	3170510626, 1682356954, dat+8064, 1, 2068854600, 5, 0, 3011831412, 1718249315, 1735786598, 2971400421, 621814513, 2281002010, 2817453728, 4003453434, 3391636151
	.long	320398412, 2600383466, dat+15360, 1, 1336488298, 5, 0, 3552373792, 1651073658, 1953103981, 1689914907, 2135439016, 1319387521, 1567915076, 2579620198, 1958031995
	.long	4204016980, 3360181238, dat+6400, 1, 397732653, 5, 0, 4145582178, 1736010088, 1761635954, 2784732542, 1549022972, 1281017093, 2563394819, 544266192, 925863814
	.long	830738841, 2280595837, dat+1408, 1, 1877571138, 5, 0, 2230052706, 2053465444, 7694458, 3344570198, 2758841727, 3551817140, 3432403594, 3158480105, 2704505248
	.long	2992686706, 1129957622, dat+1408, 1, 3067558666, 5, 0, 447961465, 1853060708, 1987117174, 3980239058, 2956268672, 1149067532, 3018830767, 1943963600, 1081376565
	.long	1049127480, 2725219432, dat+2816, 1, 1431506007, 5, 0, 2653627839, 7500648, 1970235501, 2574393348, 2837726155, 4211680951, 3269656196, 2933953384, 1208646154
	.long	4247836524, 1080378716, dat+320, 1, 4127654800, 5, 0, 57493272, 1886479210, 1778412917, 3153957896, 3000736217, 3490023405, 4203703853, 1468087353, 2874215226
	.long	682707703, 4003443950, dat+6848, 1, 3929886836, 5, 0, 2691885509, 1786341732, 6644080, 4000706250, 766411968, 3413038682, 1607355628, 416884118, 845152507
	.long	2921693968, 3321762601, dat+6144, 1, 1869403072, 5, 0, 3615756662, 1902277736, 1768712192, 2533441640, 2500097864, 2265709462, 2519169439, 4271590466, 4194411976
	.long	4204259510, 3627770810, dat+9920, 1, 1576564712, 5, 0, 1543591334, 1869380203, 2004052224, 4259126519, 98868861, 2276464815, 3570292064, 1990184679, 3300023193
	.long	3625760789, 3367099768, dat+3904, 1, 1210520211, 5, 0, 620182704, 1752262261, 1828744564, 729452896, 2990947459, 2994885675, 1481439128, 96133848, 1960594685
	.long	937575093, 419740333, dat+6016, 1, 2810722930, 5, 0, 3674464686, 6908522, 1819111016, 4025824683, 2721403623, 1290579187, 2144323265, 3378657076, 3711572586
	.long	974439663, 3787765902, dat+7872, 1, 1363353180, 5, 0, 3942389218, 1633907830, 1979742581, 3377890460, 353599838, 1766484392, 2058670814, 1544850224, 4290791252
	.long	4286150879, 1676947463, dat+704, 1, 2404737357, 5, 0, 2631297826, 2003198563, 1644196450, 2139950428, 1391268610, 2987014387, 2766234185, 2148043948, 3873634710
	.long	3174274870, 3094585967, dat+16320, 1, 4050782640, 5, 0, 4066070225, 8022626, 1987541612, 3352430074, 1450708116, 911906111, 3803375967, 3058302332, 3969221216
	.long	1564960887, 1659632769, dat+15808, 1, 850121721, 5, 0, 4175067140, 1920234360, 7106416, 984314419, 4129385927, 2249782871, 1465357139, 1416958653, 3455976841
	.long	1581377412, 1391940535, dat+12032, 1, 1849619111, 5, 0, 4090230747, 1902540907, 7106425, 3820329607, 754074938, 1656075962, 3816205210, 2553635326, 170456759
	.long	2233202470, 747241723, dat+12480, 1, 1477995933, 5, 0, 3885485381, 6845540, 1769502581, 1121208968, 4196357877, 1937116970, 468897575, 3950398067, 1962731068
	.long	1399268790, 113648998, dat+10048, 1, 442823846, 5, 0, 2967892687, 1852600437, 1869768192, 3681841779, 2476901039, 2516186550, 1957725241, 1980232403, 3451525469
	.long	1049737483, 2657216397, dat+13056, 1, 1932640326, 5, 0, 2826848218, 1634759794, 1970172160, 4176288555, 2118067400, 3619352514, 3793275286, 2731259716, 3084813588
	.long	993022598, 3520574225, dat+11008, 1, 2440829020, 5, 0, 4126450459, 1634890606, 6906225, 2504187348, 233683485, 3967312964, 3677873742, 1985507677, 4581818
	.long	3725015548, 1672805324, dat+7680, 1, 1116533145, 5, 0, 4081126168, 1936684388, 7890787, 2314046678, 2795980849, 2257996070, 2078452107, 2909368118, 3943401756
	.long	873336638, 1401982404, dat+128, 1, 213818165, 5, 0, 478558990, 1835628661, 6911846, 2796704041, 1279667186, 3103351531, 3433759695, 511104206, 452225661
	.long	4147343272, 1406465771, dat+5824, 1, 3790863735, 5, 0, 2048872664, 7501671, 2054647395, 166700981, 1140169769, 3079384962, 329811424, 2301548940, 3687170373
	.long	3265155847, 2079531590, dat+5504, 1, 1253796043, 5, 0, 2751451800, 1768449642, 1761637738, 2687218177, 2124232731, 11646341, 2374517131, 2330015795, 2309066015
	.long	3093772884, 887021737, dat+15296, 1, 192613551, 5, 0, 142140597, 2053661042, 1946183780, 1580433719, 2390739541, 950524541, 2824878384, 3391252446, 3727825634
	.long	521478790, 3114132831, dat+12352, 1, 3999148204, 5, 0, 3720298647, 1902338423, 1920100352, 3292632462, 322248980, 1565395454, 2887534189, 465021837, 578496844
	.long	2302935889, 804278086, dat+8320, 1, 2803377955, 5, 0, 3780330079, 1684896353, 6450293, 2325329253, 1242560571, 3319587559, 3711486473, 2842379810, 833623487
	.long	3868608978, 2182428120, dat+12352, 1, 4004372612, 5, 0, 2620866792, 1701733735, 1801650297, 1435312833, 766909054, 1769979292, 2649990911, 2596912623, 2311143301
	.long	2853013010, 391318244, dat+1792, 1, 3312986536, 5, 0, 1637867175, 1668639596, 1902968946, 2543513929, 2592482249, 3058780862, 4277891289, 1756044375, 695045945
	.long	2884948842, 2992466272, dat+3520, 1, 2382759457, 5, 0, 187617158, 1718512498, 7502434, 3584484760, 2160146554, 356843519, 599799389, 1554713343, 274340367
	.long	2994444051, 25593338, dat+1344, 1, 2643439921, 5, 0, 2186699204, 1802003815, 1853096040, 3669176943, 3719567058, 3435653336, 2272306525, 3527798911, 631893769
	.long	1310908744, 636655169, dat+13056, 1, 2660863770, 5, 0, 2697979756, 1836677753, 1987510387, 1541897929, 1828537281, 3647875853, 3557062012, 4192555222, 3034093550
	.long	1034656958, 3426801436, dat+16256, 1, 2199115747, 5, 0, 2994867712, 1919776105, 1902472704, 4177306096, 2820058554, 850239095, 2758559626, 2758720942, 3002281538
	.long	3334181179, 4022028053, dat+14272, 1, 246077936, 5, 0, 3027360539, 7759215, 1852203888, 3667885231, 894992379, 3941551910, 446048678, 2523510614, 885517173
	.long	3281335599, 1430039174, dat+2240, 1, 3069858197, 5, 0, 3422841218, 2003923565, 7368052, 1423172495, 2089730297, 1204579429, 3815475006, 3372717338, 3939799981
	.long	4250409487, 2523939297, dat+5120, 1, 3985690791, 5, 0, 3015039221, 1635154292, 1735877632, 1477515234, 2951751145, 2084879825, 746311654, 863979345, 1914192072
	.long	4224272250, 2299441091, dat+3712, 1, 3607748368, 5, 0, 1832179600, 2004316780, 2036793463, 2732660390, 2281920603, 2081812588, 3830957011, 2569422221, 3706792272
	.long	3676549689, 2453402142, dat+2752, 1, 3649773104, 5, 0, 366890797, 7632241, 1902998138, 2956384320, 2219960790, 2165588908, 3495205333, 3117107502, 4207356469
	.long	1321478406, 1115272202, dat+3712, 1, 2416870694, 5, 0, 3129809072, 2020960113, 1919549557, 2948180538, 3478508613, 4039909480, 2805840033, 1911033918, 3732068904
	.long	229315147, 2800398784, dat+2176, 1, 2916753763, 5, 0, 1681244152, 1819964773, 7561591, 1988639357, 1730981496, 1964452097, 3174746585, 338262215, 2233832771
	.long	1529567670, 3700460841, dat+1856, 1, 4201078276, 5, 0, 2525848302, 1919839333, 6385008, 3317954868, 3584703813, 2962228774, 2383764664, 3359892177, 1053601897
	.long	708322509, 2889248105, dat+3776, 1, 3294564402, 5, 0, 1804009595, 1903063926, 1954152565, 3210386594, 416986172, 1560125820, 3388112552, 405775462, 1976915189
buf	= ^x20000
