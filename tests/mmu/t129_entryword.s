; t129_entryword - CALLS and CALLG to an entry word at each of the four byte offsets,
; with all bits set in the memory around it: the mask is these 16 bits alone
;@ dump=18000:80 dump=8FC0:10
	.include "mmsetup.inc"
A	= S0+^x8000
test:	movl	#S0+^x9000, sp
	movl	#S0+LOG, r11
	clrl	r10
loop:	movl	#A, r0
fill:	mcoml	#0, (r0)+
	cmpl	r0, #A+32
	blss	fill
	addl3	#A+8, r10, r9
	movw	masks[r10], (r9)
	movb	#4, 2(r9)			; RET
	movl	#^x22222222, r2
	movl	#^x66666666, r6
	movl	#^x77777777, r7
	pushl	#5
	calls	#1, (r9)
	bsbb	rec
	callg	@#A, (r9)
	bsbb	rec
	incl	r10
	cmpl	r10, #8
	blss	loop
	halt
; the frame below SP, and SP
rec:	movl	-4(sp), (r11)+
	movl	-8(sp), (r11)+
	movl	-12(sp), (r11)+
	movl	-16(sp), (r11)+
	movl	-20(sp), (r11)+
	movl	-24(sp), (r11)+
	movl	-28(sp), (r11)+
	movl	sp, (r11)+
	rsb
masks:	.word	^x0C4, ^x080, ^x040, ^x004, ^x0C0, ^x40C4, ^x8084, 0
