; A call site changes its procedure. Its line leaves the instruction cache in
; between, so the branch memory still has the old one when the call table has the new.
	.org	^x1000
start:	movl	#^x100000, sp
	clrl	r7
	moval	fa, r6
	movl	#4, r10
l1:	jsb	site
	sobgtr	r10, l1
	moval	fb, r6
	jsb	site
	jsb	other
	jsb	site
	jsb	other
	jsb	site
	jsb	site
	jsb	site
	halt
fa:	.word	0
	addl2	#1, r7
	ret
fb:	.word	0
	addl2	#^x100, r7
	ret
	.org	^x2000
site:	calls	#0, (r6)
	rsb
	.org	^x4000
other:	rsb
