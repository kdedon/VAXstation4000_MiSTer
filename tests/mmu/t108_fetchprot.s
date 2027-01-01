; t108_fetchprot - code on a page with each protection that lets the kernel read
; it: the kernel runs it, then executive, supervisor and user mode jump there. A
; mode that may not read it must get an access-control violation although the
; instructions may still be in a cache; the others run it and fault afterwards,
; on the kernel's page they return to. R9 counts wrong results, R8 the runs, R7
; the faults: 2 * 126 + 78 runs, 126 faults. The simulator lets such a fetch pass, whatever the mode.
;@ noref expect=R7:7E,R8:14A,R9:0,R5:0
	.include "mmsetup.inc"
VA	= ^xC000			; P0 page 60 -> frame 48
PTE	= S0+P0PT+<^x60*4>
STK	= ^x8800

test:	mtpr	#S0+^xE000, #ISP
	mtpr	#S0+^xF000, #KSP
	movb	#^xD6, @#S0+^x9000		; incl r8; rsb
	movb	#^x58, @#S0+^x9001
	movb	#^x05, @#S0+^x9002
	movl	#S0+back, @#STK
	movl	#S0+LOG, r11
	movl	#S0+fix, r10
	clrl	r7
	clrl	r8
	clrl	r9
	movl	#3, r5
	pushl	#0				; to the kernel stack
	pushl	#S0+loop
	rei
loop:	movl	#2, r4				; the protection
prot:	movl	#1, r3				; the mode
mode:	ashl	#27, r4, r0
	bisl2	#PTE_V+^x48, r0
	movl	r0, @#PTE
	mtpr	#VA, #TBIS
	jsb	@#VA				; twice, so that the lines are there
	jsb	@#VA
	mtpr	#STK, #1			; ESP, SSP, USP
	mtpr	#STK, #2
	mtpr	#STK, #3
	movl	r8, r6
	ashl	#22, r3, r0
	ashl	#24, r3, r1
	bisl2	r1, r0
	pushl	r0
	pushl	#VA
	rei
back:	subl3	r6, r8, r0			; 1 if it ran
	movzbl	@#S0+lim[r4], r1
	clrl	r2
	cmpl	r3, r1
	bgtru	want
	incl	r2
want:	cmpl	r0, r2
	beql	right
	incl	r9
right:	incl	r3
	cmpl	r3, #3
	bgtr	m1
	brw	mode
m1:	incl	r4
	cmpl	r4, #15
	bgtr	m2
	brw	prot
m2:	decl	r5
	beql	end
	brw	loop
end:	halt

lim:	.byte	0, 0, 0, 0, 3, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3

; called by the fault handler: 4(SP) is the saved PC, 8(SP) the PSL
fix:	incl	r7
	movl	#S0+LOG, r11
	movl	#S0+back, 4(sp)
	clrl	8(sp)
	rsb
