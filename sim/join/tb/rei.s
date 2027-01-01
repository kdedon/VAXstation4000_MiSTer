; rei - code is rewritten, then REI: the new code must run. R8 counts wrong results.
;@ noref board=skip clocks=2000000
;@ expect=R8:0,R11:0
	.org	^x1000
start:	movl	#^xE000, sp
	clrl	r8
	movl	#300, r11
loop:	movb	r11, r5
	bicb2	#^xC0, r5			; a short literal
	movb	r5, @#code+1
	pushl	#^x041F0000
	pushal	code
	rei
	.align	4
code:	movl	#0, r6
	movzbl	r5, r7
	cmpl	r6, r7
	beql	next
	incl	r8
next:	sobgtr	r11, loop
	halt
