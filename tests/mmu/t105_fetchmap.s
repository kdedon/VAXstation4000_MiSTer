; t105_fetchmap - a page that code is run from is mapped to another frame.
; After MTPR to TBIS, TBIA or P0BR the new code must run, without an REI in
; between: an instruction mapped by a changed PTE is unpredictable only until
; the translation buffer is updated. The instruction before the change and the
; one after it are on another page. R6 collects what ran.
;@ dump=18000:20
	.include "mmsetup.inc"
VA	= ^xC000			; P0 page 60
PTE	= S0+P0PT+<^x60*4>
P0PT2	= ^x16000
SVA	= S0+^x9400			; S0 page 4A
SPTE	= S0+SPT+<^x4A*4>

test:	movl	#50, r5
	movl	#S0+LOG, r3
	movl	#S0+P0PT, r0			; a second P0 table: page 60 -> frame 4B
	movl	#S0+P0PT2, r1
copy:	movl	(r0)+, (r1)+
	cmpl	r0, #S0+P0PT+^x400
	blss	copy
	movl	#PTE_V+PR_UW+^x4B, @#S0+P0PT2+<^x60*4>
	movl	#S0+^x9000, r0			; frames 48-4B: movl #n,r0; addl2; rsb
	movl	#1, r1
	clrl	r4
build:	movab	(r0), r2
	movb	#^xD0, (r2)+
	movb	r1, (r2)+
	movb	#^x50, (r2)+
	movb	#^x05, (r2)+
	movab	^x200(r0), r0
	incl	r1
	cmpl	r1, #5
	blss	build
	clrl	r6
	pushl	#^x041F0000			; interrupt stack, IPL 31: an REI for the new code
	pushl	#S0+loop
	rei

loop:	movl	#PTE_V+PR_UW+^x48, @#PTE
	mtpr	#VA, #TBIS
	bsbw	run				; 1
	movl	#PTE_V+PR_UW+^x49, @#PTE
	mtpr	#VA, #TBIS
	bsbw	run				; 2
	movl	#PTE_V+PR_UW+^x48, @#PTE
	mtpr	#0, #TBIA
	bsbw	run				; 1
	mtpr	#S0+P0PT2, #P0BR
	bsbw	run				; 4
	mtpr	#S0+P0PT, #P0BR
	bsbw	run				; 1
	mtpr	#^x60, #P0LR			; page 60 is past the end now
	mtpr	#^x100, #P0LR
	bsbw	run				; 1
	jsb	@#SVA				; 3
	bsbw	add
	movl	#PTE_V+PR_KW+^x49, @#SPTE
	mtpr	#SVA, #TBIS
	jsb	@#SVA				; 2
	bsbw	add
	movl	#PTE_V+PR_KW+^x4A, @#SPTE
	mtpr	#SVA, #TBIS
	cmpl	r5, #48
	blss	nolog
	movl	r6, (r3)+
nolog:	decl	r5
	beql	done
	brw	loop
done:
	movl	r6, (r3)+
	halt

run:	jsb	@#VA
add:	ashl	#1, r6, r7
	xorl2	r7, r6
	addl2	r0, r6
	rsb
