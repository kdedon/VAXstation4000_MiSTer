; t117_retcallg - RET from a procedure called with CALLG; the saved registers go over
; a page's end and the second page is not valid. The fault must find the stack pointer
; as it was before RET. Then as if an AST came on the way back: the handler writes just
; below the user's stack pointer, where the frame still to be read may not be.
;@ dump=18000:5 dump=B000:20
;@ page=18004
;@ mask=1800C:FFFFFFF0
	.include "mmsetup.inc"
test:
	movl	#S0+chmk_h, @#S0+^x40
	mtpr	#^x9010, #USP
	pushl	#^x03C00000			; user mode, IPL 0
	pushl	#user
	rei
chmk_h:	tstl	(sp)
	bneq	chmk_1
	halt
chmk_1:	bicl2	#PTE_V, @#S0+P0PT+<^x48*4>
	mtpr	#^x9000, #TBIS
	addl2	#4, sp
	rei
fix_p0:	bisl2	#PTE_V, @#S0+P0PT+<^x48*4>
	pushr	#3
	mfpr	#USP, r0
	movl	r0, @#^xB000			; the user's stack pointer
	movl	#12, r1
f1:	movl	#^xDEAD, -(r0)
	sobgtr	r1, f1
	popr	#3
	rsb
	.align	2
args:	.long	2, 17, 18
user:	movl	#S0+fix_p0, r10
	movl	#^x22, r2
	movl	#^x33, r3
	movl	#^x44, r4
	movl	#^x55, r5
	callg	args, sub
	movl	#^xB004, r9
	movq	r2, (r9)+
	movq	r4, (r9)+
	movl	sp, (r9)+
	movl	fp, (r9)+
	movl	ap, (r9)+
	movl	r0, (r9)+
	chmk	#0
sub:	.word	^x3C
	clrq	r2
	clrq	r4
	addl3	4(ap), 8(ap), r0
	pushl	#1				; a local variable
	chmk	#1
	ret
