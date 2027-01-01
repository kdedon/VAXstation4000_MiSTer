; t119_retkstk - RET from a procedure called with CALLG on the interrupt stack, then on
; the kernel stack; the saved registers go over a page's end and the second page is not
; valid. The fault's own frame goes on the same stack: below the procedure's frame.
;@ dump=18000:A dump=B000:12
;@ page=18004,18018
;@ mask=1800C:FFFFFFF0,18020:FFFFFFF0
	.include "mmsetup.inc"
test:
	movl	#S0+fix_s0, r10
	movl	#S0+^xB000, r9
	movl	#S0+^x9010, sp			; the interrupt stack
	bsbw	one
	movl	#S0+^xE000, sp
	mtpr	#S0+^x9010, #KSP
	pushl	#^x001F0000			; kernel mode and stack
	pushl	#S0+kern
	rei
kern:	bsbw	one
	halt
fix_s0:	bisl2	#PTE_V, @#S0+SPT+<^x48*4>
	movl	sp, (r9)+			; where the fault's frame went
	rsb
	.align	2
args:	.long	2, 17, 18
one:	movl	(sp)+, r8
	movl	#^x22, r2
	movl	#^x33, r3
	movl	#^x44, r4
	movl	#^x55, r5
	callg	args, sub
	movq	r2, (r9)+
	movq	r4, (r9)+
	movl	sp, (r9)+
	movl	fp, (r9)+
	movl	ap, (r9)+
	movl	r0, (r9)+
	jmp	(r8)
sub:	.word	^x3C
	clrq	r2
	clrq	r4
	addl3	4(ap), 8(ap), r0
	pushl	#1				; a local variable
	bicl2	#PTE_V, @#S0+SPT+<^x48*4>
	mtpr	#S0+^x9000, #TBIS
	ret
