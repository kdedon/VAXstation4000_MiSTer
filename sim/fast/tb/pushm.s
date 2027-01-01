; PUSHR and POPR: every number of registers, SP at multiples of 4 and 8 and at odd
; places, across pages, the registers used and SP moved right behind and before
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x01234567, r8
	movl	#12, @#^x9000
	movl	#^x9f767c45, r0
	movl	#^x4164d839, r1
	movl	#^xbde5c099, r2
	movl	#^x5bc8fbbc, r3
	movl	#^xcb91ce37, r4
	movl	#^xb0c11fde, r5
	movl	#^xf1446bea, r6
	movl	#^xd76d4330, r7
	movl	#^xbd69fe29, r9
	movl	#^xa6eb8c9e, r11
	movl	#^xA000, ap
	movl	#^xA100, fp
loop:
	subl2	#2, sp
	movl	r8, r5
	pushr	#^xfff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^xfff
	addl2	#2, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r11, r8
	movl	r8, r3
	pushr	#^x45
	addl2	4(sp), r8
	popr	#^x45
	addl2	r2, r8
	subl2	#4, sp
	pushr	#^x8101
	popr	#^x12
	addl2	#4, sp
	addl2	r0, r8
	subl2	#4, sp
	movl	r8, r0
	pushr	#^x3f
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	popr	#^x3f
	addl2	#4, sp
	addl2	r1, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	pushl	r8
	pushr	#^xfff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x27f
	addl2	#16, sp
	addl2	#4, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	addl2	r6, r8
	addl2	r7, r8
	addl2	r11, r8
	pushr	#^x3f
	popr	#^x3f
	addl2	r0, r8
	addl2	r2, r8
	addl2	r5, r8
	subl2	#4, sp
	movl	r8, r6
	pushr	#^x2ed3
	movq	r2, -(sp)
	movq	(sp)+, r2
	pushal	r6a
	brb	r6b
r6b:	pushr	#^x3
	popr	#3
	rsb
r6a:	popr	#^x2ed3
	addl2	#4, sp
	addl2	r9, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	pushr	#^x3fff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3fff
	addl2	#4, sp
	addl2	r5, r8
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^xfc
	xorl2	r8, (sp)
	popr	#^xfc
	addl2	r5, r8
	subl2	#7, sp
	pushr	#^xfff
	addl2	4(sp), r8
	popr	#^xfff
	addl2	#7, sp
	addl2	r0, r8
	addl2	r2, r8
	addl2	r3, r8
	addl2	r11, r8
	movl	r8, r7
	pushr	#^x3fff
	popr	#^x3fff
	addl2	r3, r8
	addl2	r5, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	pushr	#^x403
	movl	(sp), r8
	popr	#^x21
	addl2	#4, sp
	addl2	#4, sp
	addl2	r1, r8
	addl2	r10, r8
	pushr	#^x200
	xorl2	r8, (sp)
	popr	#^x200
	addl2	r9, r8
	pushl	r8
	pushr	#^xfc
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^xfc
	addl2	#4, sp
	addl2	r2, r8
	pushl	r8
	pushr	#^xfff
	movl	(sp), r8
	popr	#^xfff
	addl2	#4, sp
	addl2	r2, r8
	addl2	r4, r8
	addl2	r7, r8
	addl2	r11, r8
	pushr	#^xfff
	xorl2	r8, (sp)
	popr	#^xfff
	addl2	r5, r8
	addl2	r7, r8
	addl2	r10, r8
	addl2	r11, r8
	subl2	#4, sp
	movl	r8, r7
	pushr	#^x3fff
	popr	#^x3fff
	addl2	#4, sp
	addl2	r0, r8
	addl2	r9, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x80
	incl	r7
	pushal	r17a
	brb	r17b
r17b:	pushr	#^x3
	popr	#3
	rsb
r17a:	popr	#^x80
	addl2	r7, r8
	pushl	r8
	cmpl	r8, r3
	blss	s18
	incl	r8
