; t110_memtop - the end of memory. What lies past it ends in a machine check:
; loads, stores and instructions, not mapped and mapped, and page tables. The
; last bytes work, code there too, also after it was changed. R0: megabytes
; found, R4: references past the end, R7: those without a machine check of
; their own, R9: those that did not stop, 10000 for wrong data. The reference
; simulator forgets stores past the end.
;@ noref clocks=4000000
;@ mem=16,32,64,128 expect=R0:mem,R7:0,R9:0
SCBB	= ^x11
SPT	= ^x10000
P0PT	= ^x12000
PTE	= ^xA0000000			; V, UW
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r0
	movab	unexp+1, r1
scb:	movl	r1, (r0)+
	cmpl	r0, #^x200
	blss	scb
	movab	mchk+1, @#^x4
	mtpr	#0, #SCBB
	clrl	r4
	clrl	r7
	clrl	r9
	movl	#^x1000000, r6			; how much is there?
	movab	found, r8
size:	tstl	(r6)
	addl2	r6, r6
	cmpl	r6, #^x20000000
	blss	size
	halt
found:	movl	r6, r11				; R11: the end
	movl	#3, r10
phys:	movl	r11, r6
	bsbw	top
past:	bsbw	all
	addl2	r6, r6
	cmpl	r6, #^x20000000
	blss	past
	decl	r10
	beql	map
	brw	phys

; mapped: P0 and S0 onto themselves, but P0 pages F0 and F1 are the last of
; memory and the first after it
map:	clrl	r2
	movl	#PTE, r1
fill:	movl	r1, @#SPT[r2]
	movl	r1, @#P0PT[r2]
	incl	r1
	aoblss	#^x100, r2, fill
	ashl	#-9, r11, r3
	bisl2	#PTE, r3
	movl	r3, @#P0PT+<^xF1*4>
	decl	r3
	movl	r3, @#P0PT+<^xF0*4>		; R3: the last page's
	mtpr	#SPT, #12
	mtpr	#^x200, #13
	mtpr	#^x80000000+P0PT, #8
	mtpr	#^x100, #9
	mtpr	#^x200000, #11
	mtpr	#0, #57
	mtpr	#1, #56
	movl	#3, r10
virt:	movl	#^x1E200, r6
	mtpr	#0, #57
	pushl	r3
	bsbw	top
	bsbw	all
	movl	(sp)+, r3
	sobgtr	r10, virt

; P0's page table reaches past the end: S0 pages F0 and F1
	movl	r3, @#SPT+<^xF0*4>
	addl3	#1, r3, @#SPT+<^xF1*4>
	clrl	r2
cp0:	movl	@#P0PT[r2], @#^x1E000[r2]
	aoblss	#^x80, r2, cp0
	mtpr	#^x8001E000, #8
	mtpr	#0, #57
	movl	#^x10000, r6			; page 80
	bsbw	walk
	mtpr	#^x80000000+P0PT, #8
	mtpr	#0, #57

; the system page table ends with the memory
	subl3	#1, r3, @#P0PT+<^xF2*4>
	movl	r3, @#P0PT+<^xF3*4>
	mtpr	#0, #57
	clrl	r2
cps:	movl	@#SPT[r2], @#^x1E400[r2]
	aoblss	#^x100, r2, cps
	subl3	#^x400, r11, r1
	mtpr	r1, #12
	mtpr	#0, #57
	movl	#^x80020000, r6			; page 100
	bsbw	walk
	mtpr	#0, #56
	ashl	#-20, r11, r0
	incl	r4
	subl3	r7, r4, r7
	halt

; the last bytes before R6: data, then code, twice
top:	mull3	r10, #^x1234567, r0
	movl	r0, -4(r6)
	cmpl	-4(r6), r0
	bneq	wrong
	movq	-8(r6), r2
	cmpl	r3, r0
	bneq	wrong
	movb	#^x5A, -1(r6)
	cmpb	-1(r6), #^x5A
	bneq	wrong
	movl	#^x055001D0, -4(r6)		; movl #1, r0; rsb: at the very end
	bsbb	newpc
	jsb	-4(r6)
	cmpl	r0, #1
	bneq	wrong
	movb	#^x2A, -3(r6)
	bsbb	newpc
	jsb	-4(r6)
	cmpl	r0, #^x2A
	bneq	wrong
	rsb
wrong:	addl2	#^x10000, r9
	rsb
newpc:	movl	(sp)+, r0
	movpsl	-(sp)
	pushl	r0
	rei

; every kind of reference at R6 and across it
all:	movab	k1, r2
	bsbb	fail
	movab	k2, r2
	bsbb	fail
	movab	k3, r2
	bsbb	fail
	movab	k4, r2
	bsbb	fail
	movab	k5, r2
	bsbb	fail
	movab	k6, r2
	bsbb	fail
	movab	k7, r2
	bsbb	fail
	movab	k8, r2
	bsbb	fail
	movab	k9, r2
	bsbb	fail
	movab	ka, r2
	bsbb	fail
	rsb
walk:	movab	k1, r2
	bsbb	fail
	movab	k3, r2
	bsbb	fail
	movab	k6, r2
	bsbb	fail
	movab	k7, r2
	bsbb	fail
	rsb
fail:	movab	back, r8
	movl	sp, r5
	incl	r4
	jsb	(r2)
	incl	r9
back:	movl	r5, sp
	rsb
k1:	movl	(r6), r0
	rsb
k2:	movzbl	^x43(r6), r0
	rsb
k3:	movl	r0, (r6)
	rsb
k4:	movb	r0, 5(r6)
	rsb
k5:	movq	^x100(r6), r0
	rsb
k6:	incl	(r6)
	rsb
k7:	jmp	(r6)
k8:	movl	-2(r6), r0
	rsb
k9:	movl	#^x01010101, -2(r6)
	rsb
ka:	movb	#1, -1(r6)			; nop, then past the end
	bsbw	newpc
	jmp	-1(r6)

	.align	4
mchk:	incl	r7
	movl	(sp)+, r0
	addl2	r0, sp
	movl	r8, (sp)
	rei
	.align	4
unexp:	movl	#^xBAD, r9
	halt
