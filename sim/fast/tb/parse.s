; parse.s - the same bytes run as two different instructions: a branch that is
; followed, then a specifier that begins at its displacement and goes on in the
; next line
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x9000-^x52E9, r9
	movl	#^x9000, r0
	movl	#6, r10
	clrl	r2
loop:	movl	r10, @#^x9000
	movl	#4, r5
again:	jmp	inner
	.align	32
	.byte	1,1,1,1,1,1,1,1,1,1,1,1,1,1,1
back:	brw	next			; at byte 15
	.byte	1,1,1,1,1,1,1,1,1,1,1,1,1,1
	.byte	1,1,1,1,1,1,1,1,1,1
outer:	.byte	^xD0, ^xC9		; movl ^x52E9(r9), ^x120(r0)
inner:	.byte	^xE9, ^x52, ^xE0	; blbc r2, back
	.byte	^x20, ^x01, 0, 0
	cmpl	^x120(r0), r10
	bneq	bad
	sobgtr	r10, loop
bad:	halt
next:	sobgtr	r5, again
	jmp	outer
