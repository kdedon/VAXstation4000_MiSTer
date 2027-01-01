; The bytes of a CALLS read as a branch as well: the last specifier of
;   calls ^x50E8(r0), (r6)    FB C0 E8 50 66
; is the displacement of  blbs r0, .+^x69   E8 50 66
	.org	^x1000
start:	movl	#^x100000, sp
	clrl	r7
	movl	#1, r0
	moval	fa, r6
	movl	#6, r9
l0:	movl	#4, r10
l1:	jsb	site
	sobgtr	r10, l1
	jsb	inside
	sobgtr	r9, l0
	halt
fa:	.word	0
	addl2	#1, r7
	ret
	.org	^x2000
site:	.byte	^xfb, ^xc0
inside:	.byte	^xe8, ^x50, ^x66
	rsb
	.org	^x206b
	addl2	#^x100, r7
	rsb