s18:
	pushr	#^x7e0
	movl	(sp), r8
	popr	#^xc63
	addl2	#4, sp
	addl2	r7, r8
	addl2	r10, r8
	subl2	#4, sp
	pushr	#^x2
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x2
	addl2	#4, sp
	subl2	#4, sp
	pushr	#^xaa40
	movl	(sp), r8
	popr	#^x2a40
	addl2	#4, sp
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#5, sp
	movl	r8, r3
	pushr	#^x281
	xorl2	r8, (sp)
	pushal	r21a
	brb	r21b
r21b:	pushr	#^x3
	popr	#3
	rsb
r21a:	popr	#^x281
	addl2	#5, sp
	addl2	r0, r8
	subl2	#2, sp
	pushr	#^x9501
	movl	(sp), r8
	popr	#^x1501
	addl2	#2, sp
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^xfff
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	popr	#^xeee
	addl2	#12, sp
	addl2	r1, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r9, r8
	subl2	#4, sp
	movl	r8, r2
	pushr	#^xbfff
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	popr	#^x2ff
	addl2	#20, sp
	addl2	#4, sp
	addl2	r1, r8
	addl2	r6, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#1, sp
	pushr	#^x1000
	popr	#^x1000
	addl2	#1, sp
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#2, sp
	movl	r8, r1
	pushr	#^x1d0c
	popr	#^x1d0c
	addl2	#2, sp
	addl2	r2, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x874
	xorl2	r8, (sp)
	popr	#^x874
	addl2	r2, r8
	addl2	r6, r8
	movl	r8, r7
	cmpl	r8, r7
	blss	s28
	incl	r8
s28:
	pushr	#^xbf55
	addl2	4(sp), r8
	popr	#^xcdd
	addl2	#8, sp
	addl2	r2, r8
	addl2	r4, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	pushr	#^x1f8
	popr	#^x1f8
	addl2	#4, sp
	addl2	r3, r8
	pushl	r8
	cmpl	r8, r1
	blss	s30
	incl	r8
s30:
	pushr	#^x237c
	popr	#^x237c
	addl2	#4, sp
	addl2	r4, r8
	addl2	r5, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	cmpl	r8, r4
	blss	s31
	incl	r8
s31:
	pushr	#^xcca
	addl2	4(sp), r8
	popr	#^xcca
	addl2	#4, sp
	subl2	#4, sp
	movl	r8, r4
	pushr	#^xfc0
	movl	(sp), r8
	popr	#^xfc0
	addl2	#4, sp
	addl2	r9, r8
	addl2	r10, r8
	addl2	r11, r8
	subl2	#4, sp
	movl	r8, r5
	cmpl	r8, r2
	blss	s33
	incl	r8
s33:
	pushr	#^x1306
	movl	(sp), r8
	popr	#^x1306
	addl2	#4, sp
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	movl	r8, r6
	cmpl	r8, r0
	blss	s34
	incl	r8
s34:
	pushr	#^x30f0
	addl2	4(sp), r8
	popr	#^x30f0
	addl2	#4, sp
	addl2	r6, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x1ad8
	addl2	4(sp), r8
	popr	#^x1ad8
	addl2	r4, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	movl	r8, r3
	pushr	#^x803f
	addl2	4(sp), r8
	popr	#^x3f
	addl2	#4, sp
	addl2	r1, r8
	pushl	r8
	movl	r8, r2
	pushr	#^x8fff
	popr	#^xfff
	addl2	#4, sp
	addl2	r0, r8
	addl2	r1, r8
	addl2	r4, r8
	subl2	#4, sp
	movl	r8, r0
	cmpl	r8, r5
	blss	s38
	incl	r8
s38:
	pushr	#^x3fff
	popr	#^x3fff
	addl2	#4, sp
	addl2	r1, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	movl	r8, r6
	pushr	#^x9f80
	incl	r7
	incl	r8
	incl	r9
	incl	r10
	popr	#^x1f80
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	movl	r8, r4
	pushr	#^x3fff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3fff
	addl2	#4, sp
	addl2	r1, r8
	addl2	r3, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x3f
	movl	(sp), r8
	popr	#^x3f
	addl2	r0, r8
	addl2	r4, r8
	addl2	r5, r8
	pushr	#^x325a
	incl	r1
	incl	r3
	incl	r4
	incl	r6
	popr	#^xe8b
	addl2	r1, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	cmpl	r8, r1
	blss	s43
	incl	r8
