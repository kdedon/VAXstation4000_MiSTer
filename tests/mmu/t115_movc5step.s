; t115_movc5step - MOVC5 with all five operands stepped, begun again: its target not
; valid, strings that overlap, a long one. Each register must be stepped once.
;@ dump=B000:A0
;@ page=18004
;@ mask=1800C:FFFFFFF0
	.include "mmsetup.inc"
test:
	movl	#S0+chmk_h, @#S0+^x40
	mtpr	#^x8800, #USP
	pushl	#^x03C00000			; user mode, IPL 0
	pushl	#user
	rei
chmk_h:	tstl	(sp)
	bneq	chmk_1
	halt
chmk_1:	bicl2	#PTE_V, @#S0+P0PT+<^x46*4>
	mtpr	#^x8C00, #TBIS
	addl2	#4, sp
	rei
fix_p0:	pushl	r0
	movl	-16(r11), r0
	extzv	#9, #21, r0, r0
	bisl2	#PTE_V, @#S0+P0PT[r0]
	movl	(sp)+, r0
	rsb
user:	movl	#S0+fix_p0, r10
	movl	#^xB000, fp
	moval	@#^x9400, r1
	movl	#16, r0
u1:	mull3	r0, #69069, (r1)+
	sobgtr	r0, u1
	movw	#20, @#^x8A00			; length of the source
	movb	#^x33, @#^x8A10			; fill
	movw	#40, @#^x8A20
; the target's page not valid
	moval	@#^x8C10, ap
	chmk	#1
	bsbw	one
; the target overlaps the source
	moval	@#^x9408, ap
	bsbw	one
; a long one
	movw	#5000, @#^x8A20
	moval	@#^xC000, ap
	bsbw	one
	chmk	#0
one:	moval	@#^x8A00, r6
	moval	@#^x9400, r7
	moval	@#^x8A10, r8
	moval	@#^x8A20, r9
	movc5	(r6)+, (r7)+, (r8)+, (r9)+, (ap)+
	movl	r6, (fp)+
	movl	r7, (fp)+
	movl	r8, (fp)+
	movl	r9, (fp)+
	movl	ap, (fp)+
	movl	r1, (fp)+
	movl	r3, (fp)+
	rsb
