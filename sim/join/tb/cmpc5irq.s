; cmpc5irq - device interrupts at any moment while CMPC5 runs over up to 4,096 bytes:
; equal strings of one length, the first or the second shorter with fill or something
; else behind it, a byte that differs near the end. The operands step registers. Around
; them registers are saved and bits changed; the handler does the same. R8 is a sum over
; registers and codes, the same with any interrupts, with or without the pipeline.
; R9 counts interrupts, R10 those that found PSL<FPD>.
;@ noref board=skip tbirq=20000:5:200:1201:1 clocks=20000000
;@ expect=R7:0,R8:57E13E19 ignore=R9,R10
SCBB	= ^x11
IPL	= ^x12
A	= ^x20000
B	= ^x30000
	.org	^x1000
start:	movl	#^xE000, sp
	mtpr	#0, #SCBB
	movab	dev_h, @#^x200
	clrq	r8
	clrl	r10
	movc5	#0, (sp), #^x20, #8192, @#A
	movc5	#0, (sp), #^x20, #8192, @#B
	movl	#^x1234567, r6
	movl	#6, r7
	mtpr	#1, #IPL
loop:	mull2	#69069, r6
	incl	r6
	extzv	#4, #3, r6, r4
	extzv	#9, #3, r6, r5
	movab	A[r4], r4
	movab	B[r5], r5
	extzv	#13, #12, r6, r11
	incl	r11			; 1 to 4096
	pushr	#^x870
	cmpc5	r11, (r4)+, #^x20, r11, (r5)+
	bsbb	sum
	movq	(sp), r4
	cmpc5	r11, (r4)+, #^x20, #4096, (r5)+
	bsbb	sum
	movq	(sp), r4
	cmpc5	#4096, (r4)+, #^x20, r11, (r5)+
	bsbb	sum
	movq	(sp), r4
	cmpc5	#4096, (r4)+, #^x21, r11, (r5)+
	bsbb	sum
	popr	#^x870
	pushl	r11
	addl2	r4, r11
	movb	#^x91, -(r11)		; differs at the end
	movl	(sp)+, r1
	pushr	#^x810
	cmpc5	#4096, (r4), #^x20, r1, (r5)
	bsbb	sum
	popr	#^x810
	movb	#^x20, (r11)
	bbcs	r7, bits, n1
n1:	bbss	r7, bits, n2
n2:	decl	r7
	beql	stop
	brw	loop
stop:	mtpr	#31, #IPL
	halt
sum:	movpsl	-(sp)
	bicl2	#^xFFFFFFF0, (sp)
	addl2	(sp)+, r8
	rotl	#3, r8, r8
	addl2	r0, r8
	rotl	#3, r8, r8
	addl2	r1, r8
	rotl	#3, r8, r8
	addl2	r2, r8
	rotl	#3, r8, r8
	addl2	r3, r8
	rsb
	.align	4
bits:	.long	0, 0
hbits:	.long	0, 0
	.align	4
dev_h:	pushr	#^x3F
	incl	r9
	bbc	#27, 28(sp), d1
	incl	r10
d1:	extzv	#0, #5, r9, r0
	cmpc5	r0, @#A, #^x20, #30, @#B
	extzv	#0, #5, r9, r0
	bbcs	r0, hbits, d2
	bbsc	r0, hbits, d2
d2:	popr	#^x3F
	rei