s43:
	pushr	#^x3fff
	addl2	4(sp), r8
	popr	#^x3fff
	addl2	#4, sp
	addl2	r0, r8
	addl2	r4, r8
	addl2	r7, r8
	addl2	r9, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	pushr	#^x3fff
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	pushal	r44a
	brb	r44b
r44b:	pushr	#^x3
	popr	#3
	rsb
r44a:	popr	#^x3fff
	addl2	#4, sp
	addl2	r1, r8
	addl2	r2, r8
	addl2	r3, r8
	addl2	r7, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	movl	r8, r4
	pushr	#^x3f
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	pushal	r45a
	brb	r45b
r45b:	pushr	#^x3
	popr	#3
	rsb
r45a:	popr	#^x3f
	addl2	#4, sp
	addl2	r1, r8
	addl2	r3, r8
	addl2	r4, r8
	movl	r8, r7
	pushr	#^xfff
	movl	(sp), r8
	popr	#^xfff
	addl2	r0, r8
	addl2	r4, r8
	addl2	r5, r8
	addl2	r10, r8
	addl2	r11, r8
	pushl	r8
	pushr	#^x2
	incl	r1
	popr	#^x2
	addl2	#4, sp
	pushl	r8
	movl	r8, r5
	pushr	#^xfff
	xorl2	r8, (sp)
	popr	#^xfff
	addl2	#4, sp
	addl2	r0, r8
	addl2	r1, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r10, r8
	movl	r8, r5
	pushr	#^x9502
	addl2	4(sp), r8
	pushal	r49a
	brb	r49b
r49b:	pushr	#^x3
	popr	#3
	rsb
r49a:	popr	#^x1502
	addl2	r1, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	pushr	#^x1542
	movl	(sp), r8
	popr	#^x2b0
	addl2	#4, sp
	addl2	#4, sp
	addl2	ap, r8
	xorl2	fp, r8
	movl	r8, r0
	cmpl	r8, r3
	blss	s51
	incl	r8
s51:
	pushr	#^x3fff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x8fb
	addl2	#24, sp
	addl2	r2, r8
	addl2	r9, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	pushr	#^x1f8
	incl	r3
	incl	r4
	incl	r5
	incl	r6
	popr	#^x1f8
	addl2	#4, sp
	addl2	r3, r8
	addl2	r6, r8
	subl2	#4, sp
	movl	r8, r2
	pushr	#^x520
	movl	(sp), r8
	popr	#^x444
	addl2	#4, sp
	subl2	#4, sp
	pushr	#^x80fc
	movl	(sp), r8
	popr	#^x6c3
	addl2	#4, sp
	subl2	#1, sp
	pushr	#^x2d2b
	movl	(sp), r8
	pushal	r55a
	brb	r55b
r55b:	pushr	#^x3
	popr	#3
	rsb
r55a:	popr	#^x2d2b
	addl2	#1, sp
	addl2	r1, r8
	addl2	r5, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x3f
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3f
	addl2	r0, r8
	addl2	r1, r8
	addl2	r2, r8
	pushl	r8
	cmpl	r8, r6
	blss	s57
	incl	r8
s57:
	pushr	#^x3fff
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	popr	#^x3fff
	addl2	#4, sp
	addl2	r1, r8
	addl2	r2, r8
	addl2	r3, r8
	addl2	r5, r8
	addl2	r6, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#1, sp
	cmpl	r8, r4
	blss	s58
	incl	r8
s58:
	pushr	#^xfff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^xfff
	addl2	#1, sp
	addl2	r2, r8
	addl2	r3, r8
	addl2	r5, r8
	addl2	r9, r8
	addl2	r10, r8
	addl2	r11, r8
	movl	r8, r1
	pushr	#^x2
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x2
	pushr	#^x1
	movl	(sp), r8
	popr	#^x1
	addl2	r0, r8
	subl2	#1, sp
	pushr	#^x3132
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3132
	addl2	#1, sp
	addl2	r4, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#3, sp
	movl	r8, r0
	pushr	#^x884
	xorl2	r8, (sp)
	popr	#^x884
	addl2	#3, sp
	pushl	r8
	cmpl	r8, r3
	blss	s63
	incl	r8
