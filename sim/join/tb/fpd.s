; fpd - device interrupts while MOVC3 of 250 bytes runs, mapping off, its
; operands in registers it uses: resumed (PSL<FPD>), it must go on, not begin
; again. R8 counts wrong results, R9 interrupts, R10 those with FPD set.
;@ noref board=skip tbirq=3000:5:200:71:1 clocks=4000000
;@ expect=R8:0,R11:0 ignore=R9,R10
SCBB	= ^x11
IPL	= ^x12
	.org	^x1000
start:	movl	#^xE000, sp
	mtpr	#0, #SCBB
	movab	dev_h, @#^x200
	clrq	r8
	clrl	r10
	movl	#600, r11
	mtpr	#1, #IPL		; (above 0 for REI on this stack)
loop:	movl	#^x10000, r1
	movl	#^x12000, r3
	movl	r11, (r1)
	movl	r11, 246(r1)
	movc3	#250, (r1), (r3)
	cmpl	r1, #^x100FA
	bneq	bad
	cmpl	r3, #^x120FA
	bneq	bad
	cmpl	@#^x12000, r11
	bneq	bad
	cmpl	@#^x120F6, r11
	beql	next
bad:	incl	r8
next:	sobgtr	r11, loop
	mtpr	#31, #IPL
	halt
	.align	4
dev_h:	incl	r9
	bbc	#27, 4(sp), dev1
	incl	r10
dev1:	rei
