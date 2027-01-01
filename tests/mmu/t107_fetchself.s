; t107_fetchself - as t105, but the change is made close to the code it changes.
; 1: page 60 maps itself to another frame: both hold the same code up to the
; TBIS and n NOPs, then a different literal. 2: a TBIS at the end of page 61,
; n NOPs before page 62, which it maps to another frame while the fetch may be
; under way there. n is 0 to 47. R6 collects what ran, R7 the errors.
; The reference simulator goes on in the old frame in part 1: not compared.
;@ noref
;@ expect=R7:0,R11:30
	.include "mmsetup.inc"
VA	= ^xC000
FA	= S0+^x9000			; frames 48-4C
PTE	= S0+P0PT+<^x60*4>

test:	clrl	r6
	clrl	r7
	clrl	r11
outer:	movl	#FA, r0				; all NOPs
fill:	movl	#^x01010101, (r0)+
	cmpl	r0, #FA+^xA00
	blss	fill
	; frames 48, 49: movl r8,(r9); mtpr r10,#tbis; n NOPs; movl #5 or #6,r0; rsb
	movl	#^xDA6958D0, @#FA+^x40
	movw	#^x3A5A, @#FA+^x44
	movl	#^xDA6958D0, @#FA+^x240
	movw	#^x3A5A, @#FA+^x244
	addl3	#FA+^x46, r11, r1
	movl	#^x055005D0, (r1)
	movl	#^x055006D0, ^x200(r1)
	; frame 4A: the same up to the end of the page
	subl3	r11, #FA+^x600-6, r1
	movl	#^xDA6958D0, (r1)
	movw	#^x3A5A, 4(r1)
	; frames 4B, 4C
	movl	#^x055007D0, @#FA+^x600
	movl	#^x055008D0, @#FA+^x800
	pushl	#^x041F0000
	pushl	#S0+new
	rei
new:	movl	#PTE_V+PR_UW+^x48, @#PTE
	movl	#PTE_V+PR_UW+^x4A, @#PTE+4
	movl	#PTE_V+PR_UW+^x4B, @#PTE+8
	mtpr	#0, #TBIA
	movl	#PTE_V+PR_UW+^x49, r8
	movl	#PTE, r9
	movl	#VA, r10
	jsb	@#VA+^x40			; 6
	cmpl	r0, #6
	beql	ok1
	incl	r7
ok1:	bsbw	add
	movl	#PTE_V+PR_UW+^x4C, r8
	movl	#PTE+8, r9
	movl	#VA+^x400, r10
	subl3	r11, #VA+^x400-6, r1
	jsb	(r1)				; 8
	cmpl	r0, #8
	beql	ok2
	incl	r7
ok2:	bsbw	add
	mtpr	#0, #TBIA			; again, page 62 known to the buffers
	movl	#PTE_V+PR_UW+^x4B, r8
	tstl	@#VA+^x400
	subl3	r11, #VA+^x400-6, r1
	jsb	(r1)				; 7
	cmpl	r0, #7
	beql	ok3
	incl	r7
ok3:	bsbw	add
	incl	r11
	cmpl	r11, #48
	bgeq	done
	brw	outer
done:	movl	r6, @#S0+LOG
	movl	r7, @#S0+LOG+4
	halt

add:	ashl	#1, r6, r2
	xorl2	r2, r6
	addl2	r0, r6
	rsb
