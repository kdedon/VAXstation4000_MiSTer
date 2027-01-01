; t113_pushrpage - PUSHR of fourteen registers into a page that is not valid, met
; at every step, with the stack aligned and one byte off: SP is as it was when the
; fault is taken, and the whole instruction runs again.
;@ dump=8A00:200 dump=B000:80
	.include "mmsetup.inc"
test:
	movl	#S0+chmk_h, @#S0+^x40
	mtpr	#^x8C00, #USP			; P0 page 46 down
	pushl	#^x03C00000			; user mode, IPL 0
	pushl	#user
	rei
chmk_h:	tstl	(sp)
	bneq	chmk_1
	halt
chmk_1:	bicl2	#PTE_V, @#S0+P0PT+<^x45*4>
	mtpr	#^x8A00, #TBIS
	addl2	#4, sp
	rei
; the P0 page of the logged fault address valid again
fix_p0:	pushl	r0
	movl	-16(r11), r0
	extzv	#9, #21, r0, r0
	bisl2	#PTE_V, @#S0+P0PT[r0]
	movl	(sp)+, r0
	rsb
user:	movl	#^xB000, r9			; results
	clrl	@#^x8810
	bsbw	setr
next:	acbl	#28, #1, @#^x8810, go		; 1 to 28: steps above the page, twice
	chmk	#0
go:	extzv	#0, #1, @#^x8810, r1
	extzv	#1, #4, @#^x8810, r0
	moval	@#^x8C04[r0], sp
	addl2	r1, sp
	mull2	#3, r7				; other values each time
	addl2	sp, r5
	chmk	#1				; P0 page 45 invalid
	pushr	#^x3FFF
	movl	sp, (r9)+
	addl2	4(sp), r5
	addl2	32(sp), r5
	movl	r5, @#^x8820
	brw	next

setr:	movl	#^x10101010, r0
	movl	#^x11111111, r1
	movl	#^x12121212, r2
	movl	#^x13131313, r3
	movl	#^x14141414, r4
	movl	#^x15151515, r5
	movl	#^x16161616, r6
	movl	#^x17171717, r7
	movl	#^x1C1C1C1C, ap
	movl	#^x1D1D1D1D, fp
	movl	#S0+fix_p0, r10
	rsb