s63:
	pushr	#^x3f
	popr	#^xc8e
	addl2	#4, sp
	addl2	r3, r8
	addl2	r5, r8
	pushl	r8
	movl	r8, r0
	pushr	#^x3fff
	pushal	r64a
	brb	r64b
r64b:	pushr	#^x3
	popr	#3
	rsb
r64a:	popr	#^x3fff
	addl2	#4, sp
	addl2	r4, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r9, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^xc75
	incl	r0
	incl	r2
	incl	r4
	incl	r5
	pushal	r65a
	brb	r65b
r65b:	pushr	#^x3
	popr	#3
	rsb
r65a:	popr	#^xc75
	addl2	r6, r8
	pushl	r8
	cmpl	r8, r0
	blss	s66
	incl	r8
s66:
	pushr	#^x3f
	movl	(sp), r8
	popr	#^x44e
	addl2	#4, sp
	addl2	#4, sp
	addl2	r0, r8
	addl2	r2, r8
	addl2	r3, r8
	addl2	r4, r8
	subl2	#4, sp
	movl	r8, r7
	pushr	#^x3f
	xorl2	r8, (sp)
	popr	#^x3f
	addl2	#4, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	subl2	#4, sp
	pushr	#^x3f
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	pushal	r68a
	brb	r68b
r68b:	pushr	#^x3
	popr	#3
	rsb
r68a:	popr	#^x3f
	addl2	#4, sp
	addl2	r4, r8
	subl2	#4, sp
	movl	r8, r3
	pushr	#^x8022
	movl	(sp), r8
	popr	#^x22
	addl2	#4, sp
	addl2	r5, r8
	movl	r8, r7
	cmpl	r8, r0
	blss	s70
	incl	r8
s70:
	pushr	#^x3fff
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^xcfa
	addl2	#24, sp
	addl2	r3, r8
	addl2	r6, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	pushr	#^x226
	xorl2	r8, (sp)
	popr	#^xa6
	addl2	#4, sp
	addl2	r1, r8
	addl2	r2, r8
	subl2	#4, sp
	pushr	#^x200
	movl	(sp), r8
	popr	#^x200
	addl2	#4, sp
	addl2	r9, r8
	pushr	#^x803f
	popr	#^x3f
	addl2	r0, r8
	addl2	r1, r8
	addl2	r3, r8
	pushl	r8
	movl	r8, r4
	cmpl	r8, r4
	blss	s74
	incl	r8
s74:
	pushr	#^x3b52
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3b52
	addl2	#4, sp
	addl2	r4, r8
	addl2	r6, r8
	addl2	r9, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#3, sp
	movl	r8, r5
	pushr	#^x1009
	movl	(sp), r8
	popr	#^x1009
	addl2	#3, sp
	addl2	r0, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	pushr	#^x3f
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3f
	addl2	#4, sp
	pushl	r8
	pushr	#^x2
	movl	(sp), r8
	popr	#^x2
	addl2	#4, sp
	pushl	r8
	movl	r8, r3
	cmpl	r8, r7
	blss	s78
	incl	r8
s78:
	pushr	#^x2a6
	popr	#^x2a6
	addl2	#4, sp
	subl2	#4, sp
	pushr	#^x20
	xorl2	r8, (sp)
	pushal	r79a
	brb	r79b
r79b:	pushr	#^x3
	popr	#3
	rsb
r79a:	popr	#^x20
	addl2	#4, sp
	subl2	#2, sp
	pushr	#^x1091
	incl	r0
	incl	r4
	incl	r7
	popr	#^x1091
	addl2	#2, sp
	addl2	r4, r8
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	movl	r8, r3
	pushr	#^x3f
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	pushal	r81a
	brb	r81b
