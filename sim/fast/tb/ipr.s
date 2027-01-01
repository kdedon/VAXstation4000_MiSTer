; ipr.s - MFPR and MTPR: each right behind the other, with values from
; registers, memory and results just made, behind branches guessed wrong
SSP	= 2
IPL	= 18
DAT	= ^x9000

	.org	^x1000
start:	movl	#^x100000, sp
	movl	#DAT, r6
	movl	#^x12345678, r1
	mtpr	r1, #SSP
	movl	#40, r10
loop:	mfpr	#SSP, r0
	addl2	r0, r9
	mfpr	#SSP, (r6)
	addl2	(r6), r9
	mfpr	#IPL, r2
	mtpr	#31, #IPL
	mfpr	#IPL, r3
	mtpr	r2, #IPL
	mfpr	#IPL, r4
	addl3	r3, r4, r5
	addl2	r5, r9
	bicl3	#^xFFFFFFE0, r10, r7
	mtpr	r7, #IPL
	mfpr	#IPL, 4(r6)
	mtpr	4(r6), #IPL
	mfpr	#IPL, -(sp)
	mtpr	(sp)+, #IPL
	addl3	#1, #2, r8
	mtpr	r8, #IPL
	mfpr	#IPL, r8
	beql	l1
	bneq	l2
l1:	mtpr	#7, #IPL
l2:	mfpr	#IPL, r5
	addl2	r5, r9
	mfpr	#SSP, r5
	movl	(r6), r5
	blbc	r10, l3
	mtpr	#9, #IPL
	brb	l4
l3:	mtpr	#0, #IPL
	mfpr	#SSP, r8
	movl	r8, 8(r6)
l4:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-9, r9, r11
	blbc	r11, m0
	mtpr	#0, #IPL
m0:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-10, r9, r11
	blbs	r11, m1
	mtpr	#1, #IPL
m1:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-11, r9, r11
	blbc	r11, m2
	tstl	r0
	mtpr	#2, #IPL
m2:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-12, r9, r11
	blbs	r11, m3
	tstl	r0
	mtpr	#3, #IPL
m3:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-13, r9, r11
	blbc	r11, m4
	tstl	r0
	tstl	r0
	mtpr	#4, #IPL
m4:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-14, r9, r11
	blbs	r11, m5
	tstl	r0
	tstl	r0
	mtpr	#5, #IPL
m5:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-15, r9, r11
	blbc	r11, m6
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#6, #IPL
m6:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-16, r9, r11
	blbs	r11, m7
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#7, #IPL
m7:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-17, r9, r11
	blbc	r11, m8
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#0, #IPL
m8:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-18, r9, r11
	blbs	r11, m9
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#1, #IPL
m9:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-19, r9, r11
	blbc	r11, m10
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#2, #IPL
m10:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-20, r9, r11
	blbs	r11, m11
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#3, #IPL
m11:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-21, r9, r11
	blbc	r11, m12
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#4, #IPL
m12:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-22, r9, r11
	blbs	r11, m13
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#5, #IPL
m13:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-23, r9, r11
	blbc	r11, m14
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#6, #IPL
m14:	mfpr	#IPL, r5
	addl2	r5, r9
	mull2	#69069, r9
	incl	r9
	ashl	#-24, r9, r11
	blbs	r11, m15
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	tstl	r0
	mtpr	#7, #IPL
m15:	mfpr	#IPL, r5
	addl2	r5, r9
	addl2	#77, r1
	mtpr	r1, #SSP
	sobgtr	r10, loop1
	halt
loop1:	brw	loop
