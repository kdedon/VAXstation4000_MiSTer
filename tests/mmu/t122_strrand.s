; t122_strrand - 300 random string instructions in user mode, stepped operands, up to 900
; bytes, while device interrupts come all the time. Each interrupt runs strings itself,
; spoils R0 to R5 before it puts them back, and makes a page of the data not valid; the
; fault makes it valid. The results must be as without interrupts.
;@ dump=18000:10 dump=B000:8 clocks=60000000
;@ tbirq=4000:5:120:300:1
	.include "mmsetup.inc"
A	= ^x8000				; the strings: 8000 to AFFF
SEED	= ^xB100
RES	= ^xB000
WORK	= S0+^xB200
test:
	movl	#S0+int_h, @#^x120
	movl	#S0+tnv_h, @#^x24
	movl	#S0+chmk_h, @#^x40
	mtpr	#^xBC00, #USP
	mtpr	#S0+^xE000, #ISP
	movl	#S0+^xF000, sp
	pushl	#^x03C00000			; user mode, IPL 0
	pushl	#user
	rei
	.align	4
chmk_h:	mtpr	#31, #18
	halt
	.align	4
tnv_h:	pushl	r0				; r0, parameter, address, PC, PSL
	extzv	#9, #21, 8(sp), r0
	bisl2	#PTE_V, @#S0+P0PT[r0]
	movl	(sp)+, r0
	addl2	#8, sp
	rei
	.align	4
int_h:	pushr	#^x3F
	incl	@#WORK
	movl	@#WORK, r0
	bicl3	#^xFFFFFFE8, r0, r1		; page 40 to 57
	addl2	#^x40, r1
	bicl2	#PTE_V, @#S0+P0PT[r1]
	ashl	#9, r1, r1
	mtpr	r1, #TBIS
	movc3	#37, @#S0+start, @#WORK+8
	locc	r0, #30, @#WORK+8
	movc5	#5, @#S0+start, #7, #29, @#WORK+64
	mnegl	#1, r0
	movq	r0, r2
	movq	r0, r4
	popr	#^x3F
	rei

; r0 = a random number below r1, a power of two
rnd:	mull2	#69069, @#SEED
	incl	@#SEED
	extzv	#13, r1, @#SEED, r0
	rsb
user:	movl	#12345, @#SEED
	moval	@#A, r2
	movl	#^xC00, r3
u1:	movl	#19, r1
	bsbw	rnd
	bicl3	#^xFCFCFCFC, r0, (r2)+		; few different bytes
	sobgtr	r3, u1
	clrq	@#RES
	clrq	@#RES+8
	movl	#300, r11
loop:	movl	#10, r1
	bsbw	rnd
	bicl3	#^x80, r0, r6			; length
	cmpl	r6, #900
	bleq	l1
	movl	#900, r6
l1:	movl	#12, r1
	bsbw	rnd
	addl3	#A, r0, r7			; source: 8000 to 8FFF
	movl	#12, r1
	bsbw	rnd
	addl3	#A+^x1400, r0, r8		; target: 9400 to A3FF
	movl	#9, r1
	bsbw	rnd
	movl	r0, r9
	movl	#3, r1
	bsbw	rnd
	casel	r0, #0, #7
c1:	.word	mv3-c1, mv5-c1, clr-c1, cm3-c1, loc-c1, skp-c1, mvo-c1, mv5-c1
	halt
mv3:	movc3	r6, (r7)+, (r8)+
	brw	next
mvo:	addl3	r7, #40, r8			; overlapping
	movc3	r6, (r7)+, (r8)+
	brw	next
mv5:	pushl	r9
	pushl	r6
	movc5	4(sp), (r7)+, #2, (sp)+, (r8)+
	addl2	#4, sp
	brw	next
clr:	movc5	#0, (sp), #0, r6, (r8)+
	brw	next
cm3:	pushr	#^x3F
	movc3	r6, (r7), (r8)			; alike, up to a place in it
	xorb2	#1, (r8)[r9]
	popr	#^x3F
	cmpc3	r6, (r7)+, (r8)+
	brw	next
loc:	movc5	#0, (r7), #3, r6, (r8)
	movb	#1, (r8)[r9]
	locc	#1, r6, (r8)+
	brw	next
skp:	movc5	#0, (r7), #3, r6, (r8)
	movb	#1, (r8)[r9]
	skpc	#3, r6, (r8)+
next:	movpsl	r10
	bicl2	#^xFFFFFFF0, r10
	pushl	r5
	cmpzv	#0, #32, r11, #0		; r5 is the next PC in nothing that is kept
	clrl	(sp)
	movl	(sp)+, r5
	xorl2	r10, @#RES
	addl2	r0, @#RES
	xorl2	r1, @#RES
	addl2	r2, @#RES
	xorl2	r3, @#RES
	addl2	r4, @#RES
	addl2	r7, @#RES+4
	xorl2	r8, @#RES+4
	rotl	#5, @#RES, @#RES
	rotl	#3, @#RES+4, @#RES+4
	sobgtr	r11, lp2
	brb	fin
lp2:	brw	loop
; the strings as they are at the end
fin:	moval	@#A, r2
	movl	#^xC00, r3
f1:	xorl2	(r2)+, @#RES+8
	rotl	#1, @#RES+8, @#RES+8
	sobgtr	r3, f1
	movl	#^x77, @#RES+12
	clrq	r0
	clrq	r4
	chmk	#0
