; t126_strfill - MOVC5 with a source shorter and longer than the target, none at all, and
; every fill, under interrupts and page faults (strint.inc)
;@ dump=18000:10 dump=B000:4 clocks=20000000
;@ tbirq=4000:5:120:2E1:4
LOOPS	= 100
	.include "strint.inc"
ops:	extzv	#0, #8, @#SEED, r10		; the fill
	cmpl	r0, #2
	blss	o1
	cmpl	r0, #5
	blss	o2
; the source ends somewhere in the target
	movl	r6, r1
	extzv	#1, #15, r1, r1
	movc5	r1, (r7), r10, r6, (r8)
	brw	next
; no source
o1:	movc5	#0, (r7)+, r10, r6, (r8)+
	brw	next
; all operands stepped, from the stack
o2:	pushl	r6
	pushl	r10
	pushl	r9
	movl	sp, r2
	movc5	(r2)+, (r7)+, 4(sp), 8(sp), (r8)+
	addl2	#12, sp
	brw	next