r81b:	pushr	#^x3
	popr	#3
	rsb
r81a:	popr	#^x3f
	addl2	#4, sp
	addl2	r1, r8
	addl2	r2, r8
	addl2	r4, r8
	addl2	r5, r8
	movl	r8, r3
	cmpl	r8, r3
	blss	s82
	incl	r8
s82:
	pushr	#^x221
	xorl2	r8, (sp)
	popr	#^xa8
	addl2	r0, r8
	subl2	#1, sp
	pushr	#^x2c62
	xorl2	r8, (sp)
	popr	#^x85e
	addl2	#1, sp
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	movl	r8, r0
	pushr	#^xae89
	addl2	4(sp), r8
	popr	#^x2e89
	addl2	#4, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	movl	r8, r4
	pushr	#^x3f
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3f
	addl2	#4, sp
	addl2	r0, r8
	addl2	r1, r8
	addl2	r2, r8
	addl2	r3, r8
	addl2	r4, r8
	movl	r8, r7
	pushr	#^x7
	xorl2	r8, (sp)
	popr	#^x206
	pushr	#^x1f80
	popr	#^x6f0
	addl2	r7, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	movl	r8, r2
	pushr	#^x3f
	xorl2	r8, (sp)
	popr	#^x3f
	addl2	#4, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	subl2	#4, sp
	movl	r8, r7
	pushr	#^xb947
	incl	r0
	incl	r1
	incl	r2
	incl	r6
	popr	#^x47d
	addl2	#4, sp
	addl2	#4, sp
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x8
	popr	#^x80
	subl2	#3, sp
	cmpl	r8, r7
	blss	s91
	incl	r8
s91:
	pushr	#^x842
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x405
	addl2	#3, sp
	addl2	r1, r8
	pushr	#^xfff
	movl	(sp), r8
	popr	#^xced
	addl2	#16, sp
	addl2	r2, r8
	addl2	r4, r8
	addl2	r6, r8
	addl2	r9, r8
	subl2	#4, sp
	pushr	#^x80
	popr	#^x80
	addl2	#4, sp
	subl2	#1, sp
	movl	r8, r4
	cmpl	r8, r1
	blss	s94
	incl	r8
s94:
	pushr	#^x1000
	xorl2	r8, (sp)
	popr	#^x1
	addl2	#1, sp
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	cmpl	r8, r4
	blss	s95
	incl	r8
s95:
	pushr	#^x628
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x823
	addl2	#4, sp
	addl2	r3, r8
	subl2	#4, sp
	pushr	#^x100
	incl	r8
	popr	#^x100
	addl2	#4, sp
	subl2	#4, sp
	pushr	#^x2150
	popr	#^xa8
	addl2	#4, sp
	addl2	#4, sp
	addl2	r4, r8
	addl2	r6, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	pushr	#^x3fff
	addl2	4(sp), r8
	pushal	r98a
	brb	r98b
r98b:	pushr	#^x3
	popr	#3
	rsb
r98a:	popr	#^x3fff
	addl2	#4, sp
	addl2	r1, r8
	addl2	r2, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^xa23
	addl2	4(sp), r8
	popr	#^xa23
	addl2	r11, r8
	subl2	#4, sp
	pushr	#^x3ca8
	movq	r2, -(sp)
	movq	(sp)+, r2
	pushal	r100a
	brb	r100b
r100b:	pushr	#^x3
	popr	#3
	rsb
r100a:	popr	#^x3ca8
	addl2	#4, sp
	addl2	r5, r8
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x800
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x800
	pushr	#^x4
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x80
	pushr	#^x1b60
	addl2	4(sp), r8
	popr	#^x1b60
	addl2	r6, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x1
	xorl2	r8, (sp)
	popr	#^x1
	addl2	r0, r8
	subl2	#4, sp
	pushr	#^x3f
	movq	r2, -(sp)
	movq	(sp)+, r2
	popr	#^x3f
	addl2	#4, sp
	addl2	r2, r8
	subl2	#1, sp
	pushr	#^xfff
	movl	(sp), r8
	popr	#^xefc
	addl2	#12, sp
	addl2	#1, sp
	addl2	r0, r8
	addl2	r3, r8
	addl2	r4, r8
	addl2	r5, r8
	pushr	#^x10c6
	xorl2	r8, (sp)
	pushal	r107a
	brb	r107b
