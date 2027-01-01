; t114_movcsize - MOVC3 and MOVC5 into a block that holds their own length and source
; address, its second page not valid: stopped there by the fault, after the first page
; is stored, they must go on with what the operands were. Also the source's second page
; not valid, and a fill that goes on after the source has ended.
;@ dump=8A00:180 dump=B000:80 dump=18000:19
;@ page=18004,18018,1802C,18040,18054
;@ mask=1800C:FFFFFFF0,18020:FFFFFFF0,18034:FFFFFFF0,18048:FFFFFFF0,1805C:F7FFFFF0
	.include "mmsetup.inc"
test:
	movl	#S0+chmk_h, @#S0+^x40
	mtpr	#^x8800, #USP
	pushl	#^x03C00000			; user mode, IPL 0
	pushl	#user
	rei
chmk_h:	tstl	(sp)
	bneq	chmk_1
	halt
chmk_1:	bicl2	#PTE_V, @#S0+P0PT+<^x46*4>
	mtpr	#^x8C00, #TBIS
	addl2	#4, sp
	rei
; the P0 page of the logged fault address valid again
fix_p0:	pushl	r0
	movl	-16(r11), r0
	extzv	#9, #21, r0, r0
	bisl2	#PTE_V, @#S0+P0PT[r0]
	movl	(sp)+, r0
	rsb
user:	movl	#^xB000, r9			; results
	movl	#S0+fix_p0, r10
	movl	#^x8A00, r2
	moval	@#^x9400, r1			; numbers for a source
	movl	#256, r0
u1:	mull3	r0, #69069, (r1)+
	sobgtr	r0, u1
; the size field cleared with the rest
	movl	#^x8BE4, r2
	movw	#90, 8(r2)
	chmk	#1
	movc5	#0, (sp), #0, 8(r2), (r2)
	bsbw	res
	movl	#^x8BE5, r2
	movw	#90, 9(r2)
	moval	@#^x9403, 4(r2)
	chmk	#1
	movc3	9(r2), @4(r2), (r2)
	bsbw	res
; the source ends before the page, the fill meets it; stepped pointers
	movl	#^x8BD1, r8
	movw	#101, 9(r8)
	moval	9(r8), r7
	moval	@#^x9410, r6
	chmk	#1
	movc5	#29, (r6)+, #^x3C, (r7)+, (r8)+
	bsbw	res
	movl	r6, (r9)+
	movl	r7, (r9)+
	movl	r8, (r9)+
; the source's page
	moval	@#^x8BC3, r6
	movw	#101, @#^x8A20
	chmk	#1
	movc3	@#^x8A20, (r6), @#^x8A08
	bsbw	res
	moval	@#^x8BC0, r6
	movw	#200, @#^x8A20
	chmk	#1
	cmpc3	@#^x8A20, (r6), (r6)
	bsbw	res
	chmk	#0
res:	movpsl	(r9)+
	movq	r0, (r9)+
	movl	r2, (r9)+
	movl	r3, (r9)+
	addl3	r4, r5, (r9)+
	rsb
