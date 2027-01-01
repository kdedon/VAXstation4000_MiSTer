; t109_highmem - 128 MB: four frames of data and four of code, 32 MB apart, so
; that their addresses differ in the two highest bits only. Each keeps its own
; contents, code is run from all four and rewritten in one of them (then REI).
; First mapped, then with mapping off. R6 collects what was read and what ran.
;@ dump=18000:80 mem=128
	.include "mmsetup.inc"
STEP	= ^x2000000
CODE	= ^x19000			; page C8
DATA	= ^x19200			; page C9
VC	= ^xC000			; P0 pages 60-63: the code
VD	= ^xC800			; P0 pages 64-67: the data
PTES	= S0+P0PT+<^x60*4>

test:	movl	#S0+LOG, r3
	clrl	r6
	movl	#PTE_V+PTE_M+PR_UW+^xC8, r0
	movl	#PTE_V+PTE_M+PR_UW+^xC9, r1
	movl	#PTES, r2
map:	movl	r0, (r2)+
	movl	r1, 12(r2)
	addl2	#^x10000, r0
	addl2	#^x10000, r1
	cmpl	r2, #PTES+16
	blss	map
	mtpr	#0, #TBIA
	movl	#VC, r7				; R7, R8: code, data; R9: from one to the next
	movl	#VD, r8
	movl	#^x200, r9
	movl	#24, r5
	bsbw	run
	jmp	@#low				; P0 page n is frame n
low:	mtpr	#0, #MAPEN
	movl	#^xE000, sp
	movl	#LOG+^x100, r3
	movl	#CODE, r7
	movl	#DATA, r8
	movl	#STEP, r9
	movl	#24, r5
	bsbw	run
	halt

run:	movl	r7, r2				; movl #0, r0; rsb
	clrl	r4
	bsbw	fillc
round:	addl3	#^x100, r5, r1			; data: all four, then all four back
	movl	r8, r2
	clrl	r4
wd:	mull3	r1, #^x10001, r0
	movl	r0, (r2)
	movb	r4, 5(r2)
	addl2	#^x35, r1
	addl2	r9, r2
	aoblss	#4, r4, wd
	movl	r8, r2
	clrl	r4
rd:	movl	(r2), r0
	bsbw	add
	movzbl	5(r2), r0
	bsbw	add
	addl2	r9, r2
	aoblss	#4, r4, rd
	bicl3	#^xFFFFFFFC, r5, r4		; new code in one
	mull3	r4, r9, r2
	addl2	r7, r2
	addb3	r5, #7, 1(r2)
	pushl	#^x041F0000
	pushab	new
	rei
new:	movl	r7, r2
	clrl	r4
go:	jsb	(r2)
	bsbw	add
	addl2	r9, r2
	aoblss	#4, r4, go
	movl	r6, (r3)+
	decl	r5
	beql	out
	brw	round
out:	rsb

fillc:	bsbw	put
	addl2	r9, r2
	aoblss	#4, r4, fillc
	rsb
put:	movb	#^xD0, (r2)			; movl #lit, r0
	movb	r4, 1(r2)
	movb	#^x50, 2(r2)
	movb	#^x05, 3(r2)
	rsb

add:	ashl	#1, r6, r10
	xorl2	r10, r6
	addl2	r0, r6
	rsb