r107b:	pushr	#^x3
	popr	#3
	rsb
r107a:	popr	#^x10c6
	addl2	r7, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#5, sp
	movl	r8, r1
	pushr	#^xfff
	movl	(sp), r8
	popr	#^xfff
	addl2	#5, sp
	addl2	r0, r8
	addl2	r4, r8
	addl2	r5, r8
	addl2	r7, r8
	addl2	r11, r8
	subl2	#5, sp
	pushr	#^x1f8
	xorl2	r8, (sp)
	popr	#^x1f8
	addl2	#5, sp
	addl2	r3, r8
	addl2	r5, r8
	pushr	#^xbfff
	addl2	4(sp), r8
	pushal	r110a
	brb	r110b
r110b:	pushr	#^x3
	popr	#3
	rsb
r110a:	popr	#^x3fff
	addl2	r4, r8
	addl2	r10, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#6, sp
	pushr	#^x2254
	popr	#^x2254
	addl2	#6, sp
	addl2	r2, r8
	addl2	r4, r8
	addl2	r6, r8
	addl2	r9, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushr	#^x1
	xorl2	r8, (sp)
	popr	#^x1
	subl2	#4, sp
	pushr	#^x3fff
	addl2	4(sp), r8
	pushal	r113a
	brb	r113b
r113b:	pushr	#^x3
	popr	#3
	rsb
r113a:	popr	#^x3fff
	addl2	#4, sp
	addl2	r0, r8
	addl2	r1, r8
	addl2	r3, r8
	addl2	r5, r8
	addl2	ap, r8
	xorl2	fp, r8
	subl2	#4, sp
	cmpl	r8, r0
	blss	s114
	incl	r8
s114:
	pushr	#^xd0
	movl	(sp), r8
	pushal	r114a
	brb	r114b
r114b:	pushr	#^x3
	popr	#3
	rsb
r114a:	popr	#^xd0
	addl2	#4, sp
	subl2	#1, sp
	cmpl	r8, r1
	blss	s115
	incl	r8
s115:
	pushr	#^xfff
	incl	r0
	incl	r1
	incl	r2
	incl	r3
	popr	#^xfff
	addl2	#1, sp
	addl2	r0, r8
	addl2	r4, r8
	addl2	r5, r8
	addl2	r9, r8
	movl	r8, r6
	pushr	#^x2801
	incl	r0
	incl	r11
	pushal	r116a
	brb	r116b
r116b:	pushr	#^x3
	popr	#3
	rsb
r116a:	popr	#^x2801
	addl2	r0, r8
	addl2	r11, r8
	addl2	ap, r8
	xorl2	fp, r8
	pushl	r8
	cmpl	r8, r6
	blss	s117
	incl	r8
s117:
	pushr	#^x10
	incl	r4
	popr	#^x10
	addl2	#4, sp
	addl2	r4, r8
	pushr	#^x100
	movl	(sp), r8
	popr	#^x100
	pushl	r8
	pushr	#^x1057
	incl	r0
	incl	r1
	incl	r2
	incl	r4
	popr	#^x49c
	addl2	#4, sp
	addl2	#4, sp
	addl2	r0, r8
	addl2	r6, r8
	addl2	ap, r8
	xorl2	fp, r8
	movl	r8, @#^x9008
	calls	#0, sub
	bbc	#3, r8, x1
	movl	#^x100204, sp
	brb	x2
x1:	movl	#^x100000, sp
x2:	movl	#^xA000, ap
	movl	#^xA100, fp
	decl	@#^x9000
	bleq	fin
	brw	loop
fin:	halt
sub:	.word	^xffc
	pushr	#^xfff
	incl	r8
	popr	#^xfff
	popr	#0
	pushr	#0
	pushr	#^x4001
	popr	#^x4002
	movl	#^x3f, r0
	pushr	r0
	popr	r0
	ret
