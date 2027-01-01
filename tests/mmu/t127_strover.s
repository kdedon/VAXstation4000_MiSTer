; t127_strover - MOVC3 and MOVC5 with source and target overlapping, forwards and
; backwards, by one byte to a page and a half, under interrupts and page faults
;@ dump=18000:10 dump=B000:4 clocks=20000000
;@ tbirq=4000:5:120:371:4
LOOPS	= 60
	.include "strint.inc"
ops:	addl3	#^x9000, r9, r7			; both in 8D00 to 9700
	extzv	#0, #3, @#SEED, r1
	ashl	r1, #3, r1			; the distance
	addl2	r0, r1
	addl3	r7, r1, r8
	blbs	r9, o1
	subl3	r1, r7, r8
o1:	cmpl	r0, #5
	bgtr	o2
	movc3	r6, (r7)+, (r8)+
	brw	next
o2:	movc5	r9, (r7)+, #3, r6, (r8)+
	brw	next
