; t106_fetchmode - code on a page only the kernel may read runs in kernel
; mode; then user mode jumps there and must get an access-control violation,
; although the instructions may still be in a cache. Then the kernel runs it
; again. R7 counts the faults, R8 the runs in kernel mode.
; The simulator lets the fetch pass, whatever the mode, so it is not asked.
;@ noref expect=R7:8,R8:10,R9:0,R5:0
;@ rtl=18000:00000000,18004:0000C000,18008:0000C000,1800C:03C00000,18010:00C00000
	.include "mmsetup.inc"
VA	= ^xC000			; P0 page 60 -> frame 48
PTE	= S0+P0PT+<^x60*4>

test:	mtpr	#S0+^xE000, #ISP
	mtpr	#S0+^xF000, #KSP
	mtpr	#^x8800, #USP
	movb	#^xD6, @#S0+^x9000		; incl r8; rsb
	movb	#^x58, @#S0+^x9001
	movb	#^x05, @#S0+^x9002
	movl	#PTE_V+PR_KR+^x48, @#PTE
	mtpr	#VA, #TBIS
	movl	#S0+LOG, r11
	movl	#S0+fix, r10
	clrl	r7
	clrl	r8
	movl	#8, r5
	pushl	#0				; to the kernel stack
	pushl	#S0+loop
	rei
loop:	jsb	@#VA
	jsb	@#VA
	pushl	#^x03C00000			; user mode
	pushl	#VA
	rei
back:	sobgtr	r5, loop
	halt

; called by the fault handler: 4(SP) is the saved PC, 8(SP) the PSL
fix:	incl	r7
	movl	#S0+LOG, r11			; keep the first record only
	movl	#S0+back, 4(sp)
	clrl	8(sp)
	rsb
