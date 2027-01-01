; Three writers to the address registers in one clock: RET loads a pair of
; registers, its stack adjustment arrives from execute, and an instruction
; behind steps a register. The count is in a register, so SP is not predicted.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#1, r1
	movl	#^x1234, r8
	movl	#3, r10
loop:	moval	tab, r9
	clrl	r11
	pushl	r8
	calls	r1, pq
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	pushl	r8
	calls	r1, pq
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	tstl	r1
	movl	(r9)+, r0
	addl2	r0, r11
	movl	-(r9), r0
	addl2	(r9)+, r11
	subl2	#4, sp
	sobgtr	r10, more
	halt
more:	brw	loop
	.align	2
pq:	.word	^x00FC
	addl3	r8, r1, r2
	movl	r2, r3
	addl3	r2, r3, r4
	clrl	r5
	mnegl	r4, r6
	movl	r6, r7
	ret
	.align	2
tab:	.long	^x11111111, ^x22222222, ^x33333333, ^x44444444
	.long	^x55555555, ^x66666666, ^x77777777, ^x88888888, ^x99999999
