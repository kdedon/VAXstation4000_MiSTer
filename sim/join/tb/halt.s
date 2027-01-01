; halt - a loop the pipeline never leaves by itself, for a halt request
; (tb_join -l, HALT=1)
	.org	^x1000
start:	clrl	r0
loop:	incl	r0
	addl2	r0, r1
	brb	loop
