; dmaline - the program and the device (tb_join.cpp, LINES=1, DMA=n) write the
; same lines, 32 of them on 8 places of the cache: the program longwords 0, 2, 4
; and 6, the device the others. So the device writes lines that are dirty, that
; are being filled and that are being written back. R8 counts wrong longwords;
; at the end the bench compares the memory.
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r8
	movl	#^x3039, r1			; random numbers
	clrl	r2				; clear the program's longwords
clr:	bsbw	where
	clrl	(r4)
	clrl	^x20000[r2]
	aoblss	#128, r2, clr
	movl	#4000, r11
loop:	mull2	#1103515245, r1
	addl2	#12345, r1
	extzv	#16, #7, r1, r2			; which of 128 longwords
	bsbw	where
	extzv	#12, #2, r1, r0
	cmpl	(r4), ^x20000[r2]
	beql	ok
	incl	r8
ok:	tstl	r0
	beql	next				; one in four only reads
	xorl3	r1, r11, r5
	movl	r5, ^x20000[r2]
	movl	r5, (r4)
next:	sobgtr	r11, loop
	clrl	r2
last:	bsbw	where
	cmpl	(r4), ^x20000[r2]
	beql	l1
	incl	r8
l1:	aoblss	#128, r2, last
	halt

; address of longword R2: <1:0> in the line, <4:2> line, <6:5> tag
where:	extzv	#5, #2, r2, r3
	ashl	#16, r3, r4
	extzv	#2, #3, r2, r3
	ashl	#5, r3, r3
	addl2	r3, r4
	extzv	#0, #2, r2, r3
	movaq	^x800000(r4)[r3], r4
	rsb
