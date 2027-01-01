; dhry40a.s - Dhrystone 2.1's main loop, hand compiled the way a VAX C
; compiler of the period compiles it: CALLS/RET procedures with entry
; masks, arguments on the stack, locals off FP, records copied with MOVC3,
; strings compared with CMPC3, a CASEL switch, indexed array references.
; No operating system: kernel mode, mapping off, interrupts off. Prints
; "DHRY DONE OK" when the loop is over and its results are right, and halts.
;
;   python3 tools/vasm.py sim/fast/perf/dhry40a.s -o dhry40a.bin    (load at 1000)

TXCS	= ^x22
TXDB	= ^x23
NRUNS	= 40

; record: Ptr_Comp, Discr, Enum_Comp, Int_Comp, Str_Comp[32]
R_PTR	= 0
R_DISCR	= 4
R_ENUM	= 8
R_INT	= 12
R_STR	= 16
RECSZ	= 48

	.org	^x1000
start:	movl	#^x100000, sp
	moval	rec_b, next_ptr_glob
	moval	rec_a, ptr_glob
	moval	rec_b, rec_a+R_PTR
	clrl	rec_a+R_DISCR			; Ident_1
	movl	#2, rec_a+R_ENUM		; Ident_3
	movl	#40, rec_a+R_INT
	movc3	#31, s_some, rec_a+R_STR
	movl	#10, arr_2+<8*200>+<7*4>	; Arr_2_Glob[8][7] = 10
	calls	#0, proc_0
	moval	m_bad, r2			; Dhrystone's own checks
	cmpl	arr_2+<8*200>+<7*4>, #NRUNS+10
	bneq	pr
	cmpl	int_glob, #5
	bneq	pr
	cmpl	arr_1+<8*4>, #7
	bneq	pr
	cmpb	ch_2_glob, #66
	bneq	pr
	moval	m_done, r2
pr:	movzbl	(r2)+, r0
	beql	pr_end
pc1:	mfpr	#TXCS, r1
	bbc	#7, r1, pc1
	mtpr	r0, #TXDB
	brb	pr
pr_end:	halt

; Proc_0: the measured loop. Int_1_Loc r6, Int_2_Loc r7, Ch_Index r9,
; Run_Index r10; Int_3_Loc -4(fp), Str_1_Loc -36(fp), Str_2_Loc -68(fp),
; Enum_Loc -72(fp), Int_1_Loc's home for Proc_2 -76(fp)
	.align	2
proc_0:	.word	^x0FC0
	subl2	#76, sp
	movc3	#31, s_1st, -36(fp)
	movl	#1, r10
loop:	calls	#0, proc_5
	calls	#0, proc_4
	movl	#2, r6
	movl	#3, r7
	movc3	#31, s_2nd, -68(fp)
	movl	#1, -72(fp)			; Ident_2
	pushal	-68(fp)
	pushal	-36(fp)
	calls	#2, func_2
	clrl	bool_glob
	tstl	r0
	bneq	l_w
	movl	#1, bool_glob
l_w:	cmpl	r6, r7
	bgeq	l_we
	mull3	#5, r6, r0
	subl3	r7, r0, -4(fp)
	pushal	-4(fp)
	pushl	r7
	pushl	r6
	calls	#3, proc_7
	incl	r6
	brb	l_w
l_we:	pushl	-4(fp)
	pushl	r6
	pushal	arr_2
	pushal	arr_1
	calls	#4, proc_8
	pushl	ptr_glob
	calls	#1, proc_1
	movl	#65, r9				; 'A'
l_f:	cmpb	r9, ch_2_glob
	bgtru	l_fe
	pushl	#67				; 'C'
	pushl	r9
	calls	#2, func_1
	cmpl	-72(fp), r0
	bneq	l_fn
	pushal	-72(fp)
	pushl	#0
	calls	#2, proc_6
	movc3	#31, s_3rd, -68(fp)
	movl	r10, r7
	movl	r10, int_glob
l_fn:	incl	r9
	brb	l_f
l_fe:	mull2	r6, r7
	divl3	-4(fp), r7, r6
	subl3	-4(fp), r7, r0
	mull2	#7, r0
	subl3	r6, r0, r7
	movl	r6, -76(fp)
	pushal	-76(fp)
	calls	#1, proc_2
	movl	-76(fp), r6
	cmpl	r10, #NRUNS
	bgeq	l_end
	incl	r10
	brw	loop
l_end:	ret

; Proc_1 (Ptr_Val_Par)
	.align	2
proc_1:	.word	^x00C0
	movl	4(ap), r6
	movl	R_PTR(r6), r7			; Next_Record
	movc3	#RECSZ, @ptr_glob, (r7)
	movl	#5, R_INT(r6)
	movl	R_INT(r6), R_INT(r7)
	movl	R_PTR(r6), R_PTR(r7)
	pushl	r7
	calls	#1, proc_3
	tstl	R_DISCR(r7)
	bneq	p1_else
	movl	#6, R_INT(r7)
	pushal	R_ENUM(r7)
	pushl	R_ENUM(r6)
	calls	#2, proc_6
	movl	@ptr_glob, R_PTR(r7)
	pushal	R_INT(r7)
	pushl	#10
	pushl	R_INT(r7)
	calls	#3, proc_7
	ret
p1_else: movl	R_PTR(r6), r0
	movc3	#RECSZ, (r0), (r6)
	ret

; Proc_2 (Int_Par_Ref)
	.align	2
proc_2:	.word	^x0000
	movl	4(ap), r1
	addl3	#10, (r1), r0
	cmpb	ch_1_glob, #65
	bneq	p2_r
	decl	r0
	subl3	int_glob, r0, (r1)
