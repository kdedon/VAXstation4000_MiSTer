; Two CALLS a megabyte apart, the later one to another procedure; then the first,
; its line fetched ahead and not used in between, to that procedure too
	.org	^x1000
start:	movl	#^x100000, sp
	clrl	r7
	moval	fa, r6
	movl	#4, r10
l1:	jsb	s1
	sobgtr	r10, l1
	jsb	s3
	jsb	s2
	jsb	s2
	moval	fb, r6
	jsb	pre
	jsb	s1
	halt
fa:	.word	0
	addl2	#1, r7
	ret
fb:	.word	0
	addl2	#^x100, r7
	ret
	.org	^x1FF0
pre:	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	nop
	rsb
s1:	calls	#0, (r6)
	rsb
	.org	^x3000
s3:	calls	#0, @#fa
	rsb
	.org	^x102000
s2:	calls	#0, @#fb
	rsb
