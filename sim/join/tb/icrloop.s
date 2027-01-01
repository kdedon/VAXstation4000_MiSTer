; icrloop - the console ROM's measure of the CPU's speed: passes of this loop in
; 1 ms, here in R2. It wants 1,600 of a 4000/96, 1,300 of a 4000/90A.
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r2
	movl	#^xFFFFFFCE, r3
	mtpr	#-1050, #^x19			; NICR; the last 50 us do not count
	mtpr	#^x80000090, #^x18		; ICCS: transfer
	mtpr	#1, #^x18
	brb	loop
	.align	4
loop:	incl	r2
	mfpr	#^x1A, r0
	cmpl	r0, r3
	blssu	loop
	halt