p2_r:	ret

; Proc_3 (Ptr_Ref_Par)
	.align	2
proc_3:	.word	^x0000
	movl	ptr_glob, r0
	beql	p3_s
	movl	R_PTR(r0), @4(ap)
p3_s:	pushal	R_INT(r0)
	pushl	int_glob
	pushl	#10
	calls	#3, proc_7
	ret

; Proc_4
	.align	2
proc_4:	.word	^x0000
	clrl	r0
	cmpb	ch_1_glob, #65
	bneq	p4_1
	movl	#1, r0
p4_1:	bisl2	r0, bool_glob
	movb	#66, ch_2_glob
	ret

; Proc_5
	.align	2
proc_5:	.word	^x0000
	movb	#65, ch_1_glob
	clrl	bool_glob
	ret

; Proc_6 (Enum_Val_Par, Enum_Ref_Par)
	.align	2
proc_6:	.word	^x000C
	movl	4(ap), r3
	movl	8(ap), r2
	movl	r3, (r2)
	pushl	r3
	calls	#1, func_3
	tstl	r0
	bneq	p6_c
	movl	#3, (r2)			; Ident_4
p6_c:	casel	r3, #0, #4
p6_t:	.word	p6_0-p6_t
	.word	p6_1-p6_t
	.word	p6_2-p6_t
	.word	p6_3-p6_t
	.word	p6_4-p6_t
	ret
p6_0:	clrl	(r2)
	ret
p6_1:	cmpl	int_glob, #100
	bleq	p6_1b
	clrl	(r2)
	ret
p6_1b:	movl	#3, (r2)
	ret
p6_2:	movl	#1, (r2)
	ret
p6_3:	ret
p6_4:	movl	#2, (r2)
	ret

; Proc_7 (Int_1_Par_Val, Int_2_Par_Val, Int_Par_Ref)
	.align	2
proc_7:	.word	^x0000
	addl3	#2, 4(ap), r0
	addl3	8(ap), r0, @12(ap)
	ret

; Proc_8 (Arr_1_Par_Ref, Arr_2_Par_Ref, Int_1_Par_Val, Int_2_Par_Val)
	.align	2
proc_8:	.word	^x003C
	movl	4(ap), r2
	movl	8(ap), r3
	addl3	#5, 12(ap), r4			; Int_Loc
	movl	16(ap), (r2)[r4]
	movl	(r2)[r4], 4(r2)[r4]
	movl	r4, 120(r2)[r4]
	mull3	#200, r4, r5
	addl2	r3, r5				; &Arr_2[Int_Loc][0]
	addl3	#1, r4, r0
	movl	r4, r1
p8_l:	movl	r4, (r5)[r1]
	aobleq	r0, r1, p8_l
	incl	-4(r5)[r4]
	movl	(r2)[r4], 4000(r5)[r4]		; Arr_2[Int_Loc+20][Int_Loc]
	movl	#5, int_glob
	ret

; Func_1 (Ch_1_Par_Val, Ch_2_Par_Val)
	.align	2
func_1:	.word	^x0000
	cmpb	4(ap), 8(ap)
	bneq	f1_0
	movb	4(ap), ch_1_glob
	movl	#1, r0				; Ident_2
	ret
f1_0:	clrl	r0				; Ident_1
	ret

; Func_2 (Str_1_Par_Ref, Str_2_Par_Ref)
	.align	2
func_2:	.word	^x00C0
	movl	#2, r6				; Int_Loc
f2_l:	cmpl	r6, #2
	bgtr	f2_e
	movl	8(ap), r0
	movzbl	1(r0)[r6], r1
	pushl	r1
	movl	4(ap), r0
	movzbl	(r0)[r6], r1
	pushl	r1
	calls	#2, func_1
	tstl	r0
	bneq	f2_l
	movl	#65, r7				; Ch_Loc = 'A'
	incl	r6
	brb	f2_l
f2_e:	cmpb	r7, #87
	blssu	f2_x
	cmpb	r7, #90
	bgequ	f2_x
	movl	#7, r6
f2_x:	cmpb	r7, #82
	bneq	f2_c
	movl	#1, r0
	ret
f2_c:	cmpc3	#31, @4(ap), @8(ap)
	bgtru	f2_g
	clrl	r0
	ret
f2_g:	addl2	#7, r6
	movl	r6, int_glob
	movl	#1, r0
	ret

; Func_3 (Enum_Par_Val)
	.align	2
func_3:	.word	^x0000
	clrl	r0
	cmpl	4(ap), #2
	bneq	f3_r
	movl	#1, r0
f3_r:	ret

s_some:	.ascii	"DHRYSTONE PROGRAM, SOME STRING"
	.byte	0
s_1st:	.ascii	"DHRYSTONE PROGRAM, 1'ST STRING"
	.byte	0
s_2nd:	.ascii	"DHRYSTONE PROGRAM, 2'ND STRING"
	.byte	0
s_3rd:	.ascii	"DHRYSTONE PROGRAM, 3'RD STRING"
	.byte	0
m_done:	.asciz	"DHRY DONE OK\r\n"
m_bad:	.asciz	"DHRY DONE BAD\r\n"

	.align	4
ptr_glob:	.long	0
next_ptr_glob:	.long	0
int_glob:	.long	0
bool_glob:	.long	0
ch_1_glob:	.byte	0
ch_2_glob:	.byte	0
	.align	4
rec_a:	.blkb	RECSZ
rec_b:	.blkb	RECSZ
arr_1:	.blkl	50
arr_2:	.blkl	2500
