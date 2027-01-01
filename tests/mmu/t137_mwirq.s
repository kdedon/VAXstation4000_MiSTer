; t137_mwirq - first writes to a page whose table entry was just changed, behind six
; stores, with an interrupt at each place: it may take the CPU while the walk that sets
; PTE<M> waits. Each write is done once, the entry keeps its change and gets M.
;@ dump=18000:4 dump=8000:4 dump=19000:10 clocks=20000000
;@ tbirq=4000:5:120:D3:1 rtl=18008:1
	.include "mmsetup.inc"
SW	= ^x00200000
CLR	= ^x04200000			; M and the software bit
test:	movl	#S0+^xE000, sp
	movl	#S0+intr, @#S0+^x120
	mtpr	#1, #^x12			; IPL: let them in (0 is not allowed on this stack)
	movl	#S0+P0PT+^x100, r4		; PTE of page 40
	movl	#^x8000, r6
	movl	#S0+^x19000, r7
	clrl	@#S0+^x19800
	clrl	r3				; entries that are wrong
	movl	#3000, r8
	clrq	(r6)
	clrq	(r7)
	clrq	8(r7)
loop:	bicl2	#CLR, (r4)
	mtpr	r6, #TBIS
	tstl	(r6)				; known, without M
	incl	(r7)
	incl	4(r7)
	movl	r8, 8(r7)
	movl	r8, 64(r7)
	movl	r8, 128(r7)
	bisl2	#SW, (r4)
	incl	(r6)				; the first write
	addl2	r8, 4(r6)
	mcoml	(r4), r0
	bitl	#CLR, r0
	beql	good
	incl	r3
good:	sobgtr	r8, loop
	mtpr	#31, #^x12
	movl	r3, @#S0+LOG
	movl	(r6), @#S0+LOG+4
	tstl	@#S0+^x19800			; interrupts came
	beql	none
	incl	@#S0+LOG+8
none:	clrl	r0
	halt
	.align	4
intr:	incl	@#S0+^x19800
	rei
