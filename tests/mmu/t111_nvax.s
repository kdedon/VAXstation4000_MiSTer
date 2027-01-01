; t111_nvax - what the NVAX has of its own: the machine check frame on a read of
; memory that is not there, registers that are write only, read only or do
; not exist, SAVPC and SAVPSL, and the interval timer on the board: overflow
; with and without ICCS<7> cleared, the interrupt at IPL 16, none without RUN.
;@ noref cpu=nvax
;@ expect=R7:1,R6:3,R5:5,R9:0
;@ rtl=18000:18,18004:80060000,18008:0,1800C:0,18010:02000000,18014:0,18018:00D00080,1801C:0
;@ rtl=18020:12345678,18024:04000600
;@ rtl=18028:FFFFFFEC,1802C:800000C1,18030:0,18034:40,18038:600D
LOG	= ^x18000
SCBB	= ^x11
IPL	= ^x12
ICCS	= ^x18
NICR	= ^x19
MCESR	= ^x26

	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r0
	movab	unexp, r1
scb:	movl	r1, (r0)+
	cmpl	r0, #^x200
	blss	scb
	movab	mchk+1, @#^x04
	movab	resop, @#^x18
	movab	timer, @#^xC0
	mtpr	#0, #SCBB
	movl	#LOG, r11
	clrl	r5
	clrl	r6
	clrl	r7
	clrl	r9

	movab	n1, r8
rd:	movl	@#^x02000000, r0
	movl	#^xBAD, r9
n1:	mtpr	#^x12345678, #^x2A		; SAVPC
	mfpr	#^x2A, (r11)+
	mtpr	#^x04000600, #^x2B		; SAVPSL
	mfpr	#^x2B, (r11)+

	movab	f1, r8
	mfpr	#^x14, r0			; SIRR: write only
	movl	#^xBAD, r9
f1:	movab	f2, r8
	mfpr	#MCESR, r0			; write only
	movl	#^xBAD, r9
f2:	movab	f3, r8
	mfpr	#^x39, r0			; TBIA: write only
	movl	#^xBAD, r9
f3:	movab	f4, r8
	mtpr	#0, #^x3E			; SID: read only
	movl	#^xBAD, r9
f4:	movab	f5, r8
	mtpr	#0, #^x100			; no such register
	movl	#^xBAD, r9

f5:	mtpr	#-20, #NICR			; every 20 us
	mfpr	#NICR, (r11)+
	mtpr	#^x51, #ICCS			; run, transfer, interrupt enable
	movl	#5000, r1
w1:	sobgtr	r1, w1
	mfpr	#ICCS, (r11)+			; overflow twice: the error too
	tstl	r6				; none taken at IPL 1F
	beql	t1
	movl	#^xBAD, r9
t1:	mtpr	#^x15, #IPL
w2:	cmpl	r6, #3
	blss	w2
	movl	#5000, r1			; stopped: no more
w3:	sobgtr	r1, w3
	mfpr	#ICCS, (r11)+
	mtpr	#^x40, #ICCS			; enable without run
	movl	#5000, r1
w4:	sobgtr	r1, w4
	mfpr	#ICCS, (r11)+
	movl	#^x600D, (r11)+
	halt

	.align	4
mchk:	incl	r7
	movl	(sp)+, (r11)+			; byte count
	movl	(sp)+, (r11)+			; ISTATE1: ASTLVL, code
	movl	(sp)+, (r11)+			; INT.SYS
	subl3	#rd, (sp)+, (r11)+		; SAVEPC
	movl	(sp)+, (r11)+			; VA
	movl	(sp)+, (r11)+			; Q
	movl	(sp)+, (r11)+			; ISTATE2: mode, opcode, restart
	subl3	#rd, (sp), (r11)+		; PC
	mtpr	#0, #MCESR
	movl	r8, (sp)
	rei
	.align	4
resop:	incl	r5
	movl	r8, (sp)
	rei
	.align	4
timer:	incl	r6
	cmpl	r6, #3
	beql	stop
	mtpr	#^x800000C1, #ICCS		; clear both flags, go on
	rei
stop:	mtpr	#^x80000080, #ICCS
	rei
	.align	4
unexp:	movl	#^xBAD, r9
	halt
