; Calls that guesses about entry and frame masks get wrong: one call site with
; changing targets, recursion deeper than the return stack, empty procedures
; behind full store queues, frames whose saved mask is changed, long returns.
	.org	^x1000
start:	movl	#^x100000, sp
	movl	#^x9000, r9
	moval	p0, (r9)
	moval	p1, 4(r9)
	moval	p2, 8(r9)
	moval	p3, 12(r9)
	movl	#^x01234567, r8
	movl	#300, r10
loop:	mull2	#69069, r8
	incl	r8
	ashl	#-13, r8, r6
	bicl2	#^xFFFFFFF3, r6
	addl2	r9, r6
	pushl	r8
	calls	#1, @(r6)+
	calls	#0, @-4(r6)
	tstl	-(r6)
	calls	#0, @0(r6)
	bitl	#^x700, r8
	bneq	l1
	pushl	#13
	calls	#1, deep
	pushl	#3
	calls	#1, deep
l1:	bitl	#^x3800, r8
	bneq	l2
	calls	#0, chg
	calls	#0, long1
l2:	calls	#0, rpch
	addl2	#1, r7
	calls	#0, usefp
	movl	fp, r1
	calls	#0, usefp
	pushl	ap
	pushl	r1
	addl3	#4, sp, ap
	calls	#0, useap
	addl2	#8, sp
	movl	#^x100000, ap
	calls	#0, chfp
	moval	4(fp), r1
	calls	#0, spwr
	pushl	r8
	movl	(sp)+, r3
	pushl	#1
	pushl	#2
	pushl	#3
	calls	#2, chcnt
	pushl	r8
	movl	(sp), r3
	addl2	#8, sp
	calls	#0, odd
	movl	#^x100000, sp
	clrl	-(sp)
	addl2	#1, r7
	addl2	#1, r7
	moval	p0, @#^x9020
	bitl	#^xC000, r8
	bneq	l3
	moval	p4, @#^x9020
l3:	calls	#0, @^x20(r9)
	movl	#^x7777, r3
	calls	#^x100, p1		; an immediate that begins like a literal
	movl	r10, -(sp)
	calls	(sp), chcnt
	movl	#1, r3
	calls	r3, p0
	bitl	#^x700, r8
	bneq	l4
	moval	p1, @#^x9020		; the next call's target changes now and then
l4:	calls	#0, @^x20(r9)
	movl	#^xFFFFC, sp
	calls	#0, p0
	calls	#0, p0
	addl2	#2, sp
	calls	#0, p1
	calls	#0, p0
	calls	#0, nst
	calls	#0, nst
	subl2	#2, sp
	calls	#0, nst
	movl	sp, r3
	subl2	#200, sp
	calls	#40, p0
	addl2	#40, sp
	cmpl	r3, sp
	beql	l5
	halt
; the entry mask changes now and then, the address does not
l5:	movw	#^x0008, pmk
	bitl	#^x1C00, r8
	bneq	l6
	movw	#^x0014, pmk
l6:	calls	#0, pmk
; CMPL's second operand is also the target of the call inside it
	movl	#^x9000, r6
	bitl	#^x900, r8
	bneq	ov
	.byte	^xD1, ^xC6
ov:	calls	#0, p4
; the same with ADDL3: the call's target is its second of three operands, so
; the branch remembered for that byte must not be followed there
	bitl	#^x1200, r8
	brb	ov2
	.align	4
ov2:	bneq	ov3
	.byte	^xC1, ^xC6
ov3:	calls	#0, p4
	subl2	#3, r7
	moval	p1, -(sp)
	calls	#0, @(sp)
	calls	#0, @0(sp)
	pushal	p3
	calls	#1, @4(sp)
	calls	#0, @^x20(r9)
	addl2	#4, sp
	sobgtr	r10, more
	halt
more:	brw	loop
	.align	2
p0:	.word	0
	ret
p1:	.word	^x000C
	movl	r8, r2
	movl	r10, r3
	ret
	.align	2
p2:	.word	^x0FFC
	clrl	r11
	addl2	#1, r5
	calls	#0, p0
	ret
	.byte	0
p3:	.word	^x0040
	clrl	r6
	calls	#0, p1
	ret
	.align	2
; now and then returns past one instruction
rpch:	.word	0
	bitl	#^x1800, r8
	bneq	rp1
	addl2	#3, 16(fp)
rp1:	ret
	.align	2
p4:	.word	0
	incl	r7
	ret
	.align	2
; FP and AP read at once
usefp:	.word	0
	pushl	fp
	movl	ap, r0
	movl	(sp), r2
	ret
useap:	.word	0
	movl	(ap), r2
	movl	8(fp), r3
	movl	(r3), r4
	ret
; returns from a copy of its frame at odd addresses
odd:	.word	^x001C
	bicl3	#^xFFFFFFFC, r8, r5
	movl	#8, r0
	movl	fp, r1
	addl3	#^xB000, r5, r2
	movl	r2, r3
cp:	movl	(r1)+, r4
	movb	r4, (r2)+
	ashl	#-8, r4, r4
	movb	r4, (r2)+
	ashl	#-8, r4, r4
	movb	r4, (r2)+
	ashl	#-8, r4, r4
	movb	r4, (r2)+
	sobgeq	r0, cp
	movl	r3, fp
	ret
	.align	2
; now and then the caller's FP is changed in the frame, or the argument count
chfp:	.word	4
	movl	12(fp), r2
	bitl	#^x700, r8
	bneq	cf1
	addl2	#8, 12(fp)
cf1:	ret
	.align	2
; SP written right before RET
spwr:	.word	0
	pushl	#8
	addl2	#4, sp
	ret
	.align	2
chcnt:	.word	0
	bitl	#^x3800, r8
	bneq	cf2
	movl	#1, (ap)
	ret
cf2:	ret
	.align	2
deep:	.word	^x0010
	movl	4(ap), r4
	beql	d1
	subl3	#1, r4, -(sp)
	calls	#1, deep
d1:	ret
; the caller's saved-register mask loses a register it did not need
	.align	2
chg:	.word	^x0006
	movl	r8, r1
	movl	#5, r2
	bicl2	#^x20000, 4(fp)
	movl	20(fp), r3
	movl	24(fp), 20(fp)
	ret
	.align	2
pmk:	.word	0
	addl2	#1, r7
	ret
; its first instruction is a call
	.align	2
nst:	.word	0
	calls	#0, p0
	calls	#1, p4
	pushl	#5
	calls	#1, p0
	ret
; returns past its caller
	.align	2
long1:	.word	^x0008
	calls	#0, long2
	movl	#1, r3
	ret
	.align	2
long2:	.word	^x0004
	movl	12(fp), fp
	ret
