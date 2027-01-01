; t112_probeall - PROBER and PROBEW with every protection of the page, every
; mode asked for and every previous mode, the page's translation used just
; before by all of them but the first: the answers go into a sum. Then lengths
; that end in the next page, begin in the one before, are 0 or 65535, the mode
; and the length from memory and registers, C kept, and from user mode.
;@ dump=8000:60
;@ clocks=3000000
	.include "mmsetup.inc"
test:	movl	#S0+chmk_h, @#S0+^x40
	mtpr	#^xA800, #USP
	movl	#S0+^x8000, r9			; results
	clrl	r7
	clrl	r8				; protection
prot:	ashl	#27, r8, r0
	bisl3	#PTE_V+PTE_M+^x46, r0, @#S0+P0PT+<^x46*4>
	mtpr	#^x8C00, #TBIS
	movl	#3, r5				; previous mode
prv:	ashl	#22, r5, r0
	bisl3	#^x041F0000, r0, -(sp)
	pushl	#S0+ask
	rei
; both instructions, all modes
ask:	clrl	r6
ask1:	movpsl	r4
	bicpsw	#^xF
	bispsw	r4				; C alternates with R6<0>
	prober	r6, #4, @#^x8C10
	bsbb	note
	probew	r6, #4, @#^x8C10
	bsbb	note
	aobleq	#3, r6, ask1
	movl	r7, (r9)
	sobgeq	r5, prv
	addl2	#4, r9
	acbl	#15, #1, r8, prot
	brb	more
note:	movpsl	r0
	bicl2	#^xFFFFFFF0, r0
	rotl	#3, r7, r7
	xorl2	r0, r7
	mull2	#5, r7
	rsb
; page 46 for the user, page 47 for the kernel only, page 48 invalid, UW
more:	movl	#PTE_V+PTE_M+PR_UR+^x46, @#S0+P0PT+<^x46*4>
	movl	#PTE_V+PTE_M+PR_KW+^x47, @#S0+P0PT+<^x47*4>
	bicl2	#PTE_V, @#S0+P0PT+<^x48*4>
	mtpr	#0, #TBIA
	clrl	r7
	movl	#3, r6
	movl	#^x8C00, r3
	movl	#8, r5
	tstl	@#^x8C00
	tstl	@#^x8E00
	bsbw	some
	movl	r7, (r9)+
	pushl	#^x03C00000
	pushl	#user				; the same from user mode
	rei
user:	movl	r7, r4
	bsbw	some
	chmk	#0
	halt
	.align	4
chmk_h:	movl	r7, (r9)+
	halt
some:	prober	#3, #^x200, (r3)		; to the last byte of the page
	bsbb	n2
	prober	#3, #^x201, (r3)		; one more
	bsbb	n2
	prober	#0, #^x201, (r3)
	bsbb	n2
	prober	r6, #0, ^x200(r3)		; length 0: the byte before counts too
	bsbb	n2
	prober	#0, #0, (r3)
	bsbb	n2
	prober	#0, #^xFFFF, (r3)
	bsbb	n2
	prober	#3, r5, ^x1FC(r3)
	bsbb	n2
	prober	ws, wl, ^x1F9(r3)
	bsbb	n2
	prober	ws, wl, ^x1FA(r3)
	bsbb	n2
	probew	#3, #1, (r3)
	bsbb	n2
	probew	#0, #1, (r3)
	bsbb	n2
	probew	#3, #1, ^x400(r3)
	bsbb	n2
	movl	r3, r2
	prober	#3, #1, (r2)+
	bsbb	n2
	addl2	r2, r7
	prober	#3, r5, (r3)[r5]
	bsbb	n2
	rsb
n2:	movpsl	r0
	bicl2	#^xFFFFFFF0, r0
	rotl	#3, r7, r7
	xorl2	r0, r7
	mull2	#5, r7
	rsb
ws:	.byte	^xF3
wl:	.word	7
