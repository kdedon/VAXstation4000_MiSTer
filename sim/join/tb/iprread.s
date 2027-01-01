; iprread - processor registers read with MFPR: ICR right behind the MTPR that
; changes it, while it counts and while its interrupts come; the stack
; pointers, in use or not, also stepped by the same instruction
;@ noref board=skip cpu=nvax clocks=2000000
;@ expect=R9:0,R10:600D
KSP	= 0
SSP	= 2
ISP	= 4
SCBB	= ^x11
IPL	= ^x12
ICCS	= ^x18
NICR	= ^x19
ICR	= ^x1A
MAPEN	= ^x38
BUF	= ^x9000

	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r0
	movab	bad, r1
fill:	movl	r1, (r0)+
	cmpl	r0, #^x200
	blss	fill
	movab	timer+1, @#^xC0			; on the interrupt stack
	mtpr	#0, #SCBB
	clrl	r9

; stopped: transfer and single step are seen by the next instruction
	movl	#40, r8
s1:	mull3	#-997, r8, r2
	mtpr	r2, #NICR
	mtpr	#^x10, #ICCS			; transfer
	mfpr	#ICR, r3
	cmpl	r3, r2
	bneq	e1
	mtpr	#^x20, #ICCS			; single step
	mfpr	#ICR, r4
	incl	r3
	cmpl	r4, r3
	bneq	e1
	mfpr	#ICR, @#BUF
	mtpr	#^x20, #ICCS
	mfpr	#ICR, @#BUF+4
	subl3	@#BUF, @#BUF+4, r5
	cmpl	r5, #1
	bneq	e1
	sobgtr	r8, s1
	brb	run
e1:	movl	#1, r9
	halt

; running: the first read is within 10 us of the new value, then never backwards
run:	movl	#40, r8
r1a:	mtpr	#-20000, #NICR
	mtpr	#^x11, #ICCS
	mfpr	#ICR, r3
	addl3	#20000, r3, r4
	cmpl	r4, #10
	bgtru	e2
	movl	#30, r7
r2a:	mfpr	#ICR, r5
	subl3	r3, r5, r4
	cmpl	r4, #10
	bgtru	e2
	movl	r5, r3
	sobgtr	r7, r2a
	mtpr	#-500, #NICR
	mtpr	#^x11, #ICCS
	mfpr	#ICR, r3
	addl3	#500, r3, r4
	cmpl	r4, #10
	bgtru	e2
	mtpr	#0, #ICCS
	mfpr	#ICR, r3
	mfpr	#ICR, r4
	cmpl	r3, r4
	bneq	e2
	sobgtr	r8, r1a
	brb	stk
e2:	movl	#2, r9
	halt

; on the interrupt stack
stk:	mtpr	#^x7000, #KSP
	mfpr	#KSP, r0
	cmpl	r0, #^x7000
	bneq	e3
	movl	sp, r6
	mfpr	#ISP, r1
	cmpl	r1, r6
	bneq	e3
	pushl	#5
	mfpr	#ISP, r1
	subl3	r1, r6, r2
	cmpl	r2, #4
	bneq	e3
	tstl	(sp)+
	mfpr	#ISP, -(sp)			; as it is after the step
	movl	(sp)+, r2
	subl3	r2, r6, r3
	cmpl	r3, #4
	bneq	e3
	mfpr	#ISP, -4(sp)
	cmpl	-4(sp), r6
	bneq	e3
	mfpr	#KSP, -(sp)
	cmpl	(sp)+, #^x7000
	bneq	e3
	mtpr	#^x12345678, #SSP
	mfpr	#SSP, -(sp)
	cmpl	(sp)+, #^x12345678
	bneq	e3
	mfpr	#MAPEN, r2
	bneq	e3
	pushl	#^x001F0000			; now on the kernel stack
	pushab	kst
	rei
e3:	movl	#3, r9
	halt
kst:	mfpr	#KSP, r0
	cmpl	r0, sp
	bneq	e4
	cmpl	r0, #^x7000
	bneq	e4
	mfpr	#ISP, r1
	cmpl	r1, r6
	bneq	e4
	pushl	r1
	mfpr	#KSP, r0
	cmpl	r0, #^x6FFC
	bneq	e4
	mfpr	#KSP, (sp)+			; the same, after the step
	mfpr	#ISP, r1
	cmpl	-4(sp), #^x7000
	bneq	e4
	mtpr	#^xD000, #ISP
	mfpr	#ISP, r1
	cmpl	r1, #^xD000
	bneq	e4
	mtpr	#^x6000, #KSP
	mfpr	#KSP, r1
	cmpl	r1, sp
	bneq	e4
	cmpl	r1, #^x6000
	bneq	e4
	brb	int
e4:	movl	#4, r9
	halt

; the timer's interrupt every 20 us between, or during, reads
int:	clrl	r6
	clrl	r7
	movl	#BUF, r1
	mtpr	#-20, #NICR
	mtpr	#^x51, #ICCS
	mtpr	#0, #IPL
i1:	mfpr	#ICR, (r1)+
	mfpr	#ICR, r3
	mfpr	#ICR, -(sp)
	cmpl	-4(r1), #-20
	blssu	e5
	cmpl	r3, #-20
	blssu	e5
	cmpl	(sp)+, #-20
	blssu	e5
	mfpr	#KSP, r4
	cmpl	r4, #^x6000
	bneq	e5
	mfpr	#IPL, r4
	bneq	e5
	incl	r7
	moval	@#BUF[r7], r4
	cmpl	r1, r4
	bneq	e5
	cmpl	r7, #64
	blss	i2
	clrl	r7
	movl	#BUF, r1
i2:	cmpl	r6, #300
	blss	i1
	mtpr	#0, #ICCS
	movl	#^x600D, r10
	halt
e5:	mtpr	#31, #IPL
	movl	#5, r9
	halt

	.align	4
timer:	pushl	r0
	mfpr	#ICR, r0
	cmpl	r0, #-20
	blssu	e5
	mfpr	#ISP, r0
	cmpl	r0, sp
	bneq	e5
	cmpl	r0, #^xCFF4
	bneq	e5
	mfpr	#KSP, r0
	bicl2	#4, r0
	cmpl	r0, #^x6000
	beql	t1
	cmpl	r0, #^x5FF8
	bneq	e5
t1:	mfpr	#IPL, r0
	cmpl	r0, #^x16
	bneq	e5
	incl	r6
	mtpr	#^xC1, #ICCS
	movl	(sp)+, r0
	rei
	.align	4
bad:	movl	#9, r9
	halt
