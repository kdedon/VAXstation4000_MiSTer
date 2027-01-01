; page tables that map 4 MB of P0 onto itself, then the program at 1000 twice
; with mapping on
S0	= ^x80000000
	.org	^x300000
	mtpr	#0, #17
	movl	#^x310000, r0
	movl	#^xA4000000, r1
fill:	movl	r1, (r0)+
	incl	r1
	cmpl	r0, #^x318000
	blss	fill
	mtpr	#^x310000, #12
	mtpr	#^x2000, #13
	mtpr	#S0+^x310000, #8
	mtpr	#^x2000, #9
	mtpr	#^x200000, #11
	mtpr	#1, #56
	jmp	@#^x1000
	.org	^x300100
	movl	#2, cnt
	jmp	@#^x1000
	.org	^x300200
again:	decl	cnt
	beql	fin
	jmp	@#^x1000
fin:	halt
cnt:	.long	2
