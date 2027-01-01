; t135_l1str - t133 with strings: a load from one quadword of a line that is in no cache,
; and behind it a MOVC3 or MOVC5 that writes the line, from its other quadword on or all
; of it; also a string whose source line is the one just loaded.
;@ dump=8000:C0
LN	= ^x100000
SRC	= ^x9F00
	.org	^x1000
start:	movl	#^x7000, sp
	movl	#LN, r6
	movl	#SRC, r7
	clrl	r0
	movl	#64, r10
	clrl	r9
src:	movb	r0, (r7)+
	aoblss	#64, r0, src
	movl	(r6), r8
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	8(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	16(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, @#SRC, 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, @#SRC+3, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#21, @#SRC+5, 5(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#32, @#SRC, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#0, @#SRC, #^x5A, #32, (r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc5	#4, @#SRC+8, #^xA5, #19, 9(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#16, (r6), 16(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	24(r6), r8
	incl	r9
	incl	r9
	incl	r9
	movc3	#8, (r6), 8(r6)
	addl2	r8, r9
	addl2	r10, r6
	movl	#LN, r6
	movl	#^x8000, r8
	movl	#96, r9
back:	xorl3	(r6), 4(r6), r1
	xorl2	8(r6), r1
	xorl3	12(r6), 16(r6), r2
	xorl2	20(r6), r2
	addl3	24(r6), r1, (r8)+
	addl3	28(r6), r2, (r8)+
	addl2	r10, r6
	decl	r9
	beql	done
	brw	back
done:	halt
