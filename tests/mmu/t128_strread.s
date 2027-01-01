; t128_strread - CMPC3, LOCC and SKPC up to the first byte that counts, far in or at the
; end, under interrupts and page faults; one place is read by two of them
;@ dump=18000:10 dump=B000:4 clocks=20000000
;@ tbirq=4000:5:120:2F3:4
LOOPS	= 100
	.include "strint.inc"
ops:	pushl	r0
	movc5	#0, (r7), #2, r6, (r7)		; the same in both
	movc5	#0, (r8), #2, r6, (r8)
	movb	#1, (r8)[r9]			; perhaps past the end
	movl	(sp)+, r0
	blbs	r0, o1
	cmpc3	r6, (r7)+, (r8)+
	brw	next
o1:	bbs	#1, r0, o2
	locc	#1, r6, (r8)+
	brw	next
o2:	bbs	#2, r0, o3
	skpc	#2, r6, (r8)+
	brw	next
o3:	pushl	r6
	locc	#1, (sp), (r8)
	cmpc3	(sp)+, (r8)+, (r7)+
	brw	next
